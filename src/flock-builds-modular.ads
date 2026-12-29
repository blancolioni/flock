with Flock.Ships;
with Flock.Vectors;

private with Ada.Containers.Vectors;

package Flock.Builds.Modular is

   --  Ships made from parts, inspired by Traveller. What a ship can do
   --  follows from its parts and where they are. Masses are in tonnes and
   --  forces in kilonewtons, so accelerations are still in m/s^2.

   type Part_Kind is
     (Hull, Armour, Drive, Thrusters, Power_Plant, Fuel_Tank, Weapon,
      Missile_Rack, Sensors, Cargo);

   subtype Share_Type is Real range 0.0 .. 1.0;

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
         case Kind is
            when Hull         =>
               Strength   : Non_Negative_Real;
               --  Damage that it can take
            when Armour       =>
               Protection : Share_Type;
               --  The share of all damage that it stops
            when Drive        =>
               Thrust     : Non_Negative_Real;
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
            when Missile_Rack =>
               Missiles   : Natural;
            when Sensors      =>
               Sight      : Non_Negative_Real;
            when Cargo        =>
               null;
         end case;
      end record;

   type Part_Array is array (Positive range <>) of Part_Type;

   function Count
     (Parts : Part_Array;
      Kind  : Part_Kind)
      return Natural;
   --  How many of Parts are of this Kind

   Fuel_Per_Impulse : constant := 2.0E-5;
   --  Tonnes of fuel that a drive burns to give 1 kN for a second

   type Modular_Build is new Build_Interface with private;

   function Create
     (Kind  : Flock.Ships.Ship_Kind;
      Parts : Part_Array)
      return Modular_Build
   with Pre => (for some Part of Parts =>
                  Part.Kind = Hull and then Part.Strength > 0.0)
     and then (for all Part of Parts => Part.Mass > 0.0)
     and then Count (Parts, Weapon) <= Flock.Ships.Max_Weapons;
   --  A ship as good as new. Kind only says what it looks like.

   subtype Modular_Kind is Flock.Ships.Ship_Kind
     range Flock.Ships.Kind_Light_Fighter .. Flock.Ships.Kind_Trader;

   function Design (Kind : Modular_Kind) return Modular_Build;
   --  Three designs of our own:
   --  - a light fighter: small, quick, and with a laser that points forwards
   --  - a scout: a few missiles, and two turrets
   --  - a trader: slow, heavy and tough, with two turrets

   function Parts (Build : Modular_Build) return Part_Array;

   function Mass (Build : Modular_Build) return Positive_Real;
   --  Including fuel

   function Fuel (Build : Modular_Build) return Non_Negative_Real;

   function With_Fuel
     (Build : Modular_Build;
      Share : Share_Type)
      return Modular_Build;
   --  The same ship with its tanks filled up to Share

   function Power (Build : Modular_Build) return Share_Type;
   --  The share of the power that its parts need that the ship can give
   --  them. With less, drives and thrusters push less hard, and weapons take
   --  longer to reload.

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
   --  The share of the strength of its hull that is left

   overriding function Is_Destroyed (Build : Modular_Build) return Boolean;

   overriding procedure Take_Damage
     (Build  : in out Modular_Build;
      Damage : Non_Negative_Real);
   --  Wear down the hull, after what the armour stops

   overriding procedure Recover
     (Build     : in out Modular_Build;
      Time_Step : Positive_Real) is null;
   --  There is no time for repairs in a fight

   overriding procedure Use_Engine
     (Build        : in out Modular_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real);

   overriding function Can_Spend
     (Build  : Modular_Build;
      Energy : Non_Negative_Real)
      return Boolean
   is (False);
   --  It has no store of energy

   overriding procedure Spend
     (Build  : in out Modular_Build;
      Energy : Non_Negative_Real) is null;

   overriding function Drones (Build : Modular_Build) return Natural
   is (0);

   overriding function Missiles (Build : Modular_Build) return Natural;

   overriding function Has_ECM
     (Build : Modular_Build;
      Id    : Boid_Id)
      return Boolean
   is (False);

private

   package Part_Vectors is new Ada.Containers.Vectors (Positive, Part_Type);

   type Modular_Build is new Build_Interface with
      record
         Kind  : Flock.Ships.Ship_Kind := Flock.Ships.Kind_Scout;
         Parts : Part_Vectors.Vector;
         Worn  : Non_Negative_Real     := 0.0;
         --  Damage to the hull
      end record;

   function Parts (Build : Modular_Build) return Part_Array
   is ([for I in 1 .. Build.Parts.Last_Index => Build.Parts (I)]);

end Flock.Builds.Modular;
