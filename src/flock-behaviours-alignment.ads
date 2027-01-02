package Flock.Behaviours.Alignment is

   type Alignment_Behaviour is new Behaviour_Interface with
      record
         Radius        : Positive_Real;
         Response_Time : Positive_Real;
      end record;
   --  Match the mean velocity of teammates within Radius that the boid pays
   --  attention to, closing the difference over about Response_Time seconds.
   --  Ships only do this with those of their own wing.

   overriding function Force
     (Behaviour : Alignment_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Alignment;
