with Ada.Containers.Vectors;

with Flock.Vectors;

package Flock.Obstacles is

   type Atmosphere_Type is
      record
         Surface_Density : Non_Negative_Real := 0.0;
         --  kg/m^3; zero if there is no atmosphere
         Scale_Height    : Positive_Real     := 1.0;
         --  Density falls by a factor of e for each Scale_Height climbed
         Height          : Non_Negative_Real := 0.0;
         --  There is no air at all above this altitude
      end record;

   type Obstacle_Type is
      record
         Id         : Obstacle_Id;
         Position   : Flock.Vectors.Vector_3;
         Velocity   : Flock.Vectors.Vector_3;
         Radius     : Positive_Real     := 1.0;
         Mu         : Non_Negative_Real := 0.0;
         --  Gravitational parameter (G * mass), m^3/s^2.
         --  Zero for bodies whose gravity is negligible.
         Atmosphere : Atmosphere_Type;
      end record;

   function Air_Density
     (Obstacle : Obstacle_Type;
      Position : Flock.Vectors.Vector_3)
      return Non_Negative_Real;
   --  Density of the obstacle's atmosphere at Position, kg/m^3

   package Obstacle_Vectors is
     new Ada.Containers.Vectors (Positive, Obstacle_Type);

end Flock.Obstacles;
