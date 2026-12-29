package Flock.Builds.Shields is

   --  Shields take damage before the ship does, and come back slowly. As in
   --  Elite, one covers the front half of a ship and another the back.

   type Shield_Side is (Fore, Aft);

   type Charge_Array is array (Shield_Side) of Non_Negative_Real;

   type Shield_Type is
      record
         Strength      : Non_Negative_Real := 0.0;
         --  Damage that each side can take when it is full. A ship without
         --  shields has zero.
         Recharge_Rate : Non_Negative_Real := 0.0;
         --  What each side gains in a second
         Charge        : Charge_Array      := [others => 0.0];
         --  Damage that each side can take now
      end record;

   function Full
     (Strength      : Non_Negative_Real;
      Recharge_Rate : Non_Negative_Real)
      return Shield_Type
   is (Strength, Recharge_Rate, [others => Strength]);

   function Exists (Shield : Shield_Type) return Boolean
   is (Shield.Strength > 0.0);

   function Side_Facing (Hit : Hit_Type) return Shield_Side
   is (if Hit.Direction.X <= 0.0 then Fore else Aft);
   --  The side that Hit comes from

   function Can_Stop
     (Shield : Shield_Type;
      Hit    : Hit_Type)
      return Boolean
   is (Exists (Shield)
       and then Shield.Charge (Side_Facing (Hit)) >= Hit.Damage);

   function Conditions (Shield : Shield_Type) return Condition_Array
   is (if Exists (Shield)
       then [for Charge of Shield.Charge =>
               Real'Min (1.0, Charge / Shield.Strength)]
       else []);
   --  How full the front and the back are, or nothing without shields

   procedure Absorb
     (Shield : in out Shield_Type;
      Hit    : in out Hit_Type);
   --  Take as much of the damage of Hit as the side that it meets can, and
   --  leave the rest

   procedure Recharge
     (Shield : in out Shield_Type;
      Amount : Non_Negative_Real;
      Energy : in out Non_Negative_Real);
   --  Give each side this Amount, as far as it has room and there is Energy.
   --  The weaker side comes first.

end Flock.Builds.Shields;
