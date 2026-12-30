package body Flock.Behaviours.Avoidance is

   use Flock.Vectors;

   Minimum_Time : constant := 1.0;
   --  Limits the acceleration wanted when an obstacle is very close

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Avoidance_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      Reaction : constant Real := Flock.Boids.Reaction_Time (Boid);
      Way      : constant Vector_3 := World.Way_From_Rock (Boid);
      Total    : Vector_3 := Zero;
   begin
      if Way /= Zero then
         return Way * Boid.Max_Thrust;
      end if;

      for Obstacle of World.Obstacles loop
         Total := @
           + Steer_Clear
               (Position      => Boid.Position - Obstacle.Position,
                Velocity      => Boid.Velocity - Obstacle.Velocity,
                Safe_Distance =>
                  Obstacle.Radius + Boid.Radius + Behaviour.Clearance,
                Look_Ahead    => Behaviour.Look_Ahead,
                Reaction_Time => Reaction);
      end loop;
      return Total * Boid.Mass;
   end Force;

   -----------------
   -- Steer_Clear --
   -----------------

   function Steer_Clear
     (Position      : Flock.Vectors.Vector_3;
      Velocity      : Flock.Vectors.Vector_3;
      Safe_Distance : Positive_Real;
      Look_Ahead    : Positive_Real;
      Reaction_Time : Non_Negative_Real := 0.0)
      return Flock.Vectors.Vector_3
   is
      Speed_2 : constant Real := Dot (Velocity, Velocity);

      --  When the boid will be closest
      Time    : constant Real :=
                  (if Speed_2 = 0.0 then 0.0
                   else Real'Max (0.0, -Dot (Position, Velocity) / Speed_2));
   begin
      --  This is by far the most common, so see about it first
      if Norm (Position
               + Velocity * Real'Min (Time, Look_Ahead + Reaction_Time))
        >= Safe_Distance
      then
         return Zero;
      end if;

      declare
         Closest : constant Vector_3 := Position + Velocity * Time;
         Miss    : constant Real := Norm (Closest);

         --  Heading straight for the centre, any way round is as good
         Away    : constant Vector_3 :=
                     (if Miss > 1.0E-9 * Safe_Distance then Closest / Miss
                      elsif Speed_2 > 0.0 then Any_Perpendicular (Velocity)
                      else (1.0, 0.0, 0.0));
      begin
         --  Closest is at right angles to Velocity while the boid is getting
         --  closer, so this steers the boid without slowing it down.

         --  Constant acceleration a moves the boid by a * t ** 2 / 2
         return Away
           * (2.0 * (Safe_Distance - Miss)
              / Real'Max (Time - Reaction_Time, Minimum_Time) ** 2);
      end;
   end Steer_Clear;

end Flock.Behaviours.Avoidance;
