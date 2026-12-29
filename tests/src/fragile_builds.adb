package body Fragile_Builds is

   -----------------
   -- Take_Damage --
   -----------------

   overriding procedure Take_Damage
     (Build  : in out Fragile_Build;
      Damage : Non_Negative_Real)
   is
      pragma Unreferenced (Damage);
   begin
      Build.Hits := @ + 1;
   end Take_Damage;

end Fragile_Builds;
