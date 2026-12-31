with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Worlds.Saving is

   use Flock.Vectors;
   use type Flock.Boids.Flight_Model;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Plenty : constant := 3.0;
   --  A pilot starts to save when it has less fuel than this many times what
   --  the trip usually takes

   Return_Margin : constant := 2.0;
   --  A fighter keeps this many times what it takes to go back

   Time_Price : constant := 0.25;
   --  The share of its fuel that a pilot spends to save the time that the
   --  trip usually takes. Without this the slowest way always seems best.

   Clearance     : constant := 6.0;
   New_Clearance : constant := 15.0;
   --  A path has to stay this far from the surface of all obstacles, and a
   --  new one further. A burn takes a while, so that the ship does not follow
   --  its plan exactly.

   Aim_Share : constant := 0.8;
   --  A path that passes the haven within this share of its radius is good

   Speed_Share : constant := 0.95;
   --  Pilots brake to this share of the speed at which they can stop there

   Least_Height : constant := 3.0;
   --  They have to be that slow before they are this close to the ground

   Smallest_Burn : constant := 0.3;
   --  In m/s. A pilot does not turn its ship for less.

   Small_Correction : constant := 1.0;
   --  In m/s. If this puts a ship back on its path, its pilot does not look
   --  for anything better.

   Retry_Time  : constant := 2.0;
   Coast_Check : constant := 1.0;
   Burn_Check  : constant := 0.5;
   --  Seconds before a pilot that found no way looks for one again, and
   --  before those that coast or burn work out their path again

   Turning_Time  : constant := 3.0;
   Longest_Brake : constant := 6.0;
   --  Seconds to turn around before braking, and those just before the haven
   --  in which a pilot looks all the time whether it has to brake yet

   Tick : constant := 1.0;
   --  How far to look ahead at once, in seconds

   type Path_Type is
      record
         Reaches : Boolean           := False;
         --  Whether it goes through the haven, and does not come too close to
         --  an obstacle before that
         Time    : Non_Negative_Real := 0.0;
         --  Until it gets there
         Excess  : Non_Negative_Real := 0.0;
         --  How much too fast it is there at best
         Finish  : Vector_3;
         --  Where it is after the longest time
      end record;

   function Path
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Haven    : Flock.Routes.Waypoint_Type;
      Velocity : Vector_3;
      Longest  : Positive_Real;
      Room     : Positive_Real := Clearance)
      return Path_Type;
   --  Where Boid would go with this Velocity in the next Longest seconds, if
   --  it did not use its engine. It hits anything that it does not stay Room
   --  metres away from.

   function Usual_Time
     (Boid  : Flock.Boids.Boid_Type;
      Haven : Flock.Routes.Waypoint_Type)
      return Positive_Real
   is (Real'Max
         (5.0, Norm (Haven.Position - Boid.Position)
               / Real'Max (1.0, Flock.Boids.Top_Speed (Boid))));
   --  How many seconds the rest of the trip takes in a straight line, for a
   --  pilot that does not save fuel

   function Has_Little
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Haven : Flock.Routes.Waypoint_Type)
      return Boolean
   is (World.Builds (Boid.Id).Speed_Left
       < Plenty * (2.0 * Flock.Boids.Top_Speed (Boid)
                   + Usual_Time (Boid, Haven)
                     * Norm (World.Gravity_At (Boid.Position))));
   --  Usually a pilot speeds up, slows down, and cancels gravity all the way

   procedure Aim
     (World  : World_Type'Class;
      Boid   : Flock.Boids.Boid_Type;
      Haven  : Flock.Routes.Waypoint_Type;
      Time   : Positive_Real;
      Room   : Positive_Real;
      Burn   : in out Vector_3;
      Cost   : out Non_Negative_Real;
      Is_Way : out Boolean);
   --  Improve Burn, a change of velocity, until it takes Boid to the haven in
   --  this Time. Is_Way is whether that worked. Cost is how much the velocity
   --  has to change in all, with braking.

   procedure Search
     (World : World_Type'Class;
      Boid  : in out Flock.Boids.Boid_Type;
      Haven : Flock.Routes.Waypoint_Type);
   --  Find the best way there and plan it, if there is one. That is one that
   --  does not take much fuel or time.

   ---------
   -- Aim --
   ---------

   procedure Aim
     (World  : World_Type'Class;
      Boid   : Flock.Boids.Boid_Type;
      Haven  : Flock.Routes.Waypoint_Type;
      Time   : Positive_Real;
      Room   : Positive_Real;
      Burn   : in out Vector_3;
      Cost   : out Non_Negative_Real;
      Is_Way : out Boolean)
   is
      Most_Tries  : constant := 8;
      Close       : constant Positive_Real := 0.1 * Haven.Radius;
      Nudge       : constant := 0.05;
      Longest_Try : constant := 10.0;
      --  The most that Burn changes at once, in m/s

      function Finish (Change : Vector_3) return Vector_3
      is (Path (World, Boid, Haven, Boid.Velocity + Change, Time).Finish);

      Miss : Vector_3 := Finish (Burn) - Haven.Position;
   begin
      for Try in 1 .. Most_Tries loop
         exit when Norm (Miss) <= Close;
         declare
            --  How the finish moves with each part of Burn
            X     : constant Vector_3 :=
                      (Finish (Burn + (Nudge, 0.0, 0.0))
                       - Haven.Position - Miss) / Nudge;
            Y     : constant Vector_3 :=
                      (Finish (Burn + (0.0, Nudge, 0.0))
                       - Haven.Position - Miss) / Nudge;
            Z     : constant Vector_3 :=
                      (Finish (Burn + (0.0, 0.0, Nudge))
                       - Haven.Position - Miss) / Nudge;
            Whole : constant Real := Dot (X, Cross (Y, Z));
         begin
            exit when abs Whole < 1.0E-6;
            Burn := @ - Clamp ((Dot (Miss, Cross (Y, Z)) / Whole,
                                Dot (X, Cross (Miss, Z)) / Whole,
                                Dot (X, Cross (Y, Miss)) / Whole),
                               Longest_Try);
            Miss := Finish (Burn) - Haven.Position;
         end;
      end loop;

      declare
         Result : constant Path_Type :=
                    Path (World, Boid, Haven, Boid.Velocity + Burn,
                          Time + Tick, Room);
      begin
         Is_Way := Result.Reaches;
         Cost := Norm (Burn) + Result.Excess;
      end;
   end Aim;

   -----------------
   -- Must_Return --
   -----------------

   function Must_Return
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is
      Index : constant Natural := World.Find (Boid.Home);
      Left  : constant Non_Negative_Real :=
                World.Builds (Boid.Id).Speed_Left;
   begin
      if Index = 0 then
         return False;
      end if;

      declare
         Carrier : Flock.Boids.Boid_Type renames World.Boids (Index);
         Gap     : constant Non_Negative_Real :=
                     Norm (Carrier.Position - Boid.Position);
         Speed   : constant Positive_Real :=
                     Real'Max
                       (1.0,
                        Real'Min
                          (Flock.Boids.Top_Speed (Boid),
                           Real_Functions.Sqrt
                             (Gap * Boid.Ship.Acceleration)));
         --  The most that it reaches on the way
      begin
         return Left < Return_Margin
           * (Norm (Boid.Velocity - Carrier.Velocity)
              + 2.0 * Speed
              + Norm (World.Gravity_At (Boid.Position)) * Gap / Speed);
      end;
   end Must_Return;

   ----------
   -- Path --
   ----------

   function Path
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Haven    : Flock.Routes.Waypoint_Type;
      Velocity : Vector_3;
      Longest  : Positive_Real;
      Room     : Positive_Real := Clearance)
      return Path_Type
   is
      Ghost  : Flock.Boids.Boid_Type := Boid;
      Time   : Non_Negative_Real := 0.0;
      Hits   : Boolean := False;
      --  Whether it comes too close to an obstacle, before the haven
      Result : Path_Type;
   begin
      Ghost.Velocity := Velocity;
      while Time < Longest loop
         declare
            Step   : constant Positive_Real := Real'Min (Tick, Longest - Time);
            Start  : constant Vector_3 := Ghost.Position;
            Middle : constant Vector_3 := Start + Ghost.Velocity * Step / 2.0;
         begin
            Ghost.Velocity := @ + World.Gravity_At (Middle) * Step;
            for I in 1 .. World.Obstacles.Last_Index loop
               declare
                  Obstacle : Flock.Obstacles.Obstacle_Type renames
                               World.Obstacles (I);
                  Density  : constant Non_Negative_Real :=
                               Flock.Obstacles.Air_Density (Obstacle, Middle);
               begin
                  if Density > 0.0 then
                     Flock.Boids.Apply_Drag
                       (Boid         => Ghost,
                        Air_Density  => Density,
                        Air_Velocity => Obstacle.Velocity,
                        Time_Step    => Step);
                  end if;
               end;
            end loop;
            Ghost.Position := Middle + Ghost.Velocity * Step / 2.0;
            Time := @ + Step;

            if Distance_To_Segment
                 (Start - Haven.Position, Ghost.Position - Haven.Position)
               <= Aim_Share * Haven.Radius
            then
               declare
                  Excess : constant Non_Negative_Real :=
                             Real'Max
                               (0.0, Norm (Ghost.Velocity)
                                     - Speed_Share * Haven.Max_Speed);
               begin
                  if not Result.Reaches then
                     Result.Reaches := True;
                     Result.Time := Time;
                     Result.Excess := Excess;
                  else
                     Result.Excess := Real'Min (@, Excess);
                  end if;
               end;
            end if;

            --  A haven can be close to the ground, but nobody can land there
            for I in 1 .. World.Obstacles.Last_Index loop
               if Norm (World.Obstacles (I).Position
                        + World.Obstacles (I).Velocity * Time
                        - Ghost.Position)
                 < World.Obstacles (I).Radius + Boid.Radius
                   + (if Result.Reaches then Least_Height else Room)
               then
                  if Result.Reaches then
                     Result.Reaches := not Hits;
                     Result.Finish := Ghost.Position;
                     return Result;
                  end if;
                  Hits := True;
               end if;
            end loop;
         end;
      end loop;
      Result.Reaches := @ and then not Hits;
      Result.Finish := Ghost.Position;
      return Result;
   end Path;

   ----------
   -- Plan --
   ----------

   procedure Plan
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is

      function Can_Save (Boid : Flock.Boids.Boid_Type) return Boolean
      is (World.Fighters.Contains (Boid.Team)
          and then World.Fighters (Boid.Team).Saves_Fuel
          and then World.Is_Haven (Boid.Team)
          and then Boid.Flight = Flock.Boids.Newtonian
          and then Boid.Home = 0
          and then not Boid.Inert
          and then not Boid.Retreating
          and then (Boid.Target = 0
                    or else World.Fighters (Boid.Team).Keeps_Course)
          and then not World.Is_Steered (Boid)
          and then World.Builds.Contains (Boid.Id));

      procedure Plan_One (Boid : in out Flock.Boids.Boid_Type);

      --------------
      -- Plan_One --
      --------------

      procedure Plan_One (Boid : in out Flock.Boids.Boid_Type) is
         Haven : constant Flock.Routes.Waypoint_Type := World.Goal (Boid.Team);
         Push  : constant Non_Negative_Real := Boid.Ship.Acceleration;
      begin
         Boid.Low_On_Fuel := @ or else Has_Little (World, Boid, Haven);
         if not Boid.Low_On_Fuel then
            return;
         elsif Boid.Coasting and then World.Time < Boid.Plan_At then
            if Boid.Burn /= Zero then
               Boid.Burn :=
                 @ - Boid.Attitude.Forward * (Boid.Engine * Time_Step);
            end if;
            return;
         end if;

         declare
            Longest : constant Positive_Real :=
                        2.0 * Usual_Time (Boid, Haven);
            Ahead   : constant Path_Type :=
                        Path (World, Boid, Haven, Boid.Velocity,
                              Real'Max (Longest,
                                        Boid.Arrive_At - World.Time + 5.0));
            Burn    : Vector_3 := Boid.Burn;
            Cost    : Non_Negative_Real;
            Is_Way  : Boolean;
         begin
            if Ahead.Reaches
              and then Ahead.Excess > 0.0
              and then Push > 0.0
              and then Ahead.Time
                       <= Turning_Time + Tick + Ahead.Excess / Push
            then
               Boid.Coasting := True;
               Boid.Burn :=
                 Normalise (Boid.Velocity) * (-Ahead.Excess - 1.0);
               return;
            elsif Boid.Coasting
              and then Norm (Boid.Burn) > Smallest_Burn
              and then Boid.Arrive_At > World.Time + Turning_Time
              and then Push > 0.0
            then
               --  Go on with what it was doing
               Aim (World, Boid, Haven, Boid.Arrive_At - World.Time,
                    Clearance, Burn, Cost, Is_Way);
               if Is_Way then
                  Boid.Burn := Burn;
                  Boid.Plan_At := World.Time + Burn_Check;
                  return;
               end if;
            end if;

            Boid.Burn := Zero;
            Boid.Coasting := Ahead.Reaches;
            if Boid.Coasting then
               Boid.Plan_At := World.Time
                 + (if Ahead.Time < 2.0 * Turning_Time + Longest_Brake then 0.0
                    else Coast_Check);
            elsif Push > 0.0
              and then World.Time >= Boid.Plan_At
            then
               Search (World, Boid, Haven);
            end if;
         end;
      end Plan_One;

   begin
      if World.Havens.Is_Empty then
         return;
      end if;
      for I in 1 .. World.Boids.Last_Index loop
         if Can_Save (World.Boids (I)) then
            declare
               Boid : Flock.Boids.Boid_Type := World.Boids (I);
            begin
               Plan_One (Boid);
               World.Boids (I) := Boid;
            end;
         elsif World.Boids (I).Coasting then
            World.Boids (I).Coasting := False;
         end if;
      end loop;
   end Plan;

   ------------
   -- Search --
   ------------

   procedure Search
     (World : World_Type'Class;
      Boid  : in out Flock.Boids.Boid_Type;
      Haven : Flock.Routes.Waypoint_Type)
   is
      Usual   : constant Positive_Real := Usual_Time (Boid, Haven);
      Offset  : constant Vector_3 := Haven.Position - Boid.Position;
      Down    : constant Vector_3 :=
                  Normalise (World.Gravity_At (Boid.Position));
      Level   : constant Vector_3 := Offset - Down * Dot (Offset, Down);
      Round   : constant Vector_3 :=
                  (if Norm (Level) > 0.01 * Norm (Offset) then Level
                   elsif Down = Zero then Offset
                   else Any_Perpendicular (Down));
      --  Which way to go round the body that attracts it most

      Shares  : constant array (1 .. 8) of Positive_Real :=
                  [0.5, 0.7, 0.85, 1.0, 1.2, 1.4, 1.7, 2.0];
      Left    : constant Non_Negative_Real :=
                  World.Builds (Boid.Id).Speed_Left;
      Least   : Non_Negative_Real := Real'Last;

      procedure Try (Guess : Vector_3; Time : Positive_Real);
      --  Guess is the velocity to begin with

      ---------
      -- Try --
      ---------

      procedure Try (Guess : Vector_3; Time : Positive_Real) is
         Burn   : Vector_3 := Guess - Boid.Velocity;
         Cost   : Non_Negative_Real;
         Is_Way : Boolean;
      begin
         Aim (World, Boid, Haven, Time, New_Clearance, Burn, Cost, Is_Way);
         if Is_Way
           and then Cost < Left
           and then Cost / Left + Time_Price * Time / Usual < Least
         then
            Least := Cost / Left + Time_Price * Time / Usual;
            Boid.Coasting := True;
            Boid.Burn := Burn;
            Boid.Arrive_At := World.Time + Time;
         end if;
      end Try;

   begin
      if Boid.Arrive_At > World.Time + Turning_Time then
         Try (Boid.Velocity, Boid.Arrive_At - World.Time);
      end if;
      for Share of Shares loop
         exit when Boid.Coasting and then Norm (Boid.Burn) < Small_Correction;
         Try (Boid.Velocity, Share * Usual);
         Try (Offset / (Share * Usual), Share * Usual);
         if Down /= Zero then
            Try (Normalise (Round) * Norm (Offset) * 1.2 / (Share * Usual),
                 Share * Usual);
         end if;
      end loop;
      Boid.Plan_At := World.Time
        + (if not Boid.Coasting then Retry_Time
           elsif Norm (Boid.Burn) > Smallest_Burn then Burn_Check
           else Coast_Check);
   end Search;

end Flock.Worlds.Saving;
