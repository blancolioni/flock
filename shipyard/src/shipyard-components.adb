with Ada.Characters.Handling;
with Ada.Numerics.Generic_Elementary_Functions;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;

package body Shipyard.Components is

   use type Flock.Real;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);
   use Real_Functions;

   --  All numbers that decide what is worth building are here

   --  Components with a chosen mass

   Room_Per_Tonne : constant array (Hull_Shape) of Cubic_Metres :=
                      [Long => 15.0, Compact => 18.0, Dispersed => 30.0];

   Hull_Strength  : constant array (Hull_Shape) of Real :=
                      [Long => 25.0, Compact => 25.0, Dispersed => 12.0];
   --  Of a hull of one tonne

   Volume_Per_Tonne : constant array (Chosen_Mass) of Cubic_Metres :=
                        [Hull             => 0.0,
                         Armour           => 0.2,
                         Drive            => 6.0,
                         Thrusters        => 5.0,
                         Power_Plant      => 5.0,
                         Fuel_Tank        => 14.0,
                         Shield_Generator => 6.0,
                         Computer         => 2.0,
                         Cargo            => 4.0,
                         Jump_Drive       => 5.0];
   --  Including the room to get to it. Fuel is liquid hydrogen, which is why
   --  its tanks are so large.

   Hull_Power          : constant := 0.003;
   --  For each cubic metre of room: life support, light and heat
   Thrust_Per_Tonne    : constant := 1_400.0;
   Power_Per_Thrust    : constant := 0.003;
   Turning_Per_Tonne   : constant := 250.0;
   Turning_Power       : constant := 2.0;
   Output_Per_Tonne    : constant := 6.0;
   Fuel_Share          : constant := 0.9;
   Shield_Of_One_Tonne : constant := 45.0;
   Shield_Seconds      : constant := 30.0;
   --  How long an empty shield takes to recharge
   Shield_Power        : constant := 1.0;
   Speed_Per_Tonne     : constant := 40.0;
   Computer_Power      : constant := 2.0;
   --  Flock wants at least 1 for each 20 of speed
   Jump_Power          : constant := 1.0;

   Cost_Per_Tonne : constant array (Chosen_Mass) of Credits :=
                      [Hull             => 1.0,
                       Armour           => 1.0,
                       Drive            => 4.0,
                       Thrusters        => 3.0,
                       Power_Plant      => 3.0,
                       Fuel_Tank        => 0.5,
                       Shield_Generator => 8.0,
                       Computer         => 10.0,
                       Cargo            => 0.2,
                       Jump_Drive       => 8.0];

   Fuel_Explodium   : constant := 40.0;
   Plant_Explodium  : constant := 12.0;
   Engine_Explodium : constant := 3.0;
   Other_Explodium  : constant := 0.2;
   --  In each tonne, as the damage that it does. If all of it in a small ship
   --  explodes, that is enough to destroy the ship.

   Usual_Armour : constant := 0.06;
   --  Tonnes on each square metre that let about a third of a hit through

   --  Components with a preset mass

   type Model_Type is
      record
         Mass   : Tonnes;
         Volume : Cubic_Metres;
         Power  : Power_Units;
         Cost   : Credits;
      end record;

   Bridges : constant array (Bridge_Size) of Model_Type :=
               [Cockpit         => (3.0, 30.0, 0.5, 4.0),
                Standard_Bridge => (15.0, 120.0, 2.0, 15.0),
                Command_Bridge  => (80.0, 800.0, 10.0, 80.0)];

   Bridge_Sight : constant := 120.0;

   Suites : constant array (Sensor_Grade) of Model_Type :=
              [Civilian => (1.0, 8.0, 1.0, 3.0),
               Military => (3.0, 20.0, 2.0, 12.0),
               Advanced => (8.0, 45.0, 5.0, 40.0)];

   Suite_Sight : constant array (Sensor_Grade) of Flock.Positive_Real :=
                   [Civilian => 200.0, Military => 250.0, Advanced => 320.0];

   Weapons : constant array (Weapon_Model) of Model_Type :=
               [Pulse_Laser   => (2.0, 15.0, 2.5, 8.0),
                Turret_Laser  => (4.0, 30.0, 4.0, 15.0),
                Barbette      => (10.0, 80.0, 10.0, 45.0),
                Point_Defence => (1.0, 6.0, 1.0, 6.0)];

   Poor_Aim : constant := 0.03;
   --  The chance that a large gun hits a missile
   Quick_Aim : constant := 0.04;
   --  The same for point defence, which makes up for it with many shots

   Lasers : constant array (Weapon_Model) of Flock.Ships.Laser_Type :=
              [Pulse_Laser   =>
                 (Reach => 150.0, Damage => 10.0, Interval => 0.2,
                  Missile_Aim => Poor_Aim, others => <>),
               Turret_Laser  =>
                 (Reach => 150.0, Damage => 10.0, Interval => 0.5,
                  Turret => True, Missile_Aim => Poor_Aim, others => <>),
               Barbette      =>
                 (Reach => 150.0, Damage => 50.0, Interval => 1.0,
                  Turret => True, Missile_Aim => Poor_Aim, others => <>),
               Point_Defence =>
                 (Reach => 50.0, Damage => 5.0, Interval => 0.1,
                  Turret => True, Point_Defence => True,
                  Missile_Aim => Quick_Aim, others => <>)];

   One_Missile : constant Model_Type := (1.0, 8.0, 0.0, 2.0);
   ECM_Suite   : constant Model_Type := (3.0, 25.0, 3.0, 15.0);

   function Model (Component : Component_Type) return Model_Type
   is (case Component.Kind is
          when Bridge       => Bridges (Component.Size),
          when Sensors      => Suites (Component.Grade),
          when Weapon       => Weapons (Component.Model),
          when Missile_Rack =>
            (One_Missile.Mass * Real (Component.Missiles),
             One_Missile.Volume * Real (Component.Missiles),
             One_Missile.Power,
             One_Missile.Cost * Real (Component.Missiles)),
          when ECM          => ECM_Suite,
          when Chosen_Mass  => raise Program_Error)
   with Pre => Component.Kind in Preset_Mass;

   function In_Words (Image : String) return String
   is (Ada.Strings.Fixed.Translate
         (Ada.Characters.Handling.To_Lower (Image),
          Ada.Strings.Maps.To_Mapping ("_", " ")));

   ------------
   -- Armour --
   ------------

   function Armour (Mass : Component_Mass) return Component_Type
   is (Kind => Armour, Mass => Mass);

   ------------
   -- Bridge --
   ------------

   function Bridge (Size : Bridge_Size) return Component_Type
   is (Kind => Bridge, Size => Size);

   -----------
   -- Cargo --
   -----------

   function Cargo (Mass : Component_Mass) return Component_Type
   is (Kind => Cargo, Mass => Mass);

   --------------
   -- Computer --
   --------------

   function Computer
     (Mass    : Component_Mass;
      Program : Flock.Computers.Program_Type;
      Copies  : Flock.Computers.Copy_Count := 1)
      return Component_Type
   is (Kind    => Computer,
       Mass    => Mass,
       Program => Program,
       Copies  => Copies);

   ------------
   -- Copies --
   ------------

   function Copies
     (Component : Component_Type)
      return Flock.Computers.Copy_Count
   is (Component.Copies);

   ----------
   -- Cost --
   ----------

   function Cost (Component : Component_Type) return Credits
   is (if Component.Kind in Chosen_Mass
       then Component.Mass * Cost_Per_Tonne (Component.Kind)
       else Model (Component).Cost);

   -----------------
   -- Description --
   -----------------

   function Description (Component : Component_Type) return String
   is (case Component.Kind is
          when Hull         => In_Words (Component.Shape'Image) & " hull",
          when Bridge       => In_Words (Component.Size'Image),
          when Sensors      => In_Words (Component.Grade'Image) & " sensors",
          when Weapon       =>
            In_Words (Component.Model'Image)
            & (if Is_Turret (Component)
               then " (" & In_Words (Component.Mount'Image) & ")" else ""),
          when Missile_Rack =>
            "missile rack (" & Ada.Strings.Fixed.Trim
              (Component.Missiles'Image, Ada.Strings.Both) & ")",
          when ECM          => "ECM",
          when others       => In_Words (Component.Kind'Image));

   -----------
   -- Drive --
   -----------

   function Drive (Mass : Component_Mass) return Component_Type
   is (Kind => Drive, Mass => Mass);

   ---------
   -- ECM --
   ---------

   function ECM return Component_Type
   is (Kind => ECM);

   ---------------
   -- Explodium --
   ---------------

   function Explodium
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   is (case Component.Kind is
          when Hull | Armour     => 0.0,
          when Fuel_Tank         => Fuel_Explodium * Fuel (Component),
          when Power_Plant       => Plant_Explodium * Mass (Component),
          when Drive | Thrusters | Jump_Drive =>
            Engine_Explodium * Mass (Component),
          when others            => Other_Explodium * Mass (Component));

   ----------
   -- Fuel --
   ----------

   function Fuel (Component : Component_Type) return Tonnes
   is (Component.Mass * Fuel_Share);

   ---------------
   -- Fuel_Tank --
   ---------------

   function Fuel_Tank (Mass : Component_Mass) return Component_Type
   is (Kind => Fuel_Tank, Mass => Mass);

   ----------
   -- Hull --
   ----------

   function Hull
     (Mass  : Component_Mass;
      Shape : Hull_Shape := Long)
      return Component_Type
   is (Kind => Hull, Mass => Mass, Shape => Shape);

   ----------------
   -- Jump_Drive --
   ----------------

   function Jump_Drive (Mass : Component_Mass) return Component_Type
   is (Kind => Jump_Drive, Mass => Mass);

   ------------------
   -- Largest_Ship --
   ------------------

   function Largest_Ship (Size : Bridge_Size) return Cubic_Metres
   is (case Size is
          when Cockpit         => 300.0,
          when Standard_Bridge => 6_000.0,
          when Command_Bridge  => Cubic_Metres'Last);

   -----------
   -- Laser --
   -----------

   function Laser (Component : Component_Type) return Flock.Ships.Laser_Type
   is (Lasers (Component.Model) with delta
         Mount =>
           (if Lasers (Component.Model).Turret
            then Flock.Ships.Outward (Component.Mount)
            else (0.0, 0.0, 0.0)));

   ----------
   -- Mass --
   ----------

   function Mass (Component : Component_Type) return Tonnes
   is (if Component.Kind in Chosen_Mass then Component.Mass
       else Model (Component).Mass);

   ------------------
   -- Missile_Rack --
   ------------------

   function Missile_Rack (Missiles : Positive) return Component_Type
   is (Kind => Missile_Rack, Missiles => Missiles);

   --------------
   -- Missiles --
   --------------

   function Missiles (Component : Component_Type) return Positive
   is (Component.Missiles);

   -----------
   -- Mount --
   -----------

   function Mount (Component : Component_Type) return Flock.Ships.Ship_Face
   is (Component.Mount);

   ------------
   -- Output --
   ------------

   function Output (Component : Component_Type) return Power_Units
   is (Component.Mass * Output_Per_Tonne);

   ------------------
   -- Power_Needed --
   ------------------

   function Power_Needed (Component : Component_Type) return Power_Units
   is (case Component.Kind is
          when Hull             => Room (Component) * Hull_Power,
          when Drive            => Thrust (Component) * Power_Per_Thrust,
          when Thrusters        => Component.Mass * Turning_Power,
          when Shield_Generator => Component.Mass * Shield_Power,
          when Computer         => Component.Mass * Computer_Power,
          when Jump_Drive       => Component.Mass * Jump_Power,
          when Armour | Power_Plant | Fuel_Tank | Cargo => 0.0,
          when Preset_Mass      => Model (Component).Power);

   -----------------
   -- Power_Plant --
   -----------------

   function Power_Plant (Mass : Component_Mass) return Component_Type
   is (Kind => Power_Plant, Mass => Mass);

   -------------
   -- Program --
   -------------

   function Program
     (Component : Component_Type)
      return Flock.Computers.Program_Type
   is (Component.Program);

   ----------------
   -- Protection --
   ----------------

   function Protection
     (Component : Component_Type;
      Surface   : Flock.Positive_Real)
      return Share_Type
   is (1.0 - Exp (-Component.Mass / Surface / Usual_Armour));

   ----------
   -- Room --
   ----------

   function Room (Component : Component_Type) return Cubic_Metres
   is (Component.Mass * Room_Per_Tonne (Component.Shape));

   -------------
   -- Sensors --
   -------------

   function Sensors (Grade : Sensor_Grade) return Component_Type
   is (Kind => Sensors, Grade => Grade);

   -----------
   -- Shape --
   -----------

   function Shape (Component : Component_Type) return Hull_Shape
   is (Component.Shape);

   ----------------------
   -- Shield_Generator --
   ----------------------

   function Shield_Generator (Mass : Component_Mass) return Component_Type
   is (Kind => Shield_Generator, Mass => Mass);

   ---------------------
   -- Shield_Recharge --
   ---------------------

   function Shield_Recharge
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   is (Shield_Strength (Component) / Shield_Seconds);

   ---------------------
   -- Shield_Strength --
   ---------------------

   function Shield_Strength
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   is (Shield_Of_One_Tonne * Sqrt (Component.Mass));

   -----------
   -- Sight --
   -----------

   function Sight (Component : Component_Type) return Flock.Positive_Real
   is (if Component.Kind = Bridge then Bridge_Sight
       else Suite_Sight (Component.Grade));

   ----------
   -- Size --
   ----------

   function Size (Component : Component_Type) return Bridge_Size
   is (Component.Size);

   -----------
   -- Speed --
   -----------

   function Speed
     (Component : Component_Type)
      return Flock.Non_Negative_Real
   is (Component.Mass * Speed_Per_Tonne);

   --------------
   -- Strength --
   --------------

   function Strength (Component : Component_Type) return Flock.Positive_Real
   is ((case Component.Kind is
           when Hull   => Hull_Strength (Component.Shape),
           when Armour => 40.0,
           when others => 15.0)
       * Mass (Component) ** (2.0 / 3.0));
   --  Damage has to go through it, so this grows like its cross-section

   ---------------
   -- Thrusters --
   ---------------

   function Thrusters (Mass : Component_Mass) return Component_Type
   is (Kind => Thrusters, Mass => Mass);

   ------------
   -- Thrust --
   ------------

   function Thrust (Component : Component_Type) return Kilonewtons
   is (Component.Mass
       * (if Component.Kind = Drive then Thrust_Per_Tonne
          else Turning_Per_Tonne));

   ------------
   -- Volume --
   ------------

   function Volume (Component : Component_Type) return Cubic_Metres
   is (if Component.Kind in Chosen_Mass
       then Component.Mass * Volume_Per_Tonne (Component.Kind)
       else Model (Component).Volume);

   ------------
   -- Weapon --
   ------------

   function Weapon
     (Model : Weapon_Model;
      Mount : Flock.Ships.Ship_Face := Flock.Ships.Top)
      return Component_Type
   is (Kind => Weapon, Model => Model, Mount => Mount);

end Shipyard.Components;
