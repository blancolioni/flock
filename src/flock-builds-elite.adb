package body Flock.Builds.Elite is

   -------------
   -- Recover --
   -------------

   overriding procedure Recover
     (Build     : in out Elite_Build;
      Time_Step : Positive_Real)
   is
      use Flock.Builds.Shields;

      Threshold : constant := 0.25;
      --  Oolite uses this for shields as well as energy

      Least     : constant := 0.1;
      --  Shields never take the last energy, which would destroy the ship
   begin
      Build.Energy := @ + Build.Recharge_Rate * Time_Step;
      if Exists (Build.Shield) then
         declare
            Urgent : constant Boolean :=
                       (for some Charge of Build.Shield.Charge =>
                          Charge <= Threshold * Build.Shield.Strength);
            Spare  : constant Non_Negative_Real :=
                       Real'Max
                         (0.0,
                          Build.Energy - Least
                          - (if Urgent then 0.0
                             else Threshold * Build.Max_Energy));
            Left   : Non_Negative_Real := Spare;
         begin
            Recharge
              (Build.Shield, Build.Shield.Recharge_Rate * Time_Step, Left);
            Build.Energy := @ - (Spare - Left);
         end;
      end if;
      Build.Energy := Real'Min (@, Build.Max_Energy);
   end Recover;

   -----------
   -- Spend --
   -----------

   overriding procedure Spend
     (Build  : in out Elite_Build;
      Energy : Non_Negative_Real)
   is
   begin
      Build.Energy := @ - Energy;
   end Spend;

   -----------------
   -- Take_Damage --
   -----------------

   overriding procedure Take_Damage
     (Build : in out Elite_Build;
      Hits  : Hit_Array)
   is
      Total : Non_Negative_Real := 0.0;
   begin
      for Hit of Hits loop
         declare
            Rest : Hit_Type := Hit;
         begin
            Flock.Builds.Shields.Absorb (Build.Shield, Rest);
            Total := @ + Rest.Damage;
         end;
      end loop;
      Build.Energy := @ - Total;
   end Take_Damage;

end Flock.Builds.Elite;
