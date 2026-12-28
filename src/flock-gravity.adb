package body Flock.Gravity is

   ------------------
   -- Acceleration --
   ------------------

   overriding function Acceleration
     (Gravity   : Point_Mass_Gravity;
      Position  : Flock.Vectors.Vector_3;
      Obstacles : Flock.Obstacles.Obstacle_Vectors.Vector)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;
      Result : Vector_3 := Zero;
   begin
      for Obstacle of Obstacles loop
         declare
            Offset   : constant Vector_3 := Obstacle.Position - Position;
            Distance : constant Positive_Real :=
                         Real'Max (Norm (Offset), Obstacle.Radius);
         begin
            Result := @ + Offset * (Obstacle.Mu / Distance ** 3);
         end;
      end loop;
      return Result;
   end Acceleration;

end Flock.Gravity;
