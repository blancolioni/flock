with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Worlds.Combat is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Near_Enough : constant := 1.5;
   --  A pilot fires if the laser would pass within this many radii of the
   --  centre of the target. Some shots therefore miss.

   Safety_Margin : constant := 1.0;
   --  A pilot does not fire if the laser would pass this close to the hull
   --  of a teammate, in metres

   Keep_Target : constant := 0.7;
   --  A pilot only changes to a target that is nearer than this share of the
   --  distance to the present one

   Memory : constant := 5.0;
   --  A pilot knows where a ship that hit it is, seen or not, for this many
   --  seconds

   function Is_Hidden
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Other : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether an obstacle hides Other from Boid, a fighter

   type Real_Array is array (Positive range <>) of Non_Negative_Real;

   function Is_Enemy
     (World       : World_Type'Class;
      Boid, Other : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Team /= Other.Team
       and then World.Is_Fighter (Other.Team)
       and then Other.Flight in Flock.Boids.Ship_Flight);

   function Is_Armed
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (World.Is_Fighter (Boid.Team)
       and then Boid.Flight in Flock.Boids.Ship_Flight);

   function Miss_Distance
     (Offset, Direction : Vector_3)
      return Non_Negative_Real
   is (Norm (Offset - Direction * Dot (Offset, Direction)));
   --  How far a line in Direction, a unit vector, passes from Offset

   procedure Shoot
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real;
      Damage    : in out Real_Array);
   --  Let one ship fire if it can, and add what it does to Damage

   procedure Choose_Targets (World : in out World_Type'Class);

   ---------
   -- Aim --
   ---------

   function Aim
     (World     : World_Type'Class;
      Boid      : Flock.Boids.Boid_Type;
      Time_Step : Positive_Real)
      return Flock.Vectors.Vector_3
   is
      Index : constant Natural :=
                (if Is_Armed (World, Boid) and then not Boid.Retreating
                   and then not Boid.Ship.Laser.Turret
                 then World.Find (Boid.Target) else 0);
   begin
      if Index = 0
        or else Is_Hidden (World, Boid, World.Boids (Index))
      then
         return Zero;
      end if;

      declare
         Target : Flock.Boids.Boid_Type renames
                    World.Boids.Constant_Reference (Index);
         Offset : constant Vector_3 := Target.Position - Boid.Position;
      begin
         return
           (if Norm (Offset) - Target.Radius > 1.2 * Boid.Ship.Laser.Reach
            then Zero
            else Normalise
              (Offset + (Target.Velocity - Boid.Velocity) * Time_Step));
      end;
   end Aim;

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

         procedure Ask
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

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

         ----------
         -- Look --
         ----------

         procedure Look
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
            Cost : Real := Distance;
         begin
            if Is_Enemy (World, Boid, Neighbour)
              and then (Flock.Boids.Can_See (Boid, Offset)
                        or else (Neighbour.Id = Boid.Hit_By
                                 and then World.Time - Boid.Last_Hit
                                          < Memory))
              and then not Is_Hidden (World, Boid, Neighbour)
            then
               if Neighbour.Id = Boid.Target then
                  Cost := @ * Keep_Target;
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
         World.For_Each_Neighbour (Boid, Habits.Sight, Look'Access);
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
         World.Boids (I).Target := Targets (I);
      end loop;
   end Choose_Targets;

   -----------
   -- Fight --
   -----------

   procedure Fight
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      Damage : Real_Array (1 .. World.Boids.Last_Index) := [others => 0.0];

      procedure Update_Retreat
        (Boid   : in out Flock.Boids.Boid_Type;
         Habits : Fighter_Type);
      --  A ship that retreats is alarmed about the nearest enemy, so that it
      --  flees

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
           Boid.Energy
             < Boid.Ship.Max_Energy
               * (if Boid.Retreating then Habits.Return_At
                  else Habits.Retreat_At);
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

      for I in Damage'Range loop
         if Is_Armed (World, World.Boids (I)) then
            Shoot (World, I, Time_Step, Damage);
         end if;
      end loop;

      for I in reverse Damage'Range loop
         if Damage (I) > 0.0 and then Damage (I) >= World.Boids (I).Energy
         then
            World.Destroyed.Append (World.Boids (I).Id);
            World.Boids.Delete (I);
         elsif Is_Armed (World, World.Boids (I)) then
            World.Boids (I).Energy :=
              Real'Min
                (@ - Damage (I)
                 + World.Boids (I).Ship.Recharge_Rate * Time_Step,
                 World.Boids (I).Ship.Max_Energy);
         end if;
      end loop;

      for Boid of World.Boids loop
         if Is_Armed (World, Boid) then
            Update_Retreat (Boid, World.Fighters (Boid.Team));
         end if;
      end loop;
      Choose_Targets (World);
   end Fight;

   ---------------
   -- Is_Hidden --
   ---------------

   function Is_Hidden
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type;
      Other : Flock.Boids.Boid_Type)
      return Boolean
   is
      Line : constant Vector_3 := Other.Position - Boid.Position;

      function Nearest_Point (Position : Vector_3) return Vector_3
      is (Boid.Position
          + Line * Real'Max
              (0.0,
               Real'Min
                 (1.0,
                  Dot (Position - Boid.Position, Line) / Dot (Line, Line))));
      --  The point between the two that is nearest to Position

   begin
      return World.Fighters (Boid.Team).Hidden_By_Obstacles
        and then Line /= Zero
        and then (for some Obstacle of World.Obstacles =>
                    Norm (Nearest_Point (Obstacle.Position)
                          - Obstacle.Position)
                    < Obstacle.Radius);
   end Is_Hidden;

   -----------
   -- Shoot --
   -----------

   procedure Shoot
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real;
      Damage    : in out Real_Array)
   is
      Boid   : Flock.Boids.Boid_Type renames World.Boids (Index);
      Laser  : Flock.Ships.Laser_Type renames Boid.Ship.Laser;
      Target : constant Natural := World.Find (Boid.Target);
      Beam   : Vector_3 := Zero;
      --  The direction of the shot

      function Can_Fire return Boolean;
      --  Whether the laser points at the target, with no teammates near the
      --  beam

      function Distance_To
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Real;
      --  How far the beam goes before it reaches this sphere, or Real'Last
      --  if it misses

      --------------
      -- Can_Fire --
      --------------

      function Can_Fire return Boolean is
         Goal   : Flock.Boids.Boid_Type renames World.Boids (Target);
         Offset : constant Vector_3 := Goal.Position - Boid.Position;
      begin
         return Dot (Offset, Beam) > 0.0
           and then Norm (Offset) - Goal.Radius <= Laser.Reach
           and then Miss_Distance (Offset, Beam) <= Near_Enough * Goal.Radius
           and then
             (for all Other of World.Boids =>
                Other.Team /= Boid.Team
                or else Other.Id = Boid.Id
                or else Dot (Other.Position - Boid.Position, Beam)
                        not in 0.0 .. Laser.Reach + Other.Radius
                or else Miss_Distance (Other.Position - Boid.Position, Beam)
                        > Other.Radius + Safety_Margin);
      end Can_Fire;

      -----------------
      -- Distance_To --
      -----------------

      function Distance_To
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Real
      is
         Offset : constant Vector_3 := Position - Boid.Position;
         Along  : constant Real := Dot (Offset, Beam);
         Miss   : constant Real := Miss_Distance (Offset, Beam);
      begin
         return
           (if Along <= 0.0 or else Miss > Radius then Real'Last
            else Real'Max
              (0.0,
               Along - Real_Functions.Sqrt (Radius ** 2 - Miss ** 2)));
      end Distance_To;

      Wait  : Real := Real'Max (0.0, Boid.Reload - Time_Step);
      Shots : Natural := 0;
      Reach : Real := Laser.Reach;
      Hit   : Natural := 0;
   begin
      if Target > 0 then
         Beam :=
           (if Laser.Turret
            then Normalise (World.Boids (Target).Position - Boid.Position)
            else Boid.Attitude.Forward);
      end if;
      if Target = 0 or else not Can_Fire then
         Boid.Reload := Wait;
         return;
      end if;

      --  Several shots fit in a long time step
      Wait := (if Boid.Reload = 0.0 then 0.0 else Boid.Reload - Time_Step);
      while Wait <= 1.0E-9 loop
         Shots := @ + 1;
         Wait := @ + Laser.Interval;
      end loop;
      Boid.Reload := Wait;
      if Shots = 0 then
         return;
      end if;

      for Obstacle of World.Obstacles loop
         Reach :=
           Real'Min (@, Distance_To (Obstacle.Position, Obstacle.Radius));
      end loop;
      for I in 1 .. World.Boids.Last_Index loop
         if I /= Index
           and then Distance_To
                      (World.Boids (I).Position, World.Boids (I).Radius)
                    < Reach
         then
            Hit := I;
            Reach :=
              Distance_To (World.Boids (I).Position, World.Boids (I).Radius);
         end if;
      end loop;

      Boid.Last_Shot := World.Time;
      Boid.Shot_End := Boid.Position + Beam * Reach;
      Boid.Shot_Hit := 0;
      if Hit > 0 then
         Boid.Shot_Hit := World.Boids (Hit).Id;
         if Is_Enemy (World, Boid, World.Boids (Hit)) then
            Damage (Hit) := @ + Real (Shots) * Laser.Damage;
            World.Boids (Hit).Last_Hit := World.Time;
            World.Boids (Hit).Hit_By := Boid.Id;
            World.Boids (Hit).Hit_From := Boid.Position;
         end if;
      end if;
   end Shoot;

end Flock.Worlds.Combat;
