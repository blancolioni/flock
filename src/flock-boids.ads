with Ada.Containers.Vectors;

with Flock.Vectors;

package Flock.Boids is

   type Boid_Type is
      record
         Id         : Boid_Id;
         Team       : Team_Id           := 1;
         Mass       : Positive_Real     := 1.0;
         Max_Thrust : Non_Negative_Real := 0.0;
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

   package Boid_Vectors is
     new Ada.Containers.Vectors (Positive, Boid_Type);

end Flock.Boids;
