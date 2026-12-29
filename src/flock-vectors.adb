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

   ----------------------
   -- Shortest_Between --
   ----------------------

   function Shortest_Between
     (Left, Right : Segment_Type)
      return Segment_Type
   is
      function Within (Value : Real) return Real
      is (Real'Max (0.0, Real'Min (1.0, Value)));

      L     : constant Vector_3 := Left.Finish - Left.Start;
      R     : constant Vector_3 := Right.Finish - Right.Start;
      Apart : constant Vector_3 := Left.Start - Right.Start;
      LL    : constant Real := Dot (L, L);
      RR    : constant Real := Dot (R, R);
      LR    : constant Real := Dot (L, R);
      LA    : constant Real := Dot (L, Apart);
      RA    : constant Real := Dot (R, Apart);
      Cross : constant Real := LL * RR - LR ** 2;

      On_Left, On_Right : Real := 0.0;
      --  How far along each segment, from 0 to 1
   begin
      if LL = 0.0 then
         On_Right := (if RR = 0.0 then 0.0 else Within (RA / RR));
      elsif RR = 0.0 then
         On_Left := Within (-LA / LL);
      else
         --  If they are parallel, any place is as good, so start at the
         --  beginning
         On_Left :=
           (if Cross <= 1.0E-12 * LL * RR then 0.0
            else Within ((LR * RA - LA * RR) / Cross));
         On_Right := (LR * On_Left + RA) / RR;
         if On_Right not in 0.0 .. 1.0 then
            On_Right := Within (On_Right);
            On_Left := Within ((LR * On_Right - LA) / LL);
         end if;
      end if;
      return (Left.Start + L * On_Left, Right.Start + R * On_Right);
   end Shortest_Between;

end Flock.Vectors;
