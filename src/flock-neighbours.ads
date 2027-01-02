with Flock.Boids;
with Flock.Vectors;

private with Ada.Containers.Indefinite_Holders;

package Flock.Neighbours is

   --  Finds boids that are near a place. Boids are large, so this keeps what
   --  a search needs close together in memory, and does not look at the rest.

   type Spot_Type is
      record
         Index    : Positive;
         --  The place of the boid in the vector
         Position : Flock.Vectors.Vector_3;
         Id       : Boid_Id;
         Team     : Team_Id;
         Wing     : Natural;
      end record;

   type Spot_Array is array (Positive range <>) of Spot_Type;

   type Neighbour_Index is private;
   --  Where all boids are. It is out of date as soon as one of them moves,
   --  comes or goes.

   function Is_Ready (Index : Neighbour_Index) return Boolean;
   --  Whether it has been built since it was created or cleared

   procedure Clear (Index : in out Neighbour_Index);
   --  Do this when it gets out of date

   procedure Build
     (Index : in out Neighbour_Index;
      Boids : Flock.Boids.Boid_Vectors.Vector)
   with Post => Is_Ready (Index);

   function Find
     (Index : Neighbour_Index;
      Id    : Boid_Id)
      return Natural
   with Pre => Is_Ready (Index);
   --  The place in the vector of the boid with this Id, or zero

   function Around
     (Index    : Neighbour_Index;
      Position : Flock.Vectors.Vector_3;
      Radius   : Non_Negative_Real)
      return Spot_Array
   with Pre => Is_Ready (Index);
   --  All boids within Radius of Position, in the order of the vector. There
   --  can be others that are only just further away, so callers have to check
   --  the distance.

private

   package Spot_Holders is
     new Ada.Containers.Indefinite_Holders (Spot_Array);

   type Neighbour_Index is
      record
         Spots : Spot_Holders.Holder;
      end record;

   function Is_Ready (Index : Neighbour_Index) return Boolean
   is (not Index.Spots.Is_Empty);

end Flock.Neighbours;
