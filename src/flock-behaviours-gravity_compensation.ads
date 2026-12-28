package Flock.Behaviours.Gravity_Compensation is

   type Gravity_Compensation_Behaviour is
     new Behaviour_Interface with null record;
   --  Push against gravity. With a weight of 1.0 this cancels gravity
   --  exactly, as long as the boid has enough thrust.

   overriding function Force
     (Behaviour : Gravity_Compensation_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is (Flock.Vectors."*" (-Boid.Mass, Gravity));

end Flock.Behaviours.Gravity_Compensation;
