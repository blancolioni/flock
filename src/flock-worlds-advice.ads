private package Flock.Worlds.Advice is

   --  What the computers of ships tell their pilots. This package tells the
   --  computers what they can know, and sees whether their orders make
   --  sense.

   procedure Ask
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real);
   --  Let the computer of this boid run for a step, and remember its orders.
   --  There are none if the ship has no computer that works. An order to
   --  attack anything but an enemy that the pilot knows of is left out.

   procedure Pass_On_Messages (World : in out World_Type'Class);
   --  Let computers find what others of their team have to say the next time
   --  that they are asked. Call this when all of them have been, so that it
   --  does not matter which is the first.

end Flock.Worlds.Advice;
