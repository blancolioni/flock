package Flock.Chances is

   pragma Pure;

   type Hash is mod 2 ** 64;

   function Chance
     (Seed : Hash)
      return Real;
   --  A number from 0 to 1 that seems random, but is always the same for the
   --  same Seed. Runs are repeatable, and shots do not disturb each other.

end Flock.Chances;
