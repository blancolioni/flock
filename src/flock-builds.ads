with Flock.Ships;

package Flock.Builds is

   --  What a ship is made of. A build works out the performance of its ship,
   --  and takes the damage. Only the world has the builds of its ships:
   --  behaviours and flight code see their performance and condition.

   type Build_Interface is interface;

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

   function Is_Destroyed (Build : Build_Interface) return Boolean
      is abstract;

   procedure Take_Damage
     (Build  : in out Build_Interface;
      Damage : Non_Negative_Real)
      is abstract;
   --  Take all hits of one time step, in the units of Laser_Type.Damage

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

   function Has_ECM
     (Build : Build_Interface;
      Id    : Boid_Id)
      return Boolean
      is abstract;
   --  Whether the ship has ECM if this boid flies it. ECM destroys missiles.

end Flock.Builds;
