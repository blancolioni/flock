package Flock.Ships.Newtonian is

   --  Flight with real physics. The main engine only pushes forwards, and
   --  manoeuvring thrusters turn the ship on three axes. Its velocity does
   --  not depend on where it points, and it has no maximum speed.

   type Controls_Type is
      record
         Thrust     : Non_Negative_Real;
         --  Acceleration from the main engine, in m/s^2
         Roll_Rate  : Real;
         Pitch_Rate : Real;
         Yaw_Rate   : Real;
      end record;

   function Steer
     (Ship         : Performance_Type;
      Attitude     : Attitude_Type;
      Acceleration : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real;
      Aim          : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Roll         : Real := 0.0;
      Urgent       : Boolean := False)
      return Controls_Type;
   --  The controls that bring the ship as close as they can to the wanted
   --  Acceleration. It pitches and yaws until it points that way, and fires
   --  its engine as far as that already helps. It does not need to roll, and
   --  coasts if it wants very little.
   --  Aim is a unit vector in the direction to point at, or Zero. The ship
   --  points there, and only uses its engine as far as that helps, unless it
   --  has a more urgent need to go elsewhere. If Urgent is True, nothing is
   --  more urgent than Aim. Roll is the angle to roll
   --  through at the same time, to the right if it is positive.

   procedure Fly
     (Ship      : Performance_Type;
      Attitude  : in out Attitude_Type;
      Controls  : Controls_Type;
      Thrust    : out Non_Negative_Real;
      Time_Step : Positive_Real);
   --  Turn for one step, as far as Ship can. Thrust is the acceleration that
   --  the engine gives during this step, in the new forward direction.

end Flock.Ships.Newtonian;
