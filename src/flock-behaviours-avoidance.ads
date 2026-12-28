package Flock.Behaviours.Avoidance is

   function Steer_Clear
     (Position      : Flock.Vectors.Vector_3;
      Velocity      : Flock.Vectors.Vector_3;
      Safe_Distance : Positive_Real;
      Look_Ahead    : Positive_Real;
      Reaction_Time : Non_Negative_Real := 0.0)
      return Flock.Vectors.Vector_3;
   --  The acceleration that a boid needs to pass something at
   --  Safe_Distance, or Zero if it will do so anyway in the next Look_Ahead
   --  seconds. Position and Velocity are those of the boid relative to it.
   --  A boid that needs Reaction_Time seconds before it can steer looks that
   --  much further ahead, and steers harder in the time that it has left.

   type Avoidance_Behaviour is new Behaviour_Interface with
      record
         Look_Ahead    : Positive_Real;
         Clearance     : Non_Negative_Real;
         Reaction_Time : Non_Negative_Real := 0.0;
         --  See Steer_Clear
      end record;
   --  Steer around obstacles that the boid would pass within Clearance
   --  metres of in the next Look_Ahead seconds, if both kept their present
   --  velocity. The prediction ignores gravity, so this works best together
   --  with gravity compensation.

   overriding function Force
     (Behaviour : Avoidance_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Avoidance;
