package body Flock.Behaviours.Fleeing is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Fleeing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity, World);
      use Flock.Vectors;
      Wanted : constant Vector_3 :=
                 Normalise (Boid.Position - Boid.Threat)
                 * Speed (Boid, Behaviour.Pace);
   begin
      return (Wanted - Boid.Velocity)
        * (Boid.Alarm * Boid.Mass / Behaviour.Response_Time);
   end Force;

end Flock.Behaviours.Fleeing;
