with Ada.Numerics;

with Flock.Behaviours;
with Flock.Boids;
with Flock.Builds.Elite;
with Flock.Ships;
with Flock.Worlds;

package Flock.Scenarios is

   Asteroid_Radius : constant := 10_000.0;
   Asteroid_Mass   : constant := 1.0E16;
   Asteroid_Mu     : constant := Gravitational_Constant * Asteroid_Mass;
   Orbit_Radius    : constant := 15_000.0;

   Natural_Senses : constant Flock.Boids.Senses_Type :=
                      (Field_Of_View => 1.5 * Ada.Numerics.Pi,
                       Max_Teammates => 7);
   --  Roughly what starlings are thought to use. This suits flocks that have
   --  a goal. Without one, parts of a flock that lose sight of each other
   --  have nothing to bring them back together.

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic);
   --  Put each team in its own kind of ship, and move apart any that would
   --  overlap. The scenarios below have free boids to start with. Classic
   --  flight suits those without gravity.

   procedure Set_All_Ships
     (World      : in out Flock.Worlds.World_Type;
      Flight     : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Same_Ships : Boolean := False);
   --  The same, with a flight model for each team. Teams with Free flight do
   --  not get ships. If Same_Ships is True, all teams get the ship of team 1.

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Ship   : not null access
        function (Team : Team_Id) return Flock.Builds.Build_Interface'Class);
   --  The same, with a choice of ship for each team

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Ship   : not null access
        function (Team   : Team_Id;
                  Member : Positive)
                  return Flock.Builds.Build_Interface'Class);
   --  The same, with a choice for each ship of a team, as for
   --  Flock.Worlds.Set_Ships

   type Character_Type is
      record
         Gap        : Positive_Real     := 10.0;
         --  How close others may come before the boid moves away
         Separation : Non_Negative_Real := 4.0;
         Alignment  : Non_Negative_Real := 1.0;
         Cohesion   : Non_Negative_Real := 1.0;
         --  Weights of these behaviours
         Speed      : Positive_Real     := 8.0;
         --  When flying to a goal
         Look_Ahead : Positive_Real     := 4.0;
         Clearance  : Positive_Real     := 2.0;
         --  How long before it would hit another boid it steers around that,
         --  in seconds, and with how much room to spare
         Real_Size  : Boolean           := False;
         --  Whether the size of boids matters, as it does for ships. If so,
         --  Gap is between their surfaces and not their centres, and they
         --  steer around others that they would hit.
      end record;
   --  How a team flies

   Plain : constant Character_Type := (others => <>);

   function Ship_Character
     (Kind : Flock.Ships.Ship_Kind)
      return Character_Type;
   --  A character that suits a kind of ship:
   --  - Cobras fly in a loose, unhurried convoy.
   --  - Fers-de-Lance keep their distance.
   --  - Vipers fly fast in close formation.
   --  - Thargoids are the fastest, in a crowded swarm.
   --  - Thargons fly like Thargoids.
   --  - Light fighters fly like Vipers, and scouts and traders like Cobras.
   --    Traders are slower.
   --  - Capital ships are slower still, and keep far apart.

   function Team_Character (Team : Team_Id) return Character_Type
   is (Ship_Character (Flock.Builds.Elite.Team_Ship (Team).Performance.Kind));
   --  A character that suits the ship that Team flies unless it is given
   --  another

   function Circular_Orbit return Flock.Worlds.World_Type;
   --  A single boid in a circular orbit around an asteroid at the origin.
   --  The orbital speed is about 6.7 m/s, and the period about 3.9 hours.

   function Circular_Orbit_Period return Positive_Real;

   function Random_Flock
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  Boids in empty space, with random positions and velocities.
   --  The same arguments always give the same world.

   function Flocking_Behaviours
     (Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List;
   --  Separation, alignment and cohesion, tuned for Random_Flock

   function Cruising_Behaviours
     (Speed     : Positive_Real;
      Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours, while keeping to a cruising speed

   Tour_Waypoint_Count : constant := 4;

   function Grand_Tour
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  Teams that start together at the origin and fly laps of the same
   --  route, with a rock halfway along each leg. Each team starts with a
   --  different waypoint, as far as there are enough of them. Boids have
   --  Natural_Senses.

   function Tour_Behaviours
     (Prioritise : Boolean        := True;
      Character  : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours, following a route and avoiding obstacles.
   --  Avoiding obstacles comes first if Prioritise is True.

   function Wander
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  The world of Random_Flock, with a waypoint that moves to another random
   --  place whenever a team reaches it. Each team has its own waypoint, but
   --  they all move to the same places in the same order.

   Hunter_Team     : constant Team_Id := 4;
   Max_Prey_Teams  : constant := 3;

   function Hunt
     (Prey_Count   : Positive;
      Prey_Teams   : Positive;
      Hunter_Count : Natural;
      Seed         : Integer;
      Alarm        : Boolean := True)
      return Flock.Worlds.World_Type
   with Pre => Prey_Teams <= Max_Prey_Teams;
   --  Prey that fly laps of the same route as in Grand_Tour, each team
   --  starting at a different waypoint, and hunters that wait at the centre.
   --  Boids have Natural_Senses. Alarm spreads from one boid to the next if
   --  Alarm is True: otherwise, each has to see the danger for itself.

   function Prey_Behaviours
     (Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List;
   --  Tour_Behaviours, and fleeing from hunters

   function Hunter_Behaviours return Flock.Behaviours.Behaviour_List;
   --  Hunting alone, while avoiding obstacles and other boids

   function Battle
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   with Pre => Team_Count >= 2;
   --  Teams that start evenly spread on a circle, and head for its centre
   --  among a few rocks. Boids have Natural_Senses. To make the teams fight,
   --  put them in ships and call World.Set_Fighters for each.

   type Team_Sizes is array (Team_Id range <>) of Natural;

   function Battle
     (Sizes  : Team_Sizes;
      Seed   : Integer;
      Planet : Boolean := False)
      return Flock.Worlds.World_Type
   with Pre => Sizes'First = 1 and then Sizes'Last >= 2;
   --  The same, with a number of boids for each team. If Planet is True, the
   --  planet of Planet_Encounter takes the place of the rocks. The teams
   --  start around it, and head for a point high above one of its poles.

   Siege_Planet_Radius : constant := 400.0;
   Siege_Planet_Mu     : constant := 0.5 * Siege_Planet_Radius ** 2;
   Siege_Orbit_Radius  : constant := 550.0;
   --  A bigger planet than that of Planet_Encounter, with half the gravity at
   --  its surface. An orbit there takes nearly five minutes, at 12 m/s.

   type Team_Groups is array (Team_Id range <>) of Natural;

   function Siege
     (Sizes  : Team_Sizes;
      Groups : Team_Groups;
      Seed   : Integer)
      return Flock.Worlds.World_Type
   with Pre => Sizes'First = 1 and then Sizes'Last >= 2
     and then Groups'First = 1 and then Groups'Last = Sizes'Last;
   --  A battle around a big planet. Teams of group 0 start together in a low
   --  orbit. Those of other groups come from further away, and each group
   --  starts in its own place. Those in orbit fly laps around the planet. All
   --  others go to the same place on that orbit, so that everyone meets. Boids
   --  have Natural_Senses.

   Convoy_Team    : constant Team_Id := 1;
   Raider_Team    : constant Team_Id := 2;
   Escort_Team    : constant Team_Id := 3;

   Convoy_Speed   : constant := 8.0;
   Voyage         : constant := 1_500.0;
   --  How far the convoy has to go

   function Convoy
     (Sizes : Team_Sizes;
      Seed  : Integer)
      return Flock.Worlds.World_Type
   with Pre => Sizes'First = 1 and then Sizes'Last in 2 .. Escort_Team;
   --  Traders that have to reach a safe place at the other end of a Voyage,
   --  raiders that wait for them halfway among a few rocks, and possibly an
   --  escort that starts with the traders. Boids have Natural_Senses. Put
   --  the teams in ships, and call World.Set_Fighters for each with
   --  Convoy_Habits.

   function Convoy_Habits
     (Team   : Team_Id;
      Habits : Flock.Worlds.Fighter_Type := (others => <>);
      Fights : Boolean := False)
      return Flock.Worlds.Fighter_Type;
   --  Habits, changed to suit the role of Team in a convoy. Traders keep
   --  their course under attack, unless Fights is True. They never turn
   --  back.

   function Convoy_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Fights    : Boolean        := False)
      return Flock.Behaviours.Behaviour_List;
   --  For traders, which fly to their goal whatever happens. If Flocking is
   --  False, each flies on its own. If Fights is True, they first attack
   --  enemies that they see.

   Port_Height : constant := 25.0;
   Port_Speed  : constant := 8.0;

   function Delivery
     (Sizes : Team_Sizes;
      Seed  : Integer)
      return Flock.Worlds.World_Type
   with Pre => Sizes'First = 1;
   --  Each team starts at rest, high above the planet of Planet_Encounter,
   --  and has to reach a port nearly halfway round it. The port is low in the
   --  atmosphere, and boids can only stop there if they are no faster than
   --  Port_Speed. The teams start evenly spread around the planet, so
   --  they have the same trip and do not meet. Boids have Natural_Senses.
   --  Put the teams in ships with Newtonian flight, and call
   --  World.Set_Fighters for each with Delivery_Habits.

   function Delivery_Habits
     (Habits : Flock.Worlds.Fighter_Type := (others => <>))
      return Flock.Worlds.Fighter_Type
   is ((Habits with delta
          Side => 1, Keeps_Course => True, Retreat_At => 0.0));
   --  Habits, for teams that do not fight

   function Delivery_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True))
      return Flock.Behaviours.Behaviour_List;
   --  Flying around the planet to the port, while cancelling gravity. Pilots
   --  who save fuel do that in their own way.

   function Carried_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Planet    : Boolean        := False)
      return Flock.Behaviours.Behaviour_List;
   --  Fighter_Behaviours for the fighters of a carrier, which can land on it

   function Escort_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True)
      return Flock.Behaviours.Behaviour_List;
   --  Fighter_Behaviours, for a team that stays near the traders when it has
   --  no target

   function Fighter_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Planet    : Boolean        := False;
      Escorts   : Team_Id'Base   := 0)
      return Flock.Behaviours.Behaviour_List;
   --  Attacking, evading and retreating, while avoiding obstacles and other
   --  boids. Fighters without a target fly to their goal. If Flocking is
   --  False, each fights on its own: it does not align or group with its
   --  teammates. If Planet is True, they compensate for gravity, and look
   --  further ahead for obstacles. Large ships do not leave the team that
   --  they escort, if there is one, to attack.

   Rock_Radius : constant := 40.0;

   function Rock_Encounter
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  A flock that starts at -X, with a goal at +X, and a large rock at the
   --  origin directly in the way. Boids have Natural_Senses. Use
   --  Tour_Behaviours with this.

   Planet_Radius          : constant := 200.0;
   Planet_Surface_Gravity : constant := 1.0;
   Planet_Mu              : constant :=
                              Planet_Surface_Gravity * Planet_Radius ** 2;
   --  A miniature planet: small enough for a flock to fly around in a few
   --  minutes, but far denser than anything real so that gravity matters.

   function Planet_Encounter
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  A flock heading through moving rocks, straight at a planet with an
   --  atmosphere. The planet is at the origin; the flock starts at -X.

   function Planet_Behaviours
     (Avoid_Obstacles : Boolean;
      Prioritise      : Boolean        := True;
      Character       : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours and gravity compensation, and obstacle avoidance
   --  if Avoid_Obstacles is True. Avoiding obstacles comes first if
   --  Prioritise is True.

end Flock.Scenarios;
