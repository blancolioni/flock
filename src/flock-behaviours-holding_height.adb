with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Obstacles;

package body Flock.Behaviours.Holding_Height is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Climb_Time : constant := 10.0;
   --  A boid that is too low tries to get back up in about this many seconds

   function Acceleration
     (Boid : Flock.Boids.Boid_Type)
      return Non_Negative_Real
   is (Boid.Max_Thrust / Boid.Mass);

   function Nearest_Body
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Flock.Obstacles.Obstacle_Type;
   --  The body with gravity whose surface is nearest, or one without gravity
   --  if there is none

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Holding_Height_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
   begin
      if not Is_Weak (Boid, World) then
         return Zero;
      end if;

      declare
         Planet : constant Flock.Obstacles.Obstacle_Type :=
                    Nearest_Body (Boid, World);
         Offset : constant Vector_3 := Boid.Position - Planet.Position;
         Up     : constant Vector_3 := Normalise (Offset);
         Limit  : constant Positive_Real := Acceleration (Boid);
         Lowest : constant Positive_Real :=
                    Real'Max
                      (Real_Functions.Sqrt
                         (Planet.Mu / (Behaviour.Share * Limit)),
                       Planet.Radius + Boid.Radius + Behaviour.Clearance);
         Height : constant Real := Norm (Offset) - Lowest;
         Climb  : constant Real :=
                    Dot (Boid.Velocity - Planet.Velocity, Up);
         Least  : constant Real :=
                    (if Height > 0.0
                     then -Real_Functions.Sqrt
                             (Limit * (1.0 - Behaviour.Share) * Height)
                     else -Height / Climb_Time);
         --  How fast it has to climb at least
      begin
         return (Up * (Real'Max (0.0, Least - Climb)
                         / Behaviour.Response_Time)
                 - Gravity) * Boid.Mass;
      end;
   end Force;

   -------------
   -- Is_Weak --
   -------------

   function Is_Weak
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Boolean
   is
      Planet : constant Flock.Obstacles.Obstacle_Type :=
                 Nearest_Body (Boid, World);
   begin
      return Acceleration (Boid) > 0.0
        and then Acceleration (Boid)
                 < 2.0 * Planet.Mu / Planet.Radius ** 2;
   end Is_Weak;

   ------------------
   -- Nearest_Body --
   ------------------

   function Nearest_Body
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Flock.Obstacles.Obstacle_Type
   is
      Least : Real := Real'Last;
   begin
      return Result : Flock.Obstacles.Obstacle_Type :=
        (Id => 1, Position | Velocity => Zero, others => <>)
      do
         for Obstacle of World.Obstacles loop
            declare
               Height : constant Real :=
                          Norm (Boid.Position - Obstacle.Position)
                          - Obstacle.Radius;
            begin
               if Obstacle.Mu > 0.0 and then Height < Least then
                  Least := Height;
                  Result := Obstacle;
               end if;
            end;
         end loop;
      end return;
   end Nearest_Body;

end Flock.Behaviours.Holding_Height;
