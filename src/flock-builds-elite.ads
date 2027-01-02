with Flock.Ships;

private with Flock.Builds.Shields;

package Flock.Builds.Elite is

   --  Ships as in classic Elite. All there is to one is its energy: hits use
   --  it up, it comes back slowly, and the ship is as good as new until
   --  there is none left. They can have shields as well.

   type Elite_Build is new Build_Interface with private;

   Cobra_Mark_III : constant Elite_Build;
   Fer_De_Lance   : constant Elite_Build;
   Viper          : constant Elite_Build;
   Thargoid       : constant Elite_Build;
   Thargon        : constant Elite_Build;
   --  A robot that a Thargoid launches

   subtype Elite_Kind is Flock.Ships.Ship_Kind
     range Flock.Ships.Kind_Cobra .. Flock.Ships.Kind_Thargon;

   function Ship (Kind : Elite_Kind) return Elite_Build;

   function Team_Ship (Team : Team_Id) return Elite_Build;
   --  The ship that Team flies unless it is given another

   function Max_Energy (Build : Elite_Build) return Positive_Real;

   function Recharge_Rate (Build : Elite_Build) return Non_Negative_Real;
   --  Energy that comes back each second

   function With_Energy
     (Build  : Elite_Build;
      Energy : Positive_Real)
      return Elite_Build
   with Pre => Energy <= Build.Max_Energy;
   --  The same ship with this much energy left

   function With_Shields (Build : Elite_Build) return Elite_Build;
   --  The same ship with full shields, as strong as those of the player in
   --  Oolite. Other ships do not have any there. They use energy of the ship
   --  to recharge, but do not touch the last quarter unless one of them has
   --  less than a quarter left.

   overriding function Name (Build : Elite_Build) return String;

   overriding function Performance
     (Build : Elite_Build)
      return Flock.Ships.Performance_Type;
   --  Does not depend on its energy

   overriding function Condition
     (Build : Elite_Build)
      return Flock.Ships.Condition_Type;
   --  The share of its energy that it has left

   overriding function Toughness
     (Build : Elite_Build)
      return Flock.Ships.Toughness_Type;

   overriding function Is_Destroyed (Build : Elite_Build) return Boolean;

   overriding function Part_Conditions
     (Build : Elite_Build)
      return Condition_Array
   is ([]);

   overriding function Shield_Conditions
     (Build : Elite_Build)
      return Condition_Array;

   overriding function Can_Stop
     (Build : Elite_Build;
      Hit   : Hit_Type)
      return Boolean;

   overriding procedure Take_Damage
     (Build : in out Elite_Build;
      Hits  : Hit_Array);

   overriding function Explosions
     (Build : Elite_Build)
      return Explosion_Array
   is ([]);
   --  It only matters for the shields where they come from

   overriding procedure Recover
     (Build     : in out Elite_Build;
      Time_Step : Positive_Real);

   overriding procedure Use_Engine
     (Build        : in out Elite_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real) is null;
   --  These ships have fuel for ever

   overriding function Energy
     (Build : Elite_Build)
      return Non_Negative_Real;

   overriding function Can_Spend
     (Build  : Elite_Build;
      Energy : Non_Negative_Real)
      return Boolean;

   overriding procedure Spend
     (Build  : in out Elite_Build;
      Energy : Non_Negative_Real);

   overriding function Drones (Build : Elite_Build) return Natural;

   overriding function Fuel_Share
     (Build : Elite_Build)
      return Flock.Ships.Condition_Type
   is (1.0);

   overriding function Speed_Left
     (Build : Elite_Build)
      return Non_Negative_Real
   is (Real'Last);

   overriding function Fighters (Build : Elite_Build) return Natural
   is (0);

   overriding function Fighter
     (Build : Elite_Build)
      return Build_Interface'Class
   is (Build);

   overriding function Missiles (Build : Elite_Build) return Natural;

   overriding function Has_ECM
     (Build : Elite_Build;
      Id    : Boid_Id)
      return Boolean;

   overriding function Jamming (Build : Elite_Build) return Jamming_Type
   is (Near => 1.0, Far => 1.0, Spares_Friends => False);
   --  As in Oolite, it destroys all missiles in reach

   overriding function Computers
     (Build : Elite_Build)
      return Flock.Computers.Unit_Array
   is ([]);

   overriding function Part_Reports
     (Build : Elite_Build)
      return Flock.Computers.Part_Report_Array
   is ([]);

private

   type Elite_Build is new Build_Interface with
      record
         Performance   : Flock.Ships.Performance_Type;
         Max_Energy    : Positive_Real     := 1.0;
         Energy        : Real              := 1.0;
         --  Zero or less for a ship that has been destroyed
         Recharge_Rate : Non_Negative_Real := 0.0;
         Drones        : Natural           := 0;
         Missiles      : Natural           := 0;
         ECM_Share     : Non_Negative_Real := 0.0;
         --  The share of these ships that have ECM
         Shield        : Flock.Builds.Shields.Shield_Type;
      end record;

   --  From Oolite's equipment.plist

   Beam_Laser     : constant Flock.Ships.Laser_Type :=
                      (Reach    => 15_000.0 / Flock.Ships.Laser_Scale,
                       Damage   => 6.0,
                       Interval => 0.1,
                       others   => <>);
   Pulse_Laser    : constant Flock.Ships.Laser_Type :=
                      (Reach    => 12_500.0 / Flock.Ships.Laser_Scale,
                       Damage   => 15.0,
                       Interval => 0.5,
                       others   => <>);
   Thargoid_Laser : constant Flock.Ships.Laser_Type :=
                      (Reach    => 17_500.0 / Flock.Ships.Laser_Scale,
                       Damage   => 12.5,
                       Interval => 1.0,
                       Turret   => True,
                       others   => <>);

   package Conversion is

      function From_Oolite
        (Kind                              : Flock.Ships.Ship_Kind;
         Reach, Speed, Thrust, Roll, Pitch : Positive_Real;
         Energy, Recharge                  : Positive_Real;
         Laser                             : Flock.Ships.Laser_Type;
         Drones                            : Natural := 0;
         Missiles                          : Natural := 0;
         ECM_Share                         : Non_Negative_Real := 0.0)
         return Elite_Build
      is (Performance   =>
            (Kind               => Kind,
             Radius             => Reach / Flock.Ships.Scale,
             Keel               => 0.0,
             Girth              => 0.0,
             Min_Speed          => 0.0,
             Max_Speed          => Speed / Flock.Ships.Scale,
             Acceleration       => 5.0 * Thrust / Flock.Ships.Scale,
             Max_Roll_Rate      => Roll,
             Max_Pitch_Rate     => Pitch,
             Roll_Acceleration  => 2.0 * Roll,
             Pitch_Acceleration => 2.0 * Pitch,
             Max_Yaw_Rate       => Pitch,
             Yaw_Acceleration   => 2.0 * Pitch,
             Weapon_Count       => 1,
             Weapons            => [1 => Laser, others => <>],
             Sight              => Real'Last,
             Carries_Drones     => Drones > 0,
             Hangar_Count       => 0,
             others             => <>),
          Max_Energy    => Energy,
          Energy        => Energy,
          Recharge_Rate => Recharge,
          Drones        => Drones,
          Missiles      => Missiles,
          ECM_Share     => ECM_Share,
          Shield        => <>);
      --  Reach is the distance from the centre of Oolite's model to its
      --  furthest point. The other arguments are max_flight_speed, thrust,
      --  max_flight_roll, max_flight_pitch, max_energy, energy_recharge_rate,
      --  forward_weapon_type, missiles (which are the thargons of a Thargoid)
      --  and has_ecm from Oolite's shipdata.plist. As in Oolite,
      --  acceleration is five times thrust, and the player's ship takes half
      --  a second to reach its full turn rate.
      --  None of these ships has its own limit for yaw, and Oolite then uses
      --  the one for pitch.

   end Conversion;
   --  In a package of its own, so that it is not an operation of Elite_Build

   Cobra_Mark_III : constant Elite_Build :=
     Conversion.From_Oolite
       (Flock.Ships.Kind_Cobra, 72.70, 350.0, 32.0, 2.0, 1.0,
        256.0, 4.0, Beam_Laser,
        Missiles => 3, ECM_Share => 0.15);
   Fer_De_Lance   : constant Elite_Build :=
     Conversion.From_Oolite
       (Flock.Ships.Kind_Fer_De_Lance, 47.75, 300.0, 36.0, 3.6, 1.0,
        150.0, 4.5, Beam_Laser,
        Missiles => 2, ECM_Share => 1.0);
   Viper          : constant Elite_Build :=
     Conversion.From_Oolite
       (Flock.Ships.Kind_Viper, 35.06, 320.0, 32.0, 2.8, 1.8,
        180.0, 4.0, Beam_Laser,
        Missiles => 1, ECM_Share => 1.0);
   Thargoid       : constant Elite_Build :=
     Conversion.From_Oolite
       (Flock.Ships.Kind_Thargoid, 86.15, 500.0, 50.0, 2.0, 1.0,
        600.0, 4.0, Thargoid_Laser,
        Drones => 5, ECM_Share => 1.0);
   Thargon        : constant Elite_Build :=
     Conversion.From_Oolite
       (Flock.Ships.Kind_Thargon, 22.18, 450.0, 40.0, 2.0, 1.0,
        150.0, 3.0, Pulse_Laser);

   function Ship (Kind : Elite_Kind) return Elite_Build
   is (case Kind is
          when Flock.Ships.Kind_Cobra        => Cobra_Mark_III,
          when Flock.Ships.Kind_Fer_De_Lance => Fer_De_Lance,
          when Flock.Ships.Kind_Viper        => Viper,
          when Flock.Ships.Kind_Thargoid     => Thargoid,
          when Flock.Ships.Kind_Thargon      => Thargon);

   function Team_Ship (Team : Team_Id) return Elite_Build
   is (case Team mod 4 is
          when 1      => Cobra_Mark_III,
          when 2      => Fer_De_Lance,
          when 3      => Viper,
          when others => Thargoid);

   function Max_Energy (Build : Elite_Build) return Positive_Real
   is (Build.Max_Energy);

   function Recharge_Rate (Build : Elite_Build) return Non_Negative_Real
   is (Build.Recharge_Rate);

   function With_Energy
     (Build  : Elite_Build;
      Energy : Positive_Real)
      return Elite_Build
   is (Build with delta Energy => Energy);

   function With_Shields (Build : Elite_Build) return Elite_Build
   is (Build with delta
         Shield => Flock.Builds.Shields.Full
                     (Strength => 128.0, Recharge_Rate => 2.0));

   overriding function Shield_Conditions
     (Build : Elite_Build)
      return Condition_Array
   is (Flock.Builds.Shields.Conditions (Build.Shield));

   overriding function Can_Stop
     (Build : Elite_Build;
      Hit   : Hit_Type)
      return Boolean
   is (Flock.Builds.Shields.Can_Stop (Build.Shield, Hit));

   overriding function Name (Build : Elite_Build) return String
   is (case Elite_Kind (Build.Performance.Kind) is
          when Flock.Ships.Kind_Cobra        => "cobra",
          when Flock.Ships.Kind_Fer_De_Lance => "fer_de_lance",
          when Flock.Ships.Kind_Viper        => "viper",
          when Flock.Ships.Kind_Thargoid     => "thargoid",
          when Flock.Ships.Kind_Thargon      => "thargon");

   overriding function Performance
     (Build : Elite_Build)
      return Flock.Ships.Performance_Type
   is (Build.Performance);

   overriding function Condition
     (Build : Elite_Build)
      return Flock.Ships.Condition_Type
   is (Real'Max (0.0, Build.Energy) / Build.Max_Energy);

   overriding function Toughness
     (Build : Elite_Build)
      return Flock.Ships.Toughness_Type
   is ([Flock.Ships.Front =>
          Real'Max (0.0, Build.Energy)
          + Build.Shield.Charge (Flock.Builds.Shields.Fore),
        Flock.Ships.Back  =>
          Real'Max (0.0, Build.Energy)
          + Build.Shield.Charge (Flock.Builds.Shields.Aft)]);

   overriding function Is_Destroyed (Build : Elite_Build) return Boolean
   is (Build.Energy <= 0.0);

   overriding function Energy
     (Build : Elite_Build)
      return Non_Negative_Real
   is (Build.Energy);

   overriding function Can_Spend
     (Build  : Elite_Build;
      Energy : Non_Negative_Real)
      return Boolean
   is (Build.Energy > Energy);

   overriding function Drones (Build : Elite_Build) return Natural
   is (Build.Drones);

   overriding function Missiles (Build : Elite_Build) return Natural
   is (Build.Missiles);

   overriding function Has_ECM
     (Build : Elite_Build;
      Id    : Boid_Id)
      return Boolean
   is (Real (Id mod 20) < 20.0 * Build.ECM_Share);

end Flock.Builds.Elite;
