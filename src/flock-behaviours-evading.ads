package Flock.Behaviours.Evading is

   type Evading_Behaviour is new Behaviour_Interface with
      record
         Share        : Positive_Real;
         --  The share of its acceleration to use
         Duration     : Positive_Real;
         --  Seconds after the last hit
         Change_Time  : Positive_Real;
         --  Seconds before going another way
      end record;
   --  After a hit, move sideways out of the line of fire, one way and then
   --  another. A boid that is itself pointing at the ship that hit it does
   --  not evade, but fights it out, and nor does one whose habits are against
   --  it: see May_Evade in Flock.Worlds.

   overriding function Force
     (Behaviour : Evading_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;

end Flock.Behaviours.Evading;
