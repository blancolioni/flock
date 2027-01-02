with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Text_IO;

with Flock.Builds.Modular;
with Flock.Ships;
with Flock.Vectors;

with Shipyard.Builds;
with Shipyard.Components;
with Shipyard.Layouts;

package body Shipyard.Reports is

   use type Flock.Real;

   use Ada.Text_IO;
   use Shipyard.Components;
   use type Shipyard.Designs.Problem_Type;

   package Real_IO is new Ada.Text_IO.Float_IO (Real);

   function Image (Value : Real; Digits_After : Positive := 1) return String;

   function Right (Text : String; Width : Positive := 9) return String
   is (if Text'Length >= Width then Text
       else Ada.Strings.Fixed.Tail (Text, Width));

   procedure Put_Row
     (Name                : String;
      Mass, Volume, Power : String;
      Centre, Size        : String := "";
      Explodium           : String := "");

   function Image (V : Flock.Vectors.Vector_3) return String
   is (Right (Image (V.X, 2), 8) & Right (Image (V.Y, 2), 7)
       & Right (Image (V.Z, 2), 7));

   procedure Put_Performance (Design : Shipyard.Designs.Ship_Design)
   with Pre => Design.Can_Be_Built;

   -----------
   -- Image --
   -----------

   function Image
     (Value        : Real;
      Digits_After : Positive := 1)
      return String
   is
      Text : String (1 .. 60);
   begin
      Real_IO.Put (Text, Value, Aft => Digits_After, Exp => 0);
      return Ada.Strings.Fixed.Trim (Text, Ada.Strings.Both);
   end Image;

   ---------
   -- Put --
   ---------

   procedure Put (Design : Shipyard.Designs.Ship_Design) is
      Problems : constant Shipyard.Designs.Problem_Set := Design.Problems;
      Items    : constant Shipyard.Designs.Item_Array := Design.Items;
      Boxes    : constant Shipyard.Layouts.Box_Array :=
                   Shipyard.Layouts.Boxes (Design);
   begin
      Put_Line (Design.Name);
      Put_Row ("", "tonnes", "m3", "power",
               "centre in hull", "    length height  width", "explodium");
      for I in Items'Range loop
         declare
            Component : Component_Type renames Items (I).Component;
         begin
            if Component.Kind = Hull then
               Put_Row
                 (Description (Component), Image (Mass (Component)), "",
                  Image (-Power_Needed (Component)),
                  "room inside",
                  Image (Shipyard.Layouts.Inside (Design, Items (I).Hull)));
            else
               Put_Row
                 ("  " & Description (Component),
                  Image (Mass (Component)),
                  Image (Volume (Component)),
                  (if Component.Kind = Power_Plant
                   then Image (Output (Component))
                   elsif Power_Needed (Component) = 0.0 then ""
                   else Image (-Power_Needed (Component))),
                  (if Component.Kind = Armour then "outside"
                   else Image (Boxes (I).Centre)),
                  Image (Boxes (I).Size),
                  (if Explodium (Component) = 0.0 then ""
                   else Image (Explodium (Component))));
            end if;
         end;
      end loop;
      Put_Row ("total",
               Image (Design.Mass),
               Image (Design.Used),
               Image (Design.Power_Output - Design.Power_Needed));
      Put_Row ("room in hulls", "", Image (Design.Room), "");
      Put_Line ("  cost          " & Image (Design.Cost) & " credits");
      if Design.Jump_Range > 0.0 then
         Put_Line ("  jump range    " & Image (Design.Jump_Range, 2)
                   & " light years");
      end if;

      for Problem in Problems'Range loop
         if Problems (Problem) then
            Put_Line
              ((if Problem in Shipyard.Designs.Mistake_Type
                then "  cannot be built: " else "  warning: ")
               & Ada.Strings.Fixed.Translate
                   (Ada.Characters.Handling.To_Lower (Problem'Image),
                    Ada.Strings.Maps.To_Mapping ("_", " ")));
            if Problem = Shipyard.Designs.Bad_Layout then
               for Fault of Shipyard.Layouts.Faults (Design) loop
                  Put_Line
                    ("    " & Shipyard.Layouts.Description (Design, Fault));
               end loop;
            end if;
         end if;
      end loop;
      if Design.Can_Be_Built then
         Put_Performance (Design);
      end if;
      New_Line;
   end Put;

   ---------------------
   -- Put_Performance --
   ---------------------

   procedure Put_Performance (Design : Shipyard.Designs.Ship_Design) is
      Build : constant Flock.Builds.Modular.Modular_Build :=
                Shipyard.Builds.To_Build (Design);
      Ship  : constant Flock.Ships.Performance_Type := Build.Performance;
      Size  : constant Flock.Vectors.Vector_3 :=
                Shipyard.Layouts.Size (Design);
   begin
      Put_Line ("  size          " & Image (Size.X) & " x " & Image (Size.Y)
                & " x " & Image (Size.Z) & " m");
      Put_Line ("  weapons       " & Ada.Strings.Fixed.Trim
                    (Natural'Image
                       (Design.Count (Weapon) - Design.Point_Defences),
                     Ada.Strings.Both)
                & " on" & Design.Hardpoints'Image & " hardpoints, and"
                & Design.Point_Defences'Image & " for point defence");
      Put_Line ("  acceleration  "
                & Image (Ship.Acceleration * Flock.Ships.Scale) & " m/s2, or "
                & Image (Ship.Acceleration, 2) & " in flock");
      Put_Line ("  turning       roll " & Image (Ship.Max_Roll_Rate, 2)
                & ", pitch " & Image (Ship.Max_Pitch_Rate, 2)
                & ", yaw " & Image (Ship.Max_Yaw_Rate, 2) & " rad/s");
      Put_Line ("  toughness     "
                & Image (Build.Toughness (Flock.Ships.Front))
                & " from the front, "
                & Image (Build.Toughness (Flock.Ships.Back))
                & " from behind");
   end Put_Performance;

   -------------
   -- Put_Row --
   -------------

   procedure Put_Row
     (Name                : String;
      Mass, Volume, Power : String;
      Centre, Size        : String := "";
      Explodium           : String := "")
   is
   begin
      Put_Line ("  " & Ada.Strings.Fixed.Head (Name, 28)
                & Right (Mass) & Right (Volume) & Right (Power)
                & (if Size = "" then "" else Right (Centre, 24) & Size)
                & (if Explodium = "" then "" else Right (Explodium, 11)));
   end Put_Row;

end Shipyard.Reports;
