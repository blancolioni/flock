package body Flock.Behaviours.Cruising is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Cruising_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity, World);
      use Flock.Vectors;
   begin
      return Normalise (Boid.Velocity)
        * ((Behaviour.Speed - Norm (Boid.Velocity))
           * Boid.Mass / Behaviour.Response_Time);
   end Force;

end Flock.Behaviours.Cruising;
