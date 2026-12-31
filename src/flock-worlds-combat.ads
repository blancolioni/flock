private package Flock.Worlds.Combat is

   --  Fights between the teams that World's fighters belong to

   type Hash is mod 2 ** 64;

   function Chance
     (Seed : Hash)
      return Real;
   --  A number from 0 to 1 that seems random, but is always the same for the
   --  same Seed. Runs are repeatable, and shots do not disturb each other.

   function Is_Enemy
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type)
      return Boolean
   is (not World.Are_Friends (Boid.Team, Other.Team)
       and then World.Is_Fighter (Other.Team)
       and then not Other.Inert
       and then Other.Flight in Flock.Boids.Ship_Flight);
   --  Whether Other is a ship that Boid can attack

   function Knows_Of
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type;
      Offset      : Flock.Vectors.Vector_3)
      return Boolean;
   --  Whether the pilot of Boid knows where Other is, at Offset, if it is
   --  not too far away: it sees it, or was hit by it not long ago, and no
   --  obstacle hides it

   function Aim
     (World     : World_Type'Class;
      Boid      : Flock.Boids.Boid_Type;
      Time_Step : Positive_Real)
      return Flock.Vectors.Vector_3;
   --  The direction in which Boid should point its laser to hit its target
   --  at the end of the next step. Zero if it has no reason to aim: there is
   --  no target near enough, it is retreating, or it has a turret. A pilot
   --  who does not have to aim can turn the tougher end of the ship to the
   --  target instead, which may be the back. A computer can order any other
   --  direction.

   function Fears_Lance
     (World  : World_Type'Class;
      Boid   : Flock.Boids.Boid_Type;
      Margin : Non_Negative_Real)
      return Boolean;
   --  Whether Boid guards its walls, and is not further than Margin outside
   --  the reach of an enemy's lance, whether that can fire now or not

   function Is_In_Danger
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Other is an enemy whose lance reaches Boid, and can fire soon
   --  or now

   function Holds_Aim
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Boid should point its bow as Aim says, even if it cannot steer
   --  then. That is when its computer says so, or when a wave of missiles is
   --  on its way to a ship with bands, so that it should turn a side to it.

   function Roll
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Real;
   --  How far Boid should roll to bring more of its turrets to bear on its
   --  target, if it is the pilot's habit to do so, or as its computer says

   function Place_Along
     (Boid  : Flock.Boids.Boid_Type;
      Point : Flock.Vectors.Vector_3)
      return Real;
   --  Where Point is along the length of a large ship, from zero at the back
   --  to one at the front. Halfway for any other ship.

   procedure Fight
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Fire lasers, all at the same time, and remove ships that run out of
   --  energy. Then recharge the others, see which ones have to retreat or
   --  have escaped, and choose the target of each.

end Flock.Worlds.Combat;
