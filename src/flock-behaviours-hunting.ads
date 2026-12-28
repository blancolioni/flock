package Flock.Behaviours.Hunting is

   type Hunting_Behaviour is new Behaviour_Interface with
      record
         Sight         : Positive_Real;
         Speed         : Positive_Real;
         Patrol_Speed  : Positive_Real;
         Response_Time : Positive_Real;
      end record;
   --  Chase the nearest prey that the boid can see within Sight, at Speed,
   --  aiming for where it will be. A hunter that sees no prey, or that is
   --  resting, goes back to its team's goal at Patrol_Speed.

   overriding function Force
     (Behaviour : Hunting_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Hunting;
