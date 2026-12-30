package body Flock.Worlds.Lines is

   use Flock.Vectors;

   Battle_Range : constant := 220.0;
   --  A little more than the reach of most turrets. A ship that fights from
   --  further away than that is in battle sooner.

   -------------
   -- Station --
   -------------

   function Station
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Gap   : Non_Negative_Real)
      return Station_Type
   is
      function Is_In_Line (Other : Flock.Boids.Boid_Type) return Boolean
      is (Other.Team = Boid.Team and then World.Keeps_Line (Other));

      Count, Enemies : Natural := 0;
      Middle, Enemy, Moving : Vector_3 := Zero;
      Longest        : Real := 0.0;
      Space          : Real := 0.0;
      First, Last    : Vector_3 := Zero;
      --  The positions of the ships with the lowest and the highest id
      Way, Axis      : Vector_3;
      Before         : Natural := 0;
      Near           : Boolean := False;
   begin
      if not World.Keeps_Line (Boid) then
         return (others => <>);
      end if;

      for Other of World.Boids loop
         if Is_In_Line (Other) then
            Count := @ + 1;
            Middle := @ + Other.Position;
            Space := Real'Max (@, 2.0 * Other.Radius + Gap);
            First := (if Count = 1 then Other.Position else @);
            Last := Other.Position;
         elsif World.Is_Fighter (Other.Team)
           and then not World.Are_Friends (Other.Team, Boid.Team)
           and then not Other.Inert
         then
            Enemies := @ + 1;
            Enemy := @ + Other.Position;
            Moving := @ + Other.Velocity;
            Near := @ or else Norm (Other.Position - Boid.Position)
                              <= Real'Max (Battle_Range,
                                           1.2 * Boid.Ship.Fights_At);
         end if;
      end loop;
      if Count < 2 or else Enemies = 0 then
         return (others => <>);
      end if;

      Middle := @ / Real (Count);
      if (for some Obstacle of World.Obstacles =>
            Obstacle.Mu > 0.0
            and then Distance_To_Segment
                       (Middle - Obstacle.Position,
                        Enemy / Real (Enemies) - Obstacle.Position)
                     < Obstacle.Radius)
      then
         return (others => <>);
      end if;
      Way := Normalise (Enemy / Real (Enemies) - Middle);

      --  Stretch the line the way that the ships are already furthest apart
      Axis := Zero;
      for Other of World.Boids loop
         if Is_In_Line (Other) then
            declare
               Offset : constant Vector_3 := Other.Position - Middle;
               Across : constant Vector_3 := Offset - Way * Dot (Offset, Way);
            begin
               if Norm (Across) > Longest then
                  Longest := Norm (Across);
                  Axis := Normalise (Across);
               end if;
            end;
         end if;
      end loop;
      if Axis = Zero then
         return (others => <>);
      elsif Dot (First - Last, Axis) < 0.0 then
         Axis := -Axis;
      end if;

      for Other of World.Boids loop
         if Is_In_Line (Other)
           and then Other.Id /= Boid.Id
           and then Dot (Other.Position - Boid.Position, Axis) < 0.0
         then
            Before := @ + 1;
         end if;
      end loop;
      return
        (Exists  => True,
         In_Battle => Near,
         Place   =>
           Middle
           + Axis * ((Real (Before) - Real (Count - 1) / 2.0) * Space),
         Way     => Way,
         Range_To_Enemy => Norm (Enemy / Real (Enemies) - Middle),
         Closing => Dot (Moving / Real (Enemies), Way),
         Heading => Axis);
   end Station;

end Flock.Worlds.Lines;
