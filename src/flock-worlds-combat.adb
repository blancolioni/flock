with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships;
with Flock.Worlds.Advice;
with Flock.Worlds.Launching;
with Flock.Worlds.Lines;
with Flock.Worlds.Missile_Combat;

package body Flock.Worlds.Combat is

   use Flock.Vectors;
   use type Flock.Boids.Flight_Model;
   use type Flock.Chances.Hash;
   use type Flock.Ships.Weapon_Index;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Missile_Seed : constant Hash := 16#3A5C_91E7_0B2D_64F8#;

   Near_Enough : constant := 1.5;
   --  A pilot fires if the laser would pass within this many radii of the
   --  centre of the target. Some shots therefore miss.

   Keep_Target : constant := 0.7;
   --  A pilot only changes to a target that is nearer than this share of the
   --  distance to the present one

   Keep_Focus : constant := 0.5;
   --  The same for a target that a line of battle has chosen together

   Carrier_Range : constant := 200.0;
   --  Fighters of a carrier only attack enemies within this distance of it,
   --  so that its turrets can help and they can get back

   Memory : constant := 5.0;
   --  A pilot knows where a ship that hit it is, seen or not, for this many
   --  seconds

   Weak_Wall : constant := 0.05;
   --  A pilot turns the other wall to the enemy if the one that faces it is
   --  less full than this. If neither is better, it hides.

   Good_Wall : constant := 0.2;
   --  It stays hidden until one of its walls is this full. A pilot who hides
   --  sooner or longer is safer, but gives up too much of its fire.

   Roll_Time : constant := 1.5;
   --  A pilot who rolls away from waves starts this many seconds before the
   --  missiles arrive. A ship of the wall needs almost a second to roll far
   --  enough. Up to 2.5 seconds does about as well.

   Smallest_Wave : constant := 2;
   --  It is not worth it for fewer missiles than this

   Turn_Time : constant := 6.0;
   --  A pilot turns a side to a wave this many seconds before it arrives. A
   --  ship of the wall needs about 8 to turn by a right angle, but few waves
   --  come from far enough away for that.

   Almost_Loaded : constant := 1.0;
   --  A pilot starts to roll a band to a lance this many seconds before it
   --  can fire again. That is about how long it takes.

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
       and then (case World.Orders (Boid).Point is
                    when Flock.Computers.Yes           => False,
                    when Flock.Computers.No            => True,
                    when Flock.Computers.Pilot_Decides =>
                      World.Fighters (Boid.Team).Shows_Best_Side)
       and then Boid.Flight = Flock.Boids.Newtonian);

   function Rolls_Away
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Roll_Choice
   is (case World.Orders (Boid).Roll_Away is
          when Flock.Computers.Yes           => From_Waves,
          when Flock.Computers.No            => Never,
          when Flock.Computers.Pilot_Decides =>
            World.Fighters (Boid.Team).Rolls_Away)
   with Pre => World.Is_Fighter (Boid.Team);

   Tougher : constant := 1.15;
   --  A pilot turns one end to the enemy if it is this many times as tough
   --  as the other

   function Fights_In_Bands
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Ship.Has_Bands
       and then Shows_Best_Side (World, Boid)
       and then not World.Fighters (Boid.Team).Keeps_Course);

   function Battle_Range
     (Boid : Flock.Boids.Boid_Type)
      return Real
   is (1.2 * Real'Max
         (Flock.Ships.Reach (Boid.Ship),
          (if Boid.Missiles > 0
             and then Flock.Ships.Launches_Salvos (Boid.Ship)
           then Flock.Missiles.Reach else 0.0)));
   --  A ship with bands turns its side to an enemy within this distance

   function Is_Close
     (Boid    : Flock.Boids.Boid_Type;
      Missile : Flock.Missiles.Missile_Type;
      Time    : Positive_Real := Roll_Time)
      return Boolean
   is (Missile.Target = Boid.Id
       and then Norm (Missile.Position - Boid.Position)
                - Flock.Boids.Girth (Boid) < Time * Missile.Speed);
   --  Whether this missile gets to Boid within Time

   function Wave_Is_Close
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Time  : Positive_Real := Roll_Time)
      return Boolean;

   function Side_To_Wave
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3;
   --  Where to point the bow to turn a side to the nearest missile that
   --  chases Boid

   function Guards_Walls
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Fights_In_Bands (World, Boid)
       and then World.Fighters (Boid.Team).Guards_Walls
       and then not Flock.Ships.Has_Lance (Boid.Ship));

   function Meets_Wave
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether a wave of missiles is on its way to Boid, which has bands, so
   --  that it should turn a side to it. Then Aim says how.

   function Has_Ordered_Bow
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Flight = Flock.Boids.Newtonian
       and then World.Orders (Boid).Bow /= Zero);

   function Has_Ordered_Roof
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Flight = Flock.Boids.Newtonian
       and then World.Orders (Boid).Roof /= Zero);

   function Has_Lance_Near
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type;
      Margin      : Non_Negative_Real;
      Loaded_In   : Non_Negative_Real)
      return Boolean;
   --  Whether Other is an enemy whose lance reaches Boid, or would from this
   --  much closer, and can fire within this many seconds

   function Hides_From_Lance
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Guards_Walls (World, Boid)
       and then
         (for some Other of World.Boids =>
            Has_Lance_Near (World, Boid, Other, 0.0, Almost_Loaded)));

   function Roll_To_Hide
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Real;
   --  How far to roll to put the bands between Boid and the wave that is
   --  close, or else the enemies whose lances are. If there are none, its
   --  walls are weak, and it hides from as many enemies as possible.

   procedure Shoot
     (World     : in out World_Type'Class;
      Index     : Positive;
      Number    : Flock.Ships.Weapon_Index;
      Time_Step : Positive_Real;
      Damage    : in out Missile_Combat.Damage_Array);
   --  Let one weapon of a ship fire if it can, and add what it does to
   --  Damage

   procedure Choose_Targets
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);

   procedure Break_Off (World : in out World_Type'Class);
   --  See which teams give up the battle, if that is their habit

   procedure Let_Escape (World : in out World_Type'Class);
   --  Remove the ships that leave and that no enemy can see any more. A
   --  missile that chases one still has to be dealt with first.

   procedure Stop_Drones (World : in out World_Type'Class);
   --  Thargons go dead if their team has no mothership left

   procedure Stop_Uncontrolled (World : in out World_Type'Class);
   --  Ships that had computers drift once all of them are broken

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
      if Has_Ordered_Bow (World, Boid) then
         return World.Orders (Boid).Bow;
      elsif World.Is_Fighter (Boid.Team)
        and then World.Fighters (Boid.Team).Keeps_Course
      then
         return Zero;
      elsif Meets_Wave (World, Boid) then
         return Side_To_Wave (World, Boid);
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

         Gravity : constant Vector_3 := World.Gravity_At (Boid.Position);
         Heavy   : constant := 0.1;
         --  If gravity is more than this share of what the engine can do,
         --  the bow points up, so that the ship can stay up while it fires
      begin
         if Flock.Computers."="
              (World.Orders (Boid).Point, Flock.Computers.Yes)
           and then Norm (Offset) - Flock.Boids.Girth (Target)
             <= Battle_Range (Boid)
         then
            return Normalise
              (Offset + (Target.Velocity - Boid.Velocity) * Time_Step);
         end if;

         if Fights_In_Bands (World, Boid)
           and then Norm (Offset) - Flock.Boids.Girth (Target)
             <= Battle_Range (Boid)
         then
            return Flock.Ships.Broadside_On
              (Boid.Attitude, Normalise (Target.Position - Boid.Position),
               Near =>
                 (if Norm (Gravity) > Heavy * Boid.Ship.Acceleration
                  then -Normalise (Gravity)
                  else Lines.Station (World, Boid, Gap => 0.0).Heading));
         end if;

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

   ---------------
   -- Break_Off --
   ---------------

   procedure Break_Off (World : in out World_Type'Class) is

      Losing : constant := 0.7;
      --  A team gives up when the share of its strength that is left is less
      --  than this many times that of an enemy

      function Is_Of_Team
        (Boid : Flock.Boids.Boid_Type;
         Team : Team_Id)
         return Boolean
      is (Boid.Team = Team
          and then Boid.Home = 0
          and then not Flock.Ships.Is_Drone (Boid.Ship));
      --  Thargons and the fighters of a carrier do not count

      function Strength (Team : Team_Id) return Real
      is ([for Boid of World.Boids
             when Is_Of_Team (Boid, Team) and then not Boid.Inert =>
               Boid.Condition]'Reduce ("+", 0.0)
          / Real (Natural'Max (1, World.Aims (Team).Ships)));
      --  The share of it that is left

      function Is_Losing (Team : Team_Id) return Boolean
      is (for some Position in World.Fighters.Iterate =>
            not World.Are_Friends (Team, Fighter_Maps.Key (Position))
            and then Strength (Team)
                     < Losing * Strength (Fighter_Maps.Key (Position)));

      function Is_Harmless (Team : Team_Id) return Boolean
      is ((for some Boid of World.Boids => Is_Of_Team (Boid, Team))
          and then
            (for all Boid of World.Boids =>
               (if Is_Of_Team (Boid, Team)
                then Pilot_Fights_At (World, Boid) > 0.0
                  and then Boid.Missiles = 0
                  and then Flock.Ships.Count (Boid.Pods) = 0)));
      --  Whether all its ships stay too far away for their guns, and have no
      --  missiles left

   begin
      if not World.Can_Break_Off then
         return;
      end if;

      for Position in World.Fighters.Iterate loop
         declare
            Team : constant Team_Id := Fighter_Maps.Key (Position);
         begin
            if not World.Aims.Contains (Team) then
               World.Aims.Insert (Team, (others => <>));
            end if;
            if World.Aims (Team).Ships = 0 then
               for Boid of World.Boids loop
                  if Is_Of_Team (Boid, Team) then
                     World.Aims (Team).Ships := @ + 1;
                  end if;
               end loop;
            end if;
         end;
      end loop;

      for Position in World.Fighters.Iterate loop
         declare
            Team : constant Team_Id := Fighter_Maps.Key (Position);
         begin
            if World.Fighters (Position).Breaks_Off
              and then not World.Has_Broken_Off (Team)
              and then (Is_Losing (Team) or else Is_Harmless (Team))
            then
               World.Aims (Team).Broken_Off := True;
               World.Aims (Team).Broke_Off := World.Time;
            end if;
         end;
      end loop;
   end Break_Off;

   --------------------
   -- Choose_Targets --
   --------------------

   procedure Choose_Targets
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is

      function Best_Target
        (Boid   : Flock.Boids.Boid_Type;
         Habits : Fighter_Type)
         return Boid_Id'Base;

      procedure Choose_Focus (Team : Team_Id);
      --  Choose what the line of Team attacks together, if it does that

      function Is_In_Sight
        (Boid, Other : Flock.Boids.Boid_Type)
         return Boolean
      is (Is_Enemy (World, Boid, Other)
          and then Norm (Other.Position - Boid.Position)
                   <= Real'Min (World.Fighters (Boid.Team).Sight,
                                Boid.Ship.Sight)
          and then Flock.Boids.Can_See (Boid, Other.Position - Boid.Position)
          and then not Missile_Combat.Is_Hidden (World, Boid, Other.Position));

      function Shared_Target
        (Boid : Flock.Boids.Boid_Type)
         return Boid_Id'Base;
      --  The target of the line that Boid is part of, or zero if it has to
      --  choose for itself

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

         Home   : constant Natural := World.Find (Boid.Home);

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
              and then Knows_Of (World, Boid, Neighbour, Offset)
              and then (not Guards
                        or else Danger (Neighbour) <= Habits.Guard_Range)
              and then (Home = 0
                        or else Norm (Neighbour.Position
                                      - World.Boids (Home).Position)
                                <= Carrier_Range)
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

      ------------------
      -- Choose_Focus --
      ------------------

      procedure Choose_Focus (Team : Team_Id) is
         Now   : Aim_Record :=
                   (if World.Aims.Contains (Team) then World.Aims (Team)
                    else (others => <>));
         Best  : Boid_Id'Base := 0;
         Least : Real := Real'Last;
      begin
         for Enemy of World.Boids loop
            declare
               Cost : Real := 0.0;
               Seen : Boolean := False;
            begin
               if World.Is_Fighter (Enemy.Team)
                 and then not World.Are_Friends (Enemy.Team, Team)
               then
                  for Boid of World.Boids loop
                     if Boid.Team = Team and then World.Keeps_Line (Boid) then
                        Cost := @ + Norm (Flock.Boids.Offset (Boid, Enemy));
                        Seen := @ or else Is_In_Sight (Boid, Enemy);
                     end if;
                  end loop;
                  if Enemy.Id = Now.Focus then
                     Cost := @ * Keep_Focus;
                  end if;
                  if Seen and then Cost < Least then
                     Least := Cost;
                     Best := Enemy.Id;
                  end if;
               end if;
            end;
         end loop;
         Now.Focus := Best;
         World.Aims.Include (Team, Now);
      end Choose_Focus;

      -------------------
      -- Shared_Target --
      -------------------

      function Shared_Target
        (Boid : Flock.Boids.Boid_Type)
         return Boid_Id'Base
      is
         Index : constant Natural :=
                   (if World.Fighters (Boid.Team).Concentrates
                      and then World.Keeps_Line (Boid)
                    then World.Find (World.Aims (Boid.Team).Focus) else 0);
      begin
         return (if Index > 0 and then Is_In_Sight (Boid, World.Boids (Index))
                 then World.Boids (Index).Id else 0);
      end Shared_Target;

      Targets : array (1 .. World.Boids.Last_Index) of Boid_Id'Base :=
                  [others => 0];
      --  All pilots choose before any of them changes
   begin
      Refresh_Index (World);
      for Team in World.Fighters.Iterate loop
         if World.Fighters (Team).Concentrates then
            Choose_Focus (Fighter_Maps.Key (Team));
         end if;
      end loop;
      for I in Targets'Range loop
         if Is_Armed (World, World.Boids (I)) then
            Advice.Ask (World, I, Time_Step);
            Targets (I) := World.Orders (World.Boids (I)).Target;
            if Targets (I) = 0 then
               Targets (I) := Shared_Target (World.Boids (I));
            end if;
            if Targets (I) = 0 then
               Targets (I) :=
                 Best_Target
                   (World.Boids (I), World.Fighters (World.Boids (I).Team));
            end if;
         end if;
      end loop;
      Advice.Pass_On_Messages (World);
      for I in Targets'Range loop
         if World.Boids (I).Target /= Targets (I) then
            World.Boids (I).Target := Targets (I);
            World.Boids (I).Target_At := World.Time;
         end if;
      end loop;
   end Choose_Targets;

   -----------------
   -- Fears_Lance --
   -----------------

   function Fears_Lance
     (World  : World_Type'Class;
      Boid   : Flock.Boids.Boid_Type;
      Margin : Non_Negative_Real)
      return Boolean
   is (Guards_Walls (World, Boid)
       and then
         (for some Other of World.Boids =>
            Has_Lance_Near (World, Boid, Other, Margin, Real'Last)));

   -----------
   -- Fight --
   -----------

   procedure Fight
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      Damage : Missile_Combat.Damage_Array (1 .. World.Boids.Last_Index) :=
                 [others => <>];

      procedure Show_Explosions
        (Boid  : Flock.Boids.Boid_Type;
         Build : Flock.Builds.Build_Interface'Class;
         Since : Natural);
      --  Leave a blast for each explosion inside Boid after the first Since

      function Survives (Index : Positive) return Boolean;
      --  Damage a boid, and see whether that leaves anything of it. If so,
      --  armed ships recover a little.

      procedure Update_Retreat
        (Boid   : in out Flock.Boids.Boid_Type;
         Habits : Fighter_Type);
      --  A ship retreats if it is weak, or has nothing left to fight with. It
      --  is then alarmed about the nearest enemy, so that it flees.

      function Middle_Of_Enemies
        (Boid  : Flock.Boids.Boid_Type;
         Sight : Positive_Real)
         return Vector_3;
      --  Of those within Sight, where near ones count for more. This is its
      --  old Threat if there are none.

      -----------------------
      -- Middle_Of_Enemies --
      -----------------------

      function Middle_Of_Enemies
        (Boid  : Flock.Boids.Boid_Type;
         Sight : Positive_Real)
         return Vector_3
      is
         Total : Vector_3 := Zero;
         Share : Real := 0.0;
      begin
         for Other of World.Boids loop
            if Is_Enemy (World, Boid, Other) then
               declare
                  Gap    : constant Real :=
                             Norm (Other.Position - Boid.Position);
                  Weight : constant Real := 1.0 / Real'Max (1.0, Gap) ** 2;
               begin
                  if Gap <= Sight then
                     Total := @ + Other.Position * Weight;
                     Share := @ + Weight;
                  end if;
               end;
            end if;
         end loop;
         return (if Share = 0.0 then Boid.Threat else Total / Share);
      end Middle_Of_Enemies;

      ---------------------
      -- Show_Explosions --
      ---------------------

      procedure Show_Explosions
        (Boid  : Flock.Boids.Boid_Type;
         Build : Flock.Builds.Build_Interface'Class;
         Since : Natural)
      is
         Explosions : constant Flock.Builds.Explosion_Array :=
                        Build.Explosions;
      begin
         for Explosion of Explosions (Since + 1 .. Explosions'Last) loop
            World.Blasts.Append
              (Blast_Type'
                 (Kind     => Part_Exploded,
                  Time     => World.Time,
                  Position =>
                    Boid.Position
                    + Flock.Ships.From_Ship
                        (Boid.Attitude, Explosion.Position),
                  Radius   => Explosion.Reach,
                  Aboard   => Boid.Id,
                  Part     => Explosion.Part,
                  others   => <>));
         end loop;
      end Show_Explosions;

      --------------
      -- Survives --
      --------------

      function Survives (Index : Positive) return Boolean is
         Boid : Flock.Boids.Boid_Type renames World.Boids (Index);
      begin
         if not World.Builds.Contains (Boid.Id) then
            return Damage (Index).Is_Empty;
         elsif Damage (Index).Is_Empty then
            --  This is the usual case, and a copy of the ship takes time
            if Is_Armed (World, Boid) then
               World.Builds (Boid.Id).Recover (Time_Step);
               Flock.Boids.Update_Ship (Boid, World.Builds (Boid.Id));
               Boid.Missiles :=
                 Natural'Min (@, World.Builds (Boid.Id).Missiles);
            end if;
            return True;
         end if;

         declare
            Build : Flock.Builds.Build_Interface'Class :=
                      World.Builds.Element (Boid.Id);
            Before : constant Natural := Build.Explosions'Length;
         begin
            Build.Take_Damage
              ([for I in 1 .. Damage (Index).Last_Index =>
                  Damage (Index) (I)]);
            if Build.Is_Destroyed then
               Show_Explosions (Boid, Build, Before);
               return False;
            end if;

            --  Damage to ships that do not fight only counts if it destroys
            --  them at once
            if Is_Armed (World, Boid) then
               Show_Explosions (Boid, Build, Before);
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
         Order   : constant Flock.Computers.Order_Type :=
                     World.Orders (Boid).Retreat;
         Nearest : Real := Habits.Sight;
      begin
         Boid.Retreating :=
           not Flock.Ships.Is_Drone (Boid.Ship)
           and then
             ((case Order is
                  when Flock.Computers.Yes           => True,
                  when Flock.Computers.No            => False,
                  when Flock.Computers.Pilot_Decides =>
                    World.Has_Broken_Off (Boid.Team)
                    or else Boid.Condition < (if Boid.Retreating
                                              then Habits.Return_At
                                              else Habits.Retreat_At))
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
            if World.Is_Leaving (Boid) then
               --  Not from one enemy into the arms of another
               Boid.Threat := Middle_Of_Enemies (Boid, Habits.Sight);
            end if;
            if Flock.Computers."=" (Order, Flock.Computers.Yes)
              and then Boid.Threat = Zero
            then
               --  It has not met anyone yet, so there is no way to flee
               Boid.Alarm := 0.0;
            end if;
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
            World.Pods_Lost :=
              @ + Flock.Ships.Count (World.Boids (I).Pods);
            Remove_Boid (World, I);
         end if;
      end loop;

      Stop_Uncontrolled (World);
      if World.Can_Break_Off then
         Let_Escape (World);
         Break_Off (World);
      end if;
      for Boid of World.Boids loop
         if Is_Armed (World, Boid) then
            Update_Retreat (Boid, World.Fighters (Boid.Team));
            Boid.Hiding :=
              Fights_In_Bands (World, Boid)
              and then not Has_Ordered_Roof (World, Boid)
              and then
                (Hides_From_Lance (World, Boid)
                 or else World.Is_Leaving (Boid)
                 or else
                   (case Rolls_Away (World, Boid) is
                       when Never           => False,
                       when From_Waves      => Wave_Is_Close (World, Boid),
                       when With_Weak_Walls =>
                         (for all Wall of Boid.Ship.Walls =>
                            Wall < (if Boid.Hiding then Good_Wall
                                    else Weak_Wall))));
         end if;
      end loop;
      Stop_Drones (World);
      Launching.Launch_Drones (World, Time_Step);
      if World.Has_Carriers then
         Launching.Recall (World, Time_Step);
         Launching.Land (World);
         Launching.Launch_Fighters (World);
      end if;
      Choose_Targets (World, Time_Step);
      Missile_Combat.Launch (World, Time_Step);
   end Fight;

   --------------------
   -- Has_Lance_Near --
   --------------------

   function Has_Lance_Near
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type;
      Margin      : Non_Negative_Real;
      Loaded_In   : Non_Negative_Real)
      return Boolean
   is
      use Flock.Ships;
   begin
      if not Has_Lance (Other.Ship)
        or else not Is_Enemy (World, Boid, Other)
      then
         return False;
      end if;

      declare
         Gap : constant Real :=
                 Norm (Flock.Boids.Offset (Boid, Other))
                 - Flock.Boids.Girth (Boid);
      begin
         return
           (for some I in 1 .. Other.Ship.Weapon_Count =>
              Other.Ship.Weapons (I).Breaks_Walls
              and then Gap <= Other.Ship.Weapons (I).Reach + Margin
              and then Other.Reloads (I) <= Loaded_In);
      end;
   end Has_Lance_Near;

   ---------------
   -- Holds_Aim --
   ---------------

   function Holds_Aim
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (if Has_Ordered_Bow (World, Boid) then World.Orders (Boid).Holds_Bow
       else Meets_Wave (World, Boid));

   ------------------
   -- Is_In_Danger --
   ------------------

   function Is_In_Danger
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type)
      return Boolean
   is (Has_Lance_Near (World, Boid, Other, 0.0, Almost_Loaded));

   --------------
   -- Knows_Of --
   --------------

   function Knows_Of
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type;
      Offset      : Flock.Vectors.Vector_3)
      return Boolean
   is ((Flock.Boids.Can_See (Boid, Offset)
        or else (Other.Id = Boid.Hit_By
                 and then World.Time - Boid.Last_Hit < Memory))
       and then not Missile_Combat.Is_Hidden (World, Boid, Other.Position));

   ----------------
   -- Let_Escape --
   ----------------

   procedure Let_Escape (World : in out World_Type'Class) is

      function Can_Follow
        (Enemy : Flock.Boids.Boid_Type;
         Boid  : Flock.Boids.Boid_Type)
         return Boolean
      is (Is_Enemy (World, Boid, Enemy)
          and then Norm (Enemy.Position - Boid.Position)
                   <= Real'Min (World.Fighters (Enemy.Team).Sight,
                                Enemy.Ship.Sight));

      function Has_Escaped (Boid : Flock.Boids.Boid_Type) return Boolean
      is (World.Is_Leaving (Boid)
          and then not Boid.Inert
          and then Boid.Threat /= Zero
          and then not (for some Missile of World.Missiles =>
                          Missile.Target = Boid.Id)
          and then not (for some Enemy of World.Boids =>
                          Can_Follow (Enemy, Boid)));
      --  It must have met someone. Otherwise there is nothing to escape from.

   begin
      for I in reverse 1 .. World.Boids.Last_Index loop
         if Has_Escaped (World.Boids (I)) then
            World.Escaped.Append (World.Boids (I).Id);
            Remove_Boid (World, I);
         end if;
      end loop;
   end Let_Escape;

   ----------------
   -- Meets_Wave --
   ----------------

   function Meets_Wave
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (not World.Missiles.Is_Empty
       and then Fights_In_Bands (World, Boid)
       and then Rolls_Away (World, Boid) = From_Waves
       and then Wave_Is_Close (World, Boid, Turn_Time));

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
      if Has_Ordered_Roof (World, Boid) then
         declare
            Way : constant Vector_3 :=
                    Flock.Ships.To_Ship
                      (Boid.Attitude, World.Orders (Boid).Roof);
         begin
            --  With the bow that way, no roll helps
            return (if Norm ((0.0, Way.Y, Way.Z)) < 1.0E-3 then 0.0
                    else Real_Functions.Arctan (Y => Way.Z, X => Way.Y));
         end;
      elsif Index > 0 and then Fights_In_Bands (World, Boid) then
         if Boid.Hiding then
            return Roll_To_Hide (World, Boid);
         end if;

         declare
            use Flock.Ships;
            Way    : constant Vector_3 :=
                       Normalise
                         (World.Boids (Index).Position - Boid.Position);
            Facing : constant Ship_Side :=
                       (if To_Ship (Boid.Attitude, Way).Z < 0.0
                        then Left_Side else Right_Side);
            Other  : constant Ship_Side :=
                       (if Facing = Left_Side then Right_Side
                        else Left_Side);
         begin
            return Roll_To_Show
              (Boid.Attitude, Way,
               (if Boid.Ship.Walls (Facing) < Weak_Wall
                  and then Boid.Ship.Walls (Other)
                           > Boid.Ship.Walls (Facing) + 0.2
                then Other else Facing));
         end;
      end if;

      return
        (if Index = 0 then 0.0
         else Flock.Ships.Roll_To_Fire
           (Boid.Ship, Boid.Attitude,
            Normalise
              (Flock.Boids.Nearest_Point (World.Boids (Index), Boid.Position)
               - Boid.Position)));
   end Roll;

   ------------------
   -- Roll_To_Hide --
   ------------------

   function Roll_To_Hide
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Real
   is
      X, Y : Real := 0.0;

      procedure Add (Position : Vector_3);
      --  Something to hide from

      ---------
      -- Add --
      ---------

      procedure Add (Position : Vector_3) is
         Way : constant Vector_3 :=
                 Flock.Ships.To_Ship
                   (Boid.Attitude, Normalise (Position - Boid.Position));
         --  Its angle from straight up has these as its cosine and sine,
         --  times the same length
      begin
         X := @ + Way.Y ** 2 - Way.Z ** 2;
         Y := @ + 2.0 * Way.Y * Way.Z;
      end Add;

   begin
      --  A band on one side is as good as one on the other. So take the
      --  mean of twice the angle to each enemy, and halve that.
      if Hides_From_Lance (World, Boid)
        and then not (Rolls_Away (World, Boid) = From_Waves
                      and then Wave_Is_Close (World, Boid))
      then
         for Other of World.Boids loop
            if Has_Lance_Near (World, Boid, Other, 0.0, Almost_Loaded) then
               Add (Other.Position);
            end if;
         end loop;
      elsif Rolls_Away (World, Boid) = From_Waves
        and then (not World.Is_Leaving (Boid)
                  or else Wave_Is_Close (World, Boid))
      then
         for Missile of World.Missiles loop
            if Is_Close (Boid, Missile) then
               Add (Missile.Position);
            end if;
         end loop;
      else
         for Other of World.Boids loop
            if Is_Enemy (World, Boid, Other)
              and then Norm (Other.Position - Boid.Position)
                       <= Battle_Range (Boid)
            then
               Add (Other.Position);
            end if;
         end loop;
      end if;
      return (if X = 0.0 and then Y = 0.0 then 0.0
              else Real_Functions.Arctan (Y => Y, X => X) / 2.0);
   end Roll_To_Hide;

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
      Shots  : Natural := 0;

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

      function Can_Hit (Index : Positive) return Boolean
      is (not Flock.Boids.Shows_Band (World.Boids (Index), Muzzle)
          and then Can_Fire_At (Index)
          and then not Missile_Combat.Is_Hidden
                         (World, Boid, World.Boids (Index).Position));
      --  The same, but only if no bands or obstacles stop the shot

      function Shows_Good_Wall
        (Other : Flock.Boids.Boid_Type)
         return Boolean
      is (Other.Ship.Has_Bands
          and then Flock.Boids.Face_Shown (Other, Muzzle)
                   in Flock.Ships.Ship_Side
          and then Other.Ship.Walls (Flock.Boids.Face_Shown (Other, Muzzle))
                   > Good_Wall);
      --  Whether it is worth it to fire a lance at Other

      function Fires_At (Ordered : Natural) return Boolean
      is (Ordered > 0
          and then (not Laser.Breaks_Walls
                    or else Shows_Good_Wall (World.Boids (Ordered)))
          and then Can_Hit (Ordered));
      --  Whether the weapon can do what the computer of the ship orders

      function Fires_At_Other return Boolean;
      --  A turret that cannot point at what the pilot attacks, because the
      --  ship is in the way, fires at the nearest enemy that it can hit. On
      --  a large ship they all do, whatever the pilot attacks.

      function Fires_At_Missile return Boolean;
      --  Point defence takes the nearest missile that it can hit, whoever
      --  that chases

      function Hits_Missile (Id : Positive) return Boolean
      is (Laser.Missile_Aim = 1.0
          or else Chance
                    ((Hash (World.Step_Count) * 2 ** 32
                      + Hash (Number) * 2 ** 24
                      + Hash (Boid.Id) * 2 ** 12
                      + Hash (Id)) xor Missile_Seed)
                  < 1.0 - (1.0 - Laser.Missile_Aim) ** Shots);
      --  Whether the beam does not just miss it

      function Fires_At_Wall return Boolean;
      --  A lance takes the nearest wall that is worth it

      Has_Point_Defence : constant Boolean :=
                            (for some I in 1 .. Boid.Ship.Weapon_Count =>
                               Boid.Ship.Weapons (I).Point_Defence);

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
                 and then Can_Hit (I)
               then
                  Best := I;
                  Nearest := Distance;
               end if;
            end;
         end loop;
         return Best > 0 and then Can_Fire_At (Best);
      end Fires_At_Other;

      ----------------------
      -- Fires_At_Missile --
      ----------------------

      function Fires_At_Missile return Boolean is
         Best    : Natural := 0;
         Nearest : Real := Laser.Reach + Flock.Missiles.Radius;
      begin
         for I in 1 .. World.Missiles.Last_Index loop
            declare
               Missile  : Flock.Missiles.Missile_Type renames
                            World.Missiles (I);
               Distance : constant Real := Norm (Missile.Position - Muzzle);
            begin
               if Distance < Nearest
                 and then not World.Are_Friends (Boid.Team, Missile.Team)
                 and then Can_Fire (Missile.Position, Flock.Missiles.Radius)
               then
                  Best := I;
                  Nearest := Distance;
               end if;
            end;
         end loop;
         return Best > 0
           and then Can_Fire (World.Missiles (Best).Position,
                              Flock.Missiles.Radius);
      end Fires_At_Missile;

      -------------------
      -- Fires_At_Wall --
      -------------------

      function Fires_At_Wall return Boolean is
         Best    : Natural := 0;
         Nearest : Real := Boid.Ship.Sight;
      begin
         for I in 1 .. World.Boids.Last_Index loop
            declare
               Other    : Flock.Boids.Boid_Type renames World.Boids (I);
               Distance : constant Real := Norm (Other.Position - Muzzle);
            begin
               if Distance < Nearest
                 and then Is_Enemy (World, Boid, Other)
                 and then Shows_Good_Wall (Other)
                 and then Can_Hit (I)
               then
                  Best := I;
                  Nearest := Distance;
               end if;
            end;
         end loop;
         return Best > 0 and then Can_Fire_At (Best);
      end Fires_At_Wall;

      Wait  : Real := Real'Max (0.0, Reload - Time_Step);
      Reach : Real := Laser.Reach;
      Hit   : Natural := 0;
      Down  : Natural := 0;
      --  The ship or missile at the end of the beam
      Order : Flock.Computers.Weapon_Order_Type;
   begin
      if Wait > 1.0E-9 then
         Reload := Wait;
         return;
      end if;

      Order := World.Orders (Boid).Weapons (Number);
      if Order.Holds_Fire then
         Reload := Wait;
         return;
      elsif Laser.Point_Defence then
         if not Fires_At_Missile then
            Reload := Wait;
            return;
         end if;
      elsif Laser.Breaks_Walls then
         if not Fires_At (World.Find (Order.Target))
           and then not Fires_At_Wall
         then
            Reload := Wait;
            return;
         end if;
      elsif not Fires_At (World.Find (Order.Target))
        and then not (Threat > 0
              and then not Has_Point_Defence
              and then Flock.Ships.Follows_Missiles (Laser)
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
           and then Hits_Missile (World.Missiles (I).Id)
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
         Shielded => False,
         Lance    => Laser.Breaks_Walls);
      if Hit > 0 then
         if Is_Enemy (World, Boid, World.Boids (Hit)) then
            if Laser.Damage > 0.0 or else Laser.Breaks_Walls then
               declare
                  Seed : constant Hash :=
                           (Hash (World.Step_Count) * 2 ** 32
                            + Hash (Number / 8) * 2 ** 28
                            + Hash (Boid.Id) * 8 + Hash (Number mod 8)) * 4;
                  Impact : constant Flock.Builds.Hit_Type :=
                             (Kind      =>
                                (if Laser.Breaks_Walls
                                 then Flock.Builds.Lance
                                 else Flock.Builds.Beam),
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
                              others    => <>);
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

   ------------------
   -- Side_To_Wave --
   ------------------

   function Side_To_Wave
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3
   is
      Nearest : Real := Real'Last;
      Way     : Vector_3 := Zero;
   begin
      for Missile of World.Missiles loop
         if Missile.Target = Boid.Id
           and then Norm (Missile.Position - Boid.Position) < Nearest
         then
            Way := Missile.Position - Boid.Position;
            Nearest := Norm (Way);
         end if;
      end loop;
      return Flock.Ships.Broadside_On
        (Boid.Attitude, Normalise (Way), Near => Boid.Attitude.Forward);
   end Side_To_Wave;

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

   -----------------------
   -- Stop_Uncontrolled --
   -----------------------

   procedure Stop_Uncontrolled (World : in out World_Type'Class) is
   begin
      for Boid of World.Boids loop
         if Is_Armed (World, Boid)
           and then World.Computers.Contains (Boid.Id)
           and then (for all Unit of World.Builds (Boid.Id).Computers =>
                       Unit.Health = 0.0)
         then
            Boid.Inert := True;
            Boid.Retreating := False;
            Boid.Hiding := False;
            Boid.Alarm := 0.0;
            World.Order_Book.Exclude (Boid.Id);
         end if;
      end loop;
   end Stop_Uncontrolled;

   -------------------
   -- Wave_Is_Close --
   -------------------

   function Wave_Is_Close
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Time  : Positive_Real := Roll_Time)
      return Boolean
   is
      Count : Natural := 0;
   begin
      for Missile of World.Missiles loop
         if Is_Close (Boid, Missile, Time) then
            Count := @ + 1;
         end if;
      end loop;
      return Count >= Smallest_Wave;
   end Wave_Is_Close;

end Flock.Worlds.Combat;
