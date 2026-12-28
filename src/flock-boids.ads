with Ada.Containers.Vectors;
with Ada.Numerics;

with Flock.Vectors;

package Flock.Boids is

   Full_Circle : constant := 2.0 * Ada.Numerics.Pi;

   type Senses_Type is
      record
         Field_Of_View : Positive_Real := Full_Circle;
         --  Angle of the cone that the boid can see, in radians, centred on
         --  its direction of travel. This only limits which teammates it
         --  follows: it notices obstacles and boids close by all around.
         Max_Teammates : Positive      := Positive'Last;
         --  The boid aligns and groups with this many of its teammates: the
         --  nearest ones that it can see
      end record;

   type Boid_Type is
      record
         Id         : Boid_Id;
         Team       : Team_Id           := 1;
         Mass       : Positive_Real     := 1.0;
         Max_Thrust : Non_Negative_Real := 0.0;
         Radius     : Non_Negative_Real := 0.0;
         Drag_Area  : Non_Negative_Real := 0.0;
         --  Drag coefficient * cross-sectional area, m^2
         Senses     : Senses_Type;
         Position   : Flock.Vectors.Vector_3;
         Velocity   : Flock.Vectors.Vector_3;
      end record;

   procedure Update
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real);
   --  Advance Boid by Time_Step seconds using semi-implicit Euler.
   --  Force is the thrust the boid wants, and is limited to Max_Thrust.
   --  Gravity is the gravitational acceleration at the boid's position.

   procedure Apply_Drag
     (Boid         : in out Boid_Type;
      Air_Density  : Non_Negative_Real;
      Air_Velocity : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real);
   --  Slow Boid towards Air_Velocity. This never overshoots, however long
   --  the time step is.

   package Boid_Vectors is
     new Ada.Containers.Vectors (Positive, Boid_Type);

end Flock.Boids;
