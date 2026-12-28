with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Vectors is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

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
