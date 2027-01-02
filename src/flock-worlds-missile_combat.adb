with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships.Bands;
with Flock.Worlds.Combat;

package body Flock.Worlds.Missile_Combat is

   use Flock.Vectors;
   use type Combat.Hash;
   use type Flock.Computers.Order_Type;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Safety_Margin : constant := 1.0;
   --  A pilot does not fire if the shot would pass this close to the hull of
   --  a teammate, in metres

   Laser_Patience : constant := 1.0;
   --  A pilot launches a missile if it has had a target for this many
   --  seconds, but has not been able to fire its laser

   Launch_Interval : constant := 5.0;
   --  Seconds between missiles from one ship

   Salvo_Interval : constant := 10.0;
   --  Seconds between salvos from a ship with launchers

   Shortest_Shot : constant := 20.0;
   --  A pilot does not launch at a target nearer than this, because the
   --  blast would hurt its own ship

   Wave_Patience : constant := 5.0;
   --  A line that concentrates its fire waits this many seconds at most,
   --  after the first of its ships is ready to launch

   Pod_Interval : constant := 1.0;
   --  Seconds between pods from one ship. Launching all of them at once would
   --  leave no time to destroy any.

   Pod_Safety : constant := 25.0;
   --  An explosion destroys a pod within this many metres. It is much weaker
   --  than a ship, and full of missiles.

   Room_For_Teammates : constant := 5.0;
   --  A pilot does not launch if a teammate is this close to the target

   Large_Salvo : constant := 6;
   --  A team sends this many missiles after a large ship at the same time,
   --  and one after any other

   ECM_Interval : constant := 2.0;

   ECM_Seed : constant Combat.Hash := 16#71D9_0E4B_A836_52CF#;

   Last_Resort  : constant := 30.0;
   --  A pilot who can shoot at a missile only uses ECM when it is this
   --  close, in metres. That is about a second before it hits.

   Memory : constant := 48.0;
   --  A team judges its missiles by about the last this many

   Hopeless : constant := 0.1;
   --  It closes in when less than this share of them hit

   procedure Learn
     (World : in out World_Type'Class;
      Team  : Team_Id;
      Hit   : Boolean);
   --  A missile of Team is gone. Take note of whether it hit a ship, and not
   --  only its bands.

   function Needs_ECM
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether a missile chases Boid that it cannot stop with its laser

   procedure Remove
     (World : in out World_Type'Class;
      Index : Positive;
      Kind  : Blast_Kind;
      By    : Boid_Id'Base := 0);
   --  Remove a missile, and leave a blast of this kind in its place. By is
   --  the ship whose bands stopped it, if any.

   procedure Explode
     (World  : in out World_Type'Class;
      Index  : Positive;
      Damage : in out Damage_Array;
      Stop   : Natural := 0;
      Sheet  : Flock.Ships.Bands.Sheet_Face := Flock.Ships.Top);
   --  Let a missile hurt everything near it, and remove it. If it explodes on
   --  a band or wall, Stop is the index of that boid, and Sheet is what it
   --  meets.

   procedure Destroy_Pods
     (World    : in out World_Type'Class;
      Position : Vector_3);
   --  Something explodes at Position. Destroy the pods near it that a ship
   --  still tows, whoever launched it.

   procedure Wear_Down
     (World : in out World_Type'Class;
      Boid  : in out Flock.Boids.Boid_Type;
      Sheet : Flock.Ships.Bands.Sheet_Face;
      Speed : Vector_3);
   --  Let a missile with this velocity explode on a sheet of Boid. This counts
   --  at once, so that the next missile can get through if the wall is empty.

   procedure Remove_Near
     (World    : in out World_Type'Class;
      Position : Vector_3;
      Radius   : Non_Negative_Real;
      Count    : in out Natural;
      Spare    : Team_Id'Base := 0);
   --  Remove all missiles within Radius of Position, and add them to Count.
   --  Leave those that this team launched in waves.

   function Salvo_Size
     (Boid, Target : Flock.Boids.Boid_Type)
      return Natural
   is (Natural'Min
         (Boid.Missiles,
          Boid.Ship.Tubes (Flock.Boids.Face_Shown (Boid, Target.Position))));
   --  How many missiles a ship with launchers can send to Target at once

   ------------------
   -- Destroy_Pods --
   ------------------

   procedure Destroy_Pods
     (World    : in out World_Type'Class;
      Position : Vector_3)
   is
   begin
      for Boid of World.Boids loop
         for Pod in Boid.Pods'Range loop
            if Boid.Pods (Pod) then
               declare
                  Place : constant Vector_3 :=
                            Boid.Position
                            + Flock.Ships.From_Ship
                                (Boid.Attitude,
                                 Flock.Ships.Pod_Place (Boid.Ship, Pod));
               begin
                  if Norm (Place - Position) <= Pod_Safety then
                     Boid.Pods (Pod) := False;
                     World.Pods_Lost := @ + 1;
                     World.Blasts.Append
                       (Blast_Type'
                          (Kind     => Pod_Lost,
                           Time     => World.Time,
                           Position => Place,
                           Radius   => Flock.Missiles.Blast_Radius,
                           Towed_By => Boid.Id,
                           Pod      => Pod,
                           others   => <>));
                  end if;
               end;
            end if;
         end loop;
      end loop;
   end Destroy_Pods;

   -------------
   -- Explode --
   -------------

   procedure Explode
     (World  : in out World_Type'Class;
      Index  : Positive;
      Damage : in out Damage_Array;
      Stop   : Natural := 0;
      Sheet  : Flock.Ships.Bands.Sheet_Face := Flock.Ships.Top)
   is
      Missile : constant Flock.Missiles.Missile_Type :=
                  World.Missiles (Index);
      Deadly  : constant := 7.0;
      --  A blast destroys other missiles within this distance. That is about
      --  where it does more damage than a missile can take.
   begin
      Remove (World, Index, Explosion,
              By => (if Stop > 0 then World.Boids (Stop).Id else 0));
      if Stop > 0 then
         Wear_Down
           (World, World.Boids (Stop), Sheet,
            Flock.Missiles.Velocity (Missile));
      end if;

      for I in Damage'Range loop
         declare
            Boid   : Flock.Boids.Boid_Type renames World.Boids (I);
            Point  : constant Vector_3 :=
                       Flock.Boids.Nearest_Point (Boid, Missile.Position);
            Offset : constant Vector_3 := Point - Missile.Position;
            Away   : constant Vector_3 := Normalise (Offset);
            Force  : constant Non_Negative_Real :=
                       Flock.Missiles.Damage
                         (Gap     => Norm (Offset) - Flock.Boids.Girth (Boid),
                          Closing =>
                            Dot (Flock.Missiles.Velocity (Missile)
                                 - Boid.Velocity, Away));
         begin
            if I /= Stop and then Force > 0.0 then
               Damage (I).Append
                 (Flock.Builds.Hit_Type'
                    (Kind      => Flock.Builds.Blast,
                     Damage    => Force,
                     Direction => Flock.Ships.To_Ship (Boid.Attitude, Away),
                     Place     =>
                       (Combat.Place_Along (Boid, Point), 0.5, 0.5),
                     Width     =>
                       (if Flock.Ships.Is_Large (Boid.Ship)
                        then Real'Min
                          (1.0, 2.0 * Flock.Missiles.Blast_Radius
                                / Boid.Ship.Keel)
                        else 1.0),
                     Origin    =>
                       (if Flock.Ships.Bands.Is_Inside
                             (Boid.Ship,
                              Flock.Ships.To_Ship
                                (Boid.Attitude,
                                 Missile.Position - Boid.Position))
                        then Flock.Builds.Inside_Bands
                        else Flock.Builds.Outside_Bands)));
            end if;
         end;
      end loop;
      Remove_Near
        (World, Missile.Position, Deadly, World.Missile_Counts.Shot_Down,
         Spare => (if Missile.In_Wave then Missile.Team else 0));
      Destroy_Pods (World, Missile.Position);
   end Explode;

   ---------
   -- Fly --
   ---------

   procedure Fly
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real;
      Damage    : in out Damage_Array)
   is

      procedure Fly_One (Index : Positive);

      -------------
      -- Fly_One --
      -------------

      procedure Fly_One (Index : Positive) is
         Missile : Flock.Missiles.Missile_Type := World.Missiles (Index);
         Start   : constant Vector_3 := Missile.Position;
         Target  : constant Natural := World.Find (Missile.Target);

         First   : Real := Real'Last;
         --  How far along this step the missile explodes, from 0 to 1

         Stop    : Natural := 0;
         Meets   : Flock.Ships.Bands.Crossing_Type;
         --  The boid with bands that stop it, and where, if that comes first

         procedure Look_Out
           (Boid : Flock.Boids.Boid_Type;
            Near : Non_Negative_Real);
         --  See whether the missile comes within Near of the hull of Boid

         procedure Look_For_Bands (Index : Positive);
         --  See whether it meets the bands or walls of this boid before that

         --------------------
         -- Look_For_Bands --
         --------------------

         procedure Look_For_Bands (Index : Positive) is
            Boid : Flock.Boids.Boid_Type renames World.Boids (Index);
         begin
            if Boid.Ship.Has_Bands then
               declare
                  Way : constant Flock.Ships.Bands.Crossing_Type :=
                          Flock.Ships.Bands.First_Crossing
                            (Boid.Ship,
                             From =>
                               Flock.Ships.To_Ship
                                 (Boid.Was_Facing,
                                  Start - (Boid.Position
                                           - Boid.Velocity * Time_Step)),
                             To   =>
                               Flock.Ships.To_Ship
                                 (Boid.Attitude,
                                  Missile.Position - Boid.Position));
               begin
                  if Way.Exists and then Way.Share <= First then
                     First := Way.Share;
                     Stop := Index;
                     Meets := Way;
                  end if;
               end;
            end if;
         end Look_For_Bands;

         --------------
         -- Look_Out --
         --------------

         procedure Look_Out
           (Boid : Flock.Boids.Boid_Type;
            Near : Non_Negative_Real)
         is
            From : constant Vector_3 :=
                     Start - (Boid.Position - Boid.Velocity * Time_Step);
            Path : constant Vector_3 := Missile.Position - Boid.Position
                     - From;
            Beside : constant Vector_3 :=
                       (if Flock.Ships.Is_Large (Boid.Ship)
                        then Flock.Boids.Nearest_Point
                               (Boid, Missile.Position) - Boid.Position
                        else Zero);
            --  The part of the ship that it flies past
            Time : constant Real :=
                     (if Path = Zero then 0.0
                      else Real'Max
                        (0.0,
                         Real'Min
                           (1.0,
                            Dot (Beside - From, Path) / Dot (Path, Path))));
            --  When it is closest
         begin
            if Norm (From + Path * Time - Beside)
              <= Flock.Boids.Girth (Boid) + Flock.Missiles.Radius + Near
            then
               First := Real'Min (@, Time);
            end if;
         end Look_Out;

      begin
         if Target = 0
           or else World.Boids (Target).Inert
           or else Missile.Flown
                   >= (if Missile.Swing = Zero then Flock.Missiles.Reach
                       else Flock.Missiles.Pod_Reach)
         then
            World.Missile_Counts.Gave_Up := @ + 1;
            Remove (World, Index, Puff);
            return;
         end if;

         Flock.Missiles.Fly
           (Missile,
            Flock.Boids.Nearest_Point
              (World.Boids (Target), Missile.Position),
            World.Boids (Target).Velocity, Time_Step);
         World.Missiles (Index) := Missile;

         for I in Damage'Range loop
            if World.Boids (I).Id /= Missile.Owner then
               Look_Out
                 (World.Boids (I),
                  (if I = Target then Flock.Missiles.Proximity else 0.0));
            end if;
         end loop;
         for I in Damage'Range loop
            if World.Boids (I).Id /= Missile.Owner then
               Look_For_Bands (I);
            end if;
         end loop;

         if (for some Obstacle of World.Obstacles =>
               Distance_To_Segment
                 (Start  => Start - Obstacle.Position,
                  Finish =>
                    Start
                    + (Missile.Position - Start) * Real'Min (First, 1.0)
                    - Obstacle.Position)
               < Obstacle.Radius + Flock.Missiles.Radius)
         then
            World.Missile_Counts.Blocked := @ + 1;
            Remove (World, Index, Puff);
         elsif Stop > 0 then
            World.Missiles (Index).Position :=
              World.Boids (Stop).Position
              + Flock.Ships.From_Ship
                  (World.Boids (Stop).Attitude, Meets.Place);
            World.Missile_Counts.Stopped := @ + 1;
            Learn (World, Missile.Team, Hit => False);
            Explode (World, Index, Damage, Stop, Meets.Sheet);
         elsif First <= 1.0 then
            World.Missiles (Index).Position :=
              Start + (Missile.Position - Start) * First;
            World.Missile_Counts.Hit := @ + 1;
            Learn (World, Missile.Team, Hit => True);
            Explode (World, Index, Damage);
         end if;
      end Fly_One;

      Before : constant Flock.Missiles.Missile_Vectors.Vector :=
                 World.Missiles;
      --  A blast can destroy other missiles too
   begin
      for Missile of Before loop
         for Index in 1 .. World.Missiles.Last_Index loop
            if World.Missiles (Index).Id = Missile.Id then
               Fly_One (Index);
               exit;
            end if;
         end loop;
      end loop;
   end Fly;

   ---------------
   -- Is_Hidden --
   ---------------

   function Is_Hidden
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Position : Flock.Vectors.Vector_3)
      return Boolean
   is (World.Fighters (Boid.Team).Hidden_By_Obstacles
       and then (for some Obstacle of World.Obstacles =>
                   Distance_To_Segment
                     (Boid.Position - Obstacle.Position,
                      Position - Obstacle.Position)
                   < Obstacle.Radius));

   ---------------
   -- Is_In_Way --
   ---------------

   function Is_In_Way
     (World     : World_Type'Class;
      Boid      : Flock.Boids.Boid_Type;
      From      : Flock.Vectors.Vector_3;
      Direction : Flock.Vectors.Vector_3;
      Reach     : Non_Negative_Real)
      return Boolean
   is

      function Is_Near (Other : Flock.Boids.Boid_Type) return Boolean;

      -------------
      -- Is_Near --
      -------------

      function Is_Near (Other : Flock.Boids.Boid_Type) return Boolean is
      begin
         if Flock.Ships.Is_Large (Other.Ship) then
            declare
               Line : constant Segment_Type :=
                        Shortest_Between
                          ((From, From + Direction * Reach),
                           Flock.Boids.Keel (Other));
            begin
               return Norm (Line.Finish - Line.Start)
                 <= Other.Ship.Girth + Safety_Margin;
            end;
         else
            return Dot (Other.Position - From, Direction)
                in 0.0 .. Reach + Other.Radius
              and then Miss_Distance (Other.Position - From, Direction)
                       <= Other.Radius + Safety_Margin;
         end if;
      end Is_Near;

   begin
      return (for some Other of World.Boids =>
                World.Are_Friends (Other.Team, Boid.Team)
                and then Other.Id /= Boid.Id
                and then Is_Near (Other));
   end Is_In_Way;

   ---------
   -- Jam --
   ---------

   procedure Jam
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      procedure Destroy_Missiles (Boid : Flock.Boids.Boid_Type);
      --  Boid uses its ECM. The further away a missile is, the better its
      --  chance to get through.

      ----------------------
      -- Destroy_Missiles --
      ----------------------

      procedure Destroy_Missiles (Boid : Flock.Boids.Boid_Type) is
         Jams : constant Flock.Builds.Jamming_Type :=
                  World.Builds (Boid.Id).Jamming;

         function Is_Jammed
           (Missile : Flock.Missiles.Missile_Type)
            return Boolean;

         ---------------
         -- Is_Jammed --
         ---------------

         function Is_Jammed
           (Missile : Flock.Missiles.Missile_Type)
            return Boolean
         is
            Share : constant Real :=
                      Norm (Missile.Position - Boid.Position) / ECM_Radius;
         begin
            return Share <= 1.0
              and then not (Jams.Spares_Friends
                            and then World.Are_Friends
                                       (Missile.Team, Boid.Team))
              and then Combat.Chance
                         ((Combat.Hash (World.Step_Count) * 2 ** 32
                           + Combat.Hash (Boid.Id) * 2 ** 16
                           + Combat.Hash (Missile.Id)) xor ECM_Seed)
                       < Jams.Near + Share * (Jams.Far - Jams.Near);
         end Is_Jammed;

      begin
         for I in reverse 1 .. World.Missiles.Last_Index loop
            if Is_Jammed (World.Missiles (I)) then
               Remove (World, I, Puff);
               World.Missile_Counts.Jammed := @ + 1;
            end if;
         end loop;
      end Destroy_Missiles;

   begin
      for Boid of World.Boids loop
         if World.Is_Fighter (Boid.Team)
           and then World.Fighters (Boid.Team).ECM
           and then World.Builds.Contains (Boid.Id)
           and then World.Builds (Boid.Id).Has_ECM (Boid.Id)
         then
            Boid.ECM_In := Real'Max (0.0, @ - Time_Step);
            if Boid.ECM_In < 1.0E-9
              and then not Boid.Inert
              and then World.Builds (Boid.Id).Can_Spend (ECM_Cost)
              and then
                (case World.Orders (Boid).ECM is
                    when Flock.Computers.Pilot_Decides =>
                      Needs_ECM (World, Boid),
                    when Flock.Computers.Yes           => True,
                    when Flock.Computers.No            => False)
            then
               Destroy_Missiles (Boid);
               World.Blasts.Append
                 (Blast_Type'(Pulse, World.Time, Boid.Position, ECM_Radius,
                              others => <>));
               Boid.ECM_In := ECM_Interval;
               World.Builds (Boid.Id).Spend (ECM_Cost);
               Flock.Boids.Update_Ship (Boid, World.Builds (Boid.Id));
            end if;
         end if;
      end loop;
   end Jam;

   ------------
   -- Launch --
   ------------

   procedure Launch
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is

      function Is_Worth_It
        (Boid, Target : Flock.Boids.Boid_Type;
         From_Pods    : Boolean)
         return Boolean;

      procedure Launch_Missile
        (Boid      : Flock.Boids.Boid_Type;
         Position  : Vector_3;
         Direction : Vector_3;
         In_Wave   : Boolean;
         Swing     : Vector_3 := Zero);

      procedure Launch_Pod (Boid : in out Flock.Boids.Boid_Type);
      --  Launch all that is in the last pod that it tows, and leave it behind

      procedure Launch_Salvo (Boid : in out Flock.Boids.Boid_Type);
      --  Launch from everywhere along the face that looks at the target.
      --  Bands do not let missiles through.

      function Joins_Wave (Boid : Flock.Boids.Boid_Type) return Boolean
      is (World.Is_Fighter (Boid.Team)
          and then World.Orders (Boid).Launch = Flock.Computers.Pilot_Decides
          and then World.Fighters (Boid.Team).Concentrates
          and then World.Keeps_Line (Boid)
          and then Flock.Ships.Launches_Salvos (Boid.Ship)
          and then Boid.Missiles > 0
          and then not Boid.Retreating
          and then Boid.Target > 0
          and then Boid.Target = World.Aims (Boid.Team).Focus);
      --  Whether Boid launches so that its wave arrives with those of others

      function Flight_Time (Boid : Flock.Boids.Boid_Type) return Real
      is (Norm (World.Boids (World.Find (Boid.Target)).Position
                - Boid.Position) / Flock.Missiles.Max_Speed);
      --  About how long its missiles take to reach its target

      procedure Plan_Wave (Team : Team_Id);
      --  Decide when the next waves of a line arrive, once all of its ships
      --  are ready or it has waited long enough

      -----------------
      -- Is_Worth_It --
      -----------------

      function Is_Worth_It
        (Boid, Target : Flock.Boids.Boid_Type;
         From_Pods    : Boolean)
         return Boolean
      is
         Offset : constant Vector_3 :=
                    Flock.Boids.Nearest_Point (Target, Boid.Position)
                    - Boid.Position;

         Broadside : constant Boolean :=
                    From_Pods or else Flock.Ships.Launches_Salvos (Boid.Ship);
         --  These are meant to swamp the defences of a ship, so there is no
         --  limit to how many chase it

         Salvo  : constant Positive :=
                    (if Flock.Ships.Is_Large (Target.Ship)
                     then Large_Salvo else 1);
         Chasing : Natural := 0;
         --  Missiles that already go for Target

         Orders : constant Flock.Computers.Orders_Type :=
                    World.Orders (Boid);
         Order  : constant Flock.Computers.Order_Type :=
                    (if From_Pods
                       and then Orders.Pods /= Flock.Computers.Pilot_Decides
                     then Orders.Pods else Orders.Launch);
         --  If the team does not use missiles, no order changes that
      begin
         for Missile of World.Missiles loop
            if World.Are_Friends (Missile.Team, Boid.Team)
              and then Missile.Target = Target.Id
            then
               Chasing := @ + 1;
            end if;
         end loop;

         return (if From_Pods then True
                 elsif Broadside then Salvo_Size (Boid, Target) > 0
                 else Chasing < Salvo or else Order = Flock.Computers.Yes)
           and then Order /= Flock.Computers.No
           and then not Flock.Boids.Shows_Band (Target, Boid.Position)
           and then Norm (Offset) in Shortest_Shot .. Flock.Missiles.Reach
           and then not Flock.Ships.Is_Drone (Target.Ship)
           and then
             (case World.Fighters (Boid.Team).Missiles is
                 when No_Missiles       => False,
                 when Fire_Early        =>
                   Order = Flock.Computers.Yes
                   or else Broadside
                   or else World.Time
                           - Real'Max (Boid.Last_Shot, Boid.Target_At)
                           > Laser_Patience,
                 when Save_For_Fleeing  =>
                   Order = Flock.Computers.Yes or else Target.Retreating)
           and then not Is_Hidden (World, Boid, Target.Position)
           and then not Is_In_Way
                          (World, Boid, Boid.Position,
                           Normalise (Offset), Norm (Offset))
           and then not
             (for some Other of World.Boids =>
                World.Are_Friends (Other.Team, Boid.Team)
                and then Norm (Flock.Boids.Offset (Target, Other))
                         - Flock.Boids.Girth (Other) < Room_For_Teammates);
      end Is_Worth_It;

      --------------------
      -- Launch_Missile --
      --------------------

      procedure Launch_Missile
        (Boid      : Flock.Boids.Boid_Type;
         Position  : Vector_3;
         Direction : Vector_3;
         In_Wave   : Boolean;
         Swing     : Vector_3 := Zero)
      is
      begin
         World.Missile_Counts.Launched := @ + 1;
         World.Missiles.Append
           (Flock.Missiles.Missile_Type'
              (Id        => World.Missile_Counts.Launched,
               Team      => Boid.Team,
               Owner     => Boid.Id,
               Target    => Boid.Target,
               Position  => Position,
               Direction => Direction,
               Speed     =>
                 Real'Max (0.0, Dot (Boid.Velocity, Direction))
                 + Flock.Missiles.Throw_Speed,
               Flown     => 0.0,
               Swing     => Swing,
               In_Wave   => In_Wave));
      end Launch_Missile;

      ----------------
      -- Launch_Pod --
      ----------------

      procedure Launch_Pod (Boid : in out Flock.Boids.Boid_Type) is
         use Real_Functions;
         Target : constant Flock.Boids.Boid_Type :=
                    World.Boids (World.Find (Boid.Target));
         Way    : constant Vector_3 :=
                    Normalise (Target.Position - Boid.Position);
         Up     : constant Vector_3 := Any_Perpendicular (Way);
         Right  : constant Vector_3 := Cross (Way, Up);
         Beside : constant := 0.8;
         --  Metres between the missiles in a pod
         Widest : constant := 1.5;
         --  How far out the missiles swing
         Turn   : constant := 0.38;
         --  How far the ring of the next pod is turned, as a share of the
         --  angle between two missiles, so that they do not follow each other
         Pod    : Flock.Ships.Pod_Index := 1;
      begin
         for I in Boid.Pods'Range loop
            if Boid.Pods (I) then
               Pod := I;
            end if;
         end loop;

         for I in 1 .. Flock.Missiles.Per_Pod loop
            declare
               Column : constant Real := Real ((I - 1) mod 5) - 2.0;
               Row    : constant Real := Real ((I - 1) / 5) - 0.5;
               From   : constant Vector_3 :=
                          Boid.Position
                          + Flock.Ships.From_Ship
                              (Boid.Attitude,
                               Flock.Ships.Pod_Place (Boid.Ship, Pod)
                               + (Column, Row, 0.0) * Beside);
               Angle  : constant Real :=
                          2.0 * Ada.Numerics.Pi
                          * (Real (I) + Turn * Real (Pod))
                          / Real (Flock.Missiles.Per_Pod);
               --  They go all around the target
            begin
               Launch_Missile
                 (Boid, From, Normalise (Target.Position - From),
                  In_Wave => True,
                  Swing   => (Up * Cos (Angle) + Right * Sin (Angle))
                             * Widest);
            end;
         end loop;
         Boid.Pods (Pod) := False;
         Boid.Pod_In := Pod_Interval;
      end Launch_Pod;

      ------------------
      -- Launch_Salvo --
      ------------------

      procedure Launch_Salvo (Boid : in out Flock.Boids.Boid_Type) is
         Target : constant Flock.Boids.Boid_Type :=
                    World.Boids (World.Find (Boid.Target));
         Face   : constant Flock.Ships.Ship_Face :=
                    Flock.Boids.Face_Shown (Boid, Target.Position);
         Out_Of : constant Vector_3 :=
                    Flock.Ships.From_Ship
                      (Boid.Attitude, Flock.Ships.Outward (Face));
         At_End : constant Boolean := Face in Flock.Ships.Ship_End_Face;
         Middle : constant Vector_3 :=
                    Boid.Position
                    + Out_Of * (Flock.Boids.Girth (Boid)
                                + (if At_End then Boid.Ship.Keel else 0.0));
         Along  : constant Vector_3 :=
                    (if At_End
                     then Flock.Ships.Right (Boid.Attitude)
                          * Flock.Boids.Girth (Boid)
                     else Boid.Attitude.Forward * Boid.Ship.Keel);
         --  From the middle to the last of the tubes
         Count  : constant Positive := Salvo_Size (Boid, Target);
      begin
         for I in 1 .. Count loop
            Launch_Missile
              (Boid,
               Middle + Along * (Real (2 * I - 1) / Real (Count) - 1.0),
               Out_Of,
               In_Wave => True);
         end loop;
         Boid.Missiles := @ - Count;
         Boid.Missile_In := Salvo_Interval;
      end Launch_Salvo;

      ---------------
      -- Plan_Wave --
      ---------------

      procedure Plan_Wave (Team : Team_Id) is
         Now     : Aim_Record := World.Aims (Team);
         Longest : Real := 0.0;
         Ready   : Natural := 0;
         Late    : Natural := 0;
      begin
         if World.Time < Now.Arrives_At then
            return;
         end if;

         for Boid of World.Boids loop
            if Boid.Team /= Team or else not Joins_Wave (Boid) then
               null;
            elsif Boid.Missile_In < Time_Step + 1.0E-9
              and then Is_Worth_It
                         (Boid, World.Boids (World.Find (Boid.Target)),
                          From_Pods => False)
            then
               Ready := @ + 1;
               Longest := Real'Max (@, Flight_Time (Boid));
            else
               Late := @ + 1;
            end if;
         end loop;

         if Ready = 0 then
            Now.Ready_At := Real'Last;
         else
            Now.Ready_At := Real'Min (@, World.Time);
            if Late = 0 or else World.Time - Now.Ready_At >= Wave_Patience
            then
               Now.Arrives_At := World.Time + Longest;
               Now.Ready_At := Real'Last;
            end if;
         end if;
         World.Aims (Team) := Now;
      end Plan_Wave;

   begin
      for Team in World.Fighters.Iterate loop
         if World.Fighters (Team).Concentrates then
            Plan_Wave (Fighter_Maps.Key (Team));
         end if;
      end loop;

      for Boid of World.Boids loop
         Boid.Missile_In := Real'Max (0.0, @ - Time_Step);
         Boid.Pod_In := Real'Max (0.0, @ - Time_Step);
         if (for some Pod of Boid.Pods => Pod)
           and then Boid.Pod_In < 1.0E-9
           and then World.Is_Fighter (Boid.Team)
           and then not Boid.Retreating
           and then World.Find (Boid.Target) > 0
           and then Is_Worth_It
                      (Boid, World.Boids (World.Find (Boid.Target)),
                       From_Pods => True)
         then
            Launch_Pod (Boid);
         end if;
         if Boid.Missiles > 0
           and then Boid.Missile_In < 1.0E-9
           and then World.Is_Fighter (Boid.Team)
           and then Boid.Flight in Flock.Boids.Ship_Flight
           and then not Boid.Retreating
           and then World.Find (Boid.Target) > 0
           and then Is_Worth_It
                      (Boid, World.Boids (World.Find (Boid.Target)),
                       From_Pods => False)
           and then (not Joins_Wave (Boid)
                     or else (World.Time < World.Aims (Boid.Team).Arrives_At
                              and then World.Time + Flight_Time (Boid)
                                       + 1.0E-9
                                       >= World.Aims (Boid.Team).Arrives_At))
         then
            if Flock.Ships.Launches_Salvos (Boid.Ship) then
               Launch_Salvo (Boid);
            else
               Launch_Missile
                 (Boid,
                  Position  =>
                    Boid.Position
                    - Boid.Attitude.Up * Flock.Boids.Girth (Boid),
                  Direction => Boid.Attitude.Forward,
                  In_Wave   => False);
               Boid.Missiles := @ - 1;
               Boid.Missile_In := Launch_Interval;
            end if;
         end if;
      end loop;
   end Launch;

   -----------
   -- Learn --
   -----------

   procedure Learn
     (World : in out World_Type'Class;
      Team  : Team_Id;
      Hit   : Boolean)
   is
      Now : Aim_Record :=
              (if World.Aims.Contains (Team) then World.Aims (Team)
               else (others => <>));
   begin
      Now.Hit_Share := @ + ((if Hit then 1.0 else 0.0) - @) / Memory;
      Now.Closing_In := @ or else Now.Hit_Share < Hopeless;
      World.Aims.Include (Team, Now);
   end Learn;

   ---------------
   -- Needs_ECM --
   ---------------

   function Needs_ECM
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is
      Threat : constant Natural := World.Incoming_Missile (Boid);
   begin
      return Threat > 0
        and then
          (not World.Can_Shoot_Down (Boid, Threat)
           or else Norm (World.Missiles (Threat).Position - Boid.Position)
                   <= Last_Resort);
   end Needs_ECM;

   ------------
   -- Remove --
   ------------

   procedure Remove
     (World : in out World_Type'Class;
      Index : Positive;
      Kind  : Blast_Kind;
      By    : Boid_Id'Base := 0)
   is
   begin
      if Kind = Puff then
         Learn (World, World.Missiles (Index).Team, Hit => False);
      end if;
      World.Blasts.Append
        (Blast_Type'
           (Kind       => Kind,
            Time       => World.Time,
            Position   => World.Missiles (Index).Position,
            Radius     => Flock.Missiles.Blast_Radius,
            Missile    => World.Missiles (Index).Id,
            Stopped_By => By,
            others     => <>));
      World.Missiles.Delete (Index);
   end Remove;

   -----------------
   -- Remove_Near --
   -----------------

   procedure Remove_Near
     (World    : in out World_Type'Class;
      Position : Vector_3;
      Radius   : Non_Negative_Real;
      Count    : in out Natural;
      Spare    : Team_Id'Base := 0)
   is
   begin
      for I in reverse 1 .. World.Missiles.Last_Index loop
         if Norm (World.Missiles (I).Position - Position) <= Radius
           and then not (World.Missiles (I).In_Wave
                         and then World.Missiles (I).Team = Spare)
         then
            Remove (World, I, Puff);
            Count := @ + 1;
         end if;
      end loop;
   end Remove_Near;

   ----------------
   -- Shoot_Down --
   ----------------

   procedure Shoot_Down
     (World : in out World_Type'Class;
      Index : Positive)
   is
   begin
      Remove (World, Index, Puff);
      World.Missile_Counts.Shot_Down := @ + 1;
   end Shoot_Down;

   ---------------
   -- Wear_Down --
   ---------------

   procedure Wear_Down
     (World : in out World_Type'Class;
      Boid  : in out Flock.Boids.Boid_Type;
      Sheet : Flock.Ships.Bands.Sheet_Face;
      Speed : Vector_3)
   is
      Inward : constant Vector_3 := -Flock.Ships.Outward (Sheet);
   begin
      if Sheet in Flock.Ships.Ship_Side
        and then World.Is_Fighter (Boid.Team)
        and then World.Builds.Contains (Boid.Id)
      then
         World.Builds (Boid.Id).Take_Damage
           ([Flock.Builds.Hit_Type'
               (Kind      => Flock.Builds.Blast,
                Damage    =>
                  Flock.Missiles.Damage
                    (Gap     => 0.0,
                     Closing =>
                       Dot (Speed - Boid.Velocity,
                            Flock.Ships.From_Ship (Boid.Attitude, Inward))),
                Direction => Inward,
                Origin    => Flock.Builds.On_Bands,
                others    => <>)]);
         Flock.Boids.Update_Ship (Boid, World.Builds (Boid.Id));
      end if;
   end Wear_Down;

end Flock.Worlds.Missile_Combat;
