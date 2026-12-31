package Flock.Behaviours.Fleeing is

   type Fleeing_Behaviour is new Behaviour_Interface with
      record
         Pace          : Pace_Type;
         Response_Time : Positive_Real;
      end record;
   --  Fly away from the threat that the boid is alarmed about at Pace. The
   --  difference from the wanted velocity closes over about Response_Time
   --  seconds, or more slowly if the boid is not fully alarmed.
   --  A ship with Newtonian flight that leaves a battle for good flies faster
   --  than it can brake. If it has bands it flies at an angle, so that it can
   --  keep one of them between itself and the threat.

   overriding function Force
     (Behaviour : Fleeing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Fleeing;
