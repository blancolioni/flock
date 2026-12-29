package body Flock.Behaviours.Escorting is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Escorting_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Count    : Natural := 0;
      Centre   : Vector_3 := Zero;
      Velocity : Vector_3 := Zero;
   begin
      if Boid.Retreating or else World.Find (Boid.Target) > 0 then
         return Zero;
      end if;

      for I in 1 .. World.Boid_Count loop
         if World.Boid (I).Team = Behaviour.Team then
            Count := @ + 1;
            Centre := @ + World.Boid (I).Position;
            Velocity := @ + World.Boid (I).Velocity;
         end if;
      end loop;
      if Count = 0 then
         return Zero;
      end if;

      declare
         Offset : constant Vector_3 := Centre / Real (Count) - Boid.Position;
         Far    : constant Real :=
                    Real'Max (0.0, Norm (Offset) / Behaviour.Distance - 1.0);
         Wanted : constant Vector_3 :=
                    Velocity / Real (Count)
                    + Normalise (Offset)
                      * (Real'Min (1.0, Far) * Speed (Boid, Behaviour.Pace));
      begin
         return (Wanted - Boid.Velocity)
           * (Boid.Mass / Behaviour.Response_Time);
      end;
   end Force;

end Flock.Behaviours.Escorting;
