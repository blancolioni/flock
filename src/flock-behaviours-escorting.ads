package Flock.Behaviours.Escorting is

   type Escorting_Behaviour is new Behaviour_Interface with
      record
         Team          : Team_Id;
         --  The team to protect
         Distance      : Positive_Real;
         --  Stay within this distance of its centre
         Pace          : Pace_Type;
         --  How much faster than that team to catch up with it
         Response_Time : Positive_Real;
      end record;
   --  Fly along with another team. A boid with a target attacks that
   --  instead, and one that retreats does neither. Does nothing if nobody
   --  of the other team is left.

   overriding function Force
     (Behaviour : Escorting_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Escorting;
