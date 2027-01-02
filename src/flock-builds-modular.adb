with Ada.Characters.Handling;
with Ada.Numerics.Generic_Elementary_Functions;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;

package body Flock.Builds.Modular is

   use Flock.Vectors;
   use type Flock.Chances.Hash;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Volatility : constant := 0.5;
   --  The chance that damage does not make a part explode is Exp of minus
   --  this, times the share of its strength that the damage takes

   Explodium_Reach : constant := 0.85 / Flock.Ships.Scale;
   --  How far the blast of one unit of explodium reaches. At full size that
   --  is 85 cm. Eight times as much reaches twice as far.

   Nose_Laser   : constant Flock.Ships.Laser_Type :=
                    (Reach    => 150.0,
                     Damage   => 10.0,
                     Interval => 0.2,
                     others   => <>);
   Turret_Laser : constant Flock.Ships.Laser_Type :=
                    (Reach    => 150.0,
                     Damage   => 10.0,
                     Interval => 0.5,
                     Turret   => True,
                     Mount    => (0.0, 1.0, 0.0),
                     others   => <>);
   --  On top of the ship

   Lower_Turret_Laser : constant Flock.Ships.Laser_Type :=
                          (Turret_Laser with delta
                             Mount => (0.0, -1.0, 0.0));

   Light_Fighter_Parts : constant Part_Array :=
     [(Hull, 3.0, (0.0, 0.0, 0.0), (0.9, 0.2, 0.3), 0.0, 130.0, 0.0),
      (Armour, 1.0, (0.47, 0.0, 0.0), (0.45, 0.22, 0.32), 0.0, 50.0, 0.0,
       Protection => 0.2),
      (Drive, 1.5, (-0.95, 0.0, 0.0), (0.2, 0.18, 0.25), 6.0, 30.0, 0.0,
       Thrust => 80.0),
      (Thrusters, 0.5, (-0.3, 0.0, 0.0), (0.1, 0.24, 0.38), 1.0, 30.0, 0.0,
       Torque => 12.0),
      (Power_Plant, 1.5, (-0.5, 0.0, 0.0), (0.2, 0.15, 0.2), 0.0, 30.0, 0.0,
       Output => 10.0),
      (Fuel_Tank, 0.25, (-0.2, 0.0, 0.5), (0.35, 0.1, 0.12), 0.0, 10.0, 0.0,
       Capacity => 0.5, Fuel => 0.5),
      (Fuel_Tank, 0.25, (-0.2, 0.0, -0.5), (0.35, 0.1, 0.12), 0.0, 10.0, 0.0,
       Capacity => 0.5, Fuel => 0.5),
      (Weapon, 0.5, (0.9, -0.12, 0.0), (0.25, 0.08, 0.08), 2.5, 15.0, 0.0,
       Laser => Nose_Laser),
      (Sensors, 0.5, (0.45, 0.22, 0.0), (0.2, 0.08, 0.12), 0.5, 10.0, 0.0,
       Sight => 200.0)];

   Scout_Parts : constant Part_Array :=
     [(Hull, 45.0, (0.0, 0.0, 0.0), (1.6, 0.3, 0.7), 0.0, 260.0, 0.0),
      (Armour, 15.0, (0.52, 0.0, 0.0), (1.1, 0.33, 0.72), 0.0, 150.0, 0.0,
       Protection => 0.25),
      (Drive, 5.0, (-1.6, 0.0, 0.4), (0.3, 0.22, 0.22), 15.0, 40.0, 0.0,
       Thrust => 225.0),
      (Drive, 5.0, (-1.6, 0.0, -0.4), (0.3, 0.22, 0.22), 15.0, 40.0, 0.0,
       Thrust => 225.0),
      (Thrusters, 3.0, (-0.6, 0.0, 0.0), (0.1, 0.36, 0.8), 5.0, 60.0, 0.0,
       Torque => 160.0),
      (Power_Plant, 8.0, (-0.9, 0.0, 0.0), (0.3, 0.25, 0.3), 0.0, 60.0, 0.0,
       Output => 45.0),
      (Fuel_Tank, 2.0, (0.0, -0.25, 0.0), (0.6, 0.12, 0.5), 0.0, 30.0, 0.0,
       Capacity => 6.0, Fuel => 6.0),
      (Weapon, 2.0, (0.1, 0.47, 0.0), (0.25, 0.18, 0.25), 4.0, 20.0, 0.0,
       Laser => Turret_Laser),
      (Weapon, 2.0, (-0.3, -0.5, 0.0), (0.25, 0.18, 0.25), 4.0, 20.0, 0.0,
       Laser => Lower_Turret_Laser),
      (Missile_Rack, 4.0, (0.7, -0.35, 0.0), (0.3, 0.1, 0.2), 0.0, 20.0, 0.0,
       Missiles => 3),
      (Sensors, 2.0, (1.2, 0.3, 0.0), (0.2, 0.08, 0.2), 2.0, 20.0, 0.0,
       Sight => 250.0),
      (Cargo, 1.0, (0.5, 0.0, 0.0), (0.4, 0.2, 0.5), 0.0, 10.0, 0.0)];

   Trader_Parts : constant Part_Array :=
     [(Hull, 60.0, (0.0, 0.0, 0.0), (2.2, 0.5, 0.75), 0.0, 420.0, 0.0),
      (Armour, 5.0, (1.82, 0.0, 0.0), (0.4, 0.52, 0.77), 0.0, 50.0, 0.0,
       Protection => 0.1),
      (Drive, 8.0, (-2.2, 0.0, 0.42), (0.35, 0.32, 0.3), 18.0, 50.0, 0.0,
       Thrust => 250.0),
      (Drive, 8.0, (-2.2, 0.0, -0.42), (0.35, 0.32, 0.3), 18.0, 50.0, 0.0,
       Thrust => 250.0),
      (Thrusters, 6.0, (-1.0, 0.0, 0.0), (0.12, 0.56, 0.85), 6.0, 80.0, 0.0,
       Torque => 400.0),
      (Power_Plant, 14.0, (-1.5, 0.0, 0.0), (0.35, 0.35, 0.4), 0.0, 80.0,
       0.0, Output => 55.0),
      (Fuel_Tank, 3.0, (-0.5, -0.4, 0.0), (0.7, 0.18, 0.6), 0.0, 40.0, 0.0,
       Capacity => 20.0, Fuel => 20.0),
      (Weapon, 2.0, (0.2, 0.67, 0.0), (0.28, 0.2, 0.28), 4.0, 25.0, 0.0,
       Laser => Turret_Laser),
      (Weapon, 2.0, (0.2, -0.75, 0.0), (0.28, 0.2, 0.28), 4.0, 25.0, 0.0,
       Laser => Lower_Turret_Laser),
      (Sensors, 2.0, (1.8, 0.5, 0.0), (0.2, 0.1, 0.25), 2.0, 20.0, 0.0,
       Sight => 220.0),
      (Cargo, 70.0, (0.5, 0.0, 0.0), (0.9, 0.42, 0.65), 0.0, 100.0, 0.0)];

   Shield_Generators : constant array (Modular_Kind) of Part_Type :=
     [Flock.Ships.Kind_Light_Fighter =>
        (Shield_Generator, 0.5, (0.0, 0.0, 0.0), (0.15, 0.12, 0.2), 1.0,
         15.0, 0.0, Shield => Flock.Builds.Shields.Full (40.0, 1.5)),
      Flock.Ships.Kind_Scout         =>
        (Shield_Generator, 5.0, (0.0, 0.1, 0.0), (0.25, 0.15, 0.3), 5.0,
         30.0, 0.0, Shield => Flock.Builds.Shields.Full (90.0, 3.0)),
      Flock.Ships.Kind_Trader        =>
        (Shield_Generator, 8.0, (-0.8, 0.1, 0.0), (0.25, 0.25, 0.35), 6.0,
         40.0, 0.0, Shield => Flock.Builds.Shields.Full (130.0, 4.0))];

   Small : constant := 6.0;
   --  A ship that fits in a sphere of this radius counts as one

   Fastest_Turn : constant := 4.0;
   --  What a crew can take, in rad/s

   Along_Hull : constant := 0.03;
   --  The Overlap of turrets on large ships. Pointing any further down, they
   --  would hit their own hull.

   function Weight (Part : Part_Type) return Non_Negative_Real
   is (Part.Mass + (if Part.Kind = Fuel_Tank then Part.Fuel else 0.0));

   function Inertia
     (Build : Modular_Build;
      Mass  : Positive_Real)
      return Vector_3;
   --  Moments of inertia about each axis through the centre of mass, in
   --  t m^2. Mass is that of Build.

   function Entry_Point
     (Part             : Part_Type;
      Point, Direction : Vector_3)
      return Real;
   --  Where the line through Point in this Direction enters the box of Part,
   --  as a distance from Point, or Real'Last if it misses

   procedure Damage_Part
     (Part  : in out Part_Type;
      Taken : Non_Negative_Real)
   with Pre => Works (Part);

   function Gap (Part, Other : Part_Type) return Non_Negative_Real;
   --  The distance between their boxes

   function Seed_Of
     (Build : Modular_Build;
      Hit   : Hit_Type)
      return Flock.Chances.Hash;
   --  Where a hit goes through the ship is chance, so this is too

   procedure Set_Off
     (Build     : in out Modular_Build;
      Explodium : Explodium_Array;
      Worn      : Explodium_Array;
      Seed      : Flock.Chances.Hash);
   --  Let parts explode that a hit has damaged, and those that they damage.
   --  Explodium and Worn are what the parts had before the hit.

   procedure Pass_Through
     (Build     : in out Modular_Build;
      Kind      : Hit_Kind;
      Damage    : Non_Negative_Real;
      Direction : Vector_3;
      Place     : Vector_3);
   --  Damage the parts that one ray meets

   --------------
   -- Can_Stop --
   --------------

   overriding function Can_Stop
     (Build : Modular_Build;
      Hit   : Hit_Type)
      return Boolean
   is (for some Part of Build.Parts =>
         Works (Part)
         and then
           ((Part.Kind = Shield_Generator
             and then Flock.Builds.Shields.Can_Stop (Part.Shield, Hit))
            or else
              (Part.Kind = Band_Drive
               and then Build.Has_Bands
               and then Flock.Builds.Bands.Can_Stop (Part.Bands, Hit))));

   ---------------
   -- Condition --
   ---------------

   overriding function Condition
     (Build : Modular_Build)
      return Flock.Ships.Condition_Type
   is
      Left, Strength : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         if Part.Kind = Hull then
            Left := @ + Part.Strength * Health (Part);
            Strength := @ + Part.Strength;
         end if;
      end loop;
      return Left / Strength;
   end Condition;

   ---------------
   -- Computers --
   ---------------

   overriding function Computers
     (Build : Modular_Build)
      return Flock.Computers.Unit_Array
   is
      Power : constant Share_Type := Build.Power;
   begin
      return [for Part of Build.Parts when Part.Kind = Computer =>
                (Program => Part.Program,
                 Speed   =>
                   Part.Speed * Power * Health (Part) / Real (Part.Copies),
                 Health  => Health (Part),
                 Copies  => Part.Copies)];
   end Computers;

   -----------
   -- Count --
   -----------

   function Count
     (Parts : Part_Array;
      Kind  : Part_Kind)
      return Natural
   is
   begin
      return Total : Natural := 0 do
         for Part of Parts loop
            if Part.Kind = Kind then
               Total := @ + 1;
            end if;
         end loop;
      end return;
   end Count;

   ------------
   -- Create --
   ------------

   function Create
     (Kind  : Flock.Ships.Ship_Kind;
      Parts : Part_Array;
      Name  : String := "test ship")
      return Modular_Build
   is
   begin
      return Build : Modular_Build do
         Build.Kind := Kind;
         Build.Name := Ada.Strings.Unbounded.To_Unbounded_String (Name);
         for Part of Parts loop
            Build.Parts.Append (Part);
         end loop;
      end return;
   end Create;

   -----------------
   -- Damage_Part --
   -----------------

   procedure Damage_Part
     (Part  : in out Part_Type;
      Taken : Non_Negative_Real)
   is
   begin
      Part.Worn := Real'Min (@ + Taken, Part.Strength);
      if Part.Kind = Fuel_Tank and then not Works (Part) then
         Part.Fuel := 0.0;
      end if;
   end Damage_Part;

   ------------
   -- Design --
   ------------

   function Design (Kind : Modular_Kind) return Modular_Build
   is (Create
         (Kind,
          (case Kind is
              when Flock.Ships.Kind_Light_Fighter => Light_Fighter_Parts,
              when Flock.Ships.Kind_Scout         => Scout_Parts,
              when Flock.Ships.Kind_Trader        => Trader_Parts),
          Name =>
            (case Kind is
                when Flock.Ships.Kind_Light_Fighter => "Light fighter",
                when Flock.Ships.Kind_Scout         => "Scout",
                when Flock.Ships.Kind_Trader        => "Trader")));

   ------------
   -- Energy --
   ------------

   overriding function Energy
     (Build : Modular_Build)
      return Non_Negative_Real
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = ECM and then Works (Part) then
            return Part.Energy;
         end if;
      end loop;
      return 0.0;
   end Energy;

   -----------------
   -- Entry_Point --
   -----------------

   function Entry_Point
     (Part             : Part_Type;
      Point, Direction : Vector_3)
      return Real
   is
      First : Real := Real'First;
      Last  : Real := Real'Last;

      procedure Look_Along (Offset, Slope, Extent : Real);
      --  Keep the part of the line that is inside the box along one axis

      ----------------
      -- Look_Along --
      ----------------

      procedure Look_Along (Offset, Slope, Extent : Real) is
         Near : constant Real := Real'Copy_Sign (Extent, Slope);
      begin
         if abs Slope < 1.0E-9 then
            if abs Offset > Extent then
               Last := Real'First;
            end if;
         else
            First := Real'Max (@, (-Offset - Near) / Slope);
            Last := Real'Min (@, (-Offset + Near) / Slope);
         end if;
      end Look_Along;

      Offset : constant Vector_3 := Point - Part.Position;
   begin
      Look_Along (Offset.X, Direction.X, Part.Extent.X);
      Look_Along (Offset.Y, Direction.Y, Part.Extent.Y);
      Look_Along (Offset.Z, Direction.Z, Part.Extent.Z);
      return (if First <= Last then First else Real'Last);
   end Entry_Point;

   ---------------
   -- Explodium --
   ---------------

   function Explodium (Build : Modular_Build) return Explodium_Array
   is ([for I in 1 .. Build.Parts.Last_Index =>
          (if I > Build.Contents.Last_Index then 0.0
           elsif Build.Parts (I).Kind /= Fuel_Tank then Build.Contents (I)
           elsif Build.Parts (I).Capacity = 0.0 then 0.0
           else Build.Contents (I)
                * Build.Parts (I).Fuel / Build.Parts (I).Capacity)]);

   -------------
   -- Fighter --
   -------------

   overriding function Fighter
     (Build : Modular_Build)
      return Build_Interface'Class
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = Hangar then
            return Design (Part.Carries).With_Fuel (Build.Fighter_Fuel);
         end if;
      end loop;
      return Build;
   end Fighter;

   --------------
   -- Fighters --
   --------------

   overriding function Fighters (Build : Modular_Build) return Natural is
   begin
      return Total : Natural := 0 do
         for Part of Build.Parts loop
            if Part.Kind = Hangar and then Works (Part) then
               Total := @ + Part.Fighters;
            end if;
         end loop;
      end return;
   end Fighters;

   ----------
   -- Fuel --
   ----------

   function Fuel (Build : Modular_Build) return Non_Negative_Real is
   begin
      return Total : Non_Negative_Real := 0.0 do
         for Part of Build.Parts loop
            if Part.Kind = Fuel_Tank then
               Total := @ + Part.Fuel;
            end if;
         end loop;
      end return;
   end Fuel;

   ----------------
   -- Fuel_Share --
   ----------------

   overriding function Fuel_Share
     (Build : Modular_Build)
      return Flock.Ships.Condition_Type
   is
      Capacity : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         if Part.Kind = Fuel_Tank then
            Capacity := @ + Part.Capacity;
         end if;
      end loop;
      return (if Capacity = 0.0 then 0.0
              else Real'Min (1.0, Build.Fuel / Capacity));
   end Fuel_Share;

   ---------
   -- Gap --
   ---------

   function Gap (Part, Other : Part_Type) return Non_Negative_Real is
      Offset : constant Vector_3 := Part.Position - Other.Position;
      Reach  : constant Vector_3 := Part.Extent + Other.Extent;
   begin
      return Norm ((Real'Max (0.0, abs Offset.X - Reach.X),
                    Real'Max (0.0, abs Offset.Y - Reach.Y),
                    Real'Max (0.0, abs Offset.Z - Reach.Z)));
   end Gap;

   ---------------
   -- Has_Bands --
   ---------------

   function Has_Bands (Build : Modular_Build) return Boolean
   is ((for some Part of Build.Parts =>
          Part.Kind = Band_Drive and then Works (Part))
       and then Build.Fuel > 0.0
       and then Build.Power > 0.0);

   -------------
   -- Has_ECM --
   -------------

   overriding function Has_ECM
     (Build : Modular_Build;
      Id    : Boid_Id)
      return Boolean
   is (for some Part of Build.Parts =>
         Part.Kind = ECM and then Works (Part));

   -------------
   -- Inertia --
   -------------

   function Inertia
     (Build : Modular_Build;
      Mass  : Positive_Real)
      return Vector_3
   is
      Centre : Vector_3 := Zero;
      Total  : Vector_3 := Zero;
   begin
      for Part of Build.Parts loop
         Centre := @ + Part.Position * (Weight (Part) / Mass);
      end loop;

      for Part of Build.Parts loop
         declare
            Offset : constant Vector_3 := Part.Position - Centre;
            --  Mean squares of the distance from the centre along each axis,
            --  for a solid box
            X      : constant Real := Offset.X ** 2 + Part.Extent.X ** 2 / 3.0;
            Y      : constant Real := Offset.Y ** 2 + Part.Extent.Y ** 2 / 3.0;
            Z      : constant Real := Offset.Z ** 2 + Part.Extent.Z ** 2 / 3.0;
         begin
            Total := @ + Vector_3'(Y + Z, X + Z, X + Y) * Weight (Part);
         end;
      end loop;
      return Total;
   end Inertia;

   -------------
   -- Jamming --
   -------------

   overriding function Jamming (Build : Modular_Build) return Jamming_Type is
   begin
      for Part of Build.Parts loop
         if Part.Kind = ECM then
            return Part.Jams;
         end if;
      end loop;
      return Usual_Jamming;
   end Jamming;

   ------------------
   -- Is_Destroyed --
   ------------------

   overriding function Is_Destroyed (Build : Modular_Build) return Boolean
   is (Build.Condition = 0.0);

   ----------
   -- Mass --
   ----------

   function Mass (Build : Modular_Build) return Positive_Real is
      Total : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         Total := @ + Weight (Part);
      end loop;
      return Total;
   end Mass;

   --------------
   -- Missiles --
   --------------

   overriding function Missiles (Build : Modular_Build) return Natural is
   begin
      return Total : Natural := 0 do
         for Part of Build.Parts loop
            if Part.Kind in Missile_Rack | Launcher
              and then Works (Part)
            then
               Total := @ + Part.Missiles;
            end if;
         end loop;
      end return;
   end Missiles;

   ----------
   -- Name --
   ----------

   overriding function Name (Build : Modular_Build) return String
   is (Ada.Strings.Fixed.Translate
         (Ada.Characters.Handling.To_Lower
            (Ada.Strings.Unbounded.To_String (Build.Name)),
          Ada.Strings.Maps.To_Mapping (" -", "__")));

   ---------------------
   -- Part_Conditions --
   ---------------------

   overriding function Part_Conditions
     (Build : Modular_Build)
      return Condition_Array
   is ([for I in 1 .. Build.Parts.Last_Index => Health (Build.Parts (I))]);

   ------------------
   -- Part_Reports --
   ------------------

   overriding function Part_Reports
     (Build : Modular_Build)
      return Flock.Computers.Part_Report_Array
   is
      Power   : constant Share_Type := Build.Power;
      Weapons : Natural := 0;

      function Full (Part : Part_Type) return Share_Type;
      --  How full Part is, or zero if there is nothing in it

      ----------
      -- Full --
      ----------

      function Full (Part : Part_Type) return Share_Type is
         Left, Room : Non_Negative_Real := 0.0;
      begin
         case Part.Kind is
            when Fuel_Tank        =>
               Left := Part.Fuel;
               Room := Part.Capacity;
            when Shield_Generator =>
               for Charge of Part.Shield.Charge loop
                  Left := @ + Charge;
                  Room := @ + Part.Shield.Strength;
               end loop;
            when Band_Drive       =>
               for Charge of Part.Bands.Charge loop
                  Left := @ + Charge;
                  Room := @ + Part.Bands.Strength;
               end loop;
            when ECM              =>
               Left := Part.Energy;
               Room := Part.Store;
            when others           =>
               null;
         end case;
         return (if Room > 0.0 and then Works (Part)
                 then Real'Min (1.0, Left / Room) else 0.0);
      end Full;

   begin
      return Reports : Flock.Computers.Part_Report_Array
        (1 .. Build.Parts.Last_Index)
      do
         for I in Reports'Range loop
            declare
               Part : Part_Type renames Build.Parts (I);
            begin
               Reports (I) :=
                 (Kind     => Part_Kind'Pos (Part.Kind) + 1,
                  Health   => Health (Part),
                  Full     => Full (Part),
                  Launches =>
                    Part.Kind in Missile_Rack | Launcher
                      and then Works (Part),
                  others   => <>);
               if Part.Kind = Weapon and then Works (Part)
                 and then Power > 0.0
               then
                  Weapons := @ + 1;
                  Reports (I).Weapon := Weapons;
               end if;
            end;
         end loop;
      end return;
   end Part_Reports;

   ------------------
   -- Pass_Through --
   ------------------

   procedure Pass_Through
     (Build     : in out Modular_Build;
      Kind      : Hit_Kind;
      Damage    : Non_Negative_Real;
      Direction : Vector_3;
      Place     : Vector_3)
   is
      Low, High : Vector_3 := Zero;
      --  Corners of the box that holds the whole ship
      Point     : Vector_3;
      Entries   : array (1 .. Build.Parts.Last_Index) of Real;
      Left      : Non_Negative_Real := Damage;
      In_Hull   : Boolean := False;
      Outside   : Boolean := True;
      --  Whether the ray has met the hull, and whether it never will
   begin
      for Part of Build.Parts loop
         Low :=
           (Real'Min (Low.X, Part.Position.X - Part.Extent.X),
            Real'Min (Low.Y, Part.Position.Y - Part.Extent.Y),
            Real'Min (Low.Z, Part.Position.Z - Part.Extent.Z));
         High :=
           (Real'Max (High.X, Part.Position.X + Part.Extent.X),
            Real'Max (High.Y, Part.Position.Y + Part.Extent.Y),
            Real'Max (High.Z, Part.Position.Z + Part.Extent.Z));
      end loop;
      Point := (Low.X + Place.X * (High.X - Low.X),
                Low.Y + Place.Y * (High.Y - Low.Y),
                Low.Z + Place.Z * (High.Z - Low.Z));

      for I in Entries'Range loop
         Entries (I) :=
           (if Works (Build.Parts (I))
            then Entry_Point (Build.Parts (I), Point, Direction)
            else Real'Last);
         if Build.Parts (I).Kind = Hull and then Entries (I) < Real'Last then
            Outside := False;
         end if;
      end loop;

      --  Meet the parts one by one
      for Count in Entries'Range loop
         declare
            Next : Positive := 1;
         begin
            for I in Entries'Range loop
               if Entries (I) < Entries (Next) then
                  Next := I;
               end if;
            end loop;
            exit when Entries (Next) = Real'Last;
            Entries (Next) := Real'Last;

            declare
               Part  : Part_Type renames Build.Parts (Next);
               Share : constant Share_Type :=
                         (case Part.Kind is
                             when Hull   => 0.0,
                             when Armour =>
                               (if In_Hull then 0.0
                                else Part.Protection * Health (Part)),
                             when others =>
                               (if Outside or else Kind = Blast then 1.0
                                else 0.5));
               Taken : constant Non_Negative_Real :=
                         Real'Min (Left * Share, Part.Strength - Part.Worn);
            begin
               In_Hull := @ or else Part.Kind = Hull;
               exit when In_Hull and then Kind = Blast;
               Damage_Part (Part, Taken);
               Left := Real'Max (0.0, @ - Taken);
            end;
         end;
      end loop;

      --  The hull takes what is left, also if the ray only grazed the ship
      for Part of Build.Parts loop
         if Part.Kind = Hull and then Works (Part) then
            declare
               Taken : constant Non_Negative_Real :=
                         Real'Min (Left, Part.Strength - Part.Worn);
            begin
               Damage_Part (Part, Taken);
               Left := Real'Max (0.0, @ - Taken);
            end;
         end if;
      end loop;
   end Pass_Through;

   -----------------
   -- Performance --
   -----------------

   overriding function Performance
     (Build : Modular_Build)
      return Flock.Ships.Performance_Type
   is
      use type Flock.Ships.Weapon_Index;

      Power    : constant Share_Type := Build.Power;
      Has_Fuel : constant Boolean := Build.Fuel > 0.0;
      Mass     : constant Positive_Real := Build.Mass;
      Moments  : constant Vector_3 := Inertia (Build, Mass);
      Thrust   : Non_Negative_Real := 0.0;
      Torque   : Non_Negative_Real := 0.0;
      Reach    : Non_Negative_Real := 0.0;
      Length   : Non_Negative_Real := 0.0;
      Girth    : Non_Negative_Real := 0.0;
      --  From the centre to the end of the ship, and to its sides
      Bands    : constant Boolean := Build.Has_Bands;
      Walls    : Flock.Builds.Bands.Charge_Array := [others => 0.0];
      Wall_Strength : Non_Negative_Real := 0.0;
      --  Of all band drives together

      function Turning (Moment : Real) return Non_Negative_Real
      is (if Torque = 0.0 then 0.0 else Torque / Moment);

   begin
      return Result : Flock.Ships.Performance_Type :=
        (Kind => Build.Kind, Sight => Naked_Eye, others => <>)
      do
         for Part of Build.Parts loop
            Reach :=
              Real'Max
                (@,
                 Norm ((abs Part.Position.X + Part.Extent.X,
                        abs Part.Position.Y + Part.Extent.Y,
                        abs Part.Position.Z + Part.Extent.Z)));
            Length := Real'Max (@, abs Part.Position.X + Part.Extent.X);
            if Part.Kind in Hull | Armour then
               Girth :=
                 Real'Max
                   (@, Real'Max (abs Part.Position.Y + Part.Extent.Y,
                                 abs Part.Position.Z + Part.Extent.Z));
            end if;
            case Part.Kind is
               when Drive | Band_Drive =>
                  if Has_Fuel then
                     Thrust := @ + Part.Thrust * Health (Part) * Power;
                  end if;
                  if Part.Kind = Band_Drive
                    and then Bands
                    and then Works (Part)
                  then
                     for Side in Walls'Range loop
                        Walls (Side) := @ + Part.Bands.Charge (Side);
                     end loop;
                     Wall_Strength := @ + Part.Bands.Strength;
                  end if;
               when Thrusters =>
                  Torque := @ + Part.Torque * Health (Part) * Power;
               when Sensors   =>
                  if Power > 0.0 and then Works (Part) then
                     Result.Sight := Real'Max (@, Part.Sight);
                  end if;
               when Weapon    =>
                  if Power > 0.0 and then Works (Part) then
                     Result.Weapon_Count := @ + 1;
                     Result.Weapons (Result.Weapon_Count) :=
                       (Part.Laser with delta
                          In_Bands => Bands,
                          Interval => Part.Laser.Interval / Power,
                          Position => Part.Position);
                  end if;
               when Hangar    =>
                  if Part.Fighters > 0 and then Works (Part) then
                     Result.Hangar_Count := @ + 1;
                  end if;
               when Launcher  =>
                  if Works (Part) then
                     Result.Tubes (Part.Face) := @ + Part.Tubes;
                  end if;
               when others    =>
                  null;
            end case;
         end loop;

         Result.Has_Bands := Bands;
         Result.Fights_At := Build.Fights_At;
         if Wall_Strength > 0.0 then
            Result.Walls :=
              [for Side in Walls'Range =>
                 Real'Min (1.0, Walls (Side) / Wall_Strength)];
         end if;
         Result.Radius := Reach;
         if Reach > Small and then Length > Girth then
            Result.Keel := Length - Girth;
            Result.Girth := Girth;
            for Laser of Result.Weapons loop
               Laser.Overlap := Along_Hull;
            end loop;
         end if;
         Result.Mass := Mass;
         Result.Acceleration := Thrust / Mass;
         Result.Max_Speed :=
           Flock.Ships.Braking_Speed (Result.Acceleration);
         Result.Roll_Acceleration := Turning (Moments.X);
         Result.Yaw_Acceleration := Turning (Moments.Y);
         Result.Pitch_Acceleration := Turning (Moments.Z);
         Result.Max_Roll_Rate :=
           Real'Min (Result.Roll_Acceleration / 2.0, Fastest_Turn);
         Result.Max_Yaw_Rate :=
           Real'Min (Result.Yaw_Acceleration / 2.0, Fastest_Turn);
         Result.Max_Pitch_Rate :=
           Real'Min (Result.Pitch_Acceleration / 2.0, Fastest_Turn);
      end return;
   end Performance;

   -----------
   -- Power --
   -----------

   function Power (Build : Modular_Build) return Share_Type is
      Output : Non_Negative_Real := 0.0;
      Needs  : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         Needs := @ + (if Works (Part) then Part.Needs else 0.0);
         if Part.Kind = Power_Plant then
            Output := @ + Part.Output * Health (Part);
         end if;
      end loop;
      return (if Output >= Needs then 1.0 else Output / Needs);
   end Power;

   -------------
   -- Recover --
   -------------

   overriding procedure Recover
     (Build     : in out Modular_Build;
      Time_Step : Positive_Real)
   is
      Power : constant Share_Type := Build.Power;
   begin
      for Part of Build.Parts loop
         if Part.Kind = Shield_Generator and then Works (Part) then
            declare
               Unlimited : Non_Negative_Real := Real'Last;
            begin
               Flock.Builds.Shields.Recharge
                 (Part.Shield,
                  Part.Shield.Recharge_Rate * Power * Time_Step, Unlimited);
            end;
         elsif Part.Kind = Band_Drive and then Works (Part) then
            Flock.Builds.Bands.Recharge
              (Part.Bands, Part.Bands.Recharge_Rate * Power * Time_Step);
         elsif Part.Kind = ECM and then Works (Part) then
            Part.Energy :=
              Real'Min (Part.Store, @ + Part.Charging * Power * Time_Step);
         end if;
      end loop;
   end Recover;

   -------------
   -- Seed_Of --
   -------------

   function Seed_Of
     (Build : Modular_Build;
      Hit   : Hit_Type)
      return Flock.Chances.Hash
   is
      function Bits (Value : Real) return Flock.Chances.Hash
      is (Flock.Chances.Hash'Mod (Long_Long_Integer (Value * 2.0 ** 52)));
      --  Of places and directions, which are never far from zero

   begin
      return Build.Hit_Count * 16#D6E8_FEB8_6659_FD93#
        + Bits (Hit.Place.X) * 16#A076_1D64_78BD_642F#
        + Bits (Hit.Place.Y) * 16#E703_7ED1_A0B4_28DB#
        + Bits (Hit.Place.Z) * 16#8EBC_6AF0_9C88_C6E3#
        + Bits (Hit.Direction.X) * 16#5899_65CC_7537_4CC3#
        + Bits (Hit.Direction.Y) * 16#1D8E_4E27_C47D_124F#
        + Bits (Hit.Direction.Z) * 16#EB44_ACCA_B455_D165#;
   end Seed_Of;

   -------------
   -- Set_Off --
   -------------

   procedure Set_Off
     (Build     : in out Modular_Build;
      Explodium : Explodium_Array;
      Worn      : Explodium_Array;
      Seed      : Flock.Chances.Hash)
   is
      Left    : Explodium_Array := Explodium;
      Seen    : Explodium_Array := Worn;
      --  The damage of each part that has had its chance
      Tries   : Flock.Chances.Hash := 0;
      Changed : Boolean := True;

      procedure Explode (Index : Positive);

      -------------
      -- Explode --
      -------------

      procedure Explode (Index : Positive) is
         Force : constant Positive_Real := Left (Index);
         Reach : constant Positive_Real :=
                   Explodium_Reach * Real_Functions."**" (Force, 1.0 / 3.0);
      begin
         Left (Index) := 0.0;
         Build.Contents (Index) := 0.0;
         Build.Exploded.Append
           (Explosion_Type'
              (Part     => Index,
               Position => Build.Parts (Index).Position,
               Reach    => Reach));
         for I in 1 .. Build.Parts.Last_Index loop
            if Works (Build.Parts (I)) and then Build.Parts (I).Kind /= Armour
            then
               declare
                  Part  : Part_Type renames Build.Parts (I);
                  Share : constant Real :=
                            (if I = Index or else Part.Kind = Hull then 1.0
                             else 1.0 - Gap (Build.Parts (Index), Part)
                                        / Reach);
               begin
                  if Share > 0.0 then
                     Damage_Part (Part, Force * Share);
                  end if;
               end;
            end if;
         end loop;
         if Build.Parts (Index).Kind = Fuel_Tank then
            Build.Parts (Index).Fuel := 0.0;
         end if;
      end Explode;

   begin
      while Changed loop
         Changed := False;
         for I in Left'Range loop
            if Left (I) > 0.0 and then Build.Parts (I).Worn > Seen (I) then
               declare
                  Taken : constant Share_Type :=
                            Real'Min (1.0, (Build.Parts (I).Worn - Seen (I))
                                           / Build.Parts (I).Strength);
               begin
                  Seen (I) := Build.Parts (I).Worn;
                  Tries := @ + 1;
                  if Flock.Chances.Chance (Seed + Tries)
                    < 1.0 - Real_Functions.Exp (-Volatility * Taken)
                  then
                     Explode (I);
                     Changed := True;
                  end if;
               end;
            end if;
         end loop;
      end loop;
   end Set_Off;

   -----------------------
   -- Shield_Conditions --
   -----------------------

   overriding function Shield_Conditions
     (Build : Modular_Build)
      return Condition_Array
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = Shield_Generator and then Works (Part) then
            return Flock.Builds.Shields.Conditions (Part.Shield);
         end if;
      end loop;
      return [];
   end Shield_Conditions;

   -----------
   -- Spend --
   -----------

   overriding procedure Spend
     (Build  : in out Modular_Build;
      Energy : Non_Negative_Real)
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = ECM and then Works (Part) then
            Part.Energy := @ - Energy;
         end if;
      end loop;
   end Spend;

   -----------------
   -- Take_Damage --
   -----------------

   overriding procedure Take_Damage
     (Build : in out Modular_Build;
      Hits  : Hit_Array)
   is
      Rays : constant := 16;
      --  A blast is this many small hits

      function Fraction (Value : Real) return Real
      is (Value - Real'Floor (Value));

      function Along (Hit : Hit_Type; Share : Real) return Real
      is (if Hit.Width >= 1.0 then Share
          else Real'Max
            (0.0,
             Real'Min (1.0, Hit.Place.X + (Share - 0.5) * Hit.Width)));

      function Spread (Hit : Hit_Type; Ray : Positive) return Vector_3
      is ((Along (Hit, Fraction (Real (Ray) * 0.819_172_513_4)),
           Fraction (Real (Ray) * 0.671_043_606_7),
           Fraction (Real (Ray) * 0.549_700_477_9)));
      --  Places that are spread evenly over what the blast covers

      procedure Go_Through (Hit : Hit_Type);
      --  Damage the parts that it meets

      ----------------
      -- Go_Through --
      ----------------

      procedure Go_Through (Hit : Hit_Type) is
      begin
         case Hit.Kind is
            when Beam  =>
               Pass_Through
                 (Build, Beam, Hit.Damage, Hit.Direction, Hit.Place);
            when Blast =>
               for Ray in 1 .. Rays loop
                  Pass_Through
                    (Build, Blast, Hit.Damage / Real (Rays),
                     Hit.Direction, Spread (Hit, Ray));
               end loop;
            when Lance =>
               null;
         end case;
      end Go_Through;

   begin
      for Original of Hits loop
         declare
            Hit : Hit_Type := Original;
         begin
            if Build.Has_Bands then
               for Part of Build.Parts loop
                  if Part.Kind = Band_Drive and then Works (Part) then
                     Flock.Builds.Bands.Absorb (Part.Bands, Hit);
                  end if;
               end loop;
            end if;
            if Hit.Origin = On_Bands then
               Hit.Damage := 0.0;
            end if;
            for Part of Build.Parts loop
               if Part.Kind = Shield_Generator and then Works (Part) then
                  Flock.Builds.Shields.Absorb (Part.Shield, Hit);
               end if;
            end loop;

            if Hit.Damage > 0.0 and then Build.Contents.Is_Empty then
               Go_Through (Hit);
            elsif Hit.Damage > 0.0 then
               declare
                  Explodium : constant Explodium_Array := Build.Explodium;
                  Worn      : constant Explodium_Array :=
                                [for I in Explodium'Range =>
                                   Build.Parts (I).Worn];
               begin
                  Build.Hit_Count := @ + 1;
                  Go_Through (Hit);
                  Set_Off (Build, Explodium, Worn, Seed_Of (Build, Hit));
               end;
            end if;
         end;
      end loop;
   end Take_Damage;

   ---------------
   -- Toughness --
   ---------------

   overriding function Toughness
     (Build : Modular_Build)
      return Flock.Ships.Toughness_Type
   is
      use Flock.Ships;

      Low, High    : Real := 0.0;
      --  Where the hull ends
      Hull_Left    : Non_Negative_Real := 0.0;
      Let_Through  : Toughness_Type := [others => 1.0];
      --  The share of the damage that armour does not stop
      Shield_Left  : Toughness_Type := [others => 0.0];

      procedure Add_Armour (Side : Ship_End; Part : Part_Type);

      ----------------
      -- Add_Armour --
      ----------------

      procedure Add_Armour (Side : Ship_End; Part : Part_Type) is
      begin
         Let_Through (Side) := @ * (1.0 - Part.Protection * Health (Part));
      end Add_Armour;

   begin
      for Part of Build.Parts loop
         if Part.Kind = Hull then
            Low := Real'Min (@, Part.Position.X - Part.Extent.X);
            High := Real'Max (@, Part.Position.X + Part.Extent.X);
            Hull_Left := @ + Part.Strength * Health (Part);
         end if;
      end loop;

      for Part of Build.Parts loop
         if Part.Kind = Armour then
            if Part.Position.X + Part.Extent.X >= High then
               Add_Armour (Front, Part);
            end if;
            if Part.Position.X - Part.Extent.X <= Low then
               Add_Armour (Back, Part);
            end if;
         elsif Part.Kind = Shield_Generator and then Works (Part) then
            Shield_Left (Front) :=
              @ + Part.Shield.Charge (Flock.Builds.Shields.Fore);
            Shield_Left (Back) :=
              @ + Part.Shield.Charge (Flock.Builds.Shields.Aft);
         end if;
      end loop;
      return [for Side in Ship_End =>
                Shield_Left (Side)
                + Hull_Left / Real'Max (0.01, Let_Through (Side))];
   end Toughness;

   ----------------
   -- Use_Engine --
   ----------------

   overriding procedure Use_Engine
     (Build        : in out Modular_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real)
   is
      Before : constant Non_Negative_Real := Build.Fuel;
      Burnt  : constant Non_Negative_Real :=
                 Acceleration * Build.Mass * Time_Step * Fuel_Per_Impulse;
      Left   : constant Share_Type :=
                 (if Burnt >= Before then 0.0 else 1.0 - Burnt / Before);
   begin
      --  All tanks empty at the same rate, so that the ship stays balanced
      for Part of Build.Parts loop
         if Part.Kind = Fuel_Tank then
            Part.Fuel := @ * Left;
         end if;
      end loop;
   end Use_Engine;

   --------------------
   -- With_Explodium --
   --------------------

   function With_Explodium
     (Build   : Modular_Build;
      Amounts : Explodium_Array)
      return Modular_Build
   is
   begin
      return Result : Modular_Build := Build do
         Result.Contents.Clear;
         for Amount of Amounts loop
            Result.Contents.Append (Amount);
         end loop;
      end return;
   end With_Explodium;

   ---------------------
   -- With_Conditions --
   ---------------------

   function With_Conditions
     (Build      : Modular_Build;
      Conditions : Condition_Array)
      return Modular_Build
   is
   begin
      return Result : Modular_Build := Build do
         for I in Conditions'Range loop
            Result.Parts (I).Worn := 0.0;
            Damage_Part
              (Result.Parts (I),
               (1.0 - Conditions (I)) * Result.Parts (I).Strength);
         end loop;
      end return;
   end With_Conditions;

   ---------------
   -- With_Fuel --
   ---------------

   function With_Fuel
     (Build : Modular_Build;
      Share : Share_Type)
      return Modular_Build
   is
   begin
      return Result : Modular_Build := Build do
         Result.Fighter_Fuel := Share;
         for Part of Result.Parts loop
            if Part.Kind = Fuel_Tank then
               Part.Fuel := Part.Capacity * Share;
            end if;
         end loop;
      end return;
   end With_Fuel;

   ------------------
   -- With_Shields --
   ------------------

   function With_Shields (Build : Modular_Build) return Modular_Build is
   begin
      return Result : Modular_Build := Build do
         Result.Parts.Append (Shield_Generators (Build.Kind));
      end return;
   end With_Shields;

end Flock.Builds.Modular;
