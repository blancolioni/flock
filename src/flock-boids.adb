package body Flock.Boids is

   ------------
   -- Update --
   ------------

   procedure Update
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;
      Thrust : constant Vector_3 := Clamp (Force, Boid.Max_Thrust);
   begin
      --  The new velocity must be used to update the position: this is what
      --  keeps orbits from gaining energy.
      Boid.Velocity := @ + (Gravity + Thrust / Boid.Mass) * Time_Step;
      Boid.Position := @ + Boid.Velocity * Time_Step;
   end Update;

end Flock.Boids;
