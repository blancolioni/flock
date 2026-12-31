package Flock.Worlds.Lines is

   --  The line of battle that ships with bands form if their team keeps one.
   --  It is square to the direction of the enemy, so that all of its ships
   --  can show a side without hiding behind each other. They approach side
   --  by side, and then all turn the same way. The line knows where every
   --  enemy is, however far away. While a planet is between them there is no
   --  line, and its ships find their own way around.
   --
   --  A team can also split into two lines, of the ships with odd and with
   --  even numbers. Each of them swings around the enemy, away from the
   --  other, until it is between them.

   type Station_Type is
      record
         Exists  : Boolean := False;
         --  Not for a ship that is not in a line with others, or if there is
         --  no enemy, or a planet in between
         In_Battle : Boolean := False;
         --  Whether an enemy is near enough to fire at
         Place   : Flock.Vectors.Vector_3;
         Way     : Flock.Vectors.Vector_3;
         Range_To_Enemy : Non_Negative_Real := 0.0;
         Closing : Real := 0.0;
         --  The direction and distance from the middle of the line to that of
         --  the enemy, and how fast the enemy goes that way
         Heading : Flock.Vectors.Vector_3;
         --  Where the ship belongs, and a unit vector along the line, or the
         --  way that it swings
         Swing   : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
         --  Which way the line goes around the enemy, square to Way, and at
         --  which share of the speed of its ships
         Stays_Out : Boolean := False;
         --  Whether it still has too far to swing to close in
      end record;

   function Station
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Gap   : Non_Negative_Real)
      return Station_Type;
   --  Gap is from the stern of one ship to the bow of the next. The middle of
   --  the line is where the middle of the ships is, and they stand in the
   --  order that needs the least flying. Enemies that they let go do not
   --  count.

end Flock.Worlds.Lines;
