package body Flock.Builds.Elite is

   -------------
   -- Recover --
   -------------

   overriding procedure Recover
     (Build     : in out Elite_Build;
      Time_Step : Positive_Real)
   is
   begin
      Build.Energy :=
        Real'Min (@ + Build.Recharge_Rate * Time_Step, Build.Max_Energy);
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
     (Build  : in out Elite_Build;
      Damage : Non_Negative_Real)
   is
   begin
      Build.Energy := @ - Damage;
   end Take_Damage;

end Flock.Builds.Elite;
