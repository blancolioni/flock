with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Missiles is

   use Flock.Vectors;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   function Turn_Towards
     (From, To : Vector_3;
      Limit    : Positive_Real)
      return Vector_3;
   --  Turn the unit vector From towards the unit vector To, by at most Limit
   --  radians

   ------------
   -- Damage --
   ------------

   function Damage
     (Gap     : Real;
      Closing : Real)
      return Non_Negative_Real
   is
      At_Centre : constant Real :=
                    Blast_Damage + Blast_Bias * Real'Min (Closing, 40.0);
      --  Oolite has the same limit, which is 1000 m/s there
      Result    : constant Real :=
                    At_Centre / Real'Max (1.0, Gap / Blast_Radius) ** 2;
   begin
      return (if Result < 1.0 then 0.0 else Result);
   end Damage;

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Missile         : in out Missile_Type;
      Target_Position : Flock.Vectors.Vector_3;
      Target_Velocity : Flock.Vectors.Vector_3;
      Time_Step       : Positive_Real)
   is
      Offset : constant Vector_3 := Target_Position - Missile.Position;
      Way    : constant Vector_3 := Normalise (Offset);
      Aside  : constant Vector_3 :=
                 Missile.Swing - Way * Dot (Missile.Swing, Way);
      --  This gets shorter as it gets around the target
      Wanted : constant Vector_3 :=
                 Normalise
                   (Offset + Target_Velocity * (Norm (Offset) / Max_Speed)
                    + Aside * Norm (Offset));
   begin
      if Wanted /= Zero then
         Missile.Direction :=
           Turn_Towards (Missile.Direction, Wanted, Turn_Rate * Time_Step);
      end if;
      Missile.Speed :=
        Real'Min (Missile.Speed + Acceleration * Time_Step, Max_Speed);
      Missile.Position := @ + Velocity (Missile) * Time_Step;
      Missile.Flown := @ + Missile.Speed * Time_Step;
   end Fly;

   ------------------
   -- Turn_Towards --
   ------------------

   function Turn_Towards
     (From, To : Vector_3;
      Limit    : Positive_Real)
      return Vector_3
   is
      Along  : constant Real := Dot (From, To);
      Across : constant Vector_3 := To - From * Along;
      Side   : constant Vector_3 :=
                 (if Norm (Across) > 1.0E-9 then Normalise (Across)
                  else Any_Perpendicular (From));
      Angle  : constant Real :=
                 Real_Functions.Arctan (Y => Norm (Across), X => Along);
   begin
      return
        (if Angle <= Limit then To
         else Normalise (From * Real_Functions.Cos (Limit)
                         + Side * Real_Functions.Sin (Limit)));
   end Turn_Towards;

end Flock.Missiles;
