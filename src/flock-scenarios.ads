with Flock.Behaviours;
with Flock.Worlds;

package Flock.Scenarios is

   Asteroid_Radius : constant := 10_000.0;
   Asteroid_Mass   : constant := 1.0E16;
   Asteroid_Mu     : constant := Gravitational_Constant * Asteroid_Mass;
   Orbit_Radius    : constant := 15_000.0;

   function Circular_Orbit return Flock.Worlds.World_Type;
   --  A single boid in a circular orbit around an asteroid at the origin.
   --  The orbital speed is about 6.7 m/s, and the period about 3.9 hours.

   function Circular_Orbit_Period return Positive_Real;

   function Random_Flock
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  Boids in empty space, with random positions and velocities.
   --  The same arguments always give the same world.

   function Flocking_Behaviours return Flock.Behaviours.Behaviour_List;
   --  Separation, alignment and cohesion, tuned for Random_Flock

   function Cruising_Behaviours
     (Speed : Positive_Real)
      return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours, while keeping to a cruising speed

   Tour_Waypoint_Count : constant := 4;

   function Grand_Tour
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  Teams that start together at the origin and fly laps of the same
   --  route, with a rock halfway along each leg. Each team starts with a
   --  different waypoint, as far as there are enough of them.

   function Tour_Behaviours return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours, following a route and avoiding obstacles

   Planet_Radius          : constant := 200.0;
   Planet_Surface_Gravity : constant := 1.0;
   Planet_Mu              : constant :=
                              Planet_Surface_Gravity * Planet_Radius ** 2;
   --  A miniature planet: small enough for a flock to fly around in a few
   --  minutes, but far denser than anything real so that gravity matters.

   function Planet_Encounter
     (Boid_Count : Positive;
      Team_Count : Positive;
      Seed       : Integer)
      return Flock.Worlds.World_Type;
   --  A flock heading through moving rocks, straight at a planet with an
   --  atmosphere. The planet is at the origin; the flock starts at -X.

   function Planet_Behaviours
     (Avoid_Obstacles : Boolean)
      return Flock.Behaviours.Behaviour_List;
   --  Flocking_Behaviours and gravity compensation, and obstacle avoidance
   --  if Avoid_Obstacles is True

end Flock.Scenarios;
