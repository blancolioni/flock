with Flock.Behaviours.Avoidance;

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
      begin
         Acceleration := @
           + Flock.Behaviours.Avoidance.Steer_Clear
               (Position      => -Offset,
                Velocity      => Boid.Velocity - Neighbour.Velocity,
                Safe_Distance =>
                  Boid.Radius + Neighbour.Radius + Behaviour.Clearance,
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
