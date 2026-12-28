package Flock is

   pragma Pure;

   type Real is new Long_Float;
   --  All quantities are in SI units

   subtype Non_Negative_Real is Real range 0.0 .. Real'Last;

   subtype Positive_Real is Real range Real'Succ (0.0) .. Real'Last;

   Gravitational_Constant : constant := 6.674_30E-11;

   type Boid_Id is new Positive;

   type Obstacle_Id is new Positive;

   type Team_Id is new Positive;

end Flock;
