with Flock.Obstacles;
with Flock.Vectors;

package Flock.Gravity is

   type Gravity_Interface is interface;

   function Acceleration
     (Gravity   : Gravity_Interface;
      Position  : Flock.Vectors.Vector_3;
      Obstacles : Flock.Obstacles.Obstacle_Vectors.Vector)
      return Flock.Vectors.Vector_3
      is abstract;
   --  Gravitational acceleration at Position, m/s^2

   type Point_Mass_Gravity is new Gravity_Interface with null record;
   --  The sum of the attraction of every obstacle. Within an obstacle's
   --  radius, gravity falls linearly to zero at its centre, as it would
   --  for a body of uniform density.

   overriding function Acceleration
     (Gravity   : Point_Mass_Gravity;
      Position  : Flock.Vectors.Vector_3;
      Obstacles : Flock.Obstacles.Obstacle_Vectors.Vector)
      return Flock.Vectors.Vector_3;

   type Uniform_Gravity is new Gravity_Interface with
      record
         Field : Flock.Vectors.Vector_3;
      end record;
   --  The same acceleration everywhere

   overriding function Acceleration
     (Gravity   : Uniform_Gravity;
      Position  : Flock.Vectors.Vector_3;
      Obstacles : Flock.Obstacles.Obstacle_Vectors.Vector)
      return Flock.Vectors.Vector_3
   is (Gravity.Field);

end Flock.Gravity;
