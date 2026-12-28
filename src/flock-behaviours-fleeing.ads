package Flock.Behaviours.Fleeing is

   type Fleeing_Behaviour is new Behaviour_Interface with
      record
         Speed         : Positive_Real;
         Response_Time : Positive_Real;
      end record;
   --  Fly away from the threat that the boid is alarmed about at Speed. The
   --  difference from the wanted velocity closes over about Response_Time
   --  seconds, or more slowly if the boid is not fully alarmed.

   overriding function Force
     (Behaviour : Fleeing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Fleeing;
