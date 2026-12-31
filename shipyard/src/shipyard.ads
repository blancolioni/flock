with Flock;

package Shipyard is

   pragma Pure;

   --  Ships designed from components, inspired by the design rules of
   --  Traveller. A ship is built around one or more hulls. The mass of a hull
   --  decides how much room there is inside, and the mass of everything
   --  together decides how well the ship flies.
   --
   --  Designs are full size: tonnes, cubic metres, metres and kilonewtons.
   --  Flock flies ships at a scale of 1 to 25, and Shipyard.Builds converts
   --  them. The reach of weapons and sensors is the exception: it is a
   --  distance on the battlefield, in the metres of flock.

   subtype Real is Flock.Real;

   subtype Tonnes is Flock.Non_Negative_Real;
   subtype Cubic_Metres is Flock.Non_Negative_Real;
   subtype Kilonewtons is Flock.Non_Negative_Real;

   subtype Power_Units is Flock.Non_Negative_Real;
   --  The same as Needs and Output in Flock.Builds.Modular

   subtype Credits is Flock.Non_Negative_Real;
   --  Only the differences between costs mean something

   subtype Share_Type is Real range 0.0 .. 1.0;

end Shipyard;
