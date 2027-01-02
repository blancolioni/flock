with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Builds.Shields;
with Flock.Ships;
with Flock.Vectors;

with Shipyard.Components;
with Shipyard.Layouts;

package body Shipyard.Builds is

   use type Flock.Real;

   package Modular renames Flock.Builds.Modular;

   use Flock.Vectors;
   use Shipyard.Components;

   package Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Flock.Real);

   Scale : constant := Flock.Ships.Scale;

   ECM_Store : constant := 100.0;
   ECM_Rate  : constant := 4.0;
   --  Flock takes 50 each time that a ship uses it

   function Surface (Size : Vector_3) return Flock.Positive_Real
   is (2.0 * (Size.X * Size.Y + Size.Y * Size.Z + Size.Z * Size.X));

   function Improved
     (Protection : Share_Type;
      Defence    : Flock.Positive_Real)
      return Share_Type
   is (1.0 - Functions."**" (1.0 - Protection, Defence));
   --  As if the armour were so many times as thick

   function Improved
     (Laser   : Flock.Ships.Laser_Type;
      Weapons : Flock.Positive_Real)
      return Flock.Ships.Laser_Type
   is ((Laser with delta Damage => Laser.Damage * Weapons));

   function To_Part
     (Component  : Component_Type;
      Technology : Technology_Type;
      Position   : Vector_3;
      Size       : Vector_3;
      Covers     : Flock.Positive_Real;
      Arm        : Flock.Non_Negative_Real)
      return Modular.Part_Type;
   --  Component as a part of a ship in flock. Position and Size are full
   --  size. Covers is the surface of its hull, for armour. Arm is the
   --  distance from the centre of the ship at which thrusters push.

   function Flown_Like
     (Design : Shipyard.Designs.Ship_Design)
      return Flock.Ships.Ship_Kind;
   --  Only decides how pilots fly it

   ----------------
   -- Flown_Like --
   ----------------

   function Flown_Like
     (Design : Shipyard.Designs.Ship_Design)
      return Flock.Ships.Ship_Kind
   is
      Large_Ship  : constant := 12.0 * Scale;
      Small_Mass  : constant := 60.0;
      Slow        : constant := 4.0 * Scale;
      Push        : Kilonewtons := 0.0;
   begin
      for Component of Design.Components loop
         if Component.Kind = Drive then
            Push := @ + Thrust (Component);
         end if;
      end loop;
      return (if Shipyard.Layouts.Size (Design).X > Large_Ship
              then Flock.Ships.Kind_Capital_Ship
              elsif Push / Design.Mass < Slow
              then Flock.Ships.Kind_Trader
              elsif Design.Mass < Small_Mass
              then Flock.Ships.Kind_Light_Fighter
              else Flock.Ships.Kind_Scout);
   end Flown_Like;

   --------------
   -- To_Build --
   --------------

   function To_Build
     (Design     : Shipyard.Designs.Ship_Design;
      Technology : Technology_Type := Standard_Technology)
      return Flock.Builds.Modular.Modular_Build
   is
      Items : constant Shipyard.Designs.Item_Array := Design.Items;
      Boxes : constant Shipyard.Layouts.Box_Array :=
                Shipyard.Layouts.Boxes (Design);
      Arm   : constant Flock.Non_Negative_Real :=
                Shipyard.Layouts.Size (Design).X / 2.0;
   begin
      return Modular.With_Explodium
        (Modular.Create
           (Kind  => Flown_Like (Design),
            Parts =>
              [for I in Items'Range =>
                 To_Part
                   (Items (I).Component,
                    Technology,
                    Position =>
                      Shipyard.Layouts.Hull_Centre (Design, Items (I).Hull)
                      + Boxes (I).Centre,
                    Size     => Boxes (I).Size,
                    Covers   =>
                      Surface
                        (Shipyard.Layouts.Outside (Design, Items (I).Hull)),
                    Arm      => Arm)],
            Name  => Design.Name),
         [for I in Items'Range => Explodium (Items (I).Component)]);
   end To_Build;

   -------------
   -- To_Part --
   -------------

   function To_Part
     (Component  : Component_Type;
      Technology : Technology_Type;
      Position   : Vector_3;
      Size       : Vector_3;
      Covers     : Flock.Positive_Real;
      Arm        : Flock.Non_Negative_Real)
      return Modular.Part_Type
   is
      Place    : constant Vector_3 := Position / Scale;
      Extent   : constant Vector_3 := Size / (2.0 * Scale);
      Mass     : constant Tonnes := Shipyard.Components.Mass (Component);
      Needs    : constant Power_Units := Power_Needed (Component);
      Strength : constant Flock.Positive_Real :=
                   Shipyard.Components.Strength (Component);
   begin
      return
        (case Component.Kind is
            when Hull             =>
              (Modular.Hull, Mass, Place, Extent, Needs, Strength, 0.0),
            when Armour           =>
              (Modular.Armour, Mass, Place, Extent, Needs, Strength, 0.0,
               Protection =>
                 Improved
                   (Protection (Component, Covers), Technology.Defence)),
            when Drive            =>
              (Modular.Drive, Mass, Place, Extent, Needs, Strength, 0.0,
               Thrust => Thrust (Component) / Scale),
            when Thrusters        =>
              (Modular.Thrusters, Mass, Place, Extent, Needs, Strength, 0.0,
               Torque => Thrust (Component) * Arm / Scale ** 2),
            when Power_Plant      =>
              (Modular.Power_Plant, Mass, Place, Extent, Needs, Strength, 0.0,
               Output => Output (Component)),
            when Fuel_Tank        =>
              (Modular.Fuel_Tank, Mass - Fuel (Component), Place, Extent,
               Needs, Strength, 0.0,
               Capacity => Fuel (Component), Fuel => Fuel (Component)),
            when Shield_Generator =>
              (Modular.Shield_Generator, Mass, Place, Extent, Needs, Strength,
               0.0,
               Shield => Flock.Builds.Shields.Full
                 (Shield_Strength (Component) * Technology.Defence,
                  Shield_Recharge (Component) * Technology.Defence)),
            when Computer         =>
              (Modular.Computer, Mass, Place, Extent, Needs, Strength, 0.0,
               Speed   => Speed (Component) * Technology.Computers,
               Program => Program (Component),
               Copies  => Copies (Component)),
            when Cargo            =>
              (Modular.Cargo, Mass, Place, Extent, Needs, Strength, 0.0),
            when Jump_Drive       =>
              (Modular.Jump_Drive, Mass, Place, Extent, Needs, Strength, 0.0),
            when Bridge | Sensors =>
              (Modular.Sensors, Mass, Place, Extent, Needs, Strength, 0.0,
               Sight => Sight (Component)),
            when Weapon           =>
              (Modular.Weapon, Mass, Place, Extent, Needs, Strength, 0.0,
               Laser => Improved (Laser (Component), Technology.Weapons)),
            when Missile_Rack     =>
              (Modular.Missile_Rack, Mass, Place, Extent, Needs, Strength,
               0.0, Missiles => Missiles (Component)),
            when ECM              =>
              (Modular.ECM, Mass, Place, Extent, Needs, Strength, 0.0,
               Store => ECM_Store, Energy => ECM_Store,
               Charging => ECM_Rate, others => <>));
   end To_Part;

end Shipyard.Builds;
