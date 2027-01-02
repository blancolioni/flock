with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Flock.Boids;
with Flock.Builds;
with Flock.Computers;
with Flock.Gravity;
with Flock.Missiles;
with Flock.Neighbours;
with Flock.Obstacles;
with Flock.Routes;
with Flock.Ships;
with Flock.Vectors;

private with Ada.Containers.Indefinite_Holders;
private with Ada.Containers.Indefinite_Ordered_Maps;
private with Ada.Containers.Ordered_Maps;
private with Ada.Containers.Ordered_Sets;

package Flock.Worlds is

   type World_Type is tagged private;

   function Create
     (Gravity : Flock.Gravity.Gravity_Interface'Class)
      return World_Type;

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type)
   with Pre'Class => not World.Contains (Boid.Id);

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type;
      Build : Flock.Builds.Build_Interface'Class)
   with Pre'Class => not World.Contains (Boid.Id)
     and then Boid.Flight in Flock.Boids.Ship_Flight;
   --  Add a boid that has boarded a ship. Without a build, any damage would
   --  destroy it.

   procedure Add_Obstacle
     (World    : in out World_Type;
      Obstacle : Flock.Obstacles.Obstacle_Type);

   procedure Set_Senses
     (World  : in out World_Type;
      Senses : Flock.Boids.Senses_Type);
   --  Give every boid now in the world the same senses

   procedure Set_Ship
     (World  : in out World_Type;
      Team   : Team_Id;
      Build  : Flock.Builds.Build_Interface'Class;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic);
   --  Put every boid now in Team in a ship of its own, of this build. A large
   --  ship does not start out falling, because it takes too long to turn
   --  around and stop.

   procedure Set_Ships
     (World  : in out World_Type;
      Team   : Team_Id;
      Ship   : not null access
        function (Member : Positive) return Flock.Builds.Build_Interface'Class;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic);
   --  The same, with a build for each boid of Team. Member counts them from
   --  one, in the order of Boids. They can have different designs. Those
   --  with the same one make up a wing, which flies together.

   procedure Change_Ship
     (World : in out World_Type;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class)
   with Pre'Class => World.Has_Build (Id);
   --  Give one boid another ship than the rest of its team, such as one that
   --  is damaged. It should be of much the same size, as the boid stays where
   --  it is. With another design, it also goes to another wing.

   type Hunter_Type is
      record
         Reach     : Non_Negative_Real;
         --  A hunter catches prey when the gap between them is this small
         Rest_Time : Non_Negative_Real;
         --  Seconds that it rests after catching something
      end record;

   procedure Set_Hunters
     (World  : in out World_Type;
      Team   : Team_Id;
      Habits : Hunter_Type);
   --  Make Team hunt. All teams that do not hunt are prey.

   function Is_Hunter
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;

   function Has_Hunters (World : World_Type) return Boolean;

   type Missile_Use is (No_Missiles, Fire_Early, Save_For_Fleeing);
   --  Fighters can launch a missile when they have a target but cannot hit
   --  it with their laser, or keep them for enemies that retreat. They do
   --  not launch if a missile of their team already chases the target, or
   --  if a teammate is in the way or too close to it. They do not waste
   --  missiles on thargons.

   type Roll_Choice is (Never, From_Waves, With_Weak_Walls);
   --  When a pilot rolls to put a band between the ship and the enemy, where
   --  it is safe but cannot fire: just before a wave of missiles arrives,
   --  or for as long as both walls are weak. The first costs little fire and
   --  wins battles. Such a pilot also turns a side to each wave in time,
   --  because rolling is no help against missiles from ahead or behind. The
   --  second only helps a lone ship to survive.

   type Evade_Choice is (Never, When_Idle, Always);
   --  When the pilot of a small ship moves aside after a hit, unless it can
   --  fire back already. A ship with fixed guns cannot aim meanwhile, so
   --  When_Idle it only does this while it retreats or has no target. That
   --  wins battles. Those with nothing but turrets evade as with Always.

   type Fighter_Type is
      record
         Sight      : Positive_Real := 250.0;
         --  Fighters can choose a target within this distance
         Share      : Positive_Real := 1.0;
         --  A target that a teammate already attacks seems this many times
         --  as far away. Less than one makes teammates attack together, and
         --  more than one makes them spread out over different targets.
         Retreat_At : Non_Negative_Real := 0.25;
         Return_At  : Non_Negative_Real := 0.6;
         --  A ship with less than the first share of its energy retreats,
         --  until it has the second
         Hidden_By_Obstacles : Boolean := False;
         --  Whether it cannot see or shoot an enemy behind an obstacle. If
         --  not, it may waste shots on the obstacle.
         Launches            : Boolean := False;
         --  Whether ships that carry thargons launch them, one at a time,
         --  as soon as they have a target. Thargons never retreat. They go
         --  dead when the last mothership of their team is gone.
         Mothership_Cost     : Positive_Real := 1.0;
         --  A ship that carries thargons seems this many times as far away.
         --  Less than one makes fighters go for those ships first.
         Missiles            : Missile_Use := No_Missiles;
         ECM                 : Boolean := False;
         --  Whether ships that have ECM use it against missiles that chase
         --  them. It destroys all missiles near the ship, of any team, and
         --  costs energy. A pilot tries to shoot a missile down first.
         Side                : Natural := 0;
         --  Teams on the same side do not fight each other. Zero is a side
         --  of its own for each team.
         Keeps_Course        : Boolean := False;
         --  Whether pilots only fire at what comes in their way: they do
         --  not turn their ship to aim
         Protects            : Team_Id'Base := 0;
         Guard_Range         : Positive_Real := 150.0;
         --  Fighters that protect a team only attack enemies within this
         --  distance of one of its ships, and prefer those that are closest
         --  to one. When that team is gone, they attack anyone.
         Shows_Best_Side     : Boolean := False;
         --  Whether pilots with Newtonian flight roll to bring more turrets
         --  to bear on their target. If they do not have to point the ship
         --  to fire, and do not have to keep a course, they also turn its
         --  tougher end to the target. Ships with bands turn the better of
         --  their walls to it instead.
         Keeps_Line          : Boolean := False;
         --  Whether ships with bands form a line of battle, and all turn the
         --  same way when they show the enemy a side
         Splits              : Boolean := False;
         --  Whether they form two lines instead, which fly around the enemy
         --  to attack it from two sides. Only with Keeps_Line.
         Rolls_Away          : Roll_Choice := From_Waves;
         --  Only for pilots of ships with bands who show their best side
         Evades              : Evade_Choice := When_Idle;
         Pods                : Natural range 0 .. Flock.Ships.Max_Pods := 0;
         --  How many missile pods each ship with bands tows at first. It
         --  launches them one after another as soon as its target is in
         --  reach. Explosions destroy those that it still tows.
         Guards_Walls        : Boolean := True;
         --  Whether ships with bands roll one of them to an enemy whose lance
         --  can empty a wall, and back away from it. Those with a lance of
         --  their own have to come close to use it, and never do this. Only
         --  for pilots who show their best side.
         Concentrates        : Boolean := False;
         --  Whether the ships of a line of battle all attack one target, and
         --  time their waves so that they arrive together
         Closes_In           : Boolean := False;
         --  Whether ships whose design fights from far away with missiles
         --  come within reach of their guns when hardly any missiles of the
         --  team hit, and when they have none left. They do not go back.
         --  This settles more battles, but a team that does it alone loses
         --  more of them.
         Breaks_Off          : Boolean := False;
         --  Whether the team leaves the battle for good when it is losing, or
         --  when its ships fight from far away and have no missiles left. A
         --  ship that an enemy cannot see any more has escaped. One that its
         --  computer orders to retreat can also escape then.
         Saves_Fuel          : Boolean := False;
         --  Whether pilots with Newtonian flight know that their fuel can run
         --  out. With little of it, those who have a haven coast there as far
         --  as they can (see Flock.Worlds.Saving). Fighters go back to their
         --  carrier when they have just enough left for that, and not when
         --  their tanks are a fifth full.
      end record;

   procedure Set_Fighters
     (World  : in out World_Type;
      Team   : Team_Id;
      Habits : Fighter_Type := (others => <>));
   --  Arm the ships of Team. Teams of fighters are each other's enemies. All
   --  other boids are left alone. This is not meant for worlds with hunters:
   --  both use alarm.

   function Is_Fighter
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;

   function Keeps_Line
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Boid is part of a line of battle

   function Fights_At
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Non_Negative_Real;
   --  How far Boid stays from its target because its computer or its design
   --  says so. This is zero if neither does, or if its pilot has decided to
   --  close in.

   function Orders
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Orders_Type;
   --  What the computer of Boid wants, as far as it makes sense. They come
   --  before the habits of its team. A ship without a computer has none. The
   --  velocity is in the directions of the world.

   function Is_Steered
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether the computer of Boid says how fast to fly, and which way. The
   --  pilot still avoids collisions, and takes a fighter that its carrier
   --  calls back home.

   function Way_From_Rock
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3;
   --  Where a large ship has to push, starting about now, or it will hit an
   --  obstacle. Zero if it does not have to yet, and can still fight. Planets
   --  are left to the behaviours that keep a ship up.

   function May_Evade
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether it is the habit of its team that Boid evades fire now

   function Backs_Away
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Boid should get further from its target, because an enemy with
   --  a lance is too close

   function Is_Closing_In
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;
   --  Whether Team has given up on fighting from far away

   function Can_Break_Off (World : World_Type) return Boolean;
   --  Whether there is any team with this habit

   function Has_Broken_Off
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;
   --  Whether Team has decided to leave the battle

   function Broke_Off_At
     (World : World_Type;
      Team  : Team_Id)
      return Non_Negative_Real
   with Pre'Class => World.Has_Broken_Off (Team);

   function Is_Leaving
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Boid retreats and does not mean to come back

   function Is_Let_Go
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether nobody follows Boid, because it leaves with a band between
   --  itself and its enemies. They could follow it for ever, and not hurt it.

   function Has_Fighters (World : World_Type) return Boolean;

   function Are_Friends
     (World       : World_Type;
      Left, Right : Team_Id)
      return Boolean;
   --  Whether these are the same team, or fighters on the same side

   function Has_Enemies (World : World_Type) return Boolean;
   --  Whether ships of different teams are left to fight each other. Those
   --  that nobody flies do not count.

   type Alarm_Type is
      record
         Sight      : Non_Negative_Real       := 40.0;
         --  Prey are alarmed when they see a hunter within this distance
         Hearing    : Non_Negative_Real       := 50.0;
         Passed_On  : Flock.Boids.Alarm_Level := 0.9;
         --  Prey that do not see a hunter take over this share of the alarm
         --  of the teammates that they follow, within the distance Hearing.
         --  Zero stops alarm from spreading.
         Rise_Time  : Positive_Real           := 0.5;
         --  Seconds to become fully alarmed
         Duration   : Positive_Real           := 5.0;
         --  Alarm falls to about a third in this many seconds
         Calm_Below : Flock.Boids.Alarm_Level := 0.1;
         --  Alarm that falls below this is over. Fleeing comes before goals,
         --  so a trace of alarm would be enough to keep prey away from them.
      end record;

   procedure Set_Alarm
     (World : in out World_Type;
      Alarm : Alarm_Type);

   procedure Move_Apart
     (World : in out World_Type;
      Gap   : Non_Negative_Real);
   --  Move boids that are closer together than Gap, measured between their
   --  surfaces, until none are. For use before a run.

   procedure Set_Route
     (World : in out World_Type;
      Team  : Team_Id;
      Route : Flock.Routes.Route_Type;
      First : Positive := 1)
   with Pre'Class => First <= Route.Waypoints.Last_Index;
   --  Send Team along Route, starting with waypoint number First. The team
   --  moves on to the next waypoint when its centre reaches the present one.

   procedure Set_Haven
     (World : in out World_Type;
      Team  : Team_Id)
   with Pre'Class => World.Has_Goal (Team);
   --  Make the goal of Team a safe place: each of its boids that gets there
   --  has arrived, and leaves the world

   function Is_Haven
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;
   --  Whether the goal of Team is a safe place

   function Has_Haven (World : World_Type) return Boolean;
   --  Whether any team has a safe place to go to

   function Is_Undecided (World : World_Type) return Boolean;
   --  Whether fighters still have something to fight for. If a team has a
   --  haven, that is as long as it has boids that can get there or that are
   --  in danger. Otherwise, it is as long as there are enemies.

   function Has_Goal
     (World : World_Type;
      Team  : Team_Id)
      return Boolean;

   function Goal
     (World : World_Type;
      Team  : Team_Id)
      return Flock.Routes.Waypoint_Type
   with Pre'Class => World.Has_Goal (Team);
   --  The waypoint that Team is heading for

   function Reached_Count
     (World : World_Type;
      Team  : Team_Id)
      return Natural
   with Pre'Class => World.Has_Goal (Team);
   --  Number of waypoints that Team has reached so far

   function Last_Team (World : World_Type) return Team_Id'Base;
   --  The highest team that has a route, or zero if there are none

   function Contains
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean;

   function Boid_Count (World : World_Type) return Natural;

   function Find
     (World : World_Type;
      Id    : Boid_Id'Base)
      return Natural;
   --  The index of a boid in Boids, or zero if it is not in the world

   function Boid
     (World : World_Type;
      Index : Positive)
      return Flock.Boids.Boid_Type
   with Pre'Class => Index <= World.Boid_Count;

   function Boids
     (World : World_Type)
      return Flock.Boids.Boid_Vectors.Vector;

   function Largest_Radius (World : World_Type) return Non_Negative_Real;
   --  At least the radius of every boid in the world

   procedure For_Each_Neighbour
     (World   : World_Type;
      Boid    : Flock.Boids.Boid_Type;
      Radius  : Non_Negative_Real;
      Process : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real));
   --  Call Process for every other boid within Radius of Boid.
   --  Offset is the vector from Boid to Neighbour, and Distance its norm.

   procedure For_Each_Teammate
     (World     : World_Type;
      Boid      : Flock.Boids.Boid_Type;
      Radius    : Non_Negative_Real;
      Process   : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real);
      Same_Wing : Boolean := False);
   --  The same, but only for the teammates that Boid can see and pays
   --  attention to, according to its senses. If Same_Wing is True, it does
   --  not pay attention to ships of other wings.

   function Obstacles
     (World : World_Type)
      return Flock.Obstacles.Obstacle_Vectors.Vector;

   function Gravity_At
     (World    : World_Type;
      Position : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3;

   function Lost_Count (World : World_Type) return Natural;
   --  Number of boids that have hit an obstacle. These boids are removed
   --  from the world.

   package Boid_Id_Vectors is
     new Ada.Containers.Vectors (Positive, Boid_Id);

   function Caught (World : World_Type) return Boid_Id_Vectors.Vector;
   --  The prey that hunters have caught so far, in order. These boids are
   --  removed from the world too, but are not counted as lost.

   function Destroyed (World : World_Type) return Boid_Id_Vectors.Vector;
   --  The ships that fighters have destroyed so far, in order. These are
   --  removed as well, and not counted as lost.

   function Arrived (World : World_Type) return Boid_Id_Vectors.Vector;
   --  The boids that have reached their haven so far, in order. These are
   --  removed as well, and not counted as lost.

   type Arrival_Type is
      record
         Boid : Boid_Id;
         Team : Team_Id;
         Time : Non_Negative_Real;
         Fuel : Flock.Ships.Condition_Type;
         --  How full its tanks still were
      end record;

   package Arrival_Vectors is
     new Ada.Containers.Vectors (Positive, Arrival_Type);

   function Arrivals (World : World_Type) return Arrival_Vectors.Vector;
   --  More about the boids in Arrived, without fighters that were aboard
   --  others

   function Escaped (World : World_Type) return Boid_Id_Vectors.Vector;
   --  The ships that have got away from a battle so far, in order. These are
   --  removed as well, and not counted as lost.

   function Launched_Count (World : World_Type) return Natural;
   --  Number of thargons that have joined the world. They get new ids, higher
   --  than any before.

   function Sortie_Count (World : World_Type) return Natural;
   function Landing_Count (World : World_Type) return Natural;
   --  Number of times that a fighter has left a carrier, and has come back

   function Has_Carriers (World : World_Type) return Boolean;
   --  Whether there are or were any ships with fighters

   function Aboard (World : World_Type) return Boid_Id_Vectors.Vector;
   --  The fighters that are back in a hangar. They are not in the world until
   --  they leave again. Those that have not been out yet have no id.

   function Missile_Count (World : World_Type) return Natural;
   --  Missiles in flight

   function Missile
     (World : World_Type;
      Index : Positive)
      return Flock.Missiles.Missile_Type
   with Pre'Class => Index <= World.Missile_Count;

   function Incoming_Missile
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Natural;
   --  The index of the nearest missile that chases Boid and that it has
   --  noticed, or zero if there is none

   function Has_Build
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean;
   --  Whether this boid is in the world and has a ship

   function Build
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Build_Interface'Class
   with Pre'Class => World.Has_Build (Id);
   --  Its ship. This is for output: behaviours should not look.

   function Part_Conditions
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Condition_Array;
   --  How well each part of the ship of this boid is, or nothing if it is not
   --  made from parts

   function Fuel_Share
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Ships.Condition_Type;
   --  How full the tanks of this boid's ship are, or one if it has no ship
   --  or does not need fuel

   function Shield_Conditions
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Condition_Array;
   --  How full the front and back shields of this boid are, or nothing if it
   --  has none

   function Can_Shoot_Down
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type;
      Index : Positive)
      return Boolean
   with Pre'Class => Index <= World.Missile_Count;
   --  Whether Boid can point its laser at a missile in time

   type Computer_Failure is
      record
         Boid    : Boid_Id;
         Time    : Non_Negative_Real;
         Message : Ada.Strings.Unbounded.Unbounded_String;
      end record;
   --  A program that stopped, because of a mistake or damage. After a while
   --  it starts again.

   package Computer_Failure_Vectors is
     new Ada.Containers.Vectors (Positive, Computer_Failure);

   function Computer_Failures
     (World : World_Type)
      return Computer_Failure_Vectors.Vector;
   --  All of them so far, in order

   type Computer_State is (Runs, Stopped, Broken);
   --  It stops when its program fails, or without power

   type Computer_State_Array is array (Positive range <>) of Computer_State;

   function Computer_States
     (World : World_Type;
      Id    : Boid_Id)
      return Computer_State_Array;
   --  Those of the computers of this ship, or nothing if it never had any

   type Missile_Counts_Type is
      record
         Launched, Hit, Stopped, Shot_Down, Jammed, Blocked, Gave_Up :
           Natural := 0;
      end record;
   --  What became of the missiles so far. Those that hit exploded next to a
   --  ship, and those that were stopped on one of its bands or walls. Blocked
   --  ones hit an obstacle. Those that gave up flew too far, or lost their
   --  target. The rest is still in flight.

   function Missile_Counts (World : World_Type) return Missile_Counts_Type;

   type Blast_Kind is (Explosion, Puff, Pulse, Pod_Lost, Part_Exploded);
   --  A missile that explodes next to a ship or on its bands, one that is
   --  destroyed without hurting anyone, ECM, a missile pod that is
   --  destroyed while a ship tows it, and a part of a ship whose explodium
   --  explodes

   type Blast_Type is
      record
         Kind       : Blast_Kind;
         Time       : Non_Negative_Real;
         Position   : Flock.Vectors.Vector_3;
         Radius     : Positive_Real;
         Missile    : Natural := 0;
         --  Which one it was, or zero for ECM
         Stopped_By : Boid_Id'Base := 0;
         --  The ship whose band or wall the missile exploded on, if any
         Towed_By   : Boid_Id'Base := 0;
         Pod        : Natural := 0;
         --  For a pod, the ship that towed it and which one it was
         Aboard     : Boid_Id'Base := 0;
         Part       : Natural := 0;
         --  For a part, its ship and which one it was
      end record;

   package Blast_Vectors is
     new Ada.Containers.Vectors (Positive, Blast_Type);

   function Pods_Lost (World : World_Type) return Natural;
   --  Missile pods that were destroyed before their ship could launch what
   --  is in them

   function Blasts (World : World_Type) return Blast_Vectors.Vector;
   --  All of them so far, in order

   function Contact_Count (World : World_Type) return Natural;
   --  Number of times that two boids have touched. A pair that stays in
   --  contact is counted once. Contact does not affect the boids.

   function Step_Count (World : World_Type) return Natural;

   function Time (World : World_Type) return Non_Negative_Real;
   --  Simulated seconds since the world was created

   procedure Step
     (World     : in out World_Type;
      Forces    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   with Pre'Class => Forces'First = 1
     and then Forces'Last = World.Boid_Count;
   --  Advance the world: move the boids, then the obstacles, then look for
   --  collisions and catches, then see which boids have arrived at their
   --  haven, then let fighters fire, then see which teams
   --  have reached their goals and which boids are alarmed. Obstacles move
   --  at constant velocity. Forces has the thrust wanted by each boid, in the
   --  same order as Boids. Gravity and air do not affect boids with Classic
   --  flight.

private

   package Gravity_Holders is
     new Ada.Containers.Indefinite_Holders
       (Flock.Gravity.Gravity_Interface'Class, Flock.Gravity."=");

   type Boid_Pair is
      record
         First, Second : Boid_Id;
      end record;

   function "<" (Left, Right : Boid_Pair) return Boolean
   is (Left.First < Right.First
       or else (Left.First = Right.First
                and then Left.Second < Right.Second));

   package Boid_Pair_Sets is
     new Ada.Containers.Ordered_Sets (Boid_Pair);

   type Journey_Type is
      record
         Route    : Flock.Routes.Route_Type;
         Current  : Positive := 1;
         Reached  : Natural  := 0;
         Finished : Boolean  := False;
      end record;

   package Journey_Maps is
     new Ada.Containers.Ordered_Maps (Team_Id, Journey_Type);

   package Hunter_Maps is
     new Ada.Containers.Ordered_Maps (Team_Id, Hunter_Type);

   package Fighter_Maps is
     new Ada.Containers.Ordered_Maps (Team_Id, Fighter_Type);

   type Aim_Record is
      record
         Hit_Share  : Real    := 1.0;
         --  Of the last missiles of a team, roughly how many hit. Teams
         --  start out with high hopes.
         Closing_In : Boolean := False;
         Focus      : Boid_Id'Base := 0;
         --  What the ships of a line that concentrates its fire attack
         Ready_At   : Real    := Real'Last;
         --  Since when one of them has a wave ready for the next time
         Arrives_At : Real    := 0.0;
         --  When their waves meet the target
         Ships      : Natural := 0;
         --  How many it had at first, for teams that can break off
         Broken_Off : Boolean := False;
         Broke_Off  : Non_Negative_Real := 0.0;
         --  When it did
      end record;

   package Order_Maps is
     new Ada.Containers.Ordered_Maps
       (Boid_Id, Flock.Computers.Orders_Type,
        "=" => Flock.Computers."=");

   package Letter_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Letter_Type, Flock.Computers."=");

   package Message_Maps is
     new Ada.Containers.Ordered_Maps
       (Boid_Id, Letter_Vectors.Vector, "=" => Letter_Vectors."=");

   package Aim_Maps is
     new Ada.Containers.Ordered_Maps (Team_Id, Aim_Record);

   package Build_Maps is
     new Ada.Containers.Indefinite_Ordered_Maps
       (Boid_Id, Flock.Builds.Build_Interface'Class,
        "=" => Flock.Builds."=");

   type Computer_Record is
      record
         Computer : Flock.Computers.Computer_Type;
         Works    : Boolean := False;
         --  Whether it did in the last step
         Orders   : Flock.Computers.Orders_Type;
         --  Its own. Those of the ship are in the order book. They stand
         --  when the program stops.
         Health   : Non_Negative_Real := 1.0;
         --  In the last step
         Stopped_At : Non_Negative_Real := 0.0;
         --  When the program failed, if it did
      end record;

   package Computer_Vectors is
     new Ada.Containers.Vectors (Positive, Computer_Record);

   type Rack_Type is
      record
         List   : Computer_Vectors.Vector;
         Shared : Flock.Computers.Shared_Memory_Type;
      end record;
   --  The computers of a ship, in the order of the design

   package Rack_Maps is
     new Ada.Containers.Ordered_Maps (Boid_Id, Rack_Type);

   type Berth_Type is
      record
         Id       : Boid_Id'Base := 0;
         --  Zero for a fighter that has not been out yet
         Ready_At : Real         := 0.0;
         --  When it can leave
      end record;

   package Berth_Vectors is
     new Ada.Containers.Vectors (Positive, Berth_Type);

   package Deck_Maps is
     new Ada.Containers.Ordered_Maps
       (Boid_Id, Berth_Vectors.Vector, "=" => Berth_Vectors."=");

   package Team_Sets is new Ada.Containers.Ordered_Sets (Team_Id);

   type World_Type is tagged
      record
         Gravity    : Gravity_Holders.Holder;
         Boids      : Flock.Boids.Boid_Vectors.Vector;
         Index      : Flock.Neighbours.Neighbour_Index;
         --  Of where they are. Clear it when that changes.
         Builds     : Build_Maps.Map;
         --  Of the ships of these boids. Behaviours cannot see them.
         Computers  : Rack_Maps.Map;
         --  Of the ships that have any. They are not in the builds, which are
         --  copied all the time.
         Computer_Failures : Computer_Failure_Vectors.Vector;
         Order_Book : Order_Maps.Map;
         --  Those of ships with a computer that works
         Messages   : Message_Maps.Map;
         --  What each of these ships said at the end of the last step, if
         --  anything, with no more than one letter for each channel
         Decks      : Deck_Maps.Map;
         --  The fighters that are aboard each carrier
         Sorties    : Natural           := 0;
         Landings   : Natural           := 0;
         Obstacles  : Flock.Obstacles.Obstacle_Vectors.Vector;
         Journeys   : Journey_Maps.Map;
         Hunters    : Hunter_Maps.Map;
         Fighters   : Fighter_Maps.Map;
         Has_Sides  : Boolean := False;
         --  Whether any of them has a Side other than zero
         Destroyed  : Boid_Id_Vectors.Vector;
         Havens     : Team_Sets.Set;
         --  Teams whose goal is one
         Arrived    : Boid_Id_Vectors.Vector;
         Arrivals   : Arrival_Vectors.Vector;
         Escaped    : Boid_Id_Vectors.Vector;
         Missiles   : Flock.Missiles.Missile_Vectors.Vector;
         Blasts     : Blast_Vectors.Vector;
         Missile_Counts : Missile_Counts_Type;
         Pods_Lost      : Natural := 0;
         Aims       : Aim_Maps.Map;
         --  How well the missiles of each team do, once some are gone
         Alarm      : Alarm_Type;
         Caught     : Boid_Id_Vectors.Vector;
         Touching   : Boid_Pair_Sets.Set;
         Largest    : Non_Negative_Real := 0.0;
         Lost       : Natural           := 0;
         Launched   : Natural           := 0;
         Highest_Id : Boid_Id'Base      := 0;
         Contacts   : Natural           := 0;
         Step_Count : Natural           := 0;
         Time       : Non_Negative_Real := 0.0;
      end record;

   procedure Refresh_Index (World : in out World_Type'Class);
   --  Build the index if it is out of date. Searches are slow without it.

   procedure Remove_Boid
     (World : in out World_Type'Class;
      Index : Positive);
   --  Remove a boid and its ship. Fighters aboard share its fate: they have
   --  arrived or escaped if it has, and are destroyed otherwise.

   procedure Fill_Decks
     (World : in out World_Type'Class;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class);
   --  Put fighters in the hangars of this ship, if it has any

   procedure Fit_Computers
     (World : in out World_Type'Class;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class);
   --  Start the computers of this ship, if it has any

   procedure Note_Failure
     (World    : in out World_Type'Class;
      Id       : Boid_Id;
      Computer : Flock.Computers.Computer_Type);
   --  Remember it if this computer of this ship has failed

   function Computer_Failures
     (World : World_Type)
      return Computer_Failure_Vectors.Vector
   is (World.Computer_Failures);

   function Has_Build
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean
   is (World.Builds.Contains (Id));

   function Build
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Build_Interface'Class
   is (World.Builds.Element (Id));

   function Part_Conditions
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Condition_Array
   is (if World.Builds.Contains (Id)
       then World.Builds (Id).Part_Conditions else []);

   function Keeps_Line
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Ship.Has_Bands
       and then not Boid.Retreating
       and then World.Is_Fighter (Boid.Team)
       and then World.Fighters (Boid.Team).Keeps_Line);

   function Is_Closing_In
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Is_Fighter (Team)
       and then World.Fighters (Team).Closes_In
       and then World.Aims.Contains (Team)
       and then World.Aims (Team).Closing_In);

   function Orders
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Orders_Type
   is (if World.Order_Book.Contains (Boid.Id)
       then World.Order_Book (Boid.Id)
       else (others => <>));

   function May_Evade
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (not World.Is_Fighter (Boid.Team)
       or else
         (case World.Fighters (Boid.Team).Evades is
             when Never     => False,
             when When_Idle =>
               not Flock.Ships.Must_Aim (Boid.Ship)
               or else Boid.Retreating
               or else World.Find (Boid.Target) = 0,
             when Always    => True));

   function Is_Steered
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (not Boid.Returning and then World.Orders (Boid).Steer_In > 0.0);

   function Pilot_Fights_At
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Non_Negative_Real
   is (if World.Is_Fighter (Boid.Team)
         and then World.Fighters (Boid.Team).Closes_In
         and then (Boid.Missiles = 0
                   or else World.Is_Closing_In (Boid.Team))
       then 0.0 else Boid.Ship.Fights_At);
   --  The same as Fights_At, but without orders

   function Fights_At
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Non_Negative_Real
   is (if World.Orders (Boid).Distance > 0.0
       then World.Orders (Boid).Distance
       else Pilot_Fights_At (World, Boid));

   function Fuel_Share
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Ships.Condition_Type
   is (if World.Builds.Contains (Id)
       then World.Builds (Id).Fuel_Share else 1.0);

   function Shield_Conditions
     (World : World_Type;
      Id    : Boid_Id)
      return Flock.Builds.Condition_Array
   is (if World.Builds.Contains (Id)
       then World.Builds (Id).Shield_Conditions else []);

   function Contains
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean
   is (for some Boid of World.Boids => Boid.Id = Id);

   function Has_Goal
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Journeys.Contains (Team));

   function Goal
     (World : World_Type;
      Team  : Team_Id)
      return Flock.Routes.Waypoint_Type
   is (World.Journeys (Team).Route.Waypoints
         (World.Journeys (Team).Current));

   function Reached_Count
     (World : World_Type;
      Team  : Team_Id)
      return Natural
   is (World.Journeys (Team).Reached);

   function Last_Team (World : World_Type) return Team_Id'Base
   is (if World.Journeys.Is_Empty then 0 else World.Journeys.Last_Key);

   function Boid_Count (World : World_Type) return Natural
   is (World.Boids.Last_Index);

   function Boids
     (World : World_Type)
      return Flock.Boids.Boid_Vectors.Vector
   is (World.Boids);

   function Largest_Radius (World : World_Type) return Non_Negative_Real
   is (World.Largest);

   function Obstacles
     (World : World_Type)
      return Flock.Obstacles.Obstacle_Vectors.Vector
   is (World.Obstacles);

   function Gravity_At
     (World    : World_Type;
      Position : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is (World.Gravity.Constant_Reference.Acceleration
         (Position, World.Obstacles));

   function Has_Hunters (World : World_Type) return Boolean
   is (not World.Hunters.Is_Empty);

   function Is_Hunter
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Hunters.Contains (Team));

   function Are_Friends
     (World       : World_Type;
      Left, Right : Team_Id)
      return Boolean
   is (Left = Right
       or else (World.Has_Sides
                and then World.Fighters.Contains (Left)
                and then World.Fighters.Contains (Right)
                and then World.Fighters (Left).Side > 0
                and then World.Fighters (Left).Side
                         = World.Fighters (Right).Side));

   function Arrived (World : World_Type) return Boid_Id_Vectors.Vector
   is (World.Arrived);

   function Arrivals (World : World_Type) return Arrival_Vectors.Vector
   is (World.Arrivals);

   function Escaped (World : World_Type) return Boid_Id_Vectors.Vector
   is (World.Escaped);

   function Can_Break_Off (World : World_Type) return Boolean
   is (for some Habits of World.Fighters => Habits.Breaks_Off);

   function Has_Broken_Off
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Aims.Contains (Team) and then World.Aims (Team).Broken_Off);

   function Broke_Off_At
     (World : World_Type;
      Team  : Team_Id)
      return Non_Negative_Real
   is (World.Aims (Team).Broke_Off);

   function Is_Leaving
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Retreating
       and then World.Is_Fighter (Boid.Team)
       and then World.Fighters (Boid.Team).Breaks_Off
       and then not Boid.Returning
       and then
         (case World.Orders (Boid).Retreat is
             when Flock.Computers.Yes           => True,
             when Flock.Computers.No            => False,
             when Flock.Computers.Pilot_Decides =>
               World.Has_Broken_Off (Boid.Team)));

   function Is_Let_Go
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Ship.Has_Bands and then World.Is_Leaving (Boid));

   function Is_Haven
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Havens.Contains (Team));

   function Has_Haven (World : World_Type) return Boolean
   is (not World.Havens.Is_Empty);

   function Can_Arrive
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean;
   --  Whether Boid, which has a haven, still has a working engine or drifts
   --  there by itself

   function Is_Undecided (World : World_Type) return Boolean
   is (if World.Has_Haven
       then (for some Boid of World.Boids =>
               World.Havens.Contains (Boid.Team)
               and then (World.Has_Enemies or else Can_Arrive (World, Boid)))
       else World.Has_Enemies);

   function Has_Enemies (World : World_Type) return Boolean
   is (for some Boid of World.Boids =>
         World.Is_Fighter (Boid.Team)
         and then not Boid.Inert
         and then (for some Other of World.Boids =>
                     not World.Are_Friends (Other.Team, Boid.Team)
                     and then World.Is_Fighter (Other.Team)
                     and then not Other.Inert));

   function Has_Fighters (World : World_Type) return Boolean
   is (not World.Fighters.Is_Empty);

   function Is_Fighter
     (World : World_Type;
      Team  : Team_Id)
      return Boolean
   is (World.Fighters.Contains (Team));

   function Boid
     (World : World_Type;
      Index : Positive)
      return Flock.Boids.Boid_Type
   is (World.Boids (Index));

   function Destroyed (World : World_Type) return Boid_Id_Vectors.Vector
   is (World.Destroyed);

   function Lost_Count (World : World_Type) return Natural
   is (World.Lost);

   function Caught (World : World_Type) return Boid_Id_Vectors.Vector
   is (World.Caught);

   function Missile_Count (World : World_Type) return Natural
   is (World.Missiles.Last_Index);

   function Missile
     (World : World_Type;
      Index : Positive)
      return Flock.Missiles.Missile_Type
   is (World.Missiles (Index));

   function Missile_Counts (World : World_Type) return Missile_Counts_Type
   is (World.Missile_Counts);

   function Pods_Lost (World : World_Type) return Natural
   is (World.Pods_Lost);

   function Blasts (World : World_Type) return Blast_Vectors.Vector
   is (World.Blasts);

   function Miss_Distance
     (Offset, Direction : Flock.Vectors.Vector_3)
      return Non_Negative_Real
   is (Flock.Vectors.Norm
         (Flock.Vectors."-"
            (Offset,
             Flock.Vectors."*"
               (Direction, Flock.Vectors.Dot (Offset, Direction)))));
   --  How far a line in Direction, a unit vector, passes from Offset

   function Launched_Count (World : World_Type) return Natural
   is (World.Launched);

   function Sortie_Count (World : World_Type) return Natural
   is (World.Sorties);

   function Landing_Count (World : World_Type) return Natural
   is (World.Landings);

   function Has_Carriers (World : World_Type) return Boolean
   is (World.Sorties > 0 or else not World.Decks.Is_Empty);

   function Contact_Count (World : World_Type) return Natural
   is (World.Contacts);

   function Step_Count (World : World_Type) return Natural
   is (World.Step_Count);

   function Time (World : World_Type) return Non_Negative_Real
   is (World.Time);

end Flock.Worlds;
