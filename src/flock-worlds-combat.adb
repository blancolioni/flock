with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Builds.Elite;
with Flock.Ships;
with Flock.Worlds.Missile_Combat;

package body Flock.Worlds.Combat is

   use Flock.Vectors;
   use type Flock.Boids.Flight_Model;
   use type Flock.Ships.Weapon_Index;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Near_Enough : constant := 1.5;
   --  A pilot fires if the laser would pass within this many radii of the
   --  centre of the target. Some shots therefore miss.

   Keep_Target : constant := 0.7;
   --  A pilot only changes to a target that is nearer than this share of the
   --  distance to the present one

   Memory : constant := 5.0;
   --  A pilot knows where a ship that hit it is, seen or not, for this many
   --  seconds

   type Hash is mod 2 ** 64;

   function Chance
     (Seed : Hash)
      return Real;
   --  A number from 0 to 1 that seems random, but is always the same for the
   --  same Seed. Runs are repeatable, and shots do not disturb each other.

   function Is_Enemy
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type)
      return Boolean
   is (not World.Are_Friends (Boid.Team, Other.Team)
       and then World.Is_Fighter (Other.Team)
       and then not Other.Inert
       and then Other.Flight in Flock.Boids.Ship_Flight);

   function Is_Armed
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (World.Is_Fighter (Boid.Team)
       and then not Boid.Inert
       and then Boid.Flight in Flock.Boids.Ship_Flight);

   function Shows_Best_Side
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Is_Armed (World, Boid)
       and then World.Fighters (Boid.Team).Shows_Best_Side
       and then Boid.Flight = Flock.Boids.Newtonian);

   Tougher : constant := 1.15;
   --  A pilot turns one end to the enemy if it is this many times as tough
   --  as the other

   procedure Shoot
     (World     : in out World_Type'Class;
      Index     : Positive;
      Number    : Flock.Ships.Weapon_Index;
      Time_Step : Positive_Real;
      Damage    : in out Missile_Combat.Damage_Array);
   --  Let one weapon of a ship fire if it can, and add what it does to
   --  Damage

   procedure Choose_Targets (World : in out World_Type'Class);

   procedure Launch_Drones
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);

   procedure Stop_Drones (World : in out World_Type'Class);
   --  Thargons go dead if their team has no mothership left

   ---------
   -- Aim --
   ---------

   function Aim
     (World     : World_Type'Class;
      Boid      : Flock.Boids.Boid_Type;
      Time_Step : Positive_Real)
      return Flock.Vectors.Vector_3
   is
      Index  : constant Natural :=
                (if Is_Armed (World, Boid) and then not Boid.Retreating
                 then World.Find (Boid.Target) else 0);
      Threat : constant Natural :=
                 (if World.Missiles.Is_Empty then 0
                  else World.Incoming_Missile (Boid));
   begin
      if World.Is_Fighter (Boid.Team)
        and then World.Fighters (Boid.Team).Keeps_Course
      then
         return Zero;
      elsif Threat > 0
        and then Is_Armed (World, Boid)
        and then Flock.Ships.Must_Aim (Boid.Ship)
        and then World.Can_Shoot_Down (Boid, Threat)
      then
         return Normalise
           (World.Missiles (Threat).Position - Boid.Position
            + (Flock.Missiles.Velocity (World.Missiles (Threat))
               - Boid.Velocity) * Time_Step);
      elsif Index = 0
        or else Missile_Combat.Is_Hidden
                  (World, Boid, World.Boids (Index).Position)
      then
         return Zero;
      end if;

      declare
         Target : Flock.Boids.Boid_Type renames
                    World.Boids.Constant_Reference (Index);
         Offset : constant Vector_3 :=
                    Flock.Boids.Nearest_Point (Target, Boid.Position)
                    - Boid.Position;
      begin
         if Shows_Best_Side (World, Boid)
           and then not Flock.Ships.Must_Aim (Boid.Ship)
           and then Norm (Offset) - Flock.Boids.Girth (Target)
             <= 1.2 * Flock.Ships.Reach (Boid.Ship)
         then
            --  The front is best unless the back is tougher. Turrets on
            --  opposite sides can both fire straight ahead and behind.
            if Boid.Toughness (Flock.Ships.Front)
              > Tougher * Boid.Toughness (Flock.Ships.Back)
            then
               return Normalise (Offset);
            elsif Boid.Toughness (Flock.Ships.Back)
              > Tougher * Boid.Toughness (Flock.Ships.Front)
            then
               return Normalise (-Offset);
            end if;
         end if;

         --  A ship with only turrets turns if none of them can point at its
         --  target
         return
           (if Norm (Offset) - Flock.Boids.Girth (Target)
              > 1.2 * Flock.Ships.Reach (Boid.Ship)
              or else
                (not Flock.Ships.Must_Aim (Boid.Ship)
                 and then Flock.Ships.Has_Turret_On
                            (Boid.Ship, Boid.Attitude, Normalise (Offset)))
            then Zero
            else Normalise
              (Offset + (Target.Velocity - Boid.Velocity) * Time_Step));
      end;
   end Aim;

   ------------
   -- Chance --
   ------------

   function Chance
     (Seed : Hash)
      return Real
   is
      --  The "splitmix64" generator
      Mixed : Hash := Seed * 16#9E37_79B9_7F4A_7C15#;
   begin
      Mixed := (@ xor (@ / 2 ** 30)) * 16#BF58_476D_1CE4_E5B9#;
      Mixed := (@ xor (@ / 2 ** 27)) * 16#94D0_49BB_1331_11EB#;
      Mixed := @ xor (@ / 2 ** 31);
      return Real (Mixed / 2 ** 12) / 2.0 ** 52;
   end Chance;

   --------------------
   -- Choose_Targets --
   --------------------

   procedure Choose_Targets (World : in out World_Type'Class) is

      function Best_Target
        (Boid   : Flock.Boids.Boid_Type;
         Habits : Fighter_Type)
         return Boid_Id'Base;

      -----------------
      -- Best_Target --
      -----------------

      function Best_Target
        (Boid   : Flock.Boids.Boid_Type;
         Habits : Fighter_Type)
         return Boid_Id'Base
      is
         Shared : Boid_Id_Vectors.Vector;
         --  The targets of the teammates that Boid follows

         Best   : Boid_Id'Base := 0;
         Least  : Real := Real'Last;

         Guards : constant Boolean :=
                    Habits.Protects > 0
                      and then (for some Other of World.Boids =>
                                  Other.Team = Habits.Protects);

         procedure Ask
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

         function Danger (Enemy : Flock.Boids.Boid_Type) return Real;
         --  How far Enemy is from the nearest ship that Boid protects

         procedure Look
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

         ---------
         -- Ask --
         ---------

         procedure Ask
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
            pragma Unreferenced (Offset, Distance);
         begin
            if Neighbour.Target > 0 then
               Shared.Append (Neighbour.Target);
            end if;
         end Ask;

         ------------
         -- Danger --
         ------------

         function Danger (Enemy : Flock.Boids.Boid_Type) return Real is
         begin
            return Nearest : Real := Real'Last do
               for Other of World.Boids loop
                  if Other.Team = Habits.Protects then
                     Nearest :=
                       Real'Min (@, Norm (Other.Position - Enemy.Position));
                  end if;
               end loop;
            end return;
         end Danger;

         ----------
         -- Look --
         ----------

         procedure Look
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
            Cost : Real :=
                     (if Flock.Ships.Is_Large (Neighbour.Ship)
                      then Norm (Flock.Boids.Offset (Boid, Neighbour))
                      else Distance);
         begin
            if Is_Enemy (World, Boid, Neighbour)
              and then (Flock.Boids.Can_See (Boid, Offset)
                        or else (Neighbour.Id = Boid.Hit_By
                                 and then World.Time - Boid.Last_Hit
                                          < Memory))
              and then not Missile_Combat.Is_Hidden
                             (World, Boid, Neighbour.Position)
              and then (not Guards
                        or else Danger (Neighbour) <= Habits.Guard_Range)
            then
               if Guards then
                  Cost := @ + Danger (Neighbour);
               end if;
               if Neighbour.Id = Boid.Target then
                  Cost := @ * Keep_Target;
               end if;
               if Flock.Ships.Is_Mothership (Neighbour.Ship) then
                  Cost := @ * Habits.Mothership_Cost;
               end if;
               if Shared.Contains (Neighbour.Id) then
                  Cost := @ * Habits.Share;
               end if;
               if Cost < Least then
                  Least := Cost;
                  Best := Neighbour.Id;
               end if;
            end if;
         end Look;

      begin
         if Habits.Share /= 1.0 then
            World.For_Each_Teammate (Boid, Habits.Sight, Ask'Access);
         end if;
         World.For_Each_Neighbour
           (Boid, Real'Min (Habits.Sight, Boid.Ship.Sight), Look'Access);
         return Best;
      end Best_Target;

      Targets : array (1 .. World.Boids.Last_Index) of Boid_Id'Base :=
                  [others => 0];
      --  All pilots choose before any of them changes
   begin
      for I in Targets'Range loop
         if Is_Armed (World, World.Boids (I)) then
            Targets (I) :=
              Best_Target
                (World.Boids (I), World.Fighters (World.Boids (I).Team));
         end if;
      end loop;
      for I in Targets'Range loop
         if World.Boids (I).Target /= Targets (I) then
            World.Boids (I).Target := Targets (I);
            World.Boids (I).Target_At := World.Time;
         end if;
      end loop;
   end Choose_Targets;

   -----------
   -- Fight --
   -----------

   procedure Fight
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      Damage : Missile_Combat.Damage_Array (1 .. World.Boids.Last_Index) :=
                 [others => <>];

      function Survives (Index : Positive) return Boolean;
      --  Damage a boid, and see whether that leaves anything of it. If so,
      --  armed ships recover a little.

      procedure Update_Retreat
        (Boid   : in out Flock.Boids.Boid_Type;
         Habits : Fighter_Type);
      --  A ship retreats if it is weak, or has nothing left to fight with. It
      --  is then alarmed about the nearest enemy, so that it flees.

      --------------
      -- Survives --
      --------------

      function Survives (Index : Positive) return Boolean is
         Boid : Flock.Boids.Boid_Type renames World.Boids (Index);
      begin
         if not World.Builds.Contains (Boid.Id) then
            return Damage (Index).Is_Empty;
         end if;

         declare
            Build : Flock.Builds.Build_Interface'Class :=
                      World.Builds.Element (Boid.Id);
         begin
            if not Damage (Index).Is_Empty then
               Build.Take_Damage
                 ([for I in 1 .. Damage (Index).Last_Index =>
                     Damage (Index) (I)]);
               if Build.Is_Destroyed then
                  return False;
               end if;
            end if;

            --  Damage to ships that do not fight only counts if it destroys
            --  them at once
            if Is_Armed (World, Boid) then
               Build.Recover (Time_Step);
               World.Builds.Replace (Boid.Id, Build);
               Flock.Boids.Update_Ship (Boid, Build);
               Boid.Missiles := Natural'Min (@, Build.Missiles);
            end if;
            return True;
         end;
      end Survives;

      --------------------
      -- Update_Retreat --
      --------------------

      procedure Update_Retreat
        (Boid   : in out Flock.Boids.Boid_Type;
         Habits : Fighter_Type)
      is
         Nearest : Real := Habits.Sight;
      begin
         Boid.Retreating :=
           not Flock.Ships.Is_Drone (Boid.Ship)
           and then
             (Boid.Condition < (if Boid.Retreating then Habits.Return_At
                                else Habits.Retreat_At)
              or else (Boid.Ship.Weapon_Count = 0
                       and then Boid.Missiles = 0));
         Boid.Alarm := (if Boid.Retreating then 1.0 else 0.0);
         if Boid.Retreating then
            for Other of World.Boids loop
               if Is_Enemy (World, Boid, Other)
                 and then Norm (Other.Position - Boid.Position) <= Nearest
               then
                  Nearest := Norm (Other.Position - Boid.Position);
                  Boid.Threat := Other.Position;
               end if;
            end loop;
         end if;
      end Update_Retreat;

   begin
      if World.Fighters.Is_Empty then
         return;
      end if;

      Missile_Combat.Fly (World, Time_Step, Damage);
      Missile_Combat.Jam (World, Time_Step);
      for I in Damage'Range loop
         if Is_Armed (World, World.Boids (I)) then
            for Number in 1 .. World.Boids (I).Ship.Weapon_Count loop
               Shoot (World, I, Number, Time_Step, Damage);
            end loop;
         end if;
      end loop;

      for I in reverse Damage'Range loop
         if not Survives (I) then
            World.Destroyed.Append (World.Boids (I).Id);
            Remove_Boid (World, I);
         end if;
      end loop;

      for Boid of World.Boids loop
         if Is_Armed (World, Boid) then
            Update_Retreat (Boid, World.Fighters (Boid.Team));
         end if;
      end loop;
      Stop_Drones (World);
      Launch_Drones (World, Time_Step);
      Choose_Targets (World);
      Missile_Combat.Launch (World, Time_Step);
   end Fight;

   -------------------
   -- Launch_Drones --
   -------------------

   procedure Launch_Drones
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      Room  : constant := 1.0;
      --  Metres between the hulls of a ship and the thargon it launches
      Speed : constant := 3.0;
      --  At which a thargon leaves its mothership

      Build : Flock.Builds.Elite.Elite_Build renames
                Flock.Builds.Elite.Thargon;
      Size  : constant Positive_Real := Build.Performance.Radius;

      function Is_Clear
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Boolean
      is ((for all Other of World.Boids =>
             Norm (Flock.Boids.Nearest_Point (Other, Position) - Position)
             > Flock.Boids.Girth (Other) + Radius)
          and then
            (for all Obstacle of World.Obstacles =>
               Norm (Obstacle.Position - Position)
               > Obstacle.Radius + Radius));

   begin
      for I in 1 .. World.Boids.Last_Index loop
         World.Boids (I).Launch_In := Real'Max (0.0, @ - Time_Step);
         if World.Boids (I).Drones > 0
           and then World.Boids (I).Launch_In < 1.0E-9
           and then World.Boids (I).Target > 0
           and then Is_Armed (World, World.Boids (I))
           and then World.Fighters (World.Boids (I).Team).Launches
         then
            declare
               Mother : constant Flock.Boids.Boid_Type := World.Boids (I);
               Down   : constant Vector_3 := -Mother.Attitude.Up;
               Drone  : Flock.Boids.Boid_Type :=
                          (Id        => World.Highest_Id + 1,
                           Team      => Mother.Team,
                           Mass      => Mother.Mass,
                           Drag_Area => Mother.Drag_Area,
                           Senses    => Mother.Senses,
                           Position  =>
                             Mother.Position
                             + Down
                               * (Flock.Boids.Girth (Mother) + Size + Room),
                           Velocity  => Mother.Velocity,
                           others    => <>);
            begin
               if Is_Clear (Drone.Position, Size) then
                  Flock.Boids.Board (Drone, Build, Mother.Flight);
                  Drone.Attitude :=
                    (Forward => Mother.Attitude.Forward,
                     Up      => Mother.Attitude.Up,
                     others  => <>);
                  if Mother.Flight = Flock.Boids.Newtonian then
                     Drone.Velocity := @ + Down * Speed;
                  end if;
                  World.Add_Boid (Drone, Build);
                  World.Launched := @ + 1;
                  World.Boids.Reference (I).Drones := @ - 1;
                  World.Boids (I).Launch_In := Flock.Ships.Launch_Interval;
               end if;
            end;
         end if;
      end loop;
   end Launch_Drones;

   -----------------
   -- Place_Along --
   -----------------

   function Place_Along
     (Boid  : Flock.Boids.Boid_Type;
      Point : Flock.Vectors.Vector_3)
      return Real
   is (if Flock.Ships.Is_Large (Boid.Ship)
       then Real'Max
         (0.0,
          Real'Min
            (1.0,
             0.5 + Dot (Point - Boid.Position, Boid.Attitude.Forward)
                   / (2.0 * (Boid.Ship.Keel + Boid.Ship.Girth))))
       else 0.5);

   ----------
   -- Roll --
   ----------

   function Roll
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Real
   is
      Index : constant Natural :=
                (if Shows_Best_Side (World, Boid)
                 then World.Find (Boid.Target) else 0);
   begin
      return
        (if Index = 0 then 0.0
         else Flock.Ships.Roll_To_Fire
           (Boid.Ship, Boid.Attitude,
            Normalise
              (Flock.Boids.Nearest_Point (World.Boids (Index), Boid.Position)
               - Boid.Position)));
   end Roll;

   -----------
   -- Shoot --
   -----------

   procedure Shoot
     (World     : in out World_Type'Class;
      Index     : Positive;
      Number    : Flock.Ships.Weapon_Index;
      Time_Step : Positive_Real;
      Damage    : in out Missile_Combat.Damage_Array)
   is
      Boid   : Flock.Boids.Boid_Type renames World.Boids (Index);
      Laser  : Flock.Ships.Laser_Type renames
                 Boid.Ship.Weapons (Number);
      Reload : Non_Negative_Real renames Boid.Reloads (Number);
      Target : constant Natural := World.Find (Boid.Target);
      Threat : constant Natural :=
                 (if World.Missiles.Is_Empty then 0
                  else World.Incoming_Missile (Boid));
      Muzzle : constant Vector_3 :=
                 (if Flock.Ships.Is_Large (Boid.Ship)
                  then Boid.Position
                       + Flock.Ships.From_Ship
                           (Boid.Attitude, Laser.Position)
                  else Boid.Position);
      Beam   : Vector_3 := Zero;
      --  Where the shot starts, and its direction

      function Can_Fire
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Boolean;
      --  Point a turret at a sphere, and see whether the laser points at it
      --  with no teammates near the beam

      function Can_Fire_At (Index : Positive) return Boolean
      is (Can_Fire (Flock.Boids.Nearest_Point (World.Boids (Index), Muzzle),
                    Flock.Boids.Girth (World.Boids (Index))));

      function Distance_To
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Real;
      --  How far the beam goes before it reaches this sphere, or Real'Last
      --  if it misses

      function Distance_To (Other : Flock.Boids.Boid_Type) return Real;
      --  The same for a boid, whatever its shape

      function Fires_At_Other return Boolean;
      --  A turret that cannot point at what the pilot attacks, because the
      --  ship is in the way, fires at the nearest enemy that it can hit. On
      --  a large ship they all do, whatever the pilot attacks.

      --------------
      -- Can_Fire --
      --------------

      function Can_Fire
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Boolean
      is
         Offset : constant Vector_3 := Position - Muzzle;
      begin
         Beam :=
           (if Laser.Turret then Normalise (Offset)
            else Boid.Attitude.Forward);
         return Dot (Offset, Beam) > 0.0
           and then (not Laser.Turret
                     or else Flock.Ships.Turret_Covers
                               (Laser, Boid.Attitude, Beam))
           and then Norm (Offset) - Radius <= Laser.Reach
           and then Miss_Distance (Offset, Beam) <= Near_Enough * Radius
           and then not Missile_Combat.Is_In_Way
                          (World, Boid, Muzzle, Beam, Laser.Reach);
      end Can_Fire;

      -----------------
      -- Distance_To --
      -----------------

      function Distance_To
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Real
      is
         Offset : constant Vector_3 := Position - Muzzle;
         Along  : constant Real := Dot (Offset, Beam);
         Miss   : constant Real := Miss_Distance (Offset, Beam);
      begin
         return
           (if Along <= 0.0 or else Miss > Radius then Real'Last
            else Real'Max
              (0.0,
               Along - Real_Functions.Sqrt (Radius ** 2 - Miss ** 2)));
      end Distance_To;

      -----------------
      -- Distance_To --
      -----------------

      function Distance_To (Other : Flock.Boids.Boid_Type) return Real is
      begin
         if not Flock.Ships.Is_Large (Other.Ship) then
            return Distance_To (Other.Position, Other.Radius);
         end if;

         --  Its shape is a cylinder with a sphere at each end
         declare
            Keel   : constant Segment_Type := Flock.Boids.Keel (Other);
            Girth  : constant Real := Other.Ship.Girth;
            Axis   : constant Vector_3 := Other.Attitude.Forward;
            Offset : constant Vector_3 := Other.Position - Muzzle;
            Across : constant Vector_3 := Beam - Axis * Dot (Beam, Axis);
            Beside : constant Vector_3 := Offset - Axis * Dot (Offset, Axis);
            --  The parts of both at right angles to the keel
            A      : constant Real := Dot (Across, Across);
            B      : constant Real := Dot (Across, Beside);
            Root   : constant Real :=
                       B ** 2 - A * (Dot (Beside, Beside) - Girth ** 2);
            Near   : Real :=
                       Real'Min (Distance_To (Keel.Start, Girth),
                                 Distance_To (Keel.Finish, Girth));
         begin
            if A > 1.0E-12 and then Root >= 0.0 then
               declare
                  Along : constant Real :=
                            (B - Real_Functions.Sqrt (Root)) / A;
               begin
                  if Along >= 0.0
                    and then abs Dot (Beam * Along - Offset, Axis)
                             <= Other.Ship.Keel
                  then
                     Near := Real'Min (@, Along);
                  end if;
               end;
            end if;
            return Near;
         end;
      end Distance_To;

      --------------------
      -- Fires_At_Other --
      --------------------

      function Fires_At_Other return Boolean is
         Best    : Natural := 0;
         Nearest : Real := Boid.Ship.Sight;
      begin
         if not Laser.Turret or else Laser.Mount = Zero then
            return False;
         end if;
         for I in 1 .. World.Boids.Last_Index loop
            declare
               Other    : Flock.Boids.Boid_Type renames World.Boids (I);
               Distance : constant Real :=
                            Norm
                              (Flock.Boids.Nearest_Point (Other, Muzzle)
                               - Muzzle);
            begin
               if Distance < Nearest
                 and then Is_Enemy (World, Boid, Other)
                 and then Can_Fire_At (I)
                 and then not Missile_Combat.Is_Hidden
                                (World, Boid, Other.Position)
               then
                  Best := I;
                  Nearest := Distance;
               end if;
            end;
         end loop;
         return Best > 0 and then Can_Fire_At (Best);
      end Fires_At_Other;

      Wait  : Real := Real'Max (0.0, Reload - Time_Step);
      Shots : Natural := 0;
      Reach : Real := Laser.Reach;
      Hit   : Natural := 0;
      Down  : Natural := 0;
      --  The ship or missile at the end of the beam
   begin
      if Wait > 1.0E-9 then
         Reload := Wait;
         return;
      end if;

      if not (Threat > 0
              and then Can_Fire (World.Missiles (Threat).Position,
                                 Flock.Missiles.Radius))
        and then not (Flock.Ships.Is_Large (Boid.Ship)
                      and then Fires_At_Other)
        and then not (Target > 0 and then Can_Fire_At (Target))
        and then not Fires_At_Other
      then
         Reload := Wait;
         return;
      end if;

      --  Several shots fit in a long time step
      Wait := (if Reload = 0.0 then 0.0 else Reload - Time_Step);
      while Wait <= 1.0E-9 loop
         Shots := @ + 1;
         Wait := @ + Laser.Interval;
      end loop;
      Reload := Wait;
      if Shots = 0 then
         return;
      end if;

      for Obstacle of World.Obstacles loop
         Reach :=
           Real'Min (@, Distance_To (Obstacle.Position, Obstacle.Radius));
      end loop;
      for I in 1 .. World.Boids.Last_Index loop
         if I /= Index
           and then Distance_To (World.Boids (I)) < Reach
         then
            Hit := I;
            Reach := Distance_To (World.Boids (I));
         end if;
      end loop;

      for I in 1 .. World.Missiles.Last_Index loop
         if Distance_To
              (World.Missiles (I).Position, Flock.Missiles.Radius) < Reach
         then
            Down := I;
            Reach :=
              Distance_To
                (World.Missiles (I).Position, Flock.Missiles.Radius);
         end if;
      end loop;
      if Down > 0 then
         Hit := 0;
         Missile_Combat.Shoot_Down (World, Down);
      end if;

      Boid.Last_Shot := World.Time;
      Boid.Shots (Number) :=
        (Time     => World.Time,
         Hit      => (if Hit > 0 then World.Boids (Hit).Id else 0),
         Stop     => Muzzle + Beam * Reach,
         From     => Laser.Position,
         Shielded => False);
      if Hit > 0 then
         if Is_Enemy (World, Boid, World.Boids (Hit)) then
            if Laser.Damage > 0.0 then
               declare
                  Seed : constant Hash :=
                           (Hash (World.Step_Count) * 2 ** 32
                            + Hash (Number / 8) * 2 ** 28
                            + Hash (Boid.Id) * 8 + Hash (Number mod 8)) * 4;
                  Impact : constant Flock.Builds.Hit_Type :=
                             (Kind      => Flock.Builds.Beam,
                              Damage    => Real (Shots) * Laser.Damage,
                              Direction =>
                                Flock.Ships.To_Ship
                                  (World.Boids (Hit).Attitude, Beam),
                              Place     =>
                                ((if Flock.Ships.Is_Large
                                       (World.Boids (Hit).Ship)
                                  then Place_Along
                                         (World.Boids (Hit),
                                          Muzzle + Beam * Reach)
                                  else Chance (Seed + 1)),
                                 Chance (Seed + 2), Chance (Seed + 3)),
                              Width     => 1.0);
                  Id     : constant Boid_Id := World.Boids (Hit).Id;
               begin
                  Damage (Hit).Append (Impact);
                  Boid.Shots (Number).Shielded :=
                    World.Builds.Contains (Id)
                    and then World.Builds (Id).Can_Stop (Impact);
               end;
            end if;
            World.Boids (Hit).Last_Hit := World.Time;
            World.Boids (Hit).Hit_By := Boid.Id;
            World.Boids (Hit).Hit_From := Boid.Position;
         end if;
      end if;
   end Shoot;

   -----------------
   -- Stop_Drones --
   -----------------

   procedure Stop_Drones (World : in out World_Type'Class) is
   begin
      for Boid of World.Boids loop
         if Is_Armed (World, Boid)
           and then Flock.Ships.Is_Drone (Boid.Ship)
           and then not (for some Other of World.Boids =>
                           Other.Team = Boid.Team
                           and then Flock.Ships.Is_Mothership (Other.Ship))
         then
            Boid.Inert := True;
         end if;
      end loop;
   end Stop_Drones;

end Flock.Worlds.Combat;
