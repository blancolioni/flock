with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Worlds.Lines is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Wide_Enough : constant := 2.1;
   --  Two lines swing until the angle between them, as the enemy sees it,
   --  is this large, in radians. That is 120 degrees.

   In_Place : constant := 1.3;
   --  From this angle on, about 75 degrees, they close in meanwhile. The
   --  enemy moves too, so that they may never get all the way.

   Slowing_Angle : constant := 0.4;
   --  They slow down over this angle before they get there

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
      Splits : constant Boolean :=
                 World.Is_Fighter (Boid.Team)
                 and then World.Fighters (Boid.Team).Splits;

      function Is_In_Line (Other : Flock.Boids.Boid_Type) return Boolean
      is (Other.Team = Boid.Team
          and then World.Keeps_Line (Other)
          and then (not Splits or else Other.Id mod 2 = Boid.Id mod 2));

      Angle          : Real := 0.0;
      --  Between the two lines, as the enemy sees them

      function Swing_Away return Vector_3;
      --  Which way to go around the enemy, away from the other line

      Count, Enemies : Natural := 0;
      Middle, Enemy, Moving : Vector_3 := Zero;
      Longest        : Real := 0.0;
      Space          : Real := 0.0;
      First, Last    : Vector_3 := Zero;
      --  The positions of the ships with the lowest and the highest id
      Way, Axis      : Vector_3;
      Before         : Natural := 0;
      Near           : Boolean := False;
      Partners       : Natural := 0;
      Other_Middle   : Vector_3 := Zero;
      --  Of the other line of this team, if there are two

      ----------------
      -- Swing_Away --
      ----------------

      function Swing_Away return Vector_3 is
         From_Enemy : constant Vector_3 :=
                        Other_Middle / Real (Partners)
                        - Enemy / Real (Enemies);
         Theirs     : constant Vector_3 := Normalise (From_Enemy);
         Across     : constant Vector_3 := Theirs - Way * Dot (Theirs, Way);
         Share      : Real;
      begin
         Angle := Real_Functions.Arctan
           (Y => Norm (Across), X => -Dot (Theirs, Way));
         Share := Real'Max
           (0.0, Real'Min (1.0, (Wide_Enough - Angle) / Slowing_Angle));
         return
           (if Share = 0.0 then Zero
            elsif Norm (Across) > 0.05 then Normalise (Across) * (-Share)
            elsif Boid.Id mod 2 = 0 then Any_Perpendicular (Way)
            else -Any_Perpendicular (Way));
      end Swing_Away;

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
         elsif Other.Team = Boid.Team and then World.Keeps_Line (Other) then
            Partners := @ + 1;
            Other_Middle := @ + Other.Position;
         elsif World.Is_Fighter (Other.Team)
           and then not World.Are_Friends (Other.Team, Boid.Team)
           and then not Other.Inert
           and then not World.Is_Let_Go (Other)
         then
            Enemies := @ + 1;
            Enemy := @ + Other.Position;
            Moving := @ + Other.Velocity;
            Near := @ or else Norm (Other.Position - Boid.Position)
                              <= Real'Max (Battle_Range,
                                           1.2 * Boid.Ship.Fights_At);
         end if;
      end loop;
      if Enemies = 0 or else (Count < 2 and then Partners = 0) then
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
      if Axis = Zero and then Count = 1 then
         Axis := Any_Perpendicular (Way);
      elsif Axis = Zero then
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
      declare
         Swing : constant Vector_3 :=
                   (if Partners > 0 then Swing_Away else Zero);
      begin
         return
           (Exists  => True,
            In_Battle => Near,
            Place   =>
              Middle
              + Axis * ((Real (Before) - Real (Count - 1) / 2.0) * Space),
            Way     => Way,
            Range_To_Enemy => Norm (Enemy / Real (Enemies) - Middle),
            Closing => Dot (Moving / Real (Enemies), Way),
            Heading => (if Swing = Zero then Axis else Normalise (Swing)),
            Swing   => Swing,
            Stays_Out => Partners > 0 and then Angle < In_Place);
      end;
   end Station;

end Flock.Worlds.Lines;
