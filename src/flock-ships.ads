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

   type Ship_Type is
      record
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

   function Team_Ship (Team : Team_Id) return Ship_Type;
   --  The ship that the viewer shows for Team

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
      Time_Step    : Positive_Real)
      return Controls_Type;
   --  The controls that bring the ship as close as they can to the wanted
   --  Acceleration. It rolls to bring the way it wants to go into line with
   --  its pitch, pitches towards it, and slows down if it is far off course.

   procedure Fly
     (Ship      : Ship_Type;
      Attitude  : in out Attitude_Type;
      Speed     : in out Non_Negative_Real;
      Controls  : Controls_Type;
      Time_Step : Positive_Real);
   --  Move towards what Controls asks for, as far as Ship can in one step

private

   function From_Oolite
     (Reach, Speed, Thrust, Roll, Pitch : Positive_Real)
      return Ship_Type
   is (Radius             => Reach / Scale,
       Min_Speed          => 0.0,
       Max_Speed          => Speed / Scale,
       Acceleration       => 5.0 * Thrust / Scale,
       Max_Roll_Rate      => Roll,
       Max_Pitch_Rate     => Pitch,
       Roll_Acceleration  => 2.0 * Roll,
       Pitch_Acceleration => 2.0 * Pitch,
       Max_Yaw_Rate       => Pitch,
       Yaw_Acceleration   => 2.0 * Pitch);
   --  Reach is the distance from the centre of Oolite's model to its furthest
   --  point. The other arguments are max_flight_speed, thrust,
   --  max_flight_roll and max_flight_pitch from Oolite's shipdata.plist. As
   --  in Oolite, acceleration is five times thrust, and the player's ship
   --  takes half a second to reach its full turn rate.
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
                      From_Oolite (72.70, 350.0, 32.0, 2.0, 1.0);
   Fer_De_Lance   : constant Ship_Type :=
                      From_Oolite (47.75, 300.0, 36.0, 3.6, 1.0);
   Viper          : constant Ship_Type :=
                      From_Oolite (35.06, 320.0, 32.0, 2.8, 1.8);
   Thargoid       : constant Ship_Type :=
                      From_Oolite (86.15, 500.0, 50.0, 2.0, 1.0);

   function Team_Ship (Team : Team_Id) return Ship_Type
   is (case Team mod 4 is
          when 1      => Cobra_Mark_III,
          when 2      => Fer_De_Lance,
          when 3      => Viper,
          when others => Thargoid);

end Flock.Ships;
