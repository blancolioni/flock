with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Boids;
with Flock.Vectors;

package body Flock.Metrics is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   ------------------
   -- Polarisation --
   ------------------

   function Polarisation
     (World : Flock.Worlds.World_Type'Class)
      return Non_Negative_Real
   is
      Total : Vector_3 := Zero;
   begin
      if World.Boid_Count = 0 then
         return 0.0;
      end if;

      for Boid of World.Boids loop
         Total := @ + Normalise (Boid.Velocity);
      end loop;
      return Norm (Total) / Real (World.Boid_Count);
   end Polarisation;

   ------------
   -- Spread --
   ------------

   function Spread
     (World : Flock.Worlds.World_Type'Class)
      return Non_Negative_Real
   is
      Boids  : constant Flock.Boids.Boid_Vectors.Vector := World.Boids;
      Centre : Vector_3 := Zero;
      Total  : Real     := 0.0;
   begin
      if Boids.Is_Empty then
         return 0.0;
      end if;

      for Boid of Boids loop
         Centre := @ + Boid.Position / Real (World.Boid_Count);
      end loop;
      for Boid of Boids loop
         Total := @ + Norm (Boid.Position - Centre) ** 2;
      end loop;
      return Real_Functions.Sqrt (Total / Real (World.Boid_Count));
   end Spread;

end Flock.Metrics;
