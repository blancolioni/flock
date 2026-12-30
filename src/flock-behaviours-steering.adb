package body Flock.Behaviours.Steering is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Steering_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Behaviour, Gravity);
      use type Flock.Vectors.Vector_3;
   begin
      return
        (if World.Is_Steered (Boid)
         then (World.Orders (Boid).Velocity - Boid.Velocity)
              * (Boid.Mass / World.Orders (Boid).Steer_In)
         else Flock.Vectors.Zero);
   end Force;

end Flock.Behaviours.Steering;
