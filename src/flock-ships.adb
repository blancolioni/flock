with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Ships is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Response_Time : constant := 1.0;
   --  The pilot aims for the velocity that the wanted acceleration would
   --  give after this time. Longer looks further ahead, but reacts more
   --  strongly to small changes of direction.

   Small_Correction : constant := 0.05;
   --  The pilot does not roll for a sideways acceleration below this, in
   --  m/s^2, and rolls less eagerly up to twice this. Otherwise ships in a
   --  settled flock would never stop rolling.

   Off_Aim_Limit : constant := 1.0;
   --  The pilot stops aiming if the ship wants to go sideways with more than
   --  this acceleration, in m/s^2. A higher limit makes ships collide.

   -------------------
   -- Braking_Speed --
   -------------------

   function Braking_Speed
     (Acceleration : Non_Negative_Real)
      return Non_Negative_Real
   is (Real_Functions.Sqrt (2.0 * Acceleration * Braking_Distance));

   ------------------
   -- Broadside_On --
   ------------------

   function Broadside_On
     (Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3;
      Near      : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is
      function Across (Way : Vector_3) return Vector_3
      is (Way - Direction * Dot (Way, Direction));

      Enough : constant := 0.1;
   begin
      return Normalise
        (if Norm (Across (Near)) > Enough then Across (Near)
         elsif Norm (Across (Attitude.Forward)) > Enough
         then Across (Attitude.Forward)
         else Right (Attitude));
   end Broadside_On;

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Ship      : Performance_Type;
      Attitude  : in out Attitude_Type;
      Speed     : in out Non_Negative_Real;
      Controls  : Controls_Type;
      Time_Step : Positive_Real)
   is
   begin
      Speed :=
        Approach
          (Speed,
           Real'Max (Ship.Min_Speed,
                     Real'Min (Controls.Speed, Ship.Max_Speed)),
           Ship.Acceleration * Time_Step);
      Turn (Ship, Attitude,
            Roll_Rate  => Controls.Roll_Rate,
            Pitch_Rate => Controls.Pitch_Rate,
            Yaw_Rate   => 0.0,
            Time_Step  => Time_Step);
   end Fly;

   -----------
   -- Level --
   -----------

   function Level
     (Direction : Flock.Vectors.Vector_3)
      return Attitude_Type
   is
      Forward : constant Vector_3 :=
                  (if Direction = Zero then (1.0, 0.0, 0.0)
                   else Normalise (Direction));
      Up      : constant Vector_3 :=
                  (0.0, 1.0, 0.0) - Forward * Forward.Y;
   begin
      return
        (Forward => Forward,
         Up      =>
           (if Norm (Up) > 1.0E-6 then Normalise (Up)
            else Any_Perpendicular (Forward)),
         others  => 0.0);
   end Level;

   ------------------
   -- Rate_To_Turn --
   ------------------

   function Rate_To_Turn
     (Angle        : Real;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real)
      return Real
   is
      --  Slowing down from rate w by Change in each step takes the ship
      --  through w ** 2 / (2 * Acceleration) + w * Time_Step / 2
      Change : constant Real := Acceleration * Time_Step;
      Rate   : constant Real :=
                 Real_Functions.Sqrt
                   ((Change / 2.0) ** 2 + 2.0 * Acceleration * abs Angle)
                 - Change / 2.0;
   begin
      return (if Angle < 0.0 then -Rate else Rate);
   end Rate_To_Turn;

   -----------
   -- Reach --
   -----------

   function Reach (Ship : Performance_Type) return Non_Negative_Real is
   begin
      return Furthest : Non_Negative_Real := 0.0 do
         for Weapon of Ship.Weapons (1 .. Ship.Weapon_Count) loop
            Furthest := Real'Max (@, Weapon.Reach);
         end loop;
      end return;
   end Reach;

   ------------------
   -- Roll_To_Fire --
   ------------------

   function Roll_To_Fire
     (Ship      : Performance_Type;
      Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Real
   is
      Step  : constant := Ada.Numerics.Pi / 36.0;

      type Real_Pair is array (1 .. 2) of Real;

      Sideways : constant Vector_3 := Right (Attitude);

      function Bearing (Angle : Real) return Natural;
      --  How many turrets bear after rolling through Angle

      -------------
      -- Bearing --
      -------------

      function Bearing (Angle : Real) return Natural is
         Rolled : constant Attitude_Type :=
                    (Attitude with delta
                       Up => Attitude.Up * Real_Functions.Cos (Angle)
                         + Sideways * Real_Functions.Sin (Angle));
      begin
         return Count : Natural := 0 do
            for I in 1 .. Ship.Weapon_Count loop
               if Turret_Covers (Ship.Weapons (I), Rolled, Direction) then
                  Count := @ + 1;
               end if;
            end loop;
         end return;
      end Bearing;

      Turrets : Natural := 0;
      Most    : Natural := Bearing (0.0);
   begin
      --  GNAT 16.1 does not compile a 'Reduce over these
      for I in 1 .. Ship.Weapon_Count loop
         if Ship.Weapons (I).Turret then
            Turrets := Turrets + 1;
         end if;
      end loop;

      return Best : Real := 0.0 do
         for I in 1 .. 36 loop
            --  It cannot get better than this
            exit when Most = Turrets;
            for Angle of Real_Pair'(Real (I) * Step, -Real (I) * Step) loop
               if Bearing (Angle) > Most then
                  Most := Bearing (Angle);
                  Best := Angle;
               end if;
            end loop;
         end loop;
      end return;
   end Roll_To_Fire;

   ------------------
   -- Roll_To_Show --
   ------------------

   function Roll_To_Show
     (Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3;
      Side      : Ship_Side)
      return Real
   is
      Local : constant Vector_3 := To_Ship (Attitude, Direction);
      Sign  : constant Real := (if Side = Right_Side then 1.0 else -1.0);
   begin
      return (if Local.Y = 0.0 and then Local.Z = 0.0 then 0.0
              else Real_Functions.Arctan
                (Y => -Sign * Local.Y, X => Sign * Local.Z));
   end Roll_To_Show;

   -----------
   -- Steer --
   -----------

   function Steer
     (Ship         : Performance_Type;
      Attitude     : Attitude_Type;
      Speed        : Non_Negative_Real;
      Acceleration : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real;
      Aim          : Flock.Vectors.Vector_3 := Flock.Vectors.Zero)
      return Controls_Type
   is
      Pi : constant := Ada.Numerics.Pi;

      Response : constant Positive_Real :=
                   Real'Max (Response_Time, Time_Step);

      Aiming : constant Boolean :=
                 Aim /= Zero
                   and then Norm (Acceleration - Aim * Dot (Acceleration, Aim))
                            < Off_Aim_Limit;
      --  The ship can change its speed whichever way it points

      Target : constant Vector_3 :=
                 (if Aiming then Aim * Real'Max (Speed, 1.0)
                  else Attitude.Forward * Speed + Acceleration * Response);

      --  Target as the pilot sees it
      Ahead  : constant Real := Dot (Target, Attitude.Forward);
      Above  : constant Real := Dot (Target, Attitude.Up);
      Beside : constant Real := Dot (Target, Right (Attitude));
      Across : constant Real := Norm ((Above, Beside, 0.0));

      Off_Course  : Real := 0.0;
      Roll, Pitch : Real := 0.0;
      --  Angles to turn through
   begin
      if Across > 0.0 then
         Off_Course := Real_Functions.Arctan (Y => Across, X => Ahead);
         Pitch := Off_Course * Above / Across;

         --  Roll until Target is straight above or straight below,
         --  whichever is nearer. If they are about as near, carry on
         --  rolling the same way.
         Roll := Real_Functions.Arctan (Y => Beside, X => Above);
         if (if abs Above < 0.2 * Across and then Attitude.Roll_Rate /= 0.0
             then Roll * Attitude.Roll_Rate < 0.0
             else Above < 0.0)
         then
            Roll := @ - (if Roll > 0.0 then Pi else -Pi);
         end if;
         Roll := @
           * Real'Max
               (0.0,
                Real'Min
                  (1.0, Across / Response / Small_Correction - 1.0));
      elsif Ahead < 0.0 then
         Pitch := Pi;
      end if;

      return
        (Speed      =>
           Real'Max
             (0.0,
              Speed
              + (if Aiming
                 then Dot (Acceleration, Attitude.Forward) * Time_Step
                 else (Ahead - Speed) * Time_Step / Response)),
         Roll_Rate  =>
           Rate_To_Turn (Roll, Ship.Roll_Acceleration, Time_Step),
         Pitch_Rate =>
           (if Aiming
            then Rate_To_Turn (Pitch, Ship.Pitch_Acceleration, Time_Step)
            else Limit (Pitch / Response,
                        abs Rate_To_Turn
                              (Pitch, Ship.Pitch_Acceleration, Time_Step))));
   end Steer;

   ------------------
   -- Time_To_Turn --
   ------------------

   function Time_To_Turn
     (Ship  : Performance_Type;
      Angle : Non_Negative_Real)
      return Non_Negative_Real
   is
      Rate         : constant Real :=
                       Real'Min (Ship.Max_Pitch_Rate, Ship.Max_Yaw_Rate);
      Acceleration : constant Real :=
                       Real'Min (Ship.Pitch_Acceleration,
                                 Ship.Yaw_Acceleration);
   begin
      --  Getting up to the full rate and stopping again takes this angle
      return
        (if Rate = 0.0 or else Acceleration = 0.0 then Longest_Turn
         else Real'Min
           (Longest_Turn,
            (if Angle < Rate ** 2 / Acceleration
             then 2.0 * Real_Functions.Sqrt (Angle / Acceleration)
             else Angle / Rate + Rate / Acceleration)));
   end Time_To_Turn;

   ----------
   -- Turn --
   ----------

   procedure Turn
     (Ship       : Performance_Type;
      Attitude   : in out Attitude_Type;
      Roll_Rate  : Real;
      Pitch_Rate : Real;
      Yaw_Rate   : Real;
      Time_Step  : Positive_Real)
   is
      procedure Rotate
        (From, To : in out Vector_3;
         Angle    : Real);
      --  Rotate two axes of the ship, taking From towards To

      ------------
      -- Rotate --
      ------------

      procedure Rotate
        (From, To : in out Vector_3;
         Angle    : Real)
      is
         Cos : constant Real := Real_Functions.Cos (Angle);
         Sin : constant Real := Real_Functions.Sin (Angle);
         Old : constant Vector_3 := From;
      begin
         From := Old * Cos + To * Sin;
         To := To * Cos - Old * Sin;
      end Rotate;

      Side : Vector_3 := Right (Attitude);
   begin
      Attitude.Roll_Rate :=
        Approach (@, Limit (Roll_Rate, Ship.Max_Roll_Rate),
                  Ship.Roll_Acceleration * Time_Step);
      Attitude.Pitch_Rate :=
        Approach (@, Limit (Pitch_Rate, Ship.Max_Pitch_Rate),
                  Ship.Pitch_Acceleration * Time_Step);
      Attitude.Yaw_Rate :=
        Approach (@, Limit (Yaw_Rate, Ship.Max_Yaw_Rate),
                  Ship.Yaw_Acceleration * Time_Step);

      Rotate (Attitude.Up, Side, Attitude.Roll_Rate * Time_Step);
      Rotate (Attitude.Forward, Attitude.Up,
              Attitude.Pitch_Rate * Time_Step);
      Rotate (Attitude.Forward, Side, Attitude.Yaw_Rate * Time_Step);

      --  Keep rounding errors from building up
      Attitude.Forward := Normalise (@);
      Attitude.Up :=
        Normalise
          (Attitude.Up
           - Attitude.Forward * Dot (Attitude.Up, Attitude.Forward));
   end Turn;

   -------------------
   -- Turret_Covers --
   -------------------

   function Turret_Covers
     (Laser     : Laser_Type;
      Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Boolean
   is (Laser.Turret
       and then
         (if Laser.In_Bands
          then (if Laser.Mount = Zero
                then Face_Toward (To_Ship (Attitude, Direction))
                       not in Band_Face
                else Face_Toward (To_Ship (Attitude, Direction))
                       = Face_Toward (Laser.Mount))
          else Laser.Mount = Zero
            or else Dot (To_Ship (Attitude, Direction), Laser.Mount)
                    >= -Laser.Overlap));

end Flock.Ships;
