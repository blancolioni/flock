package Flock.Behaviours.Holding_Height is

   function Is_Weak
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Boolean;
   --  Whether Boid can fly, but has less than twice the acceleration that it
   --  takes to stay up at the surface of the nearest body with gravity. Such
   --  a boid cannot dive and pull up in time.

   type Holding_Height_Behaviour is new Behaviour_Interface with
      record
         Share         : Positive_Real;
         Clearance     : Non_Negative_Real;
         Response_Time : Positive_Real;
      end record;
   --  Stay up, for boids that are weak. They cancel gravity, and stay above
   --  the height where that takes this Share of their thrust, and at least
   --  Clearance metres above the surface. They sink towards it no faster
   --  than they can stop with half of the thrust that is left.

   overriding function Force
     (Behaviour : Holding_Height_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Holding_Height;
