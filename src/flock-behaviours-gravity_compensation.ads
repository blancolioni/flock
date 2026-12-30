with Flock.Behaviours.Holding_Height;

package Flock.Behaviours.Gravity_Compensation is

   type Gravity_Compensation_Behaviour is
     new Behaviour_Interface with
      record
         Leaves_Weak : Boolean := False;
         --  Do nothing for boids that Holding_Height looks after
      end record;
   --  Push against gravity. With a weight of 1.0 this cancels gravity
   --  exactly, as long as the boid has enough thrust.

   overriding function Force
     (Behaviour : Gravity_Compensation_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is (if Behaviour.Leaves_Weak
         and then Holding_Height.Is_Weak (Boid, World)
       then Flock.Vectors.Zero
       else Flock.Vectors."*" (-Boid.Mass, Gravity));

end Flock.Behaviours.Gravity_Compensation;
