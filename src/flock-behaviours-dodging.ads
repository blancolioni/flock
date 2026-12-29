package Flock.Behaviours.Dodging is

   type Dodging_Behaviour is new Behaviour_Interface with
      record
         Share : Positive_Real;
         --  The share of its acceleration to use
      end record;
   --  Run away from a missile that chases the boid, to stay ahead of it
   --  until it gives up. A boid that can shoot it down does that instead.

   overriding function Force
     (Behaviour : Dodging_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Dodging;
