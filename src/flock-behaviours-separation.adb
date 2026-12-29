with Flock.Ships;

package body Flock.Behaviours.Separation is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Separation_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Acceleration : Vector_3 := Zero;

      procedure Add
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      ---------
      -- Add --
      ---------

      procedure Add
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real)
      is
         --  Boids in exactly the same place have no direction between them,
         --  so choose opposite directions for the two using their ids.
         Between : constant Vector_3 := Flock.Boids.Offset (Boid, Neighbour);
         Large   : constant Boolean :=
                     Behaviour.Between_Hulls
                     and then (Flock.Ships.Is_Large (Boid.Ship)
                               or else Flock.Ships.Is_Large (Neighbour.Ship));
         Away : constant Vector_3 :=
                  (if Large and then Norm (Between) > 0.0
                   then -Normalise (Between)
                   elsif Distance > 0.0 then -Normalise (Offset)
                   elsif Boid.Id < Neighbour.Id then (1.0, 0.0, 0.0)
                   else (-1.0, 0.0, 0.0));
         Gap  : constant Non_Negative_Real :=
                  (if Behaviour.Between_Hulls
                   then Real'Max
                          (0.0,
                           (if Large then Norm (Between) else Distance)
                           - Flock.Boids.Girth (Boid)
                           - Flock.Boids.Girth (Neighbour))
                   else Distance);
      begin
         if Flock.Ships.Gives_Way (Boid.Ship, Neighbour.Ship)
           and then not Lands_On (Boid, Neighbour)
           and then Gap <= Behaviour.Radius
           and then (not Behaviour.Teammates_Only
                     or else Neighbour.Team = Boid.Team)
         then
            Acceleration := @ + Away * (1.0 - Gap / Behaviour.Radius);
         end if;
      end Add;

   begin
      World.For_Each_Neighbour
        (Boid,
         Behaviour.Radius
         + (if Behaviour.Between_Hulls
            then Boid.Radius + World.Largest_Radius else 0.0),
         Add'Access);
      return Acceleration * Boid.Mass;
   end Force;

end Flock.Behaviours.Separation;
