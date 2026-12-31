package body Flock.Chances is

   ------------
   -- Chance --
   ------------

   function Chance
     (Seed : Hash)
      return Real
   is
      --  The "splitmix64" generator
      Mixed : Hash := Seed * 16#9E37_79B9_7F4A_7C15#;
   begin
      Mixed := (@ xor (@ / 2 ** 30)) * 16#BF58_476D_1CE4_E5B9#;
      Mixed := (@ xor (@ / 2 ** 27)) * 16#94D0_49BB_1331_11EB#;
      Mixed := @ xor (@ / 2 ** 31);
      return Real (Mixed / 2 ** 12) / 2.0 ** 52;
   end Chance;

end Flock.Chances;
