with Flock.Boids;
with Flock.Gravity;
with Flock.Obstacles;
with Flock.Vectors;

private with Ada.Containers.Indefinite_Holders;

package Flock.Worlds is

   type World_Type is tagged private;

   function Create
     (Gravity : Flock.Gravity.Gravity_Interface'Class)
      return World_Type;

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type)
   with Pre'Class => not World.Contains (Boid.Id);

   procedure Add_Obstacle
     (World    : in out World_Type;
      Obstacle : Flock.Obstacles.Obstacle_Type);

   function Contains
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean;

   function Boid_Count (World : World_Type) return Natural;

   function Boids
     (World : World_Type)
      return Flock.Boids.Boid_Vectors.Vector;

   procedure For_Each_Neighbour
     (World   : World_Type;
      Boid    : Flock.Boids.Boid_Type;
      Radius  : Non_Negative_Real;
      Process : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real));
   --  Call Process for every other boid within Radius of Boid.
   --  Offset is the vector from Boid to Neighbour, and Distance its norm.

   function Obstacles
     (World : World_Type)
      return Flock.Obstacles.Obstacle_Vectors.Vector;

   function Gravity_At
     (World    : World_Type;
      Position : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3;

   function Step_Count (World : World_Type) return Natural;

   function Time (World : World_Type) return Non_Negative_Real;
   --  Simulated seconds since the world was created

   procedure Step
     (World     : in out World_Type;
      Forces    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   with Pre'Class => Forces'First = 1
     and then Forces'Last = World.Boid_Count;
   --  Advance the world. Forces has the thrust wanted by each boid, in the
   --  same order as Boids.

private

   package Gravity_Holders is
     new Ada.Containers.Indefinite_Holders
       (Flock.Gravity.Gravity_Interface'Class, Flock.Gravity."=");

   type World_Type is tagged
      record
         Gravity    : Gravity_Holders.Holder;
         Boids      : Flock.Boids.Boid_Vectors.Vector;
         Obstacles  : Flock.Obstacles.Obstacle_Vectors.Vector;
         Step_Count : Natural           := 0;
         Time       : Non_Negative_Real := 0.0;
      end record;

   function Contains
     (World : World_Type;
      Id    : Boid_Id)
      return Boolean
   is (for some Boid of World.Boids => Boid.Id = Id);

   function Boid_Count (World : World_Type) return Natural
   is (World.Boids.Last_Index);

   function Boids
     (World : World_Type)
      return Flock.Boids.Boid_Vectors.Vector
   is (World.Boids);

   function Obstacles
     (World : World_Type)
      return Flock.Obstacles.Obstacle_Vectors.Vector
   is (World.Obstacles);

   function Gravity_At
     (World    : World_Type;
      Position : Flock.Vectors.Vector_3)
      return Flock.Vectors.Vector_3
   is (World.Gravity.Constant_Reference.Acceleration
         (Position, World.Obstacles));

   function Step_Count (World : World_Type) return Natural
   is (World.Step_Count);

   function Time (World : World_Type) return Non_Negative_Real
   is (World.Time);

end Flock.Worlds;
