with Ada.Containers.Vectors;

with Flock.Vectors;

package Flock.Obstacles is

   type Obstacle_Type is
      record
         Id       : Obstacle_Id;
         Position : Flock.Vectors.Vector_3;
         Radius   : Positive_Real     := 1.0;
         Mu       : Non_Negative_Real := 0.0;
         --  Gravitational parameter (G * mass), m^3/s^2.
         --  Zero for bodies whose gravity is negligible.
      end record;

   package Obstacle_Vectors is
     new Ada.Containers.Vectors (Positive, Obstacle_Type);

end Flock.Obstacles;
