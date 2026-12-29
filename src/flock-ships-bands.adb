package body Flock.Ships.Bands is

   use Flock.Vectors;

   function Length (Ship : Performance_Type) return Real
   is (2.0 * Ship.Radius);

   function Height
     (Ship  : Performance_Type;
      Ahead : Real)
      return Real
   is (Length (Ship) * (Front_Height + Back_Height) / 2.0
       + Ahead * (Front_Height - Back_Height) / Sheet_Length);
   --  How far the bands are from the middle at this place along the ship

   function Outside
     (Ship  : Performance_Type;
      Place : Vector_3;
      Sheet : Sheet_Face)
      return Real
   is (Dot (Place, Outward (Sheet))
       - (if Sheet in Band_Face then Height (Ship, Place.X)
          else Wall_Place * Length (Ship)));
   --  How far Place is beyond Sheet, or negative on the side of the ship

   --------------------
   -- First_Crossing --
   --------------------

   function First_Crossing
     (Ship     : Performance_Type;
      From, To : Vector_3)
      return Crossing_Type
   is
      First : Crossing_Type;
   begin
      for Sheet in Sheet_Face loop
         if Works (Ship, Sheet) then
            declare
               Before : constant Real := Outside (Ship, From, Sheet);
               After  : constant Real := Outside (Ship, To, Sheet);
            begin
               if (Before >= 0.0 and then After < 0.0)
                 or else (Sheet in Band_Face
                          and then Before < 0.0 and then After >= 0.0)
               then
                  declare
                     Share : constant Real := Before / (Before - After);
                     Place : constant Vector_3 := From + (To - From) * Share;
                  begin
                     if abs Place.X <= Sheet_Length / 2.0 * Length (Ship)
                       and then
                         (if Sheet in Band_Face
                          then abs Place.Z <= Band_Width / 2.0 * Length (Ship)
                          else abs Place.Y <= Height (Ship, Place.X))
                       and then (not First.Exists or else Share < First.Share)
                     then
                        First := (True, Sheet, Share, Place);
                     end if;
                  end;
               end if;
            end;
         end if;
      end loop;
      return First;
   end First_Crossing;

   ---------------
   -- Is_Inside --
   ---------------

   function Is_Inside
     (Ship  : Performance_Type;
      Place : Vector_3)
      return Boolean
   is (Ship.Has_Bands
       and then abs Place.X <= Sheet_Length / 2.0 * Length (Ship)
       and then (for all Sheet in Sheet_Face =>
                   Outside (Ship, Place, Sheet) < 0.0));

end Flock.Ships.Bands;
