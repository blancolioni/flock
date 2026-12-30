with Flock.Worlds.Lines;

package body Flock.Behaviours.In_Line is

   Slowing_Distance : constant := 80.0;
   --  The line slows down over this distance before it gets to Stand_Off

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : In_Line_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Station : constant Flock.Worlds.Lines.Station_Type :=
                  Flock.Worlds.Lines.Station (World, Boid, Behaviour.Gap);
   begin
      if not Station.Exists then
         return Zero;
      end if;

      declare
         Speed : constant Non_Negative_Real := Flock.Boids.Top_Speed (Boid);
         Catch : constant Vector_3 :=
                   (Station.Place - Boid.Position)
                   * (1.0 / Behaviour.Closing_Time);
         Share : constant Real :=
                   Real'Max
                     (0.0, Real'Min
                        (1.0, (Station.Range_To_Enemy
                               - Real'Max (Behaviour.Stand_Off,
                                           World.Fights_At (Boid)))
                              / Slowing_Distance));
         Change : constant Vector_3 :=
                    Station.Way * (Station.Closing + Speed * Share)
                    + (if Norm (Catch) > Speed then Normalise (Catch) * Speed
                       else Catch)
                    - Boid.Velocity;
         Ahead  : constant Vector_3 :=
                    Station.Way * Dot (Change, Station.Way);
      begin
         return (if Station.In_Battle
                 then Ahead / Behaviour.Response_Time
                      + (Change - Ahead) / Behaviour.Steady_Time
                 else Change / Behaviour.Response_Time) * Boid.Mass;
      end;
   end Force;

end Flock.Behaviours.In_Line;
