package Flock.Behaviours.Landing is

   type Landing_Behaviour is new Behaviour_Interface with
      record
         Share         : Positive_Real;
         --  Fly at most at this share of the top speed
         Braking       : Positive_Real;
         --  The share of the acceleration that the pilot counts on to slow
         --  down in time. Less than one leaves time to turn around.
         Room          : Non_Negative_Real;
         Touch_Down    : Positive_Real;
         --  The speed at which to come in, and how far from the hull to have
         --  slowed down to it
         Response_Time : Positive_Real;
      end record;
   --  Fly back to the nearest part of the carrier, and match its velocity. Do
   --  nothing unless the boid is returning to one.

   overriding function Force
     (Behaviour : Landing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Landing;
