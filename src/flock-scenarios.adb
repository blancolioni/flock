with Ada.Numerics.Float_Random;
with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Behaviours.Alignment;
with Flock.Behaviours.Cohesion;
with Flock.Behaviours.Separation;
with Flock.Gravity;
with Flock.Vectors;

package body Flock.Scenarios is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Orbit_Speed : constant Positive_Real :=
                   Real_Functions.Sqrt (Asteroid_Mu / Orbit_Radius);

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
             Mu       => Asteroid_Mu));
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
   -- Flocking_Behaviours --
   -------------------------

   function Flocking_Behaviours return Flock.Behaviours.Behaviour_List is
   begin
      return List : Flock.Behaviours.Behaviour_List do
         List.Append
           (Flock.Behaviours.Separation.Separation_Behaviour'
              (Radius => 10.0),
            Weight => 4.0);
         List.Append
           (Flock.Behaviours.Alignment.Alignment_Behaviour'
              (Radius => 50.0, Response_Time => 2.0),
            Weight => 1.0);
         List.Append
           (Flock.Behaviours.Cohesion.Cohesion_Behaviour'
              (Radius => 50.0, Response_Time => 10.0),
            Weight => 1.0);
      end return;
   end Flocking_Behaviours;

   ------------------
   -- Random_Flock --
   ------------------

   function Random_Flock
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type
   is
      use Ada.Numerics.Float_Random;
      use Flock.Vectors;

      Start_Radius : constant := 50.0;
      Max_Speed    : constant := 5.0;
      Max_Thrust   : constant := 5.0;

      Gravity   : Flock.Gravity.Uniform_Gravity;
      Generator : Ada.Numerics.Float_Random.Generator;

      function Random_In_Sphere (Radius : Positive_Real) return Vector_3;

      ----------------------
      -- Random_In_Sphere --
      ----------------------

      function Random_In_Sphere (Radius : Positive_Real) return Vector_3 is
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

   begin
      Reset (Generator, Seed);
      return World : Flock.Worlds.World_Type :=
        Flock.Worlds.Create (Gravity)
      do
         for I in 1 .. Boid_Count loop
            declare
               Position : constant Vector_3 :=
                            Random_In_Sphere (Start_Radius);
               Velocity : constant Vector_3 := Random_In_Sphere (Max_Speed);
            begin
               World.Add_Boid
                 ((Id         => Boid_Id (I),
                   Team       => Team_Id ((I - 1) mod Team_Count + 1),
                   Mass       => 1.0,
                   Max_Thrust => Max_Thrust,
                   Position   => Position,
                   Velocity   => Velocity));
            end;
         end loop;
      end return;
   end Random_Flock;

end Flock.Scenarios;
