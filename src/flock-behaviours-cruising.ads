package Flock.Behaviours.Cruising is

   type Cruising_Behaviour is new Behaviour_Interface with
      record
         Speed         : Positive_Real;
         Response_Time : Positive_Real;
      end record;
   --  Speed up or slow down to Speed without changing direction, closing the
   --  difference over about Response_Time seconds. A boid that is not moving
   --  has no direction, and is left alone.

   overriding function Force
     (Behaviour : Cruising_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Cruising;
