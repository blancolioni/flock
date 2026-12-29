package Flock.Behaviours.In_Line is

   type In_Line_Behaviour is new Behaviour_Interface with
      record
         Gap           : Non_Negative_Real;
         --  Between one ship and the next
         Stand_Off     : Non_Negative_Real;
         --  How far the middle of the line stays from that of the enemy,
         --  unless the design of the ship says that it fights further away
         Closing_Time  : Positive_Real;
         --  Seconds in which to make up for being out of place
         Response_Time : Positive_Real;
         Steady_Time   : Positive_Real;
         --  The response time when the enemy is near, and the ship should
         --  not turn away to use its engine
      end record;
   --  Fly to the boid's own place in a line of battle (see
   --  Flock.Worlds.Lines), while the line as a whole goes to Stand_Off. A
   --  ship in a line does not go after a target of its own.

   overriding function Force
     (Behaviour : In_Line_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.In_Line;
