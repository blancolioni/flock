with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Boids;
with Flock.Vectors;

package body Flock.Metrics is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   -----------------
   -- Group_Count --
   -----------------

   function Group_Count
     (World : Flock.Worlds.World_Type'Class;
      Gap   : Positive_Real)
      return Natural
   is
      Boids   : constant Flock.Boids.Boid_Vectors.Vector := World.Boids;
      Visited : array (1 .. Boids.Last_Index) of Boolean := [others => False];

      procedure Visit (Index : Positive);
      --  Mark the whole group that this boid belongs to

      -----------
      -- Visit --
      -----------

      procedure Visit (Index : Positive) is
      begin
         Visited (Index) := True;
         for Other in Visited'Range loop
            if not Visited (Other)
              and then Norm (Boids (Other).Position - Boids (Index).Position)
                       <= Gap
            then
               Visit (Other);
            end if;
         end loop;
      end Visit;

   begin
      return Count : Natural := 0 do
         for Index in Visited'Range loop
            if not Visited (Index) then
               Count := @ + 1;
               Visit (Index);
            end if;
         end loop;
      end return;
   end Group_Count;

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
