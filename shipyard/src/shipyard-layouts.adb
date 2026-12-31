with Ada.Containers.Vectors;
with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships;

with Shipyard.Components;

package body Shipyard.Layouts is

   use type Flock.Real;

   use Flock.Vectors;
   use Shipyard.Components;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   package Fault_Vectors is
     new Ada.Containers.Vectors (Positive, Fault_Type);

   Outside_Share : constant := 1.1;
   --  The outside of a hull holds this many times the room inside. The rest
   --  is walls and frames.

   function Cube_Root (X : Flock.Non_Negative_Real) return Real
   is (if X = 0.0 then 0.0 else Real_Functions."**" (X, 1.0 / 3.0));

   function Proportions (Shape : Hull_Shape) return Vector_3
   is (case Shape is
          when Long      => (3.0, 1.0, 1.4),
          when Compact   => (1.0, 1.0, 1.0),
          when Dispersed => (4.0, 1.5, 2.0));

   function Plating
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Cubic_Metres;
   --  The volume of the armour of this hull

   function Full_Size
     (Volume : Cubic_Metres;
      Size   : Shipyard.Designs.Size_Type)
      return Vector_3
   is (if Size = Shipyard.Designs.Cube
       then (Cube_Root (Volume), Cube_Root (Volume), Cube_Root (Volume))
       elsif Size.X = 0.0 then (Volume / (Size.Y * Size.Z), Size.Y, Size.Z)
       elsif Size.Y = 0.0 then (Size.X, Volume / (Size.X * Size.Z), Size.Z)
       else (Size.X, Size.Y, Volume / (Size.X * Size.Y)));
   --  Size with the missing dimension

   function Flatten (V, Up : Vector_3) return Vector_3
   is ((if Up.X = 0.0 then V.X else 0.0),
       (if Up.Y = 0.0 then V.Y else 0.0),
       (if Up.Z = 0.0 then V.Z else 0.0));
   --  V without its part in the direction of Up, which is along an axis

   function Fits
     (Box  : Box_Type;
      Room : Vector_3)
      return Boolean
   is (abs Box.Centre.X + Box.Size.X / 2.0 <= Room.X / 2.0 + Tolerance
       and then abs Box.Centre.Y + Box.Size.Y / 2.0
                  <= Room.Y / 2.0 + Tolerance
       and then abs Box.Centre.Z + Box.Size.Z / 2.0
                  <= Room.Z / 2.0 + Tolerance);

   function Overlap (Left, Right : Box_Type) return Boolean
   is (abs (Left.Centre.X - Right.Centre.X)
         < (Left.Size.X + Right.Size.X) / 2.0 - Tolerance
       and then abs (Left.Centre.Y - Right.Centre.Y)
         < (Left.Size.Y + Right.Size.Y) / 2.0 - Tolerance
       and then abs (Left.Centre.Z - Right.Centre.Z)
         < (Left.Size.Z + Right.Size.Z) / 2.0 - Tolerance);

   -----------
   -- Boxes --
   -----------

   function Boxes (Design : Shipyard.Designs.Ship_Design) return Box_Array is

      function To_Box (Item : Shipyard.Designs.Item_Type) return Box_Type;

      ------------
      -- To_Box --
      ------------

      function To_Box (Item : Shipyard.Designs.Item_Type) return Box_Type is
         Outer : constant Vector_3 := Outside (Design, Item.Hull);
      begin
         if Item.Component.Kind = Armour then
            return (Zero, Outer);
         elsif Item.Component.Kind = Hull then
            declare
               Whole : constant Cubic_Metres := Outer.X * Outer.Y * Outer.Z;
               Left  : constant Real :=
                         Real'Max (0.0, Whole - Plating (Design, Item.Hull));
            begin
               return (Zero, Outer * Cube_Root (Left / Whole));
            end;
         elsif Is_Turret (Item.Component) then
            declare
               Side  : constant Real := Cube_Root (Volume (Item.Component));
               Up    : constant Vector_3 :=
                         Flock.Ships.Outward (Mount (Item.Component));
               Place : constant Vector_3 := Item.Position;
            begin
               return
                 (Centre =>
                    ((if Up.X = 0.0 then Place.X
                      else Up.X * (Outer.X + Side) / 2.0),
                     (if Up.Y = 0.0 then Place.Y
                      else Up.Y * (Outer.Y + Side) / 2.0),
                     (if Up.Z = 0.0 then Place.Z
                      else Up.Z * (Outer.Z + Side) / 2.0)),
                  Size   => (Side, Side, Side));
            end;
         else
            return (Item.Position,
                    Full_Size (Volume (Item.Component), Item.Size));
         end if;
      end To_Box;

      Items : constant Shipyard.Designs.Item_Array := Design.Items;
   begin
      return [for I in Items'Range => To_Box (Items (I))];
   end Boxes;

   -----------------
   -- Description --
   -----------------

   function Description
     (Design : Shipyard.Designs.Ship_Design;
      Fault  : Fault_Type)
      return String
   is
      List : constant Component_Array := Design.Components;
   begin
      return Description (List (Fault.First))
        & (if Fault.Second > 0
           then " overlaps " & Description (List (Fault.Second))
           elsif Is_Turret (List (Fault.First))
           then " does not fit on its side of the hull"
           else " sticks out of its hull");
   end Description;

   ------------
   -- Faults --
   ------------

   function Faults
     (Design : Shipyard.Designs.Ship_Design)
      return Fault_Array
   is
      Items  : constant Shipyard.Designs.Item_Array := Design.Items;
      Placed : constant Box_Array := Boxes (Design);
      Result : Fault_Vectors.Vector;

      function In_Ship (Index : Positive) return Box_Type
      is (Placed (Index).Centre + Hull_Centre (Design, Items (Index).Hull),
          Placed (Index).Size);

      function Is_Placed (Index : Positive) return Boolean
      is (Items (Index).Component.Kind not in Hull | Armour);

      function Can_Clash (Left, Right : Positive) return Boolean
      is (if Is_Placed (Left) and then Is_Placed (Right)
          then Is_Turret (Items (Left).Component)
               = Is_Turret (Items (Right).Component)
          elsif Is_Placed (Left)
          then Items (Right).Component.Kind = Hull
            and then Is_Turret (Items (Left).Component)
            and then Items (Left).Hull /= Items (Right).Hull
          else Is_Placed (Right)
            and then Can_Clash (Left => Right, Right => Left));
      --  What is inside a hull has to stay clear of the rest inside, and
      --  turrets of each other and of the other hulls

      function Has_Room (Index : Positive) return Boolean;

      --------------
      -- Has_Room --
      --------------

      function Has_Room (Index : Positive) return Boolean is
         Item : Shipyard.Designs.Item_Type renames Items (Index);
         Box  : Box_Type renames Placed (Index);
      begin
         if Is_Turret (Item.Component) then
            declare
               Up : constant Vector_3 :=
                      Flock.Ships.Outward (Mount (Item.Component));
               On : constant Box_Type :=
                      (Centre => Flatten (Box.Centre, Up),
                       Size   => Flatten (Box.Size, Up));
               --  Where it stands
            begin
               return Fits (On, Outside (Design, Item.Hull));
            end;
         else
            return Fits (Box, Inside (Design, Item.Hull));
         end if;
      end Has_Room;

   begin
      for I in Items'Range loop
         if Is_Placed (I) and then not Has_Room (I) then
            Result.Append (Fault_Type'(I, 0));
         end if;
         for J in I + 1 .. Items'Last loop
            if Can_Clash (I, J) and then Overlap (In_Ship (I), In_Ship (J))
            then
               Result.Append (Fault_Type'(I, J));
            end if;
         end loop;
      end loop;
      return [for I in 1 .. Result.Last_Index => Result (I)];
   end Faults;

   -----------------
   -- Hull_Centre --
   -----------------

   function Hull_Centre
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   is
      Bow : Real := Size (Design).X / 2.0;
   begin
      for I in 1 .. Hull - 1 loop
         Bow := @ - Outside (Design, I).X;
      end loop;
      return (Bow - Outside (Design, Hull).X / 2.0, 0.0, 0.0);
   end Hull_Centre;

   ------------
   -- Inside --
   ------------

   function Inside
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   is
      Space : constant Flock.Positive_Real := Room (Design.Hull (Hull));
      Left  : constant Cubic_Metres :=
                Real'Max (0.0, Space - Plating (Design, Hull));
   begin
      return Outside (Design, Hull)
        * Cube_Root (Left / (Space * Outside_Share));
   end Inside;

   -------------
   -- Outside --
   -------------

   function Outside
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   is
      Component : constant Component_Type := Design.Hull (Hull);
      Ratio     : constant Vector_3 := Proportions (Shape (Component));
   begin
      return Ratio
        * Cube_Root
            (Room (Component) * Outside_Share
             / (Ratio.X * Ratio.Y * Ratio.Z));
   end Outside;

   -------------
   -- Plating --
   -------------

   function Plating
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Cubic_Metres
   is
   begin
      return Sum : Cubic_Metres := 0.0 do
         for Component of Design.Contents (Hull) loop
            if Component.Kind = Armour then
               Sum := @ + Volume (Component);
            end if;
         end loop;
      end return;
   end Plating;

   ----------
   -- Size --
   ----------

   function Size
     (Design : Shipyard.Designs.Ship_Design)
      return Flock.Vectors.Vector_3
   is
   begin
      return Total : Vector_3 := Zero do
         for I in 1 .. Design.Hull_Count loop
            declare
               Next : constant Vector_3 := Outside (Design, I);
            begin
               Total := (Total.X + Next.X,
                         Real'Max (Total.Y, Next.Y),
                         Real'Max (Total.Z, Next.Z));
            end;
         end loop;
      end return;
   end Size;

end Shipyard.Layouts;
