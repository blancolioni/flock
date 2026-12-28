with Ada.Numerics.Float_Random;
with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Behaviours.Alignment;
with Flock.Behaviours.Avoidance;
with Flock.Behaviours.Cohesion;
with Flock.Behaviours.Cruising;
with Flock.Behaviours.Goals;
with Flock.Behaviours.Gravity_Compensation;
with Flock.Behaviours.Passing;
with Flock.Behaviours.Separation;
with Flock.Gravity;
with Flock.Routes;
with Flock.Ships;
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
      Max_Speed  : Positive_Real);
   --  Add boids within 50 m of Centre. Each has a random velocity of up to
   --  Max_Speed added to Velocity.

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
      Max_Speed  : Positive_Real)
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
              ((Id         => Boid_Id (I),
                Team       => Team_Id ((I - 1) mod Team_Count + 1),
                Mass       => 1.0,
                Max_Thrust => 5.0,
                Radius     => 0.25,
                Drag_Area  => 0.01,
                Senses     => <>,
                Position   => Centre + Offset,
                Velocity   => Velocity + Extra,
                others     => <>));
         end;
      end loop;
   end Add_Random_Boids;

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
               Between_Hulls => Character.Real_Size),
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
                 (Look_Ahead => 4.0, Clearance => 2.0, Max_Range => 100.0),
               Weight   => 1.0,
               Priority => 2);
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

      Corners   : constant Vector_Array (1 .. Tour_Waypoint_Count) :=
                    [(200.0, 0.0, 50.0),
                     (0.0, 200.0, -50.0),
                     (-200.0, 0.0, 50.0),
                     (0.0, -200.0, -50.0)];
      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;
      Route     : Flock.Routes.Route_Type;
   begin
      Ada.Numerics.Float_Random.Reset (Generator, Seed);
      Route.Repeats := True;
      for Corner of Corners loop
         Route.Waypoints.Append
           (Flock.Routes.Waypoint_Type'(Corner, Radius => 40.0));
      end loop;

      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         for I in Corners'Range loop
            World.Add_Obstacle
              ((Id       => Obstacle_Id (I),
                Position =>
                  (Corners (I) + Corners (I mod Corners'Last + 1)) / 2.0,
                Radius   => 15.0,
                others   => <>));
         end loop;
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

   -----------------------
   -- Planet_Behaviours --
   -----------------------

   function Planet_Behaviours
     (Avoid_Obstacles : Boolean;
      Prioritise      : Boolean := True)
      return Flock.Behaviours.Behaviour_List
   is
   begin
      return List : Flock.Behaviours.Behaviour_List := Flocking_Behaviours do
         List.Append
           (Flock.Behaviours.Gravity_Compensation
              .Gravity_Compensation_Behaviour'(null record),
            Weight => 1.0);
         if Avoid_Obstacles then
            List.Append
              (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
                 (Look_Ahead => 20.0, Clearance => 15.0),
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
         World.Add_Obstacle
           ((Id         => 1,
             Radius     => Planet_Radius,
             Mu         => Planet_Mu,
             Atmosphere =>
               (Surface_Density => 1.2,
                Scale_Height    => 15.0,
                Height          => 60.0),
             others     => <>));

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
           (Position => (500.0, 0.0, 0.0), Radius => 40.0));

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

   procedure Set_All_Ships (World : in out Flock.Worlds.World_Type) is
      Last : Team_Id := 1;
   begin
      for Boid of World.Boids loop
         Last := Team_Id'Max (@, Boid.Team);
      end loop;
      for Team in 1 .. Last loop
         World.Set_Ship (Team, Flock.Ships.Team_Ship (Team));
      end loop;
      World.Move_Apart (Gap => 4.0);
   end Set_All_Ships;

   --------------------
   -- Team_Character --
   --------------------

   function Team_Character (Team : Team_Id) return Character_Type
   is (case Team mod 4 is
          when 1      =>
            (Real_Size => True, others => <>),
          when 2      =>
            (Real_Size => True, Gap => 16.0, others => <>),
          when 3      =>
            (Real_Size => True, Gap => 6.0, Alignment => 2.0,
             Speed => 10.0, others => <>),
          when others =>
            (Real_Size => True, Gap => 6.0, Alignment => 0.5,
             Cohesion => 2.0, Speed => 12.0, others => <>));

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
               Response_Time    => 5.0),
            Weight => 1.0);
         List.Append
           (Flock.Behaviours.Avoidance.Avoidance_Behaviour'
              (Look_Ahead => 10.0, Clearance => 5.0),
            Weight   => 2.0,
            Priority => (if Prioritise then 1 else Positive'Last));
      end return;
   end Tour_Behaviours;

end Flock.Scenarios;
