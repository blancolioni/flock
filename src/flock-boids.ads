with Ada.Containers.Vectors;
with Ada.Numerics;

with Flock.Ships;
with Flock.Vectors;

package Flock.Boids is

   Full_Circle : constant := 2.0 * Ada.Numerics.Pi;

   type Senses_Type is
      record
         Field_Of_View : Positive_Real := Full_Circle;
         --  Angle of the cone that the boid can see, in radians, centred on
         --  its heading. This only limits which teammates it
         --  follows: it notices obstacles and boids close by all around.
         Max_Teammates : Positive      := Positive'Last;
         --  The boid aligns and groups with this many of its teammates: the
         --  nearest ones that it can see
      end record;

   type Flight_Model is (Free, Classic, Newtonian);
   --  Free boids push equally hard in any direction, at once. The others fly
   --  a ship: Classic ones as in classic Elite (see Flock.Ships), and
   --  Newtonian ones with real physics (see Flock.Ships.Newtonian).

   subtype Ship_Flight is Flight_Model range Classic .. Newtonian;

   subtype Alarm_Level is Real range 0.0 .. 1.0;

   type Boid_Type is
      record
         Id         : Boid_Id;
         Team       : Team_Id           := 1;
         Mass       : Positive_Real     := 1.0;
         Max_Thrust : Non_Negative_Real := 0.0;
         Radius     : Non_Negative_Real := 0.0;
         Drag_Area  : Non_Negative_Real := 0.0;
         --  Drag coefficient * cross-sectional area, m^2
         Senses     : Senses_Type;
         Position   : Flock.Vectors.Vector_3;
         Velocity   : Flock.Vectors.Vector_3;
         Flight     : Flight_Model      := Free;
         Ship       : Flock.Ships.Ship_Type := Flock.Ships.Cobra_Mark_III;
         Attitude   : Flock.Ships.Attitude_Type;
         --  Ship and Attitude are only used for Ship_Flight
         Engine     : Non_Negative_Real := 0.0;
         --  Acceleration from the main engine during the last step, in
         --  m/s^2, for Newtonian flight
         Alarm      : Alarm_Level       := 0.0;
         Threat     : Flock.Vectors.Vector_3;
         --  How alarmed the boid is, and where it thinks the hunter is
         Rest       : Non_Negative_Real := 0.0;
         --  Seconds until a hunter that has caught something hunts again
      end record;

   function Heading (Boid : Boid_Type) return Flock.Vectors.Vector_3
   is (case Boid.Flight is
          when Free        => Boid.Velocity,
          when Ship_Flight => Boid.Attitude.Forward);
   --  The direction that Boid faces, of any length. Zero for a free boid
   --  that is not moving.

   function View_Cosine (Senses : Senses_Type) return Real;
   --  The cosine of the angle from straight ahead to the edge of the view

   function Can_See
     (Boid   : Boid_Type;
      Offset : Flock.Vectors.Vector_3)
      return Boolean;
   --  Whether something at Offset from Boid is in its field of view. A boid
   --  without a heading can see all around.

   procedure Board
     (Boid   : in out Boid_Type;
      Ship   : Flock.Ships.Ship_Type;
      Flight : Ship_Flight := Classic);
   --  Put Boid in Ship, facing the way it moves. It gets the size of the
   --  ship, and keeps its velocity, within the limits of a Classic ship.

   procedure Update
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real);
   --  Advance Boid by Time_Step seconds using semi-implicit Euler.
   --  Force is the thrust the boid wants, and is limited to Max_Thrust.
   --  Gravity is the gravitational acceleration at the boid's position.

   procedure Fly
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   with Pre => Boid.Flight = Classic;
   --  Advance Boid by Time_Step seconds in its ship, coming as close to the
   --  effect of Force as the ship can. Force is limited to Max_Thrust.

   procedure Fly_Newtonian
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   with Pre => Boid.Flight = Newtonian;
   --  The same for Newtonian flight, where gravity matters too

   procedure Apply_Drag
     (Boid         : in out Boid_Type;
      Air_Density  : Non_Negative_Real;
      Air_Velocity : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real);
   --  Slow Boid towards Air_Velocity. This never overshoots, however long
   --  the time step is.

   package Boid_Vectors is
     new Ada.Containers.Vectors (Positive, Boid_Type);

end Flock.Boids;
