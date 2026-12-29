package Flock.Vectors is

   pragma Pure;

   type Vector_3 is
      record
         X, Y, Z : Real := 0.0;
      end record;

   type Vector_Array is array (Positive range <>) of Vector_3;

   Zero : constant Vector_3 := (0.0, 0.0, 0.0);

   function "+" (Left, Right : Vector_3) return Vector_3
   is (Left.X + Right.X, Left.Y + Right.Y, Left.Z + Right.Z);

   function "-" (Left, Right : Vector_3) return Vector_3
   is (Left.X - Right.X, Left.Y - Right.Y, Left.Z - Right.Z);

   function "-" (Right : Vector_3) return Vector_3
   is (-Right.X, -Right.Y, -Right.Z);

   function "*" (Left : Real; Right : Vector_3) return Vector_3
   is (Left * Right.X, Left * Right.Y, Left * Right.Z);

   function "*" (Left : Vector_3; Right : Real) return Vector_3
   is (Right * Left);

   function "/" (Left : Vector_3; Right : Real) return Vector_3
   is (Left.X / Right, Left.Y / Right, Left.Z / Right)
   with Pre => Right /= 0.0;

   function Dot (Left, Right : Vector_3) return Real
   is (Left.X * Right.X + Left.Y * Right.Y + Left.Z * Right.Z);

   function Cross (Left, Right : Vector_3) return Vector_3
   is (Left.Y * Right.Z - Left.Z * Right.Y,
       Left.Z * Right.X - Left.X * Right.Z,
       Left.X * Right.Y - Left.Y * Right.X);

   function Norm (V : Vector_3) return Non_Negative_Real;

   function Normalise (V : Vector_3) return Vector_3;
   --  Unit vector in the direction of V, or Zero if V is Zero

   function Any_Perpendicular (V : Vector_3) return Vector_3
   with Pre => V /= Zero;
   --  A unit vector at right angles to V; always the same one for a given V

   function Distance_To_Segment
     (Start, Finish : Vector_3)
      return Non_Negative_Real;
   --  Shortest distance from the origin to the line from Start to Finish

   type Segment_Type is
      record
         Start, Finish : Vector_3;
      end record;

   function Shortest_Between (Left, Right : Segment_Type) return Segment_Type;
   --  The shortest line from Left to Right. It starts on Left and finishes
   --  on Right. Either can be a single point.

   function Clamp
     (V       : Vector_3;
      Maximum : Non_Negative_Real)
      return Vector_3;
   --  V, shortened if necessary so that its norm does not exceed Maximum

end Flock.Vectors;
