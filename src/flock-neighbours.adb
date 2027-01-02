package body Flock.Neighbours is

   pragma Validity_Checks (Off);
   --  Around compares numbers millions of times each second. They were
   --  checked when the boids moved.

   ------------
   -- Around --
   ------------

   function Around
     (Index    : Neighbour_Index;
      Position : Flock.Vectors.Vector_3;
      Radius   : Non_Negative_Real)
      return Spot_Array
   is
      Reference : constant Spot_Holders.Constant_Reference_Type :=
                    Index.Spots.Constant_Reference;
      Spots : Spot_Array renames Reference.Element.all;

      Large : constant := 1.0E100;
      --  The square of this is still a number
      Limit : constant Real := Real'Min (Radius, Large) ** 2 * (1.0 + 1.0E-9);
      --  A little further than Radius, so that rounding does not matter

      Found : Spot_Array (1 .. Spots'Length);
      Count : Natural := 0;
   begin
      for I in Spots'Range loop
         if (Spots (I).Position.X - Position.X) ** 2
           + (Spots (I).Position.Y - Position.Y) ** 2
           + (Spots (I).Position.Z - Position.Z) ** 2 <= Limit
         then
            Count := @ + 1;
            Found (Count) := Spots (I);
         end if;
      end loop;
      return Found (1 .. Count);
   end Around;

   -----------
   -- Build --
   -----------

   procedure Build
     (Index : in out Neighbour_Index;
      Boids : Flock.Boids.Boid_Vectors.Vector)
   is
      function New_Spot
        (I    : Positive;
         Boid : Flock.Boids.Boid_Type)
         return Spot_Type
      is (I, Boid.Position, Boid.Id, Boid.Team, Boid.Wing);
   begin
      Index.Spots.Replace_Element
        ([for I in 1 .. Boids.Last_Index => New_Spot (I, Boids (I))]);
   end Build;

   -----------
   -- Clear --
   -----------

   procedure Clear (Index : in out Neighbour_Index) is
   begin
      Index.Spots.Clear;
   end Clear;

   ----------
   -- Find --
   ----------

   function Find
     (Index : Neighbour_Index;
      Id    : Boid_Id)
      return Natural
   is
      Reference : constant Spot_Holders.Constant_Reference_Type :=
                    Index.Spots.Constant_Reference;
      Spots : Spot_Array renames Reference.Element.all;
   begin
      for I in Spots'Range loop
         if Spots (I).Id = Id then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

end Flock.Neighbours;
