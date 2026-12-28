package Flock.Behaviours.Passing is

   type Passing_Behaviour is new Behaviour_Interface with
      record
         Look_Ahead    : Positive_Real;
         Clearance     : Non_Negative_Real;
         Max_Range     : Positive_Real;
         --  Boids further away than this are ignored
         Reaction_Time : Non_Negative_Real := 0.0;
         --  See Flock.Behaviours.Avoidance.Steer_Clear
      end record;
   --  Steer around other boids, of any team, that the boid would pass within
   --  Clearance metres of in the next Look_Ahead seconds, if both kept their
   --  present velocity. Distances are between the surfaces of the boids.

   overriding function Force
     (Behaviour : Passing_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Passing;
