package Flock.Behaviours.Goals is

   type Goal_Behaviour is new Behaviour_Interface with
      record
         Speed            : Positive_Real;
         Slowing_Distance : Positive_Real;
         Response_Time    : Positive_Real;
         Goes_Round       : Boolean           := False;
         Clearance        : Non_Negative_Real := 0.0;
         --  Whether to go round bodies with gravity that are in the way, and
         --  how far from their surface
      end record;
   --  Fly to the present waypoint of the boid's team at Speed, or as fast
   --  as its ship can if that is slower. It slows down within
   --  Slowing_Distance so as to stop there. The difference from the wanted
   --  velocity closes over about Response_Time seconds. Does nothing if the
   --  team has no route.

   overriding function Force
     (Behaviour : Goal_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Goals;
