with Ada.Command_Line;
with Ada.Text_IO;

with Flock.Behaviours.Alignment;
with Flock.Behaviours.Cohesion;
with Flock.Behaviours.Separation;
with Flock.Boids;
with Flock.Gravity;
with Flock.Metrics;
with Flock.Obstacles;
with Flock.Scenarios;
with Flock.Simulation;
with Flock.Vectors;
with Flock.Worlds;

procedure Flock_Tests is

   use Flock;
   use Flock.Vectors;
   use type Flock.Boids.Boid_Vectors.Vector;

   Failures : Natural := 0;

   procedure Check (Name : String; Success : Boolean);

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
   procedure Test_Gravity;
   procedure Test_Update;
   procedure Test_Circular_Orbit;
   procedure Test_Behaviours;
   procedure Test_Simultaneous_Update;
   procedure Test_Metrics;
   procedure Test_Flocking;

   function Empty_World return Flock.Worlds.World_Type
   is (Flock.Worlds.Create (Flock.Gravity.Uniform_Gravity'(Field => Zero)));

   function New_Boid
     (Id       : Boid_Id;
      Position : Vector_3;
      Velocity : Vector_3 := Zero;
      Team     : Team_Id  := 1;
      Mass     : Real     := 1.0)
      return Flock.Boids.Boid_Type
   is (Id, Team, Mass, 100.0, Position, Velocity);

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

   ---------------------
   -- Test_Behaviours --
   ---------------------

   procedure Test_Behaviours is
      Separation : constant Flock.Behaviours.Separation.Separation_Behaviour
        := (Radius => 10.0);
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

   ------------------
   -- Test_Gravity --
   ------------------

   procedure Test_Gravity is
      use Flock.Obstacles;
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
           (Id => 1, Position => Zero, Radius => 2.0, Mu => 100.0));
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
            Mu       => 100.0));
      Check ("equal masses cancel at the midpoint",
             Close (Point.Acceleration ((10.0, 0.0, 0.0), Obstacles), Zero));
   end Test_Gravity;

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
   end Test_Metrics;

   ------------------------------
   -- Test_Simultaneous_Update --
   ------------------------------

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
                   Velocity   => (1.0, 0.0, 0.0));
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
   end Test_Vectors;

begin
   Test_Vectors;
   Test_Gravity;
   Test_Update;
   Test_Circular_Orbit;
   Test_Behaviours;
   Test_Simultaneous_Update;
   Test_Metrics;
   Test_Flocking;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("All tests passed");
   else
      Ada.Text_IO.Put_Line (Failures'Image & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Flock_Tests;
