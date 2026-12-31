with Ada.Containers.Vectors;

with Flock.Vectors;

package Flock.Cockpits is

   --  What a pilot sees around the view. It is only for the viewer, and does
   --  not change how a ship flies.

   type Place_Type is
     (Top_Left,    Top,    Top_Right,
      Left,        Centre, Right,
      Bottom_Left, Bottom, Bottom_Right);

   type Component_Type is
     (Crosshair,
      Markers,
      --  Around the target and missiles that come in
      Target, Scanner, Speed, Engine, Fuel, Hull, Shields, Walls,
      Missiles, Pods,
      --  Those that are left
      Computer,
      --  Whether it works, and what it orders
      Damage,
      --  How well each part is
      Diagram,
      --  The same, in a drawing of the ship
      Report,
      --  What happens to the parts
      Warnings);

   subtype Overlay_Type is Component_Type range Crosshair .. Markers;
   --  These are drawn over the view itself, so they go in the centre, and
   --  nothing else does

   package Component_Vectors is
     new Ada.Containers.Vectors (Positive, Component_Type);

   type Layout_Type is array (Place_Type) of Component_Vectors.Vector;

   type Frame_Type is
     (By_Size,
      --  A bridge for large ships, and a canopy for the others
      None, Canopy, Bridge);
   --  What holds the windows

   subtype Chosen_Frame is Frame_Type range None .. Bridge;

   type Cockpit_Type is
      record
         Has_Position : Boolean := False;
         Position     : Flock.Vectors.Vector_3;
         --  The eyes of the pilot, with forward as X, up as Y and right as Z.
         --  Without it, the viewer finds a place on top of the ship.
         Frame        : Frame_Type := By_Size;
         Layout       : Layout_Type;
         --  If this is empty, the viewer has a default
      end record;

   function Has_Layout (Cockpit : Cockpit_Type) return Boolean
   is (for some Components of Cockpit.Layout => not Components.Is_Empty);

end Flock.Cockpits;
