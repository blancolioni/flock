with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships;

package body Flock.Behaviours.Evading is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Facing : constant := 0.95;
   --  The cosine of the angle at which a boid points at its attacker

   Turn : constant := 2.4;
   --  Radians from each direction to the next. This is close to the golden
   --  angle, so that directions do not soon repeat.

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Evading_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Line : constant Vector_3 := Normalise (Boid.Hit_From - Boid.Position);
   begin
      if World.Time - Boid.Last_Hit > Behaviour.Duration
        or else Line = Zero
        or else Flock.Ships.Is_Large (Boid.Ship)
        or else not World.May_Evade (Boid)
        or else (not Boid.Retreating
                 and then Boid.Target = Boid.Hit_By
                 and then (not Flock.Ships.Must_Aim (Boid.Ship)
                           or else Dot (Line, Boid.Attitude.Forward)
                                   > Facing))
      then
         return Zero;
      end if;

      declare
         Side  : constant Vector_3 := Any_Perpendicular (Line);
         Up    : constant Vector_3 := Cross (Line, Side);
         Count : constant Real :=
                   Real'Floor (World.Time / Behaviour.Change_Time)
                   + Real (Boid.Id);
         Angle : constant Real := Turn * Count;
      begin
         return (Side * Real_Functions.Cos (Angle)
                 + Up * Real_Functions.Sin (Angle))
           * (Acceleration (Boid, Behaviour.Share) * Boid.Mass);
      end;
   end Force;

end Flock.Behaviours.Evading;
