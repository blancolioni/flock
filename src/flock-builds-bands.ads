with Flock.Ships;

package Flock.Builds.Bands is

   --  Two bands of bent space, one above and one below a ship, that come
   --  with its drive. Nothing gets through them, in either direction.
   --  Between them, a wall protects each side. Walls take damage before the
   --  ship does, and come back slowly. The bow and the stern are open.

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

   function Can_Stop
     (Bands : Band_Type;
      Hit   : Hit_Type)
      return Boolean
   is (Hit.Origin /= Inside_Bands
       and then
       (case Face_Hit (Hit) is
          when Flock.Ships.Ship_End_Face => False,
          when Flock.Ships.Ship_Side     =>
            Bands.Charge (Face_Hit (Hit)) >= Hit.Damage,
          when Flock.Ships.Band_Face     => True));

   procedure Absorb
     (Bands : in out Band_Type;
      Hit   : in out Hit_Type);
   --  Take as much of the damage of Hit as what it meets can, and leave the
   --  rest. This is nothing for a hit from inside.

   procedure Recharge
     (Bands  : in out Band_Type;
      Amount : Non_Negative_Real);
   --  Give each wall this Amount, as far as it has room

end Flock.Builds.Bands;
