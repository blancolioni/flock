with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Behaviours.Fleeing is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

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
      pragma Unreferenced (Gravity);
      use Flock.Vectors;
      use type Flock.Boids.Flight_Model;

      Hurry   : constant := 4.0;
      --  How many times as fast it leaves
      Angle   : constant := 0.5;
      --  The cosine of the angle between its way and straight away

      Leaves  : constant Boolean :=
                  Boid.Flight = Flock.Boids.Newtonian
                  and then World.Is_Leaving (Boid);
      Away    : constant Vector_3 :=
                  Normalise (Boid.Position - Boid.Threat);
      Ahead   : constant Vector_3 := Boid.Attitude.Forward;
      Across  : constant Vector_3 :=
                  Normalise (Ahead - Away * Dot (Ahead, Away));
      Way     : constant Vector_3 :=
                  (if Leaves and then Boid.Ship.Has_Bands
                   then Normalise
                     (Away * Angle
                      + Across * Real_Functions.Sqrt (1.0 - Angle ** 2))
                   else Away);
      Wanted  : constant Vector_3 :=
                  Way * (Speed (Boid, Behaviour.Pace)
                         * (if Leaves then Hurry else 1.0));
   begin
      return (Wanted - Boid.Velocity)
        * (Boid.Alarm * Boid.Mass / Behaviour.Response_Time);
   end Force;

end Flock.Behaviours.Fleeing;
