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
      Kind_Thargon);

   type Laser_Type is
      record
         Reach    : Positive_Real;
         Damage   : Non_Negative_Real;
         --  Energy that a shot takes from the ship that it hits
         Interval : Positive_Real;
         --  Seconds between shots
         Turret   : Boolean := False;
         --  Whether it fires in any direction, and not only forwards
      end record;

   --  From Oolite's equipment.plist

   Beam_Laser     : constant Laser_Type :=
                      (Reach    => 15_000.0 / Laser_Scale,
                       Damage   => 6.0,
                       Interval => 0.1,
                       Turret   => False);
   Pulse_Laser    : constant Laser_Type :=
                      (Reach    => 12_500.0 / Laser_Scale,
                       Damage   => 15.0,
                       Interval => 0.5,
                       Turret   => False);
   Thargoid_Laser : constant Laser_Type :=
                      (Reach    => 17_500.0 / Laser_Scale,
                       Damage   => 12.5,
                       Interval => 1.0,
                       Turret   => True);

   type Ship_Type is
      record
         Kind               : Ship_Kind;
         Radius             : Positive_Real;
         --  Of the sphere that just holds the whole ship
         Min_Speed          : Non_Negative_Real := 0.0;
         Max_Speed          : Positive_Real;
         Acceleration       : Positive_Real;
         Max_Roll_Rate      : Positive_Real;
         Max_Pitch_Rate     : Positive_Real;
         Roll_Acceleration  : Positive_Real;
         Pitch_Acceleration : Positive_Real;
         Max_Yaw_Rate       : Positive_Real;
         Yaw_Acceleration   : Positive_Real;
         --  Only for Newtonian flight, which ignores the limits on speed
         Max_Energy         : Positive_Real;
         Recharge_Rate      : Non_Negative_Real;
         --  Energy that comes back each second
         Laser              : Laser_Type;
         Drones             : Natural := 0;
         --  How many thargons it carries
         Missiles           : Natural := 0;
         ECM_Share          : Non_Negative_Real := 0.0;
         --  The share of these ships that have ECM, which destroys missiles
      end record;
   --  The limits of a ship, in metres, radians and seconds. It can roll and
   --  pitch equally well both ways, and slow down as hard as it speeds up.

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

   Cobra_Mark_III : constant Ship_Type;
   Fer_De_Lance   : constant Ship_Type;
   Viper          : constant Ship_Type;
   Thargoid       : constant Ship_Type;
   Thargon        : constant Ship_Type;
   --  A robot that a Thargoid launches

   Launch_Interval : constant := 1.5;
   --  Seconds between launches from one ship

   function Is_Mothership (Ship : Ship_Type) return Boolean
   is (Ship.Drones > 0);

   function Has_ECM
     (Ship : Ship_Type;
      Id   : Boid_Id)
      return Boolean
   is (Real (Id mod 20) < 20.0 * Ship.ECM_Share);
   --  Whether the ship of this boid is one of those with ECM

   function Is_Drone (Ship : Ship_Type) return Boolean
   is (Ship.Kind = Kind_Thargon);

   function Ship (Kind : Ship_Kind) return Ship_Type;

   function Team_Ship (Team : Team_Id) return Ship_Type;
   --  The ship that Team flies unless it is given another

   function Right
     (Attitude : Attitude_Type)
      return Flock.Vectors.Vector_3
   is (Flock.Vectors.Cross (Attitude.Forward, Attitude.Up));

   function Level
     (Direction : Flock.Vectors.Vector_3)
      return Attitude_Type;
   --  Point in Direction, with +Y as far up as it can be. If Direction is
   --  Zero, point along +X.

   function Steer
     (Ship         : Ship_Type;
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
     (Ship      : Ship_Type;
      Attitude  : in out Attitude_Type;
      Speed     : in out Non_Negative_Real;
      Controls  : Controls_Type;
      Time_Step : Positive_Real);
   --  Move towards what Controls asks for, as far as Ship can in one step

private

   function From_Oolite
     (Kind                              : Ship_Kind;
      Reach, Speed, Thrust, Roll, Pitch : Positive_Real;
      Energy, Recharge                  : Positive_Real;
      Laser                             : Laser_Type;
      Drones                            : Natural := 0;
      Missiles                          : Natural := 0;
      ECM_Share                         : Non_Negative_Real := 0.0)
      return Ship_Type
   is (Kind               => Kind,
       Radius             => Reach / Scale,
       Min_Speed          => 0.0,
       Max_Speed          => Speed / Scale,
       Acceleration       => 5.0 * Thrust / Scale,
       Max_Roll_Rate      => Roll,
       Max_Pitch_Rate     => Pitch,
       Roll_Acceleration  => 2.0 * Roll,
       Pitch_Acceleration => 2.0 * Pitch,
       Max_Yaw_Rate       => Pitch,
       Yaw_Acceleration   => 2.0 * Pitch,
       Max_Energy         => Energy,
       Recharge_Rate      => Recharge,
       Laser              => Laser,
       Drones             => Drones,
       Missiles           => Missiles,
       ECM_Share          => ECM_Share);
   --  Reach is the distance from the centre of Oolite's model to its furthest
   --  point. The other arguments are max_flight_speed, thrust,
   --  max_flight_roll, max_flight_pitch, max_energy, energy_recharge_rate,
   --  forward_weapon_type, missiles (which are the thargons of a Thargoid)
   --  and has_ecm from Oolite's shipdata.plist. As in Oolite, acceleration is
   --  five times thrust, and the player's ship takes half a second to reach
   --  its full turn rate.
   --  None of these ships has its own limit for yaw, and Oolite then uses
   --  the one for pitch.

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
      Acceleration : Positive_Real;
      Time_Step    : Positive_Real)
      return Real;
   --  The fastest rate from which a ship can still stop after turning
   --  through Angle

   procedure Turn
     (Ship       : Ship_Type;
      Attitude   : in out Attitude_Type;
      Roll_Rate  : Real;
      Pitch_Rate : Real;
      Yaw_Rate   : Real;
      Time_Step  : Positive_Real);
   --  Turn for one step, changing towards these rates as fast as Ship can

   Cobra_Mark_III : constant Ship_Type :=
                      From_Oolite
                        (Kind_Cobra, 72.70, 350.0, 32.0, 2.0, 1.0,
                         256.0, 4.0, Beam_Laser,
                         Missiles => 3, ECM_Share => 0.15);
   Fer_De_Lance   : constant Ship_Type :=
                      From_Oolite
                        (Kind_Fer_De_Lance, 47.75, 300.0, 36.0, 3.6, 1.0,
                         150.0, 4.5, Beam_Laser,
                         Missiles => 2, ECM_Share => 1.0);
   Viper          : constant Ship_Type :=
                      From_Oolite
                        (Kind_Viper, 35.06, 320.0, 32.0, 2.8, 1.8,
                         180.0, 4.0, Beam_Laser,
                         Missiles => 1, ECM_Share => 1.0);
   Thargoid       : constant Ship_Type :=
                      From_Oolite
                        (Kind_Thargoid, 86.15, 500.0, 50.0, 2.0, 1.0,
                         600.0, 4.0, Thargoid_Laser,
                         Drones => 5, ECM_Share => 1.0);
   Thargon        : constant Ship_Type :=
                      From_Oolite
                        (Kind_Thargon, 22.18, 450.0, 40.0, 2.0, 1.0,
                         150.0, 3.0, Pulse_Laser);

   function Ship (Kind : Ship_Kind) return Ship_Type
   is (case Kind is
          when Kind_Cobra        => Cobra_Mark_III,
          when Kind_Fer_De_Lance => Fer_De_Lance,
          when Kind_Viper        => Viper,
          when Kind_Thargoid     => Thargoid,
          when Kind_Thargon      => Thargon);

   function Team_Ship (Team : Team_Id) return Ship_Type
   is (case Team mod 4 is
          when 1      => Cobra_Mark_III,
          when 2      => Fer_De_Lance,
          when 3      => Viper,
          when others => Thargoid);

end Flock.Ships;
