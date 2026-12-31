with Ada.Containers.Vectors;

with Flock.Vectors;

package Flock.Routes is

   type Waypoint_Type is
      record
         Position  : Flock.Vectors.Vector_3;
         Radius    : Positive_Real := 1.0;
         --  A team has arrived when its centre is within Radius of Position
         Max_Speed : Positive_Real := Real'Last;
         --  If this is a haven, boids that are faster cannot stop there, and
         --  have not arrived
      end record;

   package Waypoint_Vectors is
     new Ada.Containers.Vectors (Positive, Waypoint_Type);

   type Route_Type is
      record
         Waypoints : Waypoint_Vectors.Vector;
         Repeats   : Boolean := False;
         --  Whether to go back to the first waypoint after the last one.
         --  Otherwise, the last waypoint stays the goal.
      end record;

end Flock.Routes;
