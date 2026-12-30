with Ada.Containers.Vectors;

private package Flock.Worlds.Missile_Combat is

   --  The missiles of World's fighters

   package Hit_Vectors is
     new Ada.Containers.Vectors (Positive, Flock.Builds.Hit_Type,
                                 "=" => Flock.Builds."=");

   type Damage_Array is array (Positive range <>) of Hit_Vectors.Vector;
   --  What hits each boid in one step

   Notice_Range : constant := 100.0;
   --  A pilot notices a missile that chases its ship within this distance

   ECM_Radius : constant := 150.0;

   ECM_Cost   : constant := 50.0;
   --  Energy that using it takes. This is what it costs the player in
   --  Oolite: 20 per second for 2.5 seconds. A ship from there needs more
   --  than this left to use it.

   function Is_Hidden
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Position : Flock.Vectors.Vector_3)
      return Boolean;
   --  Whether an obstacle hides Position from Boid, a fighter

   function Is_In_Way
     (World     : World_Type'Class;
      Boid      : Flock.Boids.Boid_Type;
      From      : Flock.Vectors.Vector_3;
      Direction : Flock.Vectors.Vector_3;
      Reach     : Non_Negative_Real)
      return Boolean;
   --  Whether a teammate of Boid is near the line From there in Direction

   procedure Fly
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real;
      Damage    : in out Damage_Array);
   --  Move all missiles after the ships have moved, and add what those that
   --  explode do to Damage

   procedure Jam
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Let ships with ECM destroy missiles

   procedure Shoot_Down
     (World : in out World_Type'Class;
      Index : Positive);
   --  Remove a missile that a laser has hit

   procedure Launch
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Let pilots launch missiles at the targets that they have chosen

end Flock.Worlds.Missile_Combat;
