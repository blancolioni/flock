with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Behaviours.Landing is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Landing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Index : constant Natural :=
                (if Boid.Returning then World.Find (Boid.Home) else 0);
   begin
      if Index = 0 then
         return Zero;
      end if;

      declare
         Carrier : constant Flock.Boids.Boid_Type := World.Boid (Index);
         Offset  : constant Vector_3 := Flock.Boids.Offset (Boid, Carrier);
         Gap     : constant Real :=
                     Real'Max
                       (0.0,
                        Norm (Offset) - Flock.Boids.Girth (Boid)
                        - Flock.Boids.Girth (Carrier) - Behaviour.Room);
         Speed   : constant Real :=
                     Real'Min
                       (Behaviour.Share * Flock.Boids.Top_Speed (Boid),
                        Behaviour.Touch_Down
                        + Real_Functions.Sqrt
                            (2.0 * Gap
                             * Acceleration (Boid, Behaviour.Braking)));
      begin
         return (Carrier.Velocity + Normalise (Offset) * Speed
                 - Boid.Velocity)
           * (Boid.Mass / Behaviour.Response_Time);
      end;
   end Force;

end Flock.Behaviours.Landing;
