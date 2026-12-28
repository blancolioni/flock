with Flock.Obstacles;

package body Flock.Behaviours.Avoidance is

   use Flock.Vectors;

   Minimum_Time : constant := 1.0;
   --  Limits the acceleration wanted when an obstacle is very close

   function Acceleration
     (Behaviour : Avoidance_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Obstacle  : Flock.Obstacles.Obstacle_Type)
      return Vector_3;

   ------------------
   -- Acceleration --
   ------------------

   function Acceleration
     (Behaviour : Avoidance_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Obstacle  : Flock.Obstacles.Obstacle_Type)
      return Vector_3
   is
      --  Position and velocity relative to the obstacle
      Position : constant Vector_3 := Boid.Position - Obstacle.Position;
      Velocity : constant Vector_3 := Boid.Velocity - Obstacle.Velocity;
      Speed_2  : constant Real := Dot (Velocity, Velocity);

      Safe_Distance : constant Real :=
                        Obstacle.Radius + Boid.Radius + Behaviour.Clearance;

      --  When and where the boid will be closest to the obstacle
      Time    : constant Real :=
                  (if Speed_2 = 0.0 then 0.0
                   else Real'Max (0.0, -Dot (Position, Velocity) / Speed_2));
      Closest : constant Vector_3 := Position + Velocity * Time;
      Miss    : constant Real := Norm (Closest);

      --  Heading straight for the centre, any way round is as good
      Away : constant Vector_3 :=
               (if Miss > 1.0E-9 * Obstacle.Radius then Closest / Miss
                elsif Speed_2 > 0.0 then Any_Perpendicular (Velocity)
                else (1.0, 0.0, 0.0));
   begin
      if Norm (Position + Velocity * Real'Min (Time, Behaviour.Look_Ahead))
        >= Safe_Distance
      then
         return Zero;
      end if;

      --  Closest is at right angles to Velocity while the boid is getting
      --  closer, so this steers the boid without slowing it down.

      --  Constant acceleration a moves the boid by a * t ** 2 / 2
      return Away
        * (2.0 * (Safe_Distance - Miss)
           / Real'Max (Time, Minimum_Time) ** 2);
   end Acceleration;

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
      Total : Vector_3 := Zero;
   begin
      for Obstacle of World.Obstacles loop
         Total := @ + Acceleration (Behaviour, Boid, Obstacle);
      end loop;
      return Total * Boid.Mass;
   end Force;

end Flock.Behaviours.Avoidance;
