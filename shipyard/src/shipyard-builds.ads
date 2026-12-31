with Flock.Builds.Modular;

with Shipyard.Designs;

package Shipyard.Builds is

   --  Turns designs into ships that flock can fly and shoot at

   function To_Build
     (Design : Shipyard.Designs.Ship_Design)
      return Flock.Builds.Modular.Modular_Build
   with Pre => Design.Can_Be_Built;
   --  The ship as good as new, with full tanks, at the scale of flock.
   --  Lengths and forces are divided by that, and masses stay as they are.
   --  Accelerations are therefore also divided by it, and turn rates are
   --  those of the full-size ship. Its parts are in the order of the
   --  components of Design.

end Shipyard.Builds;
