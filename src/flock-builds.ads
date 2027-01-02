with Flock.Computers;
with Flock.Ships;
with Flock.Vectors;

package Flock.Builds is

   --  What a ship is made of. A build works out the performance of its ship,
   --  and takes the damage. Only the world has the builds of its ships:
   --  behaviours and flight code see their performance and condition.

   type Hit_Kind is (Beam, Blast, Lance);
   --  A lance empties the wall that it meets, and does nothing else

   type Band_Place is (Outside_Bands, On_Bands, Inside_Bands);
   --  Where a hit comes from, on a ship with bands. What comes from outside
   --  meets them first. A missile that explodes on them does nothing to the
   --  ship behind them, which is too far away. What has come in through an
   --  open end or an empty wall only meets the ship.

   type Hit_Type is
      record
         Kind      : Hit_Kind          := Beam;
         Damage    : Non_Negative_Real := 0.0;
         --  In the units of Laser_Type.Damage
         Direction : Flock.Vectors.Vector_3 := (1.0, 0.0, 0.0);
         --  The way that the beam or blast goes, as a unit vector in the
         --  directions of the ship (see Flock.Ships.To_Ship)
         Place     : Flock.Vectors.Vector_3 := (0.5, 0.5, 0.5);
         --  Where a beam goes through the ship, from the back, bottom and
         --  left at zero to the front, top and right at one. Pilots aim at
         --  the whole ship, and the rest is chance.
         Width     : Positive_Real     := 1.0;
         --  How much of the length of the ship a blast covers, around Place,
         --  as a share
         Origin    : Band_Place        := Outside_Bands;
      end record;

   type Hit_Array is array (Positive range <>) of Hit_Type;

   type Condition_Array is
     array (Positive range <>) of Flock.Ships.Condition_Type;

   type Explosion_Type is
      record
         Part     : Positive;
         Position : Flock.Vectors.Vector_3;
         --  In the directions of the ship, from its centre
         Reach    : Positive_Real;
         --  How far from the part it did any damage
      end record;

   type Explosion_Array is array (Positive range <>) of Explosion_Type;

   type Build_Interface is interface;

   function Name (Build : Build_Interface) return String is abstract;
   --  What this design is called, in lower case with underscores

   function Performance
     (Build : Build_Interface)
      return Flock.Ships.Performance_Type
      is abstract;
   --  What the ship can do now

   function Condition
     (Build : Build_Interface)
      return Flock.Ships.Condition_Type
      is abstract;
   --  How well the ship is, from zero to one for a ship as good as new

   function Toughness
     (Build : Build_Interface)
      return Flock.Ships.Toughness_Type
      is abstract;
   --  How much it can still take from each end

   function Is_Destroyed (Build : Build_Interface) return Boolean
      is abstract;

   function Part_Conditions (Build : Build_Interface) return Condition_Array
      is abstract;
   --  How well each part of the ship is, or nothing if it has no parts

   function Shield_Conditions (Build : Build_Interface) return Condition_Array
      is abstract;
   --  How full the shields at the front and the back are, in that order, or
   --  nothing if it has no shields that work

   function Can_Stop
     (Build : Build_Interface;
      Hit   : Hit_Type)
      return Boolean
      is abstract;
   --  Whether the shield on that side can take all of the damage of Hit

   procedure Take_Damage
     (Build : in out Build_Interface;
      Hits  : Hit_Array)
      is abstract;
   --  Take all hits of one time step

   function Explosions (Build : Build_Interface) return Explosion_Array
      is abstract;
   --  The parts that have exploded so far, in order. The first has index 1.

   procedure Recover
     (Build     : in out Build_Interface;
      Time_Step : Positive_Real)
      is abstract;
   --  Repair or recharge for this many seconds

   procedure Use_Engine
     (Build        : in out Build_Interface;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real)
      is abstract;
   --  Use the fuel that it takes to accelerate for this many seconds

   function Energy
     (Build : Build_Interface)
      return Non_Negative_Real
      is abstract;
   --  What there is to spend

   function Can_Spend
     (Build  : Build_Interface;
      Energy : Non_Negative_Real)
      return Boolean
      is abstract;
   --  Whether the ship can use this much energy and survive

   procedure Spend
     (Build  : in out Build_Interface;
      Energy : Non_Negative_Real)
      is abstract
   with Pre'Class => Build.Can_Spend (Energy);

   function Drones (Build : Build_Interface) return Natural is abstract;
   function Missiles (Build : Build_Interface) return Natural is abstract;
   --  How many thargons and missiles the ship starts with

   function Fuel_Share
     (Build : Build_Interface)
      return Flock.Ships.Condition_Type
      is abstract;
   --  How full its tanks are, or one if it does not need fuel

   function Speed_Left
     (Build : Build_Interface)
      return Non_Negative_Real
      is abstract;
   --  By how much it can still change its speed in all with the fuel that it
   --  has, in m/s, or Real'Last if it does not need fuel

   function Fighters (Build : Build_Interface) return Natural is abstract;
   --  How many fighters with a pilot its hangars have room for. Hangars that
   --  are broken do not count.

   function Fighter (Build : Build_Interface) return Build_Interface'Class
      is abstract;
   --  What these fighters are, as good as new. This is the ship itself if it
   --  has no hangars.

   function Has_ECM
     (Build : Build_Interface;
      Id    : Boid_Id)
      return Boolean
      is abstract;
   --  Whether the ship has ECM if this boid flies it. ECM destroys missiles.

   type Jamming_Type is
      record
         Near, Far      : Flock.Ships.Condition_Type := 1.0;
         --  The chance that ECM destroys a missile next to the ship, and one
         --  as far away as it reaches. In between it drops evenly.
         Spares_Friends : Boolean := False;
         --  Whether missiles of its own side are safe from it
      end record;

   function Jamming (Build : Build_Interface) return Jamming_Type
      is abstract;
   --  How well the ECM of the ship works, if it has any

   function Computers
     (Build : Build_Interface)
      return Flock.Computers.Unit_Array
      is abstract;
   --  In the order of the design, also those that do not work

   function Part_Reports
     (Build : Build_Interface)
      return Flock.Computers.Part_Report_Array
      is abstract;
   --  What a computer can know about each part of the ship, or nothing if
   --  it has no parts

end Flock.Builds;
