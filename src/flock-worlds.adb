package body Flock.Worlds is

   procedure Move_Obstacles
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);

   procedure Remove_Lost_Boids
     (World     : in out World_Type'Class;
      Starts    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real);
   --  Remove boids that hit an obstacle during the last step. Starts has the
   --  position of each boid before the step.

   procedure Count_Contacts (World : in out World_Type'Class);

   procedure Update_Journeys (World : in out World_Type'Class);
   --  Give a new goal to each team that has reached its present one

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

   --------------------
   -- Count_Contacts --
   --------------------

   procedure Count_Contacts (World : in out World_Type'Class) is
      use Flock.Vectors;
      Touching : Boid_Pair_Sets.Set;
   begin
      for I in 1 .. World.Boids.Last_Index loop
         declare
            A : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            for J in I + 1 .. World.Boids.Last_Index loop
               declare
                  B : Flock.Boids.Boid_Type renames World.Boids (J);
               begin
                  if Norm (B.Position - A.Position) < A.Radius + B.Radius then
                     Touching.Insert ((A.Id, B.Id));
                  end if;
               end;
            end loop;
         end;
      end loop;
      World.Contacts := @
        + Natural (Touching.Difference (World.Touching).Length);
      World.Touching := Touching;
   end Count_Contacts;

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

   --------------------
   -- Move_Obstacles --
   --------------------

   procedure Move_Obstacles
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;
   begin
      for Obstacle of World.Obstacles loop
         Obstacle.Position := @ + Obstacle.Velocity * Time_Step;
      end loop;
   end Move_Obstacles;

   -----------------------
   -- Remove_Lost_Boids --
   -----------------------

   procedure Remove_Lost_Boids
     (World     : in out World_Type'Class;
      Starts    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;

      function Hit
        (Boid     : Flock.Boids.Boid_Type;
         Start    : Vector_3;
         Obstacle : Flock.Obstacles.Obstacle_Type)
         return Boolean
      is (Distance_To_Segment
            (Start  =>
               Start - (Obstacle.Position - Obstacle.Velocity * Time_Step),
             Finish => Boid.Position - Obstacle.Position)
          < Boid.Radius + Obstacle.Radius);
      --  Checking the whole path, and not only where it ends, stops fast
      --  boids from jumping over small obstacles.

   begin
      for I in reverse Starts'Range loop
         if (for some Obstacle of World.Obstacles =>
               Hit (World.Boids (I), Starts (I), Obstacle))
         then
            World.Boids.Delete (I);
            World.Lost := @ + 1;
         end if;
      end loop;
   end Remove_Lost_Boids;

   ---------------
   -- Set_Route --
   ---------------

   procedure Set_Route
     (World : in out World_Type;
      Team  : Team_Id;
      Route : Flock.Routes.Route_Type;
      First : Positive := 1)
   is
   begin
      World.Journeys.Include
        (Team, (Route => Route, Current => First, others => <>));
   end Set_Route;

   ----------
   -- Step --
   ----------

   procedure Step
     (World     : in out World_Type;
      Forces    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   is
      Starts : Flock.Vectors.Vector_Array (Forces'Range);
   begin
      for I in Forces'Range loop
         declare
            Boid : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            Starts (I) := Boid.Position;
            for Obstacle of World.Obstacles loop
               Flock.Boids.Apply_Drag
                 (Boid         => Boid,
                  Air_Density  =>
                    Flock.Obstacles.Air_Density (Obstacle, Boid.Position),
                  Air_Velocity => Obstacle.Velocity,
                  Time_Step    => Time_Step);
            end loop;
            Flock.Boids.Update
              (Boid      => Boid,
               Force     => Forces (I),
               Gravity   => World.Gravity_At (Boid.Position),
               Time_Step => Time_Step);
         end;
      end loop;

      Move_Obstacles (World, Time_Step);
      Remove_Lost_Boids (World, Starts, Time_Step);
      Count_Contacts (World);
      Update_Journeys (World);

      World.Step_Count := @ + 1;
      World.Time := @ + Time_Step;
   end Step;

   ---------------------
   -- Update_Journeys --
   ---------------------

   procedure Update_Journeys (World : in out World_Type'Class) is
      use Flock.Vectors;
   begin
      for Position in World.Journeys.Iterate loop
         declare
            Journey  : Journey_Type renames World.Journeys (Position);
            Waypoint : constant Flock.Routes.Waypoint_Type :=
                         Journey.Route.Waypoints (Journey.Current);
            Total    : Vector_3 := Zero;
            Count    : Natural  := 0;
         begin
            for Boid of World.Boids loop
               if Boid.Team = Journey_Maps.Key (Position) then
                  Total := @ + Boid.Position;
                  Count := @ + 1;
               end if;
            end loop;

            if Count > 0
              and then not Journey.Finished
              and then Norm (Total / Real (Count) - Waypoint.Position)
                       <= Waypoint.Radius
            then
               Journey.Reached := @ + 1;
               if Journey.Current < Journey.Route.Waypoints.Last_Index then
                  Journey.Current := @ + 1;
               elsif Journey.Route.Repeats then
                  Journey.Current := 1;
               else
                  Journey.Finished := True;
               end if;
            end if;
         end;
      end loop;
   end Update_Journeys;

end Flock.Worlds;
