package body Flock.Behaviours.Goals is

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
      use Flock.Vectors;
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
         Offset : constant Vector_3 :=
                    World.Goal (Boid.Team).Position - Boid.Position;
         Wanted : constant Vector_3 :=
                    Clamp (Offset / Behaviour.Slowing_Distance, 1.0)
                    * Speed;
      begin
         return (Wanted - Boid.Velocity)
           * (Boid.Mass / Behaviour.Response_Time);
      end;
   end Force;

end Flock.Behaviours.Goals;
