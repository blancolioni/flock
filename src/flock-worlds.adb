with Ada.Containers.Vectors;
with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Worlds is

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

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

   function View_Cosine
     (Senses : Flock.Boids.Senses_Type)
      return Real
   is (if Senses.Field_Of_View >= Flock.Boids.Full_Circle then -1.0
       else Real_Functions.Cos (Senses.Field_Of_View / 2.0));
   --  The cosine of the angle from straight ahead to the edge of the view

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
      World.Largest := Real'Max (@, Boid.Radius);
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

   -----------------------
   -- For_Each_Teammate --
   -----------------------

   procedure For_Each_Teammate
     (World   : World_Type;
      Boid    : Flock.Boids.Boid_Type;
      Radius  : Non_Negative_Real;
      Process : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real))
   is
      use Flock.Vectors;

      type Sighting is
         record
            Neighbour : Flock.Boids.Boid_Type;
            Offset    : Flock.Vectors.Vector_3;
            Distance  : Non_Negative_Real;
         end record;

      package Sighting_Vectors is
        new Ada.Containers.Vectors (Positive, Sighting);

      Nearest : Sighting_Vectors.Vector;
      --  The nearest teammates so far, nearest first

      Limit : constant Positive := Boid.Senses.Max_Teammates;

      Heading : constant Vector_3 := Flock.Boids.Heading (Boid);
      Length  : constant Real := Norm (Heading);
      Edge    : constant Real :=
                  (if Length = 0.0 then -1.0 else View_Cosine (Boid.Senses));
      --  A free boid that is not moving can see all around

      procedure Look
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Flock.Vectors.Vector_3;
         Distance  : Non_Negative_Real);

      ----------
      -- Look --
      ----------

      procedure Look
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Flock.Vectors.Vector_3;
         Distance  : Non_Negative_Real)
      is
         Place : Positive := Nearest.Last_Index + 1;
      begin
         if Neighbour.Team /= Boid.Team
           or else (Edge > -1.0
                    and then Dot (Offset, Heading)
                             < Edge * Distance * Length)
         then
            return;
         elsif Limit = Positive'Last then
            Process (Neighbour, Offset, Distance);
            return;
         end if;

         while Place > 1 and then Nearest (Place - 1).Distance > Distance loop
            Place := @ - 1;
         end loop;
         if Place <= Limit then
            Nearest.Insert (Place, Sighting'(Neighbour, Offset, Distance));
            if Nearest.Last_Index > Limit then
               Nearest.Delete_Last;
            end if;
         end if;
      end Look;

   begin
      World.For_Each_Neighbour (Boid, Radius, Look'Access);
      for Item of Nearest loop
         Process (Item.Neighbour, Item.Offset, Item.Distance);
      end loop;
   end For_Each_Teammate;

   ----------------
   -- Move_Apart --
   ----------------

   procedure Move_Apart
     (World : in out World_Type;
      Gap   : Non_Negative_Real)
   is
      use Flock.Vectors;

      Slack : Positive_Real := 1.0E-3;
      --  Going a little further than needed, and more so each time round,
      --  makes this finish soon even in a crowd
      Moved : Boolean := True;
   begin
      while Moved loop
         Moved := False;
         for I in 1 .. World.Boids.Last_Index loop
            for J in I + 1 .. World.Boids.Last_Index loop
               declare
                  A      : Flock.Boids.Boid_Type renames World.Boids (I);
                  B      : Flock.Boids.Boid_Type renames World.Boids (J);
                  Offset : constant Vector_3 := B.Position - A.Position;
                  Wanted : constant Real := A.Radius + B.Radius + Gap;
                  Push   : constant Vector_3 :=
                             (if Offset = Zero then (1.0, 0.0, 0.0)
                              else Normalise (Offset))
                             * ((Wanted - Norm (Offset)) / 2.0 + Slack);
               begin
                  if Norm (Offset) < Wanted then
                     A.Position := @ - Push;
                     B.Position := @ + Push;
                     Moved := True;
                  end if;
               end;
            end loop;
         end loop;
         Slack := @ * 1.2;
      end loop;
   end Move_Apart;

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

   ----------------
   -- Set_Senses --
   ----------------

   procedure Set_Senses
     (World  : in out World_Type;
      Senses : Flock.Boids.Senses_Type)
   is
   begin
      for Boid of World.Boids loop
         Boid.Senses := Senses;
      end loop;
   end Set_Senses;

   --------------
   -- Set_Ship --
   --------------

   procedure Set_Ship
     (World : in out World_Type;
      Team  : Team_Id;
      Ship  : Flock.Ships.Ship_Type)
   is
   begin
      for Boid of World.Boids loop
         if Boid.Team = Team then
            Flock.Boids.Board (Boid, Ship);
            World.Largest := Real'Max (@, Boid.Radius);
         end if;
      end loop;
   end Set_Ship;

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
            case Boid.Flight is
               when Flock.Boids.Free =>
                  for Obstacle of World.Obstacles loop
                     Flock.Boids.Apply_Drag
                       (Boid         => Boid,
                        Air_Density  =>
                          Flock.Obstacles.Air_Density
                            (Obstacle, Boid.Position),
                        Air_Velocity => Obstacle.Velocity,
                        Time_Step    => Time_Step);
                  end loop;
                  Flock.Boids.Update
                    (Boid      => Boid,
                     Force     => Forces (I),
                     Gravity   => World.Gravity_At (Boid.Position),
                     Time_Step => Time_Step);
               when Flock.Boids.Classic =>
                  Flock.Boids.Fly
                    (Boid      => Boid,
                     Force     => Forces (I),
                     Time_Step => Time_Step);
            end case;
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
