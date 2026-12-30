private package Flock.Worlds.Rocks is

   function Way_Out
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3;
   --  See Way_From_Rock. A ship can brake, or push sideways to pass. The
   --  pilot does whichever can wait longest, and starts when that is only
   --  just possible. Both take the thrust that is left, the time to turn the
   --  engine, and that the hull can touch the obstacle long before its middle
   --  gets there: the stern swings out when the bow turns away.

end Flock.Worlds.Rocks;
