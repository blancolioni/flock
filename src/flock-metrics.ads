with Flock.Worlds;

package Flock.Metrics is

   function Polarisation
     (World : Flock.Worlds.World_Type'Class)
      return Non_Negative_Real;
   --  How far boids agree on their direction of travel: 1.0 if they are all
   --  going the same way, and near 0.0 if their directions are random.

   function Spread
     (World : Flock.Worlds.World_Type'Class)
      return Non_Negative_Real;
   --  Root mean square distance of boids from their centre, in metres

   function Group_Count
     (World : Flock.Worlds.World_Type'Class;
      Gap   : Positive_Real)
      return Natural;
   --  Number of separate groups of boids. Two boids belong to the same group
   --  if a chain of boids, each within Gap metres of the next, connects them.

end Flock.Metrics;
