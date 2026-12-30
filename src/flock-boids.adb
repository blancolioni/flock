with Ada.Numerics.Generic_Elementary_Functions;

with Flock.Ships.Newtonian;

package body Flock.Boids is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   ----------------
   -- Apply_Drag --
   ----------------

   procedure Apply_Drag
     (Boid         : in out Boid_Type;
      Air_Density  : Non_Negative_Real;
      Air_Velocity : Flock.Vectors.Vector_3;
      Time_Step    : Positive_Real)
   is
      use Flock.Vectors;
      Relative : constant Vector_3 := Boid.Velocity - Air_Velocity;
      Slowing  : constant Non_Negative_Real :=
                   0.5 * Air_Density * Boid.Drag_Area * Norm (Relative)
                   * Time_Step / Boid.Mass;
   begin
      Boid.Velocity := Air_Velocity + Relative / (1.0 + Slowing);
   end Apply_Drag;

   -----------
   -- Board --
   -----------

   procedure Board
     (Boid   : in out Boid_Type;
      Build  : Flock.Builds.Build_Interface'Class;
      Flight : Ship_Flight := Classic)
   is
      use Flock.Vectors;
      Ship  : constant Flock.Ships.Performance_Type := Build.Performance;
      Speed : constant Real :=
                Real'Max (Ship.Min_Speed,
                          Real'Min (Norm (Boid.Velocity), Ship.Max_Speed));
   begin
      Boid.Flight := Flight;
      Update_Ship (Boid, Build);
      Boid.Drones := Build.Drones;
      Boid.Missiles := Build.Missiles;
      Boid.Attitude := Flock.Ships.Level (Boid.Velocity);
      if Flight = Classic then
         Boid.Velocity := Boid.Attitude.Forward * Speed;
      end if;
   end Board;

   -------------
   -- Can_See --
   -------------

   function Can_See
     (Boid   : Boid_Type;
      Offset : Flock.Vectors.Vector_3)
      return Boolean
   is
      use Flock.Vectors;
      Facing : constant Vector_3 := Heading (Boid);
   begin
      return Facing = Zero
        or else Boid.Senses.Field_Of_View >= Full_Circle
        or else Dot (Offset, Facing)
                >= View_Cosine (Boid.Senses) * Norm (Offset) * Norm (Facing);
   end Can_See;

   --------------------
   -- Closest_Offset --
   --------------------

   function Closest_Offset
     (From, To   : Boid_Type;
      Look_Ahead : Non_Negative_Real)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;

      Moments : constant := 8;
      Best    : Vector_3 := Offset (From, To);
   begin
      if Flock.Ships.Is_Large (From.Ship)
        or else Flock.Ships.Is_Large (To.Ship)
      then
         declare
            Closing : constant Vector_3 := To.Velocity - From.Velocity;
            Least   : Real := Norm (Best);
         begin
            for I in 1 .. Moments loop
               declare
                  Moved : constant Vector_3 :=
                            Closing
                            * (Look_Ahead * Real (I) / Real (Moments));
                  Other : constant Segment_Type := Keel (To);
                  Line  : constant Segment_Type :=
                            Shortest_Between
                              (Keel (From),
                               (Other.Start + Moved, Other.Finish + Moved));
                  Way   : constant Vector_3 := Line.Finish - Line.Start;
               begin
                  if Norm (Way) < Least then
                     Least := Norm (Way);
                     Best := Way - Moved;
                  end if;
               end;
            end loop;
         end;
      end if;
      return Best;
   end Closest_Offset;

   ----------------
   -- Face_Shown --
   ----------------

   function Face_Shown
     (Boid : Boid_Type;
      To   : Flock.Vectors.Vector_3)
      return Flock.Ships.Ship_Face
   is (Flock.Ships.Face_Toward
         (Flock.Ships.To_Ship
            (Boid.Attitude,
             Flock.Vectors.Normalise
               (Flock.Vectors."-" (To, Nearest_Point (Boid, To))))));

   ---------
   -- Fly --
   ---------

   procedure Fly
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real;
      Aim       : Flock.Vectors.Vector_3 := Flock.Vectors.Zero)
   is
      use Flock.Vectors;
      Speed : Non_Negative_Real := Norm (Boid.Velocity);
   begin
      Flock.Ships.Fly
        (Ship      => Boid.Ship,
         Attitude  => Boid.Attitude,
         Speed     => Speed,
         Controls  =>
           Flock.Ships.Steer
             (Ship         => Boid.Ship,
              Attitude     => Boid.Attitude,
              Speed        => Speed,
              Acceleration => Clamp (Force, Boid.Max_Thrust) / Boid.Mass,
              Time_Step    => Time_Step,
              Aim          => Aim),
         Time_Step => Time_Step);
      Boid.Velocity := Boid.Attitude.Forward * Speed;
      Boid.Position := @ + Boid.Velocity * Time_Step;
   end Fly;

   -------------------
   -- Fly_Newtonian --
   -------------------

   procedure Fly_Newtonian
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real;
      Aim       : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Roll      : Real := 0.0;
      Urgent    : Boolean := False)
   is
      use Flock.Vectors;

      Wanted : constant Vector_3 := Clamp (Force, Boid.Max_Thrust) / Boid.Mass;

      Most_Sinking : constant := 0.1;
      --  A large ship only aims if that costs less than this share of its
      --  acceleration in lift

      function Can_Aim return Boolean
      is (not Flock.Ships.Is_Large (Boid.Ship)
          or else Dot (Wanted - Aim * Real'Max (0.0, Dot (Wanted, Aim)),
                       -Normalise (Gravity))
                  <= Most_Sinking * Boid.Ship.Acceleration);
   begin
      Flock.Ships.Newtonian.Fly
        (Ship      => Boid.Ship,
         Attitude  => Boid.Attitude,
         Controls  =>
           Flock.Ships.Newtonian.Steer
             (Ship         => Boid.Ship,
              Attitude     => Boid.Attitude,
              Acceleration => Wanted,
              Time_Step    => Time_Step,
              Aim          => (if Can_Aim then Aim else Zero),
              Roll         => Roll,
              Urgent       => Urgent),
         Thrust    => Boid.Engine,
         Time_Step => Time_Step);
      Update
        (Boid,
         Force     => Boid.Attitude.Forward * (Boid.Engine * Boid.Mass),
         Gravity   => Gravity,
         Time_Step => Time_Step);
   end Fly_Newtonian;

   ----------
   -- Keel --
   ----------

   function Keel (Boid : Boid_Type) return Flock.Vectors.Segment_Type is
      use Flock.Vectors;
      Half : constant Vector_3 := Boid.Attitude.Forward * Boid.Ship.Keel;
   begin
      return
        (if Flock.Ships.Is_Large (Boid.Ship)
         then (Boid.Position - Half, Boid.Position + Half)
         else (Boid.Position, Boid.Position));
   end Keel;

   -------------------
   -- Nearest_Point --
   -------------------

   function Nearest_Point
     (Boid : Boid_Type;
      To   : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is (if Flock.Ships.Is_Large (Boid.Ship)
       then Flock.Vectors.Shortest_Between (Keel (Boid), (To, To)).Start
       else Boid.Position);

   ------------
   -- Offset --
   ------------

   function Offset
     (From, To : Boid_Type)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;
   begin
      if Flock.Ships.Is_Large (From.Ship)
        or else Flock.Ships.Is_Large (To.Ship)
      then
         declare
            Line : constant Segment_Type :=
                     Shortest_Between (Keel (From), Keel (To));
         begin
            return Line.Finish - Line.Start;
         end;
      else
         return To.Position - From.Position;
      end if;
   end Offset;

   -------------------
   -- Reaction_Time --
   -------------------

   function Reaction_Time (Boid : Boid_Type) return Non_Negative_Real
   is (case Boid.Flight is
          when Free | Classic => 0.0,
          when Newtonian      =>
             Flock.Ships.Time_To_Turn (Boid.Ship, Full_Circle / 4.0));

   ---------------
   -- Top_Speed --
   ---------------

   function Top_Speed (Boid : Boid_Type) return Non_Negative_Real
   is (case Ship_Flight'(Boid.Flight) is
          when Classic   => Boid.Ship.Max_Speed,
          when Newtonian =>
             Flock.Ships.Braking_Speed (Boid.Ship.Acceleration));

   ------------
   -- Update --
   ------------

   procedure Update
     (Boid      : in out Boid_Type;
      Force     : Flock.Vectors.Vector_3;
      Gravity   : Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;
      Thrust : constant Vector_3 := Clamp (Force, Boid.Max_Thrust);
   begin
      --  The new velocity must be used to update the position: this is what
      --  keeps orbits from gaining energy.
      Boid.Velocity := @ + (Gravity + Thrust / Boid.Mass) * Time_Step;
      Boid.Position := @ + Boid.Velocity * Time_Step;
   end Update;

   -----------------
   -- Update_Ship --
   -----------------

   procedure Update_Ship
     (Boid  : in out Boid_Type;
      Build : Flock.Builds.Build_Interface'Class)
   is
   begin
      Boid.Ship := Build.Performance;
      if Boid.Ship.Mass > 0.0 then
         Boid.Ship.Acceleration :=
           @ * Boid.Ship.Mass
             / (Boid.Ship.Mass
                + Real (Flock.Ships.Count (Boid.Pods)) * Flock.Ships.Pod_Mass);
      end if;
      Boid.Condition := Build.Condition;
      Boid.Toughness := Build.Toughness;
      Boid.Radius := Boid.Ship.Radius;
      Boid.Max_Thrust := Boid.Mass * Boid.Ship.Acceleration;
   end Update_Ship;

   -----------------
   -- View_Cosine --
   -----------------

   function View_Cosine (Senses : Senses_Type) return Real
   is (if Senses.Field_Of_View >= Full_Circle then -1.0
       else Real_Functions.Cos (Senses.Field_Of_View / 2.0));

end Flock.Boids;
