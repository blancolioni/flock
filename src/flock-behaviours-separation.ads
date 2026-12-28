package Flock.Behaviours.Separation is

   type Separation_Behaviour is new Behaviour_Interface with
      record
         Radius : Positive_Real;
      end record;
   --  Steer away from every boid within Radius, whatever its team.
   --  Each one contributes an acceleration of 1 m/s^2 at zero distance,
   --  falling linearly to nothing at Radius.

   overriding function Force
     (Behaviour : Separation_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Separation;
