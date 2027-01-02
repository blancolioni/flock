with Ada.Containers.Vectors;
with Ada.Numerics;

with Flock.Builds;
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

   Never : constant := -1.0E9;
   --  A time long before the simulation starts

   subtype Alarm_Level is Real range 0.0 .. 1.0;

   type Reload_Array is
     array (Flock.Ships.Weapon_Index) of Non_Negative_Real;

   type Shot_Type is
      record
         Time     : Real         := Never;
         Hit      : Boid_Id'Base := 0;
         Stop     : Flock.Vectors.Vector_3;
         --  When it was fired, which boid it hit, and how far it went
         From     : Flock.Vectors.Vector_3;
         --  The Position of the weapon on the ship
         Shielded : Boolean      := False;
         --  Whether a shield stopped it
         Lance    : Boolean      := False;
         --  Whether it was that of a weapon against walls
      end record;

   type Shot_Array is array (Flock.Ships.Weapon_Index) of Shot_Type;

   type Boid_Type is
      record
         Id         : Boid_Id;
         Team       : Team_Id           := 1;
         Wing       : Natural           := 0;
         --  The ships of a team with the same design have the same one, and
         --  fly together. What a ship launches is in the wing of that ship.
         Mass       : Positive_Real     := 1.0;
         Max_Thrust : Non_Negative_Real := 0.0;
         Radius     : Non_Negative_Real := 0.0;
         Drag_Area  : Non_Negative_Real := 0.0;
         --  Drag coefficient * cross-sectional area, m^2
         Senses     : Senses_Type;
         Position   : Flock.Vectors.Vector_3;
         Velocity   : Flock.Vectors.Vector_3;
         Flight     : Flight_Model      := Free;
         Ship       : Flock.Ships.Performance_Type;
         --  What its ship can do. The world has the build of the ship.
         Condition  : Flock.Ships.Condition_Type := 0.0;
         --  How well the ship is
         Toughness  : Flock.Ships.Toughness_Type := [others => 0.0];
         Attitude   : Flock.Ships.Attitude_Type;
         Was_Facing : Flock.Ships.Attitude_Type;
         --  Attitude before the last step
         --  These five are only used for Ship_Flight
         Engine     : Non_Negative_Real := 0.0;
         --  Acceleration from the main engine during the last step, in
         --  m/s^2, for Newtonian flight
         Alarm      : Alarm_Level       := 0.0;
         Threat     : Flock.Vectors.Vector_3;
         --  How alarmed the boid is, and where it thinks the hunter is
         Rest       : Non_Negative_Real := 0.0;
         --  Seconds until a hunter that has caught something hunts again
         Low_On_Fuel : Boolean                := False;
         Coasting    : Boolean                := False;
         Burn        : Flock.Vectors.Vector_3;
         Arrive_At   : Real                   := Never;
         Plan_At     : Real                   := Never;
         --  Whether its pilot has decided to save fuel, and has a plan to
         --  reach its haven by mostly coasting. If so, by how much its
         --  velocity still has to change now, and when it will be there. If
         --  there is no plan, or it is going well, when to look again.

         --  The rest is only for fighters. Ids are zero if there is none.
         Reloads    : Reload_Array      := [others => 0.0];
         --  Seconds until each of its weapons can fire again
         Target     : Boid_Id'Base      := 0;
         Target_At  : Real              := Never;
         --  When it chose this target
         Retreating : Boolean           := False;
         Hiding     : Boolean           := False;
         --  Whether it rolls to put one of its bands between itself and its
         --  enemies
         Last_Hit   : Real              := Never;
         Hit_By     : Boid_Id'Base      := 0;
         Hit_From   : Flock.Vectors.Vector_3;
         --  When it was last hit, by which boid, and from where
         Last_Shot  : Real              := Never;
         --  When it last fired any weapon
         Shots      : Shot_Array;
         --  The last shot of each weapon
         Drones     : Natural           := 0;
         Launch_In  : Non_Negative_Real := 0.0;
         --  Thargons that it can still launch, and seconds until the next
         Home       : Boid_Id'Base      := 0;
         Returning  : Boolean           := False;
         Idle       : Non_Negative_Real := 0.0;
         --  The carrier of a fighter that was launched from one, whether it
         --  is on its way back there, and seconds since it had a target
         Missiles   : Natural           := 0;
         Missile_In : Non_Negative_Real := 0.0;
         --  Missiles left, and seconds until it can launch another
         Pods       : Flock.Ships.Pod_Set := [others => False];
         Pod_In     : Non_Negative_Real := 0.0;
         --  Missile pods that it still tows, and seconds until it can launch
         --  what is in the next one
         ECM_In     : Non_Negative_Real := 0.0;
         --  Seconds until it can use its ECM again
         Inert      : Boolean           := False;
         --  A thargon without a mothership, or a ship that has lost all its
         --  computers. It does nothing, and is left alone.
      end record;

   function Heading (Boid : Boid_Type) return Flock.Vectors.Vector_3
   is (case Boid.Flight is
          when Free        => Boid.Velocity,
          when Ship_Flight => Boid.Attitude.Forward);
   --  The direction that Boid faces, of any length. Zero for a free boid
   --  that is not moving.

   function Girth (Boid : Boid_Type) return Non_Negative_Real
   is (if Flock.Ships.Is_Large (Boid.Ship) then Boid.Ship.Girth
       else Boid.Radius);
   --  How far its hull is from its keel

   function Keel (Boid : Boid_Type) return Flock.Vectors.Segment_Type;
   --  The line that a large ship is built around. For all other boids this
   --  is only their position.

   function Nearest_Point
     (Boid : Boid_Type;
      To   : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3;
   --  The point on the keel of Boid that is nearest To this position. This is
   --  where to aim.

   function Face_Shown
     (Boid : Boid_Type;
      To   : Flock.Vectors.Vector_3)
      return Flock.Ships.Ship_Face;
   --  Which face of Boid can be seen from the position To

   function Shows_Band
     (Boid : Boid_Type;
      To   : Flock.Vectors.Vector_3)
      return Boolean
   is (Boid.Ship.Has_Bands
       and then Face_Shown (Boid, To) in Flock.Ships.Band_Face);
   --  Whether a band stops everything that is fired at Boid from there

   function Offset
     (From, To : Boid_Type)
      return Flock.Vectors.Vector_3;
   --  The shortest way from one keel to the other. The gap between the hulls
   --  is this long, less the Girth of both.

   function Closest_Offset
     (From, To   : Boid_Type;
      Look_Ahead : Non_Negative_Real)
      return Flock.Vectors.Vector_3;
   --  The way, now, between the points of both keels that will come closest
   --  to each other within Look_Ahead seconds, if neither boid turns or
   --  changes its velocity

   function Top_Speed (Boid : Boid_Type) return Non_Negative_Real
   with Pre => Boid.Flight in Ship_Flight;
   --  How fast a pilot would take its ship. For Classic flight that is the
   --  maximum speed. Newtonian flight has none, so there it is the speed from
   --  which the main engine can stop the ship soon enough (see
   --  Flock.Ships.Braking_Speed).

   function Reaction_Time (Boid : Boid_Type) return Non_Negative_Real;
   --  Seconds before Boid can steer away from danger. A ship with Newtonian
   --  flight has to point its engine sideways first, which is a quarter
   --  turn. The others react at once.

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
      Build  : Flock.Builds.Build_Interface'Class;
      Flight : Ship_Flight := Classic);
   --  Put Boid in a ship of this build, facing the way it moves. It gets the
   --  size of the ship, and all of its thargons and missiles. It keeps its
   --  velocity, within the limits of a Classic ship.

   procedure Update_Ship
     (Boid  : in out Boid_Type;
      Build : Flock.Builds.Build_Interface'Class);
   --  Take over the performance and condition of the ship from its build,
   --  after something has changed there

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
      Time_Step : Positive_Real;
      Aim       : Flock.Vectors.Vector_3 := Flock.Vectors.Zero)
   with Pre => Boid.Flight = Classic;
   --  Advance Boid by Time_Step seconds in its ship, coming as close to the
   --  effect of Force as the ship can. Force is limited to Max_Thrust. Aim is
   --  where to point the ship if that does not get in the way, or Zero.

   procedure Fly_Newtonian
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real;
      Aim       : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Roll      : Real := 0.0;
      Urgent    : Boolean := False)
   with Pre => Boid.Flight = Newtonian;
   --  The same for Newtonian flight, where gravity matters too. Roll is how
   --  far to roll, which does not get in the way of anything else. If Urgent
   --  is True, only staying up matters more than Aim.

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
