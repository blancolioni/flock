with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Obstacles is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   -----------------
   -- Air_Density --
   -----------------

   function Air_Density
     (Obstacle : Obstacle_Type;
      Position : Flock.Vectors.Vector_3)
      return Non_Negative_Real
   is
      use Flock.Vectors;
      Air : Atmosphere_Type renames Obstacle.Atmosphere;
   begin
      if Air.Surface_Density = 0.0 then
         return 0.0;
      end if;

      declare
         Altitude : constant Non_Negative_Real :=
                      Real'Max
                        (0.0,
                         Norm (Position - Obstacle.Position)
                         - Obstacle.Radius);
      begin
         return (if Altitude > Air.Height then 0.0
                 else Air.Surface_Density
                      * Real_Functions.Exp (-Altitude / Air.Scale_Height));
      end;
   end Air_Density;

end Flock.Obstacles;
