with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Behaviours.Goals is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   function Round_Bodies
     (Offset    : Vector_3;
      Position  : Vector_3;
      Clearance : Non_Negative_Real;
      World     : Flock.Worlds.World_Type'Class)
      return Vector_3;
   --  Where to go first from Position, to end up at Offset from it. This is
   --  Offset itself if no body with gravity is in the way.

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Goal_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
   begin
      if not World.Has_Goal (Boid.Team) then
         return Zero;
      end if;

      declare
         Speed  : constant Real :=
                    (if Boid.Flight in Flock.Boids.Ship_Flight
                     then Real'Min (Behaviour.Speed,
                                    Flock.Boids.Top_Speed (Boid))
                     else Behaviour.Speed);
         Direct : constant Vector_3 :=
                    World.Goal (Boid.Team).Position - Boid.Position;
         Offset : constant Vector_3 :=
                    (if Behaviour.Goes_Round
                     then Round_Bodies
                            (Direct, Boid.Position, Behaviour.Clearance, World)
                     else Direct);
         Wanted : constant Vector_3 :=
                    Clamp (Offset / Behaviour.Slowing_Distance, 1.0)
                    * Speed;
      begin
         return (Wanted - Boid.Velocity)
           * (Boid.Mass / Behaviour.Response_Time);
      end;
   end Force;

   ------------------
   -- Round_Bodies --
   ------------------

   function Round_Bodies
     (Offset    : Vector_3;
      Position  : Vector_3;
      Clearance : Non_Negative_Real;
      World     : Flock.Worlds.World_Type'Class)
      return Vector_3
   is
   begin
      for Body_Of_Mass of World.Obstacles when Body_Of_Mass.Mu > 0.0 loop
         declare
            Centre : constant Vector_3 := Body_Of_Mass.Position - Position;
            Room   : constant Positive_Real := Body_Of_Mass.Radius + Clearance;
            Down   : constant Vector_3 := Normalise (Centre);
            Aside  : constant Vector_3 := Offset - Down * Dot (Offset, Down);
            Way    : constant Vector_3 :=
                       (if Norm (Aside) > 0.01 then Normalise (Aside)
                        elsif Down = Zero then Zero
                        else Any_Perpendicular (Down));
            Sine   : constant Real :=
                       Real'Min (1.0, Room / Real'Max (1.0, Norm (Centre)));
            --  Of the angle between straight down and just past the body
         begin
            if Distance_To_Segment (-Centre, Offset - Centre) < Room then
               return (Way * Sine
                       + Down * Real_Functions.Sqrt (1.0 - Sine ** 2))
                 * Norm (Offset);
            end if;
         end;
      end loop;
      return Offset;
   end Round_Bodies;

end Flock.Behaviours.Goals;
