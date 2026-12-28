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
         Away : constant Vector_3 :=
                  (if Distance > 0.0 then -Normalise (Offset)
                   elsif Boid.Id < Neighbour.Id then (1.0, 0.0, 0.0)
                   else (-1.0, 0.0, 0.0));
         Gap  : constant Non_Negative_Real :=
                  (if Behaviour.Between_Hulls
                   then Real'Max
                          (0.0, Distance - Boid.Radius - Neighbour.Radius)
                   else Distance);
      begin
         if Gap <= Behaviour.Radius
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
