with Flock.Vectors;

package Flock.Ships is

   --  Ships, and how to fly them as in classic Elite. There, a ship always
   --  moves the way it points. The pilot controls its speed, roll and pitch;
   --  there is no yaw. Gravity and air have no effect. For flight with real
   --  physics, see Flock.Ships.Newtonian.

   Scale : constant := 25.0;
   --  Sizes, speeds and accelerations are those of Oolite divided by this,
   --  to suit flocks that fly at about 10 m/s and 10 m apart. Turn rates are
   --  the same as in Oolite. Ships are therefore as large as they should be
   --  for their speed.

   Laser_Scale : constant := 100.0;
   --  The reach of lasers is divided by more than Scale. They would reach
   --  600 m otherwise, across a whole battle.

   type Ship_Kind is
     (Kind_Cobra, Kind_Fer_De_Lance, Kind_Viper, Kind_Thargoid,
      Kind_Thargon,
      Kind_Light_Fighter, Kind_Scout, Kind_Trader,
      Kind_Capital_Ship);

   type Ship_Face is (Bow, Stern, Left_Side, Right_Side, Top, Bottom);

   subtype Ship_End_Face is Ship_Face range Bow .. Stern;
   subtype Ship_Side     is Ship_Face range Left_Side .. Right_Side;
   subtype Band_Face     is Ship_Face range Top .. Bottom;
   --  Ships with bands have one above and one below them, and a wall on each
   --  side (see Flock.Builds.Bands, and Flock.Ships.Bands for where they are)

   End_Cosine : constant := 0.866;
   --  The bow and the stern are what is within this angle of straight ahead
   --  and behind. It is about 30 degrees.

   function Face_Toward
     (Direction : Flock.Vectors.Vector_3)
      return Ship_Face
   is (if Direction.X >= End_Cosine then Bow
       elsif Direction.X <= -End_Cosine then Stern
       elsif abs Direction.Y > abs Direction.Z
       then (if Direction.Y > 0.0 then Top else Bottom)
       elsif Direction.Z < 0.0 then Left_Side
       else Right_Side);
   --  The face of a ship that looks in Direction, a unit vector with forward
   --  as X, up as Y and right as Z

   function Outward (Face : Ship_Face) return Flock.Vectors.Vector_3
   is (case Face is
          when Bow        => (1.0, 0.0, 0.0),
          when Stern      => (-1.0, 0.0, 0.0),
          when Left_Side  => (0.0, 0.0, -1.0),
          when Right_Side => (0.0, 0.0, 1.0),
          when Top        => (0.0, 1.0, 0.0),
          when Bottom     => (0.0, -1.0, 0.0));
   --  The way that this face looks, in the same directions

   type Laser_Type is
      record
         Reach    : Positive_Real     := 1.0;
         Damage   : Non_Negative_Real := 0.0;
         --  Energy that a shot takes from the ship that it hits
         Interval : Positive_Real     := 1.0;
         --  Seconds between shots
         Turret   : Boolean           := False;
         --  Whether it fires in any direction, and not only forwards
         Mount    : Flock.Vectors.Vector_3;
         --  Which way a turret sticks out of the ship, as a unit vector with
         --  forward as X, up as Y and right as Z. The ship is in the way of
         --  shots to the other side. If this is Zero, it never is.
         Overlap  : Real              := 0.17;
         --  The sine of how far such a turret can point past the middle of
         --  the ship. This is about 10 degrees.
         Position : Flock.Vectors.Vector_3;
         --  Where it is, in the same directions, from the centre of the
         --  ship. On small ships this is only for show: they are so small
         --  compared with the reach of a laser that aim is taken from the
         --  centre.
         In_Bands : Boolean           := False;
         --  Whether the ship has bands, which stop its own shots too. A
         --  turret then only fires out of the face that it is mounted on.
         Point_Defence : Boolean      := False;
         --  Whether it only fires at missiles. The other weapons of the ship
         --  leave those to it.
         Missile_Aim   : Real range 0.0 .. 1.0 := 1.0;
         --  The chance that a shot hits a missile that it points at. Large
         --  guns are too slow to follow one.
         Breaks_Walls  : Boolean      := False;
         --  Whether it is a lance: it only fires at the walls of ships with
         --  bands, and empties the one that it hits
      end record;

   Good_Aim : constant := 0.5;

   function Follows_Missiles (Laser : Laser_Type) return Boolean
   is (Laser.Point_Defence or else Laser.Missile_Aim >= Good_Aim);
   --  Whether it is worth it to fire Laser at missiles

   Max_Weapons : constant := 32;

   type Weapon_Index is range 1 .. Max_Weapons;

   type Weapon_Array is array (Weapon_Index range <>) of Laser_Type;

   type Wall_Array is array (Ship_Side) of Real range 0.0 .. 1.0;

   type Tube_Array is array (Ship_Face) of Natural;

   type Performance_Type is
      record
         Kind               : Ship_Kind := Kind_Cobra;
         Radius             : Positive_Real := 1.0;
         --  Of the sphere that just holds the whole ship
         Keel               : Non_Negative_Real := 0.0;
         Girth              : Non_Negative_Real := 0.0;
         --  Only for large ships, which are too long to count as a sphere.
         --  Such a ship is all that is within Girth of a line that goes
         --  from its centre as far as Keel forwards and backwards.
         Min_Speed          : Non_Negative_Real := 0.0;
         Max_Speed          : Non_Negative_Real := 0.0;
         Acceleration       : Non_Negative_Real := 0.0;
         Max_Roll_Rate      : Non_Negative_Real := 0.0;
         Max_Pitch_Rate     : Non_Negative_Real := 0.0;
         Roll_Acceleration  : Non_Negative_Real := 0.0;
         Pitch_Acceleration : Non_Negative_Real := 0.0;
         Max_Yaw_Rate       : Non_Negative_Real := 0.0;
         Yaw_Acceleration   : Non_Negative_Real := 0.0;
         --  Only for Newtonian flight, which ignores the limits on speed
         Weapon_Count       : Weapon_Index'Base range 0 .. Max_Weapons := 0;
         Weapons            : Weapon_Array (Weapon_Index);
         --  Only the first Weapon_Count of these
         Sight              : Non_Negative_Real := Real'Last;
         --  How far away its sensors can find a target
         Carries_Drones     : Boolean := False;
         --  Whether it is built to launch thargons
         Hangar_Count       : Natural := 0;
         --  How many hangars it has that fighters can land in
         Has_Bands          : Boolean := False;
         Walls              : Wall_Array := [others => 0.0];
         --  Whether its bands work, and how full the walls between them are
         Mass               : Non_Negative_Real := 0.0;
         --  In tonnes. Only for ships that can tow missile pods.
         Fights_At          : Non_Negative_Real := 0.0;
         --  How far a ship with bands stays from its target. Zero is the
         --  usual distance.
         Tubes              : Tube_Array := [others => 0];
         --  How many missiles it can launch at once from each face. A ship
         --  without any of these launches one at a time.
      end record;
   --  What a ship can do as a whole, whatever it is made of (see
   --  Flock.Builds): its limits, in metres, radians and seconds. It can roll
   --  and pitch equally well both ways, and slow down as hard as it speeds
   --  up. Anything can be zero, for a ship where that does not work.

   subtype Condition_Type is Real range 0.0 .. 1.0;
   --  From a wreck to a ship as good as new

   type Ship_End is (Front, Back);

   type Toughness_Type is array (Ship_End) of Non_Negative_Real;
   --  About how much damage it takes to destroy a ship from each end, in the
   --  units of Laser_Type.Damage. Shields and armour can make one end tougher
   --  than the other.

   type Attitude_Type is
      record
         Forward    : Flock.Vectors.Vector_3 := (1.0, 0.0, 0.0);
         Up         : Flock.Vectors.Vector_3 := (0.0, 1.0, 0.0);
         Roll_Rate  : Real                   := 0.0;
         Pitch_Rate : Real                   := 0.0;
         Yaw_Rate   : Real                   := 0.0;
      end record;
   --  Forward and Up are unit vectors at right angles to each other. A
   --  positive roll or yaw is to the right, and a positive pitch is nose up.

   type Controls_Type is
      record
         Speed      : Non_Negative_Real;
         Roll_Rate  : Real;
         Pitch_Rate : Real;
      end record;
   --  What the pilot aims for in the next time step

   function Is_Large (Ship : Performance_Type) return Boolean
   is (Ship.Keel > 0.0);
   --  Large ships have a shape, and gunners that each choose a target. They
   --  do not dodge, and leave it to small ships to keep out of their way.

   function Gives_Way (Ship, To : Performance_Type) return Boolean
   is (not Is_Large (Ship) or else Is_Large (To));

   Launch_Interval : constant := 1.5;
   --  Seconds between launches from one ship, or from each of its hangars

   function Is_Mothership (Ship : Performance_Type) return Boolean
   is (Ship.Carries_Drones);

   function Reach (Ship : Performance_Type) return Non_Negative_Real;
   --  Of the weapon that reaches furthest, or zero if there is none

   function Must_Aim (Ship : Performance_Type) return Boolean
   is (for some I in 1 .. Ship.Weapon_Count => not Ship.Weapons (I).Turret);
   --  Whether the ship has to point at a target to use all of its weapons

   Braking_Distance : constant := 15.0;

   function Braking_Speed
     (Acceleration : Non_Negative_Real)
      return Non_Negative_Real;
   --  The speed from which this acceleration can stop a ship within
   --  Braking_Distance

   function Is_Drone (Ship : Performance_Type) return Boolean
   is (Ship.Kind = Kind_Thargon);

   function Right
     (Attitude : Attitude_Type)
      return Flock.Vectors.Vector_3
   is (Flock.Vectors.Cross (Attitude.Forward, Attitude.Up));

   function To_Ship
     (Attitude : Attitude_Type;
      V        : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is (Flock.Vectors.Dot (V, Attitude.Forward),
       Flock.Vectors.Dot (V, Attitude.Up),
       Flock.Vectors.Dot (V, Right (Attitude)));
   --  V in the directions of the ship, with forward as X, up as Y and right
   --  as Z

   function From_Ship
     (Attitude : Attitude_Type;
      V        : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is (Flock.Vectors."+"
         (Flock.Vectors."+"
            (Flock.Vectors."*" (Attitude.Forward, V.X),
             Flock.Vectors."*" (Attitude.Up, V.Y)),
          Flock.Vectors."*" (Right (Attitude), V.Z)));
   --  The other way round

   function Turret_Covers
     (Laser     : Laser_Type;
      Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Boolean;
   --  Whether Laser is a turret that can fire in Direction, a unit vector.
   --  A turret with a Mount covers its own half of the sky, and a little
   --  more.

   function Has_Turret_On
     (Ship      : Performance_Type;
      Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Boolean
   is (for some I in 1 .. Ship.Weapon_Count =>
         Turret_Covers (Ship.Weapons (I), Attitude, Direction));

   function End_Facing
     (Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Ship_End
   is (if Flock.Vectors.Dot (Attitude.Forward, Direction) >= 0.0
       then Front else Back);

   function Roll_To_Fire
     (Ship      : Performance_Type;
      Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3)
      return Real;
   --  How far to roll, to the right if positive, to bring as many turrets as
   --  possible to bear in Direction, a unit vector. This is the smallest
   --  angle that does so, to within a few degrees, and zero if it does not
   --  help.

   function Time_To_Turn
     (Ship  : Performance_Type;
      Angle : Non_Negative_Real)
      return Non_Negative_Real;
   --  Seconds that a ship at rest takes to pitch or yaw through Angle and
   --  stop there, whichever of the two is slower. This is at most
   --  Longest_Turn, also if it cannot turn at all.

   Longest_Turn : constant := 60.0;

   function Roll_To_Show
     (Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3;
      Side      : Ship_Side)
      return Real;
   --  How far to roll, to the right if positive, to turn Side to Direction
   --  as far as rolling can

   function Broadside_On
     (Attitude  : Attitude_Type;
      Direction : Flock.Vectors.Vector_3;
      Near      : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3;
   --  Where to point the bow, as a unit vector, so that Direction is square
   --  to the length of the ship. This is as close to Near as that can be, or
   --  to where the bow points now if Near is no help.

   function Has_Lance (Ship : Performance_Type) return Boolean
   is (for some I in 1 .. Ship.Weapon_Count => Ship.Weapons (I).Breaks_Walls);

   Max_Pods : constant := 20;

   subtype Pod_Index is Positive range 1 .. Max_Pods;

   type Pod_Set is array (Pod_Index) of Boolean;
   --  Which missile pods a ship still tows

   function Count (Pods : Pod_Set) return Natural
   is ([for Pod of Pods => (if Pod then 1 else 0)]'Reduce ("+", 0));

   Pod_Mass : constant := 100.0;
   --  In tonnes, with its missiles

   function Pod_Place
     (Ship  : Performance_Type;
      Index : Pod_Index)
      return Flock.Vectors.Vector_3
   is (-(Ship.Radius + 8.0 + 6.0 * Real ((Index - 1) / 2)), 0.0,
       (if Index mod 2 = 1 then -4.0 else 4.0));
   --  Where a ship tows this missile pod: two by two behind its stern, in the
   --  directions of the ship. The viewer draws them there too.

   function Launches_Salvos (Ship : Performance_Type) return Boolean
   is (for some Count of Ship.Tubes => Count > 0);

   function Level
     (Direction : Flock.Vectors.Vector_3)
      return Attitude_Type;
   --  Point in Direction, with +Y as far up as it can be. If Direction is
   --  Zero, point along +X.

   function Steer
     (Ship         : Performance_Type;
      Attitude     : Attitude_Type;
      Speed        : Non_Negative_Real;
      Acceleration : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real;
      Aim          : Flock.Vectors.Vector_3 := Flock.Vectors.Zero)
      return Controls_Type;
   --  The controls that bring the ship as close as they can to the wanted
   --  Acceleration. It rolls to bring the way it wants to go into line with
   --  its pitch, pitches towards it, and slows down if it is far off course.
   --  Aim is a unit vector in the direction to point at, or Zero. The ship
   --  points there exactly, and faster than it would otherwise turn, unless
   --  it has a more urgent need to go elsewhere.

   procedure Fly
     (Ship      : Performance_Type;
      Attitude  : in out Attitude_Type;
      Speed     : in out Non_Negative_Real;
      Controls  : Controls_Type;
      Time_Step : Positive_Real);
   --  Move towards what Controls asks for, as far as Ship can in one step

private

   function Limit
     (Value   : Real;
      Maximum : Non_Negative_Real)
      return Real
   is (Real'Max (-Maximum, Real'Min (Value, Maximum)));

   function Approach
     (From, To : Real;
      Change   : Non_Negative_Real)
      return Real
   is (From + Limit (To - From, Change));

   function Rate_To_Turn
     (Angle        : Real;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real)
      return Real;
   --  The fastest rate from which a ship can still stop after turning
   --  through Angle

   procedure Turn
     (Ship       : Performance_Type;
      Attitude   : in out Attitude_Type;
      Roll_Rate  : Real;
      Pitch_Rate : Real;
      Yaw_Rate   : Real;
      Time_Step  : Positive_Real);
   --  Turn for one step, changing towards these rates as fast as Ship can

end Flock.Ships;
