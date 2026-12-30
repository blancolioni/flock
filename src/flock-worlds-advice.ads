private package Flock.Worlds.Advice is

   --  What the computers of ships tell their pilots. This package tells the
   --  computers what they can know, and sees whether their orders make
   --  sense.

   function Target
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real)
      return Boid_Id'Base;
   --  Let the computer of this boid run for a step, and see which target it
   --  orders. Zero leaves the choice to the pilot: because the program does,
   --  because the ship has no computer that works, or because the order is
   --  not for an enemy that the pilot knows of.

end Flock.Worlds.Advice;
