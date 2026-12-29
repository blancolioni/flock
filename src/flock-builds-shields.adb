package body Flock.Builds.Shields is

   ------------
   -- Absorb --
   ------------

   procedure Absorb
     (Shield : in out Shield_Type;
      Hit    : in out Hit_Type)
   is
      Charge : Non_Negative_Real renames Shield.Charge (Side_Facing (Hit));
      Taken  : constant Non_Negative_Real := Real'Min (Hit.Damage, Charge);
   begin
      Charge := @ - Taken;
      Hit.Damage := @ - Taken;
   end Absorb;

   --------------
   -- Recharge --
   --------------

   procedure Recharge
     (Shield : in out Shield_Type;
      Amount : Non_Negative_Real;
      Energy : in out Non_Negative_Real)
   is
      procedure Fill (Side : Shield_Side);

      ----------
      -- Fill --
      ----------

      procedure Fill (Side : Shield_Side) is
         Room  : constant Non_Negative_Real :=
                   Real'Max (0.0, Shield.Strength - Shield.Charge (Side));
         Given : constant Non_Negative_Real :=
                   Real'Min (Real'Min (Amount, Room), Energy);
      begin
         Shield.Charge (Side) := @ + Given;
         Energy := @ - Given;
      end Fill;

      Weaker : constant Shield_Side :=
                 (if Shield.Charge (Fore) < Shield.Charge (Aft)
                  then Fore else Aft);
   begin
      Fill (Weaker);
      Fill (if Weaker = Fore then Aft else Fore);
   end Recharge;

end Flock.Builds.Shields;
