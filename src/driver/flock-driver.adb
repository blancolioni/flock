with Ada.Characters.Handling;
with Ada.Command_Line;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Exceptions;
with Ada.Numerics;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with GNAT.Command_Line;
with GNAT.Strings;

with Flock.Behaviours;
with Flock.Boids;
with Flock.Builds.Elite;
with Flock.Builds.Modular.Files;
with Flock.Computers;
with Flock.Metrics;
with Flock.Output.Json;
with Flock.Scenarios;
with Flock.Ships;
with Flock.Simulation;
with Flock.Worlds;

procedure Flock.Driver is

   use type Flock.Boids.Flight_Model;

   Usage_Error : exception;

   package Design_Maps is
     new Ada.Containers.Indefinite_Ordered_Maps
       (String, Flock.Builds.Modular.Modular_Build,
        "=" => Flock.Builds.Modular."=");

   Designs : Design_Maps.Map;
   --  Those that have been read from a file, by its path

   Scenario    : aliased GNAT.Strings.String_Access;
   Output_Path : aliased GNAT.Strings.String_Access;
   Time_Step   : aliased GNAT.Strings.String_Access;
   Step_Count  : aliased GNAT.Strings.String_Access;
   Frame_Every : aliased GNAT.Strings.String_Access;
   Boid_Count  : aliased GNAT.Strings.String_Access;
   Team_Count  : aliased GNAT.Strings.String_Access;
   Seed        : aliased GNAT.Strings.String_Access;
   Cruise      : aliased GNAT.Strings.String_Access;
   View        : aliased GNAT.Strings.String_Access;
   Neighbours  : aliased GNAT.Strings.String_Access;
   Flight      : aliased GNAT.Strings.String_Access;
   Hunters     : aliased GNAT.Strings.String_Access;
   Shields     : aliased GNAT.Strings.String_Access;
   Describe    : aliased Boolean := False;
   Best_Side   : aliased GNAT.Strings.String_Access;
   Break_Off   : aliased GNAT.Strings.String_Access;
   Save_Fuel   : aliased GNAT.Strings.String_Access;
   Close_In    : aliased GNAT.Strings.String_Access;
   Concentrate : aliased GNAT.Strings.String_Access;
   Evade       : aliased GNAT.Strings.String_Access;
   Guard_Walls : aliased GNAT.Strings.String_Access;
   Pods        : aliased GNAT.Strings.String_Access;
   Roll_Away   : aliased GNAT.Strings.String_Access;
   Tactics     : aliased GNAT.Strings.String_Access;
   Ships       : aliased GNAT.Strings.String_Access;
   Fuel        : aliased GNAT.Strings.String_Access;
   No_Alarm    : aliased Boolean := False;
   No_Avoid    : aliased Boolean := False;
   No_Priority : aliased Boolean := False;
   Teams_Alike : aliased Boolean := False;
   Same_Ships  : aliased Boolean := False;
   Planet      : aliased Boolean := False;
   No_Thargons : aliased Boolean := False;
   No_Missiles : aliased Boolean := False;
   Missiles    : aliased GNAT.Strings.String_Access;
   ECM         : aliased Boolean := False;
   Thargons_Flock : aliased Boolean := False;

   procedure Load_Options;

   function To_Integer
     (Switch  : String;
      Image   : String;
      Default : Integer;
      Minimum : Integer)
      return Integer;

   function To_Positive_Real
     (Switch  : String;
      Image   : String;
      Default : Positive_Real)
      return Positive_Real;

   function Chosen_Boid_Count return Positive
   is (To_Integer
         ("--boids", Boid_Count.all,
          (if Scenario.all = "delivery" then 8 else 100), 1));

   function Chosen_Team_Count return Positive
   is (To_Integer ("--teams", Team_Count.all, 1, 1));

   function Chosen_Seed return Integer
   is (To_Integer ("--seed", Seed.all, 1, Integer'First));

   procedure Run
     (World               : in out Flock.Worlds.World_Type;
      Behaviours          : not null access
        function (Team : Team_Id) return Flock.Behaviours.Behaviour_List;
      Default_Time_Step   : Positive_Real;
      Default_Step_Count  : Natural;
      Default_Frame_Every : Positive);

   procedure Report
     (Label : String;
      World : Flock.Worlds.World_Type);

   procedure Report_Arrivals (World : Flock.Worlds.World_Type);
   --  Say for each team in a delivery how many ships arrived, and how much of
   --  the fuel that they started with they had left

   function Chosen_Senses
     (Default : Flock.Boids.Senses_Type)
      return Flock.Boids.Senses_Type;

   function Item
     (List  : String;
      Index : Positive)
      return String;
   --  One item from a list with commas, or the last if there are fewer

   function Item_Count (List : String) return Positive
   is (1 + [for C of List => (if C = ',' then 1 else 0)]'Reduce ("+", 0));

   function Is_Convoy return Boolean
   is (Scenario.all = "convoy");

   function Is_Delivery return Boolean
   is (Scenario.all = "delivery");

   function Ship_List return String
   is (if Ships.all /= "" then Ships.all
       elsif Is_Convoy then "trader,light-fighter,scout"
       elsif Is_Delivery then "trader"
       else "");

   function Chosen_Sizes return Flock.Scenarios.Team_Sizes;
   --  The number of boids in each team, for a battle or convoy

   function Chosen_Ship
     (Team : Team_Id)
      return Flock.Builds.Build_Interface'Class;

   function Is_File (Ship : String) return Boolean
   is (Ship'Length > 5 and then Ship (Ship'Last - 4 .. Ship'Last) = ".ship");
   --  Whether this item of --ships is a file with a design

   function Design_From_File
     (Path : String)
      return Flock.Builds.Modular.Modular_Build;

   function Fuelled
     (Build : Flock.Builds.Modular.Modular_Build)
      return Flock.Builds.Modular.Modular_Build;
   --  The same ship with the chosen amount of fuel

   procedure Check_Names (Last : Team_Id);
   --  The viewer tells designs apart by their name, so teams up to Last
   --  cannot fly different ones with the same name

   procedure Describe_Ships;
   --  Say what each of the chosen ships can do

   function Is_On
     (Switch  : String;
      List    : String;
      Team    : Team_Id;
      Default : Boolean)
      return Boolean;
   --  What List, the value of Switch, says for Team

   function Has_Shields (Team : Team_Id) return Boolean
   is (Is_On ("--shields", Shields.all, Team, Default => False));

   function Flies_Modular_Ship (Team : Team_Id) return Boolean
   is (Chosen_Ship (Team) in Flock.Builds.Modular.Modular_Build'Class);

   function Chosen_Flight (Team : Team_Id) return Flock.Boids.Flight_Model;
   --  Classic by default, unless there is gravity, which it ignores, or the
   --  ship is made from parts, which has engines that use fuel

   function Chosen_Character
     (Team : Team_Id)
      return Flock.Scenarios.Character_Type
   is (if Chosen_Flight (Team) = Flock.Boids.Free
       then Flock.Scenarios.Plain
       else Flock.Scenarios.Ship_Character
              (Chosen_Ship (if Teams_Alike then 1 else Team)
                 .Performance.Kind));

   function Flock_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (if Cruise.all = ""
       then Flock.Scenarios.Flocking_Behaviours (Chosen_Character (Team))
       else Flock.Scenarios.Cruising_Behaviours
              (To_Positive_Real
                 ("--cruise-speed", Cruise.all, Default => 1.0),
               Chosen_Character (Team)));

   function Tour_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Tour_Behaviours
         (Prioritise => not No_Priority,
          Character  => Chosen_Character (Team)));

   function Planet_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Planet_Behaviours
         (Avoid_Obstacles => not No_Avoid,
          Prioritise      => not No_Priority,
          Character       => Chosen_Character (Team)));

   function Delivery_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Delivery_Behaviours (Chosen_Character (Team)));

   function Hunt_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (if Team = Flock.Scenarios.Hunter_Team
       then Flock.Scenarios.Hunter_Behaviours
       else Flock.Scenarios.Prey_Behaviours (Chosen_Character (Team)));

   type Tactics_Type is
     (Alone, Fight, Flock_Together, Focus, Line, Motherships, Pincer,
      Spread);

   function Chosen_Evasion (Team : Team_Id) return Flock.Worlds.Evade_Choice;
   function Chosen_Pods (Team : Team_Id) return Natural;
   function Chosen_Roll (Team : Team_Id) return Flock.Worlds.Roll_Choice;

   function Chosen_Tactics (Team : Team_Id) return Tactics_Type;

   function Chosen_Missiles
     (Team : Team_Id)
      return Flock.Worlds.Missile_Use;

   function Battle_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Fighter_Behaviours
         (Character => Chosen_Character (Team),
          Flocking  => Chosen_Tactics (Team) /= Alone,
          Planet    => Planet));

   function Voyage_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (if Team = Flock.Scenarios.Convoy_Team
       then Flock.Scenarios.Convoy_Behaviours
         (Chosen_Character (Team), Chosen_Tactics (Team) /= Alone,
          Fights => Chosen_Tactics (Team) = Fight)
       elsif Team = Flock.Scenarios.Escort_Team
       then Flock.Scenarios.Escort_Behaviours
         (Chosen_Character (Team), Chosen_Tactics (Team) /= Alone)
       else Battle_Behaviours (Team));

   function Concentrates (Team : Team_Id) return Boolean;

   function Chosen_Habits (Team : Team_Id) return Flock.Worlds.Fighter_Type;

   function Thargon_Behaviours
     (Unused_Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Fighter_Behaviours
         (Character =>
            Flock.Scenarios.Ship_Character (Flock.Ships.Kind_Thargon),
          Flocking  => Thargons_Flock,
          Planet    => Planet));

   function Carried_Behaviours
     (Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is (Flock.Scenarios.Carried_Behaviours
         (Character =>
            Flock.Scenarios.Ship_Character
              (Chosen_Ship (Team).Fighter.Performance.Kind),
          Flocking  => Chosen_Tactics (Team) /= Alone,
          Planet    => Planet));

   function No_Behaviours
     (Unused_Team : Team_Id)
      return Flock.Behaviours.Behaviour_List;

   Ship_Frame_Every : constant := 5;
   --  A ship can roll a long way in ten steps

   -----------------
   -- Check_Names --
   -----------------

   procedure Check_Names (Last : Team_Id) is
      use Flock.Builds;
      use type Modular.Part_Type;
      use type Modular.Part_Kind;

      function Same_Parts (Left, Right : Modular.Part_Array) return Boolean
      is (for all I in 1 .. Integer'Max (Left'Length, Right'Length) =>
            (if I > Left'Length
             then Right (I).Kind = Modular.Shield_Generator
             elsif I > Right'Length
             then Left (I).Kind = Modular.Shield_Generator
             else Left (I) = Right (I)));
      --  One team can have shields while another does not

      function Same_Design
        (Left, Right : Build_Interface'Class)
         return Boolean
      is ((Left in Modular.Modular_Build'Class)
            = (Right in Modular.Modular_Build'Class)
          and then
            (Left not in Modular.Modular_Build'Class
             or else Same_Parts (Modular.Modular_Build (Left).Parts,
                                 Modular.Modular_Build (Right).Parts)));

   begin
      for Team in 2 .. Last loop
         for Other in 1 .. Team - 1 loop
            declare
               This : constant Build_Interface'Class := Chosen_Ship (Team);
               That : constant Build_Interface'Class := Chosen_Ship (Other);
            begin
               if This.Name = That.Name
                 and then not Same_Design (This, That)
               then
                  raise Usage_Error with
                    "teams" & Other'Image & " and" & Team'Image
                    & " fly different ships with the same name, "
                    & This.Name;
               end if;
            end;
         end loop;
      end loop;
   end Check_Names;

   --------------------
   -- Chosen_Evasion --
   --------------------

   function Chosen_Evasion (Team : Team_Id) return Flock.Worlds.Evade_Choice
   is
      Choice : constant String := Item (Evade.all, Positive (Team));
   begin
      if Choice in "" | "idle" then
         return Flock.Worlds.When_Idle;
      elsif Choice = "on" then
         return Flock.Worlds.Always;
      elsif Choice = "off" then
         return Flock.Worlds.Never;
      else
         raise Usage_Error with "--evade must be on, idle or off";
      end if;
   end Chosen_Evasion;

   -------------------
   -- Chosen_Habits --
   -------------------

   function Chosen_Habits (Team : Team_Id) return Flock.Worlds.Fighter_Type
   is (Share  => (case Chosen_Tactics (Team) is
                     when Focus  => 0.5,
                     when Spread => 1.3,
                     when others => 1.0),
       Hidden_By_Obstacles => Planet,
       Launches => not No_Thargons,
       Missiles => Chosen_Missiles (Team),
       ECM => ECM,
       Shows_Best_Side => Is_On ("--best-side", Best_Side.all, Team, True),
       Keeps_Line => Chosen_Tactics (Team) in Line | Pincer,
       Splits => Chosen_Tactics (Team) = Pincer,
       Rolls_Away => Chosen_Roll (Team),
       Evades => Chosen_Evasion (Team),
       Pods => Chosen_Pods (Team),
       Guards_Walls =>
         Is_On ("--guard-walls", Guard_Walls.all, Team, True),
       Concentrates => Concentrates (Team),
       Closes_In => Is_On ("--close-in", Close_In.all, Team, False),
       Breaks_Off => Is_On ("--break-off", Break_Off.all, Team, False),
       Saves_Fuel => Is_On ("--save-fuel", Save_Fuel.all, Team, False),
       Mothership_Cost =>
         (if Chosen_Tactics (Team) = Motherships then 0.3 else 1.0),
       others => <>);

   -------------------
   -- Chosen_Senses --
   -------------------

   function Chosen_Senses
     (Default : Flock.Boids.Senses_Type)
      return Flock.Boids.Senses_Type
   is
      Degree : constant := Ada.Numerics.Pi / 180.0;
      Angle  : constant Positive_Real :=
                 To_Positive_Real
                   ("--field-of-view", View.all,
                    Default.Field_Of_View / Degree);
   begin
      if View.all /= "" and then Angle > 360.0 then
         raise Usage_Error with "--field-of-view must be at most 360";
      end if;
      return
        (Field_Of_View =>
           (if View.all = "" then Default.Field_Of_View else Angle * Degree),
         Max_Teammates =>
           (if Neighbours.all = "all" then Positive'Last
            else To_Integer
                   ("--neighbours", Neighbours.all,
                    Default.Max_Teammates, 1)));
   end Chosen_Senses;

   -------------------
   -- Chosen_Flight --
   -------------------

   function Chosen_Flight (Team : Team_Id) return Flock.Boids.Flight_Model is
      Has_Gravity : constant Boolean :=
                      Planet or else Scenario.all in "planet" | "orbit";
      Choice      : constant String := Item (Flight.all, Positive (Team));
   begin
      if Choice = "" then
         return (if Planet or else Is_Convoy or else Is_Delivery
                   or else Flies_Modular_Ship (Team)
                 then Flock.Boids.Newtonian
                 elsif Has_Gravity then Flock.Boids.Free
                 else Flock.Boids.Classic);
      elsif Choice = "free" then
         return Flock.Boids.Free;
      elsif Choice = "newtonian" then
         return Flock.Boids.Newtonian;
      elsif Choice /= "classic" then
         raise Usage_Error with
           "--flight must be classic, newtonian or free";
      elsif Has_Gravity then
         raise Usage_Error with
           "--flight=classic ignores gravity, which this scenario needs";
      else
         return Flock.Boids.Classic;
      end if;
   end Chosen_Flight;

   ---------------------
   -- Chosen_Missiles --
   ---------------------

   function Chosen_Missiles
     (Team : Team_Id)
      return Flock.Worlds.Missile_Use
   is
      Choice : constant String := Item (Missiles.all, Positive (Team));
   begin
      if No_Missiles or else Choice = "none" then
         return Flock.Worlds.No_Missiles;
      elsif Choice in "" | "early" then
         return Flock.Worlds.Fire_Early;
      elsif Choice = "save" then
         return Flock.Worlds.Save_For_Fleeing;
      else
         raise Usage_Error with "--missiles must be early, save or none";
      end if;
   end Chosen_Missiles;

   -----------------
   -- Chosen_Ship --
   -----------------

   function Chosen_Ship
     (Team : Team_Id)
      return Flock.Builds.Build_Interface'Class is
      Number : constant Team_Id := (if Same_Ships then 1 else Team);
      Choice : constant String := Item (Ship_List, Positive (Number));

      function Elite_Ship
        (Build : Flock.Builds.Elite.Elite_Build)
         return Flock.Builds.Elite.Elite_Build
      is (if Has_Shields (Team) then Build.With_Shields else Build);

      function Modular_Ship
        (Kind : Flock.Builds.Modular.Modular_Kind)
         return Flock.Builds.Modular.Modular_Build
      is (if Has_Shields (Team)
          then Fuelled (Flock.Builds.Modular.Design (Kind)).With_Shields
          else Fuelled (Flock.Builds.Modular.Design (Kind)));

   begin
      if Ship_List = "" then
         return Elite_Ship (Flock.Builds.Elite.Team_Ship (Number));
      elsif Choice = "cobra" then
         return Elite_Ship (Flock.Builds.Elite.Cobra_Mark_III);
      elsif Choice = "fer-de-lance" then
         return Elite_Ship (Flock.Builds.Elite.Fer_De_Lance);
      elsif Choice = "viper" then
         return Elite_Ship (Flock.Builds.Elite.Viper);
      elsif Choice = "thargoid" then
         return Elite_Ship (Flock.Builds.Elite.Thargoid);
      elsif Choice = "light-fighter" then
         return Modular_Ship (Flock.Ships.Kind_Light_Fighter);
      elsif Choice = "scout" then
         return Modular_Ship (Flock.Ships.Kind_Scout);
      elsif Choice = "trader" then
         return Modular_Ship (Flock.Ships.Kind_Trader);
      elsif Is_File (Choice) then
         return Build : constant Flock.Builds.Modular.Modular_Build :=
           Fuelled (Design_From_File (Choice))
         do
            if Has_Shields (Team)
              and then Build.Shield_Conditions'Length = 0
            then
               raise Usage_Error with
                 "--shields=on needs a shield-generator in " & Choice;
            end if;
         end return;
      else
         raise Usage_Error with
           "--ships must be cobra, fer-de-lance, viper, thargoid,"
           & " light-fighter, scout, trader or a file that ends in .ship";
      end if;
   end Chosen_Ship;

   ------------------
   -- Chosen_Sizes --
   ------------------

   function Chosen_Sizes return Flock.Scenarios.Team_Sizes is
      List  : constant String :=
                (if Boid_Count.all = "" and then Is_Convoy
                 then "6,12,4" else Boid_Count.all);
      Sizes : constant Positive := Item_Count (List);
      Count : constant Positive :=
                (if Is_Convoy then Sizes else To_Integer
                  ("--teams", Team_Count.all,
                   Integer'Max (2, Integer'Max
                     (Sizes, Item_Count (Ships.all))), 2));
   begin
      if Is_Convoy and then Sizes not in 2 .. 3 then
         raise Usage_Error with
           "--boids must have the numbers of traders, raiders and, if any,"
           & " escorts";
      end if;
      if Item_Count (Ships.all) > Count then
         raise Usage_Error with "--ships has more ships than there are teams";
      elsif Sizes = 1 then
         return [for Team in 1 .. Team_Id (Count) =>
                   (Chosen_Boid_Count + Count - Positive (Team)) / Count];
      elsif Sizes /= Count then
         raise Usage_Error with
           "--boids must be one number, or one for each team";
      end if;

      return Result : Flock.Scenarios.Team_Sizes (1 .. Team_Id (Count)) do
         for Team in Result'Range loop
            Result (Team) :=
              To_Integer
                ("--boids", Item (List, Positive (Team)), 0, 1);
         end loop;
      end return;
   end Chosen_Sizes;

   -----------------
   -- Chosen_Pods --
   -----------------

   function Chosen_Pods (Team : Team_Id) return Natural is
      Most  : constant := Flock.Ships.Max_Pods;
      Count : constant Natural :=
                To_Integer ("--pods", Item (Pods.all, Positive (Team)), 0, 0);
   begin
      if Count > Most then
         raise Usage_Error with "--pods can be at most 20";
      end if;
      return Count;
   end Chosen_Pods;

   -----------------
   -- Chosen_Roll --
   -----------------

   function Chosen_Roll (Team : Team_Id) return Flock.Worlds.Roll_Choice is
      Choice : constant String := Item (Roll_Away.all, Positive (Team));
   begin
      if Choice in "" | "on" then
         return Flock.Worlds.From_Waves;
      elsif Choice = "off" then
         return Flock.Worlds.Never;
      elsif Choice = "walls" then
         return Flock.Worlds.With_Weak_Walls;
      else
         raise Usage_Error with "--roll-away must be on, walls or off";
      end if;
   end Chosen_Roll;

   --------------------
   -- Chosen_Tactics --
   --------------------

   function Chosen_Tactics (Team : Team_Id) return Tactics_Type is
      Choice : constant String := Item (Tactics.all, Positive (Team));
   begin
      if Choice in "" | "flock" then
         return Flock_Together;
      elsif Choice = "focus" then
         return Focus;
      elsif Choice = "motherships" then
         return Motherships;
      elsif Choice = "line" then
         if Is_Convoy then
            raise Usage_Error with "--tactics=line is only for battle";
         end if;
         return Line;
      elsif Choice = "pincer" then
         if Is_Convoy then
            raise Usage_Error with "--tactics=pincer is only for battle";
         end if;
         return Pincer;
      elsif Choice = "spread" then
         return Spread;
      elsif Choice = "alone" then
         return Alone;
      elsif Choice = "fight" then
         if not Is_Convoy or else Team /= Flock.Scenarios.Convoy_Team then
            raise Usage_Error with
              "--tactics=fight is only for the traders of a convoy";
         end if;
         return Fight;
      else
         raise Usage_Error with
           "--tactics must be flock, spread, focus, line, pincer, alone or"
           & " motherships";
      end if;
   end Chosen_Tactics;

   ------------------
   -- Concentrates --
   ------------------

   function Concentrates (Team : Team_Id) return Boolean is
   begin
      return Result : constant Boolean :=
        Is_On ("--concentrate", Concentrate.all, Team, False)
      do
         if Result and then Chosen_Tactics (Team) not in Line | Pincer then
            raise Usage_Error
              with "--concentrate is only for --tactics=line and pincer";
         end if;
      end return;
   end Concentrates;

   --------------------
   -- Describe_Ships --
   --------------------

   procedure Describe_Ships is
      type Rounded is delta 0.01 digits 12;

      function Image (Value : Real) return String
      is (Ada.Strings.Fixed.Trim
            (Rounded'Round (Value)'Image, Ada.Strings.Both));

      procedure Put (Label, Value : String);

      procedure Put_Build (Build : Flock.Builds.Modular.Modular_Build);
      --  What only a ship made from parts has

      ---------
      -- Put --
      ---------

      procedure Put (Label, Value : String) is
      begin
         Ada.Text_IO.Put_Line
           ("  " & Ada.Strings.Fixed.Head (Label, 14) & Value);
      end Put;

      ---------------
      -- Put_Build --
      ---------------

      procedure Put_Build (Build : Flock.Builds.Modular.Modular_Build) is
         Force : constant Real := Build.Performance.Acceleration * Build.Mass;
      begin
         Put ("Mass", Image (Build.Mass) & " t, of which fuel "
              & Image (Build.Fuel) & " t");
         Put ("Power", Image (100.0 * Build.Power)
              & "% of what its parts need");
         if Force > 0.0 then
            Put ("Fuel lasts",
                 Image (Build.Fuel
                        / (Force * Flock.Builds.Modular.Fuel_Per_Impulse)
                        / 60.0)
                 & " minutes flat out");
         end if;
         for Part of Build.Parts loop
            if Part.Kind in Flock.Builds.Modular.Band_Drive then
               Put ("Bands", "above and below, with walls of "
                    & Image (Part.Bands.Strength) & " that gain "
                    & Image (Part.Bands.Recharge_Rate) & " per second");
            elsif Part.Kind in Flock.Builds.Modular.Launcher then
               Put ("Launcher",
                    Ada.Characters.Handling.To_Lower
                      (Ada.Strings.Fixed.Translate
                         (Part.Face'Image,
                          Ada.Strings.Maps.To_Mapping ("_", " ")))
                    & ", " & Image (Real (Part.Tubes)) & " at once");
            elsif Part.Kind in Flock.Builds.Modular.Computer then
               Put ("Computer", Image (Part.Speed)
                    & " ms per second for a program of"
                    & Flock.Computers.Size (Part.Program)'Image & " bytes"
                    & (if Part.Copies = 1 then ""
                       else ", shared by" & Part.Copies'Image
                            & " copies of its tables"));
            elsif Part.Kind in Flock.Builds.Modular.Shield_Generator then
               Put ("Shields", Image (Part.Shield.Strength)
                    & " at each end, and "
                    & Image (Part.Shield.Recharge_Rate) & " more per second");
            elsif Part.Kind in Flock.Builds.Modular.ECM then
               Put ("ECM", Image (Part.Store) & " of energy, and "
                    & Image (Part.Charging) & " more per second");
            end if;
         end loop;
      end Put_Build;

   begin
      for Team in 1 .. Team_Id (Item_Count (Ship_List)) loop
         declare
            Build : constant Flock.Builds.Build_Interface'Class :=
                      Chosen_Ship (Team);
            Ship  : constant Flock.Ships.Performance_Type :=
                      Build.Performance;
         begin
            Ada.Text_IO.Put_Line (Build.Name);
            if Build in Flock.Builds.Modular.Modular_Build'Class then
               Put_Build (Flock.Builds.Modular.Modular_Build (Build));
            end if;
            if Build.Fighters > 0 then
               Put ("Carries",
                    Ada.Strings.Fixed.Trim
                      (Build.Fighters'Image, Ada.Strings.Both)
                    & " of " & Build.Fighter.Name);
            end if;
            Put ("Radius", Image (Ship.Radius) & " m");
            if Flock.Ships.Is_Large (Ship) then
               Put ("Large ship", "each gunner chooses a target");
            end if;
            Put ("Acceleration", Image (Ship.Acceleration) & " m/s^2");
            Put ("Turn rates",
                 "pitch " & Image (Ship.Max_Pitch_Rate)
                 & ", yaw " & Image (Ship.Max_Yaw_Rate)
                 & ", roll " & Image (Ship.Max_Roll_Rate) & " rad/s");
            Put ("Can take",
                 Image (Build.Toughness (Flock.Ships.Front))
                 & " from the front, "
                 & Image (Build.Toughness (Flock.Ships.Back))
                 & " from the back"
                 & (if Build.Shield_Conditions'Length > 0
                    then ", with its shields" else ""));
            for Laser of Ship.Weapons (1 .. Ship.Weapon_Count) loop
               Put ((if Laser.Point_Defence then "Point defence"
                     elsif Laser.Breaks_Walls then "Lance"
                     elsif Laser.Turret then "Turret" else "Fixed laser"),
                    (if Laser.Breaks_Walls then "a wall"
                     else Image (Laser.Damage)) & " every "
                    & Image (Laser.Interval) & " s, up to "
                    & Image (Laser.Reach) & " m");
            end loop;
            if Build.Missiles > 0 then
               Put ("Missiles",
                    Ada.Strings.Fixed.Trim
                      (Build.Missiles'Image, Ada.Strings.Both));
            end if;
            if Ship.Fights_At > 0.0 then
               Put ("Fights at", Image (Ship.Fights_At) & " m");
            end if;
            if Ship.Sight < Real'Last then
               Put ("Sees", Image (Ship.Sight) & " m");
            end if;
         end;
      end loop;
   end Describe_Ships;

   ----------------------
   -- Design_From_File --
   ----------------------

   function Design_From_File
     (Path : String)
      return Flock.Builds.Modular.Modular_Build
   is
   begin
      if not Designs.Contains (Path) then
         Designs.Insert (Path, Flock.Builds.Modular.Files.Read (Path));
      end if;
      return Designs (Path);
   end Design_From_File;

   -------------
   -- Fuelled --
   -------------

   function Fuelled
     (Build : Flock.Builds.Modular.Modular_Build)
      return Flock.Builds.Modular.Modular_Build
   is
      Percentage : constant Positive_Real :=
                     To_Positive_Real
                       ("--fuel", Fuel.all,
                        Default => (if Is_Delivery then 0.8 else 100.0));
   begin
      if Percentage > 100.0 then
         raise Usage_Error with "--fuel must be at most 100";
      end if;
      return Build.With_Fuel (Percentage / 100.0);
   end Fuelled;

   -----------
   -- Is_On --
   -----------

   function Is_On
     (Switch  : String;
      List    : String;
      Team    : Team_Id;
      Default : Boolean)
      return Boolean
   is
      Choice : constant String := Item (List, Positive (Team));
   begin
      if Choice not in "" | "on" | "off" then
         raise Usage_Error with Switch & " must be on or off";
      end if;
      return (if Choice = "" then Default else Choice = "on");
   end Is_On;

   ----------
   -- Item --
   ----------

   function Item
     (List  : String;
      Index : Positive)
      return String
   is
      First : Positive := List'First;
      Count : Positive := 1;
   begin
      for I in List'Range loop
         if List (I) = ',' then
            if Count = Index then
               return List (First .. I - 1);
            end if;
            Count := @ + 1;
            First := I + 1;
         end if;
      end loop;
      return List (First .. List'Last);
   end Item;

   ------------------
   -- Load_Options --
   ------------------

   procedure Load_Options is
      use GNAT.Command_Line;
      Config : Command_Line_Configuration;
   begin
      Set_Usage
        (Config,
         Usage => "[switches]",
         Help  => "Simulate flocking in space");
      Define_Switch
        (Config, Scenario'Access,
         Long_Switch => "--scenario=",
         Help        =>
           "flock (default), wander, tour, rock, hunt, battle, convoy,"
           & " delivery, planet or orbit",
         Argument    => "NAME");
      Define_Switch
        (Config, Output_Path'Access,
         Long_Switch => "--output=",
         Help        => "JSON file to write (default flock.json)",
         Argument    => "PATH");
      Define_Switch
        (Config, Time_Step'Access,
         Long_Switch => "--time-step=",
         Help        => "Seconds per step (default 0.1, orbit 1.0)",
         Argument    => "SECONDS");
      Define_Switch
        (Config, Step_Count'Access,
         Long_Switch => "--steps=",
         Help        => "Steps to run (default depends on the scenario). A"
                        & " battle stops 50 steps after one team is left.",
         Argument    => "COUNT");
      Define_Switch
        (Config, Frame_Every'Access,
         Long_Switch => "--frame-every=",
         Help        => "Steps between output frames (default 5, 10 or 100)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Boid_Count'Access,
         Long_Switch => "--boids=",
         Help        =>
           "Number of boids, not for orbit (default 100). For battle, A,B"
           & " gives each team its own number. For convoy: traders,raiders"
           & " or traders,raiders,escorts (default 6,12,4).",
         Argument    => "COUNT");
      Define_Switch
        (Config, Team_Count'Access,
         Long_Switch => "--teams=",
         Help        =>
           "Number of teams, not for orbit (default 1; for battle 2, or as"
           & " many as --ships or --boids lists)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Seed'Access,
         Long_Switch => "--seed=",
         Help        => "Random seed, not for orbit (default 1)",
         Argument    => "INTEGER");
      Define_Switch
        (Config, No_Avoid'Access,
         Long_Switch => "--no-avoidance",
         Help        => "Do not steer around obstacles (planet only)");
      Define_Switch
        (Config, Cruise'Access,
         Long_Switch => "--cruise-speed=",
         Help        => "Speed for boids to keep, m/s (flock only)",
         Argument    => "SPEED");
      Define_Switch
        (Config, View'Access,
         Long_Switch => "--field-of-view=",
         Help        => "Angle that boids can see, up to 360",
         Argument    => "DEGREES");
      Define_Switch
        (Config, Neighbours'Access,
         Long_Switch => "--neighbours=",
         Help        => "Teammates that each boid follows, or all",
         Argument    => "COUNT");
      Define_Switch
        (Config, Flight'Access,
         Long_Switch => "--flight=",
         Help        =>
           "classic, newtonian or free (default depends on the scenario)",
         Argument    => "MODEL");
      Define_Switch
        (Config, Tactics'Access,
         Long_Switch => "--tactics=",
         Help        =>
           "flock (default), spread, focus, alone or motherships, for battle"
           & " and convoy, line or pincer (of ships with bands) for battle,"
           & " and fight for the traders of a convoy."
           & " For this and --flight, A,B gives each team its own.",
         Argument    => "TACTICS");
      Define_Switch
        (Config, Ships'Access,
         Long_Switch => "--ships=",
         Help        =>
           "cobra, fer-de-lance, viper, thargoid, light-fighter, scout or"
           & " trader, or a file with a design that ends in .ship, for"
           & " battle and convoy. A,B gives each team its own.",
         Argument    => "SHIPS");
      Define_Switch
        (Config, Describe'Access,
         Long_Switch => "--describe",
         Help        => "Only say what the ships in --ships can do");
      Define_Switch
        (Config, Fuel'Access,
         Long_Switch => "--fuel=",
         Help        =>
           "How full the tanks of ships made from parts are (default 100, or"
           & " 0.8 for delivery)",
         Argument    => "PERCENT");
      Define_Switch
        (Config, Best_Side'Access,
         Long_Switch => "--best-side=",
         Help        =>
           "on (default) or off: whether pilots roll to use all their turrets"
           & " and turn their tougher end to the enemy, for battle and"
           & " convoy. A,B gives each team its own.",
         Argument    => "BEST");
      Define_Switch
        (Config, Break_Off'Access,
         Long_Switch => "--break-off=",
         Help        =>
           "on or off (default): whether a team that is losing leaves the"
           & " battle for good, for battle. A,B gives each team its own.",
         Argument    => "LEAVE");
      Define_Switch
        (Config, Save_Fuel'Access,
         Long_Switch => "--save-fuel=",
         Help        =>
           "on or off (default): whether pilots with little fuel coast, use"
           & " gravity and air to steer and slow down, and turn back in time,"
           & " for battle, convoy and delivery. A,B gives each team its own.",
         Argument    => "SAVE");
      Define_Switch
        (Config, Close_In'Access,
         Long_Switch => "--close-in=",
         Help        =>
           "on or off (default): whether ships that fight from far away come"
           & " within reach of their guns when hardly any missiles hit, for"
           & " battle and convoy. A,B gives each team its own.",
         Argument    => "CLOSE");
      Define_Switch
        (Config, Concentrate'Access,
         Long_Switch => "--concentrate=",
         Help        =>
           "on or off (default): whether the ships of a line all attack one"
           & " target and time their waves to arrive together, for"
           & " --tactics=line and pincer. A,B gives each team its own.",
         Argument    => "FOCUS");
      Define_Switch
        (Config, Evade'Access,
         Long_Switch => "--evade=",
         Help        =>
           "on, idle (default) or off: whether small ships move aside after"
           & " a hit, for battle and convoy. With idle, those with fixed"
           & " guns only do so when they flee or have no target, because"
           & " they cannot aim meanwhile. A,B gives each team its own.",
         Argument    => "EVADE");
      Define_Switch
        (Config, Guard_Walls'Access,
         Long_Switch => "--guard-walls=",
         Help        =>
           "on (default) or off: whether ships with bands but no lance turn a"
           & " band to an enemy with a lance and back away from it, for"
           & " battle and convoy. A,B gives each team its own.",
         Argument    => "GUARD");
      Define_Switch
        (Config, Pods'Access,
         Long_Switch => "--pods=",
         Help        =>
           "How many missile pods each ship with bands tows, from 0 (default)"
           & " to 20, for battle and convoy. It launches the 10 missiles in"
           & " each at the start. A,B gives each team its own.",
         Argument    => "PODS");
      Define_Switch
        (Config, Roll_Away'Access,
         Long_Switch => "--roll-away=",
         Help        =>
           "on (default), walls or off: whether ships with bands turn a side"
           & " to each wave of missiles and roll to put a band in its way,"
           & " or hide behind one while their walls are weak, for battle"
           & " and convoy. A,B gives each team its own.",
         Argument    => "AWAY");
      Define_Switch
        (Config, Shields'Access,
         Long_Switch => "--shields=",
         Help        =>
           "on or off (default), for battle and convoy. A,B gives each team"
           & " its own.",
         Argument    => "SHIELDS");
      Define_Switch
        (Config, Planet'Access,
         Long_Switch => "--planet",
         Help        =>
           "Put a planet with gravity between the teams, for battle");
      Define_Switch
        (Config, No_Thargons'Access,
         Long_Switch => "--no-thargons",
         Help        => "Thargoids do not launch thargons, for battle");
      Define_Switch
        (Config, Missiles'Access,
         Long_Switch => "--missiles=",
         Help        =>
           "early (default), save (for ships that flee) or none, for battle."
           & " A,B gives each team its own.",
         Argument    => "USE");
      Define_Switch
        (Config, No_Missiles'Access,
         Long_Switch => "--no-missiles",
         Help        => "Nobody has missiles, for battle");
      Define_Switch
        (Config, ECM'Access,
         Long_Switch => "--ecm",
         Help        =>
           "Ships use ECM against missiles, if they have it, for battle");
      Define_Switch
        (Config, Thargons_Flock'Access,
         Long_Switch => "--thargons-flock",
         Help        =>
           "Thargons fly as a flock, and not each for itself, for battle");
      Define_Switch
        (Config, Same_Ships'Access,
         Long_Switch => "--same-ships",
         Help        => "Put all teams in the ship of team 1");
      Define_Switch
        (Config, No_Priority'Access,
         Long_Switch => "--no-priorities",
         Help        => "Do not put avoiding obstacles first");
      Define_Switch
        (Config, Hunters'Access,
         Long_Switch => "--hunters=",
         Help        => "Number of hunters, for hunt (default 3)",
         Argument    => "COUNT");
      Define_Switch
        (Config, No_Alarm'Access,
         Long_Switch => "--no-alarm",
         Help        => "Prey do not warn each other, for hunt");
      Define_Switch
        (Config, Teams_Alike'Access,
         Long_Switch => "--teams-alike",
         Help        => "Make all teams behave like team 1");
      Getopt (Config);
   end Load_Options;

   -------------------
   -- No_Behaviours --
   -------------------

   function No_Behaviours
     (Unused_Team : Team_Id)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List do
         null;
      end return;
   end No_Behaviours;

   ------------
   -- Report --
   ------------

   procedure Report
     (Label : String;
      World : Flock.Worlds.World_Type)
   is
      package Real_IO is new Ada.Text_IO.Float_IO (Real);
   begin
      Ada.Text_IO.Put (Label & ": polarisation ");
      Real_IO.Put (Flock.Metrics.Polarisation (World), 1, 3, 0);
      Ada.Text_IO.Put (", spread ");
      Real_IO.Put (Flock.Metrics.Spread (World), 1, 1, 0);
      Ada.Text_IO.Put_Line
        (" m," & World.Boid_Count'Image & " boids,"
         & World.Lost_Count'Image & " lost,"
         & (if World.Has_Hunters
            then World.Caught.Last_Index'Image & " caught," else "")
         & (if World.Has_Fighters
            then World.Destroyed.Last_Index'Image & " destroyed," else "")
         & (if World.Has_Haven
            then World.Arrived.Last_Index'Image & " arrived," else "")
         & (if World.Can_Break_Off
            then World.Escaped.Last_Index'Image & " escaped," else "")
         & (if World.Launched_Count > 0
            then World.Launched_Count'Image & " thargons launched," else "")
         & (if World.Has_Carriers
            then World.Sortie_Count'Image & " fighters launched,"
                 & World.Landing_Count'Image & " landed," else "")
         & World.Contact_Count'Image & " contacts");
      if World.Missile_Counts.Launched > 0 then
         Ada.Text_IO.Put_Line
           ("Missiles:" & World.Missile_Counts.Launched'Image & " launched,"
            & World.Missile_Counts.Hit'Image & " hit,"
            & (if World.Missile_Counts.Stopped > 0
               then World.Missile_Counts.Stopped'Image
                    & " stopped by a band or wall," else "")
            & World.Missile_Counts.Shot_Down'Image & " shot down,"
            & World.Missile_Counts.Jammed'Image & " jammed,"
            & World.Missile_Counts.Blocked'Image & " hit an obstacle,"
            & World.Missile_Counts.Gave_Up'Image & " gave up");
         if World.Pods_Lost > 0 then
            Ada.Text_IO.Put_Line
              ("Pods:" & World.Pods_Lost'Image
               & " destroyed before they were launched");
         end if;
      end if;
      if Is_Delivery and then Label = "End" then
         Report_Arrivals (World);
      end if;
      for Team in Team_Id range 1 .. World.Last_Team loop
         if World.Has_Broken_Off (Team) then
            Ada.Text_IO.Put ("Team" & Team'Image & " broke off after ");
            Real_IO.Put (World.Broke_Off_At (Team), 1, 1, 0);
            Ada.Text_IO.Put_Line (" s");
         end if;
      end loop;
      if not World.Computer_Failures.Is_Empty then
         declare
            First : constant Flock.Worlds.Computer_Failure :=
                      World.Computer_Failures.First_Element;
         begin
            Ada.Text_IO.Put
              ("Computers:" & World.Computer_Failures.Last_Index'Image
               & (if World.Computer_Failures.Last_Index = 1
                  then " failure, that" else " failures, first that")
               & " of boid" & First.Boid'Image
               & " after ");
            Real_IO.Put (First.Time, 1, 1, 0);
            Ada.Text_IO.Put_Line
              (" s: " & Ada.Strings.Unbounded.To_String (First.Message));
         end;
      end if;
   end Report;

   ---------------------
   -- Report_Arrivals --
   ---------------------

   procedure Report_Arrivals (World : Flock.Worlds.World_Type) is
      package Real_IO is new Ada.Text_IO.Float_IO (Real);
      Percentage : constant Positive_Real :=
                     To_Positive_Real ("--fuel", Fuel.all, Default => 0.8);
   begin
      for Team in Team_Id range 1 .. World.Last_Team loop
         declare
            Count : Natural := 0;
            Used  : Real := 0.0;
            Last  : Real := 0.0;
         begin
            for Arrival of World.Arrivals when Arrival.Team = Team loop
               Count := @ + 1;
               Used := @ + 1.0 - Arrival.Fuel / (Percentage / 100.0);
               Last := Arrival.Time;
            end loop;
            Ada.Text_IO.Put
              ("Team" & Team'Image & ":" & Count'Image & " arrived");
            if Count > 0 then
               Ada.Text_IO.Put (", with ");
               Real_IO.Put (100.0 * (1.0 - Used / Real (Count)), 1, 0, 0);
               Ada.Text_IO.Put ("% of their fuel left, the last after ");
               Real_IO.Put (Last, 1, 0, 0);
               Ada.Text_IO.Put (" s");
            end if;
            Ada.Text_IO.New_Line;
         end;
      end loop;
   end Report_Arrivals;

   ---------
   -- Run --
   ---------

   procedure Run
     (World               : in out Flock.Worlds.World_Type;
      Behaviours          : not null access
        function (Team : Team_Id) return Flock.Behaviours.Behaviour_List;
      Default_Time_Step   : Positive_Real;
      Default_Step_Count  : Natural;
      Default_Frame_Every : Positive)
   is
      Path   : constant String :=
                 (if Output_Path.all = "" then "flock.json"
                  else Output_Path.all);
      Dt     : constant Positive_Real :=
                 To_Positive_Real
                   ("--time-step", Time_Step.all, Default_Time_Step);
      Steps  : constant Natural :=
                 To_Integer
                   ("--steps", Step_Count.all, Default_Step_Count, 0);
      Every  : constant Positive :=
                 To_Integer
                   ("--frame-every", Frame_Every.all,
                    (if Chosen_Flight (1) in Flock.Boids.Ship_Flight
                       and then Scenario.all /= "orbit"
                     then Ship_Frame_Every
                     else Default_Frame_Every), 1);
      Teams  : Flock.Behaviours.Team_Behaviours;
      Writer : Flock.Output.Json.Json_Writer;
   begin
      for Boid of World.Boids loop
         if not Teams.Has_Team (Boid.Team) then
            Teams.Set_Team (Boid.Team, Behaviours (Boid.Team));
            if World.Is_Fighter (Boid.Team) then
               Teams.Set_Drones (Boid.Team, Thargon_Behaviours (Boid.Team));
               if Chosen_Ship (Boid.Team).Fighters > 0 then
                  Teams.Set_Carried
                    (Boid.Team, Carried_Behaviours (Boid.Team));
               end if;
            end if;
         end if;
      end loop;
      World.Set_Senses (Chosen_Senses (World.Boids.First_Element.Senses));
      Flock.Scenarios.Set_All_Ships
        (World, Chosen_Flight'Access, Chosen_Ship'Access);
      Writer.Create (Path);
      Report ("Start", World);
      Flock.Simulation.Run (World, Teams, Writer, Dt, Steps, Every);
      Report ("End", World);
      Ada.Text_IO.Put_Line ("Wrote " & Path);
   end Run;

   ----------------
   -- To_Integer --
   ----------------

   function To_Integer
     (Switch  : String;
      Image   : String;
      Default : Integer;
      Minimum : Integer)
      return Integer
   is
      Value : Integer := Default;
   begin
      if Image /= "" then
         Value := Integer'Value (Image);
      end if;
      if Value < Minimum then
         raise Constraint_Error;
      end if;
      return Value;
   exception
      when Constraint_Error =>
         raise Usage_Error with
           Switch & " must be an integer"
           & (if Minimum = Integer'First then ""
              else " and at least" & Minimum'Image);
   end To_Integer;

   ----------------------
   -- To_Positive_Real --
   ----------------------

   function To_Positive_Real
     (Switch  : String;
      Image   : String;
      Default : Positive_Real)
      return Positive_Real
   is
   begin
      return (if Image = "" then Default else Positive_Real'Value (Image));
   exception
      when Constraint_Error =>
         raise Usage_Error with Switch & " must be a positive number";
   end To_Positive_Real;

begin
   Load_Options;

   if Describe then
      Describe_Ships;
      return;
   end if;

   if Planet and then Scenario.all /= "battle" then
      raise Usage_Error with "--planet is only for battle";
   elsif Break_Off.all /= "" and then Scenario.all /= "battle" then
      raise Usage_Error with "--break-off is only for battle";
   elsif Scenario.all not in "battle" | "convoy" then
      if Is_Delivery then
         null;
      elsif Ships.all /= "" then
         raise Usage_Error
           with "--ships is only for battle, convoy and delivery";
      elsif Fuel.all /= "" then
         raise Usage_Error
           with "--fuel is only for battle, convoy and delivery";
      elsif Save_Fuel.all /= "" then
         raise Usage_Error
           with "--save-fuel is only for battle, convoy and delivery";
      end if;
      if Shields.all /= "" then
         raise Usage_Error with "--shields is only for battle and convoy";
      elsif Best_Side.all /= "" then
         raise Usage_Error with "--best-side is only for battle and convoy";
      elsif Close_In.all /= "" then
         raise Usage_Error with "--close-in is only for battle and convoy";
      elsif Concentrate.all /= "" then
         raise Usage_Error
           with "--concentrate is only for battle and convoy";
      elsif Evade.all /= "" then
         raise Usage_Error with "--evade is only for battle and convoy";
      elsif Guard_Walls.all /= "" then
         raise Usage_Error
           with "--guard-walls is only for battle and convoy";
      elsif Pods.all /= "" then
         raise Usage_Error with "--pods is only for battle and convoy";
      elsif Roll_Away.all /= "" then
         raise Usage_Error with "--roll-away is only for battle and convoy";
      end if;
   end if;

   if Scenario.all in "" | "flock" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Random_Flock
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Flock_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_200,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "tour" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Grand_Tour
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Tour_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 3_000,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "wander" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Wander
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Tour_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 3_000,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "rock" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Rock_Encounter
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Tour_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_200,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "hunt" then
      if Chosen_Team_Count > Flock.Scenarios.Max_Prey_Teams then
         raise Usage_Error with "--teams must be at most 3 for hunt";
      end if;
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Hunt
                     (Prey_Count   => Chosen_Boid_Count,
                      Prey_Teams   => Chosen_Team_Count,
                      Hunter_Count => To_Integer
                        ("--hunters", Hunters.all, 3, 0),
                      Seed         => Chosen_Seed,
                      Alarm        => not No_Alarm);
      begin
         Run (World,
              Hunt_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 3_000,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all in "battle" | "convoy" then
      declare
         Sizes : constant Flock.Scenarios.Team_Sizes := Chosen_Sizes;
         World : Flock.Worlds.World_Type :=
                   (if Is_Convoy
                    then Flock.Scenarios.Convoy (Sizes, Chosen_Seed)
                    else Flock.Scenarios.Battle (Sizes, Chosen_Seed, Planet));
      begin
         Check_Names (Sizes'Last);
         for Team in Sizes'Range loop
            if Chosen_Flight (Team) = Flock.Boids.Free then
               raise Usage_Error with
                 "--flight=free has no ships, which this scenario needs";
            end if;
            World.Set_Fighters
              (Team,
               (if Is_Convoy
                then Flock.Scenarios.Convoy_Habits
                       (Team, Chosen_Habits (Team),
                        Fights => Chosen_Tactics (Team) = Fight)
                else Chosen_Habits (Team)));
         end loop;
         Run (World,
              (if Is_Convoy then Voyage_Behaviours'Access
               else Battle_Behaviours'Access),
              Default_Time_Step   => 0.1,
              Default_Step_Count  => (if Planet or else Is_Convoy then 3_000
                                      else 1_800),
              Default_Frame_Every => 10);
      end;
   elsif Is_Delivery then
      declare
         Sizes : constant Flock.Scenarios.Team_Sizes := Chosen_Sizes;
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Delivery (Sizes, Chosen_Seed);
      begin
         Check_Names (Sizes'Last);
         for Team in Sizes'Range loop
            if Chosen_Flight (Team) /= Flock.Boids.Newtonian then
               raise Usage_Error with
                 "delivery is only for ships with --flight=newtonian";
            end if;
            World.Set_Fighters
              (Team, Flock.Scenarios.Delivery_Habits (Chosen_Habits (Team)));
         end loop;
         Run (World,
              Delivery_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 3_000,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "planet" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Planet_Encounter
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Planet_Behaviours'Access,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_800,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "orbit" then
      declare
         World : Flock.Worlds.World_Type := Flock.Scenarios.Circular_Orbit;
      begin
         Run (World, No_Behaviours'Access,
              Default_Time_Step   => 1.0,
              Default_Step_Count  => 15_000,
              Default_Frame_Every => 100);
      end;
   else
      raise Usage_Error with
        "--scenario must be flock, wander, tour, rock, hunt, battle,"
        & " convoy, delivery, planet or orbit";
   end if;

exception
   when GNAT.Command_Line.Exit_From_Command_Line =>
      null;
   when GNAT.Command_Line.Invalid_Switch =>
      --  Getopt has already reported this
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when GNAT.Command_Line.Invalid_Parameter =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "flock-driver: missing or invalid switch value; try --help");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when E : Usage_Error | Flock.Builds.Modular.Files.Design_Error
      | Ada.Text_IO.Name_Error | Ada.Text_IO.Use_Error =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "flock-driver: " & Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Flock.Driver;
