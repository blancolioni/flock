package body Flock.Boids is

   ----------------
   -- Apply_Drag --
   ----------------

   procedure Apply_Drag
     (Boid         : in out Boid_Type;
      Air_Density  : Non_Negative_Real;
      Air_Velocity : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real)
   is
      use Flock.Vectors;
      Relative : constant Vector_3 := Boid.Velocity - Air_Velocity;
      Slowing  : constant Non_Negative_Real :=
                   0.5 * Air_Density * Boid.Drag_Area * Norm (Relative)
                   * Time_Step / Boid.Mass;
   begin
      Boid.Velocity := Air_Velocity + Relative / (1.0 + Slowing);
   end Apply_Drag;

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
