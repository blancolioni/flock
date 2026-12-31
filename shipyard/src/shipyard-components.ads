with Flock.Computers;
with Flock.Ships;

package Shipyard.Components is

   --  What ships are made of. Every component has a mass, a volume, a need
   --  for power and a strength. For some, the designer chooses the mass, and
   --  everything else follows from that: bigger is more. Others come in a few
   --  models, each with a mass of its own.

   type Component_Kind is
     (Hull, Armour, Drive, Thrusters, Power_Plant, Fuel_Tank,
      Shield_Generator, Computer, Cargo,
      Jump_Drive,
      Bridge, Sensors, Weapon, Missile_Rack, ECM);

   subtype Chosen_Mass is Component_Kind range Hull .. Jump_Drive;
   subtype Preset_Mass is Component_Kind range Bridge .. ECM;

   type Hull_Shape is (Long, Compact, Dispersed);
   --  - Long: a box.
   --  - Compact: as long as it is wide and high. It has a little more room,
   --    turns quickly, and has the least surface to cover with armour.
   --  - Dispersed: a light framework. It has much more room but is weak, and
   --    armour has to cover a large surface.

   type Bridge_Size is (Cockpit, Standard_Bridge, Command_Bridge);

   type Sensor_Grade is (Civilian, Military, Advanced);

   type Weapon_Model is (Pulse_Laser, Turret_Laser, Barbette, Point_Defence);
   --  A pulse laser is fixed, and fires straight ahead. The others are
   --  turrets. A barbette is heavier, and point defence only fires at
   --  missiles.

   type Component_Type (Kind : Component_Kind := Cargo) is private;

   type Component_Array is array (Positive range <>) of Component_Type;

   --  Components of which the designer chooses the mass

   subtype Component_Mass is Tonnes range 0.001 .. 1.0E6;

   function Hull
     (Mass  : Component_Mass;
      Shape : Hull_Shape := Long)
      return Component_Type;

   function Armour (Mass : Component_Mass) return Component_Type;
   --  Covers the whole of the hull that it is on

   function Drive (Mass : Component_Mass) return Component_Type;
   function Thrusters (Mass : Component_Mass) return Component_Type;
   function Power_Plant (Mass : Component_Mass) return Component_Type;

   function Fuel_Tank (Mass : Component_Mass) return Component_Type;
   --  Mass is that of a full tank

   function Shield_Generator (Mass : Component_Mass) return Component_Type;
   function Cargo (Mass : Component_Mass) return Component_Type;

   function Jump_Drive (Mass : Component_Mass) return Component_Type;
   --  Takes a ship to another star. Shipyard.Designs.Jump_Range says how far.
   --  It does nothing in a battle.

   function Computer
     (Mass    : Component_Mass;
      Program : Flock.Computers.Program_Type;
      Copies  : Flock.Computers.Copy_Count := 1)
      return Component_Type
   with Pre => Flock.Computers.Size (Program) > 0;
   --  A PDP-11 with a program that flies the ship, or does a part of that.
   --  The README of flock says what programs can do, and what Copies are.

   --  Components with a mass of their own

   function Bridge (Size : Bridge_Size) return Component_Type;
   function Sensors (Grade : Sensor_Grade) return Component_Type;

   function Weapon
     (Model : Weapon_Model;
      Mount : Flock.Ships.Ship_Face := Flock.Ships.Top)
      return Component_Type;
   --  Mount is the side of the hull that a turret is on. A pulse laser
   --  ignores it.

   function Missile_Rack (Missiles : Positive) return Component_Type
   with Pre => Missiles <= 1_000;

   function ECM return Component_Type;

   --  What all components have

   function Mass (Component : Component_Type) return Tonnes;

   function Volume (Component : Component_Type) return Cubic_Metres;
   --  The room that it takes inside a hull, or zero for a hull itself

   function Power_Needed (Component : Component_Type) return Power_Units;

   function Strength (Component : Component_Type) return Flock.Positive_Real;
   --  Damage that it can take before it is broken

   function Explodium
     (Component : Component_Type)
      return Flock.Non_Negative_Real;
   --  How much damage it does to what is next to it if it explodes. Fuel is
   --  full of explodium, power plants have a lot, drives and thrusters a bit,
   --  and others very little. Hulls and armour are only plates, and have
   --  none.

   function Cost (Component : Component_Type) return Credits;
   --  What it costs to build

   function Description (Component : Component_Type) return String;
   --  Such as "turret laser (top)"

   --  What only some have

   function Room (Component : Component_Type) return Cubic_Metres
   with Pre => Component.Kind = Hull;
   --  The volume that a hull has available for other components

   function Shape (Component : Component_Type) return Hull_Shape
   with Pre => Component.Kind = Hull;

   function Protection
     (Component : Component_Type;
      Surface   : Flock.Positive_Real)
      return Share_Type
   with Pre => Component.Kind = Armour;
   --  The share of the damage of a hit that it stops, if it covers this many
   --  square metres. The same mass gives a small ship thicker armour.

   function Thrust (Component : Component_Type) return Kilonewtons
   with Pre => Component.Kind in Drive | Thrusters;
   --  Drives push the ship forwards, and thrusters turn it

   function Output (Component : Component_Type) return Power_Units
   with Pre => Component.Kind = Power_Plant;

   function Fuel (Component : Component_Type) return Tonnes
   with Pre => Component.Kind = Fuel_Tank;
   --  When it is full. The rest of its mass is the tank.

   function Shield_Strength
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   with Pre => Component.Kind = Shield_Generator;
   --  Damage that the shield at each end can take

   function Shield_Recharge
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   with Pre => Component.Kind = Shield_Generator;
   --  What it gains in a second

   function Speed
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   with Pre => Component.Kind = Computer;
   --  Milliseconds of its own time that its program gets in each second

   function Program
     (Component : Component_Type)
      return Flock.Computers.Program_Type
   with Pre => Component.Kind = Computer;

   function Copies
     (Component : Component_Type)
      return Flock.Computers.Copy_Count
   with Pre => Component.Kind = Computer;

   function Size (Component : Component_Type) return Bridge_Size
   with Pre => Component.Kind = Bridge;

   function Largest_Ship (Size : Bridge_Size) return Cubic_Metres;
   --  The most room that the hulls of a ship can have with this bridge

   function Sight (Component : Component_Type) return Flock.Positive_Real
   with Pre => Component.Kind in Bridge | Sensors;
   --  Every bridge has simple sensors of its own

   function Laser (Component : Component_Type) return Flock.Ships.Laser_Type
   with Pre => Component.Kind = Weapon;

   function Is_Turret (Component : Component_Type) return Boolean
   is (Component.Kind = Weapon and then Laser (Component).Turret);

   function Mount (Component : Component_Type) return Flock.Ships.Ship_Face
   with Pre => Component.Kind = Weapon;

   function Missiles (Component : Component_Type) return Positive
   with Pre => Component.Kind = Missile_Rack;

private

   type Component_Type (Kind : Component_Kind := Cargo) is
      record
         case Kind is
            when Chosen_Mass =>
               Mass : Component_Mass := 1.0;
               case Kind is
                  when Hull     =>
                     Shape : Hull_Shape := Long;
                  when Computer =>
                     Program : Flock.Computers.Program_Type;
                     Copies  : Flock.Computers.Copy_Count := 1;
                  when others   =>
                     null;
               end case;
            when Bridge       =>
               Size     : Bridge_Size := Cockpit;
            when Sensors      =>
               Grade    : Sensor_Grade := Civilian;
            when Weapon       =>
               Model    : Weapon_Model := Pulse_Laser;
               Mount    : Flock.Ships.Ship_Face := Flock.Ships.Top;
            when Missile_Rack =>
               Missiles : Positive := 1;
            when ECM          =>
               null;
         end case;
      end record;

end Shipyard.Components;
