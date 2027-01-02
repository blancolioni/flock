with Flock.Builds.Bands;
with Flock.Builds.Shields;
with Flock.Cockpits;
with Flock.Computers;
with Flock.Ships;
with Flock.Vectors;

private with Ada.Containers.Vectors;
private with Ada.Strings.Unbounded;

private with Flock.Chances;

package Flock.Builds.Modular is

   --  Ships made from parts, inspired by Traveller. What a ship can do
   --  follows from its parts and where they are. Masses are in tonnes and
   --  forces in kilonewtons, so accelerations are still in m/s^2.

   type Part_Kind is
     (Hull, Armour, Drive, Thrusters, Power_Plant, Fuel_Tank, Weapon,
      Missile_Rack, Sensors, Cargo, Shield_Generator, Hangar,
      Band_Drive, Launcher, Computer, ECM, Jump_Drive);

   subtype Share_Type is Real range 0.0 .. 1.0;

   subtype Modular_Kind is Flock.Ships.Ship_Kind
     range Flock.Ships.Kind_Light_Fighter .. Flock.Ships.Kind_Trader;

   Usual_Jamming : constant Jamming_Type :=
                     (Near => 0.9, Far => 0.3, Spares_Friends => True);
   --  What ECM that is a part of a ship does

   type Part_Type (Kind : Part_Kind := Hull) is
      record
         Mass     : Non_Negative_Real := 0.0;
         --  Not including fuel
         Position : Flock.Vectors.Vector_3;
         Extent   : Flock.Vectors.Vector_3;
         --  A part is a box, with its centre at Position. Extent is how far
         --  it goes from there each way. Both have forward as X, up as Y and
         --  right as Z.
         Needs    : Non_Negative_Real := 0.0;
         --  Power that it takes, in the same units as Output
         Strength : Positive_Real     := 10.0;
         --  Damage that it can take before it is broken
         Worn     : Non_Negative_Real := 0.0;
         --  Damage that it has taken
         case Kind is
            when Hull         =>
               null;
            when Armour       =>
               Protection : Share_Type;
               --  The share of the damage of a hit that it stops
            when Drive | Band_Drive =>
               Thrust     : Non_Negative_Real;
               case Kind is
                  when Band_Drive =>
                     Bands : Flock.Builds.Bands.Band_Type;
                     --  They work as long as the drive does
                  when others     =>
                     null;
               end case;
            when Thrusters    =>
               Torque     : Non_Negative_Real;
               --  About each axis, in kN m
            when Power_Plant  =>
               Output     : Non_Negative_Real;
            when Fuel_Tank    =>
               Capacity   : Non_Negative_Real;
               Fuel       : Non_Negative_Real;
            when Weapon       =>
               Laser      : Flock.Ships.Laser_Type;
            when Missile_Rack | Launcher =>
               Missiles   : Natural;
               case Kind is
                  when Launcher =>
                     Tubes : Positive;
                     Face  : Flock.Ships.Ship_Face;
                     --  How many missiles it launches at once, and which
                     --  way
                  when others   =>
                     null;
               end case;
            when Sensors      =>
               Sight      : Non_Negative_Real;
            when Cargo | Jump_Drive =>
               null;
               --  Ships do not jump during a battle
            when Shield_Generator =>
               Shield     : Flock.Builds.Shields.Shield_Type;
            when Hangar       =>
               Fighters   : Natural;
               Carries    : Modular_Kind;
               --  How many fighters it has room for, and of which design. It
               --  starts full, and Mass includes them.
            when Computer     =>
               Speed      : Non_Negative_Real;
               Program    : Flock.Computers.Program_Type;
               --  Milliseconds of its own time that the program gets in each
               --  second, if there is only one copy of its tables
               Copies     : Flock.Computers.Copy_Count := 1;
               --  With more of them each takes its share of the time, but
               --  damage has to destroy the same line in all
            when ECM          =>
               Store      : Non_Negative_Real;
               Energy     : Non_Negative_Real;
               Charging   : Non_Negative_Real;
               --  How much energy it can hold, what it has now, and what it
               --  gains in a second
               Jams       : Jamming_Type := Usual_Jamming;
         end case;
      end record;

   type Part_Array is array (Positive range <>) of Part_Type;

   function Health (Part : Part_Type) return Share_Type
   is (Real'Max (0.0, 1.0 - Part.Worn / Part.Strength));
   --  From zero for a broken part to one for one that is as good as new

   function Works (Part : Part_Type) return Boolean
   is (Health (Part) > 0.0);
   --  Drives, thrusters, power plants and armour get weaker as they are
   --  damaged. The other parts work until they are broken.

   function Count
     (Parts : Part_Array;
      Kind  : Part_Kind)
      return Natural;
   --  How many of Parts are of this Kind

   Fuel_Per_Impulse : constant := 2.0E-5;
   --  Tonnes of fuel that a drive burns to give 1 kN for a second

   Speed_Per_Power : constant := 20.0;
   --  How fast a computer can be for each unit of power that it needs. This
   --  is for designs in files.

   Naked_Eye : constant := 50.0;
   --  How far a pilot can find a target without any sensors, in metres

   type Modular_Build is new Build_Interface with private;

   function Create
     (Kind  : Flock.Ships.Ship_Kind;
      Parts : Part_Array;
      Name  : String := "test ship")
      return Modular_Build
   with Pre => (for some Part of Parts => Part.Kind = Hull)
     and then (for all Part of Parts => Part.Mass > 0.0)
     and then Count (Parts, Weapon) <= Flock.Ships.Max_Weapons;
   --  A ship as good as new. One that is longer than about 12 metres is a
   --  large ship, built around a keel. Kind only says which ship pilots fly
   --  it like.

   function Design (Kind : Modular_Kind) return Modular_Build;
   --  Three designs of our own:
   --  - a light fighter: small, quick, and with a laser that points forwards
   --  - a scout: a few missiles, and two turrets
   --  - a trader: slow, heavy and tough, with two turrets

   function Parts (Build : Modular_Build) return Part_Array;

   function Cockpit
     (Build : Modular_Build)
      return Flock.Cockpits.Cockpit_Type;
   --  Only a design in a file can say something about it

   function Mass (Build : Modular_Build) return Positive_Real;
   --  Including fuel

   function Fuel (Build : Modular_Build) return Non_Negative_Real;

   function With_Fuel
     (Build : Modular_Build;
      Share : Share_Type)
      return Modular_Build;
   --  The same ship with its tanks filled up to Share, and those of the
   --  fighters that it carries as well

   function With_Conditions
     (Build      : Modular_Build;
      Conditions : Condition_Array)
      return Modular_Build
   with Pre => Conditions'First = 1
     and then Conditions'Length = Build.Parts'Length;
   --  The same ship with parts that are this well, as Part_Conditions has
   --  them. So it can take the damage of one battle to the next. A fuel tank
   --  that is broken is empty.

   function With_Shields (Build : Modular_Build) return Modular_Build
   with Pre => Count (Build.Parts, Shield_Generator) = 0;
   --  The same ship with a shield generator that suits its size. This has
   --  mass and needs power that the ship was not designed for, so it gets a
   --  little slower.

   type Explodium_Array is array (Positive range <>) of Non_Negative_Real;
   --  How much explodium each part contains, as the damage that it does if
   --  it explodes

   function With_Explodium
     (Build   : Modular_Build;
      Amounts : Explodium_Array)
      return Modular_Build
   with Pre => Amounts'First = 1
     and then Amounts'Length = Build.Parts'Length;
   --  The same ship with explodium in its parts. The amount in a fuel tank
   --  is for a full one: it gets less as the fuel is used. Ships have none
   --  unless this gives them some.

   function Explodium (Build : Modular_Build) return Explodium_Array;
   --  What each part has now

   function Power (Build : Modular_Build) return Share_Type;
   --  The share of the power that its parts need that the ship can give
   --  them. Broken parts do not need any. With less, drives and thrusters
   --  push less hard, and weapons take longer to reload.

   function Has_Bands (Build : Modular_Build) return Boolean;
   --  Whether it has a band drive that works, with power and fuel

   overriding function Name (Build : Modular_Build) return String;

   overriding function Performance
     (Build : Modular_Build)
      return Flock.Ships.Performance_Type;
   --  All drives work together. The further its mass is from its centre, the
   --  slower a ship turns. It turns no faster than it can get to in half a
   --  second, as in Oolite, or than a crew can take. With classic flight,
   --  its top speed is its braking speed.

   overriding function Condition
     (Build : Modular_Build)
      return Flock.Ships.Condition_Type;
   --  The share of the strength of its hull that is left. This says nothing
   --  about the other parts.

   overriding function Toughness
     (Build : Modular_Build)
      return Flock.Ships.Toughness_Type;
   --  Counts what is left of the hull and of the shields, and armour that is
   --  in front of or behind the hull. Other parts give some protection too,
   --  but that is much the same from both ends.

   overriding function Is_Destroyed (Build : Modular_Build) return Boolean;

   overriding function Part_Conditions
     (Build : Modular_Build)
      return Condition_Array;

   overriding function Shield_Conditions
     (Build : Modular_Build)
      return Condition_Array;
   --  Of the first shield generator that works, or nothing if none does

   overriding function Can_Stop
     (Build : Modular_Build;
      Hit   : Hit_Type)
      return Boolean;

   overriding procedure Take_Damage
     (Build : in out Modular_Build;
      Hits  : Hit_Array);
   --  Bands and their walls come first, and then shields. They are gone if
   --  their drive or generator is broken.
   --  A beam goes through the whole ship. Each part that it meets takes half
   --  of the damage that is left, or less if that breaks it, and the hull
   --  takes the rest. If the beam does not meet the hull, the parts take all
   --  that they can. A blast is many small hits, spread over the side of
   --  the ship that faces it, and the first part that each one meets takes
   --  all of it. Armour takes its share first, but only of what meets it
   --  before the hull.
   --  A fuel tank that breaks loses its fuel.
   --  Each time that a part with explodium is damaged, it can explode. One
   --  that is damaged until it breaks does so in about 4 of 10 cases, with
   --  one hit or many. That does as much damage to the part itself and to
   --  the hull as it has explodium, and less to other parts the further away
   --  they are. Those can then explode too. Armour is outside the hull,
   --  which protects it. Nothing explodes twice.

   overriding function Explosions
     (Build : Modular_Build)
      return Explosion_Array;

   overriding procedure Recover
     (Build     : in out Modular_Build;
      Time_Step : Positive_Real);
   --  Shields, walls and ECM recharge, more slowly if there is not enough
   --  power.
   --  There is no time for repairs in a fight.

   overriding procedure Use_Engine
     (Build        : in out Modular_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real);

   overriding function Energy
     (Build : Modular_Build)
      return Non_Negative_Real;
   --  Only ECM has a store of energy, and only for itself

   overriding function Can_Spend
     (Build  : Modular_Build;
      Energy : Non_Negative_Real)
      return Boolean
   is (Build.Energy >= Energy);

   overriding procedure Spend
     (Build  : in out Modular_Build;
      Energy : Non_Negative_Real);

   overriding function Drones (Build : Modular_Build) return Natural
   is (0);

   overriding function Missiles (Build : Modular_Build) return Natural;

   overriding function Fuel_Share
     (Build : Modular_Build)
      return Flock.Ships.Condition_Type;

   overriding function Speed_Left
     (Build : Modular_Build)
      return Non_Negative_Real
   is (Build.Fuel / (Build.Mass * Fuel_Per_Impulse));
   --  A little less than the truth, because it gets lighter

   overriding function Fighters (Build : Modular_Build) return Natural;

   overriding function Fighter
     (Build : Modular_Build)
      return Build_Interface'Class;
   --  All hangars of a ship carry the same design

   overriding function Has_ECM
     (Build : Modular_Build;
      Id    : Boid_Id)
      return Boolean;

   overriding function Jamming (Build : Modular_Build) return Jamming_Type;

   overriding function Computers
     (Build : Modular_Build)
      return Flock.Computers.Unit_Array;
   --  With less power than its parts need, damage, or several copies of
   --  their tables, they are slower

   overriding function Part_Reports
     (Build : Modular_Build)
      return Flock.Computers.Part_Report_Array;
   --  In the order of the design. The number of a weapon is the one that it
   --  has in the performance of the ship.

private

   package Part_Vectors is
      pragma Suppress (Tampering_Check);
      --  Loops over the parts of a ship run many times in each step, and
      --  are a lot faster without this. They never add or remove parts.
      package Vectors is new Ada.Containers.Vectors (Positive, Part_Type);
      subtype Vector is Vectors.Vector;
   end Part_Vectors;

   package Real_Vectors is new Ada.Containers.Vectors (Positive, Real);

   package Explosion_Vectors is
     new Ada.Containers.Vectors (Positive, Explosion_Type);

   type Modular_Build is new Build_Interface with
      record
         Kind    : Flock.Ships.Ship_Kind := Flock.Ships.Kind_Scout;
         Name    : Ada.Strings.Unbounded.Unbounded_String;
         Parts   : Part_Vectors.Vector;
         Cockpit : Flock.Cockpits.Cockpit_Type;
         Fights_At : Non_Negative_Real := 0.0;
         --  See Flock.Ships.Performance_Type
         Fighter_Fuel : Share_Type := 1.0;
         --  How full the tanks of the fighters in its hangars are
         Contents     : Real_Vectors.Vector;
         --  Of each part, for a full tank. Empty if the ship has none, and
         --  parts that were added later have none either.
         Exploded     : Explosion_Vectors.Vector;
         Hit_Count    : Flock.Chances.Hash := 0;
         --  So that two hits in the same place can do different things
      end record;

   function Cockpit
     (Build : Modular_Build)
      return Flock.Cockpits.Cockpit_Type
   is (Build.Cockpit);

   overriding function Explosions
     (Build : Modular_Build)
      return Explosion_Array
   is ([for I in 1 .. Build.Exploded.Last_Index => Build.Exploded (I)]);

   function Parts (Build : Modular_Build) return Part_Array
   is ([for I in 1 .. Build.Parts.Last_Index => Build.Parts (I)]);

end Flock.Builds.Modular;
