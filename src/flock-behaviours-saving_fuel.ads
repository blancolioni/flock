package Flock.Behaviours.Saving_Fuel is

   type Saving_Fuel_Behaviour is new Behaviour_Interface with
      record
         Response_Time : Positive_Real;
      end record;
   --  Make the change of velocity that the boid has planned to reach its
   --  haven, if it coasts to save fuel. The change is made over about
   --  Response_Time seconds, or as fast as the engine can. Most of the time
   --  there is none to make.

   overriding function Force
     (Behaviour : Saving_Fuel_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is (if Boid.Coasting
       then Flock.Vectors."*"
              (Boid.Mass / Behaviour.Response_Time, Boid.Burn)
       else Flock.Vectors.Zero);

end Flock.Behaviours.Saving_Fuel;
