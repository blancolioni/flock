package Flock.Behaviours.Steering is

   type Steering_Behaviour is new Behaviour_Interface with null record;
   --  Fly as the computer of the ship orders. Without such an order this does
   --  nothing. Avoiding a collision is up to other behaviours.

   overriding function Force
     (Behaviour : Steering_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Steering;
