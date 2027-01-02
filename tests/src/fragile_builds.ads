with Flock.Builds;
with Flock.Computers;
with Flock.Ships;

package Fragile_Builds is

   --  A build that is not like those of Elite: the first hit takes half of
   --  its acceleration for good, and the second destroys it

   use Flock;

   type Fragile_Build is new Flock.Builds.Build_Interface with
      record
         Hits : Natural := 0;
      end record;

   overriding function Name (Build : Fragile_Build) return String
   is ("fragile");

   overriding function Performance
     (Build : Fragile_Build)
      return Flock.Ships.Performance_Type
   is (Acceleration => (if Build.Hits = 0 then 8.0 else 4.0),
       others       => <>);

   overriding function Condition
     (Build : Fragile_Build)
      return Flock.Ships.Condition_Type
   is (case Build.Hits is when 0 => 1.0, when 1 => 0.5, when others => 0.0);

   overriding function Toughness
     (Build : Fragile_Build)
      return Flock.Ships.Toughness_Type
   is ([others => Real (2 - Integer'Min (Build.Hits, 2))]);

   overriding function Is_Destroyed (Build : Fragile_Build) return Boolean
   is (Build.Hits >= 2);

   overriding function Part_Conditions
     (Build : Fragile_Build)
      return Flock.Builds.Condition_Array
   is ([]);

   overriding function Shield_Conditions
     (Build : Fragile_Build)
      return Flock.Builds.Condition_Array
   is ([]);

   overriding function Can_Stop
     (Build : Fragile_Build;
      Hit   : Flock.Builds.Hit_Type)
      return Boolean
   is (False);

   overriding procedure Take_Damage
     (Build : in out Fragile_Build;
      Hits  : Flock.Builds.Hit_Array);

   overriding function Explosions
     (Build : Fragile_Build)
      return Flock.Builds.Explosion_Array
   is ([]);

   overriding procedure Recover
     (Build     : in out Fragile_Build;
      Time_Step : Positive_Real) is null;

   overriding procedure Use_Engine
     (Build        : in out Fragile_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real) is null;

   overriding function Energy
     (Build : Fragile_Build)
      return Non_Negative_Real
   is (0.0);

   overriding function Can_Spend
     (Build  : Fragile_Build;
      Energy : Non_Negative_Real)
      return Boolean
   is (False);

   overriding procedure Spend
     (Build  : in out Fragile_Build;
      Energy : Non_Negative_Real) is null;

   overriding function Drones (Build : Fragile_Build) return Natural
   is (0);

   overriding function Missiles (Build : Fragile_Build) return Natural
   is (0);

   overriding function Fuel_Share
     (Build : Fragile_Build)
      return Flock.Ships.Condition_Type
   is (1.0);

   overriding function Speed_Left
     (Build : Fragile_Build)
      return Non_Negative_Real
   is (Real'Last);

   overriding function Fighters (Build : Fragile_Build) return Natural
   is (0);

   overriding function Fighter
     (Build : Fragile_Build)
      return Flock.Builds.Build_Interface'Class
   is (Build);

   overriding function Has_ECM
     (Build : Fragile_Build;
      Id    : Boid_Id)
      return Boolean
   is (False);

   overriding function Jamming
     (Build : Fragile_Build)
      return Flock.Builds.Jamming_Type
   is (others => <>);

   overriding function Computers
     (Build : Fragile_Build)
      return Flock.Computers.Unit_Array
   is ([]);

   overriding function Part_Reports
     (Build : Fragile_Build)
      return Flock.Computers.Part_Report_Array
   is ([]);

end Fragile_Builds;
