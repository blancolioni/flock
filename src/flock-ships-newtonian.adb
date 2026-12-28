with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Ships.Newtonian is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   Small_Push : constant := 0.3;
   --  The pilot does not turn for an acceleration below this, in m/s^2.
   --  Otherwise ships in a settled flock would never stop turning.

   Firing_Angle : constant := 1.0;
   --  The engine stays off while the ship points further than this from
   --  where it wants to go, in radians. Firing would mostly push it aside.

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Ship      : Ship_Type;
      Attitude  : in out Attitude_Type;
      Controls  : Controls_Type;
      Thrust    : out Non_Negative_Real;
      Time_Step : Positive_Real)
   is
   begin
      Turn (Ship, Attitude,
            Roll_Rate  => Controls.Roll_Rate,
            Pitch_Rate => Controls.Pitch_Rate,
            Yaw_Rate   => Controls.Yaw_Rate,
            Time_Step  => Time_Step);
      Thrust := Real'Min (Controls.Thrust, Ship.Acceleration);
   end Fly;

   -----------
   -- Steer --
   -----------

   function Steer
     (Ship         : Ship_Type;
      Attitude     : Attitude_Type;
      Acceleration : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real)
      return Controls_Type
   is
      --  Acceleration as the pilot sees it
      Ahead  : constant Real := Dot (Acceleration, Attitude.Forward);
      Above  : constant Real := Dot (Acceleration, Attitude.Up);
      Beside : constant Real := Dot (Acceleration, Right (Attitude));
      Across : constant Real := Norm ((Above, Beside, 0.0));

      Off_Course : Real := 0.0;
      Pitch, Yaw : Real := 0.0;
      --  Angles to turn through
   begin
      if Norm (Acceleration) < Small_Push then
         return (others => 0.0);
      elsif Across > 0.0 then
         Off_Course := Real_Functions.Arctan (Y => Across, X => Ahead);
         Pitch := Off_Course * Above / Across;
         Yaw := Off_Course * Beside / Across;
      elsif Ahead < 0.0 then
         Off_Course := Ada.Numerics.Pi;
         Pitch := Off_Course;
      end if;

      return
        (Thrust     => (if Off_Course < Firing_Angle then Ahead else 0.0),
         Roll_Rate  => 0.0,
         Pitch_Rate =>
           Rate_To_Turn (Pitch, Ship.Pitch_Acceleration, Time_Step),
         Yaw_Rate   =>
           Rate_To_Turn (Yaw, Ship.Yaw_Acceleration, Time_Step));
   end Steer;

end Flock.Ships.Newtonian;
