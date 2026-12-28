package body Flock.Worlds is

   --------------
   -- Add_Boid --
   --------------

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type)
   is
   begin
      World.Boids.Append (Boid);
   end Add_Boid;

   ------------------
   -- Add_Obstacle --
   ------------------

   procedure Add_Obstacle
     (World    : in out World_Type;
      Obstacle : Flock.Obstacles.Obstacle_Type)
   is
   begin
      World.Obstacles.Append (Obstacle);
   end Add_Obstacle;

   ------------
   -- Create --
   ------------

   function Create
     (Gravity : Flock.Gravity.Gravity_Interface'Class)
      return World_Type
   is
   begin
      return World : World_Type do
         World.Gravity := Gravity_Holders.To_Holder (Gravity);
      end return;
   end Create;

   ------------------------
   -- For_Each_Neighbour --
   ------------------------

   procedure For_Each_Neighbour
     (World   : World_Type;
      Boid    : Flock.Boids.Boid_Type;
      Radius  : Non_Negative_Real;
      Process : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real))
   is
      use Flock.Vectors;
   begin
      for Other of World.Boids loop
         if Other.Id /= Boid.Id then
            declare
               Offset   : constant Vector_3 := Other.Position - Boid.Position;
               Distance : constant Non_Negative_Real := Norm (Offset);
            begin
               if Distance <= Radius then
                  Process (Other, Offset, Distance);
               end if;
            end;
         end if;
      end loop;
   end For_Each_Neighbour;

   ----------
   -- Step --
   ----------

   procedure Step
     (World     : in out World_Type;
      Forces    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   is
   begin
      for I in Forces'Range loop
         declare
            Boid : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            Flock.Boids.Update
              (Boid      => Boid,
               Force     => Forces (I),
               Gravity   => World.Gravity_At (Boid.Position),
               Time_Step => Time_Step);
         end;
      end loop;
      World.Step_Count := @ + 1;
      World.Time := @ + Time_Step;
   end Step;

end Flock.Worlds;
