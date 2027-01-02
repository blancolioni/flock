with Ada.Numerics.Float_Random;
with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Behaviours.Alignment;
with Flock.Behaviours.Attacking;
with Flock.Behaviours.Avoidance;
with Flock.Behaviours.Cohesion;
with Flock.Behaviours.Cruising;
with Flock.Behaviours.Dodging;
with Flock.Behaviours.Escorting;
with Flock.Behaviours.Evading;
with Flock.Behaviours.Fleeing;
with Flock.Behaviours.Goals;
with Flock.Behaviours.Gravity_Compensation;
with Flock.Behaviours.Holding_Height;
with Flock.Behaviours.Hunting;
with Flock.Behaviours.In_Line;
with Flock.Behaviours.Landing;
with Flock.Behaviours.Passing;
with Flock.Behaviours.Saving_Fuel;
with Flock.Behaviours.Separation;
with Flock.Behaviours.Steering;
with Flock.Gravity;
with Flock.Obstacles;
with Flock.Routes;
with Flock.Vectors;

package body Flock.Scenarios is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Orbit_Speed : constant Positive_Real :=
                   Real_Functions.Sqrt (Asteroid_Mu / Orbit_Radius);

   function Random_In_Sphere
     (Generator : Ada.Numerics.Float_Random.Generator;
      Radius    : Positive_Real)
      return Flock.Vectors.Vector_3;

   procedure Add_Random_Boids
     (World      : in out Flock.Worlds.World_Type;
      Generator  : Ada.Numerics.Float_Random.Generator;
      Boid_Count : Positive;
      Team_Count : Positive;
      Centre     : Flock.Vectors.Vector_3;
      Velocity   : Flock.Vectors.Vector_3;
      Max_Speed  : Positive_Real;
      First_Id   : Boid_Id := 1;
      First_Team : Team_Id := 1;
      Drag_Area  : Non_Negative_Real := 0.01);
   --  Add boids within 50 m of Centre. Each has a random velocity of up to
   --  Max_Speed added to Velocity. They are numbered from First_Id, and
   --  divided over Team_Count teams from First_Team.

   Flat_Out : constant Flock.Behaviours.Pace_Type :=
                (Share => 1.0, Free => 14.0);
   --  For boids that flee

   Miniature_Planet : constant Flock.Obstacles.Obstacle_Type :=
                        (Id         => 1,
                         Radius     => Planet_Radius,
                         Mu         => Planet_Mu,
                         Atmosphere =>
                           (Surface_Density => 1.2,
                            Scale_Height    => 15.0,
                            Height          => 60.0),
                         others     => <>);

   Tour_Corners : constant Flock.Vectors.Vector_Array :=
                    [(200.0, 0.0, 50.0),
                     (0.0, 200.0, -50.0),
                     (-200.0, 0.0, 50.0),
                     (0.0, -200.0, -50.0)];

   function Tour_Route return Flock.Routes.Route_Type;
   --  Laps of Tour_Corners

   procedure Add_Tour_Rocks (World : in out Flock.Worlds.World_Type);
   --  Add a rock halfway along each leg

   procedure Append_Saving (List : in out Flock.Behaviours.Behaviour_List);
   --  Let boids fly to their haven with little fuel. This does nothing for
   --  those that have not planned to.

   procedure Board_All
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Board  : not null access
        procedure (Team : Team_Id; Flight : Flock.Boids.Ship_Flight));
   --  Call Board for each team that gets ships, and move apart those that
   --  would overlap

   ----------------------
   -- Add_Random_Boids --
   ----------------------

   procedure Add_Random_Boids
     (World      : in out Flock.Worlds.World_Type;
      Generator  : Ada.Numerics.Float_Random.Generator;
      Boid_Count : Positive;
      Team_Count : Positive;
      Centre     : Flock.Vectors.Vector_3;
      Velocity   : Flock.Vectors.Vector_3;
      Max_Speed  : Positive_Real;
      First_Id   : Boid_Id := 1;
      First_Team : Team_Id := 1;
      Drag_Area  : Non_Negative_Real := 0.01)
   is
      use Flock.Vectors;
      Start_Radius : constant := 50.0;
   begin
      for I in 1 .. Boid_Count loop
         declare
            Offset : constant Vector_3 :=
                       Random_In_Sphere (Generator, Start_Radius);
            Extra  : constant Vector_3 :=
                       Random_In_Sphere (Generator, Max_Speed);
         begin
            World.Add_Boid
              ((Id         => First_Id + Boid_Id'Base (I - 1),
                Team       =>
                  First_Team + Team_Id'Base ((I - 1) mod Team_Count),
                Mass       => 1.0,
                Max_Thrust => 5.0,
                Radius     => 0.25,
                Drag_Area  => Drag_Area,
                Senses     => <>,
                Position   => Centre + Offset,
                Velocity   => Velocity + Extra,
                others     => <>));
         end;
      end loop;
   end Add_Random_Boids;

   --------------------
   -- Add_Tour_Rocks --
   --------------------

   procedure Add_Tour_Rocks (World : in out Flock.Worlds.World_Type) is
      use Flock.Vectors;
      Corners : Vector_Array renames Tour_Corners;
   begin
      for I in Corners'Range loop
         World.Add_Obstacle
           ((Id       => Obstacle_Id (I),
             Position =>
               (Corners (I) + Corners (I mod Corners'Last + 1)) / 2.0,
             Radius   => 15.0,
             others   => <>));
      end loop;
   end Add_Tour_Rocks;

   -------------------
   -- Append_Saving --
   -------------------

   procedure Append_Saving (List : in out Flock.Behaviours.Behaviour_List) is
   begin
      List.Append
        (Flock.Behaviours.Saving_Fuel.Saving_Fuel_Behaviour'
           (Response_Time => 1.0),
         Weight => 1.0,
         Coasts => True);
   end Append_Saving;

   ------------
   -- Battle --
   ------------

   function Battle
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      Sizes : constant Team_Sizes :=
                [for Team in 1 .. Team_Id (Team_Count) =>
                   (Boid_Count + Team_Count - Positive (Team)) / Team_Count];
   begin
      return Battle (Sizes, Seed);
   end Battle;

   ------------
   -- Battle --
   ------------

   function Battle
     (Sizes  : Team_Sizes;
      Seed   : Integer;
      Planet : Boolean := False)
      return Flock.Worlds.World_Type
   is
      use Flock.Vectors;

      Start_Distance  : constant Real := (if Planet then 400.0 else 200.0);
      Meeting_Height  : constant := 350.0;
      --  From the centre of the planet
      Rock_Distance   : constant := 60.0;
      Rock_Count      : constant := 4;

      Generator : Ada.Numerics.Float_Random.Generator;
      Meeting   : Flock.Routes.Route_Type;
      Next_Id   : Boid_Id := 1;

      function On_Circle
        (Turns, Radius : Real)
         return Vector_3
      is (Real_Functions.Cos (Turns, 1.0) * Radius,
          Real_Functions.Sin (Turns, 1.0) * Radius,
          0.0);

      function Empty_World return Flock.Worlds.World_Type
      is (if Planet
          then Flock.Worlds.Create
            (Flock.Gravity.Point_Mass_Gravity'(null record))
          else Flock.Worlds.Create
            (Flock.Gravity.Uniform_Gravity'(others => <>)));

   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      Meeting.Waypoints.Append
        (Flock.Routes.Waypoint_Type'
           (Position => (0.0, 0.0, (if Planet then Meeting_Height else 0.0)),
            Radius   => 40.0,
            others   => <>));

      return World : Flock.Worlds.World_Type := Empty_World do
         if Planet then
            World.Add_Obstacle (Miniature_Planet);
         else
            for I in 1 .. Rock_Count loop
               World.Add_Obstacle
                 ((Id       => Obstacle_Id (I),
                   Position =>
                     On_Circle
                       ((Real (I) - 0.5) / Real (Rock_Count), Rock_Distance),
                   Radius   => 12.0,
                   others   => <>));
            end loop;
         end if;

         for Team in Sizes'Range loop
            if Sizes (Team) > 0 then
               Add_Random_Boids
                 (World, Generator, Sizes (Team), 1,
                  Centre     =>
                    On_Circle
                      (Real (Team - 1) / Real (Sizes'Last), Start_Distance),
                  Velocity   => Zero,
                  Max_Speed  => 5.0,
                  First_Id   => Next_Id,
                  First_Team => Team);
               World.Set_Route (Team, Meeting);
               Next_Id := Next_Id + Boid_Id'Base (Sizes (Team));
            end if;
         end loop;
         World.Set_Senses (Natural_Senses);
      end return;
   end Battle;

   ---------------
   -- Board_All --
   ---------------

   procedure Board_All
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Board  : not null access
        procedure (Team : Team_Id; Flight : Flock.Boids.Ship_Flight))
   is
      use type Flock.Boids.Flight_Model;
      Last          : Team_Id := 1;
      Any_Ships     : Boolean := False;
      Any_Newtonian : Boolean := False;
   begin
      for Boid of World.Boids loop
         Last := Team_Id'Max (@, Boid.Team);
      end loop;
      for Team in 1 .. Last loop
         if Flight (Team) in Flock.Boids.Ship_Flight then
            Board (Team, Flight (Team));
            Any_Ships := True;
            Any_Newtonian := @ or else Flight (Team) = Flock.Boids.Newtonian;
         end if;
      end loop;
      if Any_Ships then
         World.Move_Apart (Gap => (if Any_Newtonian then 8.0 else 4.0));
         --  Ships that may have to turn around first need more room
      end if;
   end Board_All;

   ------------------------
   -- Carried_Behaviours --
   ------------------------

   function Carried_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Planet    : Boolean        := False)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Fighter_Behaviours (Character, Flocking, Planet)
      do
         List.Append
           (Flock.Behaviours.Landing.Landing_Behaviour'
              (Share         => 0.86,
               Braking       => 0.15,
               Room          => 10.0,
               Touch_Down    => 2.0,
               Response_Time => 1.0),
            Weight   => 1.0,
            Priority => 5);
      end return;
   end Carried_Behaviours;

   --------------------
   -- Circular_Orbit --
   --------------------

   function Circular_Orbit return Flock.Worlds.World_Type is
      Gravity : Flock.Gravity.Point_Mass_Gravity;
   begin
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         World.Add_Obstacle
           ((Id       => 1,
             Position => (0.0, 0.0, 0.0),
             Radius   => Asteroid_Radius,
             Mu       => Asteroid_Mu,
             others   => <>));
         World.Add_Boid
           ((Id       => 1,
             Position => (Orbit_Radius, 0.0, 0.0),
             Velocity => (0.0, Orbit_Speed, 0.0),
             others   => <>));
      end return;
   end Circular_Orbit;

   ---------------------------
   -- Circular_Orbit_Period --
   ---------------------------

   function Circular_Orbit_Period return Positive_Real
   is (2.0 * Ada.Numerics.Pi * Orbit_Radius / Orbit_Speed);

   ------------
   -- Convoy --
   ------------

   function Convoy
     (Sizes : Team_Sizes;
      Seed  : Integer)
      return Flock.Worlds.World_Type
   is
      Start  : constant Flock.Vectors.Vector_3 := (-Voyage / 2.0, 0.0, 0.0);
      Middle : constant Flock.Vectors.Vector_3 := (0.0, 0.0, 0.0);
      Finish : constant Flock.Vectors.Vector_3 := (Voyage / 2.0, 0.0, 0.0);

      Rocks  : constant Flock.Vectors.Vector_Array :=
                 [(-60.0, 40.0, 10.0), (20.0, -50.0, -20.0),
                  (70.0, 30.0, 40.0), (150.0, -40.0, 20.0)];

      Generator : Ada.Numerics.Float_Random.Generator;
      Next_Id   : Boid_Id := 1;

      function To
        (Position : Flock.Vectors.Vector_3)
         return Flock.Routes.Route_Type;

      --------
      -- To --
      --------

      function To
        (Position : Flock.Vectors.Vector_3)
         return Flock.Routes.Route_Type
      is
      begin
         return Route : Flock.Routes.Route_Type do
            Route.Waypoints.Append
              (Flock.Routes.Waypoint_Type'
                 (Position, Radius => 40.0, others => <>));
         end return;
      end To;

   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Flock.Gravity.Uniform_Gravity'(others => <>))
      do
         for I in Rocks'Range loop
            World.Add_Obstacle
              ((Id       => Obstacle_Id (I),
                Position => Rocks (I),
                Radius   => 12.0,
                others   => <>));
         end loop;
         for Team in Sizes'Range loop
            if Sizes (Team) > 0 then
               Add_Random_Boids
                 (World, Generator, Sizes (Team), 1,
                  Centre     => (if Team = Raider_Team then Middle else Start),
                  Velocity   =>
                    (if Team = Raider_Team then Flock.Vectors.Zero
                     else (Convoy_Speed / 2.0, 0.0, 0.0)),
                  Max_Speed  => 2.0,
                  First_Id   => Next_Id,
                  First_Team => Team);
               if Team /= Escort_Team then
                  World.Set_Route
                    (Team, To (if Team = Raider_Team then Middle else Finish));
               end if;
               Next_Id := Next_Id + Boid_Id'Base (Sizes (Team));
            end if;
         end loop;
         World.Set_Haven (Convoy_Team);
         World.Set_Senses (Natural_Senses);
      end return;
   end Convoy;

   -----------------------
   -- Convoy_Behaviours --
   -----------------------

   function Convoy_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Fights    : Boolean        := False)
      return Flock.Behaviours.Behaviour_List
   is
      In_Hurry : constant Character_Type :=
                   (Character with delta
                      Speed     => Convoy_Speed,
                      Alignment =>
                        (if Flocking then Character.Alignment else 0.0),
                      Cohesion  =>
                        (if Flocking then Character.Cohesion else 0.0));
   begin
      if Fights then
         return Fighter_Behaviours (In_Hurry);
      end if;
      return List : Flock.Behaviours.Behaviour_List :=
        Tour_Behaviours (Character => In_Hurry)
      do
         List.Append
           (Flock.Behaviours.Dodging.Dodging_Behaviour'(Share => 0.94),
            Weight   => 1.0,
            Priority => 3,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Steering.Steering_Behaviour'(null record),
            Weight   => 1.0,
            Priority => 5);
         --  In the place of all that is tactical
         Append_Saving (List);
      end return;
   end Convoy_Behaviours;

   -------------------
   -- Convoy_Habits --
   -------------------

   function Convoy_Habits
     (Team   : Team_Id;
      Habits : Flock.Worlds.Fighter_Type := (others => <>);
      Fights : Boolean := False)
      return Flock.Worlds.Fighter_Type
   is (case Team is
          when Convoy_Team =>
            (Habits with delta
               Side => 1, Keeps_Course => not Fights, Retreat_At => 0.0),
          when Escort_Team =>
            (Habits with delta Side => 1, Protects => Convoy_Team),
          when others      =>
            (Habits with delta Side => 2));

   -------------------------
   -- Cruising_Behaviours --
   -------------------------

   function Cruising_Behaviours
     (Speed     : Positive_Real;
      Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Flocking_Behaviours (Character)
      do
         List.Append
           (Flock.Behaviours.Cruising.Cruising_Behaviour'
              (Speed => Speed, Response_Time => 5.0),
            Weight => 1.0);
      end return;
   end Cruising_Behaviours;

   --------------
   -- Delivery --
   --------------

   function Delivery
     (Sizes : Team_Sizes;
      Seed  : Integer)
      return Flock.Worlds.World_Type
   is
      Start_Height : constant := 150.0;
      Way_Round    : constant := 150.0;
      --  Degrees from the start to the port
      Blunt        : constant := 0.03;
      --  The drag area of ships that have to slow down in air

      Generator : Ada.Numerics.Float_Random.Generator;
      Next_Id   : Boid_Id := 1;

      function Above
        (Degrees : Real;
         Height  : Real)
         return Flock.Vectors.Vector_3
      is (Real_Functions.Cos (Degrees, 360.0) * (Planet_Radius + Height),
          Real_Functions.Sin (Degrees, 360.0) * (Planet_Radius + Height),
          0.0);

   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Flock.Gravity.Point_Mass_Gravity'(null record))
      do
         World.Add_Obstacle (Miniature_Planet);
         for Team in Sizes'Range loop
            if Sizes (Team) > 0 then
               declare
                  Start : constant Real :=
                            180.0 + 360.0 * Real (Team - 1)
                                    / Real (Sizes'Last);
                  Route : Flock.Routes.Route_Type;
               begin
                  Add_Random_Boids
                    (World, Generator, Sizes (Team), 1,
                     Centre     => Above (Start, Start_Height),
                     Velocity   => Flock.Vectors.Zero,
                     Max_Speed  => 1.0,
                     First_Id   => Next_Id,
                     First_Team => Team,
                     Drag_Area  => Blunt);
                  Route.Waypoints.Append
                    (Flock.Routes.Waypoint_Type'
                       (Position  => Above (Start + Way_Round, Port_Height),
                        Radius    => 25.0,
                        Max_Speed => Port_Speed));
                  World.Set_Route (Team, Route);
                  World.Set_Haven (Team);
                  Next_Id := Next_Id + Boid_Id'Base (Sizes (Team));
               end;
            end if;
         end loop;
         World.Set_Senses (Natural_Senses);
      end return;
   end Delivery;

   -------------------------
   -- Delivery_Behaviours --
   -------------------------

   function Delivery_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True))
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Planet_Behaviours (Avoid_Obstacles => True, Character => Character)
      do
         List.Append
           (Flock.Behaviours.Goals.Goal_Behaviour'
              (Speed            => Convoy_Speed,
               Slowing_Distance => 20.0,
               Response_Time    => 5.0,
               Goes_Round       => True,
               Clearance        => 20.0),
            Weight => 1.0);
         Append_Saving (List);
      end return;
   end Delivery_Behaviours;

   -----------------------
   -- Escort_Behaviours --
   -----------------------

   function Escort_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Fighter_Behaviours (Character, Flocking, Escorts => Convoy_Team)
      do
         List.Append
           (Flock.Behaviours.Escorting.Escorting_Behaviour'
              (Team          => Convoy_Team,
               Distance      => 30.0,
               Pace          => (Share => 0.5, Free => 6.0),
               Response_Time => 3.0,
               Lead          => 60.0),
            Weight   => 1.0,
            Priority => 5,
            Tactical => True);
      end return;
   end Escort_Behaviours;

   ------------------------
   -- Fighter_Behaviours --
   ------------------------

   function Fighter_Behaviours
     (Character : Character_Type := (Plain with delta Real_Size => True);
      Flocking  : Boolean        := True;
      Planet    : Boolean        := False;
      Escorts   : Team_Id'Base   := 0)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Flocking_Behaviours
          (if Flocking then Character
           else (Character with delta Alignment => 0.0, Cohesion => 0.0))
      do
         List.Append
           (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
              (Look_Ahead => (if Planet then 20.0 else 10.0),
               Clearance  => (if Planet then 15.0 else 5.0)),
            Weight   => 2.0,
            Priority => 1);
         List.Append
           (Flock.Behaviours.Fleeing.Fleeing_Behaviour'
              (Pace => Flat_Out, Response_Time => 1.0),
            Weight   => 1.0,
            Priority => 3,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Dodging.Dodging_Behaviour'(Share => 0.94),
            Weight   => 1.0,
            Priority => 3,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Evading.Evading_Behaviour'
              (Share => 0.78, Duration => 1.5, Change_Time => 2.0),
            Weight   => 1.0,
            Priority => 4,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Attacking.Attacking_Behaviour'
              (Share         => 0.86,
               Patrol_Speed  => Character.Speed,
               Stand_Off     => 60.0,
               Break_Off     => 40.0,
               Response_Time => 1.0,
               Steady_Time   => 3.0,
               Escorts       => Escorts),
            Weight   => 1.0,
            Priority => 5,
            Tactical => True);
         List.Append
           (Flock.Behaviours.In_Line.In_Line_Behaviour'
              (Gap => 30.0, Stand_Off => 120.0, Closing_Time => 10.0,
               Response_Time => 3.0, Steady_Time => 10.0),
            Weight   => 1.0,
            Priority => 5,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Steering.Steering_Behaviour'(null record),
            Weight   => 1.0,
            Priority => 5);
         --  In the place of all that is tactical
         if Planet then
            List.Append
              (Flock.Behaviours.Gravity_Compensation
                 .Gravity_Compensation_Behaviour'(Leaves_Weak => True),
               Weight   => 1.0,
               Priority => 5);
            --  At the same priority as attacking, so that a ship can still
            --  dive at a target
            List.Append
              (Flock.Behaviours.Holding_Height.Holding_Height_Behaviour'
                 (Share => 0.5, Clearance => 15.0, Response_Time => 3.0),
               Weight   => 1.0,
               Priority => 1);
            --  Unless its engine is too weak to pull up again
         end if;
      end return;
   end Fighter_Behaviours;

   -------------------------
   -- Flocking_Behaviours --
   -------------------------

   function Flocking_Behaviours
     (Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List do
         List.Append
           (Flock.Behaviours.Separation.Separation_Behaviour'
              (Radius        => Character.Gap,
               Between_Hulls => Character.Real_Size,
               others        => <>),
            Weight => Character.Separation);
         List.Append
           (Flock.Behaviours.Alignment.Alignment_Behaviour'
              (Radius => 50.0, Response_Time => 2.0),
            Weight => Character.Alignment);
         List.Append
           (Flock.Behaviours.Cohesion.Cohesion_Behaviour'
              (Radius => 50.0, Response_Time => 10.0),
            Weight => Character.Cohesion);
         if Character.Real_Size then
            List.Append
              (Flock.Behaviours.Passing.Passing_Behaviour'
                 (Look_Ahead => Character.Look_Ahead,
                  Clearance  => Character.Clearance,
                  Max_Range  => 100.0),
               Weight   => 1.0,
               Priority => 2,
               Coasts   => True);
         end if;
      end return;
   end Flocking_Behaviours;

   ----------------
   -- Grand_Tour --
   ----------------

   function Grand_Tour
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      use Flock.Vectors;

      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
      Route     : constant Flock.Routes.Route_Type := Tour_Route;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);

      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         Add_Tour_Rocks (World);
         for Team in 1 .. Team_Count loop
            World.Set_Route
              (Team_Id (Team), Route,
               First => (Team - 1) mod Tour_Waypoint_Count + 1);
         end loop;
         Add_Random_Boids
           (World, Generator, Boid_Count, Team_Count,
            Centre    => Zero,
            Velocity  => Zero,
            Max_Speed => 5.0);
         World.Set_Senses (Natural_Senses);
      end return;
   end Grand_Tour;

   ----------
   -- Hunt --
   ----------

   function Hunt
     (Prey_Count   : Positive;
      Prey_Teams   : Positive;
      Hunter_Count : Natural;
      Seed         : Integer;
      Alarm        : Boolean := True)
      return Flock.Worlds.World_Type
   is
      use Flock.Vectors;

      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
      Lair      : Flock.Routes.Route_Type;
      Next_Id   : Boid_Id := 1;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      Lair.Waypoints.Append
        (Flock.Routes.Waypoint_Type'(Zero, Radius => 40.0, others => <>));

      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         Add_Tour_Rocks (World);
         for Team in 1 .. Prey_Teams loop
            declare
               Count : constant Natural :=
                         (Prey_Count + Prey_Teams - Team) / Prey_Teams;
            begin
               if Count > 0 then
                  Add_Random_Boids
                    (World, Generator, Count, 1,
                     Centre     => Tour_Corners (Team),
                     Velocity   => Zero,
                     Max_Speed  => 5.0,
                     First_Id   => Next_Id,
                     First_Team => Team_Id (Team));
                  World.Set_Route
                    (Team_Id (Team), Tour_Route, First => Team + 1);
                  Next_Id := Next_Id + Boid_Id'Base (Count);
               end if;
            end;
         end loop;

         if Hunter_Count > 0 then
            Add_Random_Boids
              (World, Generator, Hunter_Count, 1,
               Centre     => Zero,
               Velocity   => Zero,
               Max_Speed  => 5.0,
               First_Id   => Next_Id,
               First_Team => Hunter_Team);
            World.Set_Route (Hunter_Team, Lair);
         end if;
         World.Set_Hunters (Hunter_Team, (Reach => 3.0, Rest_Time => 15.0));
         World.Set_Alarm
           ((Passed_On => (if Alarm then 0.9 else 0.0), others => <>));
         World.Set_Senses (Natural_Senses);
      end return;
   end Hunt;

   -----------------------
   -- Hunter_Behaviours --
   -----------------------

   function Hunter_Behaviours return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List do
         List.Append
           (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
              (Look_Ahead => 10.0,
               Clearance  => 5.0),
            Weight   => 2.0,
            Priority => 1);
         List.Append
           (Flock.Behaviours.Passing.Passing_Behaviour'
              (Look_Ahead => 4.0,
               Clearance  => 2.0,
               Max_Range  => 100.0),
            Weight   => 1.0,
            Priority => 2);
         List.Append
           (Flock.Behaviours.Hunting.Hunting_Behaviour'
              (Sight         => 150.0,
               Pace          => (Share => 0.9, Free => 18.0),
               Patrol_Speed  => 8.0,
               Response_Time => 1.0),
            Weight => 1.0);
         List.Append
           (Flock.Behaviours.Separation.Separation_Behaviour'
              (Radius         => 20.0,
               Between_Hulls  => True,
               Teammates_Only => True),
            Weight => 2.0);
      end return;
   end Hunter_Behaviours;

   -----------------------
   -- Planet_Behaviours --
   -----------------------

   function Planet_Behaviours
     (Avoid_Obstacles : Boolean;
      Prioritise      : Boolean        := True;
      Character       : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Flocking_Behaviours (Character)
      do
         List.Append
           (Flock.Behaviours.Gravity_Compensation
              .Gravity_Compensation_Behaviour'(others => <>),
            Weight => 1.0);
         if Avoid_Obstacles then
            List.Append
              (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
                 (Look_Ahead => 20.0,
                  Clearance  => 15.0),
               Weight   => 2.0,
               Priority => (if Prioritise then 1 else Positive'Last));
         end if;
      end return;
   end Planet_Behaviours;

   ----------------------
   -- Planet_Encounter --
   ----------------------

   function Planet_Encounter
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      use Ada.Numerics.Float_Random;

      Rock_Count : constant := 8;

      Gravity   : Flock.Gravity.Point_Mass_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;

      function Between (Low, High : Real) return Real
      is (Low + (High - Low) * Real (Random (Generator)));

   begin
      Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         World.Add_Obstacle (Miniature_Planet);

         for I in 1 .. Rock_Count loop
            declare
               X        : constant Real := Between (-450.0, -250.0);
               Y        : constant Real := Between (-100.0, 100.0);
               Z        : constant Real := Between (-100.0, 100.0);
               Y_Speed  : constant Real := Between (-3.0, 3.0);
               Z_Speed  : constant Real := Between (-3.0, 3.0);
               Radius   : constant Real := Between (5.0, 15.0);
            begin
               World.Add_Obstacle
                 ((Id       => Obstacle_Id (I + 1),
                   Position => (X, Y, Z),
                   Velocity => (0.0, Y_Speed, Z_Speed),
                   Radius   => Radius,
                   others   => <>));
            end;
         end loop;

         Add_Random_Boids
           (World, Generator, Boid_Count, Team_Count,
            Centre    => (-600.0, 0.0, 0.0),
            Velocity  => (10.0, 0.0, 0.0),
            Max_Speed => 1.0);
      end return;
   end Planet_Encounter;

   ---------------------
   -- Prey_Behaviours --
   ---------------------

   function Prey_Behaviours
     (Character : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Tour_Behaviours (Character => Character)
      do
         List.Append
           (Flock.Behaviours.Fleeing.Fleeing_Behaviour'
              (Pace => Flat_Out, Response_Time => 1.0),
            Weight   => 1.0,
            Priority => 3);
      end return;
   end Prey_Behaviours;

   ------------------
   -- Random_Flock --
   ------------------

   function Random_Flock
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         Add_Random_Boids
           (World, Generator, Boid_Count, Team_Count,
            Centre    => Flock.Vectors.Zero,
            Velocity  => Flock.Vectors.Zero,
            Max_Speed => 5.0);
      end return;
   end Random_Flock;

   ----------------------
   -- Random_In_Sphere --
   ----------------------

   function Random_In_Sphere
     (Generator : Ada.Numerics.Float_Random.Generator;
      Radius    : Positive_Real)
      return Flock.Vectors.Vector_3
   is
      use Ada.Numerics.Float_Random;
      use Flock.Vectors;
      V : Vector_3;
   begin
      --  Try points in the enclosing cube until one is in the sphere
      loop
         V.X := 2.0 * Real (Random (Generator)) - 1.0;
         V.Y := 2.0 * Real (Random (Generator)) - 1.0;
         V.Z := 2.0 * Real (Random (Generator)) - 1.0;
         exit when Norm (V) <= 1.0;
      end loop;
      return V * Radius;
   end Random_In_Sphere;

   --------------------
   -- Rock_Encounter --
   --------------------

   function Rock_Encounter
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
      Route     : Flock.Routes.Route_Type;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      Route.Waypoints.Append
        (Flock.Routes.Waypoint_Type'
           (Position => (500.0, 0.0, 0.0),
            Radius   => 40.0,
            others   => <>));

      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         World.Add_Obstacle ((Id => 1, Radius => Rock_Radius, others => <>));
         for Team in 1 .. Team_Count loop
            World.Set_Route (Team_Id (Team), Route);
         end loop;
         Add_Random_Boids
           (World, Generator, Boid_Count, Team_Count,
            Centre    => (-300.0, 0.0, 0.0),
            Velocity  => (8.0, 0.0, 0.0),
            Max_Speed => 1.0);
         World.Set_Senses (Natural_Senses);
      end return;
   end Rock_Encounter;

   -------------------
   -- Set_All_Ships --
   -------------------

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
   is
      function Same_Flight
        (Unused_Team : Team_Id)
         return Flock.Boids.Flight_Model
      is (Flight);
   begin
      Set_All_Ships (World, Same_Flight'Access);
   end Set_All_Ships;

   -------------------
   -- Set_All_Ships --
   -------------------

   procedure Set_All_Ships
     (World      : in out Flock.Worlds.World_Type;
      Flight     : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Same_Ships : Boolean := False)
   is
      function Usual_Ship
        (Team : Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Flock.Builds.Elite.Team_Ship (if Same_Ships then 1 else Team));
   begin
      Set_All_Ships (World, Flight, Usual_Ship'Access);
   end Set_All_Ships;

   -------------------
   -- Set_All_Ships --
   -------------------

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Ship   : not null access
        function (Team : Team_Id) return Flock.Builds.Build_Interface'Class)
   is
      procedure Board
        (Team   : Team_Id;
         Flight : Flock.Boids.Ship_Flight);

      -----------
      -- Board --
      -----------

      procedure Board
        (Team   : Team_Id;
         Flight : Flock.Boids.Ship_Flight)
      is
      begin
         World.Set_Ship (Team, Ship (Team), Flight);
      end Board;

   begin
      Board_All (World, Flight, Board'Access);
   end Set_All_Ships;

   -------------------
   -- Set_All_Ships --
   -------------------

   procedure Set_All_Ships
     (World  : in out Flock.Worlds.World_Type;
      Flight : not null access
        function (Team : Team_Id) return Flock.Boids.Flight_Model;
      Ship   : not null access
        function (Team   : Team_Id;
                  Member : Positive)
                  return Flock.Builds.Build_Interface'Class)
   is
      procedure Board
        (Team   : Team_Id;
         Flight : Flock.Boids.Ship_Flight);

      -----------
      -- Board --
      -----------

      procedure Board
        (Team   : Team_Id;
         Flight : Flock.Boids.Ship_Flight)
      is
         function Ship_Of
           (Member : Positive)
            return Flock.Builds.Build_Interface'Class
         is (Ship (Team, Member));
      begin
         World.Set_Ships (Team, Ship_Of'Access, Flight);
      end Board;

   begin
      Board_All (World, Flight, Board'Access);
   end Set_All_Ships;

   --------------------
   -- Ship_Character --
   --------------------

   function Ship_Character
     (Kind : Flock.Ships.Ship_Kind)
      return Character_Type
   is (case Kind is
          when Flock.Ships.Kind_Cobra        =>
            (Real_Size => True, others => <>),
          when Flock.Ships.Kind_Fer_De_Lance =>
            (Real_Size => True, Gap => 16.0, others => <>),
          when Flock.Ships.Kind_Viper        =>
            (Real_Size => True, Gap => 6.0, Alignment => 2.0,
             Speed => 10.0, others => <>),
          when Flock.Ships.Kind_Thargoid | Flock.Ships.Kind_Thargon =>
            (Real_Size => True, Gap => 6.0, Alignment => 0.5,
             Cohesion => 2.0, Speed => 12.0, others => <>),
          when Flock.Ships.Kind_Light_Fighter =>
            (Real_Size => True, Gap => 6.0, Alignment => 2.0,
             Speed => 10.0, others => <>),
          when Flock.Ships.Kind_Scout         =>
            (Real_Size => True, Gap => 12.0, others => <>),
          when Flock.Ships.Kind_Trader        =>
            (Real_Size => True, Gap => 12.0, Speed => 6.0, others => <>),
          when Flock.Ships.Kind_Capital_Ship  =>
            (Real_Size => True, Gap => 25.0, Speed => 5.0,
             Look_Ahead => 15.0, Clearance => 5.0, others => <>));

   -----------
   -- Siege --
   -----------

   function Siege
     (Sizes  : Team_Sizes;
      Groups : Team_Groups;
      Seed   : Integer)
      return Flock.Worlds.World_Type
   is
      use Flock.Vectors;

      Arrival_Distance : constant := 850.0;
      Arrival_Speed    : constant := 10.0;
      Corner_Count     : constant := 12;
      --  Of a route around the planet
      Head_Start       : constant := 2;
      --  How many corners the defenders are from where group 1 arrives

      Orbit_Speed : constant Positive_Real :=
                      Real_Functions.Sqrt
                        (Siege_Planet_Mu / Siege_Orbit_Radius);

      Last_Group  : constant Positive :=
                      Integer'Max (1, [for Group of Groups => Group]
                                        'Reduce (Integer'Max, 0));
      Group_Gap   : constant Real := Real'Min (3.0, 9.0 / Real (Last_Group));
      --  How many corners there are between groups. They do not start behind
      --  the planet, unless there are many.
      Generator   : Ada.Numerics.Float_Random.Generator;
      Next_Id     : Boid_Id := 1;

      function Direction (Corner : Real) return Vector_3
      is (Real_Functions.Cos (Corner, Real (Corner_Count)),
          Real_Functions.Sin (Corner, Real (Corner_Count)),
          0.0);
      --  From the centre of the planet to a corner

      function Corner (Index : Integer) return Flock.Routes.Waypoint_Type
      is (Position => Direction (Real (Index)) * Siege_Orbit_Radius,
          Radius   => 80.0,
          others   => <>);

      function Approach (Start : Real) return Flock.Routes.Route_Type;
      --  Around the planet from Start to corner 0

      function Laps return Flock.Routes.Route_Type
      is (Waypoints =>
            [for I in 1 .. Corner_Count => Corner (I - Head_Start)],
          Repeats   => True);

      --------------
      -- Approach --
      --------------

      function Approach (Start : Real) return Flock.Routes.Route_Type is
      begin
         return Route : Flock.Routes.Route_Type do
            for I in reverse 0 .. Integer (Real'Floor (Start)) loop
               Route.Waypoints.Append (Corner (I));
            end loop;
         end return;
      end Approach;

   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create
          (Flock.Gravity.Point_Mass_Gravity'(null record))
      do
         World.Add_Obstacle
           ((Id         => 1,
             Radius     => Siege_Planet_Radius,
             Mu         => Siege_Planet_Mu,
             Atmosphere => Miniature_Planet.Atmosphere,
             others     => <>));

         for Team in Sizes'Range loop
            if Sizes (Team) > 0 then
               declare
                  In_Orbit : constant Boolean := Groups (Team) = 0;
                  Start    : constant Real :=
                               (if In_Orbit then Real (-Head_Start)
                                else Real (Groups (Team) - 1) * Group_Gap);
                  Up       : constant Vector_3 := Direction (Start);
               begin
                  Add_Random_Boids
                    (World, Generator, Sizes (Team), 1,
                     Centre     =>
                       Up * (if In_Orbit then Siege_Orbit_Radius
                             else Arrival_Distance),
                     Velocity   =>
                       (if In_Orbit
                        then (-Up.Y, Up.X, 0.0) * Orbit_Speed
                        else Up * (-Arrival_Speed)),
                     Max_Speed  => (if In_Orbit then 1.0 else 5.0),
                     First_Id   => Next_Id,
                     First_Team => Team);
                  World.Set_Route
                    (Team,
                     (if In_Orbit then Laps else Approach (Start)));
                  Next_Id := Next_Id + Boid_Id'Base (Sizes (Team));
               end;
            end if;
         end loop;
         World.Set_Senses (Natural_Senses);
      end return;
   end Siege;

   ---------------------
   -- Tour_Behaviours --
   ---------------------

   function Tour_Behaviours
     (Prioritise : Boolean        := True;
      Character  : Character_Type := Plain)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List :=
        Flocking_Behaviours (Character)
      do
         List.Append
           (Flock.Behaviours.Goals.Goal_Behaviour'
              (Speed            => Character.Speed,
               Slowing_Distance => 20.0,
               Response_Time    => 5.0,
               others           => <>),
            Weight   => 1.0,
            Tactical => True);
         List.Append
           (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
              (Look_Ahead => 10.0,
               Clearance  => 5.0),
            Weight   => 2.0,
            Priority => (if Prioritise then 1 else Positive'Last));
      end return;
   end Tour_Behaviours;

   ----------------
   -- Tour_Route --
   ----------------

   function Tour_Route return Flock.Routes.Route_Type is
   begin
      return Route : Flock.Routes.Route_Type do
         Route.Repeats := True;
         for Corner of Tour_Corners loop
            Route.Waypoints.Append
              (Flock.Routes.Waypoint_Type'
                 (Corner, Radius => 40.0, others => <>));
         end loop;
      end return;
   end Tour_Route;

   ------------
   -- Wander --
   ------------

   function Wander
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      use Flock.Vectors;

      Place_Count  : constant := 100;
      --  Enough that no run of a normal length sees them all
      Range_Radius : constant := 200.0;
      Shortest_Leg : constant := 150.0;

      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
      Route     : Flock.Routes.Route_Type;
      Place     : Vector_3 := Zero;
      Next      : Vector_3;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);

      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         --  Boids come first, so that they start as in Random_Flock
         Add_Random_Boids
           (World, Generator, Boid_Count, Team_Count,
            Centre    => Zero,
            Velocity  => Zero,
            Max_Speed => 5.0);

         Route.Repeats := True;
         for I in 1 .. Place_Count loop
            loop
               Next := Random_In_Sphere (Generator, Range_Radius);
               exit when Norm (Next - Place) >= Shortest_Leg;
            end loop;
            Place := Next;
            Route.Waypoints.Append
              (Flock.Routes.Waypoint_Type'
                 (Place, Radius => 15.0, others => <>));
         end loop;
         for Team in 1 .. Team_Count loop
            World.Set_Route (Team_Id (Team), Route, First => 1);
         end loop;
      end return;
   end Wander;

end Flock.Scenarios;
