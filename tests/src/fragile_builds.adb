package body Fragile_Builds is

   -----------------
   -- Take_Damage --
   -----------------

   overriding procedure Take_Damage
     (Build : in out Fragile_Build;
      Hits  : Flock.Builds.Hit_Array)
   is
      pragma Unreferenced (Hits);
   begin
      Build.Hits := @ + 1;
   end Take_Damage;

end Fragile_Builds;
