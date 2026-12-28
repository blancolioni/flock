with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Vectors is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   -----------------------
   -- Any_Perpendicular --
   -----------------------

   function Any_Perpendicular (V : Vector_3) return Vector_3 is
      Smallest : constant Real :=
                   Real'Min (abs V.X, Real'Min (abs V.Y, abs V.Z));
      Axis     : constant Vector_3 :=
                   (if abs V.Z = Smallest then (0.0, 0.0, 1.0)
                    elsif abs V.Y = Smallest then (0.0, 1.0, 0.0)
                    else (1.0, 0.0, 0.0));
   begin
      return Normalise (Cross (Normalise (V), Axis));
   end Any_Perpendicular;

   -----------
   -- Clamp --
   -----------

   function Clamp
     (V       : Vector_3;
      Maximum : Non_Negative_Real)
      return Vector_3
   is
      Length : constant Non_Negative_Real := Norm (V);
   begin
      return (if Length <= Maximum then V else V * (Maximum / Length));
   end Clamp;

   -------------------------
   -- Distance_To_Segment --
   -------------------------

   function Distance_To_Segment
     (Start, Finish : Vector_3)
      return Non_Negative_Real
   is
      Path   : constant Vector_3 := Finish - Start;
      Length : constant Real := Dot (Path, Path);
      Along  : constant Real :=
                 (if Length = 0.0 then 0.0
                  else Real'Max
                    (0.0, Real'Min (1.0, -Dot (Start, Path) / Length)));
   begin
      return Norm (Start + Path * Along);
   end Distance_To_Segment;

   ----------
   -- Norm --
   ----------

   function Norm (V : Vector_3) return Non_Negative_Real is
   begin
      return Real_Functions.Sqrt (Dot (V, V));
   end Norm;

   ---------------
   -- Normalise --
   ---------------

   function Normalise (V : Vector_3) return Vector_3 is
      Length : constant Non_Negative_Real := Norm (V);
   begin
      return (if Length = 0.0 then Zero else V / Length);
   end Normalise;

end Flock.Vectors;
