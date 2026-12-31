with Flock.Vectors;

with Shipyard.Designs;

package Shipyard.Layouts is

   --  Where the hulls and components of a ship are, in metres at full size.
   --  Hulls are boxes, one behind the other. Every other component is a box
   --  inside its hull, except that armour goes all around the hull and
   --  turrets stand on it.

   function Outside
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   with Pre => Hull <= Design.Hull_Count;
   --  Length, height and width of this hull, with its armour

   function Inside
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   with Pre => Hull <= Design.Hull_Count;
   --  The same for the box that its components have to fit in. Armour is the
   --  outer layer of a hull, so more of it leaves less room inside.

   function Hull_Centre
     (Design : Shipyard.Designs.Ship_Design;
      Hull   : Shipyard.Designs.Hull_Index)
      return Flock.Vectors.Vector_3
   with Pre => Hull <= Design.Hull_Count;
   --  From the centre of the ship

   function Size
     (Design : Shipyard.Designs.Ship_Design)
      return Flock.Vectors.Vector_3;
   --  Of all hulls together. Turrets are not included.

   type Box_Type is
      record
         Centre : Flock.Vectors.Vector_3;
         --  From the centre of its hull
         Size   : Flock.Vectors.Vector_3;
      end record;

   type Box_Array is array (Positive range <>) of Box_Type;

   function Boxes (Design : Shipyard.Designs.Ship_Design) return Box_Array;
   --  In the order of the components of Design

   type Fault_Type is
      record
         First  : Positive;
         Second : Natural := 0;
         --  Indexes of components. If there is a second one, they overlap.
         --  Otherwise the first does not fit in, or on, its hull.
      end record;

   type Fault_Array is array (Positive range <>) of Fault_Type;

   function Faults (Design : Shipyard.Designs.Ship_Design) return Fault_Array;

   function Description
     (Design : Shipyard.Designs.Ship_Design;
      Fault  : Fault_Type)
      return String;
   --  Such as "cargo overlaps fuel tank"

   Tolerance : constant := 0.01;
   --  Less than this does not count as a fault, so that designs can be
   --  written with two decimals

end Shipyard.Layouts;
