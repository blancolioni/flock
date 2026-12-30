with Flock.Ships;

package Flock.Builds.Bands is

   --  Two bands of bent space, one above and one below a ship, that come
   --  with its drive. Nothing gets through them, in either direction.
   --  Between them, a wall protects each side. Walls take damage before the
   --  ship does, and come back slowly. They bend beams away, so that a beam
   --  wears them down much less than a missile. The bow and the stern are
   --  open.

   Beam_Share : constant Real := 1.0 / 3.0;
   --  How much of the damage of a beam a wall has to take to stop it

   type Charge_Array is
     array (Flock.Ships.Ship_Side) of Non_Negative_Real;

   type Band_Type is
      record
         Strength      : Non_Negative_Real := 0.0;
         --  Damage that each wall can take when it is full
         Recharge_Rate : Non_Negative_Real := 0.0;
         --  What each wall gains in a second
         Charge        : Charge_Array      := [others => 0.0];
         --  Damage that each wall can take now
      end record;

   function Full
     (Strength      : Non_Negative_Real;
      Recharge_Rate : Non_Negative_Real)
      return Band_Type
   is (Strength, Recharge_Rate, [others => Strength]);

   function Face_Hit (Hit : Hit_Type) return Flock.Ships.Ship_Face
   is (Flock.Ships.Face_Toward
         (Flock.Vectors."-" (Hit.Direction)));
   --  Where Hit comes from

   function Wall_Share (Kind : Hit_Kind) return Positive_Real
   is (case Kind is
          when Beam          => Beam_Share,
          when Blast | Lance => 1.0);
   --  How much of the damage of a hit a wall has to take to stop it

   function Can_Stop
     (Bands : Band_Type;
      Hit   : Hit_Type)
      return Boolean
   is (Hit.Origin /= Inside_Bands
       and then
       (case Face_Hit (Hit) is
          when Flock.Ships.Ship_End_Face => False,
          when Flock.Ships.Ship_Side     =>
            (if Hit.Kind = Lance then Bands.Charge (Face_Hit (Hit)) > 0.0
             else Bands.Charge (Face_Hit (Hit))
                  >= Hit.Damage * Wall_Share (Hit.Kind)),
          when Flock.Ships.Band_Face     => True));

   procedure Absorb
     (Bands : in out Band_Type;
      Hit   : in out Hit_Type);
   --  Take as much of the damage of Hit as what it meets can, and leave the
   --  rest. This is nothing for a hit from inside. A lance empties a wall.

   procedure Recharge
     (Bands  : in out Band_Type;
      Amount : Non_Negative_Real);
   --  Give each wall this Amount, as far as it has room

end Flock.Builds.Bands;
