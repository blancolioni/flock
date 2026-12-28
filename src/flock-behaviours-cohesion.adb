package body Flock.Behaviours.Cohesion is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Cohesion_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Total : Vector_3 := Zero;
      Count : Natural  := 0;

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
         pragma Unreferenced (Distance);
      begin
         if Neighbour.Team = Boid.Team then
            Total := @ + Offset;
            Count := @ + 1;
         end if;
      end Add;

   begin
      World.For_Each_Neighbour (Boid, Behaviour.Radius, Add'Access);
      return (if Count = 0 then Zero
              else Total / Real (Count)
                   * (Boid.Mass / Behaviour.Response_Time ** 2));
   end Force;

end Flock.Behaviours.Cohesion;
