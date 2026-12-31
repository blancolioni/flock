with Flock.Builds.Modular;

with Shipyard.Designs;

package Shipyard.Builds is

   --  Turns designs into ships that flock can fly and shoot at

   type Technology_Type is
      record
         Weapons   : Flock.Positive_Real := 1.0;
         --  The damage of lasers, but not of missiles
         Defence   : Flock.Positive_Real := 1.0;
         --  What shields can take and how fast they recharge, and how thick
         --  the armour is for its mass
         Computers : Flock.Positive_Real := 1.0;
         --  Their speed
      end record;
   --  How much better components are than usual. They do not get larger or
   --  heavier, so a design is the same with any technology.

   Standard_Technology : constant Technology_Type := (others => <>);

   function To_Build
     (Design     : Shipyard.Designs.Ship_Design;
      Technology : Technology_Type := Standard_Technology)
      return Flock.Builds.Modular.Modular_Build
   with Pre => Design.Can_Be_Built;
   --  The ship as good as new, with full tanks, at the scale of flock.
   --  Lengths and forces are divided by that, and masses stay as they are.
   --  Accelerations are therefore also divided by it, and turn rates are
   --  those of the full-size ship. Its parts are in the order of the
   --  components of Design.

end Shipyard.Builds;
