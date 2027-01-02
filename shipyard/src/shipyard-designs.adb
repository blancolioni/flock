with Flock.Computers;
with Flock.Ships;

with Shipyard.Layouts;

package body Shipyard.Designs is

   use type Flock.Real;

   use Shipyard.Components;

   Room_Per_Hardpoint : constant := 300.0;

   Jump_Reach : constant := 10.0;
   --  In light years, for a ship that would only be a jump drive

   Rounding : constant := 1.0E-9;
   --  A hull can be exactly full, so ignore a difference of this share

   function Total
     (Design : Ship_Design;
      Value  : not null access
        function (Component : Component_Type) return Flock.Non_Negative_Real)
      return Flock.Non_Negative_Real;

   ---------
   -- Add --
   ---------

   procedure Add
     (Design    : in out Ship_Design;
      Component : Shipyard.Components.Component_Type;
      Position  : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
      Size      : Size_Type              := Cube)
   is
   begin
      Design.Items.Append
        (Item_Type'
           (Component, Position, Size,
            Hull => Design.Hull_Count
                    + (if Component.Kind = Hull then 1 else 0)));
   end Add;

   ----------------
   -- Components --
   ----------------

   function Components
     (Design : Ship_Design)
      return Shipyard.Components.Component_Array
   is ([for I in 1 .. Design.Items.Last_Index =>
          Design.Items (I).Component]);

   --------------
   -- Contents --
   --------------

   function Contents
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Shipyard.Components.Component_Array
   is ([for Item of Design.Items
        when Item.Hull = Index and then Item.Component.Kind /= Hull =>
          Item.Component]);

   ----------
   -- Cost --
   ----------

   function Cost (Design : Ship_Design) return Credits
   is (Total (Design, Shipyard.Components.Cost'Access));

   -----------
   -- Count --
   -----------

   function Count
     (Design : Ship_Design;
      Kind   : Shipyard.Components.Component_Kind)
      return Natural
   is ([for Item of Design.Items =>
          (if Item.Component.Kind = Kind then 1 else 0)]'Reduce ("+", 0));

   ------------
   -- Create --
   ------------

   function Create
     (Name : String)
      return Ship_Design
   is (Name  => Ada.Strings.Unbounded.To_Unbounded_String (Name),
       Items => <>);

   ----------------
   -- Hardpoints --
   ----------------

   function Hardpoints (Design : Ship_Design) return Positive
   is (1 + Natural
         (Real'Floor
            (Real'Min (Design.Room / Room_Per_Hardpoint,
                       Real (Flock.Ships.Max_Weapons - 1)))));

   ----------
   -- Hull --
   ----------

   function Hull
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Shipyard.Components.Component_Type
   is
   begin
      for Item of Design.Items loop
         if Item.Component.Kind = Hull and then Item.Hull = Index then
            return Item.Component;
         end if;
      end loop;
      raise Constraint_Error with "no such hull";
   end Hull;

   ----------------
   -- Hull_Count --
   ----------------

   function Hull_Count (Design : Ship_Design) return Natural
   is (Design.Count (Hull));

   -------------
   -- Is_Size --
   -------------

   function Is_Size (Size : Size_Type) return Boolean is
      Missing : constant Natural :=
                  (if Size.X = 0.0 then 1 else 0)
                  + (if Size.Y = 0.0 then 1 else 0)
                  + (if Size.Z = 0.0 then 1 else 0);
   begin
      return Missing in 1 | 3
        and then Size.X >= 0.0 and then Size.Y >= 0.0 and then Size.Z >= 0.0;
   end Is_Size;

   -----------
   -- Items --
   -----------

   function Items (Design : Ship_Design) return Item_Array
   is ([for I in 1 .. Design.Items.Last_Index => Design.Items (I)]);

   ----------------
   -- Jump_Range --
   ----------------

   function Jump_Range (Design : Ship_Design) return Light_Years is

      function Jump_Mass
        (Component : Component_Type)
         return Flock.Non_Negative_Real
      is (if Component.Kind = Jump_Drive
          then Shipyard.Components.Mass (Component) else 0.0);

      Drives : constant Tonnes := Total (Design, Jump_Mass'Access);
   begin
      return (if Drives = 0.0 then 0.0
              else Jump_Reach * Drives / Design.Mass);
   end Jump_Range;

   ----------
   -- Mass --
   ----------

   function Mass (Design : Ship_Design) return Tonnes
   is (Total (Design, Shipyard.Components.Mass'Access));

   ----------
   -- Name --
   ----------

   function Name (Design : Ship_Design) return String
   is (Ada.Strings.Unbounded.To_String (Design.Name));

   ------------------
   -- Power_Needed --
   ------------------

   function Power_Needed (Design : Ship_Design) return Power_Units
   is (Total (Design, Shipyard.Components.Power_Needed'Access));

   ------------------
   -- Power_Output --
   ------------------

   function Power_Output (Design : Ship_Design) return Power_Units is

      function Output_Of
        (Component : Component_Type)
         return Flock.Non_Negative_Real
      is (if Component.Kind = Power_Plant then Output (Component) else 0.0);

   begin
      return Total (Design, Output_Of'Access);
   end Power_Output;

   --------------------
   -- Point_Defences --
   --------------------

   function Point_Defences (Design : Ship_Design) return Natural
   is ([for Item of Design.Items =>
          (if Item.Component.Kind = Weapon
             and then Shipyard.Components.Laser (Item.Component).Point_Defence
           then 1 else 0)]'Reduce ("+", 0));

   --------------
   -- Problems --
   --------------

   function Problems (Design : Ship_Design) return Problem_Set is
      Room : constant Cubic_Metres := Design.Room;
   begin
      return
        [No_Hull          => Design.Hull_Count = 0,
         Too_Full         =>
           (for some I in 1 .. Design.Hull_Count =>
              Design.Used (I)
                > Shipyard.Components.Room (Design.Hull (I))
                  * (1.0 + Rounding)),
         Bad_Layout       =>
           Design.Hull_Count > 0
             and then Shipyard.Layouts.Faults (Design)'Length > 0,
         No_Computer      => Design.Count (Computer) = 0,
         No_Bridge        => Design.Count (Bridge) = 0,
         Too_Many_Bridges => Design.Count (Bridge) > 1,
         Bridge_Too_Small =>
           (for some Item of Design.Items =>
              Item.Component.Kind = Bridge
              and then Room > Largest_Ship
                                (Shipyard.Components.Size (Item.Component))),
         Too_Many_Computers =>
           Design.Count (Computer) > Flock.Computers.Max_Computers,
         Too_Many_Weapons =>
           Design.Point_Defences > Design.Hardpoints
             or else Design.Count (Weapon) - Design.Point_Defences
                     > Design.Hardpoints
             or else Design.Count (Weapon) > Flock.Ships.Max_Weapons,
         Too_Many_Shields => Design.Count (Shield_Generator) > 1,
         Too_Many_ECMs    => Design.Count (ECM) > 1,
         No_Drive         => Design.Count (Drive) = 0,
         No_Thrusters     => Design.Count (Thrusters) = 0,
         No_Power_Plant   => Design.Count (Power_Plant) = 0,
         No_Fuel          => Design.Count (Fuel_Tank) = 0,
         Short_Of_Power   =>
           Design.Power_Output < Design.Power_Needed * (1.0 - Rounding)];
   end Problems;

   ----------
   -- Room --
   ----------

   function Room (Design : Ship_Design) return Cubic_Metres is

      function Room_Of
        (Component : Component_Type)
         return Flock.Non_Negative_Real
      is (if Component.Kind = Hull then Room (Component) else 0.0);

   begin
      return Total (Design, Room_Of'Access);
   end Room;

   -----------
   -- Total --
   -----------

   function Total
     (Design : Ship_Design;
      Value  : not null access
        function (Component : Component_Type) return Flock.Non_Negative_Real)
      return Flock.Non_Negative_Real
   is
   begin
      return Sum : Flock.Non_Negative_Real := 0.0 do
         for Item of Design.Items loop
            Sum := @ + Value (Item.Component);
         end loop;
      end return;
   end Total;

   ----------
   -- Used --
   ----------

   function Used
     (Design : Ship_Design;
      Index  : Hull_Index)
      return Cubic_Metres
   is
   begin
      return Sum : Cubic_Metres := 0.0 do
         for Component of Design.Contents (Index) loop
            Sum := @ + Volume (Component);
         end loop;
      end return;
   end Used;

   ----------
   -- Used --
   ----------

   function Used (Design : Ship_Design) return Cubic_Metres
   is (Total (Design, Volume'Access));

end Shipyard.Designs;
