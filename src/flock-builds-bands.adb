package body Flock.Builds.Bands is

   ------------
   -- Absorb --
   ------------

   procedure Absorb
     (Bands : in out Band_Type;
      Hit   : in out Hit_Type)
   is
      Face : constant Flock.Ships.Ship_Face := Face_Hit (Hit);
   begin
      if Hit.Origin = Inside_Bands then
         return;
      elsif Hit.Kind = Lance then
         if Face in Flock.Ships.Ship_Side then
            Bands.Charge (Face) := 0.0;
         end if;
         return;
      end if;

      case Face is
         when Flock.Ships.Ship_End_Face =>
            null;
         when Flock.Ships.Ship_Side     =>
            declare
               Share : constant Positive_Real := Wall_Share (Hit.Kind);
               Taken : constant Non_Negative_Real :=
                         Real'Min (Hit.Damage * Share, Bands.Charge (Face));
            begin
               Bands.Charge (Face) := @ - Taken;
               Hit.Damage := Real'Max (0.0, @ - Taken / Share);
            end;
         when Flock.Ships.Band_Face     =>
            Hit.Damage := 0.0;
      end case;
   end Absorb;

   --------------
   -- Recharge --
   --------------

   procedure Recharge
     (Bands  : in out Band_Type;
      Amount : Non_Negative_Real)
   is
   begin
      for Charge of Bands.Charge loop
         Charge := Real'Min (@ + Amount, Bands.Strength);
      end loop;
   end Recharge;

end Flock.Builds.Bands;
