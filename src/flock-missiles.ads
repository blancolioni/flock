with Ada.Containers.Vectors;

with Flock.Ships;
with Flock.Vectors;

package Flock.Missiles is

   --  Missiles chase a ship and explode next to it. Like ships with classic
   --  flight, they move the way they point, and gravity and air do not
   --  affect them. The numbers are those of Oolite's standard missile.

   Radius       : constant := 10.5 / Flock.Ships.Scale;
   Max_Speed    : constant := 750.0 / Flock.Ships.Scale;
   Acceleration : constant := 5.0 * 250.0 / Flock.Ships.Scale;
   Turn_Rate    : constant := 8.0;
   --  Radians per second
   Throw_Speed  : constant := 250.0 / Flock.Ships.Scale;
   --  How much faster than its ship a missile starts
   Energy       : constant := 5.0;
   --  A single hit from any laser destroys it
   Reach        : constant := 30_000.0 / Flock.Ships.Laser_Scale;
   --  How far it flies before it gives up. This has the scale of lasers,
   --  and not of ships, to keep the two in proportion.

   Proximity    : constant := 25.0 / Flock.Ships.Scale;
   --  It explodes this close to the hull of its target
   Blast_Radius : constant := 32.5 / Flock.Ships.Scale;
   Blast_Damage : constant := 180.0;
   Blast_Bias   : constant := 0.1 * Flock.Ships.Scale;
   --  Extra damage for each m/s at which it closes in

   Pod_Reach    : constant := 1.6 * Reach;
   --  Those from pods are larger, because they take the long way round
   Per_Pod      : constant := 10;
   --  How many each missile pod holds

   type Missile_Type is
      record
         Id        : Positive;
         Team      : Team_Id;
         Owner     : Boid_Id;
         Target    : Boid_Id;
         Position  : Flock.Vectors.Vector_3;
         Direction : Flock.Vectors.Vector_3;
         --  A unit vector
         Speed     : Non_Negative_Real;
         Flown     : Non_Negative_Real := 0.0;
         --  Distance so far
         Swing     : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
         --  Which way it swings out, to come in from that side of its target
         --  instead of straight ahead. The longer this is, the wider.
         In_Wave   : Boolean := False;
         --  Whether it was launched together with others. Those of one team
         --  are set not to destroy each other when they explode.
      end record;

   function Velocity (Missile : Missile_Type) return Flock.Vectors.Vector_3
   is (Flock.Vectors."*" (Missile.Direction, Missile.Speed));

   procedure Fly
     (Missile         : in out Missile_Type;
      Target_Position : Flock.Vectors.Vector_3;
      Target_Velocity : Flock.Vectors.Vector_3;
      Time_Step       : Positive_Real);
   --  Turn towards the place where the missile can meet its target, speed
   --  up, and move

   function Damage
     (Gap     : Real;
      Closing : Real)
      return Non_Negative_Real;
   --  What the blast does to a ship when Gap is the distance to its hull, and
   --  Closing the speed at which the missile approached it. It is the same
   --  everywhere within Blast_Radius, and then falls with the square of the
   --  distance. It is zero where that would be less than 1.

   package Missile_Vectors is
     new Ada.Containers.Vectors (Positive, Missile_Type);

end Flock.Missiles;
