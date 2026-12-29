with Flock.Vectors;

package Flock.Ships.Bands is

   --  Where the bands and walls of a ship are, for what flies into them. All
   --  four are flat sheets, further from the ship than its hull. The bands
   --  are further apart in front than behind, and the walls fill the space
   --  between them. The viewer draws them in the same place.
   --  Places are in metres from the centre of the ship, in its directions
   --  (see To_Ship).

   Sheet_Length : constant := 1.25;
   Band_Width   : constant := 0.95;
   Front_Height : constant := 0.34;
   Back_Height  : constant := 0.2;
   Wall_Place   : constant := 0.36 * Band_Width;
   --  All as a share of the length of the ship. The heights are those of the
   --  bands at their ends, and Wall_Place that of the walls, from the middle.

   subtype Sheet_Face is Ship_Face range Left_Side .. Bottom;

   function Works
     (Ship  : Performance_Type;
      Sheet : Sheet_Face)
      return Boolean
   is (Ship.Has_Bands
       and then (Sheet in Band_Face or else Ship.Walls (Sheet) > 0.0));
   --  A wall works until it is empty

   type Crossing_Type (Exists : Boolean := False) is
      record
         case Exists is
            when True  =>
               Sheet : Sheet_Face;
               Share : Real range 0.0 .. 1.0;
               --  How far along the way
               Place : Flock.Vectors.Vector_3;
            when False =>
               null;
         end case;
      end record;

   function First_Crossing
     (Ship     : Performance_Type;
      From, To : Flock.Vectors.Vector_3)
      return Crossing_Type;
   --  Where something that goes From one place To another first meets a sheet
   --  that works. Walls only stop what comes from outside, and bands what
   --  comes from either side.

   function Is_Inside
     (Ship  : Performance_Type;
      Place : Flock.Vectors.Vector_3)
      return Boolean;
   --  Whether a place is between the four sheets of a ship that has bands

end Flock.Ships.Bands;
