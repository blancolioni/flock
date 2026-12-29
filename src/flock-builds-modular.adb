package body Flock.Builds.Modular is

   use Flock.Vectors;

   Nose_Laser   : constant Flock.Ships.Laser_Type :=
                    (Reach    => 150.0,
                     Damage   => 10.0,
                     Interval => 0.2,
                     Turret   => False);
   Turret_Laser : constant Flock.Ships.Laser_Type :=
                    (Reach    => 150.0,
                     Damage   => 10.0,
                     Interval => 0.5,
                     Turret   => True);

   Light_Fighter_Parts : constant Part_Array :=
     [(Hull, 3.0, (0.0, 0.0, 0.0), (0.9, 0.2, 0.3), 0.0, Strength => 130.0),
      (Armour, 1.0, (0.4, 0.0, 0.0), (0.45, 0.22, 0.32), 0.0,
       Protection => 0.1),
      (Drive, 1.5, (-0.95, 0.0, 0.0), (0.2, 0.18, 0.25), 6.0,
       Thrust => 80.0),
      (Thrusters, 0.5, (-0.3, 0.0, 0.0), (0.1, 0.24, 0.38), 1.0,
       Torque => 12.0),
      (Power_Plant, 1.5, (-0.5, 0.0, 0.0), (0.2, 0.15, 0.2), 0.0,
       Output => 10.0),
      (Fuel_Tank, 0.25, (-0.2, 0.0, 0.5), (0.35, 0.1, 0.12), 0.0,
       Capacity => 0.5, Fuel => 0.5),
      (Fuel_Tank, 0.25, (-0.2, 0.0, -0.5), (0.35, 0.1, 0.12), 0.0,
       Capacity => 0.5, Fuel => 0.5),
      (Weapon, 0.5, (0.9, -0.12, 0.0), (0.25, 0.05, 0.05), 2.5,
       Laser => Nose_Laser),
      (Sensors, 0.5, (0.45, 0.22, 0.0), (0.2, 0.08, 0.12), 0.5,
       Sight => 200.0)];

   Scout_Parts : constant Part_Array :=
     [(Hull, 45.0, (0.0, 0.0, 0.0), (1.6, 0.3, 0.7), 0.0,
       Strength => 260.0),
      (Armour, 15.0, (0.3, 0.0, 0.0), (1.1, 0.33, 0.72), 0.0,
       Protection => 0.15),
      (Drive, 5.0, (-1.6, 0.0, 0.4), (0.3, 0.22, 0.22), 15.0,
       Thrust => 225.0),
      (Drive, 5.0, (-1.6, 0.0, -0.4), (0.3, 0.22, 0.22), 15.0,
       Thrust => 225.0),
      (Thrusters, 3.0, (-0.6, 0.0, 0.0), (0.1, 0.36, 0.8), 5.0,
       Torque => 160.0),
      (Power_Plant, 8.0, (-0.9, 0.0, 0.0), (0.3, 0.25, 0.3), 0.0,
       Output => 45.0),
      (Fuel_Tank, 2.0, (0.0, -0.25, 0.0), (0.6, 0.12, 0.5), 0.0,
       Capacity => 6.0, Fuel => 6.0),
      (Weapon, 2.0, (0.1, 0.42, 0.0), (0.16, 0.12, 0.16), 4.0,
       Laser => Turret_Laser),
      (Weapon, 2.0, (-0.3, -0.44, 0.0), (0.16, 0.12, 0.16), 4.0,
       Laser => Turret_Laser),
      (Missile_Rack, 4.0, (0.7, -0.35, 0.0), (0.3, 0.1, 0.2), 0.0,
       Missiles => 3),
      (Sensors, 2.0, (1.2, 0.3, 0.0), (0.2, 0.08, 0.2), 2.0,
       Sight => 250.0),
      (Cargo, 1.0, (0.5, 0.0, 0.0), (0.4, 0.2, 0.5), 0.0)];

   Trader_Parts : constant Part_Array :=
     [(Hull, 60.0, (0.0, 0.0, 0.0), (2.2, 0.5, 0.75), 0.0,
       Strength => 420.0),
      (Armour, 5.0, (1.6, 0.0, 0.0), (0.4, 0.52, 0.77), 0.0,
       Protection => 0.05),
      (Drive, 8.0, (-2.2, 0.0, 0.42), (0.35, 0.32, 0.3), 18.0,
       Thrust => 250.0),
      (Drive, 8.0, (-2.2, 0.0, -0.42), (0.35, 0.32, 0.3), 18.0,
       Thrust => 250.0),
      (Thrusters, 6.0, (-1.0, 0.0, 0.0), (0.12, 0.56, 0.85), 6.0,
       Torque => 400.0),
      (Power_Plant, 14.0, (-1.5, 0.0, 0.0), (0.35, 0.35, 0.4), 0.0,
       Output => 55.0),
      (Fuel_Tank, 3.0, (-0.5, -0.4, 0.0), (0.7, 0.18, 0.6), 0.0,
       Capacity => 20.0, Fuel => 20.0),
      (Weapon, 2.0, (0.2, 0.62, 0.0), (0.18, 0.13, 0.18), 4.0,
       Laser => Turret_Laser),
      (Weapon, 2.0, (0.2, -0.7, 0.0), (0.18, 0.13, 0.18), 4.0,
       Laser => Turret_Laser),
      (Sensors, 2.0, (1.8, 0.5, 0.0), (0.2, 0.1, 0.25), 2.0,
       Sight => 220.0),
      (Cargo, 70.0, (0.5, 0.0, 0.0), (0.9, 0.42, 0.65), 0.0)];

   Fastest_Turn : constant := 4.0;
   --  What a crew can take, in rad/s

   function Weight (Part : Part_Type) return Non_Negative_Real
   is (Part.Mass + (if Part.Kind = Fuel_Tank then Part.Fuel else 0.0));

   function Inertia (Build : Modular_Build) return Vector_3;
   --  Moments of inertia about each axis through the centre of mass, in
   --  t m^2

   ---------------
   -- Condition --
   ---------------

   overriding function Condition
     (Build : Modular_Build)
      return Flock.Ships.Condition_Type
   is
      Strength : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         if Part.Kind = Hull then
            Strength := @ + Part.Strength;
         end if;
      end loop;
      return Real'Max (0.0, 1.0 - Build.Worn / Strength);
   end Condition;

   -----------
   -- Count --
   -----------

   function Count
     (Parts : Part_Array;
      Kind  : Part_Kind)
      return Natural
   is
   begin
      return Total : Natural := 0 do
         for Part of Parts loop
            if Part.Kind = Kind then
               Total := @ + 1;
            end if;
         end loop;
      end return;
   end Count;

   ------------
   -- Create --
   ------------

   function Create
     (Kind  : Flock.Ships.Ship_Kind;
      Parts : Part_Array)
      return Modular_Build
   is
   begin
      return Build : Modular_Build do
         Build.Kind := Kind;
         for Part of Parts loop
            Build.Parts.Append (Part);
         end loop;
      end return;
   end Create;

   ------------
   -- Design --
   ------------

   function Design (Kind : Modular_Kind) return Modular_Build
   is (Create
         (Kind,
          (case Kind is
              when Flock.Ships.Kind_Light_Fighter => Light_Fighter_Parts,
              when Flock.Ships.Kind_Scout         => Scout_Parts,
              when Flock.Ships.Kind_Trader        => Trader_Parts)));

   ----------
   -- Fuel --
   ----------

   function Fuel (Build : Modular_Build) return Non_Negative_Real is
   begin
      return Total : Non_Negative_Real := 0.0 do
         for Part of Build.Parts loop
            if Part.Kind = Fuel_Tank then
               Total := @ + Part.Fuel;
            end if;
         end loop;
      end return;
   end Fuel;

   -------------
   -- Inertia --
   -------------

   function Inertia (Build : Modular_Build) return Vector_3 is
      Centre : Vector_3 := Zero;
      Total  : Vector_3 := Zero;
   begin
      for Part of Build.Parts loop
         Centre := @ + Part.Position * (Weight (Part) / Build.Mass);
      end loop;

      for Part of Build.Parts loop
         declare
            Offset : constant Vector_3 := Part.Position - Centre;
            --  Mean squares of the distance from the centre along each axis,
            --  for a solid box
            X      : constant Real := Offset.X ** 2 + Part.Extent.X ** 2 / 3.0;
            Y      : constant Real := Offset.Y ** 2 + Part.Extent.Y ** 2 / 3.0;
            Z      : constant Real := Offset.Z ** 2 + Part.Extent.Z ** 2 / 3.0;
         begin
            Total := @ + Vector_3'(Y + Z, X + Z, X + Y) * Weight (Part);
         end;
      end loop;
      return Total;
   end Inertia;

   ------------------
   -- Is_Destroyed --
   ------------------

   overriding function Is_Destroyed (Build : Modular_Build) return Boolean
   is (Build.Condition = 0.0);

   ----------
   -- Mass --
   ----------

   function Mass (Build : Modular_Build) return Positive_Real is
      Total : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         Total := @ + Weight (Part);
      end loop;
      return Total;
   end Mass;

   --------------
   -- Missiles --
   --------------

   overriding function Missiles (Build : Modular_Build) return Natural is
   begin
      return Total : Natural := 0 do
         for Part of Build.Parts loop
            if Part.Kind = Missile_Rack then
               Total := @ + Part.Missiles;
            end if;
         end loop;
      end return;
   end Missiles;

   -----------------
   -- Performance --
   -----------------

   overriding function Performance
     (Build : Modular_Build)
      return Flock.Ships.Performance_Type
   is
      use type Flock.Ships.Weapon_Index;

      Power    : constant Share_Type := Build.Power;
      Has_Fuel : constant Boolean := Build.Fuel > 0.0;
      Moments  : constant Vector_3 := Inertia (Build);
      Thrust   : Non_Negative_Real := 0.0;
      Torque   : Non_Negative_Real := 0.0;
      Reach    : Non_Negative_Real := 0.0;

      function Turning (Moment : Real) return Non_Negative_Real
      is (if Torque = 0.0 then 0.0 else Torque / Moment);

   begin
      return Result : Flock.Ships.Performance_Type :=
        (Kind => Build.Kind, Sight => 0.0, others => <>)
      do
         for Part of Build.Parts loop
            Reach :=
              Real'Max
                (@,
                 Norm ((abs Part.Position.X + Part.Extent.X,
                        abs Part.Position.Y + Part.Extent.Y,
                        abs Part.Position.Z + Part.Extent.Z)));
            case Part.Kind is
               when Drive     =>
                  Thrust := @ + (if Has_Fuel then Part.Thrust * Power
                                 else 0.0);
               when Thrusters =>
                  Torque := @ + Part.Torque * Power;
               when Sensors   =>
                  if Power > 0.0 then
                     Result.Sight := Real'Max (@, Part.Sight);
                  end if;
               when Weapon    =>
                  if Power > 0.0 then
                     Result.Weapon_Count := @ + 1;
                     Result.Weapons (Result.Weapon_Count) :=
                       (Part.Laser with delta
                          Interval => Part.Laser.Interval / Power);
                  end if;
               when others    =>
                  null;
            end case;
         end loop;

         Result.Radius := Reach;
         Result.Acceleration := Thrust / Build.Mass;
         Result.Max_Speed :=
           Flock.Ships.Braking_Speed (Result.Acceleration);
         Result.Roll_Acceleration := Turning (Moments.X);
         Result.Yaw_Acceleration := Turning (Moments.Y);
         Result.Pitch_Acceleration := Turning (Moments.Z);
         Result.Max_Roll_Rate :=
           Real'Min (Result.Roll_Acceleration / 2.0, Fastest_Turn);
         Result.Max_Yaw_Rate :=
           Real'Min (Result.Yaw_Acceleration / 2.0, Fastest_Turn);
         Result.Max_Pitch_Rate :=
           Real'Min (Result.Pitch_Acceleration / 2.0, Fastest_Turn);
      end return;
   end Performance;

   -----------
   -- Power --
   -----------

   function Power (Build : Modular_Build) return Share_Type is
      Output : Non_Negative_Real := 0.0;
      Needs  : Non_Negative_Real := 0.0;
   begin
      for Part of Build.Parts loop
         Needs := @ + Part.Needs;
         if Part.Kind = Power_Plant then
            Output := @ + Part.Output;
         end if;
      end loop;
      return (if Output >= Needs then 1.0 else Output / Needs);
   end Power;

   -----------------
   -- Take_Damage --
   -----------------

   overriding procedure Take_Damage
     (Build  : in out Modular_Build;
      Damage : Non_Negative_Real)
   is
      Let_Through : Share_Type := 1.0;
   begin
      for Part of Build.Parts loop
         if Part.Kind = Armour then
            Let_Through := @ * (1.0 - Part.Protection);
         end if;
      end loop;
      Build.Worn := @ + Damage * Let_Through;
   end Take_Damage;

   ----------------
   -- Use_Engine --
   ----------------

   overriding procedure Use_Engine
     (Build        : in out Modular_Build;
      Acceleration : Non_Negative_Real;
      Time_Step    : Positive_Real)
   is
      Before : constant Non_Negative_Real := Build.Fuel;
      Burnt  : constant Non_Negative_Real :=
                 Acceleration * Build.Mass * Time_Step * Fuel_Per_Impulse;
      Left   : constant Share_Type :=
                 (if Burnt >= Before then 0.0 else 1.0 - Burnt / Before);
   begin
      --  All tanks empty at the same rate, so that the ship stays balanced
      for Part of Build.Parts loop
         if Part.Kind = Fuel_Tank then
            Part.Fuel := @ * Left;
         end if;
      end loop;
   end Use_Engine;

   ---------------
   -- With_Fuel --
   ---------------

   function With_Fuel
     (Build : Modular_Build;
      Share : Share_Type)
      return Modular_Build
   is
   begin
      return Result : Modular_Build := Build do
         for Part of Result.Parts loop
            if Part.Kind = Fuel_Tank then
               Part.Fuel := Part.Capacity * Share;
            end if;
         end loop;
      end return;
   end With_Fuel;

end Flock.Builds.Modular;
