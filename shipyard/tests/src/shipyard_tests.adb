with Ada.Characters.Latin_1;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO;

with Flock.Builds.Modular;
with Flock.Computers;
with Flock.Ships;
with Flock.Simulation;
with Flock.Vectors;

with Shipyard.Battles;
with Shipyard.Builds;
with Shipyard.Components;
with Shipyard.Designs;
with Shipyard.Files;
with Shipyard.Layouts;

procedure Shipyard_Tests is

   use Shipyard.Components;
   use Shipyard.Designs;
   use type Flock.Computers.Program_Type;
   use type Flock.Real;
   use type Flock.Team_Id;
   use type Flock.Ships.Ship_Face;
   use type Flock.Ships.Weapon_Index;
   use type Flock.Vectors.Vector_3;
   use type Flock.Builds.Modular.Part_Kind;

   package Modular renames Flock.Builds.Modular;

   subtype Real is Flock.Real;

   Ships : constant String := "../share/shipyard/ships/";
   --  From the directory of the tests

   type Kind_Array is array (Positive range <>) of Component_Kind;

   Failures : Natural := 0;

   procedure Check (Name : String; Success : Boolean);

   function Close
     (Left, Right : Real;
      Tolerance   : Real := 1.0E-9)
      return Boolean
   is (abs (Left - Right) <= Tolerance);

   function Has (Design : Ship_Design; Problem : Problem_Type) return Boolean
   is (Design.Problems (Problem));

   function Accelerates (Design : Ship_Design) return Real
   is (Shipyard.Builds.To_Build (Design).Performance.Acceleration);

   Idle : constant Flock.Computers.Program_Type :=
            Flock.Computers.To_Program ([1 .. 2 => Character'Val (0)]);
   --  Good enough for a ship that does not have to fly

   function Create
     (Name       : String;
      Components : Component_Array)
      return Ship_Design;
   --  Put the components in slabs one behind the other, from the bow of each
   --  hull. They stick out at the stern if there are too many. Armour has to
   --  come first, because it leaves less room.

   function Fighter
     (Extra : Component_Array := [];
      Hull  : Component_Type  := Shipyard.Components.Hull (20.0))
      return Ship_Design
   is (Create
         ("Test fighter",
          Component_Array'
            ([Hull, Drive (4.0), Thrusters (1.0), Power_Plant (5.0),
              Fuel_Tank (2.0), Bridge (Cockpit), Computer (0.5, Idle)])
          & Extra));

   function Fits_Together (Design : Ship_Design) return Boolean;
   --  Whether everything inside a hull is inside it, without overlap

   procedure Test_Battle;
   procedure Test_Builds;
   procedure Test_Files;
   procedure Test_Layouts;
   procedure Test_Ships;
   procedure Test_Components;
   procedure Test_Designs;

   -----------
   -- Check --
   -----------

   procedure Check (Name : String; Success : Boolean) is
   begin
      Ada.Text_IO.Put_Line ((if Success then "ok   " else "FAIL ") & Name);
      if not Success then
         Failures := @ + 1;
      end if;
   end Check;

   ------------
   -- Create --
   ------------

   function Create
     (Name       : String;
      Components : Component_Array)
      return Ship_Design
   is
   begin
      return Design : Ship_Design := Create (Name) do
         for Component of Components loop
            if Component.Kind in Hull | Armour or else Is_Turret (Component)
            then
               Design.Add (Component);
            end if;
            if Component.Kind /= Hull and then Is_Inside (Component) then
               declare
                  Index  : constant Positive := Design.Hull_Count;
                  Inside : constant Flock.Vectors.Vector_3 :=
                             Shipyard.Layouts.Inside (Design, Index);
                  Length : constant Real :=
                             Volume (Component) / (Inside.Y * Inside.Z);
                  Before : Real := 0.0;
               begin
                  for Item of Design.Contents (Index) loop
                     if Is_Inside (Item) then
                        Before := @ + Volume (Item) / (Inside.Y * Inside.Z);
                     end if;
                  end loop;
                  Design.Add
                    (Component,
                     Position =>
                       (Inside.X / 2.0 - Before - Length / 2.0, 0.0, 0.0),
                     Size     => (0.0, Inside.Y, Inside.Z));
               end;
            end if;
         end loop;
      end return;
   end Create;

   -------------------
   -- Fits_Together --
   -------------------

   function Fits_Together (Design : Ship_Design) return Boolean is
      Parts : constant Modular.Part_Array :=
                Shipyard.Builds.To_Build (Design).Parts;

      Slack : constant := Shipyard.Layouts.Tolerance / Flock.Ships.Scale;

      function Is_Inside (Part : Modular.Part_Type) return Boolean
      is (Part.Kind not in Modular.Hull | Modular.Armour
          and then not (Part.Kind = Modular.Weapon
                        and then Part.Laser.Turret));

      function Holds (Outer, Inner : Modular.Part_Type) return Boolean
      is (abs (Inner.Position.X - Outer.Position.X) + Inner.Extent.X
            <= Outer.Extent.X
          and then abs (Inner.Position.Y - Outer.Position.Y) + Inner.Extent.Y
                     <= Outer.Extent.Y
          and then abs (Inner.Position.Z - Outer.Position.Z) + Inner.Extent.Z
                     <= Outer.Extent.Z);

      function Overlap (Left, Right : Modular.Part_Type) return Boolean
      is (abs (Left.Position.X - Right.Position.X)
            < Left.Extent.X + Right.Extent.X - Slack
          and then abs (Left.Position.Y - Right.Position.Y)
                     < Left.Extent.Y + Right.Extent.Y - Slack
          and then abs (Left.Position.Z - Right.Position.Z)
                     < Left.Extent.Z + Right.Extent.Z - Slack);

   begin
      return
        (for all I in Parts'Range =>
           (if Is_Inside (Parts (I))
            then (for some Hull of Parts =>
                    Hull.Kind = Modular.Hull and then Holds (Hull, Parts (I)))
              and then
                (for all J in Parts'Range =>
                   (if J /= I and then Is_Inside (Parts (J))
                    then not Overlap (Parts (I), Parts (J))))));
   end Fits_Together;

   -----------------
   -- Test_Battle --
   -----------------

   procedure Test_Battle is
      type Result_Type is
         record
            Steps, Left_1, Left_2 : Natural := 0;
         end record;

      Designs : constant array (Flock.Team_Id range 1 .. 2) of Ship_Design :=
                  [Shipyard.Files.Read (Ships & "corvette.design"),
                   Shipyard.Files.Read (Ships & "interceptor.design")];

      Failures       : Natural := 0;
      Always_Steered : Boolean := True;
      --  From the second step: the first is when they get their orders

      function Ship
        (Team : Flock.Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Shipyard.Builds.To_Build (Designs (Team)));

      function Own_Side (Team : Flock.Team_Id) return Natural
      is (Positive (Team));

      function Same_Side (Unused_Team : Flock.Team_Id) return Natural
      is (1);

      Planet : constant Shipyard.Battles.Battle_Type :=
                 Shipyard.Battles.Create
                   ([3, 6], Ship'Access, Seed => 7, Side => Own_Side'Access,
                    Place => Shipyard.Battles.Around_Planet, Home => 2);

      function Fight return Result_Type;

      -----------
      -- Fight --
      -----------

      function Fight return Result_Type is
         Battle : Shipyard.Battles.Battle_Type :=
                    Shipyard.Battles.Create ([3, 6], Ship'Access, Seed => 7);
      begin
         return Result : Result_Type do
            while Result.Steps < 1_200 and then Battle.World.Is_Undecided loop
               Flock.Simulation.Step
                 (Battle.World, Battle.Teams, Shipyard.Battles.Time_Step);
               Result.Steps := @ + 1;
               for Boid of Battle.World.Boids loop
                  if Result.Steps > 1
                    and then not Battle.World.Is_Steered (Boid)
                    and then Modular.Modular_Build
                               (Battle.World.Build (Boid.Id)).Power > 0.0
                    and then not Boid.Inert
                  then
                     Always_Steered := False;
                  end if;
               end loop;
            end loop;
            Failures := Natural (Battle.World.Computer_Failures.Length);
            for Boid of Battle.World.Boids loop
               if Boid.Team = 1 then
                  Result.Left_1 := @ + 1;
               else
                  Result.Left_2 := @ + 1;
               end if;
            end loop;
         end return;
      end Fight;

      function Member_Ship
        (Team   : Flock.Team_Id;
         Member : Positive)
         return Flock.Builds.Build_Interface'Class
      is (Shipyard.Builds.To_Build
            (Designs (if Member = 1 then Team else 2),
             (Weapons => (if Member = 3 then 2.0 else 1.0), others => 1.0)));
      --  A corvette and interceptors against interceptors. The third ship of
      --  each has better weapons.

      Mixed : Shipyard.Battles.Battle_Type :=
                Shipyard.Battles.Create
                  ([3, 3], Member_Ship'Access, Seed => 7);

      function Damage (Index : Positive) return Real
      is (Mixed.World.Boid (Index).Ship.Weapons (1).Damage);

      First : constant Result_Type := Fight;
   begin
      Check ("a team can have ships of several designs",
             Mixed.World.Build (1).Name = "corvette"
             and then Mixed.World.Build (2).Name = "interceptor"
             and then Mixed.World.Build (4).Name = "interceptor"
             and then Mixed.World.Boid (1).Wing /= Mixed.World.Boid (2).Wing);
      Check ("ships of one design can have their own technology",
             Close (Damage (3), 2.0 * Damage (2))
             and then Mixed.World.Boid (2).Wing = Mixed.World.Boid (3).Wing);
      for Step in 1 .. 300 loop
         Flock.Simulation.Step
           (Mixed.World, Mixed.Teams, Shipyard.Battles.Time_Step);
      end loop;
      Check ("a mixed team fights",
             (for some Boid of Mixed.World.Boids =>
                Boid.Team = 1 and then Boid.Last_Shot > 0.0));
      Check ("computers steer all ships that have power and computers",
             Always_Steered);
      Check ("no program fails", Failures = 0);
      Check ("ships are destroyed in a battle",
             First.Left_1 + First.Left_2 < 9);
      Check ("a battle goes the same way each time", Fight = First);
      Check ("teams only fight if they are on different sides",
             Shipyard.Battles.Create ([1, 1], Ship'Access, Seed => 7)
               .World.Is_Undecided
             and then not Shipyard.Battles.Create
               ([1, 1], Ship'Access, Seed => 7, Side => Same_Side'Access)
               .World.Is_Undecided);
      Check ("the team at home starts closest to the planet",
             (for all Boid of Planet.World.Boids =>
                (Flock.Vectors.Norm (Boid.Position) < 700.0)
                  = (Boid.Team = 2)));
   end Test_Battle;

   -----------------
   -- Test_Builds --
   -----------------

   procedure Test_Builds is
      Plain  : constant Ship_Design := Fighter;
      Build  : constant Modular.Modular_Build :=
                 Shipyard.Builds.To_Build (Plain);
      Loaded : constant Ship_Design := Fighter ([Cargo (35.5)]);

      Shielded : constant Ship_Design :=
                   Fighter
                     ([Armour (5.0), Shield_Generator (1.0),
                       Sensors (Military), Missile_Rack (3), ECM,
                       Weapon (Turret_Laser, Flock.Ships.Bottom)],
                      Hull (16.0, Compact));
      Whole    : constant Modular.Modular_Build :=
                   Shipyard.Builds.To_Build (Shielded);

      Full     : constant Ship_Design :=
                   Create ("Brim full",
                           [Hull (20.0), Armour (75.0), Bridge (Cockpit),
                            Computer (0.5, Idle), Cargo (63.5)]);
      --  15 + 30 + 1 + 254 cubic metres
   begin
      Check ("a ship weighs the same in flock", Close (Build.Mass, 35.5));
      Check ("fuel is part of that mass", Close (Build.Fuel, 1.8));
      Check ("acceleration is thrust over mass, at the scale of flock",
             Close (Accelerates (Plain), 5_600.0 / 35.5 / 25.0));
      Check ("twice the mass halves the acceleration",
             Close (Accelerates (Loaded), Accelerates (Plain) / 2.0));
      Check ("cargo makes a ship turn slowly",
             Shipyard.Builds.To_Build (Loaded).Performance.Pitch_Acceleration
             < 0.8 * Build.Performance.Pitch_Acceleration);
      Check ("too little power slows a ship down",
             Accelerates
               (Create ("Weak",
                        [Hull (20.0), Bridge (Cockpit), Computer (0.5, Idle),
                         Drive (4.0), Power_Plant (1.0), Fuel_Tank (2.0)]))
             < Accelerates (Plain) / 2.0);

      Check ("hulls have their volume and a tenth for the walls",
             (declare
                Size : constant Flock.Vectors.Vector_3 :=
                         Shipyard.Layouts.Size (Plain);
              begin
                Close (Size.X * Size.Y * Size.Z, 330.0, 1.0E-6)));
      Check ("parts fit inside the hull",
             Fits_Together (Plain) and then Fits_Together (Loaded)
             and then Fits_Together (Shielded));
      Check ("a hull can be exactly full",
             Full.Can_Be_Built and then Close (Full.Used, Full.Room)
             and then Fits_Together (Full));

      Check ("every component becomes a part",
             Whole.Parts'Length = Shielded.Components'Length);
      Check ("the computer gets its program and its speed",
             Whole.Computers'Length = 1
             and then Flock.Computers."=" (Whole.Computers (1).Program, Idle)
             and then Whole.Computers (1).Speed in 19.0 .. 20.0);
      Check ("shields, missiles and ECM work",
             Whole.Shield_Conditions'Length = 2
             and then Whole.Missiles = 3
             and then Whole.Has_ECM (1)
             and then Whole.Can_Spend (50.0));
      declare
         Better  : constant Modular.Modular_Build :=
                     Shipyard.Builds.To_Build
                       (Shielded,
                        (Weapons => 1.5, Defence => 2.0, Computers => 3.0));

         function Protection (Build : Modular.Modular_Build) return Real
         is ([for Part of Build.Parts =>
                (if Part.Kind = Modular.Armour then Part.Protection
                 else 0.0)]'Reduce ("+", 0.0));

         function Shield (Build : Modular.Modular_Build) return Real
         is ([for Part of Build.Parts =>
                (if Part.Kind = Modular.Shield_Generator
                 then Part.Shield.Strength else 0.0)]
             'Reduce ("+", 0.0));
      begin
         Check ("better weapons do more damage",
                Close (Better.Performance.Weapons (1).Damage,
                       1.5 * Whole.Performance.Weapons (1).Damage));
         Check ("better armour is like thicker armour",
                Close (1.0 - Protection (Better),
                       (1.0 - Protection (Whole)) ** 2));
         Check ("better shields take more",
                Shield (Whole) > 0.0
                and then Close (Shield (Better), 2.0 * Shield (Whole)));
         Check ("better computers are faster",
                Close (Better.Computers (1).Speed,
                       3.0 * Whole.Computers (1).Speed));
         Check ("technology weighs nothing", Close (Better.Mass, Whole.Mass));
      end;
      Check ("the best sensors count",
             Close (Whole.Performance.Sight, 250.0)
             and then Close (Build.Performance.Sight, 120.0));
      Check ("a turret on the bottom covers what is below",
             Whole.Performance.Weapon_Count = 1
             and then Close (Whole.Performance.Weapons (1).Mount.Y, -1.0)
             and then Whole.Performance.Weapons (1).Position.Y < 0.0);

      --  Armour is all around the ship, and shots meet it first
      declare
         Bare      : constant Modular.Modular_Build :=
                       Shipyard.Builds.To_Build
                         (Create ("Bare",
                                  [Hull (20.0), Bridge (Cockpit),
                                   Computer (0.5, Idle)]));
         Armoured  : constant Modular.Modular_Build :=
                       Shipyard.Builds.To_Build
                         (Create ("Armoured",
                                  [Hull (20.0), Armour (20.0),
                                   Bridge (Cockpit), Computer (0.5, Idle)]));

         function Hurt
           (Ship      : Modular.Modular_Build;
            Direction : Flock.Vectors.Vector_3)
            return Real;

         ----------
         -- Hurt --
         ----------

         function Hurt
           (Ship      : Modular.Modular_Build;
            Direction : Flock.Vectors.Vector_3)
            return Real
         is
            Hit : Modular.Modular_Build := Ship;
         begin
            Hit.Take_Damage
              ([(Damage => 20.0, Direction => Direction, others => <>)]);
            return 1.0 - Hit.Condition;
         end Hurt;

      begin
         Check ("armour helps from every side",
                (for all Face in Flock.Ships.Ship_Face =>
                   Hurt (Armoured, -Flock.Ships.Outward (Face))
                   < 0.6 * Hurt (Bare, -Flock.Ships.Outward (Face))));
      end;
   end Test_Builds;

   ----------------
   -- Test_Files --
   ----------------

   procedure Test_Files is
      LF : constant Character := Ada.Characters.Latin_1.LF;

      function Lines (Text : String) return String
      is ([for Ch of Text => (if Ch = '|' then LF else Ch)]);

      Start : constant String := "ship Test||hull|  mass 20|";
      --  4 lines

      Flock_Ships : constant String := "../../ships/";
      Own_Program : constant String := "obj/pilot.bin";

      function Program_Of
        (Name, Source : String)
         return Flock.Computers.Program_Type
      is (Program
            (Shipyard.Files.Parse
               (Lines (Start & "computer|mass 1|position 0 0 0|program "
                       & Name), Source).Items (2).Component));
      --  What a design in the file Source gets as the program Name

      function Message (Text : String) return String;
      --  What is wrong with Text, or nothing

      function Says (Text, Expected : String) return Boolean
      is (Ada.Strings.Fixed.Index (Message (Text), Expected) > 0);

      -------------
      -- Message --
      -------------

      function Message (Text : String) return String is
      begin
         declare
            Unused : constant Ship_Design :=
                       Shipyard.Files.Parse (Lines (Text), "test");
         begin
            return "";
         end;
      exception
         when E : Shipyard.Files.Design_Error =>
            return Ada.Exceptions.Exception_Message (E);
      end Message;

      Design : constant Ship_Design :=
                 Shipyard.Files.Parse
                   (Lines
                      ("# A comment|ship Patrol boat  # another|"
                       & "hull|mass 20|shape compact|"
                       & "computer|  mass 0.5|  copies 2|"
                       & "  program pilot.bin|"
                       & "  position 1 -0.5 +2|"
                       & "drive|mass 4|position -2 0 0|size auto 3 4|"
                       & "weapon|model barbette|mount left|position 1 0 0"),
                    Ships & "test");
      Items  : constant Item_Array := Design.Items;
   begin
      Check ("a design has a name", Design.Name = "Patrol boat");
      Check ("it has its components in order",
             [for Item of Items => Item.Component.Kind]
             = Kind_Array'[Hull, Computer, Drive, Weapon]);
      Check ("components have their properties",
             Shape (Items (1).Component) = Compact
             and then Copies (Items (2).Component) = 2
             and then Close (Mass (Items (3).Component), 4.0)
             and then Mount (Items (4).Component) = Flock.Ships.Left_Side);
      Check ("they are where the design says",
             Items (2).Position = (1.0, -0.5, 2.0)
             and then Items (3).Size = (0.0, 3.0, 4.0));
      Check ("programs of shipyard are found by their names",
             Program (Items (2).Component)
             = Program_Of (Ships & "../programs/pilot.bin", "test"));
      Ada.Directories.Copy_File (Flock_Ships & "closest.bin", Own_Program);
      Check ("one next to the design comes before that",
             Program_Of ("pilot.bin", Own_Program)
             = Program_Of (Flock_Ships & "closest.bin", "test"));
      Ada.Directories.Delete_File (Own_Program);
      Check ("the copies of programs of flock are up to date",
             Program_Of ("pilot.bin", "test")
             = Program_Of (Flock_Ships & "pilot.bin", "test")
             and then Program_Of ("gunner.bin", "test")
             = Program_Of (Flock_Ships & "gunner.bin", "test"));
      Check ("lines can end as on Windows",
             Shipyard.Files.Parse
               ("ship A" & Ada.Characters.Latin_1.CR & LF & "hull"
                & Ada.Characters.Latin_1.CR & LF & "mass 3"
                & Ada.Characters.Latin_1.CR & LF, "test").Name = "A");

      Check ("a file can be missing",
             (declare
                Failed : constant String := Message ("");
              begin
                Failed = "test: there is no design in it"));
      Check ("mistakes have a line number",
             Says (Start & "drive|mass x|position 0 0 0",
                   "test:6: mass needs a number"));
      Check ("numbers are plain",
             Says (Start & "drive|mass 1e3|position 0 0 0", "test:6:")
             and then Says (Start & "drive|mass 1_0|position 0 0 0",
                            "test:6:")
             and then Says (Start & "drive|mass -1|position 0 0 0",
                            "mass must be from")
             and then Says (Start & "drive|mass 5.|position 0 0 0",
                            "test:6:"));
      Check ("unknown words are mistakes",
             Says (Start & "engine", "there is no component ""engine""")
             and then Says (Start & "drive|colour red", "drive has no colour")
             and then Says (Start & "sensors|model best|position 0 0 0",
                            "model must be one of civilian, military"));
      Check ("properties can be missing or double",
             Says (Start & "drive|position 0 0 0", "test:5: drive has no mass")
             and then Says (Start & "drive|mass 1", "drive has no position")
             and then Says (Start & "drive|mass 1|mass 2",
                            "test:7: drive already has a mass"));
      Check ("a position has three numbers",
             Says (Start & "drive|mass 1|position 0 0", "three numbers")
             and then Says (Start & "drive|mass 1|position 0 0 0 0",
                            "three numbers"));
      Check ("one dimension of a size is auto",
             Says (Start & "drive|mass 1|position 0 0 0|size 1 2 3",
                   "of which one is auto")
             and then Says
               (Start & "drive|mass 1|position 0 0 0|size auto auto 3",
                "of which one is auto")
             and then Says
               (Start & "drive|mass 1|position 0 0 0|size auto 0 3",
                "at least 0.01"));
      Check ("turrets have a mount but no size",
             Says (Start & "weapon|model barbette|position 0 0 0",
                   "weapon has no mount")
             and then Says
               (Start & "weapon|model barbette|mount up|position 0 0 0|"
                & "size auto 1 1", "a turret has no size")
             and then Says
               (Start & "weapon|model pulse-laser|mount up|position 0 0 0",
                "always points forward"));
      Check ("a program can be missing",
             Says (Start & "computer|mass 1|position 0 0 0",
                   "computer has no program")
             and then Says
               (Start & "computer|mass 1|program no.bin|position 0 0 0",
                "test:7: cannot read the program no.bin"));
      Check ("a hull comes first",
             Says ("ship A|drive|mass 1|position 0 0 0",
                   "test:2: the first component must be a hull"));
      Check ("a name comes before that",
             Says ("hull|mass 1", "a design starts with")
             and then Says ("ship A""B", "needs a name of letters"));
   end Test_Files;

   ------------------
   -- Test_Layouts --
   ------------------

   procedure Test_Layouts is

      function Pair
        (Second   : Component_Type;
         Position : Flock.Vectors.Vector_3;
         Size     : Size_Type := Cube)
         return Ship_Design;
      --  A cube of 8 cubic metres in the centre of a hull that is 9.8 m wide
      --  and high inside, and Second

      ----------
      -- Pair --
      ----------

      function Pair
        (Second   : Component_Type;
         Position : Flock.Vectors.Vector_3;
         Size     : Size_Type := Cube)
         return Ship_Design
      is
      begin
         return Design : Ship_Design := Create ("Pair") do
            Design.Add (Hull (52.288, Compact));
            Design.Add (Sensors (Civilian));
            Design.Add (Second, Position, Size);
         end return;
      end Pair;

      function Faults (Design : Ship_Design) return Natural
      is (Shipyard.Layouts.Faults (Design)'Length);

      function Box
        (Design : Ship_Design)
         return Shipyard.Layouts.Box_Type
      is (Shipyard.Layouts.Boxes (Design) (3));

      Load  : constant Component_Type := Cargo (2.0);
      --  Also 8 cubic metres
      Other : constant Component_Type := Weapon (Turret_Laser);
      --  A cube of 3.1 m
      Long_One : constant Ship_Design :=
                   Pair (Load, (0.0, 3.0, 0.0), (0.0, 1.0, 1.0));
      Two      : Ship_Design := Create ("Two turrets");
   begin
      Check ("the third dimension follows from the volume",
             Box (Long_One).Size = (8.0, 1.0, 1.0)
             and then Close (Box (Pair (Load, (3.0, 0.0, 0.0))).Size.X, 2.0));
      Check ("components can touch",
             Faults (Pair (Load, (2.0, 0.0, 0.0))) = 0);
      Check ("components cannot overlap",
             Faults (Pair (Load, (1.9, 0.0, 0.0))) = 1
             and then Shipyard.Layouts.Description
                        (Pair (Load, (1.9, 0.0, 0.0)),
                         Shipyard.Layouts.Faults
                           (Pair (Load, (1.9, 0.0, 0.0))) (1))
                      = "civilian sensors overlaps cargo");
      Check ("components can go up to the walls",
             Faults (Pair (Load, (0.0, 0.0, 3.9))) = 0
             and then Faults (Pair (Load, (0.0, 0.0, 3.95))) = 1
             and then Faults (Pair (Load, (-3.95, 0.0, 0.0))) = 1);
      Check ("a bad layout cannot be built",
             Has (Pair (Load, (1.9, 0.0, 0.0)), Bad_Layout));
      Check ("a turret has to stand on the hull",
             Faults (Pair (Other, (0.0, 0.0, 0.0))) = 0
             and then Faults (Pair (Other, (4.5, 0.0, 0.0))) = 1);

      Two.Add (Hull (50.0));
      Two.Add (Other);
      Two.Add (Other, (2.0, 0.0, 0.0));
      Check ("turrets cannot overlap", Faults (Two) = 1);

      Two := Create ("Between");
      Two.Add (Hull (50.0));
      Two.Add (Weapon (Turret_Laser, Flock.Ships.Stern));
      Two.Add (Hull (50.0));
      Check ("a turret cannot be inside the next hull", Faults (Two) = 1);
   end Test_Layouts;

   ----------------
   -- Test_Ships --
   ----------------

   procedure Test_Ships is
      procedure Test_Ship (File : String);

      ---------------
      -- Test_Ship --
      ---------------

      procedure Test_Ship (File : String) is
         Design : constant Ship_Design := Shipyard.Files.Read (Ships & File);
      begin
         Check (File & " has no problems",
                (for all Problem of Design.Problems => not Problem));
         Check (File & " fits together", Fits_Together (Design));
         Check (File & " weighs the same in flock",
                Close (Shipyard.Builds.To_Build (Design).Mass, Design.Mass));
      end Test_Ship;

   begin
      Test_Ship ("interceptor.design");
      Test_Ship ("corvette.design");
      Test_Ship ("freighter.design");
      Test_Ship ("frigate.design");
   end Test_Ships;

   ---------------------
   -- Test_Components --
   ---------------------

   procedure Test_Components is
      Small, Large : Component_Type;
   begin
      Check ("the mass of a hull decides its room",
             Close (Room (Hull (10.0)), 150.0)
             and then Close (Room (Hull (20.0)), 300.0));
      Check ("a dispersed hull has more room but is weaker",
             Room (Hull (10.0, Dispersed)) > Room (Hull (10.0))
             and then Strength (Hull (10.0, Dispersed))
                      < Strength (Hull (10.0)));

      Small := Drive (2.0);
      Large := Drive (6.0);
      Check ("a bigger drive has more of everything",
             Close (Thrust (Large), 3.0 * Thrust (Small))
             and then Volume (Large) > Volume (Small)
             and then Power_Needed (Large) > Power_Needed (Small)
             and then Strength (Large) > Strength (Small));
      Check ("a bigger power plant gives more",
             Output (Power_Plant (3.0)) > Output (Power_Plant (2.0)));
      Check ("a bigger shield generator is stronger",
             Shield_Strength (Shield_Generator (4.0))
             > Shield_Strength (Shield_Generator (2.0)));
      Check ("fuel has most explodium, then power plants, then engines",
             Explodium (Fuel_Tank (5.0)) > Explodium (Power_Plant (5.0))
             and then Explodium (Power_Plant (5.0)) > Explodium (Drive (5.0))
             and then Close (Explodium (Drive (5.0)),
                             Explodium (Thrusters (5.0)))
             and then Explodium (Drive (5.0)) > Explodium (Cargo (5.0))
             and then Explodium (Cargo (5.0)) > 0.0
             and then Explodium (Hull (5.0)) = 0.0);
      Check ("ships in flock have the explodium of their components",
             (declare
                Design : constant Ship_Design := Fighter;
              begin
                (for all I in Design.Components'Range =>
                   Close (Shipyard.Builds.To_Build (Design).Explodium (I),
                          Explodium (Design.Components (I))))));
      Check ("bigger components cost more",
             Cost (Drive (4.0)) > Cost (Drive (2.0))
             and then Close (Cost (Missile_Rack (6)),
                             3.0 * Cost (Missile_Rack (2))));
      Check ("fuel is bulky, and armour is not",
             Volume (Fuel_Tank (1.0)) > 50.0 * Volume (Armour (1.0)));
      Check ("armour is thinner on a large ship",
             Protection (Armour (5.0), 100.0)
             > Protection (Armour (5.0), 400.0));
      Check ("all presets have a mass, a volume and a strength",
             (for all Component of Component_Array'
                [Bridge (Cockpit), Bridge (Standard_Bridge),
                 Bridge (Command_Bridge), Sensors (Civilian),
                 Sensors (Military), Sensors (Advanced),
                 Weapon (Pulse_Laser), Weapon (Turret_Laser),
                 Weapon (Barbette), Weapon (Point_Defence),
                 Missile_Rack (1), ECM] =>
                Cost (Component) > 0.0
                and then Mass (Component) > 0.0
                and then Volume (Component) > 0.0
                and then Strength (Component) > 0.0));
   end Test_Components;

   ------------------
   -- Test_Designs --
   ------------------

   procedure Test_Designs is
      Two_Hulls : constant Ship_Design :=
                    Create ("Two hulls",
                            [Hull (20.0), Bridge (Standard_Bridge),
                             Hull (10.0), Drive (4.0), Fuel_Tank (1.0)]);
   begin
      Check ("components go into the last hull",
             Two_Hulls.Hull_Count = 2
             and then Two_Hulls.Contents (1)'Length = 1
             and then Two_Hulls.Contents (2)'Length = 2
             and then Close (Two_Hulls.Used (1), 120.0)
             and then Close (Two_Hulls.Used (2), 38.0));
      Check ("mass adds up", Close (Two_Hulls.Mass, 50.0));
      Check ("room adds up", Close (Two_Hulls.Room, 450.0));
      Check ("cost adds up",
             Close (Two_Hulls.Cost,
                    [for Component of Two_Hulls.Components =>
                       Cost (Component)]'Reduce ("+", 0.0)));

      Check ("a ship without a jump drive cannot jump",
             Fighter.Jump_Range = 0.0);
      Check ("a tenth of the mass in jump drives gives a light year",
             Close (Fighter ([Jump_Drive (Fighter.Mass / 9.0)]).Jump_Range,
                    1.0));
      Check ("two jump drives do as much as one of the same mass",
             Close (Fighter ([Jump_Drive (2.0), Jump_Drive (3.0)]).Jump_Range,
                    Fighter ([Jump_Drive (5.0)]).Jump_Range));

      Check ("a good design has no problems",
             (for all Problem of Fighter.Problems => not Problem));
      Check ("a ship needs a hull",
             Has (Create ("Nothing", []), No_Hull));
      Check ("a hull can be too full",
             Has (Fighter ([Cargo (100.0)]), Too_Full));
      Check ("room in one hull does not help another",
             Has (Create ("Lopsided",
                          [Hull (100.0), Hull (1.0), Cargo (10.0)]),
                  Too_Full));
      Check ("a ship needs one bridge",
             Has (Create ("Empty", [Hull (10.0)]), No_Bridge)
             and then Has (Fighter ([Bridge (Cockpit)]), Too_Many_Bridges));
      Check ("a ship needs a computer",
             Has (Create ("Empty", [Hull (10.0), Bridge (Cockpit)]),
                  No_Computer)
             and then not Create ("Empty", [Hull (10.0), Bridge (Cockpit)])
                            .Can_Be_Built);
      Check ("a ship can have 8 computers",
             Fighter ([1 .. 7 => Computer (0.1, Idle)]).Can_Be_Built
             and then Has (Fighter ([1 .. 8 => Computer (0.1, Idle)]),
                           Too_Many_Computers));
      Check ("a large ship needs more than a cockpit",
             Has (Fighter (Hull => Hull (21.0)), Bridge_Too_Small)
             and then not Has (Fighter, Bridge_Too_Small));
      Check ("weapons need hardpoints",
             Fighter.Hardpoints = 2
             and then not Has (Fighter ([1 .. 2 => Weapon (Pulse_Laser)]),
                               Too_Many_Weapons)
             and then Has (Fighter ([1 .. 3 => Weapon (Pulse_Laser)]),
                           Too_Many_Weapons));
      Check ("point defence does not need those of other weapons",
             not Has (Fighter ([1 .. 2 => Weapon (Pulse_Laser)]
                               & [1 .. 2 => Weapon (Point_Defence)]),
                      Too_Many_Weapons)
             and then Has (Fighter ([1 .. 3 => Weapon (Point_Defence)]),
                           Too_Many_Weapons)
             and then Fighter ([Weapon (Pulse_Laser), Weapon (Point_Defence)])
                        .Point_Defences = 1);
      Check ("only point defence follows missiles",
             (for all Model in Weapon_Model =>
                Flock.Ships.Follows_Missiles (Laser (Weapon (Model)))
                = (Model = Point_Defence)));
      Check ("one shield generator and one ECM",
             Has (Fighter ([1 .. 2 => Shield_Generator (0.5)]),
                  Too_Many_Shields)
             and then Has (Fighter ([1 .. 2 => ECM]), Too_Many_ECMs));

      declare
         Station : constant Ship_Design :=
                     Create ("Station",
                             [Hull (20.0), Bridge (Cockpit), ECM,
                              Computer (0.5, Idle)]);
      begin
         Check ("a station can be built, with warnings",
                Station.Can_Be_Built and then Has (Station, No_Drive)
                and then Has (Station, Short_Of_Power));
      end;
   end Test_Designs;

begin
   Test_Components;
   Test_Designs;
   Test_Builds;
   Test_Layouts;
   Test_Files;
   Test_Ships;
   Test_Battle;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("All tests passed");
   else
      Ada.Text_IO.Put_Line (Failures'Image & " tests failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Shipyard_Tests;
