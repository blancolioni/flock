package Flock.Worlds.Saving is

   --  How pilots save fuel, if that is the habit of their team

   procedure Plan
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Pilots that are on their way to a haven, and do not have much more
   --  fuel than the trip usually takes, look where they would go without
   --  using their engine. Gravity bends that path, and air slows them down.
   --  As long as it leads to the haven, they do nothing. Otherwise they look
   --  for the smallest change of velocity that leads there without hitting
   --  anything. If they would get there too fast, they brake at the last
   --  moment. This sets Coasting and Burn of their boids. Those that find no
   --  way fly on as usual, and try again later. Time_Step is how long ago
   --  they last did this: they do not work it all out again each time.

   function Must_Return
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether this fighter has hardly more fuel left than it needs to get
   --  back to its carrier

end Flock.Worlds.Saving;
