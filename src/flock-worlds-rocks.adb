with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships;

package body Flock.Worlds.Rocks is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   -------------
   -- Way_Out --
   -------------

   function Way_Out
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3
   is
      use type Flock.Boids.Flight_Model;

      Clearance  : constant := 2.0;
      --  A ship is safe if it stays this far away, however it turns

      Spare_Time : constant := 4.0;
      --  A pilot starts this many seconds before it is too late. With two,
      --  a few still crash.

      Most    : constant Real := Boid.Ship.Acceleration;
      Way     : Vector_3 := Zero;
      Soonest : Real := Real'Last;
      --  When the ship reaches the first obstacle that it has to avoid now.
      --  That one comes first. If it were the most urgent one, a pilot
      --  between two of them could keep turning back and forth.

      type Course_Type is
         record
            Hits     : Boolean := False;
            --  Whether the ship could touch the obstacle if it does nothing
            Away     : Vector_3 := Zero;
            Sideways : Vector_3 := Zero;
            --  From the obstacle to where the ship is now, and to where it
            --  passes
            Closing  : Real := 0.0;
            Gap      : Real := 0.0;
            --  How fast it gets nearer, and how far it still can
            Short    : Real := 0.0;
            --  How much further away it should pass
            Arrival  : Real := 0.0;
            --  When it could first touch the obstacle, however it turns
         end record;

      function Course
        (Obstacle : Flock.Obstacles.Obstacle_Type)
         return Course_Type;

      procedure Look (Obstacle : Flock.Obstacles.Obstacle_Type);

      function Turning (Direction : Vector_3) return Real
      is (Flock.Ships.Time_To_Turn
            (Boid.Ship,
             Real_Functions.Arctan
               (Y => Norm (Cross (Boid.Attitude.Forward, Direction)),
                X => Dot (Boid.Attitude.Forward, Direction))));
      --  How long it takes to point the engine that way

      ------------
      -- Course --
      ------------

      function Course
        (Obstacle : Flock.Obstacles.Obstacle_Type)
         return Course_Type
      is
         Position : constant Vector_3 := Boid.Position - Obstacle.Position;
         Velocity : constant Vector_3 := Boid.Velocity - Obstacle.Velocity;
         Away     : constant Vector_3 := Normalise (Position);
         Closing  : constant Real := -Dot (Away, Velocity);
         Speed    : constant Real := Norm (Velocity);
         Safe     : constant Real :=
                      Obstacle.Radius + Boid.Radius + Clearance;
      begin
         if Obstacle.Mu > 0.0 or else Closing <= 0.0 then
            return (others => <>);
         end if;

         declare
            Time    : constant Real :=
                        Norm (Position) * Closing / Speed ** 2;
            Closest : constant Vector_3 := Position + Velocity * Time;
            Miss    : constant Real := Norm (Closest);
         begin
            return
              (if Miss >= Safe then (others => <>)
               else
                 (Hits     => True,
                  Away     => Away,
                  Sideways =>
                    (if Miss > 1.0E-6 * Safe then Closest / Miss
                     else Any_Perpendicular (Velocity)),
                  Closing  => Closing,
                  Gap      => Norm (Position) - Safe,
                  Short    => Safe - Miss,
                  Arrival  =>
                    Time
                    - Real_Functions.Sqrt (Safe ** 2 - Miss ** 2) / Speed));
         end;
      end Course;

      ----------
      -- Look --
      ----------

      procedure Look (Obstacle : Flock.Obstacles.Obstacle_Type) is
         This : constant Course_Type := Course (Obstacle);

         function Is_Blocked return Boolean
         is (for some Other of World.Obstacles =>
               Other.Id /= Obstacle.Id
               and then Dot (Course (Other).Sideways, This.Sideways) < 0.0);
         --  Whether pushing sideways takes the ship to another one

         To_Brake, To_Pass : Real;
         --  How long the pilot can wait before braking, and before pushing
         --  sideways to pass the obstacle
      begin
         if not This.Hits or else This.Arrival >= Soonest then
            return;
         end if;

         To_Brake :=
           This.Gap / This.Closing - This.Closing / (2.0 * Most)
           - Turning (This.Away);
         To_Pass :=
           (if Is_Blocked then Real'First
            else This.Arrival
                 - Real_Functions.Sqrt (2.0 * This.Short / Most)
                 - Turning (This.Sideways));
         if Real'Max (To_Brake, To_Pass) < Spare_Time then
            Soonest := This.Arrival;
            Way := (if To_Brake > To_Pass then This.Away else This.Sideways);
         end if;
      end Look;

   begin
      if Boid.Flight = Flock.Boids.Newtonian
        and then Flock.Ships.Is_Large (Boid.Ship)
        and then Most > 0.0
      then
         for Obstacle of World.Obstacles loop
            Look (Obstacle);
         end loop;
      end if;
      return Way;
   end Way_Out;

end Flock.Worlds.Rocks;
