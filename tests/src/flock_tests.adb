with Ada.Characters.Latin_1;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Numerics.Generic_Elementary_Functions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Flock.Behaviours.Alignment;
with Flock.Behaviours.Attacking;
with Flock.Behaviours.Avoidance;
with Flock.Behaviours.Cohesion;
with Flock.Behaviours.Cruising;
with Flock.Behaviours.Escorting;
with Flock.Behaviours.Evading;
with Flock.Behaviours.Fleeing;
with Flock.Behaviours.Goals;
with Flock.Behaviours.Gravity_Compensation;
with Flock.Behaviours.Holding_Height;
with Flock.Behaviours.Hunting;
with Flock.Behaviours.Passing;
with Flock.Behaviours.Separation;
with Flock.Behaviours.Steering;
with Flock.Boids;
with Flock.Builds.Bands;
with Flock.Builds.Elite;
with Flock.Builds.Modular;
with Flock.Builds.Modular.Files;
with Flock.Cockpits;
with Flock.Computers;
with Flock.Gravity;
with Flock.Metrics;
with Flock.Missiles;
with Flock.Neighbours;
with Flock.Output;
with Flock.Output.Json;
with Flock.Obstacles;
with Flock.Routes;
with Flock.Scenarios;
with Flock.Ships.Bands;
with Flock.Ships.Newtonian;
with Flock.Simulation;
with Flock.Vectors;
with Flock.Worlds.Lines;

with Fragile_Builds;

procedure Flock_Tests is

   use Flock;
   use Flock.Obstacles;
   use Flock.Vectors;
   use type Flock.Boids.Boid_Vectors.Vector;

   package Elite renames Flock.Builds.Elite;

   Failures : Natural := 0;

   procedure Check (Name : String; Success : Boolean);

   function Energy (Boid : Flock.Boids.Boid_Type) return Real
   is (Boid.Condition * Elite.Ship (Boid.Ship.Kind).Max_Energy);
   --  What an Elite ship has left

   function Chosen (Section : String) return Boolean
   is (Ada.Command_Line.Argument_Count = 0
       or else (for some I in 1 .. Ada.Command_Line.Argument_Count =>
                  Ada.Command_Line.Argument (I) = Section));
   --  Whether to run a section of the tests: those named on the command
   --  line, or all of them if there are none

   function Close
     (Left, Right : Real;
      Tolerance   : Real := 1.0E-12)
      return Boolean
   is (abs (Left - Right) <= Tolerance);

   function Close
     (Left, Right : Vector_3;
      Tolerance   : Real := 1.0E-12)
      return Boolean
   is (Norm (Left - Right) <= Tolerance);

   procedure Test_Vectors;
   procedure Test_Weak_Ships_And_Planet;
   procedure Test_Bands;
   procedure Test_Line_Of_Battle;
   procedure Test_Large_Ships_And_Rocks;
   procedure Test_Designs;
   procedure Test_Large_Ships;
   procedure Test_Large_Battle;
   procedure Test_Gravity;
   procedure Test_Update;
   procedure Test_Carriers;
   procedure Test_Circular_Orbit;
   procedure Test_Behaviours;
   procedure Test_Simultaneous_Update;
   procedure Test_Metrics;
   procedure Test_Flocking;
   procedure Test_Atmosphere;
   procedure Test_Collisions;
   procedure Test_Avoidance;
   procedure Test_Planet_Encounter;
   procedure Test_Cruising;
   procedure Test_Goals;
   procedure Test_Routes;
   procedure Test_Grand_Tour;
   procedure Test_Senses;
   procedure Test_Rock_Encounter;
   procedure Test_Rock_Without_Priorities;
   procedure Test_Priorities;
   procedure Test_Ships;

   procedure Test_Siege;
   procedure Test_Ships_In_World;
   procedure Test_Neighbours;
   procedure Test_Newtonian;
   procedure Test_Newtonian_Rock;
   procedure Test_Newtonian_Tour;
   procedure Test_Newtonian_Planet;
   procedure Test_Hunting;
   procedure Test_Alarm;
   procedure Test_Hunt;
   procedure Test_Hunt_Without_Alarm;
   procedure Test_Builds;
   procedure Test_Combat;
   procedure Test_Modular_Ships;
   procedure Test_Modular_Battle;
   procedure Test_Fighter_Behaviours;
   procedure Test_Pace;
   procedure Test_Part_Damage;
   procedure Test_Explodium;
   procedure Test_Shields;
   procedure Test_Best_Side;
   procedure Test_Breaking_Off;
   procedure Test_Saving_Fuel;
   procedure Test_Turrets;
   procedure Test_Run_Length;
   procedure Test_Computers;
   procedure Test_Convoy;
   procedure Test_Convoy_Rules;
   procedure Test_Battle;
   procedure Test_Battle_Of_Models;
   procedure Test_Battle_Of_Tactics;
   procedure Test_Battle_Around_Planet;
   procedure Test_Hiding;
   procedure Test_Thargons;
   procedure Test_Missiles;
   procedure Test_Battle_With_Missiles;
   procedure Test_Battle_With_Thargons;
   procedure Test_Teams_That_Differ;
   procedure Test_Mixed_Teams;
   procedure Test_Ship_Sizes;
   procedure Test_Ship_Characters;
   procedure Test_Ship_Flock;
   procedure Test_Ship_Rock;
   procedure Test_Ship_Tour;
   procedure Test_Wander;

   Hunt_Runs : constant := 4;

   function Caught_In_Hunts (Alarm : Boolean) return Natural;
   --  Total prey caught in Hunt_Runs runs, starting with 60. Checks that
   --  nothing else goes wrong.

   type Fleet_Type is
      record
         Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic;
         Share  : Positive_Real           := 1.0;
      end record;

   type Fleet_Pair is array (Team_Id range 1 .. 2) of Fleet_Type;

   type Survivors is array (Team_Id range 1 .. 2) of Natural;

   function Fight
     (Fleets : Fleet_Pair;
      Runs   : Positive)
      return Survivors;
   --  Ships left at the end of all runs, which start with 20 Cobras in each
   --  team. Checks that nothing else goes wrong.

   Rock_Runs : constant := 6;

   type Rock_Result is
      record
         Lost, Contacts, Splits, Rejoined, Arrived : Natural := 0;
      end record;

   function Fly_Past_Rock
     (Senses     : Flock.Boids.Senses_Type;
      Prioritise : Boolean;
      Ships_Of   : Team_Id'Base := 0;
      Runs       : Positive := Rock_Runs;
      Flight     : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
      return Rock_Result;
   --  Totals over Runs runs. The boids fly like team Ships_Of, or are free
   --  boids if that is zero. Splits counts the runs with separate groups
   --  behind the rock, and Rejoined those that end as one group.

   function Empty_World return Flock.Worlds.World_Type
   is (Flock.Worlds.Create (Flock.Gravity.Uniform_Gravity'(Field => Zero)));

   function New_Boid
     (Id       : Boid_Id;
      Position : Vector_3;
      Velocity : Vector_3 := Zero;
      Team     : Team_Id  := 1;
      Mass     : Real     := 1.0)
      return Flock.Boids.Boid_Type
   is (Id         => Id,
       Team       => Team,
       Mass       => Mass,
       Max_Thrust => 100.0,
       Position   => Position,
       Velocity   => Velocity,
       others     => <>);

   ---------------------
   -- Caught_In_Hunts --
   ---------------------

   function Caught_In_Hunts (Alarm : Boolean) return Natural is
      Behaviours : Flock.Behaviours.Team_Behaviours;
      Lost       : Natural := 0;
      Intact     : Boolean := True;
   begin
      Behaviours.Set_Team
        (1, Flock.Scenarios.Prey_Behaviours
              (Flock.Scenarios.Team_Character (1)));
      Behaviours.Set_Team
        (Flock.Scenarios.Hunter_Team, Flock.Scenarios.Hunter_Behaviours);
      return Total : Natural := 0 do
         for Seed in 1 .. Hunt_Runs loop
            declare
               World : Flock.Worlds.World_Type :=
                         Flock.Scenarios.Hunt (60, 1, 3, Seed, Alarm);
            begin
               Flock.Scenarios.Set_All_Ships (World);
               for Step in 1 .. 3_000 loop
                  Flock.Simulation.Step (World, Behaviours, 0.1);
               end loop;
               Total := @ + World.Caught.Last_Index;
               Lost := @ + World.Lost_Count;
               Intact := @
                 and then World.Boid_Count + World.Lost_Count
                          + World.Caught.Last_Index = 63
                 and then (for all Id of World.Caught =>
                             Id <= 60 and then not World.Contains (Id));
            end;
         end loop;
         Ada.Text_IO.Put_Line
           ("     caught" & Total'Image & " of"
            & Integer'Image (60 * Hunt_Runs) & " prey");
         Check ("no boids hit a rock during a hunt", Lost = 0);
         Check ("every boid in a hunt is accounted for", Intact);
      end return;
   end Caught_In_Hunts;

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

   -----------
   -- Fight --
   -----------

   function Fight
     (Fleets : Fleet_Pair;
      Runs   : Positive)
      return Survivors
   is
      function Flight (Team : Team_Id) return Flock.Boids.Flight_Model
      is (Fleets (Team).Flight);

      Teams  : Flock.Behaviours.Team_Behaviours;
      Lost   : Natural := 0;
      Own    : Natural := 0;
      --  Shots that hit a teammate
      Adds_Up : Boolean := True;
   begin
      for Team in Fleets'Range loop
         Teams.Set_Team
           (Team,
            Flock.Scenarios.Fighter_Behaviours
              (Flock.Scenarios.Team_Character (1)));
      end loop;

      return Left : Survivors := [others => 0] do
         for Seed in 1 .. Runs loop
            declare
               World : Flock.Worlds.World_Type :=
                         Flock.Scenarios.Battle (40, 2, Seed);
            begin
               for Team in Fleets'Range loop
                  World.Set_Fighters
                    (Team, (Share => Fleets (Team).Share, others => <>));
               end loop;
               Flock.Scenarios.Set_All_Ships
                 (World, Flight'Access, Same_Ships => True);
               for Step in 1 .. 1_500 loop
                  Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
                  for Boid of World.Boids loop
                     --  Ids 1 .. 20 are in team 1
                     if Boid.Shots (1).Hit > 0
                       and then (Boid.Shots (1).Hit <= 20) = (Boid.Team = 1)
                     then
                        Own := @ + 1;
                     end if;
                  end loop;
               end loop;
               for Boid of World.Boids loop
                  Left (Boid.Team) := @ + 1;
               end loop;
               Lost := @ + World.Lost_Count;
               Adds_Up := @
                 and then World.Boid_Count + World.Lost_Count
                          + World.Destroyed.Last_Index = 40;
            end;
         end loop;
         Ada.Text_IO.Put_Line
           ("battle: " & Left (1)'Image & " to" & Left (2)'Image
            & " left," & Lost'Image & " lost");
         Check ("battle: nobody hits a teammate", Own = 0);
         Check ("battle: hardly anyone hits a rock", Lost <= 1);
         Check ("battle: every ship is accounted for", Adds_Up);
      end return;
   end Fight;

   -------------------
   -- Fly_Past_Rock --
   -------------------

   function Fly_Past_Rock
     (Senses     : Flock.Boids.Senses_Type;
      Prioritise : Boolean;
      Ships_Of   : Team_Id'Base := 0;
      Runs       : Positive := Rock_Runs;
      Flight     : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
      return Rock_Result
   is
      Boid_Count : constant := 50;
      Gap        : constant Real := (if Ships_Of = 0 then 20.0 else 30.0);
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Tour_Behaviours
                       (Prioritise,
                        (if Ships_Of = 0 then Flock.Scenarios.Plain
                         else Flock.Scenarios.Team_Character (Ships_Of)));
   begin
      return Result : Rock_Result do
         for Seed in 1 .. Runs loop
            declare
               World : Flock.Worlds.World_Type :=
                         Flock.Scenarios.Rock_Encounter (Boid_Count, 1, Seed);
               Split : Boolean := False;
            begin
               World.Set_Senses (Senses);
               if Ships_Of /= 0 then
                  World.Set_Ship
                    (1, Elite.Team_Ship (Ships_Of), Flight);
                  World.Move_Apart (8.0);
               end if;
               for Step in 1 .. 1_200 loop
                  Flock.Simulation.Step (World, Behaviours, 0.1);
                  if Step mod 10 = 0
                    and then (for all Boid of World.Boids =>
                                Boid.Position.X > Flock.Scenarios.Rock_Radius)
                    and then Flock.Metrics.Group_Count (World, Gap) > 1
                  then
                     Split := True;
                  end if;
               end loop;
               Result.Lost := @ + World.Lost_Count;
               Result.Contacts := @ + World.Contact_Count;
               Result.Splits := @ + Boolean'Pos (Split);
               Result.Rejoined := @
                 + Boolean'Pos (Flock.Metrics.Group_Count (World, Gap) = 1);
               Result.Arrived := @ + World.Reached_Count (1);
            end;
         end loop;
      end return;
   end Fly_Past_Rock;

   ----------------
   -- Test_Alarm --
   ----------------

   procedure Test_Alarm is
      --  A line of prey 20 m apart, and a hunter 30 m in front of the first

      Count : constant := 6;
      Lair  : constant Vector_3 := (30.0, 0.0, 0.0);

      function Line (Passed_On : Real) return Flock.Worlds.World_Type;

      procedure Wait
        (World   : in out Flock.Worlds.World_Type;
         Seconds : Positive);

      function Alarm
        (World : Flock.Worlds.World_Type;
         Index : Positive)
         return Real
      is (World.Boids.Element (Index).Alarm);

      ----------
      -- Line --
      ----------

      function Line (Passed_On : Real) return Flock.Worlds.World_Type is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Set_Hunters (2, (Reach => 1.0, Rest_Time => 5.0));
            World.Set_Alarm
              ((Sight => 40.0, Hearing => 25.0, Passed_On => Passed_On,
                others => <>));
            for I in 1 .. Count loop
               World.Add_Boid
                 (New_Boid (Boid_Id (I), (-20.0 * Real (I - 1), 0.0, 0.0)));
            end loop;
            World.Add_Boid (New_Boid (99, Lair, Team => 2));
         end return;
      end Line;

      ----------
      -- Wait --
      ----------

      procedure Wait
        (World   : in out Flock.Worlds.World_Type;
         Seconds : Positive)
      is
         Still : constant Vector_Array (1 .. World.Boid_Count) :=
                   [others => Zero];
      begin
         for Step in 1 .. 10 * Seconds loop
            World.Step (Still, 0.1);
         end loop;
      end Wait;

      World : Flock.Worlds.World_Type := Line (Passed_On => 0.8);
   begin
      World.Step ([1 .. Count + 1 => Zero], 0.1);
      Check ("alarm takes time to rise",
             Close (Alarm (World, 1), 0.2)
             and then Alarm (World, 2) = 0.0);
      Wait (World, 5);
      Check ("prey that see a hunter are fully alarmed",
             Close (Alarm (World, 1), 1.0));
      Check ("alarm spreads, and gets weaker",
             (for all I in 2 .. Count =>
                Close (Alarm (World, I), 0.8 ** (I - 1), 0.1)));
      Check ("prey learn where the hunter is",
             (for all I in 1 .. Count =>
                World.Boids.Element (I).Threat = Lair));
      Check ("hunters are never alarmed", Alarm (World, Count + 1) = 0.0);

      World := Line (Passed_On => 0.0);
      Wait (World, 5);
      Check ("alarm does not spread if that is turned off",
             Alarm (World, 1) = 1.0 and then Alarm (World, 2) = 0.0);

      World := Empty_World;
      World.Set_Hunters (2, (Reach => 1.0, Rest_Time => 5.0));
      World.Add_Boid
        ((New_Boid (1, Zero) with delta Alarm => 1.0, Threat => Lair));
      Wait (World, 5);
      Check ("alarm fades", Alarm (World, 1) in 0.3 .. 0.4);
      Wait (World, 10);
      Check ("alarm ends", Alarm (World, 1) = 0.0);

      World := Empty_World;
      World.Set_Hunters (2, (Reach => 1.0, Rest_Time => 5.0));
      World.Add_Boid (New_Boid (1, Zero, (-1.0E-6, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, (20.0, 0.0, 0.0), Team => 2));
      World.Set_Senses ((Field_Of_View => 4.0, others => <>));
      Wait (World, 1);
      Check ("prey do not see a hunter behind them", Alarm (World, 1) = 0.0);
   end Test_Alarm;

   ---------------------
   -- Test_Atmosphere --
   ---------------------

   procedure Test_Atmosphere is
      Planet : constant Flock.Obstacles.Obstacle_Type :=
                 (Id         => 1,
                  Radius     => 100.0,
                  Velocity   => (0.0, 3.0, 0.0),
                  Atmosphere => (Surface_Density => 2.0,
                                 Scale_Height    => 10.0,
                                 Height          => 50.0),
                  others     => <>);
      Boid   : Flock.Boids.Boid_Type :=
                 New_Boid (1, (100.0, 0.0, 0.0), (10.0, 0.0, 0.0));

      function Density (Altitude : Real) return Real
      is (Flock.Obstacles.Air_Density
            (Planet, (100.0 + Altitude, 0.0, 0.0)));

   begin
      Check ("air density at the surface", Close (Density (0.0), 2.0));
      Check ("air thins with altitude",
             Close (Density (10.0), 2.0 / 2.718_281_828, 1.0E-9));
      Check ("no air above the atmosphere", Density (50.1) = 0.0);

      --  0.5 * density * area * speed ** 2 = 1 N
      Boid.Drag_Area := 0.01;
      Flock.Boids.Apply_Drag (Boid, 2.0, Zero, 0.001);
      Check ("drag force",
             Close (Boid.Velocity, (10.0 - 0.001, 0.0, 0.0), 1.0E-6));

      Boid.Drag_Area := 1.0E6;
      Flock.Boids.Apply_Drag (Boid, 2.0, Zero, 10.0);
      Check ("extreme drag stops a boid without reversing it",
             Boid.Velocity.X in 0.0 .. 0.001);

      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle (Planet);
         World.Add_Boid
           ((New_Boid (1, (110.0, 0.0, 0.0))
             with delta Drag_Area => 1.0E6));
         World.Step ([1 => Zero], 1.0);
         Check ("air moves with its planet",
                Close (World.Boids.First_Element.Velocity,
                       (0.0, 3.0, 0.0), 0.01));
      end;
   end Test_Atmosphere;

   --------------------
   -- Test_Avoidance --
   --------------------

   procedure Test_Avoidance is
      Avoidance    : constant Flock.Behaviours.Avoidance.Avoidance_Behaviour
        := (Look_Ahead => 10.0, Clearance => 1.0);
      Compensation : constant Flock.Behaviours.Gravity_Compensation
                                .Gravity_Compensation_Behaviour :=
                                  (others => <>);

      function Force
        (Position : Vector_3;
         Velocity : Vector_3;
         Drift    : Vector_3 := Zero)
         return Vector_3;
      --  Force on a boid of mass 2 near an obstacle of radius 4 at the
      --  origin with velocity Drift

      -----------
      -- Force --
      -----------

      function Force
        (Position : Vector_3;
         Velocity : Vector_3;
         Drift    : Vector_3 := Zero)
         return Vector_3
      is
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle
           (Obstacle_Type'
              (Id       => 1,
               Radius   => 4.0,
               Velocity => Drift,
               others   => <>));
         return Avoidance.Force
           (New_Boid (1, Position, Velocity, Mass => 2.0), Zero, World);
      end Force;

      Head_On : constant Vector_3 :=
                  Force ((-20.0, 0.0, 0.0), (10.0, 0.0, 0.0));
   begin
      --  Misses by 3 m in 2 s and wants 5 m: a = 2 * 2 / 2 ** 2
      Check ("avoidance steers sideways",
             Close (Force ((-20.0, 3.0, 0.0), (10.0, 0.0, 0.0)),
                    (0.0, 2.0, 0.0)));
      Check ("avoidance picks a side when head on",
             Norm (Head_On) > 0.0 and then Close (Head_On.X, 0.0));
      Check ("a clear path is left alone",
             Force ((-20.0, 5.1, 0.0), (10.0, 0.0, 0.0)) = Zero);
      Check ("obstacles beyond the look-ahead are ignored",
             Force ((-200.0, 0.0, 0.0), (10.0, 0.0, 0.0)) = Zero);
      Check ("obstacles behind are ignored",
             Force ((20.0, 0.0, 0.0), (10.0, 0.0, 0.0)) = Zero);
      Check ("obstacles moving towards the boid are avoided",
             Close (Force ((-20.0, 3.0, 0.0), Zero, (-10.0, 0.0, 0.0)),
                    (0.0, 2.0, 0.0)));
      --  1 s to react leaves 1 s to move 2 m
      Check ("a boid that reacts slowly steers harder",
             Close (Flock.Behaviours.Avoidance.Steer_Clear
                      (Position      => (-20.0, 3.0, 0.0),
                       Velocity      => (10.0, 0.0, 0.0),
                       Safe_Distance => 5.0,
                       Look_Ahead    => 1.0,
                       Reaction_Time => 1.0),
                    (0.0, 4.0, 0.0)));
      Check ("obstacles moving with the boid are ignored",
             Force ((-20.0, 0.0, 0.0), (10.0, 0.0, 0.0), (10.0, 0.0, 0.0))
             = Zero);
      Check ("too close and not moving: back away",
             Close (Force ((-4.5, 0.0, 0.0), Zero), (-2.0, 0.0, 0.0)));

      Check ("gravity compensation",
             Close (Compensation.Force
                      (New_Boid (1, Zero, Mass => 2.0),
                       (0.0, 0.0, -3.0), Empty_World),
                    (0.0, 0.0, 6.0)));
   end Test_Avoidance;

   ---------------------
   -- Test_Behaviours --
   ---------------------

   procedure Test_Behaviours is
      Separation : constant Flock.Behaviours.Separation.Separation_Behaviour
        := (Radius => 10.0, others => <>);
      Alignment  : constant Flock.Behaviours.Alignment.Alignment_Behaviour
        := (Radius => 10.0, Response_Time => 2.0);
      Cohesion   : constant Flock.Behaviours.Cohesion.Cohesion_Behaviour
        := (Radius => 10.0, Response_Time => 2.0);

      Boid  : constant Flock.Boids.Boid_Type :=
                New_Boid (1, Zero, Mass => 2.0);
      World : Flock.Worlds.World_Type := Empty_World;
   begin
      World.Add_Boid (Boid);
      Check ("a lone boid feels nothing",
             Separation.Force (Boid, Zero, World) = Zero
             and then Alignment.Force (Boid, Zero, World) = Zero
             and then Cohesion.Force (Boid, Zero, World) = Zero);

      World.Add_Boid (New_Boid (2, (20.0, 0.0, 0.0), (9.0, 0.0, 0.0)));
      Check ("distant boids are ignored",
             Separation.Force (Boid, Zero, World) = Zero
             and then Alignment.Force (Boid, Zero, World) = Zero
             and then Cohesion.Force (Boid, Zero, World) = Zero);

      World.Add_Boid (New_Boid (3, (5.0, 0.0, 0.0), (0.0, 4.0, 0.0)));
      Check ("separation",
             Close (Separation.Force (Boid, Zero, World), (-1.0, 0.0, 0.0)));
      Check ("alignment",
             Close (Alignment.Force (Boid, Zero, World), (0.0, 4.0, 0.0)));
      Check ("cohesion",
             Close (Cohesion.Force (Boid, Zero, World), (2.5, 0.0, 0.0)));

      World.Add_Boid
        (New_Boid (4, (0.0, 5.0, 0.0), (0.0, 0.0, 8.0), Team => 2));
      Check ("separation applies to other teams",
             Close (Separation.Force (Boid, Zero, World),
                    (-1.0, -1.0, 0.0)));
      Check ("alignment ignores other teams",
             Close (Alignment.Force (Boid, Zero, World), (0.0, 4.0, 0.0)));
      Check ("cohesion ignores other teams",
             Close (Cohesion.Force (Boid, Zero, World), (2.5, 0.0, 0.0)));

      World.Add_Boid (New_Boid (5, (0.0, 5.0, 0.0), (0.0, 2.0, 0.0)));
      Check ("alignment uses the mean",
             Close (Alignment.Force (Boid, Zero, World), (0.0, 3.0, 0.0)));
      Check ("cohesion uses the mean",
             Close (Cohesion.Force (Boid, Zero, World), (1.25, 1.25, 0.0)));

      declare
         List : Flock.Behaviours.Behaviour_List;
      begin
         Check ("an empty list gives no force",
                List.Total_Force (Boid, Zero, World) = Zero);
         List.Append (Alignment, 2.0);
         List.Append (Cohesion, 4.0);
         Check ("behaviours are weighted and added",
                Close (List.Total_Force (Boid, Zero, World),
                       (5.0, 11.0, 0.0)));
      end;

      declare
         A     : constant Flock.Boids.Boid_Type := New_Boid (1, Zero);
         B     : constant Flock.Boids.Boid_Type := New_Boid (2, Zero);
         Stack : Flock.Worlds.World_Type := Empty_World;
      begin
         Stack.Add_Boid (A);
         Stack.Add_Boid (B);
         Check ("boids in the same place move apart",
                Close (Norm (Separation.Force (A, Zero, Stack)), 1.0)
                and then Separation.Force (A, Zero, Stack)
                         = -Separation.Force (B, Zero, Stack));
      end;
   end Test_Behaviours;

   -----------------
   -- Test_Builds --
   -----------------

   procedure Test_Builds is
      Cobra : Elite.Elite_Build := Elite.Cobra_Mark_III;
      World : Flock.Worlds.World_Type := Empty_World;

      use type Flock.Ships.Performance_Type;

      procedure Fire;
      --  Let time pass until the next hit

      ----------
      -- Fire --
      ----------

      procedure Fire is
         Before : constant Real := World.Boid (2).Last_Hit;
      begin
         for Step in 1 .. 5 loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
            exit when World.Boid_Count < 3
              or else World.Boid (2).Last_Hit > Before;
         end loop;
      end Fire;

   begin
      Check ("builds: a new ship is in top condition",
             Cobra.Condition = 1.0 and then not Cobra.Is_Destroyed);
      Cobra.Take_Damage ([(Damage => 192.0, others => <>)]);
      Check ("builds: damage lowers the condition of an Elite ship",
             Close (Cobra.Condition, 0.25));
      Check ("builds: but not what it can do",
             Cobra.Performance = Elite.Cobra_Mark_III.Performance);
      Check ("builds: a ship cannot spend its last energy",
             Cobra.Can_Spend (63.0) and then not Cobra.Can_Spend (64.0));
      Cobra.Recover (2.0);
      Check ("builds: energy comes back", Close (Cobra.Condition, 0.28125));
      Cobra.Recover (1_000.0);
      Check ("builds: up to the maximum", Cobra.Condition = 1.0);
      Cobra.Take_Damage ([(Damage => 256.0, others => <>)]);
      Check ("builds: a ship without energy is destroyed",
             Cobra.Is_Destroyed and then Cobra.Condition = 0.0);

      --  A ship that is not like those of Elite, and another of its team
      World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, (50.0, 0.0, 0.0), (0.0, 0.0, 0.1), 2));
      World.Add_Boid (New_Boid (3, (0.0, 500.0, 0.0), (1.0, 0.0, 0.0), 2));
      World.Set_Ship (1, Elite.Cobra_Mark_III);
      World.Set_Ship (2, Fragile_Builds.Fragile_Build'(Hits => 0));
      World.Set_Fighters (1);
      World.Set_Fighters (2);
      Check ("builds: any build can fly",
             World.Boid (2).Ship.Acceleration = 8.0
             and then World.Boid (2).Condition = 1.0);
      Fire;
      Check ("builds: damage to a build can change what a ship can do",
             World.Boid_Count = 3
             and then World.Boid (2).Condition = 0.5
             and then World.Boid (2).Ship.Acceleration = 4.0
             and then World.Boid (2).Max_Thrust
                      = 4.0 * World.Boid (2).Mass);
      Check ("builds: each ship has its own",
             World.Boid (3).Condition = 1.0
             and then World.Boid (3).Ship.Acceleration = 8.0);
      Fire;
      Check ("builds: a build decides when its ship is destroyed",
             World.Boid_Count = 2
             and then World.Destroyed.Last_Index = 1
             and then World.Destroyed.First_Element = 2);
      declare
         use type Flock.Boids.Flight_Model;
         use type Flock.Builds.Condition_Array;
         Other : Flock.Worlds.World_Type := Empty_World;
         Worn  : constant Flock.Builds.Modular.Modular_Build :=
                   Flock.Builds.Modular.Design (Flock.Ships.Kind_Scout);
         Parts : constant Flock.Builds.Condition_Array
                   (1 .. Worn.Parts'Length) := [others => 0.5];
      begin
         Other.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
         Other.Add_Boid (New_Boid (2, (50.0, 0.0, 0.0), (1.0, 0.0, 0.0)));
         Other.Set_Ship (1, Worn, Flock.Boids.Newtonian);
         Other.Change_Ship (2, Worn.With_Conditions (Parts));
         Check ("builds: one ship of a team can be damaged",
                Other.Boid (1).Condition = 1.0
                and then Other.Boid (2).Condition = 0.5
                and then Other.Part_Conditions (2) = Parts
                and then Other.Boid (2).Flight = Flock.Boids.Newtonian);
      end;
   end Test_Builds;

   ----------------------
   -- Test_Mixed_Teams --
   ----------------------

   procedure Test_Mixed_Teams is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Scout  : constant Modular_Build := Design (Kind_Scout);
      Trader : constant Modular_Build := Design (Kind_Trader);
      Worn   : constant Modular_Build :=
                 Scout.With_Conditions
                   ([for Part of Scout.Parts => 0.5]);

      function Ship
        (Member : Positive)
         return Flock.Builds.Build_Interface'Class
      is (case Member is
             when 1      => Scout,
             when 2      => Trader,
             when others => Worn);

      function Pilot
        (Member : Positive)
         return Flock.Builds.Build_Interface'Class
      is (if Member = 1 then Elite.Cobra_Mark_III else Elite.Viper);

      function Carrier (Name : String) return Modular_Build
      is (Create
            (Kind_Capital_Ship,
             [(Kind => Hull, Mass => 1_000.0, Extent => (20.0, 2.0, 2.0),
               Strength => 1.0E6, others => <>),
              (Kind => Sensors, Mass => 1.0, Sight => 200.0,
               Extent => (0.1, 0.1, 0.1), Strength => 1.0E6, others => <>),
              (Kind => Hangar, Mass => 10.0, Fighters => 1,
               Carries => Kind_Light_Fighter, Extent => (4.0, 1.0, 1.0),
               Strength => 1.0E6, others => <>)],
             Name));

      World : Flock.Worlds.World_Type := Empty_World;
   begin
      World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, (0.0, 0.0, 30.0), (3.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (3, (0.0, 0.0, -30.0), (1.0, 2.0, 0.0)));
      World.Add_Boid (New_Boid (4, (0.0, 0.0, 300.0), Team => 2));
      World.Set_Ships (1, Ship'Access, Flock.Boids.Newtonian);
      World.Set_Ship (2, Scout, Flock.Boids.Newtonian);

      Check ("mixed teams: each ship has its own design",
             World.Boid (1).Ship.Kind = Kind_Scout
             and then World.Boid (2).Ship.Kind = Kind_Trader
             and then World.Boid (2).Ship.Mass = Trader.Mass
             and then World.Build (2).Name = "trader");
      Check ("mixed teams: ships of a design can differ",
             World.Boid (1).Condition = 1.0
             and then World.Boid (3).Condition = 0.5
             and then World.Boid (3).Ship.Acceleration
                      < World.Boid (1).Ship.Acceleration);
      Check ("mixed teams: the ships of each design are a wing",
             World.Boid (1).Wing = World.Boid (3).Wing
             and then World.Boid (1).Wing /= World.Boid (2).Wing);

      declare
         use Flock.Behaviours.Alignment;
         use Flock.Behaviours.Cohesion;

         Align  : constant Alignment_Behaviour :=
                    (Radius => 50.0, Response_Time => 1.0);
         Gather : constant Cohesion_Behaviour :=
                    (Radius => 50.0, Response_Time => 1.0);
         First  : constant Flock.Boids.Boid_Type := World.Boid (1);
      begin
         Check ("mixed teams: a ship only aligns with its own design",
                Close (Align.Force (First, Zero, World),
                       First.Mass * (World.Boid (3).Velocity
                                     - First.Velocity),
                       1.0E-9)
                and then Align.Force (World.Boid (2), Zero, World) = Zero);
         Check ("mixed teams: and only stays with its own design",
                Gather.Force (First, Zero, World).Z < 0.0
                and then Gather.Force (World.Boid (2), Zero, World) = Zero);
      end;

      declare
         Teams : Flock.Behaviours.Team_Behaviours;
         Align : Flock.Behaviours.Behaviour_List;
         Part  : Flock.Behaviours.Behaviour_List;

         function Push (Index : Positive) return Vector_3
         is (Teams.Total_Force (World.Boid (Index), Zero, World));
      begin
         Align.Append
           (Flock.Behaviours.Alignment.Alignment_Behaviour'
              (Radius => 50.0, Response_Time => 1.0),
            Weight => 1.0);
         Part.Append
           (Flock.Behaviours.Separation.Separation_Behaviour'
              (Radius => 50.0, others => <>),
            Weight => 1.0);
         Teams.Set_Team (1, Align);
         Check ("mixed teams: a team can have one list for all its ships",
                Push (1).Y > 0.0 and then Push (2) = Zero);
         Teams.Set_Kind (1, Kind_Trader, Part);
         Check ("mixed teams: each kind of ship can behave in its own way",
                Push (1).Y > 0.0
                and then Push (2).Z > 0.0
                and then Push (4) = Zero);
      end;

      declare
         Other : Flock.Worlds.World_Type := World;
      begin
         Other.Change_Ship (2, Worn);
         Check ("mixed teams: a ship of another design changes wings",
                Other.Boid (2).Wing = Other.Boid (1).Wing);
         Other.Change_Ship (1, Trader);
         Check ("mixed teams: also to a wing of its own",
                Other.Boid (1).Wing /= Other.Boid (2).Wing
                and then Other.Boid (1).Wing > 0);
         Other := World;
         Other.Change_Ship (1, Worn);
         Check ("mixed teams: one that is only damaged does not",
                Other.Boid (1).Wing = World.Boid (1).Wing);
      end;

      declare
         function Target_With (Share : Positive_Real) return Boid_Id'Base;
         --  That of a Viper. A Cobra of its team attacks boid 3, which is
         --  a little closer than boid 4.

         -----------------
         -- Target_With --
         -----------------

         function Target_With (Share : Positive_Real) return Boid_Id'Base is
            Fight : Flock.Worlds.World_Type := Empty_World;
            Cobra : Flock.Boids.Boid_Type := New_Boid (1, Zero);
         begin
            Cobra.Target := 3;
            Fight.Add_Boid (Cobra);
            Fight.Add_Boid (New_Boid (2, (0.0, 0.0, 10.0)));
            Fight.Add_Boid (New_Boid (3, (100.0, 0.0, 4.0), Team => 2));
            Fight.Add_Boid (New_Boid (4, (100.0, 0.0, -15.0), Team => 2));
            Fight.Set_Ships (1, Pilot'Access);
            Fight.Set_Ship (2, Elite.Viper);
            Fight.Set_Fighters (1, (Share => Share, others => <>));
            Fight.Set_Fighters (2);
            Fight.Step ([1 .. Fight.Boid_Count => Zero], 0.1);
            return Fight.Boid (2).Target;
         end Target_With;
      begin
         Check ("mixed teams: ships of all designs divide the targets",
                Target_With (1.0) = 3 and then Target_With (1.3) = 4);
      end;

      declare
         function Carrier_Of
           (Member : Positive)
            return Flock.Builds.Build_Interface'Class
         is (Carrier (if Member = 1 then "alpha" else "beta"));

         Fleet : Flock.Worlds.World_Type := Empty_World;
         Teams : Flock.Behaviours.Team_Behaviours;
         Count : Natural := 0;
         --  Fighters that are out

         function New_Home (Wing : Positive) return Boid_Id'Base;
         --  Where a fighter of a lost carrier of this wing goes. It is
         --  closer to the second carrier.

         --------------
         -- New_Home --
         --------------

         function New_Home (Wing : Positive) return Boid_Id'Base is
            After : Flock.Worlds.World_Type := Fleet;
            Lost  : Flock.Boids.Boid_Type := New_Boid (99, (0.0, -40.0, 50.0));
            Build : constant Modular_Build := Design (Kind_Light_Fighter);
         begin
            Flock.Boids.Board (Lost, Build, Flock.Boids.Newtonian);
            Lost.Home := 98;
            Lost.Wing := Wing;
            After.Add_Boid (Lost, Build);
            Flock.Simulation.Step (After, Teams, Time_Step => 0.1);
            return After.Boid (After.Find (99)).Home;
         end New_Home;
      begin
         Fleet.Add_Boid (New_Boid (1, Zero));
         Fleet.Add_Boid (New_Boid (2, (0.0, 0.0, 60.0)));
         Fleet.Add_Boid (New_Boid (3, (0.0, 90.0, 30.0), Team => 2));
         Fleet.Set_Ships (1, Carrier_Of'Access, Flock.Boids.Newtonian);
         Fleet.Set_Ship (2, Scout, Flock.Boids.Newtonian);
         Fleet.Set_Fighters (1);
         Fleet.Set_Fighters (2);
         while Fleet.Time < 1.0 loop
            Flock.Simulation.Step (Fleet, Teams, Time_Step => 0.1);
         end loop;
         for Boid of Fleet.Boids loop
            if Boid.Home > 0 then
               Count := @ + 1;
               Check ("mixed teams: a fighter is in the wing of its carrier",
                      Boid.Wing
                        = Fleet.Boid (Fleet.Find (Boid.Home)).Wing);
               Fleet.Add_Obstacle
                 ((Id       => Obstacle_Id (Count),
                   Position => Boid.Position,
                   Radius   => 0.2,
                   others   => <>));
               --  This destroys it, so that there is room aboard
            end if;
         end loop;
         Flock.Simulation.Step (Fleet, Teams, Time_Step => 0.1);
         Check ("mixed teams: fighters only land on carriers of their wing",
                Count = 2
                and then Fleet.Boid_Count = 3
                and then New_Home (Fleet.Boid (1).Wing) = 1
                and then New_Home (Fleet.Boid (2).Wing) = 2);
      end;

      declare
         Writer : Flock.Output.Json.Json_Writer;
         Path   : constant String := "mixed_teams_test.json";
         File   : Ada.Text_IO.File_Type;
      begin
         World.Set_Fighters (1);
         World.Set_Fighters (2);
         Writer.Create (Path);
         Writer.Start_Run (World, 0.1);
         Writer.Write_Frame (World);
         Writer.Finish_Run;
         Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
         Check ("mixed teams: a file says which ships have another design",
                Ada.Strings.Fixed.Index
                  (Ada.Text_IO.Get_Line (File),
                   "[{""team"": 1, ""ship"": ""scout"", "
                   & """others"": [{""id"": 2, ""ship"": ""trader""}]}, "
                   & "{""team"": 2, ""ship"": ""scout""}]") > 0);
         Ada.Text_IO.Close (File);
         Ada.Directories.Delete_File (Path);
      end;
   end Test_Mixed_Teams;

   -------------------
   -- Test_Carriers --
   -------------------

   procedure Test_Carriers is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Tough : constant := 1.0E6;

      function Carrier_Build
        (Worn : Non_Negative_Real := 0.0)
         return Modular_Build
      is (Create
            (Kind_Capital_Ship,
             [(Kind => Hull, Mass => 1_000.0, Extent => (20.0, 2.0, 2.0),
               Strength => Tough, others => <>),
              (Kind => Power_Plant, Mass => 1.0, Output => 1.0,
               Extent => (0.1, 0.1, 0.1), Strength => Tough, others => <>),
              (Kind => Sensors, Mass => 1.0, Sight => 200.0,
               Extent => (0.1, 0.1, 0.1), Strength => Tough, others => <>),
              (Kind => Hangar, Mass => 10.0, Fighters => 2,
               Carries => Kind_Light_Fighter, Extent => (4.0, 1.0, 1.0),
               Strength => 100.0, Worn => Worn, others => <>)]));

      Harmless : constant Modular_Build :=
                   Create
                     (Kind_Scout,
                      [(Kind => Hull, Mass => 10.0, Extent => (2.0, 1.0, 1.0),
                        Strength => Tough, others => <>)]);

      function Fighters_Out (World : Flock.Worlds.World_Type) return Natural
      is ([for Boid of World.Boids when Boid.Home > 0 => 1]
            'Reduce ("+", 0));

      World : Flock.Worlds.World_Type := Empty_World;
      Teams : Flock.Behaviours.Team_Behaviours;

      Contacts : Natural;

      procedure Run (Until_Time : Real);

      ---------
      -- Run --
      ---------

      procedure Run (Until_Time : Real) is
      begin
         while World.Time < Until_Time loop
            Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         end loop;
      end Run;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");
   begin
      Check ("carriers: the design in the file carries 16 light fighters",
             Files.Read (Folder & "carrier.ship").Fighters = 16
             and then Files.Read (Folder & "carrier.ship").Fighter.Name
                      = "light_fighter");
      Check ("carriers: a broken hangar has no room",
             Carrier_Build.Fighters = 2
             and then Carrier_Build (Worn => 100.0).Fighters = 0
             and then Carrier_Build (Worn => 100.0).Performance.Hangar_Count
                      = 0);

      --  One enemy flies away, and another arrives a minute later
      World.Add_Boid (New_Boid (1, Zero));
      World.Set_Ship (1, Carrier_Build, Flock.Boids.Newtonian);
      World.Add_Boid (New_Boid (2, (60.0, 9.0, 0.0), (15.0, 0.0, 0.0), 2));
      World.Add_Boid (New_Boid (3, (0.0, 0.0, 6_000.0), (0.0, 0.0, -59.0), 2));
      World.Set_Ship (2, Harmless, Flock.Boids.Newtonian);
      World.Set_Fighters (1);
      World.Set_Fighters (2);
      Teams.Set_Carried
        (1,
         Flock.Scenarios.Carried_Behaviours
           (Flock.Scenarios.Ship_Character (Kind_Light_Fighter)));

      Run (0.35);
      Check ("carriers: they launch when they have a target",
             World.Sortie_Count = 1
             and then World.Boid (4).Id = 4
             and then World.Boid (4).Home = 1
             and then World.Boid (4).Ship.Kind = Kind_Light_Fighter);
      Check ("carriers: on the side that the target is not",
             World.Boid (4).Position.Y < 0.0);
      Run (6.0);
      Check ("carriers: until all fighters are out",
             World.Sortie_Count = 2 and then Fighters_Out (World) = 2);
      Check ("carriers: fighters do not start on their way back",
             not World.Boid (4).Returning and then World.Aboard.Is_Empty);

      Run (20.0);
      Contacts := World.Contact_Count;
      Run (75.0);
      Check ("carriers: fighters with nothing to do come back",
             World.Landing_Count = 2
             and then Fighters_Out (World) = 0
             and then World.Aboard.Last_Index = 2
             and then not World.Contains (4));
      Check ("carriers: without a scratch",
             World.Contact_Count = Contacts);

      declare
         Before : constant Flock.Worlds.World_Type := World;
      begin
         World.Add_Obstacle
           ((Id => 1, Position => Zero, Radius => 5.0, others => <>));
         Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         Check ("carriers: fighters that are aboard are lost with it",
                World.Lost_Count = 1
                and then World.Destroyed.Last_Index = 2
                and then World.Destroyed.Contains (4)
                and then World.Destroyed.Contains (5)
                and then World.Aboard.Is_Empty);
         World := Before;
      end;

      Run (102.0);
      Check ("carriers: they go out again, and keep their ids",
             World.Sortie_Count = 4
             and then World.Contains (4)
             and then World.Contains (5)
             and then Fighters_Out (World) = 2);
      Check ("carriers: with a full tank",
             World.Build (4).Fuel_Share > 0.9);

      --  A fighter that is damaged goes back at once
      World := Empty_World;
      World.Add_Boid (New_Boid (1, Zero));
      World.Set_Ship (1, Carrier_Build, Flock.Boids.Newtonian);
      World.Add_Boid (New_Boid (2, (0.0, 90.0, 0.0), Team => 2));
      World.Set_Ship (2, Harmless, Flock.Boids.Newtonian);
      World.Set_Fighters (1);
      World.Set_Fighters (2);
      declare
         Hurt   : Modular_Build := Design (Kind_Light_Fighter);
         Flying : Flock.Boids.Boid_Type :=
                    New_Boid (9, (0.0, -40.0, 0.0));
      begin
         while Hurt.Condition >= 0.5 loop
            Hurt.Take_Damage ([(Damage => 5.0, others => <>)]);
         end loop;
         Flock.Boids.Board (Flying, Hurt, Flock.Boids.Newtonian);
         Flying.Home := 1;
         World.Add_Boid (Flying, Hurt);
         Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         Check ("carriers: a fighter that is damaged goes back",
                Hurt.Condition < 0.5
                and then Hurt.Condition > 0.25
                and then World.Boid (World.Find (9)).Returning
                and then World.Boid (World.Find (9)).Alarm = 0.0);
      end;
   end Test_Carriers;

   -------------------------
   -- Test_Circular_Orbit --
   -------------------------

   procedure Test_Circular_Orbit is
      Orbit_Count : constant := 10;
      Tolerance   : constant := 1.0E-3;
      Dt          : constant := 1.0;
      Radius      : constant Real := Flock.Scenarios.Orbit_Radius;
      Steps       : constant Positive :=
                      Positive
                        (Real (Orbit_Count)
                         * Flock.Scenarios.Circular_Orbit_Period
                         / Dt);
      World       : Flock.Worlds.World_Type := Flock.Scenarios.Circular_Orbit;
      Start       : constant Vector_3 := World.Boids.First_Element.Position;
      Worst       : Real := 0.0;

      No_Behaviours : Flock.Behaviours.Behaviour_List;
   begin
      for Step in 1 .. Steps loop
         Flock.Simulation.Step (World, No_Behaviours, Dt);
         Worst :=
           Real'Max
             (@, abs (Norm (World.Boids.First_Element.Position) - Radius)
                 / Radius);
      end loop;
      Ada.Text_IO.Put_Line
        ("     worst relative radius error over"
         & Integer'Image (Orbit_Count) & " orbits:" & Worst'Image);
      Check ("orbit stays circular", Worst < Tolerance);
      Check ("orbit has the expected period",
             Close (World.Boids.First_Element.Position, Start,
                    Radius * 1.0E-2));
      Check ("step count and time advance",
             World.Step_Count = Steps
             and then Close (World.Time, Real (Steps) * Dt, 1.0E-6));
   end Test_Circular_Orbit;

   ---------------------
   -- Test_Collisions --
   ---------------------

   procedure Test_Collisions is
      Rock : constant Obstacle_Type :=
               (Id => 1, Radius => 1.0, others => <>);

      function With_Radius
        (Boid   : Flock.Boids.Boid_Type;
         Radius : Real)
         return Flock.Boids.Boid_Type
      is ((Boid with delta Radius => Radius));

   begin
      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle (Rock);
         World.Add_Boid (New_Boid (1, (-50.0, 5.0, 0.0), (100.0, 0.0, 0.0)));
         World.Add_Boid (New_Boid (2, (-50.0, 0.0, 0.0), (100.0, 0.0, 0.0)));
         World.Add_Boid (New_Boid (3, (-50.0, 9.0, 0.0), (100.0, 0.0, 0.0)));
         World.Step ([1 .. 3 => Zero], 1.0);
         Check ("fast boids cannot jump over a rock",
                World.Lost_Count = 1
                and then World.Boid_Count = 2
                and then not World.Contains (2));
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle
           ((Rock with delta
               Position => (-50.0, 0.0, 0.0),
               Velocity => (100.0, 0.0, 0.0)));
         World.Add_Boid (New_Boid (1, Zero));
         World.Step ([1 => Zero], 1.0);
         Check ("obstacles move",
                World.Obstacles.First_Element.Position = (50.0, 0.0, 0.0));
         Check ("a moving rock hits a stationary boid",
                World.Lost_Count = 1);
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle
           ((Rock with delta Velocity => (100.0, 0.0, 0.0)));
         World.Add_Boid (New_Boid (1, (3.0, 0.0, 0.0), (100.0, 0.0, 0.0)));
         World.Step ([1 => Zero], 1.0);
         Check ("a boid keeping ahead of a rock is not hit",
                World.Lost_Count = 0);
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Boid
           (With_Radius (New_Boid (1, Zero, (1.0, 0.0, 0.0)), 0.5));
         World.Add_Boid (With_Radius (New_Boid (2, (3.0, 0.0, 0.0)), 0.5));
         World.Step ([1 .. 2 => Zero], 1.0);
         Check ("no contact yet", World.Contact_Count = 0);
         for Step in 1 .. 4 loop
            World.Step ([1 .. 2 => Zero], 0.5);
         end loop;
         Check ("one contact, counted once",
                World.Contact_Count = 1 and then World.Boid_Count = 2);
      end;
   end Test_Collisions;

   -----------------
   -- Test_Battle --
   -----------------

   procedure Test_Battle is
      Left : constant Survivors := Fight ([others => <>], 4);
   begin
      Check ("battle: most ships are destroyed",
             Left (1) + Left (2) in 1 .. 80);
   end Test_Battle;

   -------------------------------
   -- Test_Battle_Around_Planet --
   -------------------------------

   procedure Test_Battle_Around_Planet is
      Kinds : constant array (Team_Id range 1 .. 2)
                of Flock.Ships.Ship_Kind :=
                  [Flock.Ships.Kind_Viper, Flock.Ships.Kind_Thargoid];

      function Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Elite.Ship (Kinds (Team)));

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      Teams  : Flock.Behaviours.Team_Behaviours;
      Lost   : Natural := 0;
      Left   : Survivors := [others => 0];
      Lowest : Real := Real'Last;
   begin
      for Team in Kinds'Range loop
         Teams.Set_Team
           (Team,
            Flock.Scenarios.Fighter_Behaviours
              (Flock.Scenarios.Ship_Character (Kinds (Team)),
               Planet => True));
      end loop;

      for Seed in 1 .. 4 loop
         declare
            World : Flock.Worlds.World_Type :=
                      Flock.Scenarios.Battle ([20, 5], Seed, Planet => True);
         begin
            for Team in Kinds'Range loop
               World.Set_Fighters
                 (Team, (Hidden_By_Obstacles => True, others => <>));
            end loop;
            Flock.Scenarios.Set_All_Ships (World, Flight'Access, Ship'Access);
            if Seed = 1 then
               Check ("battle around planet: teams have the sizes asked for",
                      (for all I in 1 .. 25 =>
                         World.Boid (I).Team = (if I <= 20 then 1 else 2)));
               Check ("battle around planet: teams have the ships asked for",
                      (for all Boid of World.Boids =>
                         Flock.Ships."="
                           (Boid.Ship.Kind, Kinds (Boid.Team))));
            end if;
            for Step in 1 .. 1_800 loop
               Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
               for Boid of World.Boids loop
                  Lowest :=
                    Real'Min (@, Norm (Boid.Position)
                                 - Flock.Scenarios.Planet_Radius);
               end loop;
            end loop;
            Lost := @ + World.Lost_Count;
            for Boid of World.Boids loop
               Left (Boid.Team) := @ + 1;
            end loop;
         end;
      end loop;
      Ada.Text_IO.Put_Line
        ("battle around planet: " & Left (1)'Image & " to" & Left (2)'Image
         & " left," & Lost'Image & " lost, lowest" & Integer (Lowest)'Image
         & " m");
      Check ("battle around planet: nobody hits the planet", Lost = 0);
      Check ("battle around planet: 20 Vipers beat 5 Thargoids",
             Left (1) > 60 and then Left (2) = 0);
   end Test_Battle_Around_Planet;

   -------------------------------
   -- Test_Battle_With_Missiles --
   -------------------------------

   procedure Test_Battle_With_Missiles is
      use Flock.Worlds;

      type Use_Pair is array (Team_Id range 1 .. 2) of Missile_Use;

      function Fight (Uses : Use_Pair) return Survivors;
      --  Cobras left after 4 runs that start with 20 in each team

      -----------
      -- Fight --
      -----------

      function Fight (Uses : Use_Pair) return Survivors is
         function Flight
           (Unused_Team : Team_Id)
            return Flock.Boids.Flight_Model
         is (Flock.Boids.Classic);

         Teams   : Flock.Behaviours.Team_Behaviours;
         Counts  : Missile_Counts_Type;
         Adds_Up : Boolean := True;
      begin
         for Team in Uses'Range loop
            Teams.Set_Team
              (Team, Flock.Scenarios.Fighter_Behaviours
                       (Flock.Scenarios.Team_Character (1)));
         end loop;
         return Left : Survivors := [others => 0] do
            for Seed in 1 .. 4 loop
               declare
                  World : World_Type := Flock.Scenarios.Battle (40, 2, Seed);
               begin
                  for Team in Uses'Range loop
                     World.Set_Fighters
                       (Team, (Missiles => Uses (Team), others => <>));
                  end loop;
                  Flock.Scenarios.Set_All_Ships
                    (World, Flight'Access, Same_Ships => True);
                  for Step in 1 .. 1_200 loop
                     Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
                  end loop;
                  for Boid of World.Boids loop
                     Left (Boid.Team) := @ + 1;
                  end loop;
                  Counts := World.Missile_Counts;
                  Adds_Up := @
                    and then Counts.Launched > 0
                    and then Counts.Launched
                             = Counts.Hit + Counts.Shot_Down + Counts.Jammed
                               + Counts.Blocked + Counts.Gave_Up
                               + World.Missile_Count
                    and then World.Boid_Count + World.Lost_Count
                             + World.Destroyed.Last_Index = 40;
               end;
            end loop;
            Ada.Text_IO.Put_Line
              ("battle with missiles: " & Left (1)'Image & " to"
               & Left (2)'Image & " left");
            Check ("battle with missiles: all missiles are accounted for",
                   Adds_Up);
         end return;
      end Fight;

      Against_None : constant Survivors := Fight ([Fire_Early, No_Missiles]);
      Against_Save : constant Survivors :=
                       Fight ([Fire_Early, Save_For_Fleeing]);
   begin
      Check ("battle with missiles: they win battles",
             Against_None (1) > 4 * Against_None (2));
      Check ("battle with missiles: it is better not to save them",
             Against_Save (1) > 4 * Against_Save (2));
   end Test_Battle_With_Missiles;

   -------------------------------
   -- Test_Battle_With_Thargons --
   -------------------------------

   procedure Test_Battle_With_Thargons is
      Kinds : constant array (Team_Id range 1 .. 2)
                of Flock.Ships.Ship_Kind :=
                  [Flock.Ships.Kind_Viper, Flock.Ships.Kind_Thargoid];

      function Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Elite.Ship (Kinds (Team)));

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Behaviours
        (Kind     : Flock.Ships.Ship_Kind;
         Flocking : Boolean := True)
         return Flock.Behaviours.Behaviour_List
      is (Flock.Scenarios.Fighter_Behaviours
            (Flock.Scenarios.Ship_Character (Kind), Flocking));

      type Result is
         record
            Left : Survivors := [others => 0];
            Won  : Survivors := [others => 0];
            --  Runs after which only this team has ships
         end record;

      function Fight
        (Launches        : Boolean;
         Runs            : Positive;
         Mothership_Cost : Positive_Real := 1.0)
         return Result;
      --  How Vipers and Thargoids do in runs that start with 20 and 5

      -----------
      -- Fight --
      -----------

      function Fight
        (Launches        : Boolean;
         Runs            : Positive;
         Mothership_Cost : Positive_Real := 1.0)
         return Result
      is
         Teams    : Flock.Behaviours.Team_Behaviours;
         Adds_Up  : Boolean := True;
         Launched : Natural := 0;
      begin
         for Team in Kinds'Range loop
            Teams.Set_Team (Team, Behaviours (Kinds (Team)));
         end loop;
         Teams.Set_Drones
           (2, Behaviours (Flock.Ships.Kind_Thargon, Flocking => False));

         return Total : Result do
            for Seed in 1 .. Runs loop
               declare
                  Left  : Survivors := [others => 0];
                  World : Flock.Worlds.World_Type :=
                            Flock.Scenarios.Battle ([20, 5], Seed);
               begin
                  World.Set_Fighters
                    (1, (Mothership_Cost => Mothership_Cost, others => <>));
                  World.Set_Fighters
                    (2, (Launches => Launches, others => <>));
                  Flock.Scenarios.Set_All_Ships
                    (World, Flight'Access, Ship'Access);
                  for Step in 1 .. 1_200 loop
                     Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
                  end loop;
                  for Boid of World.Boids loop
                     if not Flock.Ships.Is_Drone (Boid.Ship) then
                        Left (Boid.Team) := @ + 1;
                     end if;
                  end loop;
                  for Team in Kinds'Range loop
                     Total.Left (Team) := @ + Left (Team);
                     if Left (Team) > 0 and then Left (3 - Team) = 0 then
                        Total.Won (Team) := @ + 1;
                     end if;
                  end loop;
                  Launched := @ + World.Launched_Count;
                  Adds_Up := @
                    and then World.Boid_Count + World.Lost_Count
                             + World.Destroyed.Last_Index
                             = 25 + World.Launched_Count;
               end;
            end loop;
            Ada.Text_IO.Put_Line
              ("battle with thargons: " & Total.Left (1)'Image & " to"
               & Total.Left (2)'Image & " left," & Total.Won (1)'Image
               & " to" & Total.Won (2)'Image & " won,"
               & Launched'Image & " launched");
            Check ("battle with thargons: every ship is accounted for",
                   Adds_Up);
         end return;
      end Fight;

      Without : constant Result := Fight (Launches => False, Runs => 4);
      Usual   : constant Result := Fight (Launches => True, Runs => 24);
      Clever  : constant Result :=
                  Fight
                    (Launches => True, Runs => 24, Mothership_Cost => 0.3);
      --  These battles are too close for a few runs to be enough
   begin
      Check ("battle with thargons: without them, Vipers win",
             Without.Left (1) > 40 and then Without.Left (2) = 0);
      Check ("battle with thargons: with them, Thargoids win",
             Usual.Won (2) > Usual.Won (1));
      Check ("battle with thargons: it pays to attack motherships first",
             Clever.Won (1) > Usual.Won (1)
               and then Clever.Won (2) < Usual.Won (2));
   end Test_Battle_With_Thargons;

   ---------------------------
   -- Test_Battle_Of_Models --
   ---------------------------

   procedure Test_Battle_Of_Models is
      Left : constant Survivors :=
               Fight ([1 => (Flight => Flock.Boids.Newtonian, others => <>),
                       2 => (others => <>)], 4);
   begin
      Check ("battle of models: Newtonian ships beat classic ones",
             Left (1) > 4 * Left (2));
   end Test_Battle_Of_Models;

   ----------------------------
   -- Test_Battle_Of_Tactics --
   ----------------------------

   procedure Test_Battle_Of_Tactics is
      Spread : constant Fleet_Type :=
                 (Flight => Flock.Boids.Newtonian, Share => 1.3);
      Plain  : constant Fleet_Type :=
                 (Flight => Flock.Boids.Newtonian, Share => 1.0);
      Loose  : constant Fleet_Type :=
                 (Flight => Flock.Boids.Classic, Share => 1.0);
      Focus  : constant Fleet_Type :=
                 (Flight => Flock.Boids.Classic, Share => 0.5);
      --  With Newtonian flight, sharing targets costs too little to show in
      --  a few runs
      One    : constant Survivors := Fight ([Spread, Plain], 12);
      Two    : constant Survivors := Fight ([Loose, Focus], 12);
   begin
      Check ("battle of tactics: it helps to spread out over targets",
             One (1) > One (2));
      Check ("battle of tactics: it does not help to share them",
             Two (1) > Two (2));
   end Test_Battle_Of_Tactics;

   -----------------
   -- Test_Combat --
   -----------------

   procedure Test_Combat is
      Dt    : constant := 0.1;
      Cobra : constant Elite.Elite_Build := Elite.Cobra_Mark_III;

      type Crewed_Ship is
         record
            Boid  : Flock.Boids.Boid_Type;
            Build : Elite.Elite_Build;
         end record;

      function Ship
        (Id       : Boid_Id;
         Team     : Team_Id;
         Position : Vector_3;
         Facing   : Vector_3 := (1.0, 0.0, 0.0);
         Kind     : Elite.Elite_Build := Elite.Cobra_Mark_III;
         Flight   : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
         return Crewed_Ship;
      --  A ship at rest

      function Hurt
        (Ship   : Crewed_Ship;
         Energy : Real)
         return Crewed_Ship
      is (Ship.Boid, Ship.Build.With_Energy (Energy));

      procedure Add
        (World : in out Flock.Worlds.World_Type;
         Ship  : Crewed_Ship);

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive);
      --  Let everyone fire without wanting to go anywhere

      function New_World
        (Share : Positive_Real := 1.0)
         return Flock.Worlds.World_Type;
      --  An empty world where teams 1 and 2 are fighters

      function After
        (First, Second : Crewed_Ship;
         Steps         : Positive := 2)
         return Flock.Worlds.World_Type;
      --  Two ships after a number of steps. They choose their targets at the
      --  end of the first, so they first fire during the second.

      ---------
      -- Add --
      ---------

      procedure Add
        (World : in out Flock.Worlds.World_Type;
         Ship  : Crewed_Ship)
      is
      begin
         World.Add_Boid (Ship.Boid, Ship.Build);
      end Add;

      -----------
      -- After --
      -----------

      function After
        (First, Second : Crewed_Ship;
         Steps         : Positive := 2)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := New_World do
            Add (World, First);
            Add (World, Second);
            Pass_Time (World, Steps);
         end return;
      end After;

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Share : Positive_Real := 1.0)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Set_Fighters (1, (Share => Share, others => <>));
            World.Set_Fighters (2);
         end return;
      end New_World;

      ---------------
      -- Pass_Time --
      ---------------

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive)
      is
      begin
         for Step in 1 .. Steps loop
            World.Step
              (Vector_Array'(1 .. World.Boid_Count => Zero), Dt);
         end loop;
      end Pass_Time;

      ----------
      -- Ship --
      ----------

      function Ship
        (Id       : Boid_Id;
         Team     : Team_Id;
         Position : Vector_3;
         Facing   : Vector_3 := (1.0, 0.0, 0.0);
         Kind     : Elite.Elite_Build := Elite.Cobra_Mark_III;
         Flight   : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
         return Crewed_Ship
      is
      begin
         return Result : Crewed_Ship :=
           ((Id => Id, Team => Team, Position => Position, others => <>),
            Kind)
         do
            Flock.Boids.Board (Result.Boid, Kind, Flight);
            Result.Boid.Attitude := Flock.Ships.Level (Facing);
         end return;
      end Ship;

      Away   : constant Vector_3 := (-1.0, 0.0, 0.0);
      Beside : constant Vector_3 := (0.0, 0.0, 1.0);
      Hunter : constant Crewed_Ship := Ship (1, 1, Zero);
      Victim : constant Crewed_Ship :=
                 Ship (2, 2, (50.0, 0.0, 0.0), Beside);
      Dying  : constant Crewed_Ship :=
                 Hurt (Victim, 5.0);
   begin
      declare
         World : constant Flock.Worlds.World_Type := After (Hunter, Victim);
      begin
         Check ("combat: a shot takes energy from the ship that it hits",
                Close (Energy (World.Boid (2)),
                       Cobra.Max_Energy - 6.0 + Cobra.Recharge_Rate * Dt));
         Check ("combat: the ship that fires loses none",
                Close (Energy (World.Boid (1)), Cobra.Max_Energy));
         Check ("combat: a shot ends at the hull",
                World.Boid (1).Shots (1).Hit = 2
                and then Close (World.Boid (1).Shots (1).Stop,
                                (50.0 - Cobra.Performance.Radius, 0.0, 0.0),
                                1.0E-6));
         Check ("combat: a ship knows what hit it",
                World.Boid (2).Hit_By = 1);
      end;

      Check ("combat: energy comes back",
             Close
               (Energy
                  (After (Ship (1, 1, Zero, Away), Hurt (Victim, 200.0),
                          Steps => 1).Boid (2)),
                200.0 + Cobra.Recharge_Rate * Dt));
      Check ("combat: a laser only reaches so far",
             After (Hunter, Ship (2, 2, (160.0, 0.0, 0.0), Beside))
             .Boid (2).Condition = 1.0);
      Check ("combat: a laser only fires forwards",
             After (Ship (1, 1, Zero, Beside), Victim)
             .Boid (2).Condition = 1.0);
      Check ("combat: a turret fires backwards",
             After (Ship (1, 1, Zero, Away, Elite.Thargoid), Victim)
             .Boid (2).Condition < 1.0);
      declare
         World : constant Flock.Worlds.World_Type :=
                   After (Ship (1, 1, Zero, Beside, Elite.Thargoid),
                          Victim, Steps => 12);
      begin
         Check ("combat: a turret fires sideways, once a second",
                Energy (World.Boid (2)) < Cobra.Max_Energy
                and then Energy (World.Boid (2))
                         >= Cobra.Max_Energy - 2.0 * 12.5);
      end;

      declare
         World : constant Flock.Worlds.World_Type := After (Hunter, Dying);
      begin
         Check ("combat: a ship without energy is destroyed",
                World.Boid_Count = 1
                and then World.Destroyed.Last_Index = 1
                and then World.Destroyed.First_Element = 2);
         Check ("combat: destroyed ships are not lost",
                World.Lost_Count = 0);
      end;

      declare
         World : constant Flock.Worlds.World_Type :=
                   After (Hurt (Hunter, 5.0),
                          Hurt (Ship (2, 2, (50.0, 0.0, 0.0), Away), 5.0));
      begin
         Check ("combat: ships can destroy each other at the same time",
                World.Boid_Count = 0);
      end;

      declare
         World : Flock.Worlds.World_Type := New_World;
      begin
         Add (World, Hunter);
         Add (World, Victim);
         Add (World, Ship (3, 1, (25.0, 3.0, 0.0), Beside));
         Pass_Time (World, 2);
         Check ("combat: a pilot holds fire if a teammate is in the way",
                World.Boid (1).Target = 2
                and then World.Boid (1).Last_Shot = Flock.Boids.Never);
      end;

      declare
         World : Flock.Worlds.World_Type := New_World;
      begin
         Add (World, Hunter);
         Add (World, Victim);
         World.Add_Obstacle
           ((Id => 1, Position => (25.0, 0.0, 0.0), Radius => 5.0,
             others => <>));
         Pass_Time (World, 2);
         Check ("combat: a rock stops a laser",
                Energy (World.Boid (2)) = Cobra.Max_Energy
                and then Close (World.Boid (1).Shots (1).Stop,
                                (20.0, 0.0, 0.0), 1.0E-6));
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Set_Fighters (1);
         Add (World, Hunter);
         Add (World, Victim);
         Pass_Time (World, 2);
         Check ("combat: teams that do not fight are left alone",
                World.Boid (1).Target = 0);
      end;

      for Flight in Flock.Boids.Ship_Flight loop
         Check ("combat: ships turn to aim, " & Flight'Image,
                After (Ship (1, 1, Zero, (1.0, 1.0, 1.0), Flight => Flight),
                       Victim, Steps => 40)
                .Boid (2).Condition < 1.0);
      end loop;

      declare
         Weak  : constant Crewed_Ship :=
                   Hurt (Ship (1, 1, Zero, Away), 63.0);
         Far   : constant Crewed_Ship :=
                   Ship (2, 2, (200.0, 0.0, 0.0));
         --  In sight, but out of reach
         World : Flock.Worlds.World_Type :=
                   After (Weak, Far, Steps => 1);
      begin
         Check ("combat: a weak ship retreats",
                World.Boid (1).Retreating
                and then World.Boid (1).Alarm = 1.0
                and then World.Boid (1).Threat = Far.Boid.Position);
         Pass_Time (World, 200);
         Check ("combat: it does not return as soon as it is stronger",
                Energy (World.Boid (1)) > 0.5 * Cobra.Max_Energy
                and then World.Boid (1).Retreating);
         Pass_Time (World, 60);
         Check ("combat: it does return when it is strong again",
                not World.Boid (1).Retreating
                and then World.Boid (1).Alarm = 0.0);
      end;

      for Share of Vector_Array'
        [(0.5, 3.0, 0.0), (1.0, 2.0, 0.0), (1.3, 2.0, 0.0)]
      loop
         declare
            World  : Flock.Worlds.World_Type := New_World (Share.X);
            Friend : Crewed_Ship :=
                       Ship (4, 1, (120.0, 60.0, 0.0), Beside);
         begin
            Add (World, Hunter);
            Add (World, Ship (2, 2, (100.0, 0.0, 0.0), Beside));
            Add (World, Ship (3, 2, (120.0, 40.0, 0.0), Beside));
            Friend.Boid.Target := 3;
            Add (World, Friend);
            Pass_Time (World, 1);
            Check ("combat: share" & Integer (10.0 * Share.X)'Image
                   & " tenths decides who attacks what",
                   World.Boid (1).Target = Boid_Id'Base (Share.Y));
         end;
      end loop;
   end Test_Combat;

   -----------------------------
   -- Test_Fighter_Behaviours --
   -----------------------------

   procedure Test_Fighter_Behaviours is
      Attacking : constant Flock.Behaviours.Attacking.Attacking_Behaviour :=
                    (Share         => 10.0 / 14.0,
                     Patrol_Speed  => 5.0,
                     Stand_Off     => 50.0,
                     Break_Off     => 40.0,
                     Response_Time => 1.0,
                     Steady_Time   => 2.0,
                     others        => <>);
      Evading   : constant Flock.Behaviours.Evading.Evading_Behaviour :=
                    (Share => 0.75, Duration => 1.0, Change_Time => 2.0);

      function Attack
        (Boid     : Flock.Boids.Boid_Type;
         Position : Vector_3;
         Velocity : Vector_3 := Zero)
         return Vector_3;
      --  The force on Boid, whose target is at this Position

      ------------
      -- Attack --
      ------------

      function Attack
        (Boid     : Flock.Boids.Boid_Type;
         Position : Vector_3;
         Velocity : Vector_3 := Zero)
         return Vector_3
      is
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Boid (Boid);
         World.Add_Boid (New_Boid (2, Position, Velocity, Team => 2));
         return Attacking.Force (Boid, Zero, World);
      end Attack;

      Classic   : Flock.Boids.Boid_Type := New_Boid (1, Zero);
      Newtonian : Flock.Boids.Boid_Type := New_Boid (1, Zero);
      Hit       : Flock.Boids.Boid_Type;
      Push      : Vector_3;
   begin
      Flock.Boids.Board (Classic, Elite.Cobra_Mark_III);
      Flock.Boids.Board (Newtonian, Elite.Cobra_Mark_III,
                         Flock.Boids.Newtonian);
      Classic.Target := 2;
      Newtonian.Target := 2;

      Check ("fighters: fly at a target ahead",
             Close (Attack (Classic, (100.0, 0.0, 0.0)), (10.0, 0.0, 0.0)));
      Check ("fighters: fly on after passing a target",
             Attack (Classic, (-20.0, 0.0, 0.0)).X > 0.0);
      Check ("fighters: turn back from further away",
             Attack (Classic, (-60.0, 0.0, 0.0)).X < 0.0);
      Check ("fighters: Newtonian ships match the target's velocity",
             Close (Attack (Newtonian, (100.0, 0.0, 0.0), (0.0, 4.0, 0.0)),
                    (0.5 * Flock.Boids.Top_Speed (Newtonian) / 1.4,
                     2.0, 0.0)));
      Check ("fighters: a retreating ship does not attack",
             Attack ((Classic with delta Retreating => True),
                     (100.0, 0.0, 0.0)) = Zero);

      Hit := (Classic with delta
                Last_Hit => 0.0, Hit_By => 3,
                Hit_From => (0.0, 0.0, 50.0));
      Push := Evading.Force (Hit, Zero, Empty_World);
      Check ("fighters: evade sideways after a hit",
             Close (Norm (Push), 4.8) and then Close (Push.Z, 0.0));
      Check ("fighters: do not evade without a hit",
             Evading.Force (Classic, Zero, Empty_World) = Zero);
      Check ("fighters: do not evade a ship in their sights",
             Evading.Force
               ((Hit with delta Hit_By => 2, Hit_From => (50.0, 0.0, 0.0)),
                Zero, Empty_World) = Zero);

      declare
         function Evades
           (Choice     : Flock.Worlds.Evade_Choice;
            Turrets    : Boolean     := False;
            Target     : Boid_Id'Base := 2;
            Retreating : Boolean     := False)
            return Boolean;
         --  Whether a ship moves aside if another one than its target hits it

         ------------
         -- Evades --
         ------------

         function Evades
           (Choice     : Flock.Worlds.Evade_Choice;
            Turrets    : Boolean     := False;
            Target     : Boid_Id'Base := 2;
            Retreating : Boolean     := False)
            return Boolean
         is
            World : Flock.Worlds.World_Type := Empty_World;
            Boid  : Flock.Boids.Boid_Type := Hit;
         begin
            World.Add_Boid (Boid);
            World.Add_Boid
              (New_Boid (2, (90.0, 0.0, 0.0), Zero, Team => 2));
            World.Set_Fighters (1, (Evades => Choice, others => <>));
            Boid.Target := Target;
            Boid.Retreating := Retreating;
            for Weapon of Boid.Ship.Weapons loop
               Weapon.Turret := Turrets;
            end loop;
            return Evading.Force (Boid, Zero, World) /= Zero;
         end Evades;

         use Flock.Worlds;
      begin
         Check ("fighters: those with fixed guns aim instead of evading",
                not Evades (When_Idle)
                and then Evades (When_Idle, Turrets => True));
         Check ("fighters: unless they flee or have no target",
                Evades (When_Idle, Retreating => True)
                and then Evades (When_Idle, Target => 0));
         Check ("fighters: or it is their habit",
                Evades (Always)
                and then not Evades (Never, Turrets => True)
                and then not Evades (Never, Retreating => True));
      end;
   end Test_Fighter_Behaviours;

   --------------------
   -- Test_Computers --
   --------------------

   procedure Test_Computers is
      use Flock.Builds.Modular;
      use Flock.Computers;

      type Word is mod 2 ** 16;
      type Word_Array is array (Positive range <>) of Word;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");
      Scout  : constant Modular_Build :=
                 Flock.Builds.Modular.Files.Read
                   (Folder & "computer-scout.ship");
      LF     : constant Character := Ada.Characters.Latin_1.LF;

      Order  : constant Word := 8#160000#;
      Stay   : constant Word := 8#000777#;
      --  Where the target goes, and an instruction that does nothing for
      --  ever

      Ship   : constant Ship_Report :=
                 (Time      => 12.5,
                  Position  => (4.0, 0.0, 8.0),
                  Velocity  => (1.0, 2.0, -3.0),
                  Forward   => (0.0, 1.0, 0.0),
                  Up        => (0.0, 0.0, 1.0),
                  Top_Speed => 30.0,
                  Fuel      => 0.5,
                  Fights_At => 100.0,
                  Hit_Share => 0.25,
                  Missiles  => 7,
                  Target    => 9,
                  Reach     => 150.0,
                  Turn_Time => 2.0,
                  Retreats  => True,
                  Must_Aim  => True,
                  Id        => 12,
                  Hit_By    => 300,
                  Hit_Ago   => 0.5,
                  Hit_From  => (0.0, 0.0, 16.0),
                  Acceleration => 4.0,
                  Has_Bands => True,
                  Toughness => [200.0, 100.0],
                  Walls     => [0.5, 1.0],
                  Has_Goal     => True,
                  Goal         => (8.0, 0.0, -2.0),
                  Goal_Radius  => 40.0,
                  Goal_Is_Safe => False,
                  Keeps_Course => True,
                  Protects     => 3,
                  Protected_Middle   => (0.0, 16.0, 0.0),
                  Protected_Velocity => (1.0, 0.0, 0.0),
                  Has_ECM    => True,
                  ECM_In     => 0.71,
                  ECM_Energy => 100.0,
                  ECM_Cost   => 50.0,
                  ECM_Radius => 150.0,
                  Pods       => 4,
                  Pod_In     => 1.0);
      Weapons : constant Weapon_Report_Array :=
                 [(Reach => 100.0, others => <>),
                  (Reach => 150.0, Mount => (0.0, 1.0, 0.0), Limit => -0.5,
                   Loaded_In => 0.31, Turret => True, Lance => True,
                   others => <>)];
      Parts  : constant Part_Report_Array :=
                 [(Kind => 1, Health => 0.001, others => <>),
                  (Kind => 7, Health => 1.0, Full => 0.25,
                   Loaded_In => 0.31, others => <>)];
      Near   : constant Contact_Report :=
                 (Id => 5, Gap => 9.0, Position => (10.0, 0.0, 0.0),
                  Velocity => (0.0, 1.5, 0.0), Is_Enemy => True,
                  others => <>);
      Far    : constant Contact_Report :=
                 (Near with delta
                    Id => 300, Gap => 13.0, Position => (0.0, 14.0, 0.0),
                    Has_Lance => True, Is_Dangerous => True);

      Friend : constant Contact_Report :=
                 (Near with delta
                    Id => 6, Is_Enemy => False, Is_Protected => True);

      function Situation
        (Contacts  : Contact_Report_Array;
         Missiles  : Missile_Report_Array := [];
         Teammates : Teammate_Report_Array := [];
         Letters   : Letter_Array := [];
         Now       : Ship_Report := Ship;
         Guns      : Weapon_Report_Array := Weapons;
         Rack      : Part_Report_Array := Parts)
         return Situation_Type
      is (Parts         => Rack'Length,
          Weapons       => Guns'Length,
          Contacts      => Contacts'Length,
          Missiles      => Missiles'Length,
          Teammates     => Teammates'Length,
          Letters       => Letters'Length,
          Ship          => Now,
          Part_List     => Rack,
          Weapon_List   => Guns,
          Contact_List  => Contacts,
          Missile_List  => Missiles,
          Teammate_List => Teammates,
          Letter_List   => Letters);

      function Code (Words : Word_Array) return Program_Type;
      --  A program that starts at address zero

      function Seen (Address : Word) return Word;
      --  What a program finds there when it can see the ship and parts above,
      --  and the contacts Near, Far and Friend, a missile and a letter

      function Choice
        (Contacts : Contact_Report_Array)
         return Boid_Id'Base;
      --  What closest.s orders

      function Failure_Of (Words : Word_Array) return String;
      --  Why this program stops, if it does

      function With_Program
        (Program : Program_Type;
         Speed   : Non_Negative_Real := 20.0)
         return Modular_Build;
      --  The scout with this in its computer, which is too small to hit

      function Program_File (Name : String) return Program_Type;
      --  One that is in the folder with the ships

      function With_Order
        (Address, Value : Word)
         return Modular_Build
      is (With_Program (Code ([8#012737#, Value, Address, Stay])));
      --  mov #value, @#address

      function Orders_Of (Address, Value : Word) return Orders_Type
      is (Orders (Create (With_Order (Address, Value).Computers (1).Program)));

      function Message (Computer_Lines : String) return String;
      --  What is wrong with a design that has these lines

      function Fight
        (First, Second : Modular_Build)
         return Flock.Worlds.World_Type;
      --  A world with a battle, before it starts

      procedure Go_On
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive);

      ------------
      -- Choice --
      ------------

      function Choice
        (Contacts : Contact_Report_Array)
         return Boid_Id'Base
      is
         Computer : Computer_Type := Create (Scout.Computers (1).Program);
      begin
         Show (Computer, Situation (Contacts));
         Run (Computer, 2.0);
         return Orders (Computer).Target;
      end Choice;

      ----------
      -- Code --
      ----------

      function Code (Words : Word_Array) return Program_Type is
         Image : String (1 .. 2 * Words'Length);
      begin
         for I in Words'Range loop
            Image (2 * I - 1) := Character'Val (Words (I) mod 256);
            Image (2 * I) := Character'Val (Words (I) / 256);
         end loop;
         return To_Program (Image);
      end Code;

      ----------------
      -- Failure_Of --
      ----------------

      function Failure_Of (Words : Word_Array) return String is
         Computer : Computer_Type := Create (Code (Words));
      begin
         Show (Computer, Situation ([]));
         Run (Computer, 2.0);
         return Failure (Computer);
      end Failure_Of;

      -----------
      -- Fight --
      -----------

      function Fight
        (First, Second : Modular_Build)
         return Flock.Worlds.World_Type
      is
         function Flight
           (Unused_Team : Team_Id)
            return Flock.Boids.Flight_Model
         is (Flock.Boids.Newtonian);

         function Chosen_Ship
           (Team : Team_Id)
            return Flock.Builds.Build_Interface'Class
         is (if Team = 1 then First else Second);

      begin
         return World : Flock.Worlds.World_Type :=
           Flock.Scenarios.Battle ([6, 6], 2)
         do
            for Team in Team_Id range 1 .. 2 loop
               World.Set_Fighters
                 (Team, (Missiles => Flock.Worlds.Fire_Early, others => <>));
            end loop;
            Flock.Scenarios.Set_All_Ships
              (World, Flight'Access, Chosen_Ship'Access);
         end return;
      end Fight;

      -----------
      -- Go_On --
      -----------

      procedure Go_On
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive)
      is
         Teams : Flock.Behaviours.Team_Behaviours;
      begin
         for Team in Team_Id range 1 .. 2 loop
            Teams.Set_Team
              (Team,
               Flock.Scenarios.Fighter_Behaviours
                 (Flock.Scenarios.Ship_Character (Flock.Ships.Kind_Scout)));
         end loop;
         for Step in 1 .. Steps loop
            Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         end loop;
      end Go_On;

      -------------
      -- Message --
      -------------

      function Message (Computer_Lines : String) return String is
      begin
         return "no mistake in "
           & Flock.Builds.Modular.Files.Parse
               ("ship Test boat" & LF & "hull" & LF & "mass 1" & LF
                & "size 1 1 1" & LF & "strength 1" & LF
                & "computer" & LF & "mass 1" & LF
                & "size 1 1 1" & LF & "strength 1" & LF
                & Computer_Lines, Folder & "boat").Name;
      exception
         when E : Flock.Builds.Modular.Files.Design_Error =>
            return Ada.Exceptions.Exception_Message (E);
      end Message;

      ------------------
      -- Program_File --
      ------------------

      function Program_File (Name : String) return Program_Type is
         Parts : constant Part_Array :=
                   Flock.Builds.Modular.Files.Parse
                     ("ship Test boat" & LF & "hull" & LF & "mass 1" & LF
                      & "size 1 1 1" & LF & "strength 1" & LF
                      & "computer" & LF & "mass 1" & LF
                      & "size 1 1 1" & LF & "strength 1" & LF
                      & "speed 20" & LF & "program " & Name,
                      Folder & "boat").Parts;
      begin
         return Program : Program_Type do
            for Part of Parts loop
               if Part.Kind = Computer then
                  Program := Part.Program;
               end if;
            end loop;
         end return;
      end Program_File;

      ----------
      -- Seen --
      ----------

      function Seen (Address : Word) return Word is
         Computer : Computer_Type :=
                      Create (Code ([8#013737#, Address, Order, 8#000774#]));
         --  mov @#address, @#160000, again and again
      begin
         Show
           (Computer,
            Situation
              ([Near, Far, Friend],
               Missiles  =>
                 [(Id => 11, Gap => 2.0, Position => (0.0, 0.0, 3.0),
                   Velocity => (0.0, 0.0, -30.0))],
               Teammates =>
                 [(Contact => 3, Target => 300, Is_Retreating => True,
                   Is_Hiding => True, Condition => 0.75, Missiles => 2)],
               Letters   =>
                 [(Sender => 8, Message => [1 => 77, 7 => 99, others => 0],
                   others => <>),
                  (Sender => 7, Channel => 1, others => <>),
                  (Sender => 9, others => <>)]));
         Run (Computer, 1.0);
         return Word (Orders (Computer).Target);
      end Seen;

      ------------------
      -- With_Program --
      ------------------

      function With_Program
        (Program : Program_Type;
         Speed   : Non_Negative_Real := 20.0)
         return Modular_Build
      is
         Parts : Part_Array := Scout.Parts;
      begin
         for Part of Parts loop
            if Part.Kind = Computer then
               Part.Program := Program;
               Part.Speed := Speed;
               Part.Extent := (1.0E-4, 1.0E-4, 1.0E-4);
            end if;
         end loop;
         return Create (Flock.Ships.Kind_Scout, Parts, "computer scout");
      end With_Program;

      Pilot : constant Modular_Build := With_Program (Code ([Stay]));
      --  Its program never orders anything
   begin
      --  The high word of a float comes second
      Check ("computers: the table of the ship",
             Seen (8#100002#) = 16#4148#
             and then Seen (8#100004#) = 3
             and then Seen (8#100006#) = 2
             and then Seen (8#100010#) = 9
             and then Seen (8#100012#) = 7
             and then Seen (8#100016#) = 16#3F80#
             and then Seen (8#100022#) = 16#4000#
             and then Seen (8#100026#) = 16#C040#
             and then Seen (8#100036#) = 16#3F80#
             and then Seen (8#100056#) = 16#3F80#
             and then Seen (8#100062#) = 16#41F0#
             and then Seen (8#100066#) = 16#3F00#
             and then Seen (8#100072#) = 16#42C8#);
      Check ("computers: more about the ship",
             Seen (8#100074#) = 1
             and then Seen (8#100076#) = 1
             and then Seen (8#100102#) = 16#3E80#
             and then Seen (8#100104#) = 2
             and then Seen (8#100112#) = 16#4080#
             and then Seen (8#100122#) = 16#4100#
             and then Seen (8#100126#) = 16#4316#
             and then Seen (8#100132#) = 16#4000#
             and then Seen (8#100134#) = 8#57#);
      Check ("computers: ends and walls",
             Seen (8#100172#) = 16#4348#
             and then Seen (8#100176#) = 16#42C8#
             and then Seen (8#100202#) = 16#3F00#
             and then Seen (8#100206#) = 16#3F80#);
      Check ("computers: who hit the ship",
             Seen (8#100140#) = 12
             and then Seen (8#100142#) = 300
             and then Seen (8#100146#) = 16#3F00#
             and then Seen (8#100162#) = 16#4180#
             and then Seen (8#100166#) = 16#4080#);
      Check ("computers: the table of weapons",
             Seen (8#100136#) = 2
             and then Seen (8#116000#) = 0
             and then Seen (8#116006#) = 16#42C8#
             and then Seen (8#116012#) = 16#3F80#
             and then Seen (8#116026#) = 16#3F80#
             and then Seen (8#116040#) = 5
             and then Seen (8#116042#) = 4
             and then Seen (8#116056#) = 16#3F80#
             and then Seen (8#116066#) = 16#BF00#
             and then Seen (8#116100#) = 0);
      Check ("computers: they say where to go, and whom to protect",
             Seen (8#100212#) = 16#4100#
             and then Seen (8#100222#) = 16#C000#
             and then Seen (8#100226#) = 16#4220#
             and then Seen (8#100230#) = 3
             and then Seen (8#100242#) = 16#4180#
             and then Seen (8#100252#) = 16#3F80#
             and then Seen (8#102102#) = 8#400#);
      Check ("computers: ECM and pods",
             Seen (8#100264#) = 1
             and then Seen (8#100266#) = 8
             and then Seen (8#100272#) = 16#42C8#
             and then Seen (8#100276#) = 16#4248#
             and then Seen (8#100302#) = 16#4316#
             and then Seen (8#100304#) = 4
             and then Seen (8#100306#) = 10);
      Check ("computers: the table of missiles",
             Seen (8#106000#) = 11
             and then Seen (8#106002#) = 0
             and then Seen (8#106006#) = 16#4000#
             and then Seen (8#106022#) = 16#4040#
             and then Seen (8#106036#) = 16#C1F0#
             and then Seen (8#106040#) = 0);
      Check ("computers: the table of teammates",
             Seen (8#112000#) = 6
             and then Seen (8#112002#) = 300
             and then Seen (8#112004#) = 3
             and then Seen (8#112006#) = 75
             and then Seen (8#112010#) = 2
             and then Seen (8#112012#) = 8#102100#
             and then Seen (8#112020#) = 0);
      Check ("computers: the table of messages",
             Seen (8#114000#) = 8
             and then Seen (8#114002#) = 77
             and then Seen (8#114016#) = 99
             and then Seen (8#114020#) = 9
             and then Seen (8#114040#) = 0);
      Check ("computers: the table of parts",
             Seen (8#101000#) = 1
             and then Seen (8#101002#) = 1
             and then Seen (8#101010#) = 7
             and then Seen (8#101012#) = 100
             and then Seen (8#101014#) = 25
             and then Seen (8#101016#) = 4
             and then Seen (8#101020#) = 0);
      Check ("computers: the table of contacts",
             Seen (8#102000#) = 5
             and then Seen (8#102002#) = 1
             and then Seen (8#102006#) = 16#4110#
             and then Seen (8#102012#) = 16#4120#
             and then Seen (8#102032#) = 16#3FC0#
             and then Seen (8#102040#) = 300
             and then Seen (8#102042#) = 8#301#
             and then Seen (8#102056#) = 16#4160#
             and then Seen (8#102100#) = 6
             and then Seen (8#102140#) = 0);

      Check ("computers: closest.s chooses the closest enemy",
             Choice ([Near, Far]) = 5
             and then Choice ([(Near with delta Is_Enemy => False), Far])
                      = 300
             and then Choice ([(Near with delta Is_Enemy => False)]) = 0
             and then Choice ([]) = 0);
      Check ("computers: closest.s does not change targets all the time",
             Choice ([Near, (Far with delta Is_Target => True)]) = 300
             and then Choice
               ([Near, (Far with delta Position => (0.0, 14.5, 0.0),
                        Is_Target => True)]) = 5);
      Check ("computers: more contacts than fit in the table",
             Choice ([1 .. 90 => (Near with delta Is_Enemy => False)]) = 0);

      declare
         Computer : Computer_Type := Create (Scout.Computers (1).Program);
         Copy     : Computer_Type;
         Steps    : Natural := 0;
      begin
         Show (Computer, Situation ([Near, Far]));
         while Orders (Computer).Target = 0 and then Steps < 100 loop
            Run (Computer, 0.02);
            Steps := @ + 1;
            if Steps = 2 then
               Copy := Computer;
            end if;
         end loop;
         Check ("computers: a slow one needs several steps",
                Orders (Computer).Target = 5 and then Steps in 3 .. 20);
         Check ("computers: a copy goes on by itself",
                Orders (Copy).Target = 0);
         Run (Copy, 2.0);
         Check ("computers: from where the first was",
                Orders (Copy).Target = 5);
      end;

      declare
         --  When it is interrupted, this program counts to a thousand, and
         --  then attacks the first contact

         Start  : constant Word_Array (1 .. 32) :=
                    [8#012706#, 8#1000#,             --  mov #1000, sp
                     8#106427#, 0,                   --  mtps #0
                     1, 8#776#,                      --  wait, again and again
                     others => 0];
         Vector : constant Word_Array := [8#110#, 8#340#, 0, 0];
         Work   : constant Word_Array :=
                    [8#012700#, 1_000,               --  mov #1750, r0
                     8#077001#,                      --  sob r0, .
                     8#013737#, 8#102000#, Order,    --  mov @#102000, ...
                     2];                             --  rti
         Computer : Computer_Type := Create (Code (Start & Vector & Work));
         Turned : constant Ship_Report :=
                    (Ship with delta
                       Forward => (1.0, 0.0, 0.0), Up => (0.0, 1.0, 0.0));
         First  : Boid_Id'Base;
      begin
         Show (Computer, Situation ([Near]));
         Run (Computer, 0.02);
         Show (Computer, Situation ([Far], Now => Turned));
         Check ("computers: tables do not change while a program is busy",
                Shown_Attitude (Computer).Forward = Ship.Forward);
         Run (Computer, 50.0);
         First := Orders (Computer).Target;
         Show (Computer, Situation ([Far], Now => Turned));
         Run (Computer, 50.0);
         Check ("computers: only when it is ready for new ones",
                First = 5
                and then Orders (Computer).Target = 300
                and then Shown_Attitude (Computer).Forward = Turned.Forward);
      end;

      Check ("computers: all orders",
             Orders_Of (8#160000#, 5) = (Target => 5, others => <>)
             and then Orders_Of (8#160002#, 1) = (Launch => Yes, others => <>)
             and then Orders_Of (8#160002#, 2) = (Launch => No, others => <>)
             and then Orders_Of (8#160006#, 16#42C8#)
                      = (Distance => 100.0, others => <>)
             and then Orders_Of (8#160010#, 1)
                      = (Roll_Away => Yes, others => <>)
             and then Orders_Of (8#160012#, 1) = (Retreat => Yes, others => <>)
             and then Orders_Of (8#160014#, 2) = (Point => No, others => <>));
      Check ("computers: orders that mean nothing are up to the pilot",
             (for all Value of Word_Array'[3, 16#C2C8#, 16#7F80#, 16#FFFF#] =>
                Orders_Of (8#160002#, Value) = (others => <>)
                and then (Value = 3
                          or else Orders_Of (8#160006#, Value)
                                  = (others => <>))));

      declare
         function Steered (Speed, Seconds : Word) return Orders_Type
         is (Orders
               (Create
                  (Code ([8#012737#, Speed, 8#160042#,
                          8#012737#, Seconds, 8#160056#, Stay]))));
         --  mov #speed, @#160042; mov #seconds, @#160056: only the high
         --  words of the speed forward and of the time
      begin
         Check ("computers: an order to steer",
                Steered (16#4120#, 16#4000#)
                = (Steer_In => 2.0, Velocity => (10.0, 0.0, 0.0),
                   Steered  => 1, others => <>));
         Check ("computers: steering that means nothing is up to the pilot",
                (for all Bad of Word_Array'[16#7F80#, 16#7FC0#, 16#FF80#] =>
                   Steered (Bad, 16#4000#).Steer_In = 0.0
                   and then Steered (16#4120#, Bad).Steer_In = 0.0)
                and then Steered (16#4120#, 16#C000#).Steer_In = 0.0
                and then Steered (16#4120#, 0).Steer_In = 0.0);
      end;
      Check ("computers: orders for the bow and the roof",
             Orders_Of (8#160072#, 16#4000#)
             = (Bow => (0.0, 0.0, 2.0), Pointed => 1, others => <>)
             and then Orders_Of (8#160106#, 16#4000#)
                      = (Roof => (0.0, 0.0, 2.0), Rolled => 1, others => <>)
             and then Orders_Of (8#160110#, 1)
                      = (Holds_Bow => True, others => <>)
             and then Orders_Of (8#160072#, 16#7FC0#).Bow = Zero);

      Check ("computers: orders for ECM and pods",
             Orders_Of (8#160112#, 1) = (ECM => Yes, others => <>)
             and then Orders_Of (8#160112#, 2) = (ECM => No, others => <>)
             and then Orders_Of (8#160114#, 1) = (Pods => Yes, others => <>)
             and then Orders_Of (8#160114#, 2) = (Pods => No, others => <>));
      Check ("computers: orders for each weapon",
             Orders_Of (8#160200#, 300)
             = (Weapons => [1 => (Target => 300, others => <>),
                            others => <>],
                others  => <>)
             and then Orders_Of (8#160276#, 16#FFFF#)
                      = (Weapons => [32 => (Holds_Fire => True, others => <>),
                                     others => <>],
                         others  => <>));

      Check ("computers: a program cannot change its tables",
             Failure_Of ([8#005037#, 8#100000#, Stay]) /= "");
      Check ("computers: a program can halt",
             Failure_Of ([1 => 0]) /= "");
      Check ("computers: an interrupt needs a stack",
             Ada.Strings.Fixed.Index
               (Failure_Of ([8#106427#, 0, Stay]), "no stack") = 1);
      Check ("computers: a program can do nothing",
             Failure_Of ([1 => Stay]) = "");

      Check ("computers: a design with one",
             Scout.Computers (1).Program /= No_Program
             and then Scout.Computers (1).Speed = 20.0
             and then Scout.Power = 1.0);
      Check ("computers: other ships have none",
             Design (Flock.Ships.Kind_Scout).Computers = []
             and then Elite.Viper.Computers = []);
      declare
         Broken  : Part_Array := Scout.Parts;
         Hungry  : Part_Array := Scout.Parts;
         Hurt    : Part_Array := Scout.Parts;
         Copied  : Part_Array := Scout.Parts;
         Reports : constant Part_Report_Array := Scout.Part_Reports;
      begin
         for Part of Broken loop
            if Part.Kind in Computer | Power_Plant then
               Part.Worn := (if Part.Kind = Computer then Part.Strength
                             else 0.0);
            end if;
         end loop;
         for Part of Hurt loop
            if Part.Kind = Computer then
               Part.Worn := Part.Strength / 4.0;
            end if;
         end loop;
         for Part of Hungry loop
            if Part.Kind = Power_Plant then
               Part.Output := @ / 2.0;
            end if;
         end loop;
         Check ("computers: a broken one does nothing",
                Create (Flock.Ships.Kind_Scout, Broken).Computers
                = [(Program => Scout.Computers (1).Program,
                    Speed   => 0.0, Health => 0.0, others => <>)]);
         Check ("computers: a damaged one is slower",
                Close
                  (Create (Flock.Ships.Kind_Scout, Hurt).Computers (1).Speed,
                   15.0)
                and then Close
                  (Create (Flock.Ships.Kind_Scout, Hurt).Computers (1).Health,
                   0.75));
         Check ("computers: with half the power they are half as fast",
                Close
                  (Create (Flock.Ships.Kind_Scout, Hungry).Computers (1).Speed,
                   10.0));
         for Part of Copied loop
            if Part.Kind = Flock.Builds.Modular.Computer then
               Part.Copies := 4;
            end if;
         end loop;
         Check ("computers: copies of the tables share the time",
                Close
                  (Create (Flock.Ships.Kind_Scout, Copied).Computers (1).Speed,
                   5.0)
                and then Create
                  (Flock.Ships.Kind_Scout, Copied).Computers (1).Copies = 4);
         Check ("computers: they know which part is which weapon",
                Reports'Length = Broken'Length
                and then
                  (for all I in Reports'Range =>
                     Reports (I).Kind = Part_Kind'Pos (Broken (I).Kind) + 1
                     and then (if Broken (I).Kind = Weapon
                               then Reports (I).Weapon > 0
                               else Reports (I).Weapon = 0))
                and then (for all Number in 1 .. 2 =>
                            (for some Report of Reports =>
                               Report.Weapon = Number)));
      end;

      Check ("computers: a design without a program",
             Message ("speed 20") = Folder
               & "boat:6: computer has no program");
      Check ("computers: a program that is not there",
             Message ("speed 20" & LF & "program none.bin") = Folder
               & "boat:11: cannot read the program " & Folder & "none.bin");
      Check ("computers: a program next to the design",
             Message ("speed 20" & LF & "program closest.bin")
             = "no mistake in test_boat");
      declare
         Start : constant String :=
                   "speed 40" & LF & "program closest.bin" & LF;
         Fine  : constant String := "no mistake in test_boat";

         function Needs (Lines : String) return Real
         is ([for Part of Flock.Builds.Modular.Files.Parse
                ("ship Test boat" & LF & "hull" & LF & "mass 1" & LF
                 & "size 1 1 1" & LF & "strength 1" & LF
                 & "computer" & LF & "mass 1" & LF & "size 1 1 1" & LF
                 & "strength 1" & LF & Lines, Folder & "boat").Parts
                => Part.Needs]'Reduce ("+", 0.0));
      begin
         Check ("computers: a design with copies",
                Message (Start & "copies 3") = Fine
                and then Message (Start & "copies 8") = Fine);
         Check ("computers: but not with none, too many or a half",
                Message (Start & "copies 0") = Folder
                  & "boat:12: copies must be from 1 to 8"
                and then Message (Start & "copies 9") = Folder
                  & "boat:12: copies must be from 1 to 8"
                and then Message (Start & "copies 1.5") = Folder
                  & "boat:12: copies must be a whole number");
         Check ("computers: a fast one needs power",
                Message (Start & "needs 2") = Fine
                and then Message (Start & "needs 1.9") = Folder
                  & "boat:12: needs must be at least the speed / 20"
                and then Close (Needs (Start & "needs 3"), 3.0)
                and then Close (Needs (Start), 2.0));
      end;

      Check ("computers: a design without a speed",
             Message ("program closest.bin") = Folder
               & "boat:6: computer has no speed");
      declare
         More : constant String :=
                  LF & "computer" & LF & "mass 1" & LF & "size 1 1 1" & LF
                  & "strength 1" & LF & "speed 20" & LF
                  & "program closest.bin";
         One  : constant String := "speed 20" & LF & "program closest.bin";
      begin
         Check ("computers: a design with eight",
                Message (One & More & More & More & More & More & More & More)
                = "no mistake in test_boat");
         Check ("computers: but not with more",
                Message
                  (One & More & More & More & More & More & More & More
                   & More)
                = Folder & "boat: a ship can have at most 8 computers");
      end;

      declare
         Nothing : constant Orders_Type := (others => <>);
         Steers  : constant Orders_Type :=
                     (Steer_In => 2.0, Velocity => (1.0, 0.0, 0.0),
                      Steered  => 3, Launch => No, Holds_Bow => True,
                      Weapons  => [2 => (Holds_Fire => True, others => <>),
                                   others => <>],
                      others   => <>);
         Guns    : constant Orders_Type :=
                     (Target => 5, Steer_In => 1.0,
                      Velocity => (0.0, 9.0, 0.0), Steered => 1,
                      Launch  => Yes, ECM => Yes, Bow => (0.0, 1.0, 0.0),
                      Weapons => [1 .. 3 => (Target => 7, others => <>),
                                  others => <>],
                      others  => <>);
      begin
         Check ("computers: one that orders nothing changes nothing",
                Combine (Nothing, Steers) = Steers
                and then Combine (Nothing, Guns) = Guns
                and then Combine (Guns, Nothing) = Guns);
         Check ("computers: the first that gives an order wins",
                Combine (Steers, Guns)
                = (Guns with delta
                     Steer_In => 2.0, Velocity => (1.0, 0.0, 0.0),
                     Steered  => 3, Launch => No,
                     Weapons  => [2 => (Holds_Fire => True, others => <>),
                                  1 | 3 => (Target => 7, others => <>),
                                  others => <>]));
      end;

      declare
         type Program_List is array (Positive range <>) of Program_Type;
         type Name_List is array (Positive range <>) of String (1 .. 12);

         function Order_Of (Address, Value : Word) return Program_Type
         is (With_Order (Address, Value).Computers (1).Program);

         function Copy_Of (From, To : Word) return Program_Type
         is (Code ([8#013737#, From, To, 8#000774#]));
         --  mov @#from, @#to, again and again

         function Flown
           (Programs : Program_List;
            Broken   : Natural := 0;
            Steps    : Natural := 3;
            Sensors  : Real := 1.0;
            Computer : Real := 1.0;
            Copies   : Copy_Count := 1)
            return Flock.Worlds.World_Type;
         --  A scout with these computers, near its friend 2 and enemies 3 and
         --  4, after this many steps. One of them can be Broken, and its
         --  Sensors or each Computer damaged. They have so many Copies of
         --  their tables.

         function Ordered
           (Programs : Program_List;
            Broken   : Natural := 0;
            Steps    : Positive := 3)
            return Orders_Type;
         --  What that scout does

         -----------
         -- Flown --
         -----------

         function Flown
           (Programs : Program_List;
            Broken   : Natural := 0;
            Steps    : Natural := 3;
            Sensors  : Real := 1.0;
            Computer : Real := 1.0;
            Copies   : Copy_Count := 1)
            return Flock.Worlds.World_Type
         is
            World : Flock.Worlds.World_Type := Empty_World;
            Eyes  : constant Part_Kind := Flock.Builds.Modular.Sensors;
            Parts : constant Part_Array :=
                      Part_Array'
                        ([for Part of Scout.Parts
                            when Part.Kind /= Flock.Builds.Modular.Computer =>
                              (if Part.Kind = Eyes
                               then (Part with delta
                                       Worn => Part.Strength * (1.0 - Sensors))
                               else Part)])
                      & Part_Array'([for I in Programs'Range =>
                           (Kind    => Flock.Builds.Modular.Computer,
                            Mass    => 0.1,
                            Extent  => (0.1, 0.1, 0.1),
                            Worn    => (if I = Broken then 10.0
                                        else 10.0 * (1.0 - Computer)),
                            Speed   => 20.0,
                            Program => Programs (I),
                            Copies  => Copies,
                            others  => <>)]);
         begin
            for I in Boid_Id range 1 .. 4 loop
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id       => I,
                     Team     => (if I <= 2 then 1 else 2),
                     Position => (40.0 * Real (I), 0.0, 9.0 * Real (I)),
                     Velocity => (1.0, 0.0, 0.0),
                     others   => <>));
            end loop;
            World.Set_Ship
              (1, Create (Flock.Ships.Kind_Scout, Parts),
               Flock.Boids.Newtonian);
            World.Set_Ship (2, Pilot, Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Step in 1 .. Steps loop
               World.Step ([1 .. 4 => Zero], 0.1);
            end loop;
            return World;
         end Flown;

         -------------
         -- Ordered --
         -------------

         function Ordered
           (Programs : Program_List;
            Broken   : Natural := 0;
            Steps    : Positive := 3)
            return Orders_Type
         is
            World : constant Flock.Worlds.World_Type :=
                      Flown (Programs, Broken, Steps);
         begin
            return World.Orders (World.Boid (1));
         end Ordered;

         Attack_3 : constant Program_Type := Order_Of (Order, 3);
         Attack_4 : constant Program_Type := Order_Of (Order, 4);
         Flee     : constant Program_Type := Order_Of (8#160012#, 1);
         Fails    : constant Program_Type := Code ([1 => 0]);
      begin
         Check ("computers: two of them divide the work",
                Ordered ([Attack_4, Flee])
                = (Target => 4, Retreat => Yes, others => <>));
         Check ("computers: the first in the design goes first",
                Ordered ([Attack_4, Attack_3]).Target = 4
                and then Ordered ([Attack_3, Attack_4]).Target = 3);
         Check ("computers: an order that makes no sense does not count",
                Ordered ([Order_Of (Order, 2), Attack_4]).Target = 4);
         Check ("computers: a second one takes over from one that breaks",
                Ordered ([Attack_4, Attack_3], Broken => 1).Target = 3
                and then Ordered ([Fails, Attack_3]).Target = 3
                and then Ordered ([Attack_4, Fails]).Target = 4);
         Check ("computers: they share memory",
                Ordered ([Order_Of (8#140776#, 4),
                          Copy_Of (8#140776#, Order)]).Target = 4
                and then Ordered ([Copy_Of (8#140000#, Order),
                                   Order_Of (8#140000#, 4)]).Target = 4);
         Check ("computers: each knows which one it is",
                Ordered ([Flee, Flee, Copy_Of (8#100310#, Order)]).Target = 3
                and then Ordered ([Copy_Of (8#100312#, Order),
                                   Flee, Flee, Flee]).Target = 4);

         declare
            function Found (Address : Word; Dead : Natural) return Word;
            --  What a program reads there if this line is dead

            -----------
            -- Found --
            -----------

            function Found (Address : Word; Dead : Natural) return Word is
               Computer : Computer_Type :=
                            Create (Copy_Of (Address, Order));
               Lines    : Line_Set := [others => False];
            begin
               Lines (Dead) := True;
               Show (Computer, Situation ([Near, Far, Friend]), Lines);
               Run (Computer, 1.0);
               return Word (Orders (Computer).Target);
            end Found;
         begin
            Check ("computers: a dead line in the tables has only zeros",
                   Found (8#102000#, 32) = 0
                   and then Found (8#102000#, 33) = Word (Near.Id)
                   and then Found (8#102040#, 33) = 0
                   and then Found (8#102040#, 32) = Word (Far.Id)
                   and then Found (8#100004#, 0) = 0
                   and then Found (8#100004#, 255) = 3
                   and then Found (8#116004#, 224) = 0);
         end;

         declare
            Failed : Natural := 0;
         begin
            for Name of Name_List'
              ["closest.bin ", "pilot.bin   ", "gunner.bin  ", "volley.bin  "]
            loop
               for Period in 2 .. 60 loop
                  declare
                     Computer : Computer_Type :=
                                  Create
                                    (Program_File
                                       (Ada.Strings.Fixed.Trim
                                          (Name, Ada.Strings.Right)));
                  begin
                     for Step in 1 .. 5 loop
                        exit when Failure (Computer) /= "";
                        Show
                          (Computer, Situation ([Near, Far, Friend]),
                           Dead => [for I in Line_Set'Range =>
                                      (I * 37 + Period) mod Period < 2]);
                        Run (Computer, 2.0);
                     end loop;
                     Failed := @ + (if Failure (Computer) = "" then 0 else 1);
                  end;
               end loop;
            end loop;
            Check ("computers: our programs can work with dead lines",
                   Failed = 0);
         end;

         declare
            Lookouts : constant Program_List :=
                         [for I in 1 .. 8 =>
                            Copy_Of (8#102040#, 8#160176# + 2 * Word (I))];
            --  Each lets another weapon fire at the second contact, enemy 3

            function Sees
              (Health : Real;
               Steps  : Positive;
               Copies : Copy_Count := 1)
               return Natural;
            --  How many of the computers find it in their tables

            ----------
            -- Sees --
            ----------

            function Sees
              (Health : Real;
               Steps  : Positive;
               Copies : Copy_Count := 1)
               return Natural
            is
               World : constant Flock.Worlds.World_Type :=
                         Flown
                           (Lookouts, Steps => Steps, Computer => Health,
                            Copies => Copies);
            begin
               return
                 [for Weapon of World.Orders (World.Boid (1)).Weapons
                    when Weapon.Target = 3 => 1]'Reduce ("+", 0);
            end Sees;
         begin
            Check ("computers: damaged ones have dead lines, that stay dead",
                   Sees (1.0, 3) = 8
                   and then Sees (0.5, 3) in 1 .. 7
                   and then Sees (0.2, 3) < Sees (0.5, 3)
                   and then (for all Steps in 4 .. 12 =>
                               Sees (0.5, Steps) = Sees (0.5, 3)));
            Check ("computers: more copies of the tables lose fewer lines",
                   Sees (0.2, 3, Copies => 8) > Sees (0.2, 3)
                   and then (for all Copies in Copy_Count =>
                               Sees (0.5, 3, Copies) >= Sees (0.5, 3)
                               and then Sees (1.0, 3, Copies) = 8)
                   and then Sees (0.5, 3, Copies => 8) = 8);
         end;

         declare
            use Flock.Worlds;
            Tired : constant Program_Type :=
                      Code ([8#012737#, 4, Order, 8#012700#, 5,
                             8#013701#, 8#100000#,
                             8#023701#, 8#100000#, 8#001775#, 8#077006#, 0]);
            --  mov #4, @#160000, wait until the time in the table has
            --  changed 5 times, and halt

            function Target (Steps : Positive) return Boid_Id'Base
            is (Ordered ([Tired], Steps => Steps).Target);

            function Spare (Steps : Positive) return Boid_Id'Base
            is (Ordered ([Tired, Attack_3], Steps => Steps).Target);

            function State
              (Programs : Program_List;
               Broken   : Natural := 0;
               Steps    : Natural := 20)
               return Computer_State_Array
            is (Flown (Programs, Broken, Steps).Computer_States (1));
         begin
            Check ("computers: they run, stop or are broken",
                   State ([Attack_4, Attack_3], Broken => 2) = [Runs, Broken]
                   and then State ([Tired], Steps => 3) = [Runs]
                   and then State ([Tired]) = [Stopped]
                   and then Flown ([Tired]).Computer_States (2) = [Runs]);
            Check ("computers: when a program fails its last orders stand",
                   (for all Steps in 1 .. 30 => Target (Steps) = 4));
            Check ("computers: but another computer comes first then",
                   Spare (1) = 4 and then Spare (20) = 3);
            Check ("computers: after 3 seconds the program starts again",
                   State ([Tired], Steps => 28) = [Stopped]
                   and then (for some Steps in 33 .. 42 =>
                               State ([Tired], Steps => Steps) = [Runs]
                               and then Spare (Steps) = 4)
                   and then State ([Tired], Steps => 55) = [Stopped]);
         end;

         declare
            Contact : constant Word := 8#102000#;
            Look    : constant Program_Type :=
                        Code ([8#013737#, Contact + 8#10#, 8#160040#,
                               8#013737#, Contact + 8#12#, 8#160042#,
                               8#012737#, 8#037600#, 8#160056#,
                               8#000766#]);
            --  Steer in the direction in which the closest contact is ahead,
            --  within a second, again and again

            type Count_Array is array (1 .. 4) of Natural;

            Places  : constant array (Count_Array'Range) of Real :=
                        [40.0, 39.0, 80.0, 79.0];

            function Seen_At (Sensors : Real) return Count_Array;
            --  In how many of 100 steps the closest contact was the friend,
            --  40 m ahead, where that was a second ago, the next ship, and
            --  where that was

            -------------
            -- Seen_At --
            -------------

            function Seen_At (Sensors : Real) return Count_Array is
               World : Flock.Worlds.World_Type :=
                         Flown ([Look], Steps => 0, Sensors => Sensors);
            begin
               return Result : Count_Array := [others => 0] do
                  for Step in 1 .. 100 loop
                     World.Step ([1 .. 4 => Zero], 0.1);
                     declare
                        X : constant Real :=
                              World.Orders (World.Boid (1)).Velocity.X;
                     begin
                        for I in Result'Range loop
                           if Close (X, Places (I), 0.01) then
                              Result (I) := @ + 1;
                           end if;
                        end loop;
                     end;
                  end loop;
               end return;
            end Seen_At;

            Well : constant Count_Array := Seen_At (1.0);
            Hurt : constant Count_Array := Seen_At (0.4);
         begin
            Check ("computers: sensors that work show where ships are",
                   Well = [100, 0, 0, 0]);
            Check ("computers: damaged ones miss some, or are late",
                   Hurt (1) in 20 .. 70
                   and then Hurt (2) >= 10
                   and then Hurt (3) + Hurt (4) >= 10);
         end;
      end;

      declare
         Closest : constant Modular_Build :=
                     With_Program (Scout.Computers (1).Program);
         Ordered : Flock.Worlds.World_Type := Fight (Closest, Closest);
         Free    : Flock.Worlds.World_Type := Fight (Pilot, Pilot);
         Copy    : Flock.Worlds.World_Type;
      begin
         Go_On (Ordered, 150);
         Copy := Ordered;
         Go_On (Ordered, 250);
         Go_On (Free, 400);
         declare
            Fast     : constant := 200.0;
            Hand     : Flock.Worlds.World_Type :=
                         Fight
                           (With_Program (Scout.Computers (1).Program, Fast),
                            Pilot);
            Compiled : Flock.Worlds.World_Type :=
                         Fight
                           (With_Program
                              (Program_File ("closest_ada.bin"), Fast),
                            Pilot);
         begin
            Go_On (Hand, 400);
            Go_On (Compiled, 400);
            Check ("computers: closest_ada.adb fights as closest.s does",
                   Compiled.Boids = Hand.Boids
                   and then Compiled.Destroyed.Last_Index > 2);
         end;
         Check ("computers: closest.s fights as a pilot does",
                Ordered.Boids = Free.Boids
                and then Ordered.Destroyed.Last_Index > 2);
         Go_On (Copy, 250);
         Check ("computers: a copy of a world has its own",
                Copy.Boids = Ordered.Boids);
      end;

      declare
         function Attacked (Ordered : Word) return Boid_Id'Base;
         --  What boid 1 attacks when its computer orders this. Boid 2 is on
         --  its side, 3 is an enemy ahead, 4 is one further ahead, and 5 is
         --  one out of sight.

         --------------
         -- Attacked --
         --------------

         function Attacked (Ordered : Word) return Boid_Id'Base is
            World : Flock.Worlds.World_Type :=
                      Empty_World;
            Fleet : constant Modular_Build :=
                      With_Program
                        (Code ([8#012737#, Ordered, Order, Stay]));
            --  mov #ordered, @#160000
         begin
            for I in Boid_Id range 1 .. 5 loop
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id       => I,
                     Team     => (if I <= 2 then 1 else 2),
                     Position =>
                       (case I is
                           when 1      => Zero,
                           when 2      => (40.0, 30.0, 0.0),
                           when 3      => (60.0, 0.0, 0.0),
                           when 4      => (120.0, 30.0, 0.0),
                           when others => (900.0, 0.0, 0.0)),
                     Velocity => (1.0, 0.0, 0.0),
                     others   => <>));
            end loop;
            World.Set_Ship (1, Fleet, Flock.Boids.Newtonian);
            World.Set_Ship (2, Pilot, Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            World.Step ([1 .. 5 => Zero], 0.1);
            return World.Boid (1).Target;
         end Attacked;

      begin
         Check ("computers: a pilot attacks what they order",
                Attacked (0) = 3
                and then Attacked (4) = 4
                and then Attacked (3) = 3);
         Check ("computers: but not a friend, a stranger, or one too far away",
                Attacked (2) = 3
                and then Attacked (77) = 3
                and then Attacked (5) = 3);
      end;

      declare
         Holds   : Flock.Worlds.World_Type :=
                     Fight (With_Order (8#160002#, 2), Pilot);
         Hurries : Flock.Worlds.World_Type :=
                     Fight (With_Order (8#160002#, 1), Pilot);
         Free    : Flock.Worlds.World_Type := Fight (Pilot, Pilot);

         function Left (World : Flock.Worlds.World_Type) return Natural
         is ([for Boid of World.Boids =>
                (if Boid.Team = 1 then Boid.Missiles else 0)]
             'Reduce ("+", 0));

      begin
         Go_On (Holds, 135);
         Go_On (Hurries, 135);
         Go_On (Free, 135);
         Check ("computers: a program can keep its missiles",
                Left (Holds)
                = 3 * [for Boid of Holds.Boids =>
                         (if Boid.Team = 1 then 1 else 0)]'Reduce ("+", 0));
         Check ("computers: or launch them sooner",
                Left (Hurries) < Left (Free));
      end;

      declare
         World : Flock.Worlds.World_Type :=
                   Fight (With_Order (8#160012#, 1), Pilot);
         Brave : Flock.Worlds.World_Type :=
                   Fight (With_Order (8#160012#, 2), Pilot);
         Far   : Flock.Worlds.World_Type :=
                   Fight (With_Order (8#160006#, 16#42C8#), Pilot);
      begin
         for Team in Team_Id range 1 .. 2 loop
            Brave.Set_Fighters
              (Team, (Retreat_At | Return_At => 2.0, others => <>));
         end loop;
         Go_On (World, 2);
         Go_On (Brave, 2);
         Go_On (Far, 2);
         Check ("computers: ships retreat when they say so",
                (for all Boid of World.Boids =>
                   Boid.Retreating = (Boid.Team = 1)));
         Check ("computers: and do not when they say not to",
                (for all Boid of Brave.Boids =>
                   Boid.Retreating = (Boid.Team = 2)));
         Check ("computers: they choose the distance",
                (for all Boid of Far.Boids =>
                   Far.Fights_At (Boid)
                   = (if Boid.Team = 1 then 100.0 else 0.0)));
      end;

      declare
         --  A ship that turns, with an order from before that
         World : Flock.Worlds.World_Type := Empty_World;
         First : Vector_3;
      begin
         World.Add_Boid
           (Flock.Boids.Boid_Type'
              (Id => 1, Team => 1, Position => Zero,
               Velocity => (1.0, 0.0, 0.0), others => <>));
         World.Set_Ship
           (1,
            With_Program
              (Code ([8#012737#, 16#4120#, 8#160046#,
                      8#012737#, 16#4000#, 8#160056#, Stay])),
            Flock.Boids.Newtonian);
         --  10 m/s up
         World.Set_Fighters (1);
         World.Step ([1 => Zero], 0.1);
         First := World.Orders (World.Boid (1)).Velocity;
         declare
            Up : constant Vector_3 := World.Boid (1).Attitude.Up;
         begin
            Check ("computers: a ship steers in its own directions",
                   World.Is_Steered (World.Boid (1))
                   and then Norm (First - Up * 10.0) < 1.0E-6);
            for Step in 1 .. 100 loop
               World.Step
                 ([1 => Flock.Behaviours.Steering.Steering_Behaviour'
                     (null record).Force (World.Boid (1), Zero, World)],
                  0.1);
            end loop;
            Check ("computers: an order does not turn with the ship",
                   Dot (World.Boid (1).Attitude.Up, Up) < 0.9
                   and then World.Orders (World.Boid (1)).Velocity = First
                   and then Norm (World.Boid (1).Velocity - First) < 1.0);
         end;
      end;

      declare
         World  : Flock.Worlds.World_Type :=
                    Fight (With_Program (Program_File ("attack.bin"), 200.0),
                           Pilot);
         Attack : constant Flock.Behaviours.Attacking.Attacking_Behaviour :=
                    (Share => 0.86, Patrol_Speed => 10.0, Stand_Off => 60.0,
                     Break_Off => 40.0, Response_Time => 1.0,
                     Steady_Time => 3.0, others => <>);
         Count  : Natural := 0;
         Worst  : Real := 0.0;
         --  The largest difference in acceleration, in m/s^2
      begin
         for Step in 1 .. 300 loop
            Go_On (World, 1);
            for Boid of World.Boids loop
               --  Damaged sensors do not mislead a pilot
               if World.Is_Steered (Boid)
                 and then
                   (for all I in Scout.Parts'Range =>
                      (if Scout.Parts (I).Kind = Sensors
                       then World.Part_Conditions (Boid.Id) (I) = 1.0))
               then
                  Count := @ + 1;
                  Worst := Real'Max
                    (@,
                     Norm (Attack.Force (Boid, Zero, World)
                           - Flock.Behaviours.Steering.Steering_Behaviour'
                               (null record).Force (Boid, Zero, World))
                     / Boid.Mass);
               end if;
            end loop;
         end loop;
         Check ("computers: attack.s steers as a pilot does",
                Count > 300 and then Worst < 1.0E-3);
         Check ("computers: and does not fail",
                World.Computer_Failures.Is_Empty);
      end;

      declare
         function Turned
           (Address  : Word;
            Hold     : Word := 0;
            Force    : Vector_3 := Zero)
            return Flock.Ships.Attitude_Type;
         --  How a ship that flew along X ends up, if it is ordered to point
         --  something to its right, while it wants to accelerate

         ------------
         -- Turned --
         ------------

         function Turned
           (Address  : Word;
            Hold     : Word := 0;
            Force    : Vector_3 := Zero)
            return Flock.Ships.Attitude_Type
         is
            World : Flock.Worlds.World_Type := Empty_World;
         begin
            World.Add_Boid
              (Flock.Boids.Boid_Type'
                 (Id => 1, Team => 1, Position => Zero,
                  Velocity => (1.0, 0.0, 0.0), others => <>));
            World.Set_Ship
              (1,
               With_Program
                 (Code ([8#012737#, 16#3F80#, Address,
                         8#012737#, Hold, 8#160110#, Stay])),
               Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            for Step in 1 .. 100 loop
               World.Step ([1 => Force], 0.1);
            end loop;
            return World.Boid (1).Attitude;
         end Turned;

         Forward : constant Vector_3 := (1.0, 0.0, 0.0);
         Start   : constant Flock.Ships.Attitude_Type :=
                     Flock.Ships.Level (Forward);
         Beside  : constant Vector_3 := Flock.Ships.Right (Start);
         Push    : constant Vector_3 := Start.Up * 1.0E6;
      begin
         Check ("computers: a ship points its bow where they say",
                Dot (Turned (8#160072#).Forward, Beside) > 0.99);
         Check ("computers: but steers first",
                Dot (Turned (8#160072#, Force => Push).Forward, Start.Up)
                > 0.99);
         Check ("computers: unless it has to hold it",
                Dot (Turned (8#160072#, 1, Push).Forward, Beside) > 0.99);
         Check ("computers: a ship rolls as they say",
                Dot (Turned (8#160106#).Up, Beside) > 0.99
                and then Dot (Turned (8#160106#).Forward, Forward) > 0.99);
      end;

      declare
         --  What wall.s and best-side.s do in one step

         Large  : constant Contact_Report :=
                    (Id => 5, Gap => 100.0, Position => (60.0, 80.0, 60.0),
                     Is_Enemy => True, Is_Large => True, others => <>);
         Calm   : constant Ship_Report :=
                    (Ship with delta
                       Velocity => Zero, Walls => [1.0, 1.0]);

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Contacts : Contact_Report_Array := [Large];
            Missiles : Missile_Report_Array := [])
            return Orders_Type;

         function Is_Along (Left, Right : Vector_3) return Boolean
         is (Dot (Normalise (Left), Normalise (Right)) > 1.0 - 1.0E-6);

         function Wave (Gap : Real) return Missile_Report_Array
         is ([1 .. 9 => (Id => 1, Gap => Gap, Position => (0.0, 50.0, 50.0),
                         Velocity => (0.0, -60.0, -80.0))]);
         --  At 100 m/s, from above and to the right

         -----------
         -- Flown --
         -----------

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Contacts : Contact_Report_Array := [Large];
            Missiles : Missile_Report_Array := [])
            return Orders_Type
         is
            Computer : Computer_Type :=
                         Create (Program_File (Program & ".bin"));
         begin
            Show (Computer,
                  Situation (Contacts, Missiles => Missiles, Now => Ship));
            Run (Computer, 20.0);
            pragma Assert (Failure (Computer) = "");
            return Orders (Computer);
         end Flown;

         Plain  : constant Orders_Type := Flown ("wall");
         Hidden : constant Orders_Type :=
                    Flown ("wall", Missiles => Wave (140.0));
         Early  : constant Orders_Type :=
                    Flown ("wall", Missiles => Wave (500.0));
         Under  : constant Orders_Type :=
                    Flown
                      ("wall",
                       Contacts =>
                         [(Large with delta
                             Position => (0.0, 0.0, 90.0),
                             Is_Dangerous => True)]);
         Down   : constant Orders_Type :=
                    Flown ("wall", (Calm with delta Walls => [1.0, 0.0]));
         Scout  : constant Orders_Type := Flown ("best-side");
      begin
         Check ("computers: wall.s turns a side to the enemy",
                Plain.Target = 5
                and then abs Dot (Normalise (Plain.Bow),
                                  Normalise (Large.Position)) < 1.0E-6
                and then Plain.Bow.X > 0.5
                and then not Plain.Holds_Bow);
         Check ("computers: and shows it a wall",
                Is_Along (Plain.Roof, (0.0, 60.0, -80.0))
                and then Is_Along (Down.Roof, (0.0, -60.0, 80.0)));
         Check ("computers: and a side to a wave, whatever else it does",
                Early.Holds_Bow
                and then Is_Along (Early.Bow, (1.0, 0.0, 0.0))
                and then Is_Along (Early.Roof, Plain.Roof));
         Check ("computers: and rolls a band to it",
                Hidden.Holds_Bow
                and then Is_Along (Hidden.Roof, (0.0, 1.0, 1.0)));
         Check ("computers: and to a lance",
                Is_Along (Under.Roof, (0.0, 0.0, 1.0)));
         Check ("computers: with no enemy it leaves this to the pilot",
                Flown ("wall", Contacts => []).Bow = Zero
                and then Flown ("wall", Contacts => []).Roof = Zero
                and then Flown ("best-side", Contacts => []).Roof = Zero);
         Check ("computers: far away it leaves the bow to the pilot",
                Flown ("wall",
                       Contacts => [(Large with delta Gap => 370.0)]).Bow
                = Zero);
         Check ("computers: best-side.s shows the tougher end",
                Is_Along (Scout.Bow, Large.Position)
                and then Is_Along
                  (Flown ("best-side",
                          (Calm with delta
                             Toughness => [100.0, 200.0])).Bow,
                   -Large.Position)
                and then Flown ("best-side",
                                (Calm with delta
                                   Toughness => [105.0, 100.0])).Bow = Zero);
         Check ("computers: and rolls so that both turrets can fire",
                abs Dot (Scout.Roof, (0.0, 80.0, 60.0)) < 1.0E-3);
      end;

      declare
         --  What volley.s and line.s do in one step, for ship 1 or 3 of a
         --  team that also has ship 2

         Calm   : constant Ship_Report :=
                    (Ship with delta
                       Time      => 10.0,
                       Id        => 1,
                       Retreats  => False,
                       Velocity  => Zero,
                       Position  => Zero,
                       Forward   => (1.0, 0.0, 0.0),
                       Up        => (0.0, 1.0, 0.0),
                       Top_Speed => 6.0,
                       Fights_At => 0.0);
         Last   : constant Ship_Report := (Calm with delta Id => 3);
         Mate   : constant Contact_Report :=
                    (Id => 2, Gap => 0.0, Position => (0.0, 0.0, 64.0),
                     Is_Large => True, others => <>);
         Ahead  : constant Contact_Report :=
                    (Id => 5, Gap => 100.0, Position => (240.0, 0.0, 0.0),
                     Is_Enemy => True, Is_Large => True, others => <>);
         Beside : constant Contact_Report :=
                    (Ahead with delta
                       Id => 7, Position => (240.0, 0.0, 64.0));
         Tubes  : constant Part_Report_Array :=
                    [(Kind => 1, Health => 1.0, others => <>),
                     (Kind => 14, Health => 1.0, others => <>)];
         Low    : constant Contact_Report :=
                    (Ahead with delta Id => 4, Position => (0.0, 0.0, -230.0));

         type Result_Type is
            record
               Orders  : Orders_Type;
               Message : Message_Type;
            end record;

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Letters  : Letter_Array := [];
            Contacts : Contact_Report_Array := [Mate, Low, Ahead, Beside])
            return Result_Type;

         function Volley_At (Arrival : Word_Type) return Letter_Array
         is ([(Sender  => 2,
               Channel => 2,
               Message => [5, 2, 0, 0, 0, Arrival, 0])]);
         --  Attack ship 5, and arrive then. This is the high word of a
         --  float.

         Fifteen   : constant := 16#4170#;
         Eighteen  : constant := 16#4190#;
         Eight     : constant := 16#4100#;
         Twenty    : constant := 16#41A0#;
         --  Our missiles need 8 seconds, and it is 10 seconds now

         In_Line   : constant Letter_Array :=
                       [(Sender  => 2,
                         Channel => 1,
                         Message =>
                           [0, 0, 16#4280#, 16#4380#, 0, 16#4200#, 1])];
         --  It is 64 to the right, and sees an enemy 256 ahead of the middle

         -----------
         -- Flown --
         -----------

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Letters  : Letter_Array := [];
            Contacts : Contact_Report_Array := [Mate, Low, Ahead, Beside])
            return Result_Type
         is
            Computer : Computer_Type :=
                         Create (Program_File (Program & ".bin"));
         begin
            Show (Computer,
                  Situation
                    (Contacts, Now => Ship, Letters => Letters, Rack => Tubes,
                     Teammates =>
                       (if (for some Contact of Contacts => Contact.Id = 2)
                        then [(Contact => 1, others => <>)] else [])));
            Run (Computer, 20.0);
            pragma Assert (Failure (Computer) = "");
            return (Orders (Computer), Message (Computer));
         end Flown;

         Leads  : constant Result_Type := Flown ("volley");
         Waits  : constant Result_Type :=
                    Flown ("volley", Last, Volley_At (Twenty));
         Placed : constant Result_Type :=
                    Flown
                      ("line", Letters => In_Line,
                       Contacts =>
                         [(Ahead with delta Position => (240.0, 0.0, 32.0))]);
      begin
         Check ("computers: volley.s leads if its number is the lowest",
                Leads.Orders.Target = 5
                and then Leads.Message (1) = 5
                and then Flown ("volley", Last).Orders.Target = 5);
         Check ("computers: and attacks what is nearest to the whole line",
                Flown ("volley", Contacts => [Low, Ahead]).Orders.Target = 4);
         Check ("computers: or else what the leader does",
                Flown ("volley", Last,
                       [(2, 2, [7, 1, 0, 0, 0, 0, 0])]).Orders.Target = 7);
         Check ("computers: unless it cannot see that",
                Flown ("volley", Last,
                       [(2, 2, [9, 1, 0, 0, 0, 0, 0])]).Orders.Target = 0);
         Check ("computers: it launches so that its missiles arrive in time",
                Waits.Orders.Launch = No
                and then Waits.Message (2) = 2
                and then Flown ("volley", Last,
                                Volley_At (Eighteen)).Orders.Launch = Yes);
         Check ("computers: and not when it is too late for that",
                Flown ("volley", Last,
                       Volley_At (Eight)).Orders.Launch = No
                and then Flown ("volley", Last,
                                Volley_At (Fifteen)).Orders.Launch = Yes);

         Check ("computers: line.s goes to its place, and to the enemy",
                Placed.Orders.Steer_In > 0.0
                and then Norm (Placed.Orders.Velocity - (6.0, 0.0, -0.48))
                         < 0.01);
         Check ("computers: and points along the line",
                Norm (Placed.Orders.Bow - (0.0, 0.0, -1.0)) < 0.01);
         Check ("computers: it knows the enemy from the others",
                Flown ("line", Letters => In_Line,
                       Contacts => []).Orders.Velocity.X > 5.9);
         Check ("computers: and tells them where it sees one",
                Placed.Message = [0, 0, 0, 16#4370#, 0, 16#4200#, 1]);
         Check ("computers: a lone ship leaves this to the pilot",
                Flown ("line").Orders.Steer_In = 0.0
                and then Flown ("line").Orders.Bow = Zero);
      end;

      declare
         --  What trader.s and escort.s do in one step

         Calm    : constant Ship_Report :=
                     (Ship with delta
                        Retreats => False,
                        Velocity => (0.0, 2.0, 0.0),
                        Goal     => (0.0, 0.0, 700.0),
                        Protected_Middle => (0.0, 0.0, 120.0));
         Trader  : constant Contact_Report :=
                     (Id => 6, Position => (0.0, 0.0, 90.0),
                      Is_Protected => True, others => <>);
         Close   : constant Contact_Report :=
                     (Id => 5, Position => (0.0, 0.0, -80.0),
                      Is_Enemy => True, others => <>);
         Danger  : constant Contact_Report :=
                     (Close with delta Id => 7, Position => (0.0, 0.0, 100.0));
         Chaser  : constant Missile_Report :=
                     (Id => 1, Gap => 47.0, Position => (50.0, 0.0, 0.0),
                      others => <>);

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Contacts : Contact_Report_Array := [];
            Missiles : Missile_Report_Array := [])
            return Orders_Type;

         function Is_Near (Left, Right : Vector_3) return Boolean
         is (Norm (Left - Right) < 1.0E-3);

         -----------
         -- Flown --
         -----------

         function Flown
           (Program  : String;
            Ship     : Ship_Report := Calm;
            Contacts : Contact_Report_Array := [];
            Missiles : Missile_Report_Array := [])
            return Orders_Type
         is
            Computer : Computer_Type :=
                         Create (Program_File (Program & ".bin"));
         begin
            Show (Computer,
                  Situation (Contacts, Missiles, Now => Ship, Guns => []));
            Run (Computer, 20.0);
            pragma Assert (Failure (Computer) = "");
            return Orders (Computer);
         end Flown;

      begin
         Check ("computers: trader.s goes where it should",
                Is_Near (Flown ("trader").Velocity, (0.0, 0.0, 8.0))
                and then Flown ("trader").Steer_In = 5.0);
         Check ("computers: and slows down there",
                Is_Near
                  (Flown ("trader",
                          (Calm with delta
                             Goal => (0.0, 0.0, 10.0))).Velocity,
                   (0.0, 0.0, 4.0)));
         Check ("computers: it dodges a missile first",
                Is_Near
                  (Flown ("trader", Missiles => [Chaser]).Velocity,
                   (-0.94 * 4.0, 2.0, 0.0)));
         Check ("computers: and leaves it to the pilot if it can go nowhere",
                Flown ("trader",
                       (Calm with delta Has_Goal => False)).Steer_In = 0.0);
         Check ("computers: escort.s attacks who threatens the others",
                Flown ("escort",
                       Contacts => [Close, Trader, Danger]).Target = 7);
         Check ("computers: or the closest, if there are no others",
                Flown ("escort", (Calm with delta Protects => 0),
                       [Close, Danger]).Target = 5);
         Check ("computers: but nobody who is no danger to them",
                Flown ("escort", Contacts => [Close, Trader]).Target = 0);
         Check ("computers: then it stays with them",
                Is_Near
                  (Flown ("escort", Contacts => [Close, Trader]).Velocity,
                   (1.0, 2.0, 15.0))
                and then Is_Near
                  (Flown ("escort",
                          (Calm with delta
                             Protected_Middle =>
                               (0.0, 0.0, 20.0))).Velocity,
                   (1.0, 2.0, 0.0)));
      end;

      declare
         --  A trader does what the program says, and not what its pilot would

         World : Flock.Worlds.World_Type := Flock.Scenarios.Convoy ([1, 1], 1);
         Teams : Flock.Behaviours.Team_Behaviours;

         function Flight
           (Unused_Team : Team_Id)
            return Flock.Boids.Flight_Model
         is (Flock.Boids.Newtonian);

         function Chosen_Ship
           (Unused_Team : Team_Id)
            return Flock.Builds.Build_Interface'Class
         is (With_Program
               (Code ([8#012737#, 16#C120#, 8#160042#,
                       8#012737#, 16#4000#, 8#160056#, Stay])));
         --  Fly backwards at 10 m/s, from where the ship is pointing at first
      begin
         Teams.Set_Team
           (1, Flock.Scenarios.Convoy_Behaviours (Flocking => False));
         World.Set_Fighters (1, Flock.Scenarios.Convoy_Habits (1));
         Flock.Scenarios.Set_All_Ships
           (World, Flight'Access, Chosen_Ship'Access);
         declare
            Way : constant Vector_3 := World.Boid (1).Attitude.Forward;
         begin
            for Step in 1 .. 150 loop
               Flock.Simulation.Step (World, Teams, 0.1);
            end loop;
            Check ("computers: a program can steer a trader",
                   Dot (World.Boid (1).Velocity, Way) < -9.0);
         end;
      end;

      declare
         --  What gunner.s does in one step

         Gun     : constant Weapon_Report :=
                     (Reach => 150.0, Turret => True, others => <>);
         Against : constant Weapon_Report :=
                     (Gun with delta Point_Defence => True);

         function Flown
           (Gap       : Real;
            Has_Bands : Boolean := False;
            Has_ECM   : Boolean := True;
            Guns      : Weapon_Report_Array := [Gun, Gun])
            return Orders_Type;
         --  With a missile this close, or none for zero. The ship attacks
         --  number 9.

         -----------
         -- Flown --
         -----------

         function Flown
           (Gap       : Real;
            Has_Bands : Boolean := False;
            Has_ECM   : Boolean := True;
            Guns      : Weapon_Report_Array := [Gun, Gun])
            return Orders_Type
         is
            Computer : Computer_Type :=
                         Create (Program_File ("gunner.bin"));
         begin
            Show (Computer,
                  Situation
                    ([],
                     Missiles =>
                       (if Gap = 0.0 then []
                        else [(Id => 1, Gap => Gap, others => <>)]),
                     Now      =>
                       (Ship with delta
                          Has_Bands => Has_Bands, Has_ECM => Has_ECM),
                     Guns     => Guns));
            Run (Computer, 2.0);
            pragma Assert (Failure (Computer) = "");
            return Orders (Computer);
         end Flown;

      begin
         Check ("computers: gunner.s uses ECM at the last moment",
                Flown (0.0).ECM = No
                and then Flown (11.0).ECM = No
                and then Flown (9.0).ECM = Yes
                and then Flown (9.0, Has_ECM => False).ECM = No);
         Check ("computers: and sooner on a ship with bands",
                Flown (39.0, Has_Bands => True).ECM = Yes
                and then Flown (41.0, Has_Bands => True).ECM = No);
         Check ("computers: its guns all fire at one target",
                (for all I in Flock.Ships.Weapon_Index =>
                   Flown (0.0).Weapons (I)
                   = (Holds_Fire => False,
                      Target     => (if Natural (I) <= 2 then 9 else 0))));
         Check ("computers: unless they have to stop a missile",
                Flown (90.0).Weapons = Flown (0.0, Guns => []).Weapons
                and then Flown (90.0, Guns => [Gun, Against]).Weapons
                         = Flown (0.0).Weapons);
      end;

      Check ("computers: a design with ECM",
             Message
               ("speed 20" & LF & "program closest.bin" & LF
                & "ecm" & LF & "mass 1" & LF & "size 1 1 1" & LF
                & "strength 1" & LF & "energy 100" & LF & "recharge 2")
             = "no mistake in test_boat"
             and then Message
               ("speed 20" & LF & "program closest.bin" & LF
                & "ecm" & LF & "mass 1" & LF & "size 1 1 1" & LF
                & "strength 1" & LF & "recharge 2")
             = Folder & "boat:12: ecm has no energy");

      declare
         Jammer : constant Part_Type :=
                    (Kind => ECM, Mass => 1.0, Extent => (0.1, 0.1, 0.1),
                     Store | Energy => 120.0, Charging => 2.0, others => <>);
         Broken : constant Part_Type := (Jammer with delta Worn => 10.0);

         function With_ECM
           (Program : Program_Type;
            Part    : Part_Type := Jammer)
            return Modular_Build
         is (Create
               (Flock.Ships.Kind_Scout, With_Program (Program).Parts & Part));

         function Flown
           (Ship  : Modular_Build;
            Uses  : Boolean := True;
            Steps : Positive := 5)
            return Flock.Worlds.World_Type;
         --  A ship on its own, without any missiles. Its team Uses ECM.

         -----------
         -- Flown --
         -----------

         function Flown
           (Ship  : Modular_Build;
            Uses  : Boolean := True;
            Steps : Positive := 5)
            return Flock.Worlds.World_Type
         is
         begin
            return World : Flock.Worlds.World_Type := Empty_World do
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id => 1, Team => 1, Position => Zero,
                     Velocity => (1.0, 0.0, 0.0), others => <>));
               World.Set_Ship (1, Ship, Flock.Boids.Newtonian);
               World.Set_Fighters (1, (ECM => Uses, others => <>));
               for Step in 1 .. Steps loop
                  World.Step ([1 => Zero], 0.1);
               end loop;
            end return;
         end Flown;

         function Left (World : Flock.Worlds.World_Type) return Real
         is (World.Build (1).Energy);

         Now    : constant Program_Type :=
                    With_Order (8#160112#, 1).Computers (1).Program;
         Jams   : constant Modular_Build := With_ECM (Now);
      begin
         Check ("computers: ECM is used when they say so",
                Left (Flown (Jams)) in 70.0 .. 72.0
                and then Left (Flown (Jams, Steps => 30)) in 20.0 .. 27.0
                and then Left (Flown (With_ECM (Code ([Stay])))) = 120.0);
         Check ("computers: but never without the energy",
                Left (Flown (Jams, Steps => 100)) >= 0.0
                and then Left (Flown (Jams, Steps => 100)) < 50.0);
         Check ("computers: nor if the team has none, or it is broken",
                Left (Flown (Jams, Uses => False)) = 120.0
                and then Flown (With_ECM (Now, Broken)).Boid (1).ECM_In
                         = 0.0);

         declare
            use Flock.Worlds;
            use type Flock.Builds.Jamming_Type;

            function Jammer_With
              (Jams    : Flock.Builds.Jamming_Type;
               Store   : Real := 1.0E6;
               Program : Program_Type := Code ([Stay]))
               return Modular_Build;
            --  A scout without guns that work, and with this much energy for
            --  its ECM. The pilot uses it, unless the Program does.

            function Attack
              (Target   : Modular_Build;
               Distance : Real := 200.0;
               Id       : Boid_Id := 2)
               return Missile_Counts_Type;
            --  A Cobra launches missiles at this ship

            function Attack_Past
              (Friend : Modular_Build)
               return Missile_Counts_Type;
            --  A Cobra launches missiles at another. Friend is next to the
            --  line between them, in another team on the side of the first.

            function Share_Jammed
              (Jams : Flock.Builds.Jamming_Type)
               return Real;
            --  Of many missiles, for ECM that is used once. They are about
            --  as far away as a pilot can notice them, or 100 m.

            ------------
            -- Attack --
            ------------

            function Attack
              (Target   : Modular_Build;
               Distance : Real := 200.0;
               Id       : Boid_Id := 2)
               return Missile_Counts_Type
            is
               World : World_Type := Empty_World;
            begin
               World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
               World.Add_Boid
                 (New_Boid (Id, (Distance, 0.0, 0.0), (1.0, 0.0, 0.0), 2));
               World.Set_Ship (1, Flock.Builds.Elite.Cobra_Mark_III);
               World.Set_Ship (2, Target);
               World.Set_Fighters (1, (Missiles => Fire_Early, others => <>));
               World.Set_Fighters (2, (ECM => True, others => <>));
               for Step in 1 .. 85 loop
                  World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               end loop;
               return World.Missile_Counts;
            end Attack;

            -----------------
            -- Attack_Past --
            -----------------

            function Attack_Past
              (Friend : Modular_Build)
               return Missile_Counts_Type
            is
               World : World_Type := Empty_World;
            begin
               World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
               World.Add_Boid
                 (New_Boid (2, (200.0, 0.0, 0.0), (1.0, 0.0, 0.0), 2));
               World.Add_Boid
                 (New_Boid (3, (100.0, 60.0, 0.0), (1.0, 0.0, 0.0), 3));
               World.Set_Ship (1, Flock.Builds.Elite.Cobra_Mark_III);
               World.Set_Ship (2, Flock.Builds.Elite.Cobra_Mark_III);
               World.Set_Ship (3, Friend);
               World.Set_Fighters
                 (1, (Missiles => Fire_Early, Side => 1, others => <>));
               World.Set_Fighters (2, (Side => 2, others => <>));
               World.Set_Fighters
                 (3, (ECM => True, Side => 1, others => <>));
               for Step in 1 .. 110 loop
                  World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               end loop;
               return World.Missile_Counts;
            end Attack_Past;

            -----------------
            -- Jammer_With --
            -----------------

            function Jammer_With
              (Jams    : Flock.Builds.Jamming_Type;
               Store   : Real := 1.0E6;
               Program : Program_Type := Code ([Stay]))
               return Modular_Build
            is
               Parts : Part_Array :=
                         With_ECM
                           (Program,
                            (Jammer with delta Store | Energy => Store,
                                               Charging       => 0.0,
                                               Jams           => Jams)).Parts;
            begin
               for Part of Parts loop
                  if Part.Kind = Weapon then
                     Part.Worn := Part.Strength;
                  end if;
               end loop;
               return Create (Flock.Ships.Kind_Scout, Parts);
            end Jammer_With;

            ------------------
            -- Share_Jammed --
            ------------------

            function Share_Jammed
              (Jams : Flock.Builds.Jamming_Type)
               return Real
            is
               Ship     : constant Modular_Build := Jammer_With (Jams, 60.0);
               Launched : Natural := 0;
               Jammed   : Natural := 0;
            begin
               for I in 1 .. 200 loop
                  declare
                     Counts : constant Missile_Counts_Type :=
                                Attack (Ship, 180.0 + Real (I) / 5.0,
                                        Id => Boid_Id (I + 1));
                  begin
                     Launched := @ + Natural'Min (Counts.Launched, 1);
                     Jammed := @ + Counts.Jammed;
                  end;
               end loop;
               return (if Launched < 200 then -1.0
                       else Real (Jammed) / Real (Launched));
            end Share_Jammed;

            All_Of_Them : constant Flock.Builds.Jamming_Type :=
                            (1.0, 1.0, Spares_Friends => False);
            Of_Enemies  : constant Flock.Builds.Jamming_Type :=
                            (1.0, 1.0, Spares_Friends => True);
            None        : constant Flock.Builds.Jamming_Type :=
                            (0.0, 0.0, Spares_Friends => True);
         begin
            Check ("missiles: ECM that always works stops all of them",
                   Attack (Jammer_With (Of_Enemies)).Jammed > 0
                   and then Attack (Jammer_With (Of_Enemies)).Hit = 0);
            Check ("missiles: ECM that never works stops none",
                   Attack (Jammer_With (None)).Jammed = 0
                   and then Attack (Jammer_With (None)).Hit > 0);
            Check ("missiles: ECM can spare those of another team on its side",
                   Attack_Past (Jammer_With (Of_Enemies, Program => Now))
                   .Jammed = 0
                   and then Attack_Past
                              (Jammer_With (Of_Enemies, Program => Now))
                            .Shot_Down > 0);
            --  The target does that
            Check ("missiles: or destroy them too",
                   Attack_Past (Jammer_With (All_Of_Them, Program => Now))
                   .Jammed > 0
                   and then Attack_Past
                              (Jammer_With (All_Of_Them, Program => Now))
                            .Shot_Down = 0);
            Check ("missiles: ECM works as often as its chance says",
                   Share_Jammed ((0.5, 0.5, True)) in 0.4 .. 0.6
                   and then Share_Jammed ((0.2, 0.2, True)) in 0.1 .. 0.3);
            Check ("missiles: and less often far away",
                   Share_Jammed ((1.0, 0.0, True)) in 0.2 .. 0.5);
            Check ("missiles: the same happens again with the same seed",
                   Share_Jammed ((0.5, 0.5, True))
                   = Share_Jammed ((0.5, 0.5, True)));
            Check ("missiles: ships from Oolite keep the old ECM",
                   Flock.Builds.Elite.Viper.Jamming = All_Of_Them
                   and then Jams.Jamming = Usual_Jamming
                   and then Usual_Jamming.Spares_Friends);
         end;
      end;

      declare
         function Fired (Address, Value : Word) return Flock.Boids.Boid_Type;
         --  Boid 1 after a second, with this order. Boid 3 is the enemy that
         --  is closest to it, and 4 is another.

         -----------
         -- Fired --
         -----------

         function Fired (Address, Value : Word) return Flock.Boids.Boid_Type
         is
            World : Flock.Worlds.World_Type := Empty_World;
         begin
            for I in Boid_Id range 1 .. 4 loop
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id       => I,
                     Team     => (if I <= 2 then 1 else 2),
                     Position =>
                       (case I is
                           when 1      => Zero,
                           when 2      => (0.0, 0.0, -40.0),
                           when 3      => (60.0, 0.0, 0.0),
                           when others => (80.0, 0.0, 40.0)),
                     Velocity => (1.0, 0.0, 0.0),
                     others   => <>));
            end loop;
            World.Set_Ship
              (1, With_Order (Address, Value), Flock.Boids.Newtonian);
            World.Set_Ship (2, Pilot, Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Step in 1 .. 10 loop
               World.Step ([1 .. 4 => Zero], 0.1);
            end loop;
            return World.Boid (1);
         end Fired;

         Free   : constant Flock.Boids.Boid_Type := Fired (8#160200#, 0);
         Split  : constant Flock.Boids.Boid_Type := Fired (8#160202#, 4);
         Friend : constant Flock.Boids.Boid_Type := Fired (8#160202#, 2);
         Holds  : constant Flock.Boids.Boid_Type :=
                    Fired (8#160202#, 16#FFFF#);
      begin
         Check ("computers: each turret fires at what they order",
                Free.Shots (1).Hit = 3
                and then Free.Shots (2).Hit = 3
                and then Split.Target = 3
                and then Split.Shots (1).Hit = 3
                and then Split.Shots (2).Hit = 4);
         Check ("computers: but not at a friend",
                Friend.Shots (2).Hit = 3);
         Check ("computers: a weapon can hold its fire",
                Holds.Shots (1).Time = Free.Shots (1).Time
                and then Holds.Shots (2).Time < 0.2
                and then Free.Shots (2).Time > 0.4);
         --  It fires once before the computer has its first tables
      end;

      declare
         function Launched (Missiles, Pods : Word)
                            return Flock.Boids.Boid_Type;
         --  A ship of the wall after a second near another, if it has these
         --  orders for its missiles and its pods

         function Towed (Boid : Flock.Boids.Boid_Type) return Natural
         is ([for Pod of Boid.Pods when Pod => 1]'Reduce ("+", 0));

         --------------
         -- Launched --
         --------------

         function Launched (Missiles, Pods : Word)
                            return Flock.Boids.Boid_Type
         is
            World    : Flock.Worlds.World_Type := Empty_World;
            Wall     : constant Modular_Build :=
                         Flock.Builds.Modular.Files.Read
                           (Folder & "ship-of-the-wall.ship");
            Computer : constant Part_Type :=
                         (Kind     => Flock.Builds.Modular.Computer,
                          Mass     => 1.0,
                          Extent   => (0.1, 0.1, 0.1),
                          Speed    => 20.0,
                          Program  =>
                            Code ([8#012737#, Missiles, 8#160002#,
                                   8#012737#, Pods, 8#160114#, Stay]),
                          others   => <>);
         begin
            for I in Boid_Id range 1 .. 2 loop
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id => I, Team => Team_Id (I),
                     Position => (0.0, 0.0, 200.0 * Real (I)),
                     Velocity => (1.0, 0.0, 0.0), others => <>));
            end loop;
            World.Set_Ship
              (1, Create (Flock.Ships.Kind_Capital_Ship,
                          Wall.Parts & Computer),
               Flock.Boids.Newtonian);
            World.Set_Ship (2, Wall, Flock.Boids.Newtonian);
            for Team in Team_Id range 1 .. 2 loop
               World.Set_Fighters
                 (Team, (Missiles => Flock.Worlds.Fire_Early,
                         Pods     => 1, others => <>));
            end loop;
            for Step in 1 .. 10 loop
               World.Step ([1 .. 2 => Zero], 0.1);
            end loop;
            return World.Boid (1);
         end Launched;

         Full : constant Natural := Launched (2, 0).Missiles;
      begin
         Check ("computers: the order for missiles is for pods too",
                Towed (Launched (0, 0)) = 0
                and then Launched (0, 0).Missiles < Full
                and then Towed (Launched (2, 0)) = 1);
         Check ("computers: unless they have an order of their own",
                Towed (Launched (2, 1)) = 0
                and then Launched (2, 1).Missiles = Full
                and then Towed (Launched (0, 2)) = 1
                and then Launched (0, 2).Missiles < Full);
      end;

      declare
         --  What pilot.s does in one step

         Program : constant Program_Type := Program_File ("pilot.bin");
         Calm    : constant Ship_Report :=
                     (Ship with delta
                        Retreats => False,
                        Must_Aim => False,
                        Velocity => (0.0, 2.0, 0.0),
                        Forward  => (1.0, 0.0, 0.0),
                        Up       => (0.0, 1.0, 0.0),
                        Hit_Ago  => 9.0);
         Enemy   : constant Contact_Report :=
                     (Id => 5, Gap => 97.0, Position => (0.0, 100.0, 0.0),
                      Velocity => (0.0, -2.0, 0.0), Is_Enemy => True,
                      others => <>);
         --  It does not move, so attack at 0.86 * 30 m/s
         Attack  : constant Vector_3 := (0.0, 25.8, 0.0);

         function Flown
           (Ship     : Ship_Report;
            Contacts : Contact_Report_Array := [Enemy];
            Missiles : Missile_Report_Array := [];
            Weapons  : Weapon_Report_Array := [])
            return Orders_Type;

         function Missile_At
           (Place : Vector_3)
            return Missile_Report_Array
         is ([(Id => 1, Gap => Norm (Place) - 1.0, Position => Place,
               Velocity => Zero)]);

         function Is_Near (Left, Right : Vector_3) return Boolean
         is (Norm (Left - Right) < 1.0E-4);

         function Dodges
           (Place   : Vector_3;
            Weapons : Weapon_Report_Array := [];
            Ship    : Ship_Report := Calm)
            return Boolean
         is (Is_Near
               (Flown (Ship, Missiles => Missile_At (Place),
                       Weapons => Weapons).Velocity,
                Ship.Velocity - Normalise (Place) * (0.94 * 4.0)));

         -----------
         -- Flown --
         -----------

         function Flown
           (Ship     : Ship_Report;
            Contacts : Contact_Report_Array := [Enemy];
            Missiles : Missile_Report_Array := [];
            Weapons  : Weapon_Report_Array := [])
            return Orders_Type
         is
            Computer : Computer_Type := Create (Program);
         begin
            Show (Computer,
                  Situation (Contacts, Missiles => Missiles, Now => Ship,
                             Guns => Weapons));
            Run (Computer, 20.0);
            pragma Assert (Failure (Computer) = "");
            return Orders (Computer);
         end Flown;

         Top   : constant Weapon_Report :=
                   (Reach => 150.0, Mount => (0.0, 1.0, 0.0),
                    Limit => -0.17, Turret => True, others => <>);
         Fixed : constant Weapon_Report := (Reach => 150.0, others => <>);
      begin
         Check ("computers: pilot.s attacks",
                Is_Near (Flown (Calm).Velocity, Attack)
                and then Flown (Calm).Steer_In = 3.0
                and then Flown (Calm).Target = 5);
         Check ("computers: it leaves a patrol to the pilot",
                Flown (Calm, Contacts => []).Steer_In = 0.0);
         Check ("computers: it flees from the nearest enemy",
                Is_Near
                  (Flown
                     ((Calm with delta Retreats => True),
                      [(Enemy with delta Is_Enemy => False),
                       (Enemy with delta Position => (0.0, 0.0, 110.0)),
                       (Enemy with delta
                          Position => (120.0, 0.0, 0.0),
                          Is_Target => True)]).Velocity,
                   (0.0, 0.0, -30.0)));

         Check ("computers: it dodges a missile",
                Dodges ((0.0, -50.0, 0.0)) and then Dodges ((50.0, 9.0, 0.0)));
         Check ("computers: but not one that it does not notice",
                not Dodges ((0.0, -101.0, 0.0))
                and then not Dodges ((-50.0, 9.0, 0.0)));
         Check ("computers: nor one that a turret can hit",
                not Dodges ((0.0, 50.0, 0.0), [Fixed, Top])
                and then not Dodges ((50.0, -5.0, 0.0), [Top])
                and then Dodges ((0.0, -50.0, 0.0), [Fixed, Top])
                and then Dodges
                  ((0.0, 50.0, 0.0), [(Top with delta Reach => 40.0)]));
         Check ("computers: or the bow",
                not Dodges ((50.0, 9.0, 0.0), [Fixed])
                and then Dodges ((9.0, 50.0, 0.0), [Fixed]));
         Check ("computers: unless it flees",
                Dodges ((0.0, 50.0, 0.0), [Top],
                        (Calm with delta Retreats => True)));

         declare
            Hit : constant Ship_Report :=
                    (Calm with delta
                       Hit_Ago => 0.5, Hit_By => 77,
                       Hit_From => (0.0, 40.0, 0.0));

            function Aside (Ship : Ship_Report) return Vector_3
            is (Flown (Ship).Velocity - Ship.Velocity);
            --  In one second, so this is the acceleration

            First  : constant Vector_3 := Aside (Hit);
            Second : constant Vector_3 := Aside ((Hit with delta
                                                    Time => 14.5));
            Side   : constant Vector_3 := (First.X, 0.0, First.Z);
         begin
            Check ("computers: it evades fire to a side, and still attacks",
                   abs (Norm (Side) - 0.78 * 4.0) < 1.0E-3
                   and then First.Y > 2.0
                   and then Norm (First) < 4.0 + 1.0E-3);
            Check ("computers: and soon to another side",
                   abs (Dot (Side, (Second.X, 0.0, Second.Z))
                        / (0.78 * 4.0) ** 2 + 0.7373937) < 1.0E-3);
            Check ("computers: but not for long",
                   Is_Near (Flown ((Hit with delta Hit_Ago => 1.5)).Velocity,
                            Attack));
            Check ("computers: nor if it can fire back, or has to aim",
                   Is_Near (Flown ((Hit with delta Hit_By => 5)).Velocity,
                            Attack)
                   and then Is_Near
                     (Flown ((Hit with delta Must_Aim => True)).Velocity,
                      Attack));
         end;
      end;

      declare
         World   : Flock.Worlds.World_Type :=
                     Fight (With_Program (Program_File ("pilot.bin")),
                            Pilot);
         Flees, Attacks : Natural := 0;
      begin
         for Step in 1 .. 400 loop
            Go_On (World, 1);
            for Boid of World.Boids loop
               if World.Is_Steered (Boid) then
                  if Boid.Retreating then
                     Flees := @ + 1;
                  else
                     Attacks := @ + 1;
                  end if;
               end if;
            end loop;
         end loop;
         Check ("computers: pilot.s flies a whole battle",
                World.Computer_Failures.Is_Empty
                and then Flees > 0
                and then Attacks > 300);
      end;

      declare
         function Bow (Build : Modular_Build) return Real;
         --  The cosine of the angle between the bow and an enemy to the
         --  right, after a while

         ---------
         -- Bow --
         ---------

         function Bow (Build : Modular_Build) return Real is
            World : Flock.Worlds.World_Type := Empty_World;
         begin
            for I in Boid_Id range 1 .. 2 loop
               World.Add_Boid
                 (Flock.Boids.Boid_Type'
                    (Id       => I,
                     Team     => Team_Id (I),
                     Position => (if I = 1 then Zero else (0.0, 90.0, 0.0)),
                     Velocity => (1.0, 0.0, 0.0),
                     others   => <>));
            end loop;
            World.Set_Ship (1, Build, Flock.Boids.Newtonian);
            World.Set_Ship (2, Pilot, Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Step in 1 .. 40 loop
               World.Step ([1 .. 2 => Zero], 0.1);
            end loop;
            return Dot (World.Boid (1).Attitude.Forward,
                        Normalise (World.Boid (2).Position
                                   - World.Boid (1).Position));
         end Bow;

      begin
         Check ("computers: a ship points at its target when they say so",
                Bow (With_Order (8#160014#, 1)) > 0.99
                and then Bow (Pilot) < 0.9);
      end;

      declare
         function Heard
           (First, Second : Program_Type;
            Steps         : Positive;
            Other         : Program_Type := No_Program)
            return Boid_Id'Base;
         --  What boid 1 attacks. Boid 2 is on its side, but far behind it,
         --  and 3 and 4 are enemies ahead. Boid 2 can have another computer,
         --  before the one with Second.

         Listen : constant Program_Type :=
                    Code ([8#013737#, 8#114002#, Order, 8#000774#]);
         --  Attack what the message says
         Speak  : constant Program_Type :=
                    Code ([8#012737#, 4, 8#160020#, Stay]);

         function Listen_On (Channel : Word) return Program_Type
         is (Code ([8#012737#, Channel, 8#160036#,
                    8#013737#, 8#114002#, Order, 8#000774#]));
         function Speak_On
           (Channel : Word;
            Target  : Word := 4)
            return Program_Type
         is (Code ([8#012737#, Channel, 8#160036#,
                    8#012737#, Target, 8#160020#, Stay]));
         --  The same after choosing a channel

         -----------
         -- Heard --
         -----------

         function Heard
           (First, Second : Program_Type;
            Steps         : Positive;
            Other         : Program_Type := No_Program)
            return Boid_Id'Base
         is
            World : Flock.Worlds.World_Type := Empty_World;
            Quiet : constant Part_Array :=
                      [for Part of Pilot.Parts
                         when Part.Kind /= Computer => Part];
            Before : constant Part_Array :=
                       (if Other = No_Program then []
                        else [for Part of With_Program (Other).Parts
                                when Part.Kind = Computer => Part]);
            Talks : constant Part_Array :=
                      [for Part of With_Program (Second).Parts
                         when Part.Kind = Computer => Part];

            procedure Add
              (Id    : Boid_Id;
               Team  : Team_Id;
               X     : Real;
               Build : Modular_Build);

            ---------
            -- Add --
            ---------

            procedure Add
              (Id    : Boid_Id;
               Team  : Team_Id;
               X     : Real;
               Build : Modular_Build)
            is
               Boid : Flock.Boids.Boid_Type :=
                        (Id       => Id,
                         Team     => Team,
                         Position => (X, 0.2 * X, 0.0),
                         Velocity => (1.0, 0.0, 0.0),
                         others   => <>);
            begin
               Flock.Boids.Board (Boid, Build, Flock.Boids.Newtonian);
               World.Add_Boid (Boid, Build);
            end Add;

         begin
            Add (1, 1, 0.0, With_Program (First));
            Add (2, 1, -700.0,
                 Create (Flock.Ships.Kind_Scout, Quiet & Before & Talks));
            Add (3, 2, 60.0, With_Program (Speak));
            Add (4, 2, 120.0, Pilot);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Step in 1 .. Steps loop
               World.Step ([1 .. 4 => Zero], 0.1);
            end loop;
            return World.Boid (1).Target;
         end Heard;

      begin
         Check ("computers: a message arrives a step later, from any distance",
                Heard (Listen, Speak, 1) = 3
                and then Heard (Listen, Speak, 2) = 4);
         Check ("computers: a ship sends the first message that it has",
                Heard (Listen, Speak, 2, Other => Code ([Stay])) = 4);
         Check ("computers: only those on the same channel hear a message",
                Heard (Listen_On (3), Speak, 5) = 3
                and then Heard (Listen, Speak_On (3), 5) = 3
                and then Heard (Listen_On (3),
                                Speak_On (3), 5) = 4);
         Check ("computers: a ship can use several channels",
                Heard (Listen_On (3), Speak_On (3), 5,
                       Other => Speak_On (0, 3)) = 4
                and then Heard (Listen, Speak_On (3), 5,
                                Other => Speak) = 4);
         Check ("computers: on each, the first to say something is heard",
                Heard (Listen_On (3), Speak_On (3), 5,
                       Other => Speak_On (3, 99)) = 3);
         Check ("computers: messages are only for the team",
                Heard (Listen, Pilot.Computers (1).Program, 5) = 3);
      end;

      declare
         function Text return String;
         --  The design of a missile ship

         function Line (Closes_In : Boolean; Speed : String)
            return Flock.Worlds.World_Type;
         --  Four missile ships against four, with close-in.s

         function Never_Roll return Flock.Worlds.World_Type;

         function Prepared
           (Build     : Modular_Build;
            Closes_In : Boolean)
            return Flock.Worlds.World_Type;

         procedure Fly
           (World : in out Flock.Worlds.World_Type;
            Hides : out Boolean);

         ---------
         -- Fly --
         ---------

         procedure Fly
           (World : in out Flock.Worlds.World_Type;
            Hides : out Boolean)
         is
            Teams : Flock.Behaviours.Team_Behaviours;
         begin
            Hides := False;
            for Team in Team_Id range 1 .. 2 loop
               Teams.Set_Team
                 (Team,
                  Flock.Scenarios.Fighter_Behaviours
                    (Flock.Scenarios.Ship_Character
                       (Flock.Ships.Kind_Capital_Ship)));
            end loop;
            for Step in 1 .. 700 loop
               Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
               Hides := @ or else (for some Boid of World.Boids =>
                                     Boid.Hiding);
            end loop;
         end Fly;

         ----------
         -- Line --
         ----------

         function Line (Closes_In : Boolean; Speed : String)
            return Flock.Worlds.World_Type
         is (Prepared
               (Flock.Builds.Modular.Files.Parse
                  (Text & "computer" & LF & "mass 1" & LF & "size 1 1 1" & LF
                   & "strength 10" & LF & "speed " & Speed & LF
                   & "program close-in.bin", Folder & "test"),
                Closes_In));

         ----------------
         -- Never_Roll --
         ----------------

         function Never_Roll return Flock.Worlds.World_Type
         is (Prepared
               (Create
                  (Flock.Ships.Kind_Capital_Ship,
                   Flock.Builds.Modular.Files.Parse (Text, "test").Parts
                   & Part_Type'
                       (Kind     => Computer,
                        Mass     => 1.0,
                        Extent   => (0.5, 0.5, 0.5),
                        Speed    => 20.0,
                        Program  =>
                          With_Order (8#160010#, 2).Computers (1).Program,
                        others   => <>)),
                Closes_In => False));

         --------------
         -- Prepared --
         --------------

         function Prepared
           (Build     : Modular_Build;
            Closes_In : Boolean)
            return Flock.Worlds.World_Type is
         begin
            return World : Flock.Worlds.World_Type :=
              Flock.Scenarios.Battle ([4, 4], 5)
            do
               for Team in Team_Id range 1 .. 2 loop
                  World.Set_Fighters
                    (Team,
                     (Missiles => Flock.Worlds.Fire_Early,
                      Shows_Best_Side => True, Closes_In => Closes_In,
                      others => <>));
                  World.Set_Ship (Team, Build, Flock.Boids.Newtonian);
               end loop;
               World.Move_Apart (10.0);
            end return;
         end Prepared;

         ----------
         -- Text --
         ----------

         function Text return String is
            File   : Ada.Text_IO.File_Type;
            Result : Ada.Strings.Unbounded.Unbounded_String;
         begin
            Ada.Text_IO.Open
              (File, Ada.Text_IO.In_File, Folder & "missile-ship.ship");
            while not Ada.Text_IO.End_Of_File (File) loop
               Ada.Strings.Unbounded.Append
                 (Result, Ada.Text_IO.Get_Line (File) & LF);
            end loop;
            Ada.Text_IO.Close (File);
            return Ada.Strings.Unbounded.To_String (Result);
         end Text;

         Ordered : Flock.Worlds.World_Type := Line (False, "20");
         Asleep  : constant String := "0.000001";
         --  A program that never gets to run an instruction
         Option  : Flock.Worlds.World_Type := Line (True, Asleep);
         Neither : Flock.Worlds.World_Type := Line (False, Asleep);
         Stiff   : Flock.Worlds.World_Type := Never_Roll;
         Hides   : array (1 .. 4) of Boolean;
      begin
         Fly (Ordered, Hides (1));
         Fly (Option, Hides (2));
         Fly (Neither, Hides (3));
         Fly (Stiff, Hides (4));
         Check ("computers: close-in.s does what --close-in does",
                Ordered.Boids = Option.Boids);
         Check ("computers: and that matters",
                Option.Boids /= Neither.Boids);
         Check ("computers: ships do not roll away when they say not to",
                Hides (3) and then not Hides (4));
      end;

      declare
         World : Flock.Worlds.World_Type :=
                   Fight (With_Program (Code ([1 => 0])), Pilot);
         Free  : Flock.Worlds.World_Type := Fight (Pilot, Pilot);
      begin
         Go_On (World, 200);
         Go_On (Free, 200);
         Check ("computers: each failure is noted",
                World.Computer_Failures.Last_Index in 7 .. 42
                and then World.Computer_Failures.Element (6).Time = 0.0
                and then World.Computer_Failures.Element (7).Time
                         in 2.9 .. 3.2
                and then Free.Computer_Failures.Is_Empty);
         Check ("computers: without one, pilots decide",
                World.Boids = Free.Boids);
      end;

      declare
         function Lost return Modular_Build;
         --  A scout with a broken computer

         ----------
         -- Lost --
         ----------

         function Lost return Modular_Build is
            Parts : Part_Array := Scout.Parts;
         begin
            for Part of Parts loop
               if Part.Kind = Computer then
                  Part.Worn := Part.Strength;
               end if;
            end loop;
            return Create (Flock.Ships.Kind_Scout, Parts, "computer scout");
         end Lost;

         World  : Flock.Worlds.World_Type := Fight (Lost, Pilot);
         Before : Flock.Worlds.World_Type;
      begin
         Go_On (World, 1);
         Before := World;
         Go_On (World, 100);
         Check ("computers: nobody flies a ship when they are all broken",
                (for all Boid of World.Boids =>
                   (if Boid.Team = 1
                    then Boid.Inert
                      and then Boid.Target = 0
                      and then
                        (for some Other of Before.Boids =>
                           Other.Id = Boid.Id
                           and then Norm (Other.Attitude.Forward
                                          - Boid.Attitude.Forward) < 1.0E-9
                           and then Norm (Other.Attitude.Up
                                          - Boid.Attitude.Up) < 1.0E-9
                           and then Norm (Other.Velocity - Boid.Velocity)
                                    < 1.0E-9))));
         Check ("computers: and nobody fights it",
                World.Destroyed.Is_Empty
                and then World.Boids.Last_Index = 12
                and then (for all Boid of World.Boids => Boid.Condition = 1.0)
                and then not World.Has_Enemies);
      end;

      declare
         function Escapes
           (Build  : Modular_Build;
            Habits : Flock.Worlds.Fighter_Type)
            return Boolean;
         --  Whether a ship gets away from a trader that is slower

         -------------
         -- Escapes --
         -------------

         function Escapes
           (Build  : Modular_Build;
            Habits : Flock.Worlds.Fighter_Type)
            return Boolean
         is
            World : Flock.Worlds.World_Type := Empty_World;
            Teams : Flock.Behaviours.Team_Behaviours;
         begin
            World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (200.0, 0.0, 0.0), (1.0, 0.0, 0.0), 2));
            World.Set_Ship (1, Build, Flock.Boids.Newtonian);
            World.Set_Ship
              (2, Design (Flock.Ships.Kind_Trader), Flock.Boids.Newtonian);
            World.Set_Fighters (1, Habits);
            World.Set_Fighters (2);
            for Team in Team_Id range 1 .. 2 loop
               Teams.Set_Team (Team, Flock.Scenarios.Fighter_Behaviours);
            end loop;
            for Step in 1 .. 400 loop
               Flock.Simulation.Step (World, Teams, 0.1);
            end loop;
            return World.Escaped.Contains (1) and then not World.Contains (1);
         end Escapes;

         Leaves : constant Flock.Worlds.Fighter_Type :=
                    (Breaks_Off => True, others => <>);
      begin
         Check ("computers: a ship that has to retreat can escape",
                Escapes (With_Order (8#160012#, 1), Leaves)
                and then not Escapes (With_Order (8#160012#, 1),
                                      (others => <>))
                and then not Escapes (With_Order (8#160012#, 2), Leaves));
      end;
   end Test_Computers;

   -----------------
   -- Test_Convoy --
   -----------------

   procedure Test_Convoy is
      use Flock.Builds.Modular;

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Design (case Team is
                     when 1      => Flock.Ships.Kind_Trader,
                     when 2      => Flock.Ships.Kind_Light_Fighter,
                     when others => Flock.Ships.Kind_Scout));

      function Arrivals
        (Sizes : Flock.Scenarios.Team_Sizes;
         Seeds : Positive)
         return Natural;
      --  How many traders get through, in one run for each seed

      Complete : Boolean := True;
      --  Whether every boid is accounted for

      --------------
      -- Arrivals --
      --------------

      function Arrivals
        (Sizes : Flock.Scenarios.Team_Sizes;
         Seeds : Positive)
         return Natural
      is
      begin
         return Total : Natural := 0 do
            for Seed in 1 .. Seeds loop
               declare
                  World : Flock.Worlds.World_Type :=
                            Flock.Scenarios.Convoy (Sizes, Seed);
                  Teams : Flock.Behaviours.Team_Behaviours;
                  Count : constant Natural := World.Boid_Count;
               begin
                  for Team in Sizes'Range loop
                     declare
                        Style : constant Flock.Scenarios.Character_Type :=
                                  Flock.Scenarios.Ship_Character
                                    (Ship (Team).Performance.Kind);
                     begin
                        Teams.Set_Team
                          (Team,
                           (case Team is
                               when 1      =>
                                 Flock.Scenarios.Convoy_Behaviours (Style),
                               when 2      =>
                                 Flock.Scenarios.Fighter_Behaviours (Style),
                               when others =>
                                 Flock.Scenarios.Escort_Behaviours (Style)));
                        World.Set_Fighters
                          (Team,
                           Flock.Scenarios.Convoy_Habits
                             (Team, (Shows_Best_Side => True, others => <>)));
                     end;
                  end loop;
                  Flock.Scenarios.Set_All_Ships
                    (World, Flight'Access, Ship'Access);
                  for Step in 1 .. 2_600 loop
                     exit when not World.Is_Undecided;
                     Flock.Simulation.Step (World, Teams, 0.1);
                  end loop;
                  Total := @ + World.Arrived.Last_Index;
                  Complete := @
                    and then World.Boid_Count + World.Lost_Count
                             + World.Arrived.Last_Index
                             + World.Destroyed.Last_Index = Count;
               end;
            end loop;
         end return;
      end Arrivals;

      Alone    : constant Natural := Arrivals ([6, 12], 12);
      Escorted : constant Natural := Arrivals ([6, 12, 4], 12);
   begin
      Check ("convoy: everyone arrives if nobody is in the way",
             Arrivals ([6, 0], 1) = 6);
      Check ("convoy: an escort helps traders to get through",
             Escorted > 2 * Alone and then Escorted >= 24);
      Check ("convoy: every ship is accounted for", Complete);
   end Test_Convoy;

   -----------------------
   -- Test_Convoy_Rules --
   -----------------------

   procedure Test_Convoy_Rules is
      use Flock.Boids;

      function New_World
        (Side  : Natural;
         Habit : Flock.Worlds.Fighter_Type := (others => <>))
         return Flock.Worlds.World_Type;
      --  A Viper at the origin with this Habit, one of another team 50 m
      --  ahead of it that is on this Side, as the first is on side 1, and a
      --  third of team 3 that is 100 m above it and an enemy of both

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive);

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Side  : Natural;
         Habit : Flock.Worlds.Fighter_Type := (others => <>))
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, (0.1, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (50.0, 0.0, 0.0), (0.1, 0.0, 0.0), 2));
            World.Add_Boid
              (New_Boid (3, (0.0, 100.0, 0.0), (0.0, 0.1, 0.0), 3));
            for Team in Team_Id range 1 .. 3 loop
               World.Set_Ship (Team, Elite.Viper, Newtonian);
            end loop;
            World.Set_Fighters (1, (Habit with delta Side => 1));
            World.Set_Fighters (2, (Side => Side, others => <>));
            World.Set_Fighters (3, (Side => 3, others => <>));
         end return;
      end New_World;

      ---------------
      -- Pass_Time --
      ---------------

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive)
      is
      begin
         for Step in 1 .. Steps loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
         end loop;
      end Pass_Time;

      World : Flock.Worlds.World_Type := New_World (Side => 2);
      Route : Flock.Routes.Route_Type;
   begin
      Pass_Time (World, 2);
      Check ("convoy: teams on different sides fight",
             World.Boid (1).Target = 2
             and then not World.Are_Friends (1, 2));
      World := New_World (Side => 1);
      Pass_Time (World, 2);
      Check ("convoy: teams on the same side do not",
             World.Boid (1).Target = 3 and then World.Boid (2).Target /= 1
             and then World.Are_Friends (1, 2));

      Pass_Time (World, 20);
      Check ("convoy: a fighter turns to its target",
             World.Boid (1).Attitude.Forward.Y > 0.5);
      World := New_World (1, (Keeps_Course => True, others => <>));
      Pass_Time (World, 20);
      Check ("convoy: a pilot that keeps its course does not",
             World.Boid (1).Attitude.Forward.X > 0.99);

      World := New_World
        (1, (Protects => 2, Guard_Range => 150.0, others => <>));
      Pass_Time (World, 2);
      Check ("convoy: a guard attacks who comes near its charge",
             World.Boid (1).Target = 3);
      World := New_World
        (1, (Protects => 2, Guard_Range => 105.0, others => <>));
      Pass_Time (World, 2);
      Check ("convoy: and leaves others alone",
             World.Boid (1).Target = 0);

      declare
         Follow : constant Flock.Behaviours.Escorting.Escorting_Behaviour :=
                    (Team => 2, Distance => 30.0,
                     Pace => (0.5, 6.0), Response_Time => 1.0,
                     others        => <>);
         Force  : constant Vector_3 :=
                    Follow.Force (World.Boid (1), Zero, World);
      begin
         Check ("convoy: it flies after its charge instead",
                Force.X > 1.0 and then abs Force.Y < 0.1);
      end;

      Route.Waypoints.Append
        (Flock.Routes.Waypoint_Type'((20.0, 0.0, 0.0), 5.0, others => <>));
      World := Empty_World;
      World.Add_Boid (New_Boid (1, Zero, (10.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, Zero, (0.0, 10.0, 0.0)));
      World.Set_Route (1, Route);
      World.Set_Haven (1);
      Pass_Time (World, 16);
      Check ("convoy: a boid that reaches its haven leaves the world",
             World.Boid_Count = 1 and then World.Arrived.Last_Index = 1
             and then World.Arrived.First_Element = 1
             and then World.Lost_Count = 0);

      --  Two ships without an engine
      World := Empty_World;
      World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
      World.Set_Ship
        (1, Flock.Builds.Modular.Design (Flock.Ships.Kind_Trader)
              .With_Fuel (0.0), Newtonian);
      World.Set_Route (1, Route);
      World.Set_Haven (1);
      Check ("convoy: a ship that drifts to its haven can still arrive",
             World.Is_Undecided);
      Pass_Time (World, 260);
      Check ("convoy: one that has drifted past it cannot",
             World.Arrived.Last_Index = 1 and then not World.Is_Undecided);
   end Test_Convoy_Rules;

   -------------------
   -- Test_Cruising --
   -------------------

   procedure Test_Cruising is
      Cruising : constant Flock.Behaviours.Cruising.Cruising_Behaviour :=
                   (Speed => 10.0, Response_Time => 2.0);

      function Force (Velocity : Vector_3) return Vector_3
      is (Cruising.Force
            (New_Boid (1, Zero, Velocity, Mass => 2.0), Zero, Empty_World));

      World : Flock.Worlds.World_Type :=
                Flock.Scenarios.Random_Flock (50, 1, 1);
      Total : Real := 0.0;
   begin
      Check ("cruising speeds up",
             Close (Force ((0.0, 6.0, 0.0)), (0.0, 4.0, 0.0)));
      Check ("cruising slows down",
             Close (Force ((0.0, 12.0, 0.0)), (0.0, -2.0, 0.0)));
      Check ("cruising needs a direction", Force (Zero) = Zero);

      for Step in 1 .. 1_200 loop
         Flock.Simulation.Step
           (World, Flock.Scenarios.Cruising_Behaviours (5.0), 0.1);
      end loop;
      for Boid of World.Boids loop
         Total := @ + Norm (Boid.Velocity) / Real (World.Boid_Count);
      end loop;
      Ada.Text_IO.Put_Line
        ("     mean speed" & Total'Image & ", polarisation"
         & Flock.Metrics.Polarisation (World)'Image);
      Check ("a cruising flock keeps its speed", Close (Total, 5.0, 0.5));
      Check ("a cruising flock stays together",
             Flock.Metrics.Polarisation (World) > 0.9
             and then Flock.Metrics.Spread (World) in 5.0 .. 50.0);
   end Test_Cruising;

   ----------------
   -- Test_Bands --
   ----------------

   procedure Test_Bands is
      use Flock.Builds;
      use Flock.Builds.Modular;
      use Flock.Ships;

      package Sheets renames Flock.Ships.Bands;

      Ahead    : constant Vector_3 := (1.0, 0.0, 0.0);
      Up       : constant Vector_3 := (0.0, 1.0, 0.0);
      To_Right : constant Vector_3 := (0.0, 0.0, 1.0);

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");

      Waller : constant Modular_Build :=
                 Flock.Builds.Modular.Files.Read
                   (Folder & "ship-of-the-wall.ship");

      package Real_Functions is
        new Ada.Numerics.Generic_Elementary_Functions (Real);

      function After (Hits : Hit_Array) return Modular_Build;

      function Beam_From
        (Way    : Vector_3;
         Damage : Real := 1_000.0)
         return Hit_Type
      is (Beam, Damage, -Way, (0.5, 0.5, 0.5), others => <>);

      function Without_Drives return Modular_Build;

      function Duel
        (Heading : Vector_3;
         Steps   : Natural;
         Habits  : Flock.Worlds.Fighter_Type;
         Ship    : Modular_Build := Waller;
         Apart   : Real          := 130.0)
         return Flock.Worlds.World_Type;
      --  Two of these ships, this far apart along X. The first one is square
      --  to that, and the second one has this Heading. Nobody uses engines.

      function Ever_Hides
        (Habits : Flock.Worlds.Fighter_Type)
         return Boolean;
      --  Whether one of them has a band towards the other at any time,
      --  in a duel side by side

      function Condition
        (World : Flock.Worlds.World_Type;
         Id    : Boid_Id)
         return Real
      is (if World.Contains (Id)
          then World.Boid (World.Find (Id)).Condition else 0.0);

      -----------
      -- After --
      -----------

      function After (Hits : Hit_Array) return Modular_Build is
      begin
         return Build : Modular_Build := Waller do
            Build.Take_Damage (Hits);
         end return;
      end After;

      ----------
      -- Duel --
      ----------

      function Duel
        (Heading : Vector_3;
         Steps   : Natural;
         Habits  : Flock.Worlds.Fighter_Type;
         Ship    : Modular_Build := Waller;
         Apart   : Real          := 130.0)
         return Flock.Worlds.World_Type
      is
         Slow : constant := 1.0E-6;
         --  Ships start out pointing the way they move
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, To_Right * Slow));
            World.Add_Boid
              (New_Boid (2, Ahead * Apart, Heading * Slow, Team => 2));
            World.Set_Ship (1, Ship, Flock.Boids.Newtonian);
            World.Set_Ship (2, Ship, Flock.Boids.Newtonian);
            World.Set_Fighters (1, Habits);
            World.Set_Fighters (2, Habits);
            for Step in 1 .. Steps loop
               World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               exit when World.Boid_Count < 2;
            end loop;
         end return;
      end Duel;

      ----------------
      -- Ever_Hides --
      ----------------

      function Ever_Hides
        (Habits : Flock.Worlds.Fighter_Type)
         return Boolean
      is
         World : Flock.Worlds.World_Type := Duel (To_Right, 0, Habits);
      begin
         for Step in 1 .. 2_000 loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
            if (for some Boid of World.Boids =>
                  Boid.Hiding and then abs Boid.Attitude.Up.X > 0.7)
            then
               return True;
            end if;
            exit when World.Boid_Count < 2;
         end loop;
         return False;
      end Ever_Hides;

      --------------------
      -- Without_Drives --
      --------------------

      function Without_Drives return Modular_Build is
         Parts : Part_Array := Waller.Parts;
      begin
         for Part of Parts loop
            if Part.Kind = Band_Drive then
               Part.Worn := Part.Strength;
            end if;
         end loop;
         return Create (Kind_Capital_Ship, Parts);
      end Without_Drives;

      ----------------
      -- Test_Lance --
      ----------------

      procedure Test_Lance is
         Cruiser : constant Modular_Build :=
                     Flock.Builds.Modular.Files.Read
                       (Folder & "light-cruiser.ship");

         function Lance_From (Way : Vector_3) return Hit_Type
         is (Lance, 0.0, -Way, (0.5, 0.5, 0.5), others => <>);

         function Undamaged (Build : Modular_Build) return Boolean
         is (for all Part of Build.Parts => Part.Worn = 0.0);

         function Last_Lance (World : Flock.Worlds.World_Type) return Real;
         --  When ship 1 last fired one

         function Fires_Lance (World : Flock.Worlds.World_Type) return Boolean
         is (Last_Lance (World) > Flock.Boids.Never);

         Calm : constant Flock.Worlds.Fighter_Type :=
                  (Shows_Best_Side => True, Rolls_Away => Flock.Worlds.Never,
                   others          => <>);

         ----------------
         -- Last_Lance --
         ----------------

         function Last_Lance (World : Flock.Worlds.World_Type) return Real is
         begin
            return Last : Real := Flock.Boids.Never do
               for Shot of World.Boid (1).Shots loop
                  if Shot.Lance then
                     Last := Real'Max (Last, Shot.Time);
                  end if;
               end loop;
            end return;
         end Last_Lance;

         Struck : constant Modular_Build :=
                    After ([Lance_From (To_Right)]);
      begin
         Check ("lance: empties a full wall at once",
                Struck.Performance.Walls (Right_Side) = 0.0
                and then Struck.Performance.Walls (Left_Side) = 1.0);
         Check ("lance: does not damage the ship",
                Undamaged (Struck)
                and then Undamaged (After ([Lance_From (Ahead)])));
         Check ("lance: does nothing to a band, or from ahead",
                (for all Way of Vector_Array'[Up, -Up, Ahead, -Ahead] =>
                   After ([Lance_From (Way)]).Performance.Walls
                   = Waller.Performance.Walls));
         Check ("lance: a wall stops it, and an empty one does not",
                Waller.Can_Stop (Lance_From (To_Right))
                and then not Struck.Can_Stop (Lance_From (To_Right)));
         Check ("lance: a light cruiser has power for all of its parts",
                Cruiser.Power = 1.0);

         Check ("lance: a light cruiser fires it at a wall in reach",
                Fires_Lance (Duel (To_Right, 1, Calm, Cruiser, 50.0)));
         Check ("lance: not at one that is too far away",
                not Fires_Lance (Duel (To_Right, 1, Calm, Cruiser, 70.0)));
         Check ("lance: not at an open stern",
                not Fires_Lance (Duel (Ahead, 1, Calm, Cruiser, 50.0)));

         --  Most of the time, the wall that it faces is nearly empty

         declare
            World  : Flock.Worlds.World_Type :=
                       Duel (To_Right, 0, Calm, Cruiser, 50.0);
            Fired  : Natural := 0;
            Worth  : Boolean := True;
            Last   : Real    := Flock.Boids.Never;
            Before : Real;
         begin
            for Step in 1 .. 600 loop
               Before := Real'Max (World.Boid (2).Ship.Walls (Left_Side),
                                   World.Boid (2).Ship.Walls (Right_Side));
               World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               exit when World.Boid_Count < 2;
               if Last_Lance (World) > Last then
                  Last := Last_Lance (World);
                  Fired := Fired + 1;
                  Worth := Worth and then Before > 0.2;
               end if;
            end loop;
            Check ("lance: never at a wall that is nearly empty",
                   Fired > 0 and then Worth);
         end;

         --  A light cruiser, and a ship of the wall that guards its walls
         --  against it or not, side by side

         declare
            function Meeting
              (Guards : Boolean;
               Apart  : Real;
               Steps  : Natural;
               Guard  : Modular_Build := Waller)
               return Flock.Worlds.World_Type;

            function Shows_Band
              (World : Flock.Worlds.World_Type)
               return Boolean
            is (World.Boid (2).Hiding
                and then abs World.Boid (2).Attitude.Up.X > 0.7);

            -------------
            -- Meeting --
            -------------

            function Meeting
              (Guards : Boolean;
               Apart  : Real;
               Steps  : Natural;
               Guard  : Modular_Build := Waller)
               return Flock.Worlds.World_Type
            is
               Habits : constant Flock.Worlds.Fighter_Type :=
                          (Calm with delta Guards_Walls => Guards);
            begin
               return World : Flock.Worlds.World_Type :=
                 Duel (To_Right, 0, Habits, Guard, Apart)
               do
                  World.Set_Ship (1, Cruiser, Flock.Boids.Newtonian);
                  for Step in 1 .. Steps loop
                     World.Step ([1 .. World.Boid_Count => Zero], 0.1);
                  end loop;
               end return;
            end Meeting;

         begin
            Check ("guarding walls: a band turns to a lance in reach",
                   Shows_Band (Meeting (True, 60.0, 20)));
            Check ("guarding walls: not if that is not a habit",
                   not Meeting (False, 60.0, 20).Boid (2).Hiding);
            Check ("guarding walls: not to one that is too far away",
                   not Meeting (True, 100.0, 20).Boid (2).Hiding);
            Check ("guarding walls: not to a ship without a lance",
                   not Duel (To_Right, 20, Calm, Waller, 60.0)
                         .Boid (2).Hiding);
            Check ("guarding walls: a ship with a lance does not",
                   not Meeting (True, 60.0, 20, Cruiser).Boid (2).Hiding);
            Check ("guarding walls: it backs away before that",
                   Meeting (True, 100.0, 1).Backs_Away
                     (Meeting (True, 100.0, 1).Boid (2))
                   and then not Meeting (True, 160.0, 1).Backs_Away
                     (Meeting (True, 160.0, 1).Boid (2))
                   and then not Meeting (False, 100.0, 1).Backs_Away
                     (Meeting (False, 100.0, 1).Boid (2)));
         end;
      end Test_Lance;

      ---------------
      -- Test_Pods --
      ---------------

      procedure Test_Pods is

         function Fly_In (Swing : Vector_3) return Vector_3;
         --  The way that a missile flies when it reaches a target that is
         --  150 m Ahead

         function Towing
           (Pods  : Natural;
            Apart : Real;
            Steps : Natural;
            Ship  : Modular_Build := Waller)
            return Flock.Worlds.World_Type
         is (Duel (To_Right, Steps,
                   (Keeps_Course => True, Missiles => Flock.Worlds.Fire_Early,
                    Pods         => Pods, others => <>),
                   Ship, Apart));

         ------------
         -- Fly_In --
         ------------

         function Fly_In (Swing : Vector_3) return Vector_3 is
            Missile : Flock.Missiles.Missile_Type :=
                        (Id        => 1,
                         Team      => 1,
                         Owner     => 1,
                         Target    => 2,
                         Position  => Zero,
                         Direction => Ahead,
                         Speed     => 10.0,
                         Swing     => Swing,
                         others    => <>);
         begin
            for Step in 1 .. 200 loop
               exit when Norm (Ahead * 150.0 - Missile.Position) < 5.0;
               Flock.Missiles.Fly (Missile, Ahead * 150.0, Zero, 0.1);
            end loop;
            return (if Norm (Ahead * 150.0 - Missile.Position) < 5.0
                    then Missile.Direction else Zero);
         end Fly_In;

         Before : constant Flock.Worlds.World_Type := Towing (3, 400.0, 1);
         After  : constant Flock.Worlds.World_Type := Towing (3, 200.0, 1);
         Plain  : constant Flock.Worlds.World_Type := Towing (0, 200.0, 1);
         Late   : constant Flock.Worlds.World_Type := Towing (20, 60.0, 80);
      begin
         Check ("pods: a missile that swings out comes in from the side",
                Fly_In (Zero).X > 0.99
                and then Fly_In (Up * 1.5).Y < -0.7
                and then Fly_In (To_Right * 1.5).Z < -0.7);
         Check ("pods: a ship tows them until its target is in reach",
                Flock.Ships.Count (Before.Boid (1).Pods) = 3
                and then Before.Missile_Counts.Launched = 0);
         Check ("pods: and then launches the last one with its first wave",
                After.Boid (1).Pods
                = Flock.Ships.Pod_Set'[True, True, others => False]
                and then After.Missile_Counts.Launched
                         = Plain.Missile_Counts.Launched
                           + 2 * Flock.Missiles.Per_Pod);
         Check ("pods: these do not come from its launchers",
                After.Boid (1).Missiles = Plain.Boid (1).Missiles);
         Check ("pods: and the others a second apart",
                Flock.Ships.Count (Towing (3, 200.0, 13).Boid (1).Pods) = 1
                and then Flock.Ships.Count
                           (Towing (3, 200.0, 25).Boid (1).Pods) = 0
                and then Towing (3, 200.0, 40).Missile_Counts.Launched
                         = Plain.Missile_Counts.Launched
                           + 2 * 3 * Flock.Missiles.Per_Pod);
         Check ("pods: they make a ship slower",
                Close (Before.Boid (1).Ship.Acceleration
                       * (Waller.Mass + 300.0),
                       Plain.Boid (1).Ship.Acceleration * Waller.Mass,
                       1.0));
         Check ("pods: explosions destroy those that it still tows",
                Late.Pods_Lost > 0
                and then
                  (for some Blast of Late.Blasts =>
                     Blast.Kind in Flock.Worlds.Pod_Lost
                     and then Blast.Pod in 1 .. 20
                     and then not Late.Boid (Late.Find (Blast.Towed_By))
                                    .Pods (Blast.Pod)));
         Check ("pods: ships without bands do not tow them",
                Flock.Ships.Count
                  (Towing (3, 400.0, 1, Design (Flock.Ships.Kind_Trader))
                     .Boid (1).Pods) = 0);
      end Test_Pods;

      ------------------------
      -- Test_Concentration --
      ------------------------

      procedure Test_Concentration is

         type Launch_Times is array (Boid_Id range 1 .. 2) of Natural;

         procedure Fight
           (Concentrates : Boolean;
            Same_Target  : out Boolean;
            Launches     : out Launch_Times;
            Heading      : Vector_3 := To_Right);
         --  Two ships in a line against two others. Ship 1 is nearest to
         --  ship 3, and ship 2, with this Heading, to ship 4. Launches says
         --  in which step each of the first two sends its first wave, or zero
         --  if it does not in six seconds.

         -----------
         -- Fight --
         -----------

         procedure Fight
           (Concentrates : Boolean;
            Same_Target  : out Boolean;
            Launches     : out Launch_Times;
            Heading      : Vector_3 := To_Right)
         is
            Slow   : constant := 1.0E-6;
            Calm   : constant Flock.Worlds.Fighter_Type :=
                       (Keeps_Course => True,
                        Rolls_Away   => Flock.Worlds.Never,
                        others       => <>);
            Places : constant array (Boid_Id range 1 .. 4) of Vector_3 :=
                       [Zero, (-60.0, 0.0, 40.0),
                        (130.0, 0.0, 0.0), (60.0, 0.0, 220.0)];
            World  : Flock.Worlds.World_Type := Empty_World;
         begin
            for Id in Places'Range loop
               World.Add_Boid
                 (New_Boid (Id, Places (Id),
                            (if Id = 2 then Heading else To_Right) * Slow,
                            Team => (if Id <= 2 then 1 else 2)));
            end loop;
            World.Set_Ship (1, Waller, Flock.Boids.Newtonian);
            World.Set_Ship (2, Waller, Flock.Boids.Newtonian);
            World.Set_Fighters
              (1, (Calm with delta
                     Keeps_Line   => True,
                     Missiles     => Flock.Worlds.Fire_Early,
                     Concentrates => Concentrates));
            World.Set_Fighters (2, Calm);

            Launches := [others => 0];
            Same_Target := True;
            for Step in 1 .. 60 loop
               World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               exit when World.Boid_Count < 4;
               for Id in Launches'Range loop
                  if Launches (Id) = 0
                    and then World.Boid (World.Find (Id)).Missile_In > 0.0
                  then
                     Launches (Id) := Step;
                  end if;
               end loop;
               if Step = 1 then
                  Same_Target := World.Boid (1).Target = 3
                                 and then World.Boid (2).Target = 3;
               end if;
            end loop;
         end Fight;

         Further : constant Real :=
                     (Norm (Vector_3'(190.0, 0.0, -40.0)) - 130.0)
                     / Flock.Missiles.Max_Speed;
         --  How many seconds longer the missiles of ship 2 fly to ship 3

         Same    : Boolean;
         Times   : Launch_Times;
      begin
         Fight (True, Same, Times);
         Check ("concentrated fire: a line attacks one target", Same);
         Check ("concentrated fire: the nearest ship launches last, so that"
                & " the waves arrive together",
                Times (2) = 1
                and then abs (Real (Times (1) - Times (2)) * 0.1 - Further)
                         <= 0.1);
         Fight (False, Same, Times);
         Check ("concentrated fire: without it, each ship has its own target"
                & " and launches at once",
                not Same and then Times = [1, 1]);
         Fight (True, Same, Times, Heading => Up);
         Check ("concentrated fire: a ship waits five seconds at most for one"
                & " that shows its target a band",
                Times (1) in 50 .. 52 and then Times (2) = 0);
      end Test_Concentration;

      ----------------------------
      -- Test_Missiles_At_Bands --
      ----------------------------

      procedure Test_Missiles_At_Bands is

         function Attack
           (From   : Vector_3;
            Charge : Real;
            Count  : Positive := 1)
            return Flock.Worlds.World_Type;
         --  What is left once a Cobra has fired this many missiles From there
         --  at a ship of the wall that cannot shoot. Each wall can take twice
         --  this Charge, and does not come back.

         ------------
         -- Attack --
         ------------

         function Attack
           (From   : Vector_3;
            Charge : Real;
            Count  : Positive := 1)
            return Flock.Worlds.World_Type
         is
            Slow  : constant := 1.0E-6;
            Parts : Part_Array := Waller.Parts;
         begin
            for Part of Parts loop
               if Part.Kind = Weapon then
                  Part.Worn := Part.Strength;
               elsif Part.Kind = Band_Drive then
                  Part.Bands := Flock.Builds.Bands.Full (Charge, 0.0);
               end if;
            end loop;

            return World : Flock.Worlds.World_Type := Empty_World do
               World.Add_Boid (New_Boid (1, Zero, Ahead * Slow));
               World.Add_Boid
                 (New_Boid (2, From, -Normalise (From) * Slow, Team => 2));
               World.Set_Ship (1, Create (Kind_Capital_Ship, Parts),
                               Flock.Boids.Newtonian);
               World.Set_Ship
                 (2, Elite.Cobra_Mark_III, Flock.Boids.Newtonian);
               World.Set_Fighters (1);
               World.Set_Fighters
                 (2, (Missiles => Flock.Worlds.Fire_Early, Sight => 500.0,
                      others   => <>));
               for Step in 1 .. 400 loop
                  World.Step ([1 .. World.Boid_Count => Zero], 0.1);
                  exit when World.Missile_Counts.Hit
                    + World.Missile_Counts.Stopped = Count;
               end loop;
            end return;
         end Attack;

         From_Side : constant Flock.Worlds.World_Type :=
                       Attack (To_Right * 200.0, 1_500.0);
         From_Bow  : constant Flock.Worlds.World_Type :=
                       Attack (Ahead * 200.0, 1_500.0);
         Empty     : constant Flock.Worlds.World_Type :=
                       Attack (To_Right * 200.0, 0.0);
         Weak      : constant Flock.Worlds.World_Type :=
                       Attack (To_Right * 200.0, 50.0, Count => 2);

         function Hits_And_Stops
           (World         : Flock.Worlds.World_Type;
            Hits, Stopped : Natural)
            return Boolean
         is (World.Missile_Counts.Hit = Hits
             and then World.Missile_Counts.Stopped = Stopped);
      begin
         Check ("bands: a missile explodes on the wall",
                Hits_And_Stops (From_Side, 0, 1)
                and then From_Side.Blasts.Last_Element.Stopped_By = 1
                and then Close
                  (From_Side.Blasts.Last_Element.Position.Z,
                   Sheets.Wall_Place * 2.0 * Waller.Performance.Radius,
                   0.01));
         Check ("bands: which takes the damage, and not the ship",
                From_Side.Boid (1).Condition = 1.0
                and then From_Side.Boid (1).Ship.Walls (Right_Side)
                         in 0.8 .. 0.99
                and then From_Side.Boid (1).Ship.Walls (Left_Side) = 1.0
                and then From_Side.Part_Conditions (1)
                         = Attack (To_Right * 200.0, 1.0E6)
                             .Part_Conditions (1));
         Check ("bands: a missile through the open bow reaches the hull",
                Hits_And_Stops (From_Bow, 1, 0)
                and then From_Bow.Blasts.Last_Element.Stopped_By = 0
                and then From_Bow.Boid (1).Condition < 1.0);
         Check ("bands: so does one through an empty wall",
                Hits_And_Stops (Empty, 1, 0)
                and then Empty.Boid (1).Condition < 1.0);
         Check ("bands: a weak wall stops one missile, but not the next",
                Hits_And_Stops (Weak, 1, 1)
                and then Weak.Boid (1).Ship.Walls (Right_Side) = 0.0);
      end Test_Missiles_At_Bands;

      -----------------
      -- Test_Sheets --
      -----------------

      procedure Test_Sheets is
         Ship : Performance_Type := Waller.Performance;
         Half : constant Real := Ship.Radius;

         function Meets
           (From, To : Vector_3;
            Sheet    : Ship_Face)
            return Boolean;
         --  Whether this is the first sheet on the way. Bow stands for none.

         -----------
         -- Meets --
         -----------

         function Meets
           (From, To : Vector_3;
            Sheet    : Ship_Face)
            return Boolean
         is
            Way : constant Sheets.Crossing_Type :=
                    Sheets.First_Crossing (Ship, From * Half, To * Half);
         begin
            return (if Way.Exists then Way.Sheet = Sheet
                    else Sheet = Bow);
         end Meets;

      begin
         Check ("bands: sheets stop what comes from their side",
                Meets (Up * 3.0, Zero, Top)
                and then Meets (-Up * 3.0, Zero, Bottom)
                and then Meets (To_Right * 3.0, Zero, Right_Side)
                and then Meets (-To_Right * 3.0, Zero, Left_Side));
         Check ("bands: a wall lets out what is inside, and a band does not",
                Meets (Zero, To_Right * 3.0, Bow)
                and then Meets (Zero, Up * 3.0, Top));
         Check ("bands: the ends are open",
                Meets (Ahead * 3.0, Zero, Bow)
                and then Meets (-Ahead * 3.0, Zero, Bow));
         Check ("bands: there is nothing past the edges",
                Meets ((1.3, 3.0, 0.0), (1.3, 0.0, 0.0), Bow)
                and then Meets ((0.0, 3.0, 1.0), (0.0, 0.0, 1.0), Bow)
                and then Meets ((1.2, 3.0, 0.9), (1.2, 0.0, 0.9), Top));
         Check ("bands: the first one on the way stops it",
                Meets ((0.0, 1.0, 0.8), Zero, Top)
                and then Meets ((0.0, 0.5, 2.0), Zero, Right_Side));
         Check ("bands: inside is between all four",
                Sheets.Is_Inside (Ship, Zero)
                and then not Sheets.Is_Inside (Ship, Up * Half)
                and then not Sheets.Is_Inside (Ship, To_Right * Half)
                and then not Sheets.Is_Inside (Ship, Ahead * 1.3 * Half));
         Ship.Walls (Right_Side) := 0.0;
         Check ("bands: an empty wall stops nothing",
                Meets (To_Right * 3.0, Zero, Bow)
                and then Meets (-To_Right * 3.0, Zero, Left_Side));
         Ship.Has_Bands := False;
         Check ("bands: without a drive there are none",
                Meets (Up * 3.0, Zero, Bow)
                and then not Sheets.Is_Inside (Ship, Zero));
      end Test_Sheets;

      Fixed : constant Flock.Worlds.Fighter_Type :=
                (Keeps_Course => True, Missiles => Flock.Worlds.Fire_Early,
                 others => <>);
      Free  : constant Flock.Worlds.Fighter_Type :=
                (Shows_Best_Side => True, Rolls_Away => Flock.Worlds.Never,
                 others => <>);
      Quick : constant Flock.Worlds.Fighter_Type :=
                (Free with delta Rolls_Away => Flock.Worlds.From_Waves,
                                 Missiles   => Flock.Worlds.Fire_Early);
      Slow  : constant Flock.Worlds.Fighter_Type :=
                (Quick with delta Rolls_Away => Flock.Worlds.Never);
      Shy   : constant Flock.Worlds.Fighter_Type :=
                (Free with delta Rolls_Away => Flock.Worlds.With_Weak_Walls);
   begin
      Check ("bands: a direction belongs to one of six faces",
             Face_Toward (Ahead) = Bow
             and then Face_Toward (-Ahead) = Stern
             and then Face_Toward (Up) = Top
             and then Face_Toward (-Up) = Bottom
             and then Face_Toward (-To_Right) = Left_Side
             and then Face_Toward (Normalise ((1.0, 0.1, 0.8))) = Right_Side);
      Check ("bands: every face looks its own way",
             (for all Face in Ship_Face => Face_Toward (Outward (Face))
                                           = Face));

      declare
         Level : constant Attitude_Type := (others => <>);
         Way   : constant Vector_3 := Normalise ((0.2, 0.7, -0.4));
         Angle : constant Real := Roll_To_Show (Level, Way, Right_Side);
         Half  : Attitude_Type := Level;
      begin
         --  Rolling to the right by an angle turns Up this way
         Half.Up := Up * Real_Functions.Cos (Angle)
           + Right (Level) * Real_Functions.Sin (Angle);
         Check ("bands: rolling turns a side to the enemy",
                Close (To_Ship (Half, Way).Y, 0.0, 1.0E-9)
                and then To_Ship (Half, Way).Z > 0.0);
         Check ("bands: a ship turns square to the enemy",
                Close (Dot (Broadside_On (Level, Way, Zero), Way), 0.0,
                       1.0E-9)
                and then Broadside_On (Level, Ahead, Up) = Up);
      end;

      Check ("bands: nothing gets through the top or the bottom",
             After ([Beam_From (Up, 1.0E6), Beam_From (-Up, 1.0E6)]).Parts
             = Waller.Parts);
      Check ("bands: a wall takes damage first",
             After ([Beam_From (To_Right)]).Condition = 1.0
             and then After ([Beam_From (To_Right)]).Performance.Walls
                      (Left_Side) = 1.0
             and then Close
               (After ([Beam_From (To_Right)]).Performance.Walls (Right_Side),
                8.0 / 9.0, 1.0E-9));
      Check ("bands: a missile wears it down three times as much",
             Close
               (After ([(Beam_From (To_Right) with delta Kind => Blast)])
                  .Performance.Walls (Right_Side),
                2.0 / 3.0, 1.0E-9));
      Check ("bands: but not without end",
             After ([1 .. 8 => Beam_From (To_Right)]).Condition = 1.0
             and then After ([1 .. 11 => Beam_From (To_Right)]).Condition
                      < 1.0);
      Check ("bands: the bow and the stern are open",
             After ([Beam_From (Ahead)]).Condition < 1.0
             and then After ([Beam_From (-Ahead)]).Condition < 1.0);
      declare
         Build : Modular_Build := Without_Drives;
      begin
         Check ("bands: they are gone with the drives",
                Waller.Has_Bands and then not Build.Has_Bands
                and then not Build.Performance.Has_Bands
                and then not Build.Can_Stop (Beam_From (Up)));
         Build.Take_Damage ([Beam_From (Up)]);
         Check ("bands: and then the top is open too", Build.Condition < 1.0);
         Build := After ([Beam_From (To_Right)]);
         Build.Recover (1.0);
         Check ("bands: walls come back slowly",
                Build.Performance.Walls (Right_Side) in 0.889 .. 0.902);
      end;
      Check ("bands: they need fuel",
             not Waller.With_Fuel (0.0).Performance.Has_Bands);

      declare
         Ship  : constant Performance_Type := Waller.Performance;
         Level : constant Attitude_Type := (others => <>);

         function Bearing (Way : Vector_3) return Natural
         is ([for Laser of Ship.Weapons (1 .. Ship.Weapon_Count) =>
                (if Turret_Covers (Laser, Level, Way) then 1 else 0)]'Reduce
             ("+", 0));
      begin
         Check ("bands: a broadside is much stronger than the bow",
                Bearing (To_Right) = 9 and then Bearing (-To_Right) = 9
                and then Bearing (Ahead) = 2);
         Check ("bands: and nothing can be fired through a band",
                Bearing (Up) = 0
                and then Bearing (Normalise ((0.0, 1.0, 0.9))) = 0);
      end;

      --  Crossing the T: one ship has its bow to the broadside of the other
      declare
         Crossed  : constant Flock.Worlds.World_Type :=
                      Duel (-Ahead, 1_000, Fixed);
         Parallel : constant Flock.Worlds.World_Type :=
                      Duel (To_Right, Crossed.Step_Count, Fixed);
      begin
         Ada.Text_IO.Put_Line
           ("     crossed after" & Crossed.Time'Image & " s:"
            & Condition (Crossed, 1)'Image & Condition (Crossed, 2)'Image
            & ", parallel:" & Condition (Parallel, 1)'Image
            & Condition (Parallel, 2)'Image);
         Check ("bands: crossing in front of an enemy destroys it for free",
                Condition (Crossed, 1) > 0.95
                and then Condition (Crossed, 2) = 0.0);
         Check ("bands: side by side, both are damaged by then",
                Condition (Parallel, 1) in 0.05 .. 0.9
                and then Condition (Parallel, 2) in 0.05 .. 0.9);
      end;

      declare
         World : constant Flock.Worlds.World_Type := Duel (-Ahead, 100, Free);
      begin
         Check ("bands: free to turn, a crossed ship turns its side too",
                abs World.Boid (1).Attitude.Forward.X < 0.01
                and then World.Boid (2).Attitude.Forward.X > -0.7
                and then (for all Boid of World.Boids =>
                            abs Boid.Attitude.Up.X < 0.01));
         Check ("bands: slowly, because its thrusters are damaged",
                World.Boid (2).Ship.Yaw_Acceleration
                < 0.8 * World.Boid (1).Ship.Yaw_Acceleration);
         Check ("bands: with weak walls they hide behind a band",
                Ever_Hides (Shy));
         Check ("bands: but only if their pilots roll away",
                not Ever_Hides (Free));
      end;

      declare
         World   : Flock.Worlds.World_Type := Duel (To_Right, 0, Quick);
         Before  : Natural := 0;
         Rolled  : Natural := 0;
         Back_At : Real := Real'Last;
         --  Steps before ship 1 rolls and while a band faces the enemy, and
         --  when it shows its side again
      begin
         for Step in 1 .. 95 loop
            World.Step ([1 .. 2 => Zero], 0.1);
            if abs World.Boid (1).Attitude.Up.X > 0.7 then
               Rolled := @ + 1;
            elsif Rolled = 0 then
               Before := @ + 1;
            elsif abs World.Boid (1).Attitude.Up.X < 0.1 then
               Back_At := Real'Min (@, World.Time);
            end if;
         end loop;
         Check ("bands: a pilot rolls a band towards a wave",
                Before > 10 and then Rolled in 3 .. 15);
         Check ("bands: and then back to fire",
                World.Boid (1).Last_Shot > Back_At);
         Check ("bands: which saves the walls",
                World.Boid (1).Ship.Walls (Left_Side)
                > Duel (To_Right, 95, Slow).Boid (1).Ship.Walls (Left_Side)
                  + 0.1);
      end;

      declare
         function Most_Square
           (Habits : Flock.Worlds.Fighter_Type)
            return Real;
         --  Ship 2 flees with its stern to ship 1, and its engine at full
         --  power. This is how far it turns a side to the first wave, from
         --  one for not at all to zero for square to it.

         -----------------
         -- Most_Square --
         -----------------

         function Most_Square
           (Habits : Flock.Worlds.Fighter_Type)
            return Real
         is
            World : Flock.Worlds.World_Type := Duel (Ahead, 0, Habits);
         begin
            return Least : Real := 1.0 do
               for Step in 1 .. 60 loop
                  World.Step
                    ([Zero, Ahead * World.Boid (2).Max_Thrust], 0.1);
                  Least :=
                    Real'Min (@, abs World.Boid (2).Attitude.Forward.X);
               end loop;
            end return;
         end Most_Square;

      begin
         Check ("bands: a fleeing ship turns a side to a wave",
                Most_Square (Quick) < 0.9);
         Check ("bands: but not if its pilot does not care",
                Most_Square (Slow) > 0.99);
      end;

      declare
         Parts  : Part_Array := Waller.Parts;
         Counts : Flock.Worlds.Missile_Counts_Type;
      begin
         for Part of Parts loop
            if Part.Kind = Weapon then
               Part.Worn := Part.Strength;
            end if;
         end loop;
         Counts :=
           Duel (To_Right, 90, Fixed, Create (Kind_Capital_Ship, Parts))
             .Missile_Counts;
         Check ("bands: the missiles of a wave do not destroy each other",
                Counts.Launched = 16
                and then Counts.Hit + Counts.Stopped = 16);
      end;

      declare
         Sniper : constant Modular_Build :=
                    Flock.Builds.Modular.Files.Read
                      (Folder & "missile-ship.ship");

         function Closing (Ship : Modular_Build) return Real;
         --  How hard it tries to get closer from 130 m

         -------------
         -- Closing --
         -------------

         function Closing (Ship : Modular_Build) return Real is
            World : constant Flock.Worlds.World_Type :=
                      Duel (To_Right, 1, Free, Ship);
         begin
            return Dot
              (Flock.Behaviours.Attacking.Attacking_Behaviour'
                 (Share         => 1.0,
                  Patrol_Speed  => 5.0,
                  Stand_Off     => 10.0,
                  Break_Off     => 20.0,
                  Response_Time => 2.0,
                  Steady_Time   => 4.0,
                  others        => <>).Force (World.Boid (1), Zero, World),
               Ahead) / World.Boid (1).Mass;
         end Closing;

      begin
         Check ("bands: a missile ship has power for all of its parts",
                Sniper.Power = 1.0);
         Check ("bands: it fights from further away",
                Sniper.Performance.Fights_At = 200.0
                and then Waller.Performance.Fights_At = 0.0
                and then Closing (Waller) > 0.1
                and then abs Closing (Sniper) < 0.01);
         declare
            Bold    : constant Flock.Worlds.Fighter_Type :=
                        (Quick with delta Closes_In => True);
            Before  : constant Flock.Worlds.World_Type :=
                        Duel (To_Right, 1, Bold, Sniper);
            After   : constant Flock.Worlds.World_Type :=
                        Duel (To_Right, 900, Bold, Sniper);
            Patient : constant Flock.Worlds.World_Type :=
                        Duel (To_Right, 900, Quick, Sniper);
         begin
            Check ("closing in: not before the missiles have had a chance",
                   not Before.Is_Closing_In (1)
                   and then Before.Fights_At (Before.Boid (1)) = 200.0);
            Check ("closing in: when hardly any missiles hit",
                   After.Is_Closing_In (1)
                   and then After.Fights_At (After.Boid (1)) = 0.0);
            Check ("closing in: only if that is the habit of the team",
                   not Patient.Is_Closing_In (1)
                   and then Patient.Fights_At (Patient.Boid (1)) = 200.0);
         end;
         Check ("bands: and launches twice as many missiles",
                Duel (To_Right, 1, Fixed, Sniper).Missile_Counts.Launched
                = 32);
      end;

      declare
         World : constant Flock.Worlds.World_Type :=
                   Duel (To_Right, 1, Fixed);
      begin
         Check ("bands: eight missiles leave the side at once",
                World.Missile_Counts.Launched = 16
                and then World.Boid (1).Missiles = Waller.Missiles - 8);
         Check ("bands: spread out along the ship",
                (for all I in 1 .. World.Missile_Count =>
                   (for all J in 1 .. I - 1 =>
                      Norm (World.Missile (I).Position
                            - World.Missile (J).Position) > 5.0)));
         Check ("bands: point defence stops some of them, but not all",
                Duel (To_Right, 100, Fixed).Missile_Counts.Shot_Down
                  in 2 .. 14
                and then Duel (To_Right, 100, Fixed).Missile_Counts.Stopped
                         > 0);
      end;

      Test_Sheets;
      Test_Lance;
      Test_Pods;
      Test_Concentration;
      Test_Missiles_At_Bands;
   end Test_Bands;

   --------------------------------
   -- Test_Large_Ships_And_Rocks --
   --------------------------------

   procedure Test_Large_Ships_And_Rocks is
      use Flock.Builds.Modular;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");
      Waller : constant Modular_Build :=
                 Flock.Builds.Modular.Files.Read
                   (Folder & "ship-of-the-wall.ship");

      function Start
        (Rock  : Vector_3;
         Speed : Real;
         Build : Flock.Builds.Build_Interface'Class := Waller;
         Mu    : Non_Negative_Real                  := 0.0)
         return Flock.Worlds.World_Type;
      --  A ship at the origin that moves along X, and a rock

      function Way (World : Flock.Worlds.World_Type) return Vector_3
      is (World.Way_From_Rock (World.Boid (1)));

      function Survives (World : Flock.Worlds.World_Type) return Boolean;
      --  Whether the ship does not crash in 100 seconds, while it also wants
      --  to turn its side to an enemy that is too far away to hurt it

      function Between
        (Further : Real;
         Speed   : Real)
         return Flock.Worlds.World_Type;
      --  The same with a rock on each side, one of them this much Further

      -------------
      -- Between --
      -------------

      function Between
        (Further : Real;
         Speed   : Real)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type :=
           Start ((170.0, 30.0, 0.0), Speed)
         do
            World.Add_Obstacle
              ((Id       => 2,
                Position => (170.0 + Further, -28.0, 5.0),
                Radius   => 12.0,
                others   => <>));
         end return;
      end Between;

      -----------
      -- Start --
      -----------

      function Start
        (Rock  : Vector_3;
         Speed : Real;
         Build : Flock.Builds.Build_Interface'Class := Waller;
         Mu    : Non_Negative_Real                  := 0.0)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, (Speed, 0.0, 0.0)));
            World.Set_Ship (1, Build, Flock.Boids.Newtonian);
            World.Add_Obstacle
              ((Id       => 1,
                Position => Rock,
                Radius   => 12.0,
                Mu       => Mu,
                others   => <>));
         end return;
      end Start;

      --------------
      -- Survives --
      --------------

      function Survives (World : Flock.Worlds.World_Type) return Boolean is
         Now    : Flock.Worlds.World_Type := World;
         Teams  : Flock.Behaviours.Team_Behaviours;
         Habits : constant Flock.Worlds.Fighter_Type :=
                    (Shows_Best_Side => True, others => <>);
      begin
         Now.Add_Boid (New_Boid (2, (0.0, 0.0, 240.0), Team => 2));
         Now.Set_Ship (2, Waller, Flock.Boids.Newtonian);
         Now.Set_Fighters (1, Habits);
         Now.Set_Fighters (2, Habits);
         declare
            List : Flock.Behaviours.Behaviour_List;
         begin
            List.Append
              (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
                 (Look_Ahead => 10.0, Clearance => 5.0),
               Weight => 2.0);
            Teams.Set_Team (1, List);
         end;
         for Step in 1 .. 1_000 loop
            Flock.Simulation.Step (Now, Teams, Time_Step => 0.1);
         end loop;
         return Now.Lost_Count = 0 and then Now.Contains (1);
      end Survives;

      Near : constant Vector_3 := (80.0, 10.0, 0.0);

   begin
      Check ("rocks: a large ship has to turn away when it gets near",
             Dot (Way (Start (Near, 4.0)), Near) < 0.0);
      Check ("rocks: not when it is still far away",
             Way (Start ((250.0, 10.0, 0.0), 4.0)) = Zero);
      Check ("rocks: nor when it passes, or moves away",
             Way (Start ((80.0, 60.0, 0.0), 4.0)) = Zero
             and then Way (Start (-Near, 4.0)) = Zero);
      Check ("rocks: it brakes if it is slow, and passes if it is fast",
             Way (Start (Near, 2.0)).X < -0.9
             and then abs Way (Start ((150.0, 40.0, 0.0), 12.0)).X < 0.1);
      Check ("rocks: small ships and planets are left to others",
             Way (Start (Near, 4.0, Flock.Builds.Elite.Cobra_Mark_III))
             = Zero
             and then Way (Start (Near, 4.0, Mu => 100.0)) = Zero);
      Check ("rocks: a large ship does not crash at any speed or angle",
             (for all Speed in 1 .. 4 =>
                (for all Aside in 0 .. 4 =>
                   Survives
                     (Start ((170.0, Real (Aside) * 10.0, 3.0),
                             Real (Speed) * 2.0)))));

      --  Two rocks with too little room in between. A pilot who only looks at
      --  the most urgent one keeps turning back and forth.
      Check ("rocks: nor between two of them",
             (for all Speed in 1 .. 4 =>
                (for all Aside in 0 .. 3 =>
                   Survives
                     (Between (Real (Aside) * 10.0, Real (Speed) * 2.0)))));
   end Test_Large_Ships_And_Rocks;

   -------------------------
   -- Test_Line_Of_Battle --
   -------------------------

   procedure Test_Line_Of_Battle is
      use Flock.Builds.Modular;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");
      Waller : constant Modular_Build :=
                 Flock.Builds.Modular.Files.Read
                   (Folder & "ship-of-the-wall.ship");
      Teams  : Flock.Behaviours.Team_Behaviours;
      World  : Flock.Worlds.World_Type := Empty_World;

      function Depth return Real
      is (Real'Max (abs (World.Boid (1).Position.X
                         - World.Boid (2).Position.X),
                    abs (World.Boid (2).Position.X
                         - World.Boid (3).Position.X)));
      --  How far the ships are in front of each other

   begin
      World.Add_Boid (New_Boid (1, (0.0, 90.0, 0.0), (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, (-60.0, 0.0, 0.0), (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (3, (30.0, -80.0, 20.0), (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (4, (450.0, 0.0, 0.0), Team => 2));
      for Team in Team_Id range 1 .. 2 loop
         World.Set_Ship (Team, Waller, Flock.Boids.Newtonian);
      end loop;
      World.Set_Fighters
        (1, (Keeps_Line => True, Shows_Best_Side => True, others => <>));
      World.Set_Fighters (2);
      Teams.Set_Team
        (1, Flock.Scenarios.Fighter_Behaviours
              (Flock.Scenarios.Ship_Character
                   (Flock.Ships.Kind_Capital_Ship)));

      Check ("line: a ship on its own is not in one",
             not Flock.Worlds.Lines.Station (World, World.Boid (4), 30.0)
                   .Exists);
      declare
         First  : constant Flock.Worlds.Lines.Station_Type :=
                    Flock.Worlds.Lines.Station (World, World.Boid (1), 30.0);
         Second : constant Flock.Worlds.Lines.Station_Type :=
                    Flock.Worlds.Lines.Station (World, World.Boid (2), 30.0);
      begin
         Check ("line: it is square to the enemy",
                First.Exists and then Second.Exists
                and then Close (Dot (First.Heading, First.Way), 0.0, 1.0E-9));
         Check ("line: all point the same way",
                Close (First.Heading, Second.Heading, 1.0E-9));
         Check ("line: with room for each ship",
                Close (Norm (First.Place - Second.Place),
                       2.0 * World.Boid (1).Radius + 30.0, 1.0E-9));
      end;

      declare
         function Angle (World : Flock.Worlds.World_Type) return Real;
         --  The cosine of the angle between the two lines of team 1, as
         --  seen from the enemy

         Pincer : Flock.Worlds.World_Type := Empty_World;

         -----------
         -- Angle --
         -----------

         function Angle (World : Flock.Worlds.World_Type) return Real is
            Enemy : constant Vector_3 := World.Boid (5).Position;
            Odd   : constant Vector_3 :=
                      World.Boid (1).Position + World.Boid (3).Position;
            Even  : constant Vector_3 :=
                      World.Boid (2).Position + World.Boid (4).Position;
         begin
            return Dot (Normalise (Odd / 2.0 - Enemy),
                        Normalise (Even / 2.0 - Enemy));
         end Angle;

      begin
         for I in 1 .. 4 loop
            Pincer.Add_Boid
              (New_Boid (Boid_Id (I), (0.0, Real (I) * 90.0, 0.0),
                         (1.0, 0.0, 0.0)));
         end loop;
         Pincer.Add_Boid (New_Boid (5, (400.0, 225.0, 0.0), Team => 2));
         for Team in Team_Id range 1 .. 2 loop
            Pincer.Set_Ship (Team, Waller, Flock.Boids.Newtonian);
         end loop;
         Pincer.Set_Fighters
           (1, (Keeps_Line => True, Splits => True, Shows_Best_Side => True,
                others => <>));
         Pincer.Set_Fighters (2, (Keeps_Course => True, others => <>));
         declare
            use Flock.Worlds.Lines;
            Odd  : constant Station_Type := Station (Pincer,
                                                     Pincer.Boid (1), 30.0);
            Even : constant Station_Type := Station (Pincer,
                                                     Pincer.Boid (2), 30.0);
         begin
            Check ("pincer: the two lines swing in opposite directions",
                   Dot (Odd.Swing, Even.Swing) < -0.8);
            Check ("pincer: square to the enemy",
                   Close (Dot (Odd.Swing, Odd.Way), 0.0, 1.0E-9));
         end;
         Check ("pincer: they start side by side", Angle (Pincer) > 0.9);
         for Step in 1 .. 1_100 loop
            Flock.Simulation.Step (Pincer, Teams, Time_Step => 0.1);
            exit when Pincer.Boid_Count < 5;
         end loop;
         Check ("pincer: and end up on two sides of the enemy",
                Pincer.Boid_Count = 5 and then Angle (Pincer) < -0.2);
      end;

      Check ("line: the ships start 90 m in front of each other",
             Depth = 90.0);
      for Step in 1 .. 300 loop
         Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
      end loop;
      Ada.Text_IO.Put_Line ("     depth after 30 s:" & Depth'Image);
      Check ("line: and are soon beside each other", Depth < 30.0);
      Check ("line: without touching", World.Contact_Count = 0);
   end Test_Line_Of_Battle;

   ------------------
   -- Test_Designs --
   ------------------

   procedure Test_Designs is
      use Flock.Builds.Modular;
      use Flock.Builds.Modular.Files;
      use type Flock.Ships.Ship_Kind;

      LF    : constant Character := Ada.Characters.Latin_1.LF;
      CR_LF : constant String := Ada.Characters.Latin_1.CR & LF;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");

      Start  : constant String := "ship Test-boat 2" & LF;
      Hull   : constant String :=
                 "hull" & LF & "mass 10" & LF & "size 4 2 1" & LF
                 & "strength 50" & LF;
      --  Together these are the smallest design, with five lines

      function Same (File : String; Build : Modular_Build) return Boolean;

      function Message (Text : String) return String;
      --  What is wrong with a design, or nothing

      procedure Check_Message (Name, Text, Expected : String);

      -------------------
      -- Check_Message --
      -------------------

      procedure Check_Message (Name, Text, Expected : String) is
         Actual : constant String := Message (Text);
      begin
         Check ("a design is wrong: " & Name, Actual = Expected);
         if Actual /= Expected then
            Ada.Text_IO.Put_Line ("  " & Actual);
         end if;
      end Check_Message;

      -------------
      -- Message --
      -------------

      function Message (Text : String) return String is
      begin
         return Parse (Text, "boat").Name (1 .. 0);
      exception
         when E : Design_Error =>
            return Ada.Exceptions.Exception_Message (E);
      end Message;

      ----------
      -- Same --
      ----------

      function Same (File : String; Build : Modular_Build) return Boolean is
         Read_Build : constant Modular_Build := Read (Folder & File);
         Left       : constant Part_Array := Read_Build.Parts;
         Right      : constant Part_Array := Build.Parts;
      begin
         return Read_Build.Name = Build.Name
           and then Read_Build.Performance.Kind = Build.Performance.Kind
           and then Left'Length = Right'Length
           and then (for all I in Left'Range => Left (I) = Right (I));
      end Same;

   begin
      Check ("the file of the light fighter is the built-in design",
             Same ("light-fighter.ship", Design (Ships.Kind_Light_Fighter)));
      Check ("the file of the scout is the built-in design",
             Same ("scout.ship", Design (Ships.Kind_Scout)));
      Check ("the file of the trader is the built-in design",
             Same ("trader.ship", Design (Ships.Kind_Trader)));

      declare
         Gunboat : constant Modular_Build := Read (Folder & "gunboat.ship");
      begin
         Check ("a gunboat has power for all of its parts",
                Gunboat.Power = 1.0);
         Check ("a gunboat has shields",
                Gunboat.Shield_Conditions'Length = 2);
         Check ("the armour of a gunboat is in front of its hull",
                Gunboat.Toughness (Ships.Front)
                > 1.3 * Gunboat.Toughness (Ships.Back));
      end;

      declare
         Small : constant Modular_Build := Parse (Start & Hull, "boat");
         Part  : constant Part_Type := Small.Parts (1);
      begin
         Check ("the name of a design has lower case and underscores",
                Small.Name = "test_boat_2");
         Check ("sizes in a design are from side to side",
                Close (Part.Extent, (2.0, 1.0, 0.5)));
         Check ("a part is in the centre unless the design says otherwise",
                Close (Part.Position, Zero));
         Check ("a design may have comments, tabs and Windows line ends",
                Parse
                  ("# My boat" & CR_LF & "ship Test-boat 2  # small" & CR_LF
                   & CR_LF & "hull" & CR_LF
                   & Ada.Characters.Latin_1.HT & "mass"
                   & Ada.Characters.Latin_1.HT & "10" & CR_LF
                   & "size 4  2  1" & CR_LF & "strength 50", "boat") = Small);
         Check ("a design may start with a byte order mark",
                Parse
                  (Character'Val (16#EF#) & Character'Val (16#BB#)
                   & Character'Val (16#BF#) & Start & Hull, "boat") = Small);
      end;

      Check_Message
        ("no name", Hull,
         "boat: the design has no name: start it with a line such as"
         & " ""ship Patrol boat""");
      Check_Message ("no hull", Start, "boat: a ship needs a hull");
      Check_Message
        ("a name that is taken", "ship Viper" & LF & Hull,
         "boat: there already is a Viper, so choose another name");
      Check_Message
        ("a name with a quote", "ship ""X""" & LF & Hull,
         "boat:1: the name of a ship can only have letters, digits, spaces"
         & " and hyphens");
      Check_Message
        ("two names", Start & Start & Hull, "boat:2: ship is given twice");
      Check_Message
        ("an unknown ship to fly like", Start & "flown-like brick" & LF & Hull,
         "boat:2: flown-like must be light-fighter, scout, trader or"
         & " capital-ship");
      Check_Message
        ("a distance to fight at of nothing",
         Start & "fights-at 0" & LF & Hull,
         "boat:2: fights-at must be above zero");
      Check_Message
        ("a distance to fight at without bands",
         Start & "fights-at 200" & LF & Hull,
         "boat:2: fights-at is only for a ship with a band-drive");
      Check_Message
        ("two distances to fight at",
         Start & "fights-at 200" & LF & "fights-at 100" & LF & Hull,
         "boat:3: fights-at is given twice");
      Check_Message
        ("an unknown part", Start & "hulk" & LF,
         "boat:2: ""hulk"" is not a kind of part");
      Check_Message
        ("an unknown property", Start & Hull & "colour red",
         "boat:6: ""colour"" is not a part or a property of hull");
      Check_Message
        ("a property of another part", Start & Hull & "thrust 5",
         "boat:6: hull cannot have thrust");
      Check_Message
        ("a hangar for something else",
         Start & Hull & "hangar" & LF & "mass 5" & LF & "size 1 1 1" & LF
         & "strength 5" & LF & "fighters 2" & LF & "carries trader",
         "boat:11: carries must be light-fighter or scout");
      Check_Message
        ("half a fighter",
         Start & Hull & "hangar" & LF & "mass 5" & LF & "size 1 1 1" & LF
         & "strength 5" & LF & "fighters 2.5" & LF & "carries scout",
         "boat:10: fighters must be a whole number");
      Check_Message
        ("a property that is given twice", Start & Hull & "mass 5",
         "boat:6: mass is given twice");
      Check_Message
        ("a property that is left out",
         Start & Hull & "drive" & LF & "mass 5" & LF & "size 1 1 1" & LF
         & "strength 5",
         "boat:6: drive has no thrust");
      Check_Message
        ("no number", Start & "hull" & LF & "mass heavy" & LF
         & "size 1 1 1" & LF & "strength 5",
         "boat:3: mass must be a number, and not ""heavy""");
      Check_Message
        ("no mass", Start & "hull" & LF & "mass 0" & LF
         & "size 1 1 1" & LF & "strength 5",
         "boat:3: mass must be above zero");
      Check_Message
        ("a flat part", Start & "hull" & LF & "mass 1" & LF
         & "size 1 0 1" & LF & "strength 5",
         "boat:4: size must be above zero each way");
      Check_Message
        ("a size with two numbers", Start & "hull" & LF & "mass 1" & LF
         & "size 1 1" & LF & "strength 5",
         "boat:4: size needs three numbers");
      Check_Message
        ("armour without a percentage",
         Start & Hull & "armour" & LF & "mass 1" & LF & "size 1 1 1" & LF
         & "strength 5" & LF & "protection 0.2",
         "boat:10: protection must be a percentage, such as 20%");
      Check_Message
        ("armour that stops too much",
         Start & Hull & "armour" & LF & "mass 1" & LF & "size 1 1 1" & LF
         & "strength 5" & LF & "protection 120%",
         "boat:10: protection must be from 0% to 100%");

      declare
         Gun : constant String :=
                 "weapon" & LF & "mass 1" & LF & "size 1 1 1" & LF
                 & "strength 5" & LF & "damage 5" & LF & "reach 100" & LF
                 & "interval 1" & LF;
         Lance : constant String :=
                   "weapon" & LF & "mass 1" & LF & "size 1 1 1" & LF
                   & "strength 5" & LF & "reach 100" & LF
                   & "interval 1" & LF;
      begin
         Check_Message
           ("a turret that points nowhere",
            Start & Hull & Gun & "turret sideways",
            "boat:13: turret must be up, down, left, right, forward, back or"
            & " all-round");
         Check ("a design can have four weapons",
                Message (Start & Hull & Gun & Gun & Gun & Gun) = "");
         Check_Message
           ("33 weapons",
            Start & Hull & [for I in 1 .. 33 * Gun'Length =>
                              Gun (Gun'First + (I - 1) mod Gun'Length)],
            "boat: a ship can have at most 32 weapons");
         Check ("a turret can be for missiles only",
                Parse (Start & Hull & Gun & "turret up" & LF
                       & "targets missiles", "boat").Parts (2)
                  .Laser.Point_Defence);
         Check_Message
           ("a turret for something else",
            Start & Hull & Gun & "turret up" & LF & "targets asteroids",
            "boat:14: targets must be missiles or walls, or left out");
         Check ("a turret can be for walls only",
                Parse (Start & Hull & Lance & "turret up" & LF
                       & "targets walls", "boat").Parts (2)
                  .Laser.Breaks_Walls);
         Check_Message
           ("a weapon against walls with damage",
            Start & Hull & Gun & "turret up" & LF & "targets walls",
            "boat:10: a weapon against walls has no damage");
         Check_Message
           ("a weapon against walls that cannot turn",
            Start & Hull & Lance & "targets walls",
            "boat:12: only a turret can have targets");
         Check_Message
           ("point defence that cannot turn",
            Start & Hull & Gun & "targets missiles",
            "boat:13: only a turret can have targets");
      end;

      declare
         Tubes : constant String :=
                   "launcher" & LF & "mass 1" & LF & "size 1 1 1" & LF
                   & "strength 5" & LF & "missiles 9" & LF;
      begin
         Check_Message
           ("a launcher without tubes",
            Start & Hull & Tubes & "tubes 0" & LF & "face left",
            "boat:11: tubes must be above zero");
         Check_Message
           ("a launcher that faces nowhere",
            Start & Hull & Tubes & "tubes 2", "boat:6: launcher has no face");
         Check_Message
           ("a launcher that faces the wrong way",
            Start & Hull & Tubes & "tubes 2" & LF & "face port",
            "boat:12: face must be up, down, left, right, forward or back");
         Check_Message
           ("a band drive without walls",
            Start & Hull & "band-drive" & LF & "mass 1" & LF & "size 1 1 1"
            & LF & "strength 5" & LF & "thrust 9" & LF & "recharge 1",
            "boat:6: band-drive has no wall");
      end;

      declare
         use Flock.Cockpits;

         Seat    : constant String := Start & Hull & "cockpit" & LF;
         Plain   : constant Cockpit_Type :=
                     Parse (Start & Hull, "boat").Cockpit;
         Moved   : constant Cockpit_Type :=
                     Parse (Seat & "position 1 2 -3", "boat").Cockpit;
         Cockpit : constant Cockpit_Type :=
                     Parse (Start & "cockpit" & LF
                            & "centre markers" & LF
                            & "bottom-left speed   hull # comment" & LF
                            & Hull, "boat").Cockpit;
      begin
         Check ("a design does not need a cockpit",
                not Plain.Has_Position and then not Has_Layout (Plain)
                and then Plain.Frame = By_Size);
         Check ("a cockpit can have a canopy, a bridge or no frame",
                Parse (Seat & "frame canopy", "boat").Cockpit.Frame = Canopy
                and then Parse (Seat & "frame bridge", "boat").Cockpit.Frame
                         = Bridge
                and then Parse (Seat & "frame none", "boat").Cockpit.Frame
                         = None);
         Check_Message
           ("a cockpit with another frame", Seat & "frame by-size",
            "boat:7: frame must be canopy, bridge or none");
         Check ("a cockpit can have only a position",
                Moved.Has_Position and then not Has_Layout (Moved)
                and then Moved.Position = (1.0, 2.0, -3.0));
         Check ("a cockpit has its components in the order of the design",
                not Cockpit.Has_Position
                and then Cockpit.Layout (Bottom_Left).Last_Index = 2
                and then Cockpit.Layout (Bottom_Left) (1)
                         = Flock.Cockpits.Speed
                and then Cockpit.Layout (Bottom_Left) (2)
                         = Flock.Cockpits.Hull
                and then Cockpit.Layout (Centre) (1) = Markers
                and then Cockpit.Layout (Top).Is_Empty);
         Check ("a ship of the wall has its own cockpit",
                Has_Layout (Read (Folder & "ship-of-the-wall.ship").Cockpit));

         Check_Message
           ("a cockpit with something else", Seat & "top radio",
            "boat:7: a cockpit cannot have ""radio"", only crosshair,"
            & " markers, target, scanner, speed, engine, fuel, hull,"
            & " shields, walls, missiles, pods, damage and warnings");
         Check_Message
           ("a cockpit with two scanners",
            Seat & "top scanner" & LF & "left speed scanner",
            "boat:8: the cockpit already has scanner");
         Check_Message
           ("a crosshair in a corner", Seat & "top-left crosshair",
            "boat:7: crosshair can only be in the centre");
         Check_Message
           ("a scanner over the view", Seat & "centre crosshair scanner",
            "boat:7: only crosshair and markers can be in the centre");
         Check_Message
           ("a cockpit with a mass", Seat & "mass 1",
            "boat:7: cockpit cannot have mass");
         Check_Message
           ("a cockpit with an unknown place", Seat & "middle scanner",
            "boat:7: ""middle"" is not a part or a property of cockpit");
         Check_Message
           ("a hull with instruments", Start & "hull" & LF & "top scanner",
            "boat:3: hull cannot have top");
         Check_Message
           ("two cockpits", Seat & "cockpit",
            "boat:7: a ship can have only one cockpit");
      end;

      begin
         Check ("a design that is not there is a mistake",
                Read (Folder & "no-such.ship").Name = "" and then False);
      exception
         when Design_Error =>
            Check ("a design that is not there is a mistake", True);
      end;
   end Test_Designs;

   -------------------
   -- Test_Flocking --
   -------------------

   procedure Test_Flocking is
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Flocking_Behaviours;

      function Run
        (Seed  : Integer;
         Steps : Natural)
         return Flock.Worlds.World_Type;

      ---------
      -- Run --
      ---------

      function Run
        (Seed  : Integer;
         Steps : Natural)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type :=
           Flock.Scenarios.Random_Flock (50, 1, Seed)
         do
            for Step in 1 .. Steps loop
               Flock.Simulation.Step (World, Behaviours, 0.1);
            end loop;
         end return;
      end Run;

   begin
      for Seed in 1 .. 5 loop
         declare
            Before : constant Real :=
                       Flock.Metrics.Polarisation (Run (Seed, 0));
            World  : constant Flock.Worlds.World_Type := Run (Seed, 1_200);
            After  : constant Real := Flock.Metrics.Polarisation (World);
         begin
            Ada.Text_IO.Put_Line
              ("     seed" & Seed'Image & ": polarisation"
               & Before'Image & " ->" & After'Image
               & ", spread" & Flock.Metrics.Spread (World)'Image);
            Check ("a flock forms from seed" & Seed'Image,
                   Before < 0.4 and then After > 0.9);
            Check ("it neither scatters nor collapses, seed" & Seed'Image,
                   Flock.Metrics.Spread (World) in 5.0 .. 50.0);
         end;
      end loop;

      Check ("same seed, same result",
             Run (7, 50).Boids = Run (7, 50).Boids);
      Check ("different seed, different result",
             Run (7, 50).Boids /= Run (8, 50).Boids);
   end Test_Flocking;

   ----------------
   -- Test_Goals --
   ----------------

   procedure Test_Goals is
      Goals : constant Flock.Behaviours.Goals.Goal_Behaviour :=
                (Speed            => 8.0,
                 Slowing_Distance => 20.0,
                 Response_Time    => 2.0,
                 others           => <>);
      World : Flock.Worlds.World_Type := Empty_World;
      Route : Flock.Routes.Route_Type;

      function Force
        (Position : Vector_3;
         Velocity : Vector_3 := Zero;
         Team     : Team_Id  := 1)
         return Vector_3
      is (Goals.Force
            (New_Boid (1, Position, Velocity, Team, Mass => 2.0),
             Zero, World));

   begin
      Check ("no route, no force", Force (Zero) = Zero);
      Route.Waypoints.Append
        (Flock.Routes.Waypoint_Type'((100.0, 0.0, 0.0), 1.0, others => <>));
      World.Set_Route (1, Route);
      Check ("head for the goal", Close (Force (Zero), (8.0, 0.0, 0.0)));
      Check ("on course at full speed: coast",
             Close (Force (Zero, (8.0, 0.0, 0.0)), Zero));
      Check ("sideways speed is removed",
             Close (Force (Zero, (8.0, 3.0, 0.0)), (0.0, -3.0, 0.0)));
      Check ("slow down near the goal",
             Close (Force ((90.0, 0.0, 0.0), (4.0, 0.0, 0.0)), Zero));
      Check ("stop at the goal",
             Close (Force ((100.0, 0.0, 0.0), (1.0, 0.0, 0.0)),
                    (-1.0, 0.0, 0.0)));
      Check ("other teams do not follow the route",
             Force (Zero, Team => 2) = Zero);
   end Test_Goals;

   ---------------------
   -- Test_Grand_Tour --
   ---------------------

   procedure Test_Grand_Tour is
      Boid_Count : constant := 50;
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Tour_Behaviours;
   begin
      for Seed in 1 .. 3 loop
         declare
            World : Flock.Worlds.World_Type :=
                      Flock.Scenarios.Grand_Tour (Boid_Count, 1, Seed);
            Worst : Real := 0.0;
         begin
            for Step in 1 .. 3_000 loop
               Flock.Simulation.Step (World, Behaviours, 0.1);
               Worst := Real'Max (@, Flock.Metrics.Spread (World));
            end loop;
            Ada.Text_IO.Put_Line
              ("     seed" & Seed'Image & ": reached"
               & World.Reached_Count (1)'Image & " waypoints, lost"
               & World.Lost_Count'Image & ", largest spread" & Worst'Image);
            Check ("the flock completes a lap, seed" & Seed'Image,
                   World.Reached_Count (1)
                   > Flock.Scenarios.Tour_Waypoint_Count);
            Check ("at least 90% survive the tour, seed" & Seed'Image,
                   World.Boid_Count * 10 >= Boid_Count * 9);
            Check ("the flock stays together, seed" & Seed'Image,
                   Worst < 60.0);
         end;
      end loop;

      declare
         World : constant Flock.Worlds.World_Type :=
                   Flock.Scenarios.Grand_Tour (10, 5, 1);
      begin
         Check ("teams start with different waypoints",
                World.Goal (1).Position /= World.Goal (2).Position
                and then World.Goal (1).Position = World.Goal (5).Position);
      end;
   end Test_Grand_Tour;

   ------------------
   -- Test_Gravity --
   ------------------

   procedure Test_Gravity is
      Point     : Flock.Gravity.Point_Mass_Gravity;
      Uniform   : constant Flock.Gravity.Uniform_Gravity :=
                    (Field => (0.0, 0.0, -9.8));
      Obstacles : Obstacle_Vectors.Vector;
   begin
      Check ("no obstacles, no gravity",
             Point.Acceleration ((1.0, 2.0, 3.0), Obstacles) = Zero);
      Check ("uniform gravity",
             Uniform.Acceleration ((1.0, 2.0, 3.0), Obstacles)
             = (0.0, 0.0, -9.8));

      Obstacles.Append
        (Obstacle_Type'
           (Id     => 1,
            Radius => 2.0,
            Mu     => 100.0,
            others => <>));
      Check ("inverse square attraction",
             Close (Point.Acceleration ((10.0, 0.0, 0.0), Obstacles),
                    (-1.0, 0.0, 0.0)));
      Check ("linear inside the surface",
             Close (Point.Acceleration ((1.0, 0.0, 0.0), Obstacles),
                    (-12.5, 0.0, 0.0)));
      Check ("zero at the centre",
             Point.Acceleration (Zero, Obstacles) = Zero);

      Obstacles.Append
        (Obstacle_Type'
           (Id       => 2,
            Position => (20.0, 0.0, 0.0),
            Radius   => 2.0,
            Mu       => 100.0,
            others   => <>));
      Check ("equal masses cancel at the midpoint",
             Close (Point.Acceleration ((10.0, 0.0, 0.0), Obstacles), Zero));
   end Test_Gravity;

   ---------------
   -- Test_Hunt --
   ---------------

   --  Without alarm, between 32 and 36 of 60 prey are caught in each run

   Most_Caught : constant := 30 * Hunt_Runs;

   -----------------
   -- Test_Hiding --
   -----------------

   procedure Test_Hiding is

      function Fires
        (Rock_At : Vector_3;
         Hidden  : Boolean)
         return Boolean;
      --  Whether a Thargoid, whose laser needs no aiming, fires at a ship
      --  100 m along +X, with a rock of radius 10 in the world

      -----------
      -- Fires --
      -----------

      function Fires
        (Rock_At : Vector_3;
         Hidden  : Boolean)
         return Boolean
      is
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Obstacle
           ((Id => 1, Position => Rock_At, Radius => 10.0, others => <>));
         World.Add_Boid (New_Boid (1, Zero, Zero, 1));
         World.Add_Boid (New_Boid (2, (100.0, 0.0, 0.0), Zero, 2));
         for Team in Team_Id range 1 .. 2 loop
            World.Set_Fighters
              (Team, (Hidden_By_Obstacles => Hidden, others => <>));
            World.Set_Ship (Team, Elite.Thargoid);
         end loop;
         for Step in 1 .. 2 loop
            World.Step ([Zero, Zero], 0.1);
         end loop;
         return World.Boid (1).Last_Shot >= 0.0;
      end Fires;

   begin
      Check ("hiding: a fighter does not shoot through an obstacle",
             not Fires ((50.0, 0.0, 0.0), Hidden => True));
      Check ("hiding: or past its edge",
             not Fires ((50.0, 9.0, 0.0), Hidden => True));
      Check ("hiding: an obstacle to one side hides nothing",
             Fires ((50.0, 11.0, 0.0), Hidden => True));
      Check ("hiding: nor does one behind the enemy",
             Fires ((130.0, 0.0, 0.0), Hidden => True));
      Check ("hiding: nor does one behind the fighter",
             Fires ((-30.0, 0.0, 0.0), Hidden => True));
      Check ("hiding: a fighter that does not check wastes its shots",
             Fires ((50.0, 0.0, 0.0), Hidden => False));
   end Test_Hiding;

   procedure Test_Hunt is
      Total : constant Natural := Caught_In_Hunts (Alarm => True);
   begin
      Check ("hunters catch prey", Total > 10 * Hunt_Runs);
      Check ("spreading alarm saves prey", Total < Most_Caught);
   end Test_Hunt;

   -----------------------------
   -- Test_Hunt_Without_Alarm --
   -----------------------------

   procedure Test_Hunt_Without_Alarm is
   begin
      Check ("more prey are caught if alarm does not spread",
             Caught_In_Hunts (Alarm => False) > Most_Caught);
   end Test_Hunt_Without_Alarm;

   ------------------
   -- Test_Hunting --
   ------------------

   procedure Test_Hunting is
      Hunting : constant Flock.Behaviours.Hunting.Hunting_Behaviour :=
                  (Sight         => 50.0,
                   Pace          => (Share => 0.5, Free => 10.0),
                   Patrol_Speed  => 5.0,
                   Response_Time => 1.0);
      Fleeing : constant Flock.Behaviours.Fleeing.Fleeing_Behaviour :=
                  (Pace          => (Share => 0.5, Free => 10.0),
                   Response_Time => 2.0);
      Hunter  : constant Flock.Boids.Boid_Type :=
                  New_Boid (9, Zero, Team => 2);

      function Chase
        (Hunter : Flock.Boids.Boid_Type;
         Prey   : Vector_Array;
         Course : Vector_3 := Zero)
         return Vector_3;
      --  The force on Hunter, with prey at these positions moving at Course,
      --  another hunter close by, and a goal at +Z

      -----------
      -- Chase --
      -----------

      function Chase
        (Hunter : Flock.Boids.Boid_Type;
         Prey   : Vector_Array;
         Course : Vector_3 := Zero)
         return Vector_3
      is
         World : Flock.Worlds.World_Type := Empty_World;
         Lair  : Flock.Routes.Route_Type;
      begin
         Lair.Waypoints.Append
           (Flock.Routes.Waypoint_Type'
              (Position => (0.0, 0.0, 1_000.0), others => <>));
         World.Set_Route (2, Lair);
         World.Set_Hunters (2, (Reach => 1.0, Rest_Time => 5.0));
         World.Add_Boid (Hunter);
         World.Add_Boid (New_Boid (10, (0.0, 0.0, -3.0), Team => 2));
         for I in Prey'Range loop
            World.Add_Boid (New_Boid (Boid_Id (I), Prey (I), Course));
         end loop;
         return Hunting.Force (Hunter, Zero, World);
      end Chase;

      None : constant Vector_Array (1 .. 0) := [others => Zero];
   begin
      Check ("hunters chase the nearest prey",
             Close (Chase (Hunter, [(0.0, 40.0, 0.0), (-30.0, 0.0, 0.0)]),
                    (-10.0, 0.0, 0.0)));
      Check ("hunters aim ahead of their prey",
             Close (Chase (Hunter, [(30.0, 0.0, 0.0)], (0.0, 10.0, 0.0)),
                    Normalise ((1.0, 1.0, 0.0)) * 10.0, 1.0E-9));
      Check ("hunters without prey in sight go home",
             Close (Chase (Hunter, None), (0.0, 0.0, 1.0))
             and then Close (Chase (Hunter, [(51.0, 0.0, 0.0)]),
                             (0.0, 0.0, 1.0)));
      Check ("resting hunters go home",
             Close (Chase ((Hunter with delta Rest => 1.0),
                           [(30.0, 0.0, 0.0)]),
                    (0.0, 0.0, 1.0)));

      declare
         Prey  : constant Flock.Boids.Boid_Type :=
                   (New_Boid (1, (3.0, 0.0, 0.0))
                    with delta Alarm => 0.5, Threat => (1.0, 0.0, 0.0));
      begin
         Check ("alarmed prey flee from the threat",
                Close (Fleeing.Force (Prey, Zero, Empty_World),
                       (2.5, 0.0, 0.0)));
         Check ("calm prey do not flee",
                Fleeing.Force
                  ((Prey with delta Alarm => 0.0), Zero, Empty_World)
                = Zero);
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
         Still : constant Vector_Array (1 .. 4) := [others => Zero];
      begin
         World.Set_Hunters (2, (Reach => 1.0, Rest_Time => 0.35));
         World.Add_Boid ((New_Boid (1, (3.9, 0.0, 0.0))
                          with delta Radius => 1.0));
         World.Add_Boid ((Hunter with delta Radius => 2.0));
         World.Add_Boid ((New_Boid (2, (0.0, 3.8, 0.0))
                          with delta Radius => 1.0));
         World.Add_Boid ((New_Boid (3, (0.0, 0.0, 4.1))
                          with delta Radius => 1.0));
         World.Step (Still, 0.1);
         Check ("a hunter catches the nearest prey in reach, one at a time",
                World.Boid_Count = 3 and then not World.Contains (2)
                and then World.Caught.Last_Index = 1
                and then World.Caught.First_Element = 2
                and then World.Lost_Count = 0);
         for Step in 1 .. 4 loop
            World.Step (Still (1 .. 3), 0.1);
         end loop;
         Check ("a hunter rests before the next catch",
                World.Caught.Last_Index = 1);
         World.Step (Still (1 .. 3), 0.1);
         Check ("a rested hunter catches again, but only in reach",
                World.Contains (3) and then not World.Contains (1)
                and then World.Contains (9));
      end;
   end Test_Hunting;

   ------------------
   -- Test_Metrics --
   ------------------

   procedure Test_Metrics is
      World : Flock.Worlds.World_Type := Empty_World;
   begin
      Check ("metrics of an empty world",
             Flock.Metrics.Polarisation (World) = 0.0
             and then Flock.Metrics.Spread (World) = 0.0);
      World.Add_Boid (New_Boid (1, (-3.0, 0.0, 0.0), (1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (2, (3.0, 0.0, 0.0), (5.0, 0.0, 0.0)));
      Check ("polarisation ignores speed",
             Close (Flock.Metrics.Polarisation (World), 1.0));
      Check ("spread", Close (Flock.Metrics.Spread (World), 3.0));
      World.Add_Boid (New_Boid (3, Zero, (-1.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (4, Zero, (-1.0, 0.0, 0.0)));
      Check ("opposite directions cancel",
             Close (Flock.Metrics.Polarisation (World), 0.0));
      Check ("a chain of boids is one group",
             Flock.Metrics.Group_Count (World, 3.0) = 1);
      Check ("boids too far apart are separate groups",
             Flock.Metrics.Group_Count (World, 2.9) = 3);
      Check ("an empty world has no groups",
             Flock.Metrics.Group_Count (Empty_World, 1.0) = 0);
   end Test_Metrics;

   -------------------------
   -- Test_Modular_Battle --
   -------------------------

   procedure Test_Modular_Battle is
      use Flock.Builds.Modular;

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Design (Modular_Kind'Val
                    (Modular_Kind'Pos (Modular_Kind'First)
                     + Integer (Team) - 1)));

      Teams : Flock.Behaviours.Team_Behaviours;
      World : Flock.Worlds.World_Type := Flock.Scenarios.Battle ([8, 6, 4], 1);
      Both  : Boolean := False;
      --  Whether a ship has fired two weapons at the same time
   begin
      for Team in Team_Id range 1 .. 3 loop
         Teams.Set_Team
           (Team,
            Flock.Scenarios.Fighter_Behaviours
              (Flock.Scenarios.Ship_Character (Ship (Team).Performance.Kind)));
         World.Set_Fighters
           (Team, (Missiles => Flock.Worlds.Fire_Early, others => <>));
      end loop;
      Flock.Scenarios.Set_All_Ships (World, Flight'Access, Ship'Access);
      for Step in 1 .. 900 loop
         Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         Both := @
           or else (for some Boid of World.Boids =>
                      Boid.Shots (2).Time > 0.0
                      and then Boid.Shots (1).Time = Boid.Shots (2).Time);
      end loop;
      Check ("modular battle: ships are destroyed, and every one counts",
             World.Destroyed.Last_Index > 4
             and then World.Boid_Count + World.Lost_Count
                      + World.Destroyed.Last_Index = 18);
      Check ("modular battle: both turrets fire", Both);
      Check ("modular battle: scouts launch missiles",
             World.Missile_Counts.Launched > 0);
      Check ("modular battle: engines use fuel",
             (for all Boid of World.Boids =>
                Boid.Ship.Acceleration
                > Ship (Boid.Team).Performance.Acceleration
                or else (for some Condition of
                           World.Part_Conditions (Boid.Id) =>
                             Condition < 1.0)));
   end Test_Modular_Battle;

   -----------------------
   -- Test_Large_Battle --
   -----------------------

   procedure Test_Large_Battle is
      use Flock.Builds.Modular;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (if Team = 1
          then Flock.Builds.Modular.Files.Read (Folder & "cruiser.ship")
          else Design (Flock.Ships.Kind_Light_Fighter));

      Wins, Contacts, Most : Natural := 0;
   begin
      for Seed in 1 .. 3 loop
         declare
            Teams : Flock.Behaviours.Team_Behaviours;
            World : Flock.Worlds.World_Type :=
                      Flock.Scenarios.Battle ([1, 12], Seed);
         begin
            for Team in Team_Id range 1 .. 2 loop
               Teams.Set_Team
                 (Team,
                  Flock.Scenarios.Fighter_Behaviours
                    (Flock.Scenarios.Ship_Character
                         (Ship (Team).Performance.Kind)));
               World.Set_Fighters (Team, (Shows_Best_Side => True,
                                          others          => <>));
            end loop;
            Flock.Scenarios.Set_All_Ships (World, Flight'Access, Ship'Access);
            for Step in 1 .. 900 loop
               Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
               exit when not World.Has_Enemies;
               declare
                  Cruiser : constant Natural := World.Find (1);
                  Hits    : Flock.Worlds.Boid_Id_Vectors.Vector;
               begin
                  if Cruiser > 0 then
                     for Shot of World.Boid (Cruiser).Shots loop
                        if Shot.Hit > 0
                          and then Shot.Time > World.Time - 0.15
                          and then not Hits.Contains (Shot.Hit)
                        then
                           Hits.Append (Shot.Hit);
                        end if;
                     end loop;
                     Most := Natural'Max (@, Hits.Last_Index);
                  end if;
               end;
            end loop;
            if World.Contains (1) and then not World.Has_Enemies then
               Wins := @ + 1;
            end if;
            Contacts := @ + World.Contact_Count;
         end;
      end loop;
      Check ("large battle: a cruiser beats a dozen light fighters", Wins = 3);
      Check ("large battle: it fires at several of them at once", Most >= 3);
      Check ("large battle: they hardly touch it", Contacts <= 3);
   end Test_Large_Battle;

   ----------------------
   -- Test_Large_Ships --
   ----------------------

   procedure Test_Large_Ships is
      use Flock.Boids;
      use Flock.Builds.Modular;
      use Flock.Ships;

      Ahead : constant Vector_3 := (1.0, 0.0, 0.0);
      Up    : constant Vector_3 := (0.0, 1.0, 0.0);
      Side  : constant Vector_3 := (0.0, 0.0, 1.0);

      function Turret (X : Real) return Part_Type
      is (Kind => Weapon, Mass => 1.0, Position => (X, 2.2, 0.0),
          Extent => (0.2, 0.2, 0.2), Strength => 1.0,
          Laser => (Reach => 60.0, Damage => 1.0, Interval => 0.1,
                    Turret => True, Mount => Up, others => <>),
          others => <>);

      Hulls : constant Part_Array :=
                [(Kind => Hull, Mass => 1_000.0, Extent => (20.0, 2.0, 2.0),
                  Strength => 1.0E6, others => <>),
                 (Kind => Power_Plant, Mass => 1.0, Output => 1.0,
                  Extent => (0.1, 0.1, 0.1), Strength => 1.0E6,
                  others => <>),
                 (Kind => Sensors, Mass => 1.0, Sight => 200.0,
                  Extent => (0.1, 0.1, 0.1), Strength => 1.0E6,
                  others => <>),
                 (Kind => Cargo, Mass => 1.0, Position => (15.0, 0.0, 0.0),
                  Extent => (1.0, 1.0, 1.0), Strength => 1.0E6,
                  others => <>)];
      Bow   : constant := 4;
      --  The cargo

      Fighter : constant Modular_Build := Design (Kind_Light_Fighter);

      function New_World
        (Guns : Part_Array)
         return Flock.Worlds.World_Type;
      --  A ship 40 m long at the origin, pointing along +X

      function After_One_Step
        (World : Flock.Worlds.World_Type)
         return Flock.Worlds.World_Type;

      --------------------
      -- After_One_Step --
      --------------------

      function After_One_Step
        (World : Flock.Worlds.World_Type)
         return Flock.Worlds.World_Type is
      begin
         return Result : Flock.Worlds.World_Type := World do
            Result.Step ([1 .. World.Boid_Count => Zero], 0.1);
         end return;
      end After_One_Step;

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Guns : Part_Array)
         return Flock.Worlds.World_Type is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero));
            World.Set_Ship
              (1, Create (Kind_Capital_Ship, Hulls & Guns),
               Flock.Boids.Newtonian);
         end return;
      end New_World;

      World : Flock.Worlds.World_Type := New_World ([]);
      Ship  : constant Boid_Type := World.Boid (1);
      Line  : Segment_Type;
   begin
      Line := Shortest_Between ((-Ahead, Ahead), (Up - Side, Up + Side));
      Check ("segments: two that cross are nearest where they do",
             Close (Line.Start, Zero) and then Close (Line.Finish, Up));
      Line := Shortest_Between ((-Ahead, Ahead), (Ahead * 3.0, Ahead * 9.0));
      Check ("segments: two in line are nearest at their ends",
             Close (Line.Start, Ahead)
             and then Close (Line.Finish, Ahead * 3.0));
      Line := Shortest_Between ((-Ahead, Ahead), (Up - Ahead, Up + Ahead));
      Check ("segments: parallel ones are the same distance everywhere",
             Close (Norm (Line.Finish - Line.Start), 1.0));
      Line := Shortest_Between ((Up, Up), (-Ahead, Ahead));
      Check ("segments: one can be a point",
             Close (Line.Start, Up) and then Close (Line.Finish, Zero));

      Check ("large ships: a long ship has a keel and sides",
             Is_Large (Ship.Ship)
             and then Close (Ship.Ship.Keel, 18.0)
             and then Close (Girth (Ship), 2.0));
      Check ("large ships: a trader is not one",
             not Is_Large (Design (Kind_Trader).Performance));
      Check ("large ships: pilots aim at the nearest part of the keel",
             Close (Nearest_Point (Ship, (10.0, 50.0, 0.0)), Ahead * 10.0)
             and then Close (Nearest_Point (Ship, (30.0, 50.0, 0.0)),
                             Ahead * 18.0));
      declare
         Other : Boid_Type := New_Boid (2, (-10.0, 5.0, 30.0));
      begin
         Check ("large ships: distance is from the nearest part",
                Close (Offset (Ship, Other), (0.0, 5.0, 30.0)));
         Other.Velocity := (5.0, 0.0, -10.0);
         Check ("large ships: pilots look at where they will be closest",
                Close (Closest_Offset (Ship, Other, 4.0).X, -15.0,
                       Tolerance => 3.0));
      end;

      World.Add_Boid (New_Boid (2, (0.0, 0.0, 6.0), Team => 2));
      World.Set_Ship (2, Fighter, Flock.Boids.Newtonian);
      Check ("large ships: there is room beside one",
             After_One_Step (World).Contact_Count = 0);
      World := New_World ([]);
      World.Add_Boid (New_Boid (2, (17.0, 0.0, 2.5), Team => 2));
      World.Set_Ship (2, Fighter, Flock.Boids.Newtonian);
      Check ("large ships: but not at its bow",
             After_One_Step (World).Contact_Count = 1);

      World := New_World ([]);
      World.Add_Obstacle
        ((Id => 1, Position => (0.0, 0.0, 9.0), Radius => 5.0, others => <>));
      Check ("large ships: a rock beside one does no harm",
             After_One_Step (World).Lost_Count = 0);
      World.Add_Obstacle
        ((Id => 2, Position => (24.0, 0.0, 0.0), Radius => 5.0,
          others => <>));
      Check ("large ships: one can hit a rock with its bow",
             After_One_Step (World).Lost_Count = 1);

      declare
         Escort : constant Flock.Behaviours.Escorting.Escorting_Behaviour :=
                    (Team => 3, Distance => 30.0,
                     Pace => (Share => 0.5, Free => 6.0),
                     Response_Time => 1.0, Lead => 60.0);
      begin
         World := New_World
           ([Turret (0.0),
             (Kind => Drive, Mass => 1.0, Thrust => 1_000.0,
              Extent => (0.1, 0.1, 0.1), Strength => 1.0E6,
              others => <>),
             (Kind => Fuel_Tank, Mass => 1.0, Capacity => 100.0,
              Fuel => 100.0, Extent => (0.1, 0.1, 0.1),
              Strength => 1.0E6, others => <>)]);
         --  Without a gun it would flee, and without fuel it cannot lead
         World.Add_Boid (New_Boid (2, (0.0, 90.0, 0.0), Team => 2));
         World.Set_Ship (2, Fighter, Flock.Boids.Newtonian);
         World.Add_Boid
           ((New_Boid (3, Side * 50.0, Team => 3)
             with delta Velocity => Up));
         World.Set_Fighters (1);
         World.Set_Fighters (2);
         World := After_One_Step (World);
         Check ("large ships: it has a target",
                World.Boid (1).Target = 2);
         Check ("large ships: as an escort it flies ahead of the others",
                Escort.Force (World.Boid (1), Zero, World).Y > 0.0
                and then Escort.Force (World.Boid (1), Zero, World).Z > 0.0);
         Check ("large ships: and does not leave them to attack",
                Flock.Behaviours.Stays_With (World.Boid (1), 3, World)
                and then not Flock.Behaviours.Stays_With
                               (World.Boid (2), 3, World)
                and then not Flock.Behaviours.Stays_With
                               (World.Boid (1), 4, World));
      end;

      --  Two enemies above the ship, each near one end
      World := New_World ([Turret (-15.0), Turret (15.0)]);
      World.Add_Boid (New_Boid (2, (-15.0, 30.0, 0.0), Team => 2));
      World.Add_Boid (New_Boid (3, (15.0, 31.0, 0.0), Team => 2));
      World.Set_Ship (2, Fighter, Flock.Boids.Newtonian);
      World.Set_Fighters (1);
      World.Set_Fighters (2);
      World := After_One_Step (After_One_Step (World));
      Check ("large ships: each turret chooses its own target",
             World.Boid (1).Shots (1).Hit = 2
             and then World.Boid (1).Shots (2).Hit = 3);

      --  An enemy above the bow that can only fire down
      World := New_World ([]);
      World.Add_Boid (New_Boid (2, (15.0, 40.0, 0.0), Team => 2));
      World.Set_Ship
        (2,
         Create
           (Kind_Scout,
            [(Kind => Hull, Mass => 1.0, Extent => (1.0, 1.0, 1.0),
              Strength => 100.0, others => <>),
             (Kind => Power_Plant, Mass => 1.0, Output => 1.0,
              Strength => 100.0, others => <>),
             (Kind => Sensors, Mass => 1.0, Sight => 200.0,
              Strength => 100.0, others => <>),
             (Kind => Weapon, Mass => 1.0, Strength => 100.0,
              Laser  => (Reach => 60.0, Damage => 10.0, Interval => 0.1,
                         Turret => True, others => <>),
              others => <>)]),
         Flock.Boids.Newtonian);
      World.Set_Fighters (1);
      World.Set_Fighters (2);
      for Step in 1 .. 10 loop
         World := After_One_Step (World);
      end loop;
      declare
         Shot : constant Shot_Type := World.Boid (2).Shots (1);
      begin
         Check ("large ships: shots stop at the hull",
                Shot.Hit = 1 and then Close (Shot.Stop.Y, 2.0, 1.0E-6));
         Check ("large ships: a shot at the bow damages what is there",
                World.Part_Conditions (1) (Bow) < 1.0);
      end;

      declare
         Writer : Flock.Output.Json.Json_Writer;
         Path   : constant String := "large_ship_test.json";
      begin
         Writer.Create (Path);
         Writer.Start_Run (World, 0.1);
         Writer.Write_Frame (World);
         Writer.Finish_Run;
         Check ("large ships: parts can be far from the centre in a file",
                Natural (Ada.Directories.Size (Path)) > 0);
         Ada.Directories.Delete_File (Path);
      end;
   end Test_Large_Ships;

   ------------------------
   -- Test_Modular_Ships --
   ------------------------

   procedure Test_Modular_Ships is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Beam  : constant Laser_Type :=
                (Reach => 100.0, Damage => 5.0, Interval => 0.5,
                 Turret => True, others => <>);
      Frame : constant Part_Type :=
                (Kind => Hull, Mass => 6.0, Extent => (1.0, 1.0, 1.0),
                 Strength => 100.0, others => <>);
      Push  : constant Part_Type :=
                (Kind => Drive, Mass => 2.0, Position => (-1.0, 0.0, 0.0),
                 Needs => 4.0, Thrust => 50.0, others => <>);
      Turn  : constant Part_Type :=
                (Kind => Thrusters, Mass => 1.0, Needs => 1.0,
                 Torque => 10.0, others => <>);
      Plant : constant Part_Type :=
                (Kind => Power_Plant, Mass => 1.0, Output => 5.0,
                 others => <>);
      Tank  : constant Part_Type :=
                (Kind => Fuel_Tank, Mass => 0.5, Capacity => 1.0,
                 Fuel => 0.5, others => <>);
      Gun   : constant Part_Type :=
                (Kind => Weapon, Mass => 1.0, Laser => Beam, others => <>);
      Load  : constant Part_Type :=
                (Kind => Cargo, Mass => 11.0, others => <>);

      function Build (Parts : Part_Array) return Modular_Build
      is (Create (Kind_Scout, Parts));

      function Alone (Parts : Part_Array) return Performance_Type
      is (Build (Parts).Performance);

      Plain   : constant Modular_Build :=
                  Build ([Frame, Push, Turn, Plant, Tank]);
      Burning : Modular_Build := Plain;
   begin
      Check ("modular: a ship weighs what its parts and fuel do",
             Close (Plain.Mass, 11.0) and then Close (Plain.Fuel, 0.5));
      Check ("modular: thrust over mass is acceleration",
             Close (Plain.Performance.Acceleration, 50.0 / 11.0));
      Check ("modular: cargo makes it slower",
             Close (Alone ([Frame, Push, Turn, Plant, Tank, Load])
                    .Acceleration, 50.0 / 22.0));
      Check ("modular: two drives push twice as hard",
             Close (Alone ([Frame, Push, Push, Turn, Plant, Plant, Tank])
                    .Acceleration, 100.0 / 14.0));
      Check ("modular: mass at the ends makes it turn slowly",
             Alone ([Frame, Push, Turn, Plant, Tank,
                     (Load with delta Position => (3.0, 0.0, 0.0))])
             .Pitch_Acceleration
             < 0.5 * Alone ([Frame, Push, Turn, Plant, Tank, Load])
                     .Pitch_Acceleration);
      Check ("modular: but does not matter for roll",
             Close (Alone ([Frame, Push, Turn, Plant, Tank,
                            (Load with delta Position => (3.0, 0.0, 0.0))])
                    .Roll_Acceleration,
                    Alone ([Frame, Push, Turn, Plant, Tank, Load])
                    .Roll_Acceleration));
      Check ("modular: a sphere that holds all parts",
             Close (Plain.Performance.Radius ** 2, 3.0));

      declare
         Starved : constant Modular_Build :=
                     Build ([Frame, Push, Turn, Tank, Gun,
                             (Plant with delta Output => 2.5)]);
         Dark    : constant Performance_Type :=
                     Alone ([Frame, Push, Turn, Tank, Gun]);
      begin
         Check ("modular: half the power gives half the thrust",
                Close (Starved.Power, 0.5)
                and then Close (Starved.Performance.Acceleration,
                                25.0 / Starved.Mass));
         Check ("modular: and weapons that take twice as long",
                Close (Starved.Performance.Weapons (1).Interval, 1.0));
         Check ("modular: nothing works without power",
                Dark.Acceleration = 0.0
                and then Dark.Pitch_Acceleration = 0.0
                and then Dark.Weapon_Count = 0
                and then Dark.Sight = Naked_Eye);
      end;

      Check ("modular: no thrust without fuel",
             Plain.With_Fuel (0.0).Performance.Acceleration = 0.0);
      Burning.Use_Engine (Burning.Performance.Acceleration, 100.0);
      Check ("modular: thrust burns fuel",
             Close (Burning.Fuel, 0.5 - 50.0 * 100.0 * Fuel_Per_Impulse));
      Check ("modular: and a lighter ship accelerates faster",
             Burning.Performance.Acceleration
             > Plain.Performance.Acceleration);
      Burning.Use_Engine (1.0, 1.0E6);
      Check ("modular: until the tanks are empty", Burning.Fuel = 0.0);

      declare
         Hit : Modular_Build :=
                 Build ([Frame, (Kind => Armour, Mass => 1.0,
                                 Extent => (1.1, 1.1, 1.1),
                                 Strength => 1.0E6,
                                 Protection => 0.5, others => <>)]);
      begin
         Hit.Take_Damage ([(Damage => 50.0, others => <>)]);
         Check ("modular: armour stops its share of the damage",
                Close (Hit.Condition, 0.75));
         Hit.Recover (100.0);
         Check ("modular: a hull does not recover",
                Close (Hit.Condition, 0.75));
         Hit.Take_Damage ([(Damage => 150.0, others => <>)]);
         Check ("modular: a ship without a hull left is destroyed",
                Hit.Is_Destroyed);
      end;

      for Kind in Modular_Kind loop
         declare
            Ship : constant Modular_Build := Design (Kind);
         begin
            Check ("modular: a complete design, " & Kind'Image,
                   Ship.Power = 1.0
                   and then Ship.Performance.Kind = Kind
                   and then Ship.Performance.Acceleration > 2.0
                   and then Ship.Performance.Weapon_Count > 0
                   and then Ship.Performance.Sight > 0.0);
         end;
      end loop;

      --  Ships where nothing works can still take part
      for Flight in Flock.Boids.Ship_Flight loop
         declare
            World : Flock.Worlds.World_Type := Empty_World;
            Teams : Flock.Behaviours.Team_Behaviours;
         begin
            World.Add_Boid (New_Boid (1, Zero, (3.0, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (60.0, 0.0, 0.0), (-1.0, 0.0, 0.0), 2));
            World.Set_Ship (1, Build ([Frame, Load]), Flight);
            World.Set_Ship (2, Elite.Viper, Flight);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Team in Team_Id range 1 .. 2 loop
               Teams.Set_Team (Team, Flock.Scenarios.Fighter_Behaviours);
            end loop;
            Flock.Simulation.Step (World, Teams, 0.1);
            Check ("modular: an unarmed ship tries to flee, " & Flight'Image,
                   World.Boid (1).Retreating
                   and then World.Boid (1).Velocity
                            = (if Flight in Flock.Boids.Classic then Zero
                               else (3.0, 0.0, 0.0)));
            for Step in 1 .. 100 loop
               Flock.Simulation.Step (World, Teams, 0.1);
            end loop;
            Check ("modular: and is destroyed, " & Flight'Image,
                   World.Boid_Count = 1
                   and then World.Boid (1).Id = 2);
         end;
      end loop;
   end Test_Modular_Ships;

   --------------------
   -- Test_Newtonian --
   --------------------

   -------------------
   -- Test_Missiles --
   -------------------

   procedure Test_Missiles is
      use Flock.Worlds;

      function New_World
        (Target   : Elite.Elite_Build := Elite.Cobra_Mark_III;
         Distance : Real        := 200.0;
         Facing   : Real        := 1.0;
         Missiles : Missile_Use := Fire_Early;
         ECM      : Boolean     := False)
         return World_Type;
      --  A Cobra of team 1 at the origin that has missiles, and a ship of
      --  team 2 at Distance along +X that has none. Facing is 1.0 if that
      --  one flies away, and -1.0 if it comes closer.

      function Gunboat
        (Aim           : Real;
         Point_Defence : Boolean := False)
         return World_Type;
      --  The same after 9 seconds, where the target has a turret that hits
      --  missiles with this chance

      function Hurt_Cobra (Energy : Real) return World_Type;
      --  The same, where the target has ECM and little energy left. It flies
      --  past, so that its own laser does not point at the missile.

      procedure Pass_Time
        (World : in out World_Type;
         Steps : Positive);
      --  Let everyone drift

      function Damage_At (Gap : Real) return Real
      is (Flock.Missiles.Damage (Gap, Closing => 0.0));

      -------------
      -- Gunboat --
      -------------

      function Gunboat
        (Aim           : Real;
         Point_Defence : Boolean := False)
         return World_Type
      is
         use Flock.Builds.Modular;
         Small : constant Vector_3 := (0.1, 0.1, 0.1);
         Parts : constant Part_Array :=
                   [(Kind => Hull, Mass => 100.0, Extent => (1.0, 1.0, 1.0),
                     Strength => 1.0E6, others => <>),
                    (Kind => Power_Plant, Mass => 1.0, Output => 1.0,
                     Extent => Small, Strength => 1.0E6, others => <>),
                    (Kind => Weapon, Mass => 1.0, Extent => Small,
                     Strength => 1.0E6,
                     Laser => (Reach         => 60.0,
                               Damage        => 1.0,
                               Interval      => 0.1,
                               Turret        => True,
                               Point_Defence => Point_Defence,
                               Missile_Aim   => Aim,
                               others        => <>),
                     others => <>)];
      begin
         return World : World_Type := New_World do
            World.Set_Ship
              (2, Create (Flock.Ships.Kind_Light_Fighter, Parts));
            Pass_Time (World, 90);
         end return;
      end Gunboat;

      ----------------
      -- Hurt_Cobra --
      ----------------

      function Hurt_Cobra (Energy : Real) return World_Type is
         Target : Flock.Boids.Boid_Type :=
                    New_Boid (2, (200.0, 60.0, 0.0), (-1.0, 0.0, 0.0), 2);
      begin
         Flock.Boids.Board (Target, Elite.Cobra_Mark_III);
         return World : World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
            World.Set_Ship (1, Elite.Cobra_Mark_III);
            World.Add_Boid
              (Target, Elite.Cobra_Mark_III.With_Energy (Energy));
            World.Set_Fighters (1, (Missiles => Fire_Early, others => <>));
            World.Set_Fighters (2, (ECM => True, others => <>));
         end return;
      end Hurt_Cobra;

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Target   : Elite.Elite_Build := Elite.Cobra_Mark_III;
         Distance : Real        := 200.0;
         Facing   : Real        := 1.0;
         Missiles : Missile_Use := Fire_Early;
         ECM      : Boolean     := False)
         return World_Type
      is
      begin
         return World : World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (Distance, 0.0, 0.0), (Facing, 0.0, 0.0), 2));
            World.Set_Ship (1, Elite.Cobra_Mark_III);
            World.Set_Ship (2, Target);
            World.Set_Fighters (1, (Missiles => Missiles, others => <>));
            World.Set_Fighters (2, (ECM => ECM, others => <>));
         end return;
      end New_World;

      ---------------
      -- Pass_Time --
      ---------------

      procedure Pass_Time
        (World : in out World_Type;
         Steps : Positive)
      is
      begin
         for Step in 1 .. Steps loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
         end loop;
      end Pass_Time;

      World : World_Type := New_World;
   begin
      Check ("missiles: a blast is as strong anywhere close by",
             Close (Damage_At (0.0), 180.0)
             and then Close (Damage_At (1.3), 180.0));
      Check ("missiles: and four times weaker twice as far away",
             Close (Damage_At (2.6), 45.0));
      Check ("missiles: and gone in the end",
             Damage_At (17.0) > 0.0 and then Damage_At (18.0) = 0.0);
      Check ("missiles: a fast one does more damage",
             Close (Flock.Missiles.Damage (0.0, 30.0), 255.0));

      Pass_Time (World, 5);
      Check ("missiles: gives the laser a chance first",
             World.Missile_Counts.Launched = 0);
      Pass_Time (World, 8);
      Check ("missiles: one leaves for a target that a laser cannot reach",
             World.Missile_Count = 1
             and then World.Missile (1).Target = 2
             and then World.Boid (1).Missiles = 2);
      Pass_Time (World, 40);
      Check ("missiles: no second while the first is on its way",
             World.Missile_Counts.Launched = 1);
      Pass_Time (World, 50);
      Check ("missiles: it hits a ship that does not defend itself",
             World.Missile_Counts.Hit = 1);
      Check ("missiles: and hurts it",
             World.Boid_Count = 2
             and then Energy (World.Boid (2)) < 100.0
             and then Close (Energy (World.Boid (1)), 256.0));

      World := New_World (Missiles => No_Missiles);
      Pass_Time (World, 20);
      Check ("missiles: none without permission",
             World.Missile_Counts.Launched = 0);
      World := New_World (Distance => 100.0);
      Pass_Time (World, 40);
      Check ("missiles: none while the laser hits",
             World.Missile_Counts.Launched = 0);
      World := New_World (Missiles => Save_For_Fleeing);
      Pass_Time (World, 20);
      Check ("missiles: saved while the enemy does not flee",
             World.Missile_Counts.Launched = 0);
      World := New_World (Elite.Thargoid);
      Pass_Time (World, 90);
      Check ("missiles: a turret shoots them down",
             World.Missile_Counts.Launched > 0
             and then World.Missile_Counts.Hit = 0
             and then World.Missile_Counts.Shot_Down > 0);

      World := Gunboat (Aim => 1.0);
      Check ("missiles: so does one on a modular ship",
             World.Missile_Counts.Hit = 0
             and then World.Missile_Counts.Shot_Down > 0);
      World := Gunboat (Aim => 0.0);
      Check ("missiles: but not if it is too slow to follow them",
             World.Missile_Counts.Hit > 0
             and then World.Missile_Counts.Shot_Down = 0);
      World := Gunboat (Aim => 0.4, Point_Defence => True);
      Check ("missiles: many shots make up for poor aim",
             World.Missile_Counts.Hit = 0
             and then World.Missile_Counts.Shot_Down > 0);
      World := Gunboat (Aim => 0.0, Point_Defence => True);
      Check ("missiles: even point defence can miss",
             World.Missile_Counts.Hit > 0);

      --  A ship that retreats does not shoot, so only ECM can save it
      World := Hurt_Cobra (Energy => 58.0);
      Pass_Time (World, 90);
      Check ("missiles: ECM destroys them",
             World.Missile_Counts.Jammed = 1
             and then World.Missile_Counts.Hit = 0);
      Check ("missiles: ECM leaves a pulse",
             (for some Blast of World.Blasts => Blast.Kind = Pulse));
      Check ("missiles: ECM costs 50 energy",
             World.Boid_Count = 2
             and then Close (Energy (World.Boid (2)),
                             58.0 + 36.0 - 50.0, 1.0));
      World := Hurt_Cobra (Energy => 1.0);
      Pass_Time (World, 90);
      Check ("missiles: no ECM without enough energy",
             World.Missile_Counts.Jammed = 0
             and then World.Missile_Counts.Hit = 1);

      --  With its laser on the missile, a pilot saves the energy
      World := New_World (Elite.Thargoid, ECM => True);
      Pass_Time (World, 90);
      Check ("missiles: no ECM if shooting works",
             World.Missile_Counts.Shot_Down > 0
             and then World.Missile_Counts.Jammed = 0);

      --  A rock in between
      World := New_World;
      Pass_Time (World, 13);
      World.Add_Obstacle
        ((Id       => 1,
          Position => (100.0, 0.0, 0.0),
          Radius   => 8.0,
          others   => <>));
      Pass_Time (World, 60);
      Check ("missiles: a rock stops them",
             World.Missile_Counts.Blocked = 1
             and then World.Missile_Counts.Hit = 0);

      --  A teammate of the target, close by
      World := New_World;
      World.Add_Boid (New_Boid (3, (200.0, 9.0, 0.0), (1.0, 0.0, 0.0), 2));
      World.Set_Ship (2, Elite.Cobra_Mark_III);
      Pass_Time (World, 90);
      Check ("missiles: the blast hurts everyone nearby",
             World.Missile_Counts.Hit = 1
             and then Energy (World.Boid (2)) < 256.0
             and then Energy (World.Boid (3)) < 256.0);

      --  One of our own there keeps us from firing
      World := New_World;
      World.Add_Boid (New_Boid (3, (200.0, 7.0, 0.0), (1.0, 0.0, 0.0), 1));
      World.Set_Ship (1, Elite.Cobra_Mark_III);
      Pass_Time (World, 13);
      Check ("missiles: none next to a teammate",
             World.Missile_Counts.Launched = 0);

      --  Only a share of Cobras has ECM
      Check ("missiles: 3 in 20 Cobras have ECM, and all Vipers",
             (for all I in Boid_Id range 1 .. 20 =>
                Elite.Has_ECM (Elite.Viper, I)
                and then Elite.Has_ECM
                           (Elite.Cobra_Mark_III, I)
                         = (I in 1 | 2 | 20)));
   end Test_Missiles;

   procedure Test_Neighbours is
      Boids : Flock.Boids.Boid_Vectors.Vector;
      Index : Flock.Neighbours.Neighbour_Index;
      World : Flock.Worlds.World_Type := Empty_World;

      function Place (I : Positive) return Vector_3
      is (Real (I * 37 mod 101) / 3.0,
          Real (I * 53 mod 97) / 3.0,
          Real (I * 71 mod 89) / 3.0);
      --  Spread out, in no particular order

      function Is_Same (Centre : Positive; Radius : Real) return Boolean;
      --  Whether the index finds what looking at every boid does, in the
      --  same order

      function Is_Same_In_World (Radius : Real) return Boolean;
      --  The same for the neighbours of each boid in World

      -------------
      -- Is_Same --
      -------------

      function Is_Same (Centre : Positive; Radius : Real) return Boolean is
         Middle : constant Vector_3 := Boids (Centre).Position;
         Next   : Positive := 1;
      begin
         for Spot of Flock.Neighbours.Around (Index, Middle, Radius) loop
            if Norm (Spot.Position - Middle) <= Radius then
               while Next < Spot.Index loop
                  if Norm (Boids (Next).Position - Middle) <= Radius then
                     return False;
                  end if;
                  Next := @ + 1;
               end loop;
               if Next /= Spot.Index
                 or else Boids (Next).Id /= Spot.Id
                 or else Boids (Next).Team /= Spot.Team
               then
                  return False;
               end if;
               Next := @ + 1;
            end if;
         end loop;
         return (for all I in Next .. Boids.Last_Index =>
                   Norm (Boids (I).Position - Middle) > Radius);
      end Is_Same;

      ----------------------
      -- Is_Same_In_World --
      ----------------------

      function Is_Same_In_World (Radius : Real) return Boolean is
         All_Boids : constant Flock.Boids.Boid_Vectors.Vector := World.Boids;
         Good      : Boolean := True;
         Next      : Positive;
         Me        : Positive;

         procedure See
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

         procedure Skip;
         --  Go to the next boid that is a neighbour

         ---------
         -- See --
         ---------

         procedure See
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
         begin
            Skip;
            Good := @
              and then Next <= All_Boids.Last_Index
              and then Neighbour.Id = All_Boids (Next).Id
              and then Offset
                       = All_Boids (Next).Position - All_Boids (Me).Position
              and then Distance = Norm (Offset);
            Next := @ + 1;
         end See;

         ----------
         -- Skip --
         ----------

         procedure Skip is
         begin
            while Next <= All_Boids.Last_Index
              and then (Next = Me
                        or else Norm (All_Boids (Next).Position
                                      - All_Boids (Me).Position) > Radius)
            loop
               Next := @ + 1;
            end loop;
         end Skip;

      begin
         for I in 1 .. All_Boids.Last_Index loop
            Me := I;
            Next := 1;
            World.For_Each_Neighbour (All_Boids (I), Radius, See'Access);
            Skip;
            Good := @
              and then Next > All_Boids.Last_Index
              and then World.Find (All_Boids (I).Id) = I;
         end loop;
         return Good;
      end Is_Same_In_World;

   begin
      Check ("neighbours: a new index is not ready",
             not Flock.Neighbours.Is_Ready (Index));
      Flock.Neighbours.Build (Index, Boids);
      Check ("neighbours: none in an empty world",
             Flock.Neighbours.Is_Ready (Index)
             and then Flock.Neighbours.Around (Index, Zero, 10.0)'Length = 0
             and then Flock.Neighbours.Find (Index, 1) = 0);

      for I in 1 .. 60 loop
         Boids.Append
           (New_Boid (Boid_Id (100 - I), Place (I),
                      Team => Team_Id (1 + I mod 3)));
      end loop;
      Flock.Neighbours.Build (Index, Boids);
      Check ("neighbours: the same as when looking at every boid",
             (for all I in 1 .. 60 =>
                Is_Same (I, 0.0)
                and then Is_Same (I, 8.0)
                and then Is_Same (I, 20.0)
                and then Is_Same (I, Real'Last)));
      Check ("neighbours: exactly as far away as the radius counts",
             (for all I in 2 .. 60 =>
                (for some Spot of Flock.Neighbours.Around
                   (Index, Place (1), Norm (Place (I) - Place (1))) =>
                   Spot.Index = I)));
      Check ("neighbours: finds boids by their number",
             (for all I in 1 .. 60 =>
                Flock.Neighbours.Find (Index, Boid_Id (100 - I)) = I)
             and then Flock.Neighbours.Find (Index, 100) = 0);
      Flock.Neighbours.Clear (Index);
      Check ("neighbours: not ready once cleared",
             not Flock.Neighbours.Is_Ready (Index));

      --  In a world, the index has to keep up with what happens
      for I in 1 .. 40 loop
         World.Add_Boid
           (New_Boid (Boid_Id (100 - I), Place (I), Place (I + 1)));
      end loop;
      Check ("neighbours: right before the first step",
             Is_Same_In_World (12.0));
      World.Step ([1 .. World.Boid_Count => Zero], 0.1);
      Check ("neighbours: right after a step", Is_Same_In_World (12.0));
      World.Add_Boid (New_Boid (200, Place (50)));
      Check ("neighbours: right after a boid is added",
             Is_Same_In_World (12.0) and then World.Find (200) = 41);
      World.Step ([1 .. World.Boid_Count => Zero], 0.1);
      World.Add_Boid (New_Boid (201, World.Boid (41).Position));
      World.Move_Apart (Gap => 5.0);
      Check ("neighbours: right after boids are moved apart",
             World.Boid (42).Position /= World.Boid (41).Position
             and then Is_Same_In_World (12.0));
      World.Add_Obstacle
        (Obstacle_Type'
           (Id       => 1,
            Position => World.Boid (7).Position,
            Velocity => Zero,
            Radius   => 1.0,
            others   => <>));
      World.Step ([1 .. World.Boid_Count => Zero], 0.1);
      Check ("neighbours: right after a boid is lost",
             World.Lost_Count > 0
             and then World.Boid_Count = 42 - World.Lost_Count
             and then Is_Same_In_World (12.0));
   end Test_Neighbours;

   procedure Test_Newtonian is
      use Flock.Ships;

      Dt    : constant := 0.1;

      Goals : constant Vector_Array :=
                [(12.0, 0.0, 0.0), (20.0, 0.0, 0.0), (3.0, 0.0, 0.0),
                 (0.0, 0.0, 0.0), (0.0, 8.0, 0.0), (0.0, -8.0, 0.0),
                 (0.0, 0.0, 8.0), (0.0, 0.0, -8.0), (-8.0, 0.0, 0.0),
                 (-5.0, 1.0, -6.0), (6.0, -1.0, 5.0)];
   begin
      for Team in Team_Id range 1 .. 4 loop
         declare
            Ship      : constant Performance_Type :=
                          Elite.Team_Ship (Team).Performance;
            Slowest   : Real := 0.0;
            Worst     : Real := 0.0;
            In_Limits : Boolean := True;
            Forwards  : Boolean := True;
            Rolled    : Boolean := False;
         begin
            for Goal of Goals loop
               declare
                  --  A pilot that wants the velocity Goal, for 15 s
                  Attitude : Attitude_Type := Level ((1.0, 0.0, 0.0));
                  Velocity : Vector_3 := (8.0, 0.0, 0.0);
                  Before   : Attitude_Type;
                  Push     : Vector_3;
                  Thrust   : Real;
                  Late     : Real := 0.0;
               begin
                  for Step in 1 .. 150 loop
                     Before := Attitude;
                     Newtonian.Fly
                       (Ship, Attitude,
                        Newtonian.Steer
                          (Ship, Attitude,
                           Clamp ((Goal - Velocity) / 0.5,
                                  Ship.Acceleration), Dt),
                        Thrust, Dt);
                     Push := Attitude.Forward * Thrust;
                     Velocity := @ + Push * Dt;
                     Forwards := @
                       and then Thrust in 0.0 .. Ship.Acceleration;
                     Rolled := @ or else Attitude.Roll_Rate /= 0.0;
                     In_Limits := @
                       and then abs Attitude.Pitch_Rate
                                <= Ship.Max_Pitch_Rate
                       and then abs Attitude.Yaw_Rate <= Ship.Max_Yaw_Rate
                       and then abs (Attitude.Pitch_Rate - Before.Pitch_Rate)
                                <= Ship.Pitch_Acceleration * Dt + 1.0E-9
                       and then abs (Attitude.Yaw_Rate - Before.Yaw_Rate)
                                <= Ship.Yaw_Acceleration * Dt + 1.0E-9
                       and then Close (Norm (Attitude.Up), 1.0)
                       and then Close (Dot (Attitude.Up, Attitude.Forward),
                                       0.0);
                     if Norm (Velocity - Goal) > 0.5 then
                        Late := Real (Step) * Dt;
                     end if;
                  end loop;
                  Slowest := Real'Max (@, Late);
                  Worst := Real'Max (@, Norm (Velocity - Goal));
               end;
            end loop;
            Ada.Text_IO.Put_Line
              ("     Newtonian ship" & Team'Image & ": slowest" & Slowest'Image
               & " s, ends up to" & Worst'Image & " m/s off");
            Check ("Newtonian ship" & Team'Image & " keeps to its limits",
                   In_Limits and then Forwards and then not Rolled);
            Check ("Newtonian ship" & Team'Image & " meets every goal",
                   Slowest < 8.0 and then Worst < 0.5);
         end;
      end loop;

      declare
         Planet : constant Obstacle_Type :=
                    (Id         => 1,
                     Radius     => 100.0,
                     Mu         => 1.0E4,
                     Atmosphere => (Surface_Density => 2.0,
                                    Scale_Height    => 10.0,
                                    Height          => 50.0),
                     others     => <>);
         World  : Flock.Worlds.World_Type := Empty_World;
         Boid   : Flock.Boids.Boid_Type;
      begin
         World.Add_Boid (New_Boid (1, Zero, (0.0, 20.0, 0.0)));
         World.Set_Ship (1, Elite.Cobra_Mark_III, Flock.Boids.Newtonian);
         for Step in 1 .. 50 loop
            World.Step ([1 => Zero], Dt);
         end loop;
         Boid := World.Boids.First_Element;
         Check ("a Newtonian ship coasts, at any speed",
                Close (Boid.Velocity, (0.0, 20.0, 0.0))
                and then Close (Boid.Position, (0.0, 100.0, 0.0), 1.0E-9)
                and then Boid.Engine = 0.0);

         for Step in 1 .. 20 loop
            World.Step ([1 => (3.0, 0.0, 0.0)], Dt);
         end loop;
         Boid := World.Boids.First_Element;
         Check ("it can fly sideways",
                Boid.Attitude.Forward.X > 0.99
                and then Boid.Velocity.Y > 19.0
                and then Close (Boid.Engine, 3.0, 0.05));

         World :=
           Flock.Worlds.Create
             (Flock.Gravity.Point_Mass_Gravity'(null record));
         World.Add_Obstacle (Planet);
         World.Add_Boid (New_Boid (1, (200.0, 0.0, 0.0)));
         World.Add_Boid
           ((New_Boid (2, (0.0, 110.0, 0.0), (9.0, 0.0, 0.0), Team => 2)
             with delta Drag_Area => 1.0));
         World.Set_Ship (1, Elite.Cobra_Mark_III, Flock.Boids.Newtonian);
         World.Set_Ship (2, Elite.Cobra_Mark_III, Flock.Boids.Newtonian);
         World.Step ([1 .. 2 => Zero], Dt);
         Check ("gravity pulls Newtonian ships",
                Close (World.Boids.Element (1).Velocity,
                       (-0.025, 0.0, 0.0)));
         Check ("air slows Newtonian ships",
                World.Boids.Element (2).Velocity.X in 5.0 .. 8.9);
      end;
   end Test_Newtonian;

   ---------------------------
   -- Test_Newtonian_Planet --
   ---------------------------

   procedure Test_Newtonian_Planet is
      World      : Flock.Worlds.World_Type :=
                     Flock.Scenarios.Planet_Encounter (50, 1, 1);
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Planet_Behaviours
                       (Avoid_Obstacles => True,
                        Character       =>
                          Flock.Scenarios.Team_Character (1));
      Past       : Natural := 0;
   begin
      Flock.Scenarios.Set_All_Ships (World, Flock.Boids.Newtonian);
      for Step in 1 .. 1_800 loop
         Flock.Simulation.Step (World, Behaviours, 0.1);
      end loop;
      for Boid of World.Boids loop
         if Boid.Position.X > 0.0 then
            Past := @ + 1;
         end if;
      end loop;
      Ada.Text_IO.Put_Line
        ("     lost" & World.Lost_Count'Image
         & ", got past" & Past'Image);
      Check ("Newtonian ships do not crash into the planet",
             World.Lost_Count = 0);
      Check ("Newtonian ships get past the planet", Past > 40);
   end Test_Newtonian_Planet;

   -------------------------
   -- Test_Newtonian_Rock --
   -------------------------

   procedure Test_Newtonian_Rock is
      Runs   : constant := 4;
      Result : constant Rock_Result :=
                 Fly_Past_Rock
                   (Flock.Scenarios.Natural_Senses,
                    Prioritise => True,
                    Ships_Of   => 1,
                    Runs       => Runs,
                    Flight     => Flock.Boids.Newtonian);
   begin
      Check ("Newtonian ships pass the rock safely",
             Result.Lost = 0 and then Result.Contacts = 0);
      Check ("Newtonian ships join up again and arrive",
             Result.Rejoined = Runs and then Result.Arrived = Runs);
   end Test_Newtonian_Rock;

   -------------------------
   -- Test_Newtonian_Tour --
   -------------------------

   procedure Test_Newtonian_Tour is
      Behaviours : Flock.Behaviours.Team_Behaviours;
      World      : Flock.Worlds.World_Type :=
                     Flock.Scenarios.Grand_Tour (60, 4, 1);
      Most_Turn  : Real := 0.0;
   begin
      for Team in Team_Id range 1 .. 4 loop
         Behaviours.Set_Team
           (Team,
            Flock.Scenarios.Tour_Behaviours
              (Character => Flock.Scenarios.Team_Character (Team)));
      end loop;
      Flock.Scenarios.Set_All_Ships (World, Flock.Boids.Newtonian);
      for Step in 1 .. 3_000 loop
         Flock.Simulation.Step (World, Behaviours, 0.1);
         for Boid of World.Boids loop
            Most_Turn :=
              Real'Max (@, Norm (Normalise (Boid.Velocity)
                                 - Boid.Attitude.Forward));
         end loop;
      end loop;
      Check ("four kinds of Newtonian ship all fly the tour",
             World.Lost_Count = 0
             and then (for all Team in Team_Id range 1 .. 4 =>
                         World.Reached_Count (Team) > 4));
      Check ("they turn around to brake", Most_Turn > 1.9);
   end Test_Newtonian_Tour;

   ---------------
   -- Test_Pace --
   ---------------

   procedure Test_Pace is
      use Flock.Boids;

      function Crew
        (Build  : Flock.Builds.Build_Interface'Class;
         Flight : Ship_Flight)
         return Boid_Type;

      ----------
      -- Crew --
      ----------

      function Crew
        (Build  : Flock.Builds.Build_Interface'Class;
         Flight : Ship_Flight)
         return Boid_Type
      is
      begin
         return Boid : Boid_Type := New_Boid (1, Zero) do
            Board (Boid, Build, Flight);
            Boid.Alarm := 1.0;
            Boid.Threat := (-10.0, 0.0, 0.0);
         end return;
      end Crew;

      Fleeing  : constant Flock.Behaviours.Fleeing.Fleeing_Behaviour :=
                   (Pace          => (Share => 0.5, Free => 9.0),
                    Response_Time => 1.0);
      Cobra    : constant Boid_Type := Crew (Elite.Cobra_Mark_III, Newtonian);
      Viper    : constant Boid_Type := Crew (Elite.Viper, Newtonian);
      Whole    : constant Boid_Type :=
                   Crew (Fragile_Builds.Fragile_Build'(Hits => 0), Newtonian);
      Damaged  : constant Boid_Type :=
                   Crew (Fragile_Builds.Fragile_Build'(Hits => 1), Newtonian);

      function Flee (Boid : Boid_Type) return Real
      is (Fleeing.Force (Boid, Zero, Empty_World).X / Boid.Mass);
      --  From standing still, this is the speed that it wants

   begin
      Check ("pace: classic ships have a top speed",
             Close (Top_Speed (Crew (Elite.Thargoid, Classic)), 20.0));
      Check ("pace: Newtonian ones only go as fast as they can brake",
             Close (Top_Speed (Cobra) ** 2 / (2.0 * 6.4),
                    Flock.Ships.Braking_Distance));
      Check ("pace: a quarter turn takes a Cobra two seconds",
             Close (Reaction_Time (Cobra), 2.07, 0.01));
      Check ("pace: and a Viper less",
             Close (Reaction_Time (Viper), 1.37, 0.01));
      Check ("pace: a small turn never gets up to the full rate",
             Close (Flock.Ships.Time_To_Turn (Cobra.Ship, 0.02), 0.2)
             and then Close (Flock.Ships.Time_To_Turn (Cobra.Ship, 0.5), 1.0));
      Check ("pace: others react at once",
             Reaction_Time (Crew (Elite.Viper, Classic)) = 0.0
             and then Reaction_Time (New_Boid (1, Zero)) = 0.0);
      Check ("pace: fast ships flee faster",
             Close (Flee (Crew (Elite.Thargoid, Classic)), 10.0)
             and then Close (Flee (Crew (Elite.Fer_De_Lance, Classic)), 6.0));
      Check ("pace: a boid without a ship has a speed of its own",
             Close (Flee ((New_Boid (1, Zero)
                           with delta Alarm  => 1.0,
                                      Threat => (-10.0, 0.0, 0.0))), 9.0));
      Check ("pace: half the engine power makes a ship slower",
             Close (Flee (Damaged) ** 2, Flee (Whole) ** 2 / 2.0));
   end Test_Pace;

   --------------------
   -- Test_Best_Side --
   --------------------

   procedure Test_Best_Side is
      use Flock.Builds;
      use Flock.Builds.Modular;
      use Flock.Ships;

      package Real_Functions is
        new Ada.Numerics.Generic_Elementary_Functions (Real);

      Scout  : constant Performance_Type := Design (Kind_Scout).Performance;
      Level  : constant Attitude_Type := (others => <>);
      Up     : constant Vector_3 := (0.0, 1.0, 0.0);

      function Armour_Worn
        (Kind      : Modular_Kind;
         Direction : Vector_3)
         return Real;
      --  By a shot of 10 through the middle of a new ship

      function After
        (Shows : Boolean;
         Kind  : Modular_Kind := Kind_Scout;
         Keeps : Boolean := False)
         return Flock.Boids.Boid_Type;
      --  A ship at the origin, 2 seconds after it met an enemy straight
      --  above it

      function Turrets_On
        (Attitude  : Attitude_Type;
         Direction : Vector_3)
         return Natural
      is ([for I in 1 .. Natural (Scout.Weapon_Count) =>
             (if Turret_Covers
                (Scout.Weapons (Flock.Ships.Weapon_Index (I)),
                 Attitude, Direction)
              then 1 else 0)]'Reduce ("+", 0));
      --  GNAT 16 wants an integer index here

      -----------
      -- After --
      -----------

      function After
        (Shows : Boolean;
         Kind  : Modular_Kind := Kind_Scout;
         Keeps : Boolean := False)
         return Flock.Boids.Boid_Type
      is
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Boid (New_Boid (1, Zero, (0.1, 0.0, 0.0)));
         World.Add_Boid (New_Boid (2, Up * 80.0, (0.1, 0.0, 0.0), 2));
         World.Set_Ship (1, Design (Kind), Flock.Boids.Newtonian);
         World.Set_Ship (2, Elite.Viper, Flock.Boids.Newtonian);
         World.Set_Fighters
           (1, (Shows_Best_Side => Shows, Keeps_Course => Keeps,
                others          => <>));
         World.Set_Fighters (2, (Keeps_Course => True, others => <>));
         for Step in 1 .. 20 loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
         end loop;
         return World.Boid (1);
      end After;

      -----------------
      -- Armour_Worn --
      -----------------

      function Armour_Worn
        (Kind      : Modular_Kind;
         Direction : Vector_3)
         return Real
      is
         Build : Modular_Build := Design (Kind);
      begin
         Build.Take_Damage
           ([(Beam, 10.0, Direction, (0.5, 0.5, 0.4), others => <>)]);
         for Part of Build.Parts loop
            if Part.Kind = Armour then
               return Part.Worn;
            end if;
         end loop;
         raise Program_Error;
      end Armour_Worn;

   begin
      Check ("best side: armour meets shots from ahead before the hull",
             Close (Armour_Worn (Kind_Light_Fighter, (-1.0, 0.0, 0.0)), 2.0)
             and then Close (Armour_Worn (Kind_Scout, (-1.0, 0.0, 0.0)), 2.5)
             and then Close
                        (Armour_Worn (Kind_Trader, (-1.0, 0.0, 0.0)), 1.0));
      Check ("best side: but not shots from behind",
             (for all Kind in Modular_Kind =>
                Armour_Worn (Kind, (1.0, 0.0, 0.0)) = 0.0));

      Check ("best side: armour makes the front tougher",
             Close (Design (Kind_Scout).Toughness (Front), 260.0 / 0.75)
             and then Close (Design (Kind_Scout).Toughness (Back), 260.0));
      declare
         Hit : Modular_Build := Design (Kind_Scout).With_Shields;
      begin
         Hit.Take_Damage ([(Beam, 90.0, (-1.0, 0.0, 0.0), others => <>)]);
         Check ("best side: a shield that is left can outdo that",
                Close (Hit.Toughness (Front), 260.0 / 0.75)
                and then Close (Hit.Toughness (Back), 350.0));
      end;
      Check ("best side: an Elite ship is the same all round",
             Elite.Viper.Toughness (Front) = Elite.Viper.Toughness (Back));

      declare
         Angle  : constant Real := Roll_To_Fire (Scout, Level, Up);
         Rolled : constant Attitude_Type :=
                    (Level with delta
                       Up => Up * Real_Functions.Cos (Angle)
                         + Right (Level) * Real_Functions.Sin (Angle));
      begin
         Check ("best side: one turret bears on a target above",
                Turrets_On (Level, Up) = 1);
         Check ("best side: after a roll of less than a quarter turn both do",
                Turrets_On (Rolled, Up) = 2 and then abs Angle < 1.571);
      end;
      Check ("best side: there is no need to roll if both already do",
             Roll_To_Fire (Scout, Level, (1.0, 0.0, 0.0)) = 0.0
             and then Roll_To_Fire (Scout, Level, Right (Level)) = 0.0);
      Check ("best side: nor for a ship without turrets",
             Roll_To_Fire (Design (Kind_Light_Fighter).Performance, Level, Up)
             = 0.0);

      Check ("best side: a pilot turns the armour to the enemy",
             After (Shows => True).Attitude.Forward.Y > 0.7);
      Check ("best side: only if that is its habit",
             After (Shows => False).Attitude = Level);
      declare
         Trader : constant Flock.Boids.Boid_Type :=
                    After (True, Kind_Trader, Keeps => True);
      begin
         Check ("best side: a trader keeps its course and rolls",
                Trader.Attitude.Forward.X > 0.99
                and then abs Trader.Attitude.Up.Y < 0.2);
      end;
   end Test_Best_Side;

   -----------------------
   -- Test_Breaking_Off --
   -----------------------

   procedure Test_Breaking_Off is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");

      Leaves : constant Flock.Worlds.Fighter_Type :=
                 (Shows_Best_Side => True, Breaks_Off => True, others => <>);
      Stays  : constant Flock.Worlds.Fighter_Type :=
                 (Shows_Best_Side => True, others => <>);

      function File (Name : String) return Modular_Build
      is (Flock.Builds.Modular.Files.Read (Folder & Name & ".ship"));

      function Worn
        (Build : Modular_Build;
         Kind  : Ship_Kind;
         Left  : Share_Type)
         return Modular_Build
      is (Create
            (Kind,
             [for Part of Build.Parts =>
                (if Part.Kind = Hull
                 then (Part with delta Worn => Part.Strength * (1.0 - Left))
                 else Part)]));
      --  With this share of its hull left

      function Without_Missiles (Name : String) return Modular_Build;
      --  The design in this file, but its launchers are empty

      function Battle
        (First, Second : Modular_Build;
         Habits        : Flock.Worlds.Fighter_Type;
         Enemy         : Flock.Worlds.Fighter_Type := Stays;
         Steps         : Positive := 1;
         Gap           : Real := 200.0)
         return Flock.Worlds.World_Type;
      --  After this many steps. The second team has these Habits, and Enemy
      --  are those of the first. Each has two ships.

      ------------
      -- Battle --
      ------------

      function Battle
        (First, Second : Modular_Build;
         Habits        : Flock.Worlds.Fighter_Type;
         Enemy         : Flock.Worlds.Fighter_Type := Stays;
         Steps         : Positive := 1;
         Gap           : Real := 200.0)
         return Flock.Worlds.World_Type
      is
         World : Flock.Worlds.World_Type := Empty_World;
         Teams : Flock.Behaviours.Team_Behaviours;
      begin
         for Id in Boid_Id range 1 .. 4 loop
            World.Add_Boid
              (New_Boid
                 (Id, ((if Id <= 2 then 0.0 else Gap),
                       100.0 * Real (Id mod 2), 0.0),
                  (0.1, 0.0, 0.0),
                  (if Id <= 2 then 1 else 2)));
         end loop;
         World.Set_Ship (1, First, Flock.Boids.Newtonian);
         World.Set_Ship (2, Second, Flock.Boids.Newtonian);
         World.Set_Fighters (1, Enemy);
         World.Set_Fighters (2, Habits);
         for Team in Team_Id range 1 .. 2 loop
            Teams.Set_Team (Team, Flock.Scenarios.Fighter_Behaviours);
         end loop;
         for Step in 1 .. Steps loop
            Flock.Simulation.Step (World, Teams, 0.1);
         end loop;
         return World;
      end Battle;

      ----------------------
      -- Without_Missiles --
      ----------------------

      function Without_Missiles (Name : String) return Modular_Build is
         Text : Ada.Strings.Unbounded.Unbounded_String;
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Open
           (File, Ada.Text_IO.In_File, Folder & Name & ".ship");
         while not Ada.Text_IO.End_Of_File (File) loop
            declare
               Line : constant String := Ada.Text_IO.Get_Line (File);
            begin
               Ada.Strings.Unbounded.Append
                 (Text,
                  (if Line'Length > 10
                     and then Line (Line'First .. Line'First + 9)
                              = "  missiles"
                   then "  missiles 0" else Line)
                  & Ada.Characters.Latin_1.LF);
            end;
         end loop;
         Ada.Text_IO.Close (File);
         return Flock.Builds.Modular.Files.Parse
           (Ada.Strings.Unbounded.To_String (Text), Folder & Name);
      end Without_Missiles;

      Scout : constant Modular_Build := Design (Kind_Scout);
      Wall  : constant Modular_Build := File ("ship-of-the-wall");
      Weak  : constant Modular_Build :=
                Worn (Wall, Kind_Capital_Ship, 0.5);
      Half  : constant Modular_Build := Worn (Scout, Kind_Scout, 0.5);
      Most  : constant Modular_Build := Worn (Scout, Kind_Scout, 0.8);
   begin
      declare
         World : constant Flock.Worlds.World_Type :=
                   Battle (Scout, Half, Leaves, Leaves);
      begin
         Check ("breaking off: a team that is losing does",
                World.Has_Broken_Off (2)
                and then not World.Has_Broken_Off (1)
                and then World.Broke_Off_At (2) < 1.0
                and then World.Is_Leaving (World.Boid (World.Find (3)))
                and then not World.Is_Leaving (World.Boid (World.Find (1))));
      end;
      Check ("breaking off: but only if that is its habit",
             not Battle (Scout, Half, Stays, Leaves).Has_Broken_Off (2)
             and then not Battle (Scout, Half, Stays).Can_Break_Off);
      Check ("breaking off: a team that has lost little fights on",
             not Battle (Scout, Most, Leaves).Has_Broken_Off (2));
      Check ("breaking off: it does not change its mind",
             Battle (Scout, Half, Leaves, Steps => 100).Has_Broken_Off (2));

      declare
         World : constant Flock.Worlds.World_Type :=
                   Battle (Wall, Weak, Leaves, Steps => 100);
         Boid  : constant Flock.Boids.Boid_Type :=
                   World.Boid (World.Find (3));
         Way   : constant Vector_3 :=
                   Normalise (World.Boid (1).Position - Boid.Position);
      begin
         Check ("breaking off: a ship with bands turns one to the enemy",
                Boid.Hiding
                and then World.Is_Let_Go (Boid)
                and then abs Dot (Boid.Attitude.Up, Way) > 0.6);
      end;
      declare
         World : constant Flock.Worlds.World_Type :=
                   Battle (Design (Kind_Trader), Weak, Leaves, Steps => 1000);
         --  Traders can hardly hurt them
      begin
         Check ("breaking off: then it escapes, and the battle is over",
                World.Escaped.Contains (3)
                and then World.Escaped.Contains (4)
                and then not World.Contains (3)
                and then World.Boid_Count > 0
                and then not World.Is_Undecided);
      end;

      declare
         Empty : constant Modular_Build := Without_Missiles ("missile-ship");
         Both  : constant Flock.Worlds.World_Type :=
                   Battle (Empty, Empty, Leaves, Leaves);
         Close : constant Flock.Worlds.Fighter_Type :=
                   (Leaves with delta Closes_In => True);
      begin
         Check ("breaking off: missile ships without missiles both leave",
                Both.Has_Broken_Off (1) and then Both.Has_Broken_Off (2));
         Check ("breaking off: but not those that come closer then",
                not Battle (Empty, Empty, Close).Has_Broken_Off (2));
         Check ("breaking off: nor ships that have missiles, or never do",
                not Battle (File ("missile-ship"), File ("missile-ship"),
                            Leaves).Has_Broken_Off (2)
                and then not Battle (Scout, Scout, Leaves)
                               .Has_Broken_Off (2));
      end;

      declare
         Carrier : constant Modular_Build :=
                     Worn (File ("carrier"), Kind_Capital_Ship, 0.5);
         World   : constant Flock.Worlds.World_Type :=
                     Battle (Design (Kind_Trader), Carrier, Leaves,
                             Steps => 1500);
      begin
         Check ("breaking off: a carrier keeps its fighters aboard",
                World.Sortie_Count = 0
                and then World.Escaped.Contains (3));
      end;
   end Test_Breaking_Off;

   ----------------------
   -- Test_Saving_Fuel --
   ----------------------

   procedure Test_Saving_Fuel is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Trader : constant Modular_Build := Design (Kind_Trader);
      Port   : constant Vector_3 := (190.0, 110.0, 0.0);
      --  Low above the planet

      type Trip_Type is
         record
            Arrived  : Natural := 0;
            Lost     : Natural := 0;
            Used     : Real    := 0.0;
            --  Fuel that those that arrived used, in m/s for each
            Coasted  : Real    := 0.0;
            --  The share of the time that engines were off
            Fastest  : Real    := 0.0;
            Finish   : Real    := 0.0;
            World    : Flock.Worlds.World_Type;
         end record;

      function Fly
        (Start      : Flock.Worlds.World_Type;
         Fuel       : Share_Type;
         Saves      : Boolean;
         Behaviours : Flock.Behaviours.Behaviour_List;
         Steps      : Positive := 2_000)
         return Trip_Type;
      --  Let the traders of team 1 fly to their haven

      function Delivery
        (Fuel  : Share_Type;
         Saves : Boolean;
         Seed  : Positive := 1)
         return Trip_Type
      is (Fly (Flock.Scenarios.Delivery ([1 => 6], Seed), Fuel, Saves,
               Flock.Scenarios.Delivery_Behaviours
                 (Flock.Scenarios.Ship_Character (Kind_Trader))));

      function Lone_Trip
        (Has_Air  : Boolean;
         Position : Vector_3)
         return Trip_Type;
      --  One trader that saves fuel, around a planet with or without air

      function Convoy_Trip
        (Rock     : Boolean;
         Velocity : Vector_3 := Zero)
         return Trip_Type;
      --  One that flies 400 m without gravity, possibly with a rock halfway

      function Turns_Back
        (Speed_Left : Real;
         Saves      : Boolean;
         Speed      : Real := 0.0)
         return Boolean;
      --  Whether a light fighter goes home that is 150 m from its carrier,
      --  flies away from it at Speed, and can change its speed by Speed_Left

      -----------------
      -- Convoy_Trip --
      -----------------

      function Convoy_Trip
        (Rock     : Boolean;
         Velocity : Vector_3 := Zero)
         return Trip_Type
      is
         World : Flock.Worlds.World_Type := Empty_World;
         Route : Flock.Routes.Route_Type;
      begin
         Route.Waypoints.Append
           (Flock.Routes.Waypoint_Type'
              ((400.0, 0.0, 0.0), 20.0, others => <>));
         if Rock then
            World.Add_Obstacle
              ((Id       => 1,
                Position => (200.0, 1.0, 0.0),
                Radius   => 15.0,
                others   => <>));
         end if;
         World.Add_Boid (New_Boid (1, Zero, Velocity));
         World.Set_Route (1, Route);
         World.Set_Haven (1);
         return Fly
           (World, 0.006, True,
            Flock.Scenarios.Convoy_Behaviours
              (Flock.Scenarios.Ship_Character (Kind_Trader)));
      end Convoy_Trip;

      ---------
      -- Fly --
      ---------

      function Fly
        (Start      : Flock.Worlds.World_Type;
         Fuel       : Share_Type;
         Saves      : Boolean;
         Behaviours : Flock.Behaviours.Behaviour_List;
         Steps      : Positive := 2_000)
         return Trip_Type
      is
         Build  : constant Modular_Build := Trader.With_Fuel (Fuel);
         Teams  : Flock.Behaviours.Team_Behaviours;
         Burnt  : Natural := 0;
         Total  : Natural := 0;
      begin
         Teams.Set_Team (1, Behaviours);
         return Trip : Trip_Type := (World => Start, others => <>) do
            Trip.World.Set_Ship (1, Build, Flock.Boids.Newtonian);
            Trip.World.Set_Fighters
              (1, Flock.Scenarios.Delivery_Habits
                    ((Saves_Fuel => Saves, others => <>)));
            for Step in 1 .. Steps loop
               exit when Trip.World.Boid_Count = 0;
               Flock.Simulation.Step (Trip.World, Teams, Time_Step => 0.1);
               for Boid of Trip.World.Boids loop
                  Total := @ + 1;
                  Burnt := @ + (if Boid.Engine > 0.0 then 1 else 0);
                  Trip.Fastest := Real'Max (@, Norm (Boid.Velocity));
               end loop;
            end loop;
            Trip.Arrived := Trip.World.Arrivals.Last_Index;
            Trip.Lost := Trip.World.Lost_Count;
            Trip.Coasted := 1.0 - Real (Burnt) / Real (Total);
            for Arrival of Trip.World.Arrivals loop
               Trip.Used := @
                 + (Fuel - Arrival.Fuel) / Fuel * Build.Speed_Left
                   / Real (Trip.Arrived);
               Trip.Finish := Arrival.Time;
            end loop;
         end return;
      end Fly;

      ---------------
      -- Lone_Trip --
      ---------------

      function Lone_Trip
        (Has_Air  : Boolean;
         Position : Vector_3)
         return Trip_Type
      is
         World : Flock.Worlds.World_Type :=
                   Flock.Worlds.Create
                     (Flock.Gravity.Point_Mass_Gravity'(null record));
         Route : Flock.Routes.Route_Type;
         Boid  : Flock.Boids.Boid_Type := New_Boid (1, Position);
      begin
         World.Add_Obstacle
           ((Id         => 1,
             Radius     => Flock.Scenarios.Planet_Radius,
             Mu         => Flock.Scenarios.Planet_Mu,
             Atmosphere =>
               (Surface_Density => (if Has_Air then 1.2 else 0.0),
                Scale_Height    => 15.0,
                Height          => 60.0),
             others     => <>));
         Route.Waypoints.Append
           (Flock.Routes.Waypoint_Type'
              (Port, 25.0, Flock.Scenarios.Port_Speed));
         Boid.Drag_Area := 0.03;
         World.Add_Boid (Boid);
         World.Set_Route (1, Route);
         World.Set_Haven (1);
         return Fly
           (World, 0.01, True,
            Flock.Scenarios.Delivery_Behaviours
              (Flock.Scenarios.Ship_Character (Kind_Trader)));
      end Lone_Trip;

      ----------------
      -- Turns_Back --
      ----------------

      function Turns_Back
        (Speed_Left : Real;
         Saves      : Boolean;
         Speed      : Real := 0.0)
         return Boolean
      is
         Distance : constant := 150.0;
         Folder : constant String :=
                    (if Ada.Directories.Exists ("ships") then "ships/"
                     else "../ships/");
         Habits : constant Flock.Worlds.Fighter_Type :=
                    (Saves_Fuel => Saves, others => <>);
         World  : Flock.Worlds.World_Type := Empty_World;
         Teams  : Flock.Behaviours.Team_Behaviours;
         Ship   : Flock.Boids.Boid_Type :=
                    New_Boid (2, (Distance, 0.0, 0.0), (Speed, 0.0, 0.0));
      begin
         World.Add_Boid (New_Boid (1, Zero));
         World.Set_Ship
           (1, Flock.Builds.Modular.Files.Read (Folder & "carrier.ship"),
            Flock.Boids.Newtonian);
         World.Add_Boid (New_Boid (3, (2_000.0, 0.0, 0.0), Team => 2));
         --  Too far away to fire
         World.Set_Ship (2, Trader, Flock.Boids.Newtonian);
         declare
            Build : constant Modular_Build :=
                      Design (Kind_Light_Fighter).With_Fuel
                        (Speed_Left / Design (Kind_Light_Fighter).Speed_Left);
         begin
            Flock.Boids.Board (Ship, Build, Flock.Boids.Newtonian);
            Ship.Home := 1;
            World.Add_Boid (Ship, Build);
         end;
         World.Set_Fighters (1, Habits);
         World.Set_Fighters (2);
         for Step in 1 .. 2 loop
            Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
         end loop;
         return World.Boid (World.Find (2)).Returning;
      end Turns_Back;

   begin
      declare
         Burning : Modular_Build := Trader.With_Fuel (0.01);
         Before  : constant Real := Burning.Speed_Left;
      begin
         Burning.Use_Engine (2.0, 5.0);
         Check ("saving fuel: a ship knows by how much its speed can change",
                abs (Before - Burning.Speed_Left - 10.0) < 0.1
                and then Trader.With_Fuel (0.0).Speed_Left = 0.0
                and then Elite.Viper.Speed_Left = Real'Last);
      end;

      declare
         Little : constant Trip_Type := Delivery (0.006, Saves => True);
         Usual  : constant Trip_Type := Delivery (0.006, Saves => False);
         More   : constant Trip_Type := Delivery (0.015, Saves => True);
         Usual2 : constant Trip_Type := Delivery (0.015, Saves => False);
      begin
         Ada.Text_IO.Put_Line
           ("  with little fuel" & Little.Arrived'Image & " savers and"
            & Usual.Arrived'Image & " others arrived; with more, they used"
            & Integer (More.Used)'Image & " and" & Integer (Usual2.Used)'Image
            & " m/s, and coasted" & Integer (100.0 * More.Coasted)'Image
            & " and" & Integer (100.0 * Usual2.Coasted)'Image
            & "% of the time");
         Check ("saving fuel: ships arrive with fuel that is too little for"
                & " others",
                Little.Arrived = 6 and then Usual.Arrived = 0
                and then Usual.Lost = 6);
         Check ("saving fuel: with enough for all, they use less than half",
                More.Arrived = 6 and then Usual2.Arrived = 6
                and then More.Used < 0.5 * Usual2.Used);
         Check ("saving fuel: they coast most of the time",
                More.Coasted > 0.6 and then Usual2.Coasted < 0.3);
         Check ("saving fuel: gravity makes them faster than others",
                More.Fastest > Usual2.Fastest + 3.0
                and then More.Finish < Usual2.Finish);
      end;

      declare
         Full  : constant Trip_Type := Delivery (1.0, Saves => True);
         Usual : constant Trip_Type := Delivery (1.0, Saves => False);
      begin
         Check ("saving fuel: ships with full tanks do not bother",
                Full.Arrived = 6
                and then Full.Finish = Usual.Finish
                and then Full.Used = Usual.Used);
      end;

      declare
         Starts   : constant Vector_Array :=
                      [(-100.0, -300.0, 0.0), (0.0, -400.0, 0.0),
                       (-100.0, -700.0, 0.0), (-200.0, -500.0, 0.0)];
         Air      : Real := 0.0;
         Without  : Real := 0.0;
         Arrivals : Natural := 0;
      begin
         for Start of Starts loop
            declare
               First  : constant Trip_Type := Lone_Trip (True, Start);
               Second : constant Trip_Type := Lone_Trip (False, Start);
            begin
               Arrivals := @ + First.Arrived + Second.Arrived;
               Air := @ + First.Used / 4.0;
               Without := @ + Second.Used / 4.0;
            end;
         end loop;
         Ada.Text_IO.Put_Line
           ("  ships use" & Integer (Air)'Image & " m/s with air and"
            & Integer (Without)'Image & " without it;" & Arrivals'Image
            & " of 8 arrived");
         Check ("saving fuel: air slows ships down for free",
                Arrivals = 8 and then Air < 0.85 * Without);
      end;

      declare
         Free  : constant Trip_Type := Convoy_Trip (Rock => False);
         Rocky : constant Trip_Type := Convoy_Trip (Rock => True);
         Aimed : constant Trip_Type :=
                   Convoy_Trip (Rock => False, Velocity => (5.0, 0.0, 0.0));
      begin
         Check ("saving fuel: they also coast without gravity",
                Free.Arrived = 1 and then Free.Coasted > 0.7);
         Check ("saving fuel: past a rock that is in the way",
                Rocky.Arrived = 1 and then Rocky.Lost = 0);
         Check ("saving fuel: they do nothing if they get there anyway",
                Aimed.Arrived = 1 and then Aimed.Used < 0.5);
         --  They only have a plan after the first step
      end;

      declare
         World : Flock.Worlds.World_Type := Empty_World;
         Route : Flock.Routes.Route_Type;
      begin
         Route.Waypoints.Append
           (Flock.Routes.Waypoint_Type'((20.0, 0.0, 0.0), 5.0, 8.0));
         World.Add_Boid (New_Boid (1, Zero, (9.0, 0.0, 0.0)));
         World.Add_Boid (New_Boid (2, Zero, (7.0, 0.0, 0.0)));
         World.Set_Route (1, Route);
         World.Set_Haven (1);
         for Step in 1 .. 40 loop
            World.Step ([1 .. World.Boid_Count => Zero], 0.1);
         end loop;
         Check ("saving fuel: ships that are too fast cannot stop at a port",
                World.Arrived.Last_Index = 1
                and then World.Arrived.First_Element = 2);
      end;

      Check ("saving fuel: fighters with small tanks stay with the enemy",
             not Turns_Back (100.0, Saves => True)
             and then Turns_Back (100.0, Saves => False));
      Check ("saving fuel: until they need what is left to go home",
             Turns_Back (40.0, Saves => True));
      Check ("saving fuel: which is sooner if they fly away from it",
             Turns_Back (100.0, Saves => True, Speed => 40.0));
      Check ("saving fuel: the tanks of fighters in a hangar can be small",
             Flock.Builds.Modular.Files.Read
               ((if Ada.Directories.Exists ("ships") then "ships/"
                 else "../ships/") & "carrier.ship")
               .With_Fuel (0.05).Fighter.Fuel_Share < 0.051);
   end Test_Saving_Fuel;

   ------------------
   -- Test_Shields --
   ------------------

   procedure Test_Shields is
      use Flock.Builds;
      use Flock.Builds.Modular;

      Ahead  : constant Vector_3 := (-1.0, 0.0, 0.0);
      Behind : constant Vector_3 := (1.0, 0.0, 0.0);
      --  Ways that hits from there go

      function Has
        (Build     : Build_Interface'Class;
         Fore, Aft : Real)
         return Boolean
      is (Build.Shield_Conditions'Length = 2
          and then Close (Build.Shield_Conditions (1), Fore)
          and then Close (Build.Shield_Conditions (2), Aft));

      function Hit (Damage : Real; Direction : Vector_3) return Hit_Array
      is ([(Beam, Damage, Direction, (0.5, 0.5, 0.5), others => <>)]);

      procedure Break_Generator (Build : in out Modular_Build);
      --  Wear out one part of a ship, as a hit would

      ---------------------
      -- Break_Generator --
      ---------------------

      procedure Break_Generator (Build : in out Modular_Build) is
         Parts : Part_Array := Build.Parts;
      begin
         for Part of Parts loop
            if Part.Kind = Shield_Generator then
               Part.Worn := Part.Strength;
            end if;
         end loop;
         Build := Create (Build.Performance.Kind, Parts);
      end Break_Generator;

      Viper  : Elite.Elite_Build := Elite.Viper.With_Shields;
      Scout  : constant Modular_Build := Design (Flock.Ships.Kind_Scout);
      Safe   : constant Modular_Build := Scout.With_Shields;
      Target : Modular_Build := Safe;
   begin
      Check ("shields: ships have none unless they get them",
             Elite.Viper.Shield_Conditions'Length = 0
             and then Scout.Shield_Conditions'Length = 0);

      --  180 energy and 128 on each side
      Viper.Take_Damage (Hit (96.0, Ahead));
      Check ("shields: they take damage before the ship does",
             Has (Viper, 0.25, 1.0) and then Viper.Condition = 1.0);
      Viper.Take_Damage (Hit (122.0, Ahead));
      Check ("shields: and the ship what they cannot take",
             Has (Viper, 0.0, 1.0) and then Close (Viper.Condition, 0.5));
      Viper.Take_Damage (Hit (128.0, Behind));
      Check ("shields: the back has its own",
             Has (Viper, 0.0, 0.0) and then Close (Viper.Condition, 0.5));
      Viper.Recover (8.0);
      Check ("shields: they recharge with the energy of an Elite ship",
             Has (Viper, 0.125, 0.125)
             and then Close (Viper.Condition, 0.5));

      Viper := Elite.Viper.With_Energy (40.0).With_Shields;
      Viper.Take_Damage (Hit (64.0, Ahead));
      Viper.Recover (1.0);
      Check ("shields: but leave it a quarter of its energy",
             Has (Viper, 0.5, 1.0)
             and then Close (Viper.Condition, 44.0 / 180.0));
      Viper.Take_Damage (Hit (64.0, Ahead));
      Viper.Recover (1.0);
      Check ("shields: unless they are nearly empty",
             Has (Viper, 2.0 / 128.0, 1.0)
             and then Close (Viper.Condition, 46.0 / 180.0));
      Viper := Elite.Viper.With_Energy (0.05).With_Shields;
      Viper.Take_Damage (Hit (128.0, Ahead));
      Viper.Recover (0.001);
      Check ("shields: they never take the last energy",
             not Viper.Is_Destroyed);

      --  A scout has 90 on each side, and gains 3 per second with full power
      Check ("shields: a generator makes a ship heavier and slower",
             Safe.Mass > Scout.Mass and then Safe.Power < 1.0
             and then Safe.Performance.Acceleration
                      < Scout.Performance.Acceleration);
      Target.Take_Damage (Hit (45.0, Ahead));
      Check ("shields: no part is damaged behind them",
             Has (Target, 0.5, 1.0)
             and then (for all Part of Target.Part_Conditions =>
                         Part = 1.0));
      Target.Recover (5.0);
      Check ("shields: they need power to recharge",
             Has (Target, 0.5 + 15.0 * Safe.Power / 90.0, 1.0));
      Target.Recover (1_000.0);
      Check ("shields: up to the maximum", Has (Target, 1.0, 1.0));
      Target.Take_Damage
        ([(Blast, 100.0, Behind, (0.5, 0.5, 0.5), others => <>)]);
      Check ("shields: they take blasts too",
             Has (Target, 1.0, 0.0)
             and then not (for all Part of Target.Part_Conditions =>
                             Part = 1.0));
      Break_Generator (Target);
      Check ("shields: without a generator they are gone",
             Target.Shield_Conditions'Length = 0);
      Target := Safe;
      Break_Generator (Target);
      Target.Take_Damage (Hit (50.0, Ahead));
      Check ("shields: and do not stop anything",
             not (for all Part of Target.Part_Conditions (1 .. 12) =>
                    Part = 1.0));

      --  Two Vipers with a little less than one shot left at the front, that
      --  face each other, and then two with full shields
      for Full in Boolean loop
         declare
            World : Flock.Worlds.World_Type := Empty_World;
         begin
            Viper := Elite.Viper.With_Shields;
            if not Full then
               Viper.Take_Damage (Hit (123.0, Ahead));
            end if;
            World.Add_Boid (New_Boid (1, Zero, (0.1, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (50.0, 0.0, 0.0), (-0.1, 0.0, 0.0), 2));
            for Team in Team_Id range 1 .. 2 loop
               World.Set_Ship (Team, Viper, Flock.Boids.Newtonian);
               World.Set_Fighters (Team, (others => <>));
            end loop;
            for Step in 1 .. 50 loop
               World.Step ([1 .. World.Boid_Count => Zero], 0.1);
               exit when World.Boid (1).Shots (1).Hit = 2;
            end loop;
            Check ("shields: a shot says whether one stopped it, "
                   & (if Full then "full" else "empty"),
                   World.Boid (1).Shots (1).Hit = 2
                   and then World.Boid (1).Shots (1).Shielded = Full
                   and then (World.Boid (2).Condition = 1.0) = Full);
         end;
      end loop;
   end Test_Shields;

   --------------------
   -- Test_Explodium --
   --------------------

   procedure Test_Explodium is
      use Flock.Builds.Modular;

      Shots : constant := 1_000;
      Small : constant Vector_3 := (0.2, 0.2, 0.2);

      --  A power plant in the middle, a tank close to it, and cargo that is
      --  a little further away and far away

      Plant : constant := 2;
      Tank  : constant := 3;
      Near  : constant := 4;
      Far   : constant := 5;

      Parts : constant Part_Array :=
                [(Kind => Hull, Mass => 6.0, Extent => (2.0, 1.0, 1.0),
                  Strength => 1_000.0, others => <>),
                 (Kind => Power_Plant, Mass => 1.0, Extent => Small,
                  Strength => 20.0, Output => 2.0, others => <>),
                 (Kind => Fuel_Tank, Mass => 1.0,
                  Position => (0.0, 0.0, 0.42), Extent => Small,
                  Strength => 20.0, Capacity => 1.0, Fuel => 1.0,
                  others => <>),
                 (Kind => Cargo, Mass => 1.0,
                  Position => (0.45, 0.0, 0.0), Extent => Small,
                  Strength => 100.0, others => <>),
                 (Kind => Cargo, Mass => 1.0,
                  Position => (1.5, 0.0, 0.0), Extent => Small,
                  Strength => 100.0, others => <>)];

      Plain  : constant Modular_Build :=
                 Create (Flock.Ships.Kind_Scout, Parts);
      Loaded : constant Modular_Build :=
                 Plain.With_Explodium ([0.0, 40.0, 60.0, 0.0, 0.0]);

      function Shot
        (Build  : Modular_Build;
         Number : Positive;
         Damage : Real := 40.0)
         return Modular_Build;
      --  After a beam from below through the plant, which gets half of the
      --  damage. Number only changes what chance does.

      ----------
      -- Shot --
      ----------

      function Shot
        (Build  : Modular_Build;
         Number : Positive;
         Damage : Real := 40.0)
         return Modular_Build
      is
      begin
         return Hit : Modular_Build := Build do
            Hit.Take_Damage
              ([(Damage    => Damage,
                 Direction => (0.0, 1.0, 0.0),
                 Place     => (0.5, Real (Number) / Real (Shots), 0.5),
                 others    => <>)]);
         end return;
      end Shot;

      Exploded, Chains, In_Steps : Natural := 0;
      Right_Damage, Once, Same, Never : Boolean := True;
   begin
      for I in 1 .. Shots loop
         declare
            use type Flock.Builds.Explosion_Array;
            Hit   : constant Modular_Build := Shot (Loaded, I);
            Count : constant Natural := Hit.Explosions'Length;
            Left  : constant Flock.Builds.Condition_Array :=
                      Hit.Part_Conditions;
            Worn  : Modular_Build := Loaded;
         begin
            Never := @ and then Shot (Plain, I).Explosions'Length = 0;
            Same := @ and then Shot (Loaded, I).Explosions = Hit.Explosions;
            if Count > 0 then
               Exploded := @ + 1;
               Once := @ and then Count <= 2
                 and then Hit.Explosions (1).Part = Plant;
               Right_Damage := @
                 and then Left (Plant) = 0.0
                 and then Left (Near) < 1.0
                 and then Left (Tank) < Left (Near)
                 and then Left (Far) = 1.0
                 and then Close (Left (1),
                                 (if Count = 1 then 0.94 else 0.88));
            end if;
            if Count = 2 then
               Chains := @ + 1;
               Once := @ and then Hit.Explosions (2).Part = Tank
                 and then Hit.Fuel = 0.0;
            end if;

            for Step in 1 .. 4 loop
               Worn := Shot (Worn, I, Damage => 10.0);
            end loop;
            if (for some E of Worn.Explosions => E.Part = Plant) then
               In_Steps := @ + 1;
            end if;
         end;
      end loop;
      Ada.Text_IO.Put_Line
        ("     explodium: of" & Shots'Image & " broken plants,"
         & Exploded'Image & " exploded," & Chains'Image
         & " with the tank, and" & In_Steps'Image & " after four hits");
      Check ("explodium: nothing explodes without it", Never);
      Check ("explodium: 4 of 10 parts explode when they break",
             Exploded in 330 .. 460);
      Check ("explodium: as many do after several small hits",
             In_Steps in 330 .. 460);
      Check ("explodium: near parts and the hull are damaged, far ones not",
             Right_Damage);
      Check ("explodium: some explosions set off another",
             Chains in Exploded / 4 .. Exploded / 2);
      Check ("explodium: but nothing explodes twice", Once);
      Check ("explodium: the same hit always does the same", Same);
      Check ("explodium: an empty tank has none",
             Loaded.Explodium (Tank) = 60.0
             and then Close (Loaded.With_Fuel (0.5).Explodium (Tank), 30.0)
             and then (for all I in 1 .. Shots =>
                         Shot (Loaded.With_Fuel (0.0), I).Explosions'Length
                         <= 1));
   end Test_Explodium;

   ----------------------
   -- Test_Part_Damage --
   ----------------------

   procedure Test_Part_Damage is
      use Flock.Builds;
      use Flock.Builds.Modular;
      use Flock.Ships;

      Small  : constant Vector_3 := (0.2, 0.2, 0.2);
      Middle : constant Vector_3 := (0.5, 0.5, 0.5);
      Ahead  : constant Vector_3 := (1.0, 0.0, 0.0);

      --  A ship of 4 m long, with a drive at the back, armour at the front,
      --  a turret on top and a missile rack below

      Parts  : constant Part_Array :=
                 [(Kind => Hull, Mass => 6.0, Extent => (2.0, 1.0, 1.0),
                   Strength => 100.0, others => <>),
                  (Kind => Drive, Mass => 2.0, Position => (-2.0, 0.0, 0.0),
                   Extent => Small, Strength => 20.0, Thrust => 50.0,
                   others => <>),
                  (Kind => Armour, Mass => 1.0, Position => (1.5, 0.0, 0.0),
                   Extent => (0.7, 1.0, 1.0), Strength => 80.0,
                   Protection => 0.5, others => <>),
                  (Kind => Weapon, Mass => 1.0, Position => (0.0, 1.5, 0.0),
                   Extent => (0.5, 0.5, 0.5), Strength => 20.0,
                   Needs => 1.0, others => <>),
                  (Kind => Missile_Rack, Mass => 1.0,
                   Position => (0.0, -1.5, 0.0), Extent => (0.5, 0.5, 0.5),
                   Strength => 20.0, Missiles => 2, others => <>),
                  (Kind => Fuel_Tank, Mass => 1.0,
                   Position => (0.0, 0.0, 0.8), Extent => Small,
                   Strength => 20.0, Capacity => 1.0, Fuel => 1.0,
                   others => <>),
                  (Kind => Sensors, Mass => 1.0,
                   Position => (0.0, 0.0, -0.8), Extent => Small,
                   Strength => 20.0, Sight => 200.0, others => <>),
                  (Kind => Power_Plant, Mass => 1.0,
                   Position => (-1.0, 0.0, 0.0), Extent => Small,
                   Strength => 20.0, Output => 2.0, others => <>)];

      function Shot
        (Damage    : Real;
         Direction : Vector_3;
         Place     : Vector_3 := Middle;
         Kind      : Hit_Kind := Beam)
         return Modular_Build;
      --  The ship after one hit

      function Left
        (Build : Modular_Build;
         Kind  : Part_Kind)
         return Real;
      --  The condition of the part of this kind

      ----------
      -- Left --
      ----------

      function Left
        (Build : Modular_Build;
         Kind  : Part_Kind)
         return Real
      is
      begin
         for I in Parts'Range loop
            if Parts (I).Kind = Kind then
               return Build.Part_Conditions (I);
            end if;
         end loop;
         raise Program_Error;
      end Left;

      ----------
      -- Shot --
      ----------

      function Shot
        (Damage    : Real;
         Direction : Vector_3;
         Place     : Vector_3 := Middle;
         Kind      : Hit_Kind := Beam)
         return Modular_Build
      is
      begin
         return Build : Modular_Build := Create (Kind_Scout, Parts) do
            Build.Take_Damage
              ([(Kind, Damage, Direction, Place, others => <>)]);
         end return;
      end Shot;

      Top    : constant Vector_3 := (0.5, 0.875, 0.5);
      Bottom : constant Vector_3 := (0.5, 0.125, 0.5);
      Right  : constant Vector_3 := (0.0, 0.0, 1.0);
      Hit    : Modular_Build;
   begin
      Hit := Shot (8.0, Ahead);
      Check ("damage: a beam from behind goes through drive, plant and hull",
             Close (Left (Hit, Drive), 0.8)
             and then Close (Left (Hit, Power_Plant), 0.9)
             and then Close (Left (Hit, Hull), 0.98)
             and then Left (Hit, Weapon) = 1.0);
      Check ("damage: armour does not help against that",
             Left (Hit, Armour) = 1.0);
      Check ("damage: a damaged drive pushes less hard",
             Close (Hit.Performance.Acceleration,
                    0.8 * Create (Kind_Scout, Parts)
                          .Performance.Acceleration));
      Hit := Shot (8.0, -Ahead);
      Check ("damage: from the front, armour stops its share first",
             Close (Left (Hit, Armour), 0.95)
             and then Close (Left (Hit, Power_Plant), 0.9)
             and then Close (Left (Hit, Drive), 0.95)
             and then Close (Left (Hit, Hull), 0.99));
      Hit := Shot (100.0, Ahead);
      Check ("damage: a broken part takes no more than it can",
             Left (Hit, Drive) = 0.0
             and then Close (Left (Hit, Hull), 0.4));
      Check ("damage: and does not work",
             Hit.Performance.Acceleration = 0.0
             and then Hit.Performance.Weapon_Count = 0);

      Hit := Shot (10.0, Right, Top);
      Check ("damage: a turret takes all of a shot that misses the hull",
             Close (Left (Hit, Weapon), 0.5) and then Hit.Condition = 1.0
             and then Hit.Performance.Weapon_Count = 1);
      Hit := Shot (30.0, Right, Top);
      Check ("damage: and can be shot off",
             Hit.Performance.Weapon_Count = 0
             and then Close (Hit.Condition, 0.9));
      Check ("damage: a broken rack loses its missiles",
             Shot (10.0, Right, Bottom).Missiles = 2
             and then Shot (20.0, Right, Bottom).Missiles = 0);

      Hit := Shot (100.0, Right);
      Check ("damage: from the side, it breaks the tank and the sensors",
             Left (Hit, Fuel_Tank) = 0.0 and then Left (Hit, Sensors) = 0.0
             and then Left (Hit, Drive) = 1.0);
      Check ("damage: a broken tank loses its fuel", Hit.Fuel = 0.0);
      Check ("damage: without sensors a pilot sees less far",
             Hit.Performance.Sight = Naked_Eye);
      Check ("damage: a shot past everything grazes the hull",
             Close (Shot (10.0, Ahead, (0.5, 0.99, 0.01)).Condition, 0.9));

      Hit := Shot (40.0, (0.0, -1.0, 0.0), Kind => Blast);
      Check ("damage: a blast from above only hurts what faces it",
             Left (Hit, Weapon) < 1.0 and then Left (Hit, Hull) < 1.0
             and then Left (Hit, Missile_Rack) = 1.0
             and then Left (Hit, Fuel_Tank) = 1.0
             and then Left (Hit, Power_Plant) = 1.0);
      Hit := Shot (1_000.0, Ahead);
      Check ("damage: too much of it destroys the ship",
             Hit.Is_Destroyed and then Hit.Condition = 0.0);
   end Test_Part_Damage;

   ---------------------------
   -- Test_Planet_Encounter --
   ---------------------------

   procedure Test_Planet_Encounter is
      Boid_Count : constant := 50;

      function Run
        (Seed  : Integer;
         Avoid : Boolean)
         return Flock.Worlds.World_Type;

      ---------
      -- Run --
      ---------

      function Run
        (Seed  : Integer;
         Avoid : Boolean)
         return Flock.Worlds.World_Type
      is
         Behaviours : constant Flock.Behaviours.Behaviour_List :=
                        Flock.Scenarios.Planet_Behaviours (Avoid);
      begin
         return World : Flock.Worlds.World_Type :=
           Flock.Scenarios.Planet_Encounter (Boid_Count, 1, Seed)
         do
            for Step in 1 .. 1_800 loop
               Flock.Simulation.Step (World, Behaviours, 0.1);
            end loop;
         end return;
      end Run;

   begin
      for Seed in 1 .. 3 loop
         declare
            Avoiding : constant Flock.Worlds.World_Type := Run (Seed, True);
            Careless : constant Flock.Worlds.World_Type := Run (Seed, False);
            Past     : Natural := 0;
         begin
            for Boid of Avoiding.Boids loop
               if Boid.Position.X > 0.0 then
                  Past := @ + 1;
               end if;
            end loop;
            Ada.Text_IO.Put_Line
              ("     seed" & Seed'Image & ": lost"
               & Avoiding.Lost_Count'Image & " avoiding,"
               & Careless.Lost_Count'Image & " not avoiding;"
               & Past'Image & " got past");
            Check ("avoidance saves boids, seed" & Seed'Image,
                   Avoiding.Lost_Count < Careless.Lost_Count);
            Check ("at least 90% get past the planet, seed" & Seed'Image,
                   Past * 10 >= Boid_Count * 9);
         end;
      end loop;
   end Test_Planet_Encounter;

   ---------------------
   -- Test_Priorities --
   ---------------------

   procedure Test_Priorities is
      --  With this gravity, Upwards is a force of (0, 3, 0) for each unit of
      --  weight. Forwards is (8, 0, 0).
      Gravity  : constant Vector_3 := (0.0, -3.0, 0.0);
      Upwards  : constant Flock.Behaviours.Gravity_Compensation
                            .Gravity_Compensation_Behaviour := (others => <>);
      Forwards : constant Flock.Behaviours.Cruising.Cruising_Behaviour :=
                   (Speed => 9.0, Response_Time => 1.0);
      Boid     : constant Flock.Boids.Boid_Type :=
                   (New_Boid (1, Zero, (1.0, 0.0, 0.0))
                    with delta Max_Thrust => 5.0);

      function Total
        (Up_First      : Real;
         Up_Later      : Real;
         Forward_Later : Real)
         return Vector_3;
      --  The total force, given the weight of each behaviour. Up_First has
      --  priority over the others.

      -----------
      -- Total --
      -----------

      function Total
        (Up_First      : Real;
         Up_Later      : Real;
         Forward_Later : Real)
         return Vector_3
      is
         List : Flock.Behaviours.Behaviour_List;
      begin
         --  The order in the list should not matter
         List.Append (Forwards, Forward_Later);
         List.Append (Upwards, Up_First, Priority => 1);
         List.Append (Upwards, Up_Later);
         return List.Total_Force (Boid, Gravity, Empty_World);
      end Total;

   begin
      Check ("everything fits",
             Close (Total (1.0, 0.0, 0.125), (1.0, 3.0, 0.0)));
      Check ("later behaviours share the thrust that is left",
             Close (Total (1.0, 0.0, 1.0), (4.0, 3.0, 0.0)));
      Check ("nothing is left",
             Close (Total (2.0, 0.0, 1.0), (0.0, 5.0, 0.0)));
      Check ("later behaviours cannot push against earlier ones",
             Close (Total (1.0, -0.5, 0.125), (1.0, 3.0, 0.0)));
      Check ("later behaviours can help earlier ones",
             Close (Total (1.0, 0.5, 0.0), (0.0, 4.5, 0.0)));
      Check ("an earlier behaviour that wants nothing changes nothing",
             Close (Total (0.0, -1.0, 0.125), (1.0, -3.0, 0.0)));

      --  Rounding can make a force of maximum thrust slightly too long
      declare
         List : Flock.Behaviours.Behaviour_List;
      begin
         List.Append (Upwards, 9.0, Priority => 1);
         List.Append (Upwards, -1.0);
         Check ("full thrust, with nothing useful to add",
                (for all I in 1 .. 1_000 =>
                   Close (Norm (List.Total_Force
                                  (Boid,
                                   (1.0, Real (I) / 7.0, Real (I) / 13.0),
                                   Empty_World)),
                          5.0)));
      end;
   end Test_Priorities;

   -------------------------
   -- Test_Rock_Encounter --
   -------------------------

   procedure Test_Rock_Encounter is
      Result     : constant Rock_Result :=
                     Fly_Past_Rock (Flock.Scenarios.Natural_Senses, True);
      All_Seeing : constant Rock_Result :=
                     Fly_Past_Rock ((others => <>), True);
   begin
      Ada.Text_IO.Put_Line
        ("     lost" & Result.Lost'Image & " with natural senses,"
         & All_Seeing.Lost'Image & " all-seeing; split in"
         & Result.Splits'Image & " of" & Integer'Image (Rock_Runs)
         & " runs");
      Check ("putting avoidance first saves every boid",
             Result.Lost = 0 and then All_Seeing.Lost = 0);
      Check ("the flock splits around the rock", Result.Splits > 0);
      Check ("the flock joins up again", Result.Rejoined = Rock_Runs);
      Check ("the flock still reaches its goal", Result.Arrived = Rock_Runs);
   end Test_Rock_Encounter;

   ----------------------------------
   -- Test_Rock_Without_Priorities --
   ----------------------------------

   procedure Test_Rock_Without_Priorities is
      Result     : constant Rock_Result :=
                     Fly_Past_Rock (Flock.Scenarios.Natural_Senses, False);
      All_Seeing : constant Rock_Result :=
                     Fly_Past_Rock ((others => <>), False);
   begin
      Ada.Text_IO.Put_Line
        ("     lost" & Result.Lost'Image & " with natural senses,"
         & All_Seeing.Lost'Image & " all-seeing");
      Check ("without priorities, some boids hit the rock", Result.Lost > 0);
      Check ("natural senses save boids from the rock",
             Result.Lost * 2 < All_Seeing.Lost);
   end Test_Rock_Without_Priorities;

   -----------------
   -- Test_Routes --
   -----------------

   procedure Test_Routes is
      function Travel
        (Repeats : Boolean;
         Steps   : Natural)
         return Flock.Worlds.World_Type;
      --  Two boids whose centre moves 1 m along X in each step, from X = 0,
      --  with waypoints at X = 5 and X = 10

      ------------
      -- Travel --
      ------------

      function Travel
        (Repeats : Boolean;
         Steps   : Natural)
         return Flock.Worlds.World_Type
      is
         Route : Flock.Routes.Route_Type;
      begin
         Route.Repeats := Repeats;
         for X of Vector_Array'[(5.0, 0.0, 0.0), (10.0, 0.0, 0.0)] loop
            Route.Waypoints.Append (Flock.Routes.Waypoint_Type'
                 (X, 0.5, others => <>));
         end loop;
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Set_Route (1, Route);
            World.Add_Boid (New_Boid (1, (-3.0, 0.0, 0.0), (1.0, 0.0, 0.0)));
            World.Add_Boid (New_Boid (2, (3.0, 0.0, 0.0), (1.0, 0.0, 0.0)));
            World.Add_Boid (New_Boid (3, (99.0, 0.0, 0.0), Team => 2));
            for Step in 1 .. Steps loop
               World.Step ([1 .. 3 => Zero], 1.0);
            end loop;
         end return;
      end Travel;

      function Goal_X (World : Flock.Worlds.World_Type) return Real
      is (World.Goal (1).Position.X);

   begin
      Check ("only teams with a route have a goal",
             Travel (False, 0).Has_Goal (1)
             and then not Travel (False, 0).Has_Goal (2));
      Check ("the centre must arrive, not one boid",
             Goal_X (Travel (False, 4)) = 5.0
             and then Travel (False, 4).Reached_Count (1) = 0);
      Check ("move on to the next waypoint",
             Goal_X (Travel (False, 5)) = 10.0
             and then Travel (False, 5).Reached_Count (1) = 1);
      Check ("the last waypoint stays the goal, reached once",
             Goal_X (Travel (False, 10)) = 10.0
             and then Travel (False, 10).Reached_Count (1) = 2
             and then Travel (False, 20).Reached_Count (1) = 2);
      Check ("a repeating route starts again",
             Goal_X (Travel (True, 10)) = 5.0
             and then Travel (True, 10).Reached_Count (1) = 2);
   end Test_Routes;

   ---------------------
   -- Test_Run_Length --
   ---------------------

   procedure Test_Run_Length is

      type Counter is limited new Flock.Output.Writer_Interface with
         record
            Frames : Natural := 0;
            Last   : Natural := 0;
            --  The step of the last frame
            Won_At : Natural := 0;
            --  The step of the first frame without enemies
         end record;

      overriding procedure Start_Run
        (Writer    : in out Counter;
         World     : Flock.Worlds.World_Type'Class;
         Time_Step : Positive_Real) is null;

      overriding procedure Write_Frame
        (Writer : in out Counter;
         World  : Flock.Worlds.World_Type'Class);

      overriding procedure Finish_Run (Writer : in out Counter) is null;

      function New_World (Teams : Team_Id) return Flock.Worlds.World_Type;
      --  A Cobra that is about to win from a ship that takes two hits, or
      --  that is of its own team if there is only one

      ---------------
      -- New_World --
      ---------------

      function New_World (Teams : Team_Id) return Flock.Worlds.World_Type is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
            World.Add_Boid
              (New_Boid (2, (50.0, 0.0, 0.0), (0.0, 0.0, 0.1), Teams));
            World.Set_Ship (1, Elite.Cobra_Mark_III);
            World.Set_Ship (2, Fragile_Builds.Fragile_Build'(Hits => 0));
            for Team in 1 .. Teams loop
               World.Set_Fighters (Team);
            end loop;
         end return;
      end New_World;

      -----------------
      -- Write_Frame --
      -----------------

      overriding procedure Write_Frame
        (Writer : in out Counter;
         World  : Flock.Worlds.World_Type'Class)
      is
      begin
         Writer.Frames := @ + 1;
         Writer.Last := World.Step_Count;
         if Writer.Won_At = 0 and then not World.Has_Enemies then
            Writer.Won_At := World.Step_Count;
         end if;
      end Write_Frame;

      Nothing : Flock.Behaviours.Behaviour_List;
      Teams   : Flock.Behaviours.Team_Behaviours;
   begin
      for Team in Team_Id range 1 .. 2 loop
         Teams.Set_Team (Team, Nothing);
      end loop;

      declare
         World  : Flock.Worlds.World_Type := New_World (Teams => 2);
         Writer : Counter;
      begin
         Flock.Simulation.Run (World, Teams, Writer, 0.1, 500);
         Check ("run length: a battle stops 50 steps after the last enemy",
                Writer.Won_At in 1 .. 20
                and then Writer.Last = Writer.Won_At + 50
                and then Writer.Frames = Writer.Last + 1);
      end;
      declare
         World  : Flock.Worlds.World_Type := New_World (Teams => 2);
         Writer : Counter;
      begin
         Flock.Simulation.Run (World, Teams, Writer, 0.1, 30);
         Check ("run length: but not later than it would have",
                Writer.Last = 30);
      end;
      declare
         World  : Flock.Worlds.World_Type := New_World (Teams => 1);
         Writer : Counter;
      begin
         Flock.Simulation.Run (World, Teams, Writer, 0.1, 200, 7);
         Check ("run length: a run that is not a battle goes on",
                Writer.Last = 200);
      end;
   end Test_Run_Length;

   -----------------
   -- Test_Senses --
   -----------------

   procedure Test_Senses is
      Alignment  : constant Flock.Behaviours.Alignment.Alignment_Behaviour
        := (Radius => 50.0, Response_Time => 1.0);
      Cohesion   : constant Flock.Behaviours.Cohesion.Cohesion_Behaviour
        := (Radius => 50.0, Response_Time => 1.0);
      Separation : constant Flock.Behaviours.Separation.Separation_Behaviour
        := (Radius => 50.0, others => <>);

      Forward : constant Vector_3 := (1.0, 0.0, 0.0);
      World   : Flock.Worlds.World_Type := Empty_World;

      function Watcher
        (Degrees   : Real;
         Teammates : Positive := Positive'Last;
         Velocity  : Vector_3 := (1.0, 0.0, 0.0))
         return Flock.Boids.Boid_Type
      is ((New_Boid (1, Zero, Velocity)
           with delta Senses =>
             (Field_Of_View => Degrees / 180.0 * Ada.Numerics.Pi,
              Max_Teammates => Teammates)));

   begin
      --  Ahead, to the side, and behind, at increasing distances
      World.Add_Boid (New_Boid (2, (30.0, 0.0, 0.0), Forward));
      World.Add_Boid (New_Boid (3, (0.0, 20.0, 0.0), Forward));
      World.Add_Boid (New_Boid (4, (-10.0, 0.0, 0.0), Forward));
      World.Add_Boid (New_Boid (5, (1.0, 0.0, 0.0), Forward, Team => 2));

      Check ("a full view includes boids behind",
             Close (Cohesion.Force (Watcher (360.0), Zero, World),
                    (20.0 / 3.0, 20.0 / 3.0, 0.0)));
      Check ("boids behind are out of view",
             Close (Cohesion.Force (Watcher (270.0), Zero, World),
                    (15.0, 10.0, 0.0)));
      Check ("a narrow view only includes boids ahead",
             Close (Cohesion.Force (Watcher (90.0), Zero, World),
                    (30.0, 0.0, 0.0)));
      Check ("a boid that is not moving sees all around",
             Close (Cohesion.Force
                      (Watcher (90.0, Velocity => Zero), Zero, World),
                    (20.0 / 3.0, 20.0 / 3.0, 0.0)));
      Check ("only the nearest teammate counts, whatever other teams do",
             Close (Cohesion.Force (Watcher (360.0, 1), Zero, World),
                    (-10.0, 0.0, 0.0)));
      Check ("the two nearest teammates count",
             Close (Cohesion.Force (Watcher (360.0, 2), Zero, World),
                    (-5.0, 10.0, 0.0)));
      Check ("hidden teammates do not use up attention",
             Close (Cohesion.Force (Watcher (270.0, 1), Zero, World),
                    (0.0, 20.0, 0.0)));
      Check ("alignment uses the same senses",
             Close (Alignment.Force
                      (Watcher (90.0, Velocity => (2.0, 0.0, 0.0)),
                       Zero, World),
                    (-1.0, 0.0, 0.0)));
      Check ("separation works all around",
             Separation.Force (Watcher (90.0, 1), Zero, World)
             = Separation.Force (Watcher (360.0), Zero, World));
   end Test_Senses;

   ------------------------------
   -- Test_Simultaneous_Update --
   ------------------------------

   --------------------------
   -- Test_Ship_Characters --
   --------------------------

   procedure Test_Ship_Characters is
   begin
      for Team in Team_Id range 1 .. 4 loop
         declare
            Runs   : constant := 2;
            Result : constant Rock_Result :=
                       Fly_Past_Rock
                         (Flock.Scenarios.Natural_Senses,
                          Prioritise => True,
                          Ships_Of   => Team,
                          Runs       => Runs);
         begin
            Ada.Text_IO.Put_Line
              ("     ship" & Team'Image & ": lost" & Result.Lost'Image
               & ", touched" & Result.Contacts'Image
               & ", split" & Result.Splits'Image
               & ", rejoined" & Result.Rejoined'Image);
            Check ("flock of ship" & Team'Image & " passes the rock safely",
                   Result.Lost = 0 and then Result.Contacts = 0);
            Check ("flock of ship" & Team'Image & " joins up and arrives",
                   Result.Rejoined = Runs and then Result.Arrived = Runs);
         end;
      end loop;
   end Test_Ship_Characters;

   ---------------------
   -- Test_Ship_Flock --
   ---------------------

   procedure Test_Ship_Flock is
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Flocking_Behaviours
                       (Flock.Scenarios.Team_Character (1));
      World      : Flock.Worlds.World_Type :=
                     Flock.Scenarios.Random_Flock (50, 1, 1);
      Again      : Flock.Worlds.World_Type :=
                     Flock.Scenarios.Random_Flock (50, 1, 1);
      Roll       : Real := 0.0;
   begin
      Flock.Scenarios.Set_All_Ships (World);
      Flock.Scenarios.Set_All_Ships (Again);
      for Step in 1 .. 1_200 loop
         Flock.Simulation.Step (World, Behaviours, 0.1);
         Flock.Simulation.Step (Again, Behaviours, 0.1);
         if Step > 1_000 then
            for Boid of World.Boids loop
               Roll := @ + abs Boid.Attitude.Roll_Rate / (200.0 * 50.0);
            end loop;
         end if;
      end loop;
      Ada.Text_IO.Put_Line ("     mean roll rate once settled:" & Roll'Image);
      Check ("ships form a flock",
             Flock.Metrics.Polarisation (World) > 0.95
             and then Flock.Metrics.Group_Count (World, 30.0) = 1);
      Check ("ships do not touch", World.Contact_Count = 0);
      Check ("ships in a settled flock hardly roll", Roll < 0.3);
      Check ("ships are repeatable", World.Boids = Again.Boids);
   end Test_Ship_Flock;

   --------------------
   -- Test_Ship_Rock --
   --------------------

   procedure Test_Ship_Rock is
      Result : constant Rock_Result :=
                 Fly_Past_Rock
                   (Flock.Scenarios.Natural_Senses,
                    Prioritise => True,
                    Ships_Of   => 1);
   begin
      Ada.Text_IO.Put_Line
        ("     lost" & Result.Lost'Image
         & ", split" & Result.Splits'Image
         & ", rejoined" & Result.Rejoined'Image
         & ", arrived" & Result.Arrived'Image);
      Check ("no ships hit the rock", Result.Lost = 0);
      Check ("ships join up again behind the rock",
             Result.Rejoined = Rock_Runs);
      Check ("ships reach their goal", Result.Arrived = Rock_Runs);
   end Test_Ship_Rock;

   ---------------------
   -- Test_Ship_Sizes --
   ---------------------

   procedure Test_Ship_Sizes is
      Separation : constant Flock.Behaviours.Separation.Separation_Behaviour
        := (Radius => 10.0, Between_Hulls => True, others => <>);
      Passing    : constant Flock.Behaviours.Passing.Passing_Behaviour :=
                     (Look_Ahead => 4.0, Clearance => 1.0,
                      Max_Range  => 50.0);

      function Force
        (Behaviour : Flock.Behaviours.Behaviour_Interface'Class;
         Position  : Vector_3;
         Velocity  : Vector_3 := Zero)
         return Vector_3;
      --  Force on a boid of radius 1 at the origin, moving at 5 m/s along
      --  +X, from one of radius 3

      -----------
      -- Force --
      -----------

      function Force
        (Behaviour : Flock.Behaviours.Behaviour_Interface'Class;
         Position  : Vector_3;
         Velocity  : Vector_3 := Zero)
         return Vector_3
      is
         Boid  : constant Flock.Boids.Boid_Type :=
                   (New_Boid (1, Zero, (5.0, 0.0, 0.0))
                    with delta Radius => 1.0);
         World : Flock.Worlds.World_Type := Empty_World;
      begin
         World.Add_Boid (Boid);
         World.Add_Boid
           ((New_Boid (2, Position, Velocity, Team => 2)
             with delta Radius => 3.0));
         return Behaviour.Force (Boid, Zero, World);
      end Force;

   begin
      Check ("ships have the size of the Oolite models, scaled",
             Close (Elite.Cobra_Mark_III.Performance.Radius, 2.908)
             and then Close (Elite.Thargoid.Performance.Radius, 3.446));

      Check ("separation between hulls",
             Close (Force (Separation, (9.0, 0.0, 0.0)), (-0.5, 0.0, 0.0))
             and then Close (Force (Separation, (13.0, 0.0, 0.0)),
                             (-0.1, 0.0, 0.0))
             and then Force (Separation, (14.1, 0.0, 0.0)) = Zero);
      Check ("separation is full, and no more, for overlapping ships",
             Close (Force (Separation, (2.0, 0.0, 0.0)), (-1.0, 0.0, 0.0)));

      --  Misses by 3 m in 2 s and wants 1 + 3 + 1: a = 2 * 2 / 2 ** 2
      Check ("ships steer clear of a coming collision",
             Close (Force (Passing, (20.0, 3.0, 0.0), (-5.0, 0.0, 0.0)),
                    (0.0, -1.0, 0.0)));
      Check ("ships that will miss are left alone",
             Force (Passing, (20.0, 5.1, 0.0), (-5.0, 0.0, 0.0)) = Zero);
      Check ("ships moving together are left alone",
             Force (Passing, (6.0, 0.0, 0.0), (5.0, 0.0, 0.0)) = Zero);

      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Random_Flock (100, 4, 1);
      begin
         World.Add_Boid
           (New_Boid (999, World.Boids.First_Element.Position));
         Flock.Scenarios.Set_All_Ships (World);
         Check ("ships do not start too close together",
                (for all A of World.Boids =>
                   (for all B of World.Boids =>
                      A.Id = B.Id
                      or else Norm (A.Position - B.Position)
                              >= A.Radius + B.Radius + 4.0)));
      end;
   end Test_Ship_Sizes;

   --------------------
   -- Test_Ship_Tour --
   --------------------

   procedure Test_Ship_Tour is
      Behaviours : Flock.Behaviours.Team_Behaviours;
      World      : Flock.Worlds.World_Type :=
                     Flock.Scenarios.Grand_Tour (60, 4, 1);
   begin
      for Team in Team_Id range 1 .. 4 loop
         Behaviours.Set_Team
           (Team,
            Flock.Scenarios.Tour_Behaviours
              (Character => Flock.Scenarios.Team_Character (Team)));
      end loop;
      Flock.Scenarios.Set_All_Ships (World);
      for Step in 1 .. 3_000 loop
         Flock.Simulation.Step (World, Behaviours, 0.1);
      end loop;
      Check ("four kinds of ship all fly the tour",
             (for all Team in Team_Id range 1 .. 4 =>
                World.Reached_Count (Team)
                  > Flock.Scenarios.Tour_Waypoint_Count));
      Check ("no ships are lost on the tour", World.Lost_Count = 0);
      Check ("teams pass each other without touching",
             World.Contact_Count = 0);
      Check ("Thargoids fly further than Cobras",
             World.Reached_Count (4) > World.Reached_Count (1));
   end Test_Ship_Tour;

   -----------------
   -- Test_Wander --
   -----------------

   procedure Test_Wander is
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Tour_Behaviours
                       (Character => Flock.Scenarios.Team_Character (1));
   begin
      for Seed in 1 .. 3 loop
         declare
            World : Flock.Worlds.World_Type :=
                      Flock.Scenarios.Wander (30, 1, Seed);
            Goal  : Flock.Vectors.Vector_3 := World.Goal (1).Position;
            Moves : Natural := 0;
            Fair  : Boolean := True;
         begin
            Flock.Scenarios.Set_All_Ships (World);
            for Step in 1 .. 3_000 loop
               Flock.Simulation.Step (World, Behaviours, 0.1);
               if World.Goal (1).Position /= Goal then
                  Moves := @ + 1;
                  Fair := @ and then World.Reached_Count (1) = Moves;
                  Goal := World.Goal (1).Position;
               end if;
            end loop;
            Check ("Cobras reach waypoints that move, seed" & Seed'Image,
                   Moves >= 5);
            Check ("waypoints move only when reached, seed" & Seed'Image,
                   Fair and then World.Reached_Count (1) = Moves);
            Check ("no wandering ships are lost, seed" & Seed'Image,
                   World.Lost_Count = 0);
         end;
      end loop;
   end Test_Wander;

   ----------------
   -- Test_Ships --
   ----------------

   procedure Test_Ships is
      use Flock.Ships;

      Dt   : constant := 0.1;
      Slow : constant Performance_Type :=
                Elite.Cobra_Mark_III.Performance;

      type Flight_Result is
         record
            Attitude    : Attitude_Type;
            Speed       : Non_Negative_Real;
            Time        : Real := 0.0;
            Most_Roll   : Real := 0.0;
            Overshoot   : Real := 0.0;
            In_Limits   : Boolean := True;
         end record;

      function Turn_To
        (Ship  : Performance_Type;
         Goal  : Vector_3;
         Speed : Real := 8.0)
         return Flight_Result;
      --  Start level at Speed along +X, and fly for 10 s asking for the
      --  velocity Goal. Time is when the ship first gets within 0.5 m/s of
      --  it, or 10 s. Overshoot is how far off it gets after that.
      --  Most_Roll is the total angle rolled.

      -------------
      -- Turn_To --
      -------------

      function Turn_To
        (Ship  : Performance_Type;
         Goal  : Vector_3;
         Speed : Real := 8.0)
         return Flight_Result
      is
         Slack   : constant := 1.0E-9;
         Arrived : Boolean := False;
      begin
         return R : Flight_Result :=
           (Attitude => Level ((1.0, 0.0, 0.0)), Speed => Speed, others => <>)
         do
            for Step in 1 .. 100 loop
               declare
                  Before : constant Flight_Result := R;
                  Wanted : constant Vector_3 :=
                             (Goal - R.Attitude.Forward * R.Speed) / 0.5;
                  Miss   : Real;
               begin
                  Fly (Ship, R.Attitude, R.Speed,
                       Steer (Ship, R.Attitude, R.Speed,
                              Clamp (Wanted, Ship.Acceleration), Dt),
                       Dt);
                  R.Most_Roll := @ + abs R.Attitude.Roll_Rate * Dt;
                  R.In_Limits := @
                    and then R.Speed in Ship.Min_Speed .. Ship.Max_Speed
                    and then abs (R.Speed - Before.Speed)
                             <= Ship.Acceleration * Dt + Slack
                    and then abs R.Attitude.Roll_Rate <= Ship.Max_Roll_Rate
                    and then abs R.Attitude.Pitch_Rate <= Ship.Max_Pitch_Rate
                    and then abs (R.Attitude.Roll_Rate
                                  - Before.Attitude.Roll_Rate)
                             <= Ship.Roll_Acceleration * Dt + Slack
                    and then abs (R.Attitude.Pitch_Rate
                                  - Before.Attitude.Pitch_Rate)
                             <= Ship.Pitch_Acceleration * Dt + Slack
                    and then Close (Norm (R.Attitude.Forward), 1.0)
                    and then Close (Norm (R.Attitude.Up), 1.0)
                    and then Close
                      (Dot (R.Attitude.Forward, R.Attitude.Up), 0.0);
                  Miss := Norm (R.Attitude.Forward * R.Speed - Goal);
                  if Arrived then
                     R.Overshoot := Real'Max (@, Miss);
                  elsif Miss < 0.5 then
                     Arrived := True;
                  else
                     R.Time := @ + Dt;
                  end if;
               end;
            end loop;
         end return;
      end Turn_To;

      Goals : constant Vector_Array :=
                [(12.0, 0.0, 0.0), (3.0, 0.0, 0.0), (0.0, 8.0, 0.0),
                 (0.0, -8.0, 0.0), (0.0, 0.0, 8.0), (0.0, 0.0, -8.0),
                 (-8.0, 0.0, 0.0), (-5.0, 1.0, -6.0), (6.0, -1.0, 5.0)];
   begin
      Check ("a Cobra has the limits of Oolite, scaled",
             Close (Slow.Max_Speed, 14.0)
             and then Close (Slow.Acceleration, 6.4)
             and then Slow.Max_Roll_Rate = 2.0
             and then Slow.Max_Pitch_Rate = 1.0);
      Check ("teams get different ships",
             Elite.Team_Ship (2).Performance.Kind = Kind_Fer_De_Lance
             and then Elite.Team_Ship (4).Performance.Kind = Kind_Thargoid
             and then Elite.Team_Ship (5).Performance.Kind = Kind_Cobra);

      Check ("right is on the right",
             Close (Right (Level ((1.0, 0.0, 0.0))), (0.0, 0.0, 1.0)));
      Check ("level flight, also straight up",
             (for all G of Goals =>
                Close (Level (G).Forward, Normalise (G))
                and then Close (Norm (Level (G).Up), 1.0)
                and then Close (Dot (Level (G).Up, G), 0.0)));

      for Team in Team_Id range 1 .. 4 loop
         declare
            Worst     : Real := 0.0;
            Overshoot : Real := 0.0;
            In_Limits : Boolean := True;
         begin
            for G of Goals loop
               declare
                  R : constant Flight_Result :=
                        Turn_To (Elite.Team_Ship (Team).Performance, G);
               begin
                  Worst := Real'Max (@, R.Time);
                  Overshoot := Real'Max (@, R.Overshoot);
                  In_Limits := @ and then R.In_Limits;
               end;
            end loop;
            Ada.Text_IO.Put_Line
              ("     ship" & Team'Image & ": slowest turn" & Worst'Image
               & " s, then up to" & Overshoot'Image & " m/s off");
            Check ("ship" & Team'Image & " keeps to its limits", In_Limits);
            Check ("ship" & Team'Image & " meets every goal", Worst < 6.0);
            Check ("ship" & Team'Image & " stays there", Overshoot < 0.6);
         end;
      end loop;

      Check ("no roll to climb, dive or change speed",
             (for all G of Goals (1 .. 4) =>
                Turn_To (Slow, G).Most_Roll < 1.0E-9));
      Check ("a quarter roll to turn aside",
             (for all G of Goals (5 .. 6) =>
                Close (Turn_To (Slow, G).Most_Roll,
                       Ada.Numerics.Pi / 2.0, 0.2)));
      Check ("a ship can stop",
             Turn_To (Slow, Zero).Speed < 0.01);
      Check ("a ship with a minimum speed cannot stop",
             Close (Turn_To ((Slow with delta Min_Speed => 2.0), Zero).Speed,
                    2.0));
      Check ("a ship at rest can turn round",
             Turn_To (Slow, (-8.0, 0.0, 0.0), Speed => 0.0).Time < 6.0);

      --  Small demands that the ship can meet are met exactly
      declare
         Attitude : Attitude_Type := Level ((1.0, 0.0, 0.0));
         Speed    : Non_Negative_Real := 8.0;
         Before   : Vector_3;
         Wanted   : Vector_3;
      begin
         for Step in 1 .. 50 loop
            Before := Attitude.Forward * Speed;
            Wanted := Attitude.Forward * 0.2 + Attitude.Up;
            Fly (Slow, Attitude, Speed,
                 Steer (Slow, Attitude, Speed, Wanted, Dt), Dt);
         end loop;
         Check ("a gentle acceleration is met",
                Close ((Attitude.Forward * Speed - Before) / Dt,
                       Wanted, 0.1));
      end;
   end Test_Ships;

   ----------------
   -- Test_Siege --
   ----------------

   procedure Test_Siege is
      World : Flock.Worlds.World_Type :=
                Flock.Scenarios.Siege ([4, 3, 5], [0, 1, 1], Seed => 3);
      Idle  : Flock.Behaviours.Behaviour_List;
      --  Empty

      function Height (Boid : Flock.Boids.Boid_Type) return Real
      is (Norm (Boid.Position) - Flock.Scenarios.Siege_Planet_Radius);

      Centre : array (Team_Id range 1 .. 3) of Vector_3 := [others => Zero];
      Sizes  : constant array (Team_Id range 1 .. 3) of Real :=
                 [4.0, 3.0, 5.0];
      Lowest : Real := Real'Last;
      Top    : Real := 0.0;
   begin
      for Boid of World.Boids loop
         Centre (Boid.Team) := @ + Boid.Position / Sizes (Boid.Team);
      end loop;
      Check ("siege: teams of a group start together",
             Norm (Centre (2) - Centre (3)) < 100.0);
      Check ("siege: attackers start further away",
             Norm (Centre (2)) > Norm (Centre (1)) + 200.0);

      --  A whole orbit without engines
      for Step in 1 .. 2_900 loop
         Flock.Simulation.Step (World, Idle, Time_Step => 0.1);
         for Boid of World.Boids loop
            if Boid.Team = 1 then
               Lowest := Real'Min (@, Height (Boid));
               Top := Real'Max (@, Height (Boid));
            end if;
         end loop;
      end loop;
      Check ("siege: defenders are in orbit above the air",
             Lowest > 60.0 and then Top < 350.0
             and then (for some Boid of World.Boids => Boid.Team = 1));
   end Test_Siege;

   -------------------------
   -- Test_Ships_In_World --
   -------------------------

   procedure Test_Ships_In_World is
      Planet : constant Obstacle_Type :=
                 (Id         => 1,
                  Radius     => 10.0,
                  Mu         => 1.0E4,
                  Atmosphere => (Surface_Density => 2.0,
                                 Scale_Height    => 10.0,
                                 Height          => 50.0),
                  others     => <>);
      World  : Flock.Worlds.World_Type :=
                 Flock.Worlds.Create
                   (Flock.Gravity.Point_Mass_Gravity'(null record));
      Seen   : Natural := 0;

      procedure See
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      ---------
      -- See --
      ---------

      procedure See
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real)
      is
         pragma Unreferenced (Offset, Distance);
      begin
         Seen := @ + Positive (Neighbour.Id);
      end See;

   begin
      World.Add_Obstacle (Planet);
      World.Add_Boid
        ((New_Boid (1, (30.0, 0.0, 0.0), (0.0, 5.0, 0.0))
          with delta Drag_Area => 1.0));
      World.Add_Boid (New_Boid (2, (30.0, 90.0, 0.0), (0.0, 99.0, 0.0)));
      World.Set_Ship (1, Elite.Cobra_Mark_III);
      Check ("a boid that boards a ship keeps to its top speed",
             Close (World.Boids.Element (2).Velocity, (0.0, 14.0, 0.0)));

      World.Step ([1 => Zero, 2 => Zero], 1.0);
      Check ("gravity and air do not affect ships",
             Close (World.Boids.Element (1).Velocity, (0.0, 5.0, 0.0))
             and then Close (World.Boids.Element (1).Position,
                             (30.0, 5.0, 0.0)));

      World := Empty_World;
      World.Add_Boid (New_Boid (1, Zero));
      World.Add_Boid (New_Boid (2, (5.0, 0.0, 0.0)));
      World.Add_Boid (New_Boid (3, (-5.0, 0.0, 0.0)));
      World.Set_Ship (1, Elite.Cobra_Mark_III);
      World.Set_Senses ((Field_Of_View => 3.0, Max_Teammates => 7));
      World.For_Each_Teammate (World.Boids.Element (1), 10.0, See'Access);
      Check ("a ship at rest looks ahead, not behind", Seen = 2);
   end Test_Ships_In_World;

   procedure Test_Simultaneous_Update is
      World      : Flock.Worlds.World_Type := Empty_World;
      Behaviours : constant Flock.Behaviours.Behaviour_List :=
                     Flock.Scenarios.Flocking_Behaviours;
   begin
      --  If the second boid saw the first one's new position, the two would
      --  no longer mirror each other.
      World.Add_Boid (New_Boid (1, (-2.0, 0.0, 0.0), (0.0, 1.0, 0.0)));
      World.Add_Boid (New_Boid (2, (2.0, 0.0, 0.0), (0.0, -1.0, 0.0)));
      for Step in 1 .. 20 loop
         Flock.Simulation.Step (World, Behaviours, 0.1);
      end loop;
      Check ("boids all react to the same state",
             World.Boids.First_Element.Position
             = -World.Boids.Last_Element.Position
             and then World.Boids.First_Element.Position
                      /= (-2.0, 0.0, 0.0));
   end Test_Simultaneous_Update;

   ------------------
   -- Test_Turrets --
   ------------------

   procedure Test_Turrets is
      use Flock.Builds.Modular;
      use Flock.Ships;

      Ahead : constant Vector_3 := (1.0, 0.0, 0.0);
      Up    : constant Vector_3 := (0.0, 1.0, 0.0);

      function Turret (Mount : Vector_3) return Laser_Type
      is (Reach => 100.0, Damage => 1.0, Interval => 0.1, Turret => True,
          Mount => Mount, others => <>);

      function Gun (Mount : Vector_3) return Part_Type
      is (Kind => Weapon, Mass => 1.0, Position => Mount,
          Laser => Turret (Mount),
          others => <>);

      Frame : constant Part_Array :=
                [(Kind => Hull, Mass => 6.0, Extent => (2.0, 1.0, 1.0),
                  Strength => 1.0E6, others => <>),
                 (Kind => Thrusters, Mass => 1.0, Torque => 20.0,
                  others => <>),
                 (Kind => Power_Plant, Mass => 1.0, Output => 1.0,
                  others => <>),
                 (Kind => Sensors, Mass => 1.0, Sight => 200.0,
                  others => <>)];

      function New_World
        (Guns  : Part_Array;
         Below : Boolean)
         return Flock.Worlds.World_Type;
      --  A ship with these turrets, an unarmed enemy 50 m above it, and
      --  another one 80 m below it if Below

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Guns  : Part_Array;
         Below : Boolean)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (1, Zero));
            World.Set_Ship
              (1, Create (Kind_Trader, Frame & Guns), Flock.Boids.Newtonian);
            World.Add_Boid (New_Boid (2, Up * 50.0, Team => 2));
            if Below then
               World.Add_Boid (New_Boid (3, Up * (-80.0), Team => 2));
            end if;
            World.Set_Ship
              (2, Create (Kind_Trader, Frame), Flock.Boids.Newtonian);
            World.Set_Fighters (1);
            World.Set_Fighters (2);
            for Step in 1 .. 2 loop
               World.Step ([1 .. World.Boid_Count => Zero], 0.1);
            end loop;
         end return;
      end New_World;

      Level : constant Attitude_Type := (others => <>);
      Over  : constant Attitude_Type := (Up => -Up, others => <>);
      World : Flock.Worlds.World_Type :=
                New_World ([Gun (Up), Gun (-Up)], Below => True);
   begin
      Check ("turrets: one on top covers what is above and beside it",
             Turret_Covers (Turret (Up), Level, Up)
             and then Turret_Covers (Turret (Up), Level, Ahead)
             and then not Turret_Covers (Turret (Up), Level, -Up));
      Check ("turrets: it turns over with the ship",
             Turret_Covers (Turret (Up), Over, -Up)
             and then not Turret_Covers (Turret (Up), Over, Up));
      Check ("turrets: one without a mount covers everything",
             Turret_Covers (Turret (Zero), Level, Up)
             and then Turret_Covers (Turret (Zero), Level, -Up));
      Check ("turrets: a fixed laser is not a turret",
             not Turret_Covers ((others => <>), Level, Ahead));

      Check ("turrets: each fires at the enemy on its own side",
             World.Boid (1).Target = 2
             and then World.Boid (1).Shots (1).Hit = 2
             and then World.Boid (1).Shots (2).Hit = 3);
      Check ("turrets: each shot comes from its own turret",
             World.Boid (1).Shots (1).From = Up
             and then World.Boid (1).Shots (2).From = -Up);
      World := New_World ([Gun (Up), Gun (-Up)], Below => False);
      Check ("turrets: and not through its own ship",
             World.Boid (1).Shots (1).Hit = 2
             and then World.Boid (1).Shots (2).Hit = 0);

      World := New_World ([Gun (-Up)], Below => False);
      Check ("turrets: a ship with only a lower one cannot fire upwards",
             World.Boid (1).Target = 2
             and then World.Boid (1).Shots (1).Hit = 0);
      for Step in 1 .. 100 loop
         World.Step ([1 .. World.Boid_Count => Zero], 0.1);
      end loop;
      Check ("turrets: so it turns until it can",
             World.Boid (1).Shots (1).Hit = 2);
   end Test_Turrets;

   -----------------
   -- Test_Update --
   -----------------

   procedure Test_Update is
      Initial : constant Flock.Boids.Boid_Type :=
                  (Id         => 1,
                   Team       => 1,
                   Mass       => 2.0,
                   Max_Thrust => 4.0,
                   Position   => Zero,
                   Velocity   => (1.0, 0.0, 0.0),
                   others     => <>);
      Boid    : Flock.Boids.Boid_Type := Initial;
   begin
      Flock.Boids.Update (Boid, Zero, Zero, 0.5);
      Check ("coasts without force",
             Boid.Velocity = Initial.Velocity
             and then Boid.Position = (0.5, 0.0, 0.0));

      Boid := Initial;
      Flock.Boids.Update (Boid, (0.0, 2.0, 0.0), Zero, 1.0);
      Check ("thrust is divided by mass",
             Close (Boid.Velocity, (1.0, 1.0, 0.0)));

      Boid := Initial;
      Flock.Boids.Update (Boid, (0.0, 100.0, 0.0), Zero, 1.0);
      Check ("thrust is limited", Close (Boid.Velocity, (1.0, 2.0, 0.0)));

      Boid := Initial;
      Flock.Boids.Update (Boid, Zero, (0.0, 0.0, -10.0), 1.0);
      Check ("gravity is not limited or divided by mass",
             Close (Boid.Velocity, (1.0, 0.0, -10.0)));
   end Test_Update;

   -------------------
   -- Test_Thargons --
   -------------------

   procedure Test_Thargons is

      function New_World
        (Launches : Boolean := True;
         Distance : Real    := 170.0;
         Flight   : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
         return Flock.Worlds.World_Type;
      --  A Thargoid in team 1, and a Cobra of team 2 at Distance along +X,
      --  too far away to shoot back

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive);

      function Count_Drones (World : Flock.Worlds.World_Type) return Natural;

      ------------------
      -- Count_Drones --
      ------------------

      function Count_Drones (World : Flock.Worlds.World_Type) return Natural
      is
      begin
         return Count : Natural := 0 do
            for Boid of World.Boids loop
               if Flock.Ships.Is_Drone (Boid.Ship) then
                  Count := @ + 1;
               end if;
            end loop;
         end return;
      end Count_Drones;

      ---------------
      -- New_World --
      ---------------

      function New_World
        (Launches : Boolean := True;
         Distance : Real    := 170.0;
         Flight   : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
         return Flock.Worlds.World_Type
      is
      begin
         return World : Flock.Worlds.World_Type := Empty_World do
            World.Add_Boid (New_Boid (7, Zero, (1.0, 0.0, 0.0)));
            World.Add_Boid (New_Boid (3, (Distance, 0.0, 0.0), Team => 2));
            World.Set_Ship (1, Elite.Thargoid, Flight);
            World.Set_Ship (2, Elite.Cobra_Mark_III, Flight);
            World.Set_Fighters (1, (Launches => Launches, others => <>));
            World.Set_Fighters (2);
         end return;
      end New_World;

      ---------------
      -- Pass_Time --
      ---------------

      procedure Pass_Time
        (World : in out Flock.Worlds.World_Type;
         Steps : Positive)
      is
         Fly_On : Flock.Behaviours.Behaviour_List;
      begin
         Fly_On.Append
           (Flock.Behaviours.Separation.Separation_Behaviour'
              (Radius => 5.0, Between_Hulls => True, others => <>), 4.0);
         for Step in 1 .. Steps loop
            Flock.Simulation.Step (World, Fly_On, 0.1);
         end loop;
      end Pass_Time;

      World : Flock.Worlds.World_Type := New_World;
   begin
      Pass_Time (World, 2);
      Check ("thargons: the first leaves as soon as there is a target",
             Count_Drones (World) = 1);
      declare
         First : constant Flock.Boids.Boid_Type := World.Boid (3);
      begin
         Check ("thargons: get a new id, and the team of the mothership",
                First.Id = 8 and then First.Team = 1);
         Check ("thargons: start outside the mothership, fully charged",
                World.Contact_Count = 0
                and then Close (Energy (First), 150.0));
      end;
      Pass_Time (World, 14);
      Check ("thargons: the next waits", Count_Drones (World) = 1);
      Pass_Time (World, 2);
      Check ("thargons: but not for long", Count_Drones (World) = 2);
      Pass_Time (World, 100);
      Check ("thargons: there are only five", World.Launched_Count = 5);

      World := New_World (Launches => False);
      Pass_Time (World, 50);
      Check ("thargons: stay aboard if not allowed to leave",
             World.Launched_Count = 0);
      World := New_World (Distance => 400.0);
      Pass_Time (World, 50);
      Check ("thargons: stay aboard without a target",
             World.Launched_Count = 0);

      --  Ships that never had a mothership
      for Flight in Flock.Boids.Ship_Flight loop
         World := Empty_World;
         World.Add_Boid (New_Boid (1, Zero, (5.0, 0.0, 0.0)));
         World.Add_Boid
           (New_Boid (2, (60.0, 0.0, 0.0), (-1.0, 0.0, 0.0), 2));
         World.Set_Ship (1, Elite.Thargon, Flight);
         World.Set_Ship (2, Elite.Cobra_Mark_III, Flight);
         World.Set_Fighters (1);
         World.Set_Fighters (2);
         declare
            Teams : Flock.Behaviours.Team_Behaviours;
         begin
            Teams.Set_Team (1, Flock.Scenarios.Fighter_Behaviours);
            Flock.Simulation.Step (World, Teams, 0.1);
            for Step in 1 .. 20 loop
               Flock.Simulation.Step (World, Teams, 0.1);
            end loop;
         end;
         Check ("thargons: go dead without a mothership, " & Flight'Image,
                World.Boid (1).Inert
                and then World.Boid (1).Last_Shot < 0.0);
         Check ("thargons: then drift, " & Flight'Image,
                Close (World.Boid (1).Velocity, (5.0, 0.0, 0.0), 0.7));
         Check ("thargons: and are left alone, " & Flight'Image,
                World.Boid (2).Target = 0
                and then World.Boid (2).Last_Shot < 0.0);
      end loop;

      --  A robot does not know fear
      World := Empty_World;
      World.Add_Boid (New_Boid (1, Zero, (1.0, 0.0, 0.0)));
      World.Set_Ship (1, Elite.Thargoid);
      declare
         Hurt : Flock.Boids.Boid_Type :=
                  New_Boid (2, (0.0, 50.0, 0.0), (1.0, 0.0, 0.0));
      begin
         Flock.Boids.Board (Hurt, Elite.Thargon);
         World.Add_Boid (Hurt, Elite.Thargon.With_Energy (1.0));
      end;
      World.Set_Fighters (1);
      Pass_Time (World, 2);
      Check ("thargons: never retreat",
             not World.Boid (2).Retreating and then not World.Boid (2).Inert);
   end Test_Thargons;

   ----------------------------
   -- Test_Teams_That_Differ --
   ----------------------------

   procedure Test_Teams_That_Differ is
      Slow, Fast : Flock.Behaviours.Behaviour_List;
      Teams      : Flock.Behaviours.Team_Behaviours;
      World      : Flock.Worlds.World_Type := Empty_World;
   begin
      Slow.Append
        (Flock.Behaviours.Cruising.Cruising_Behaviour'(1.0, 1.0), 1.0);
      Fast.Append
        (Flock.Behaviours.Cruising.Cruising_Behaviour'(9.0, 1.0), 1.0);
      Teams.Set_Team (1, Slow);
      Teams.Set_Team (2, Slow);
      Teams.Set_Team (2, Fast);
      for Team in Team_Id range 1 .. 3 loop
         World.Add_Boid
           (New_Boid (Boid_Id (Team), (Real (Team) * 100.0, 0.0, 0.0),
                      (3.0, 0.0, 0.0), Team));
      end loop;
      Flock.Simulation.Step (World, Teams, 0.5);
      Check ("each team has its own behaviours",
             Close (World.Boids.Element (1).Velocity, (2.0, 0.0, 0.0))
             and then Close (World.Boids.Element (2).Velocity,
                             (6.0, 0.0, 0.0)));
      Check ("a team without behaviours drifts",
             Close (World.Boids.Element (3).Velocity, (3.0, 0.0, 0.0)));
   end Test_Teams_That_Differ;

   ------------------
   -- Test_Vectors --
   ------------------

   procedure Test_Vectors is
      V : constant Vector_3 := (3.0, 4.0, 12.0);
      W : constant Vector_3 := (-1.0, 2.0, 0.5);
   begin
      Check ("norm", Close (Norm (V), 13.0));
      Check ("normalise", Close (Norm (Normalise (V)), 1.0));
      Check ("normalise zero", Normalise (Zero) = Zero);
      Check ("cross is perpendicular",
             Close (Dot (Cross (V, W), V), 0.0)
             and then Close (Dot (Cross (V, W), W), 0.0));
      Check ("cross is right-handed",
             Cross ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0)) = (0.0, 0.0, 1.0));
      Check ("clamp shortens", Close (Clamp (V, 6.5), V / 2.0));
      Check ("clamp leaves short vectors", Clamp (V, 20.0) = V);
      Check ("clamp zero to zero", Clamp (Zero, 0.0) = Zero);
      Check ("perpendicular",
             (for all U of Vector_Array'
                (V, W, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)) =>
                  Close (Dot (Any_Perpendicular (U), U), 0.0)
                  and then Close (Norm (Any_Perpendicular (U)), 1.0)));
      Check ("distance to the middle of a segment",
             Close (Distance_To_Segment
                      ((-5.0, 2.0, 0.0), (5.0, 2.0, 0.0)), 2.0));
      Check ("distance to the end of a segment",
             Close (Distance_To_Segment
                      ((3.0, 4.0, 0.0), (9.0, 4.0, 0.0)), 5.0));
      Check ("distance to a segment of no length",
             Close (Distance_To_Segment (V, V), 13.0));
   end Test_Vectors;

   --------------------------------
   -- Test_Weak_Ships_And_Planet --
   --------------------------------

   procedure Test_Weak_Ships_And_Planet is
      use Flock.Behaviours.Holding_Height;
      use Flock.Builds.Modular;

      Folder : constant String :=
                 (if Ada.Directories.Exists ("ships") then "ships/"
                  else "../ships/");
      Design : constant Modular_Build :=
                 Flock.Builds.Modular.Files.Read
                   (Folder & "missile-ship.ship");
      Up     : constant Vector_3 := (0.0, 0.0, 1.0);

      function Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Ship
        (Unused_Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Design);

      function Start (Seed : Integer) return Flock.Worlds.World_Type;

      function Height (Boid : Flock.Boids.Boid_Type) return Real
      is (Norm (Boid.Position) - Flock.Scenarios.Planet_Radius);

      function Has_Line (World : Flock.Worlds.World_Type) return Boolean
      is (Flock.Worlds.Lines.Station (World, World.Boid (1), 30.0).Exists);

      -----------
      -- Start --
      -----------

      function Start (Seed : Integer) return Flock.Worlds.World_Type is
      begin
         return World : Flock.Worlds.World_Type :=
           Flock.Scenarios.Battle ([4, 4], Seed, Planet => True)
         do
            for Team in Team_Id range 1 .. 2 loop
               World.Set_Fighters
                 (Team,
                  (Hidden_By_Obstacles => True, Keeps_Line => True,
                   Shows_Best_Side => True,
                   Missiles => Flock.Worlds.Fire_Early, others => <>));
            end loop;
            Flock.Scenarios.Set_All_Ships (World, Flight'Access, Ship'Access);
         end return;
      end Start;

      Teams    : Flock.Behaviours.Team_Behaviours;
      Lost     : Natural := 0;
      Lowest   : Real := Real'Last;
      Launched : Natural := 0;
   begin
      for Team in Team_Id range 1 .. 2 loop
         Teams.Set_Team
           (Team,
            Flock.Scenarios.Fighter_Behaviours
              (Flock.Scenarios.Ship_Character (Flock.Ships.Kind_Capital_Ship),
               Planet => True));
      end loop;

      declare
         World : constant Flock.Worlds.World_Type := Start (1);
         Small : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Battle ([1, 1], 1, Planet => True);
         Hold  : constant Holding_Height_Behaviour :=
                   (Share => 0.5, Clearance => 15.0, Response_Time => 3.0);

         function Lift
           (Height, Climb : Real)
            return Real;
         --  What the pilot asks for above gravity, in m/s^2

         ----------
         -- Lift --
         ----------

         function Lift
           (Height, Climb : Real)
            return Real
         is
            Boid : Flock.Boids.Boid_Type := World.Boid (1);
         begin
            Boid.Position :=
              Up * (Flock.Scenarios.Planet_Radius + Height);
            Boid.Velocity := Up * Climb;
            return Dot (Hold.Force
                          (Boid, World.Gravity_At (Boid.Position), World), Up)
                   / Boid.Mass
                   - Norm (World.Gravity_At (Boid.Position));
         end Lift;

      begin
         Flock.Scenarios.Set_All_Ships (Small, Flock.Boids.Newtonian);
         Check ("weak ships: a missile ship is weak, a small ship is not",
                Is_Weak (World.Boid (1), World)
                and then not Is_Weak (Small.Boid (1), Small));
         Check ("weak ships: large ones do not start out falling",
                (for all Boid of World.Boids =>
                   Dot (Boid.Velocity, Normalise (Boid.Position)) > -0.5));
         Check ("weak ships: high up they only cancel gravity",
                Close (Lift (300.0, -2.0), 0.0, 1.0E-9));
         Check ("weak ships: they pull up when they sink too fast",
                Lift (150.0, -8.0) > 0.5
                and then Close (Lift (150.0, -1.0), 0.0, 1.0E-9));
         Check ("weak ships: and climb when they are too low",
                Lift (60.0, 0.0) > 0.0);
         Check ("weak ships: no line with a planet in the way",
                not Has_Line (World));
      end;

      for Seed in 1 .. 3 loop
         declare
            World : Flock.Worlds.World_Type := Start (Seed);
         begin
            for Step in 1 .. 2_200 loop
               Flock.Simulation.Step (World, Teams, Time_Step => 0.1);
               if Step <= 1_000 then
                  for Boid of World.Boids loop
                     Lowest := Real'Min (@, Height (Boid));
                  end loop;
               end if;
            end loop;
            Lost := @ + World.Lost_Count;
            Launched := @ + World.Missile_Counts.Launched;
         end;
      end loop;
      Ada.Text_IO.Put_Line
        ("weak ships and planet:" & Lost'Image & " lost, lowest"
         & Integer (Lowest)'Image & " m," & Launched'Image & " missiles");
      Check ("weak ships: nobody hits the planet", Lost = 0);
      Check ("weak ships: they stay well above it", Lowest > 60.0);
      Check ("weak ships: the teams meet and fight", Launched > 100);
   end Test_Weak_Ships_And_Planet;

begin
   if Chosen ("vectors") then
      Test_Vectors;
   end if;
   if Chosen ("gravity") then
      Test_Gravity;
   end if;
   if Chosen ("update") then
      Test_Update;
   end if;
   if Chosen ("carriers") then
      Test_Carriers;
   end if;
   if Chosen ("circular_orbit") then
      Test_Circular_Orbit;
   end if;
   if Chosen ("behaviours") then
      Test_Behaviours;
   end if;
   if Chosen ("simultaneous_update") then
      Test_Simultaneous_Update;
   end if;
   if Chosen ("metrics") then
      Test_Metrics;
   end if;
   if Chosen ("flocking") then
      Test_Flocking;
   end if;
   if Chosen ("atmosphere") then
      Test_Atmosphere;
   end if;
   if Chosen ("collisions") then
      Test_Collisions;
   end if;
   if Chosen ("avoidance") then
      Test_Avoidance;
   end if;
   if Chosen ("planet_encounter") then
      Test_Planet_Encounter;
   end if;
   if Chosen ("cruising") then
      Test_Cruising;
   end if;
   if Chosen ("goals") then
      Test_Goals;
   end if;
   if Chosen ("routes") then
      Test_Routes;
   end if;
   if Chosen ("grand_tour") then
      Test_Grand_Tour;
   end if;
   if Chosen ("senses") then
      Test_Senses;
   end if;
   if Chosen ("rock_encounter") then
      Test_Rock_Encounter;
   end if;
   if Chosen ("rock_without_priorities") then
      Test_Rock_Without_Priorities;
   end if;
   if Chosen ("priorities") then
      Test_Priorities;
   end if;
   if Chosen ("ships") then
      Test_Ships;
      Test_Siege;
   end if;
   if Chosen ("ships_in_world") then
      Test_Ships_In_World;
   end if;
   if Chosen ("neighbours") then
      Test_Neighbours;
   end if;
   if Chosen ("newtonian") then
      Test_Newtonian;
   end if;
   if Chosen ("newtonian_rock") then
      Test_Newtonian_Rock;
   end if;
   if Chosen ("newtonian_tour") then
      Test_Newtonian_Tour;
   end if;
   if Chosen ("newtonian_planet") then
      Test_Newtonian_Planet;
   end if;
   if Chosen ("hunting") then
      Test_Hunting;
   end if;
   if Chosen ("alarm") then
      Test_Alarm;
   end if;
   if Chosen ("hunt") then
      Test_Hunt;
   end if;
   if Chosen ("hunt_without_alarm") then
      Test_Hunt_Without_Alarm;
   end if;
   if Chosen ("builds") then
      Test_Builds;
   end if;
   if Chosen ("pace") then
      Test_Pace;
   end if;
   if Chosen ("modular_ships") then
      Test_Modular_Ships;
   end if;
   if Chosen ("bands") then
      Test_Bands;
   end if;
   if Chosen ("line_of_battle") then
      Test_Line_Of_Battle;
   end if;
   if Chosen ("designs") then
      Test_Designs;
   end if;
   if Chosen ("large_ships") then
      Test_Large_Ships;
   end if;
   if Chosen ("large_ships_and_rocks") then
      Test_Large_Ships_And_Rocks;
   end if;
   if Chosen ("large_battle") then
      Test_Large_Battle;
   end if;
   if Chosen ("part_damage") then
      Test_Part_Damage;
   end if;
   if Chosen ("explodium") then
      Test_Explodium;
   end if;
   if Chosen ("best_side") then
      Test_Best_Side;
   end if;
   if Chosen ("breaking_off") then
      Test_Breaking_Off;
   end if;
   if Chosen ("saving_fuel") then
      Test_Saving_Fuel;
   end if;
   if Chosen ("shields") then
      Test_Shields;
   end if;
   if Chosen ("computers") then
      Test_Computers;
   end if;
   if Chosen ("convoy") then
      Test_Convoy;
   end if;
   if Chosen ("convoy_rules") then
      Test_Convoy_Rules;
   end if;
   if Chosen ("run_length") then
      Test_Run_Length;
   end if;
   if Chosen ("turrets") then
      Test_Turrets;
   end if;
   if Chosen ("modular_battle") then
      Test_Modular_Battle;
   end if;
   if Chosen ("combat") then
      Test_Combat;
   end if;
   if Chosen ("fighter_behaviours") then
      Test_Fighter_Behaviours;
   end if;
   if Chosen ("battle") then
      Test_Battle;
   end if;
   if Chosen ("battle_of_models") then
      Test_Battle_Of_Models;
   end if;
   if Chosen ("battle_of_tactics") then
      Test_Battle_Of_Tactics;
   end if;
   if Chosen ("battle_around_planet") then
      Test_Battle_Around_Planet;
   end if;
   if Chosen ("weak_ships_and_planet") then
      Test_Weak_Ships_And_Planet;
   end if;
   if Chosen ("hiding") then
      Test_Hiding;
   end if;
   if Chosen ("thargons") then
      Test_Thargons;
   end if;
   if Chosen ("battle_with_thargons") then
      Test_Battle_With_Thargons;
   end if;
   if Chosen ("missiles") then
      Test_Missiles;
   end if;
   if Chosen ("battle_with_missiles") then
      Test_Battle_With_Missiles;
   end if;
   if Chosen ("mixed_teams") then
      Test_Mixed_Teams;
   end if;
   if Chosen ("teams_that_differ") then
      Test_Teams_That_Differ;
   end if;
   if Chosen ("ship_sizes") then
      Test_Ship_Sizes;
   end if;
   if Chosen ("ship_characters") then
      Test_Ship_Characters;
   end if;
   if Chosen ("ship_flock") then
      Test_Ship_Flock;
   end if;
   if Chosen ("ship_rock") then
      Test_Ship_Rock;
   end if;
   if Chosen ("ship_tour") then
      Test_Ship_Tour;
   end if;
   if Chosen ("wander") then
      Test_Wander;
   end if;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("All tests passed");
   else
      Ada.Text_IO.Put_Line (Failures'Image & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Flock_Tests;
