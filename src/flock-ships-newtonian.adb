with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Ships.Newtonian is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Small_Push : constant := 0.3;
   --  The pilot does not turn for an acceleration below this, in m/s^2.
   --  Otherwise ships in a settled flock would never stop turning.

   Off_Aim_Limit : constant := 4.0;
   --  The pilot stops aiming if the ship wants more than this acceleration,
   --  in m/s^2, on top of what the engine can give while aiming. With a
   --  lower limit it is forever turning away to make small corrections, and
   --  hardly ever fires.

   Off_Aim_Share : constant := 0.4;
   --  For a large ship, the limit is this share of what its engine can do.
   --  Few of them can reach Off_Aim_Limit, and then they would never stop
   --  aiming, not even to avoid a rock.

   Off_Broadside_Share : constant := 0.9;
   --  The same for a ship with bands, which is only safe with a side or a
   --  band to the enemy. It drifts out of place rather than show an end.

   Firing_Angle : constant := 1.0;
   --  The engine stays off while the ship points further than this from
   --  where it wants to go, in radians. Firing would mostly push it aside.

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Ship      : Performance_Type;
      Attitude  : in out Attitude_Type;
      Controls  : Controls_Type;
      Thrust    : out Non_Negative_Real;
      Time_Step : Positive_Real)
   is
   begin
      Turn (Ship, Attitude,
            Roll_Rate  => Controls.Roll_Rate,
            Pitch_Rate => Controls.Pitch_Rate,
            Yaw_Rate   => Controls.Yaw_Rate,
            Time_Step  => Time_Step);
      Thrust := Real'Min (Controls.Thrust, Ship.Acceleration);
   end Fly;

   -----------
   -- Steer --
   -----------

   function Steer
     (Ship         : Performance_Type;
      Attitude     : Attitude_Type;
      Acceleration : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real;
      Aim          : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Roll         : Real := 0.0;
      Urgent       : Boolean := False)
      return Controls_Type
   is
      Aiming : constant Boolean :=
                 Aim /= Zero
                   and then
                     (Urgent
                      or else
                        Norm (Acceleration
                              - Aim * Real'Max
                                  (0.0, Dot (Acceleration, Aim)))
                        < (if Is_Large (Ship)
                           then (if Ship.Has_Bands then Off_Broadside_Share
                                 else Off_Aim_Share) * Ship.Acceleration
                           else Off_Aim_Limit));

      Target : constant Vector_3 := (if Aiming then Aim else Acceleration);

      --  Target as the pilot sees it
      Ahead  : constant Real := Dot (Target, Attitude.Forward);
      Above  : constant Real := Dot (Target, Attitude.Up);
      Beside : constant Real := Dot (Target, Right (Attitude));
      Across : constant Real := Norm ((Above, Beside, 0.0));

      Off_Course : Real := 0.0;
      Pitch, Yaw : Real := 0.0;
      --  Angles to turn through
   begin
      if not Aiming and then Norm (Acceleration) < Small_Push then
         return
           (Roll_Rate =>
              Rate_To_Turn (Roll, Ship.Roll_Acceleration, Time_Step),
            others    => 0.0);
      elsif Across > 0.0 then
         Off_Course := Real_Functions.Arctan (Y => Across, X => Ahead);
         Pitch := Off_Course * Above / Across;
         Yaw := Off_Course * Beside / Across;
      elsif Ahead < 0.0 then
         Off_Course := Ada.Numerics.Pi;
         Pitch := Off_Course;
      end if;

      return
        (Thrust     => (if Off_Course >= Firing_Angle then 0.0
            elsif Aiming
            then Real'Max (0.0, Dot (Acceleration, Attitude.Forward))
            else Ahead),
         Roll_Rate  =>
           Rate_To_Turn (Roll, Ship.Roll_Acceleration, Time_Step),
         Pitch_Rate =>
           Rate_To_Turn (Pitch, Ship.Pitch_Acceleration, Time_Step),
         Yaw_Rate   =>
           Rate_To_Turn (Yaw, Ship.Yaw_Acceleration, Time_Step));
   end Steer;

end Flock.Ships.Newtonian;
