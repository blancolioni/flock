with Flock.Behaviours.Avoidance;
with Flock.Ships;

package body Flock.Behaviours.Passing is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Passing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Reaction     : constant Real := Flock.Boids.Reaction_Time (Boid);
      Acceleration : Vector_3 := Zero;

      procedure Add
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      ---------
      -- Add --
      ---------

      procedure Add
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real)
      is
         pragma Unreferenced (Distance);
         Both_Large : constant Boolean :=
                        Flock.Ships.Is_Large (Boid.Ship)
                        and then Flock.Ships.Is_Large (Neighbour.Ship);
         --  These keep clear of each other's whole length. The nearest parts
         --  of two ships that turn are forever somewhere else, and so is the
         --  best way around.
      begin
         if not Flock.Ships.Gives_Way (Boid.Ship, Neighbour.Ship)
           or else Lands_On (Boid, Neighbour)
         then
            return;
         end if;
         Acceleration := @
           + Flock.Behaviours.Avoidance.Steer_Clear
               (Position      =>
                  (if Both_Large then -Offset
                   else -Flock.Boids.Closest_Offset
                          (Boid, Neighbour,
                           Behaviour.Look_Ahead + Reaction)),
                Velocity      => Boid.Velocity - Neighbour.Velocity,
                Safe_Distance =>
                  (if Both_Large then Boid.Radius + Neighbour.Radius
                   else Flock.Boids.Girth (Boid)
                        + Flock.Boids.Girth (Neighbour))
                  + Behaviour.Clearance,
                Look_Ahead    => Behaviour.Look_Ahead,
                Reaction_Time => Reaction);
      end Add;

   begin
      World.For_Each_Neighbour
        (Boid,
         Behaviour.Max_Range + Boid.Radius + World.Largest_Radius,
         Add'Access);
      return Acceleration * Boid.Mass;
   end Force;

end Flock.Behaviours.Passing;
