package Flock.Behaviours.Cohesion is

   type Cohesion_Behaviour is new Behaviour_Interface with
      record
         Radius        : Positive_Real;
         Response_Time : Positive_Real;
      end record;
   --  Steer towards the centre of teammates within Radius that the boid pays
   --  attention to, as if attached to it by a spring: the acceleration is
   --  distance / Response_Time ** 2. Ships only do this with those of their
   --  own wing.

   overriding function Force
     (Behaviour : Cohesion_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Cohesion;
