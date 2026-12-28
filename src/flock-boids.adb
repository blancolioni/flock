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

   -----------
   -- Board --
   -----------

   procedure Board
     (Boid : in out Boid_Type;
      Ship : Flock.Ships.Ship_Type)
   is
      use Flock.Vectors;
      Speed : constant Real :=
                Real'Max (Ship.Min_Speed,
                          Real'Min (Norm (Boid.Velocity), Ship.Max_Speed));
   begin
      Boid.Flight := Classic;
      Boid.Ship := Ship;
      Boid.Radius := Ship.Radius;
      Boid.Max_Thrust := Boid.Mass * Ship.Acceleration;
      Boid.Attitude := Flock.Ships.Level (Boid.Velocity);
      Boid.Velocity := Boid.Attitude.Forward * Speed;
   end Board;

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;
      Speed : Non_Negative_Real := Norm (Boid.Velocity);
   begin
      Flock.Ships.Fly
        (Ship      => Boid.Ship,
         Attitude  => Boid.Attitude,
         Speed     => Speed,
         Controls  =>
           Flock.Ships.Steer
             (Ship         => Boid.Ship,
              Attitude     => Boid.Attitude,
              Speed        => Speed,
              Acceleration => Clamp (Force, Boid.Max_Thrust) / Boid.Mass,
              Time_Step    => Time_Step),
         Time_Step => Time_Step);
      Boid.Velocity := Boid.Attitude.Forward * Speed;
      Boid.Position := @ + Boid.Velocity * Time_Step;
   end Fly;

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
