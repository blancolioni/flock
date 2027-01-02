with Flock.Vectors;

with Shipyard.Components;

private with Ada.Containers.Vectors;
private with Ada.Strings.Unbounded;

package Shipyard.Designs is

   --  A ship as its designer sees it: a list of components. Hulls follow each
   --  other from the bow to the stern, and every other component is in the
   --  last hull before it in the list. The designer says where in that hull
   --  it is (see Shipyard.Layouts for how that works out).

   use type Shipyard.Components.Component_Kind;

   function Is_Name (Name : String) return Boolean
   is (Name'Length > 0
       and then (for all Ch of Name =>
                   Ch in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | ' ' | '-'));

   type Ship_Design is tagged private;

   function Create
     (Name : String)
      return Ship_Design
   with Pre => Is_Name (Name);

   subtype Size_Type is Flock.Vectors.Vector_3;
   --  Length, height and width in metres. Zero is a dimension that follows
   --  from the others and the volume of the component.

   Cube : constant Size_Type := (0.0, 0.0, 0.0);

   function Is_Size (Size : Size_Type) return Boolean;
   --  Whether Size is Cube, or has exactly one dimension to work out

   function Is_Inside
     (Component : Shipyard.Components.Component_Type)
      return Boolean
   is (Component.Kind not in Shipyard.Components.Hull
                           | Shipyard.Components.Armour
       and then not Shipyard.Components.Is_Turret (Component));
   --  Whether it is a box inside a hull, and can have a size

   procedure Add
     (Design    : in out Ship_Design;
      Component : Shipyard.Components.Component_Type;
      Position  : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Size      : Size_Type              := Cube)
   with Pre'Class =>
     (Design.Hull_Count > 0
      or else Component.Kind = Shipyard.Components.Hull)
     and then Is_Size (Size)
     and then (Is_Inside (Component)
               or else Flock.Vectors."=" (Size, Cube));
   --  Position is that of its centre: metres forward, up and right of the
   --  centre of its hull. A turret stands on the hull, so for that the
   --  distance in the direction of its mount does not matter. Hulls and
   --  armour ignore it.

   function Name (Design : Ship_Design) return String;

   function Components
     (Design : Ship_Design)
      return Shipyard.Components.Component_Array;

   type Item_Type is
      record
         Component : Shipyard.Components.Component_Type;
         Position  : Flock.Vectors.Vector_3;
         Size      : Size_Type;
         Hull      : Positive := 1;
         --  Which hull it is, or is in
      end record;

   type Item_Array is array (Positive range <>) of Item_Type;

   function Items (Design : Ship_Design) return Item_Array;
   --  As they were added, in the same order as Components

   function Hull_Count (Design : Ship_Design) return Natural;

   subtype Hull_Index is Positive;

   function Hull
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Shipyard.Components.Component_Type
   with Pre'Class => Index <= Design.Hull_Count;

   function Contents
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Shipyard.Components.Component_Array
   with Pre'Class => Index <= Design.Hull_Count;
   --  What is in this hull, without the hull itself

   function Used
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Cubic_Metres
   with Pre'Class => Index <= Design.Hull_Count;
   --  The volume of the contents of this hull

   function Mass (Design : Ship_Design) return Tonnes;
   --  With full tanks

   function Cost (Design : Ship_Design) return Credits;

   subtype Light_Years is Flock.Non_Negative_Real;

   function Jump_Range (Design : Ship_Design) return Light_Years;
   --  How far it can jump at once, with full tanks and all of its cargo:
   --  1 light year for each 10% of its mass that is jump drives

   function Room (Design : Ship_Design) return Cubic_Metres;
   function Used (Design : Ship_Design) return Cubic_Metres;
   --  Of all hulls together

   function Power_Output (Design : Ship_Design) return Power_Units;
   function Power_Needed (Design : Ship_Design) return Power_Units;

   function Hardpoints (Design : Ship_Design) return Positive;
   --  How many weapons the hulls can carry. Even the smallest ship can have
   --  one. Each has room for a weapon for point defence as well.

   function Point_Defences (Design : Ship_Design) return Natural;
   --  How many of its weapons are for that

   function Count
     (Design : Ship_Design;
      Kind   : Shipyard.Components.Component_Kind)
      return Natural;

   type Problem_Type is
     (No_Hull, Too_Full, Bad_Layout, No_Computer, No_Bridge,
      Too_Many_Bridges, Bridge_Too_Small, Too_Many_Computers,
      Too_Many_Weapons, Too_Many_Shields, Too_Many_ECMs,
      No_Drive, No_Thrusters, No_Power_Plant, No_Fuel, Short_Of_Power);

   subtype Mistake_Type is Problem_Type range No_Hull .. Too_Many_ECMs;
   --  A ship with one of these cannot be built

   subtype Warning_Type is Problem_Type range No_Drive .. Short_Of_Power;
   --  A ship with one of these can be built, but does not do much, or does
   --  everything slowly

   type Problem_Set is array (Problem_Type) of Boolean;

   function Problems (Design : Ship_Design) return Problem_Set;

   function Can_Be_Built (Design : Ship_Design) return Boolean
   is (for all Mistake in Mistake_Type => not Design.Problems (Mistake));

private

   package Item_Vectors is
     new Ada.Containers.Vectors (Positive, Item_Type);

   type Ship_Design is tagged
      record
         Name  : Ada.Strings.Unbounded.Unbounded_String;
         Items : Item_Vectors.Vector;
      end record;

end Shipyard.Designs;
