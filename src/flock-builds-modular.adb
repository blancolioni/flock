with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;

package body Flock.Builds.Modular is

   use Flock.Vectors;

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

   function Inertia (Build : Modular_Build) return Vector_3;
   --  Moments of inertia about each axis through the centre of mass, in
   --  t m^2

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

   procedure Pass_Through
     (Build     : in out Modular_Build;
      Kind      : Hit_Kind;
      Damage    : Non_Negative_Real;
      Direction : Vector_3;
      Place     : Vector_3);
   --  Damage the parts that one ray meets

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

   --------------------
   -- Computer_Speed --
   --------------------

   overriding function Computer_Speed
     (Build : Modular_Build)
      return Non_Negative_Real
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = Computer and then Works (Part) then
            return Part.Speed * Build.Power;
         end if;
      end loop;
      return 0.0;
   end Computer_Speed;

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
            return Design (Part.Carries);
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

   ---------------
   -- Has_Bands --
   ---------------

   function Has_Bands (Build : Modular_Build) return Boolean
   is ((for some Part of Build.Parts =>
          Part.Kind = Band_Drive and then Works (Part))
       and then Build.Fuel > 0.0
       and then Build.Power > 0.0);

   -------------
   -- Inertia --
   -------------

   function Inertia (Build : Modular_Build) return Vector_3 is
      Centre : Vector_3 := Zero;
      Total  : Vector_3 := Zero;
   begin
      for Part of Build.Parts loop
         Centre := @ + Part.Position * (Weight (Part) / Build.Mass);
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
      Moments  : constant Vector_3 := Inertia (Build);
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
         Result.Mass := Build.Mass;
         Result.Acceleration := Thrust / Build.Mass;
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
   -- Program --
   -------------

   overriding function Program
     (Build : Modular_Build)
      return Flock.Computers.Program_Type
   is
   begin
      for Part of Build.Parts loop
         if Part.Kind = Computer then
            return Part.Program;
         end if;
      end loop;
      return Flock.Computers.No_Program;
   end Program;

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

            if Hit.Damage > 0.0 then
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
