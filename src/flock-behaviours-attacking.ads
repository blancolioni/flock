package Flock.Behaviours.Attacking is

   type Attacking_Behaviour is new Behaviour_Interface with
      record
         Share         : Positive_Real;
         --  The share of the top speed of its ship to fly at
         Patrol_Speed  : Positive_Real;
         Stand_Off     : Non_Negative_Real;
         --  Slow down as the gap to the target gets smaller than this
         Break_Off     : Non_Negative_Real;
         --  A ship with classic flight that has passed its target flies on
         --  until the gap is this large, and only then turns back
         Response_Time : Positive_Real;
         Steady_Time   : Positive_Real;
         --  The response time of a ship with Newtonian flight in reach of
         --  its target. This is longer, because it cannot aim while it turns
         --  to use its engine.
         Escorts       : Team_Id'Base := 0;
         --  A large ship does not leave this team, if there is one, to fly to
         --  a target. Its turrets can fire at what comes near.
      end record;
   --  Fly to where the boid's laser can hit its target. A ship with classic
   --  flight has to fly straight at the target to aim, and slows down to do
   --  so for longer. One with Newtonian flight matches the velocity of the
   --  target, which leaves it free to point its laser. Avoiding a collision
   --  is up to other behaviours. A boid without a target flies to its team's
   --  goal at Patrol_Speed. One that retreats does neither. It stops if its
   --  target is one that it has to let go.

   overriding function Force
     (Behaviour : Attacking_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Attacking;
