with Flock.Worlds.Combat;
with Flock.Worlds.Missile_Combat;
with Flock.Worlds.Rocks;
with Flock.Worlds.Saving;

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

   procedure Count_Contacts (World : in out World_Type'Class)
   with Pre => Flock.Neighbours.Is_Ready (World.Index);

   procedure Catch_Prey
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Remove prey that a hunter can reach, and let hunters rest

   procedure Welcome_Arrivals (World : in out World_Type'Class);
   --  Remove boids that have reached their haven

   procedure Update_Alarm
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Alarm prey that see a hunter, or an alarmed teammate

   procedure Update_Journeys (World : in out World_Type'Class);
   --  Give a new goal to each team that has reached its present one

   function Extent (Boid : Flock.Boids.Boid_Type) return Non_Negative_Real
   is (Real'Max
         (Boid.Radius,
          Flock.Boids.Girth (Boid)
          + (if Flock.Ships.Is_Large (Boid.Ship) then Boid.Ship.Keel
             else 0.0)));
   --  No part of its hull is further from its centre than this

   procedure With_Index
     (World   : World_Type'Class;
      Process : not null access
        procedure (Index : Flock.Neighbours.Neighbour_Index));
   --  Call Process with the index of World, or with a new one if that is out
   --  of date

   procedure Hitch_Pods
     (World : in out World_Type;
      Team  : Team_Id);
   --  Give the ships of Team that have bands as many missile pods as is its
   --  habit

   ------------
   -- Aboard --
   ------------

   function Aboard (World : World_Type) return Boid_Id_Vectors.Vector is
   begin
      return Result : Boid_Id_Vectors.Vector do
         for Deck of World.Decks loop
            for Berth of Deck loop
               if Berth.Id > 0 then
                  Result.Append (Berth.Id);
               end if;
            end loop;
         end loop;
      end return;
   end Aboard;

   --------------
   -- Add_Boid --
   --------------

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type)
   is
   begin
      World.Boids.Append (Boid);
      Flock.Neighbours.Clear (World.Index);
      World.Largest := Real'Max (@, Boid.Radius);
      World.Highest_Id := Boid_Id'Max (@, Boid.Id);
   end Add_Boid;

   --------------
   -- Add_Boid --
   --------------

   procedure Add_Boid
     (World : in out World_Type;
      Boid  : Flock.Boids.Boid_Type;
      Build : Flock.Builds.Build_Interface'Class)
   is
      Crewed : Flock.Boids.Boid_Type := Boid;
   begin
      Flock.Boids.Update_Ship (Crewed, Build);
      World.Add_Boid (Crewed);
      World.Builds.Insert (Boid.Id, Build);
      Fill_Decks (World, Boid.Id, Build);
      Fit_Computers (World, Boid.Id, Build);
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

   ----------------
   -- Backs_Away --
   ----------------

   function Backs_Away
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is
      Safe_Distance : constant := 40.0;
      --  How far to stay outside the reach of a lance
   begin
      return Combat.Fears_Lance (World, Boid, Margin => Safe_Distance);
   end Backs_Away;

   ----------------
   -- Can_Arrive --
   ----------------

   function Can_Arrive
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is
      use Flock.Vectors;
      Haven  : constant Flock.Routes.Waypoint_Type := World.Goal (Boid.Team);
      Offset : constant Vector_3 := Haven.Position - Boid.Position;
   begin
      return Boid.Flight not in Flock.Boids.Ship_Flight
        or else (Boid.Ship.Acceleration > 0.0 and then not Boid.Inert)
        or else (Dot (Offset, Boid.Velocity) > 0.0
                 and then Miss_Distance (Offset, Normalise (Boid.Velocity))
                          <= Haven.Radius)
        or else Boid.Coasting;
   end Can_Arrive;

   --------------------
   -- Can_Shoot_Down --
   --------------------

   function Can_Shoot_Down
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type;
      Index : Positive)
      return Boolean
   is
      use Flock.Vectors;
      Offset     : constant Vector_3 :=
                     World.Missiles (Index).Position - Boid.Position;
      Wide_Angle : constant := 0.5;
      --  The cosine of the largest angle from the nose to the missile
   begin
      return not Boid.Inert
        and then not Boid.Retreating
        and then
          (for some I in 1 .. Boid.Ship.Weapon_Count =>
               Norm (Offset) <= Boid.Ship.Weapons (I).Reach
               and then
                 Flock.Ships.Follows_Missiles (Boid.Ship.Weapons (I))
               and then
                 (Flock.Ships.Turret_Covers
                    (Boid.Ship.Weapons (I), Boid.Attitude,
                     Normalise (Offset))
                  or else
                    (not Boid.Ship.Weapons (I).Turret
                     and then Dot (Normalise (Offset), Boid.Attitude.Forward)
                              > Wide_Angle))
               and then not World.Orders (Boid).Weapons (I).Holds_Fire);
   end Can_Shoot_Down;

   ----------------
   -- Catch_Prey --
   ----------------

   procedure Catch_Prey
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;

      function Nearest_In_Reach
        (Hunter : Flock.Boids.Boid_Type;
         Reach  : Non_Negative_Real)
         return Natural;
      --  The index of the nearest prey within Reach, or zero if there is
      --  none

      ----------------------
      -- Nearest_In_Reach --
      ----------------------

      function Nearest_In_Reach
        (Hunter : Flock.Boids.Boid_Type;
         Reach  : Non_Negative_Real)
         return Natural
      is
         Best : Real := Reach;
      begin
         return Result : Natural := 0 do
            for I in 1 .. World.Boids.Last_Index loop
               declare
                  Prey : Flock.Boids.Boid_Type renames World.Boids (I);
                  Gap  : constant Real :=
                           Norm (Prey.Position - Hunter.Position)
                           - Prey.Radius - Hunter.Radius;
               begin
                  if not World.Is_Hunter (Prey.Team) and then Gap <= Best then
                     Best := Gap;
                     Result := I;
                  end if;
               end;
            end loop;
         end return;
      end Nearest_In_Reach;

      Index : Positive := 1;
      Prey  : Natural;
   begin
      if World.Hunters.Is_Empty then
         return;
      end if;

      while Index <= World.Boids.Last_Index loop
         if World.Is_Hunter (World.Boids (Index).Team) then
            if World.Boids (Index).Rest > 0.0 then
               World.Boids (Index).Rest := Real'Max (0.0, @ - Time_Step);
            else
               declare
                  Habits : constant Hunter_Type :=
                             World.Hunters (World.Boids (Index).Team);
               begin
                  Prey :=
                    Nearest_In_Reach (World.Boids (Index), Habits.Reach);
                  if Prey > 0 then
                     World.Boids (Index).Rest := Habits.Rest_Time;
                     World.Caught.Append (World.Boids (Prey).Id);
                     Remove_Boid (World, Prey);
                     if Prey < Index then
                        Index := @ - 1;
                     end if;
                  end if;
               end;
            end if;
         end if;
         Index := @ + 1;
      end loop;
   end Catch_Prey;

   -----------------
   -- Change_Ship --
   -----------------

   procedure Change_Ship
     (World : in out World_Type;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class)
   is
      function New_Wing (Team : Team_Id) return Positive;
      --  That of its teammates with the same design, or one of its own

      --------------
      -- New_Wing --
      --------------

      function New_Wing (Team : Team_Id) return Positive is
         Last : Natural := 0;
      begin
         for Other of World.Boids loop
            if Other.Team = Team then
               if Other.Id /= Id
                 and then Other.Home = 0
                 and then World.Has_Build (Other.Id)
                 and then World.Builds (Other.Id).Name = Build.Name
               then
                  return Other.Wing;
               end if;
               Last := Natural'Max (@, Other.Wing);
            end if;
         end loop;
         return Last + 1;
      end New_Wing;

      Changes : constant Boolean :=
                  World.Builds (Id).Name /= Build.Name;
   begin
      for Boid of World.Boids loop
         if Boid.Id = Id then
            if Changes then
               Boid.Wing := New_Wing (Boid.Team);
            end if;
            Flock.Boids.Board (Boid, Build, Boid.Flight);
            World.Builds.Include (Id, Build);
            Fill_Decks (World, Id, Build);
            Fit_Computers (World, Id, Build);
            World.Largest := Real'Max (@, Boid.Radius);
         end if;
      end loop;
   end Change_Ship;

   ---------------------
   -- Computer_States --
   ---------------------

   function Computer_States
     (World : World_Type;
      Id    : Boid_Id)
      return Computer_State_Array
   is
   begin
      if not World.Computers.Contains (Id) then
         return [];
      end if;

      declare
         Units  : constant Flock.Computers.Unit_Array :=
                    World.Builds (Id).Computers;
         Rack   : Rack_Type renames
                    World.Computers.Constant_Reference (Id).Element.all;
         Result : Computer_State_Array (1 .. Rack.List.Last_Index);
      begin
         for I in Result'Range loop
            Result (I) :=
              (if Units (I).Health = 0.0 then Broken
               elsif Units (I).Speed = 0.0
                 or else Flock.Computers.Failure (Rack.List (I).Computer) /= ""
               then Stopped
               else Runs);
         end loop;
         return Result;
      end;
   end Computer_States;

   --------------------
   -- Count_Contacts --
   --------------------

   procedure Count_Contacts (World : in out World_Type'Class) is
      use Flock.Vectors;
      Touching : Boid_Pair_Sets.Set;
      Longest  : Non_Negative_Real := 0.0;
      --  The largest Extent of all boids
   begin
      for Boid of World.Boids loop
         Longest := Real'Max (@, Extent (Boid));
      end loop;
      for I in 1 .. World.Boids.Last_Index loop
         declare
            A : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            for Spot of Flock.Neighbours.Around
              (World.Index, A.Position, Extent (A) + Longest)
            loop
               declare
                  B : Flock.Boids.Boid_Type renames
                        World.Boids (Spot.Index);
               begin
                  if Spot.Index > I
                    and then Norm (Flock.Boids.Offset (A, B))
                    < Flock.Boids.Girth (A) + Flock.Boids.Girth (B)
                  then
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

   ----------------
   -- Fill_Decks --
   ----------------

   procedure Fill_Decks
     (World : in out World_Type'Class;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class)
   is
      Deck : Berth_Vectors.Vector;
   begin
      for I in 1 .. Build.Fighters loop
         Deck.Append (Berth_Type'(others => <>));
      end loop;
      World.Decks.Exclude (Id);
      if not Deck.Is_Empty then
         World.Decks.Insert (Id, Deck);
      end if;
   end Fill_Decks;

   ----------
   -- Find --
   ----------

   function Find
     (World : World_Type;
      Id    : Boid_Id'Base)
      return Natural
   is
   begin
      if Id > 0 and then Flock.Neighbours.Is_Ready (World.Index) then
         return Flock.Neighbours.Find (World.Index, Id);
      elsif Id > 0 then
         for I in 1 .. World.Boids.Last_Index loop
            if World.Boids (I).Id = Id then
               return I;
            end if;
         end loop;
      end if;
      return 0;
   end Find;

   -------------------
   -- Fit_Computers --
   -------------------

   procedure Fit_Computers
     (World : in out World_Type'Class;
      Id    : Boid_Id;
      Build : Flock.Builds.Build_Interface'Class)
   is
      Units : constant Flock.Computers.Unit_Array := Build.Computers;
      Rack  : Rack_Type;
   begin
      World.Computers.Exclude (Id);
      World.Order_Book.Exclude (Id);
      World.Messages.Exclude (Id);
      if Units'Length > 0 then
         for I in Units'Range loop
            declare
               Computer : Flock.Computers.Computer_Type;
            begin
               Flock.Computers.Start
                 (Computer, Units (I).Program, Rack.Shared,
                  Number => I, Count => Units'Length);
               Note_Failure (World, Id, Computer);
               Rack.List.Append
                 (Computer_Record'
                    (Computer   => Computer,
                     Health     => Units (I).Health,
                     Stopped_At => World.Time,
                     others     => <>));
            end;
         end loop;
         World.Computers.Insert (Id, Rack);
      end if;
   end Fit_Computers;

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
      procedure Search (Index : Flock.Neighbours.Neighbour_Index);

      ------------
      -- Search --
      ------------

      procedure Search (Index : Flock.Neighbours.Neighbour_Index) is
         use Flock.Vectors;
      begin
         for Spot of
           Flock.Neighbours.Around (Index, Boid.Position, Radius)
         loop
            declare
               Offset   : constant Vector_3 := Spot.Position - Boid.Position;
               Distance : constant Non_Negative_Real := Norm (Offset);
            begin
               if Spot.Id /= Boid.Id and then Distance <= Radius then
                  Process (World.Boids (Spot.Index), Offset, Distance);
               end if;
            end;
         end loop;
      end Search;

   begin
      With_Index (World, Search'Access);
   end For_Each_Neighbour;

   -----------------------
   -- For_Each_Teammate --
   -----------------------

   procedure For_Each_Teammate
     (World     : World_Type;
      Boid      : Flock.Boids.Boid_Type;
      Radius    : Non_Negative_Real;
      Process   : not null access
        procedure (Neighbour : Flock.Boids.Boid_Type;
                   Offset    : Flock.Vectors.Vector_3;
                   Distance  : Non_Negative_Real);
      Same_Wing : Boolean := False)
   is
      use Flock.Vectors;

      type Sighting is
         record
            Index    : Positive;
            Offset   : Flock.Vectors.Vector_3;
            Distance : Non_Negative_Real;
         end record;

      Limit   : constant Positive := Boid.Senses.Max_Teammates;

      Nearest : array (1 .. Natural'Min (Limit, World.Boids.Last_Index))
                  of Sighting;
      Count   : Natural := 0;
      --  The nearest teammates so far, nearest first

      Heading : constant Vector_3 := Flock.Boids.Heading (Boid);
      Length  : constant Real := Norm (Heading);
      Edge    : constant Real :=
                  (if Length = 0.0 then -1.0 else Flock.Boids.View_Cosine
                              (Boid.Senses));
      --  A free boid that is not moving can see all around

      procedure Look
        (I        : Positive;
         Offset   : Flock.Vectors.Vector_3;
         Distance : Non_Negative_Real);

      procedure Search (Index : Flock.Neighbours.Neighbour_Index);

      ----------
      -- Look --
      ----------

      procedure Look
        (I        : Positive;
         Offset   : Flock.Vectors.Vector_3;
         Distance : Non_Negative_Real)
      is
         Place : Positive;
      begin
         if Edge > -1.0
           and then Dot (Offset, Heading) < Edge * Distance * Length
         then
            return;
         elsif Limit = Positive'Last then
            Process (World.Boids (I), Offset, Distance);
            return;
         elsif Count < Limit then
            Count := @ + 1;
         elsif Nearest (Count).Distance <= Distance then
            return;
         end if;

         --  Make room, which drops the last one if there were enough
         Place := Count;
         while Place > 1 and then Nearest (Place - 1).Distance > Distance loop
            Nearest (Place) := Nearest (Place - 1);
            Place := @ - 1;
         end loop;
         Nearest (Place) := (I, Offset, Distance);
      end Look;

      ------------
      -- Search --
      ------------

      procedure Search (Index : Flock.Neighbours.Neighbour_Index) is
      begin
         for Spot of
           Flock.Neighbours.Around (Index, Boid.Position, Radius)
         loop
            declare
               Offset   : constant Vector_3 := Spot.Position - Boid.Position;
               Distance : constant Non_Negative_Real := Norm (Offset);
            begin
               if Spot.Team = Boid.Team
                 and then Spot.Id /= Boid.Id
                 and then (not Same_Wing or else Spot.Wing = Boid.Wing)
                 and then Distance <= Radius
               then
                  Look (Spot.Index, Offset, Distance);
               end if;
            end;
         end loop;
      end Search;

   begin
      With_Index (World, Search'Access);
      for Item of Nearest (1 .. Count) loop
         Process (World.Boids (Item.Index), Item.Offset, Item.Distance);
      end loop;
   end For_Each_Teammate;

   ----------------
   -- Hitch_Pods --
   ----------------

   procedure Hitch_Pods
     (World : in out World_Type;
      Team  : Team_Id)
   is
   begin
      if World.Is_Fighter (Team) then
         for Boid of World.Boids loop
            if Boid.Team = Team then
               Boid.Pods :=
                 [for Pod in Boid.Pods'Range =>
                    Boid.Ship.Has_Bands
                    and then Pod <= World.Fighters (Team).Pods];
            end if;
         end loop;
      end if;
   end Hitch_Pods;

   ----------------------
   -- Incoming_Missile --
   ----------------------

   function Incoming_Missile
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Natural
   is
      use Flock.Vectors;
      Nearest : Real := Missile_Combat.Notice_Range;
   begin
      return Result : Natural := 0 do
         for I in 1 .. World.Missiles.Last_Index loop
            declare
               Offset : constant Vector_3 :=
                          World.Missiles (I).Position - Boid.Position;
            begin
               if World.Missiles (I).Target = Boid.Id
                 and then Norm (Offset) <= Nearest
                 and then Flock.Boids.Can_See (Boid, Offset)
               then
                  Nearest := Norm (Offset);
                  Result := I;
               end if;
            end;
         end loop;
      end return;
   end Incoming_Missile;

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

      Places  : Vector_Array (1 .. World.Boids.Last_Index) :=
                  [for I in 1 .. World.Boids.Last_Index =>
                     World.Boids (I).Position];
      Extents : constant array (Places'Range) of Non_Negative_Real :=
                  [for I in Places'Range => Extent (World.Boids (I))];
      --  Nearly all pairs are far apart. Boids are large, so this is a much
      --  faster way to find that out.

      function Are_Far_Apart (I, J : Positive) return Boolean
      is ((Places (I).X - Places (J).X) ** 2
          + (Places (I).Y - Places (J).Y) ** 2
          + (Places (I).Z - Places (J).Z) ** 2
          > (Extents (I) + Extents (J) + Gap) ** 2 * (1.0 + 1.0E-9));

      procedure Check (I, J : Positive);
      --  Move this pair apart if it is too close

      -----------
      -- Check --
      -----------

      procedure Check (I, J : Positive) is
         A      : Flock.Boids.Boid_Type renames World.Boids (I);
         B      : Flock.Boids.Boid_Type renames World.Boids (J);
         Large  : constant Boolean :=
                    Flock.Ships.Is_Large (A.Ship)
                    and then Flock.Ships.Is_Large (B.Ship);
         --  Two of these also need room to turn
         Offset : constant Vector_3 :=
                    (if Large then B.Position - A.Position
                     else Flock.Boids.Offset (A, B));
         Wanted : constant Real :=
                    (if Large then A.Radius + B.Radius
                     else Flock.Boids.Girth (A) + Flock.Boids.Girth (B))
                    + Gap;
         Push   : constant Vector_3 :=
                    (if Offset = Zero then (1.0, 0.0, 0.0)
                     else Normalise (Offset))
                    * ((Wanted - Norm (Offset)) / 2.0 + Slack);
      begin
         if Norm (Offset) < Wanted then
            A.Position := @ - Push;
            B.Position := @ + Push;
            Places (I) := A.Position;
            Places (J) := B.Position;
            Moved := True;
         end if;
      end Check;

   begin
      Flock.Neighbours.Clear (World.Index);
      while Moved loop
         Moved := False;
         for I in 1 .. World.Boids.Last_Index loop
            for J in I + 1 .. World.Boids.Last_Index loop
               if not Are_Far_Apart (I, J) then
                  Check (I, J);
               end if;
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

   ------------------
   -- Note_Failure --
   ------------------

   procedure Note_Failure
     (World    : in out World_Type'Class;
      Id       : Boid_Id;
      Computer : Flock.Computers.Computer_Type)
   is
      Message : constant String := Flock.Computers.Failure (Computer);
   begin
      if Message /= "" then
         World.Computer_Failures.Append
           (Computer_Failure'
              (Boid    => Id,
               Time    => World.Time,
               Message =>
                 Ada.Strings.Unbounded.To_Unbounded_String (Message)));
      end if;
   end Note_Failure;

   -------------------
   -- Refresh_Index --
   -------------------

   procedure Refresh_Index (World : in out World_Type'Class) is
   begin
      if not Flock.Neighbours.Is_Ready (World.Index) then
         Flock.Neighbours.Build (World.Index, World.Boids);
      end if;
   end Refresh_Index;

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
          < Flock.Boids.Girth (Boid) + Obstacle.Radius
          or else
            (Flock.Ships.Is_Large (Boid.Ship)
             and then Norm (Flock.Boids.Nearest_Point
                              (Boid, Obstacle.Position) - Obstacle.Position)
                      < Boid.Ship.Girth + Obstacle.Radius));
      --  Checking the whole path, and not only where it ends, stops fast
      --  boids from jumping over small obstacles. Large ones are not that
      --  fast.

   begin
      for I in reverse Starts'Range loop
         if (for some Obstacle of World.Obstacles =>
               Hit (World.Boids (I), Starts (I), Obstacle))
         then
            Remove_Boid (World, I);
            World.Lost := @ + 1;
         end if;
      end loop;
   end Remove_Lost_Boids;

   -----------------
   -- Remove_Boid --
   -----------------

   procedure Remove_Boid
     (World : in out World_Type'Class;
      Index : Positive)
   is
      Id : constant Boid_Id := World.Boids (Index).Id;
   begin
      if World.Decks.Contains (Id) then
         for Berth of World.Decks (Id) loop
            if Berth.Id = 0 then
               null;
            elsif World.Arrived.Contains (Id) then
               World.Arrived.Append (Berth.Id);
            elsif World.Escaped.Contains (Id) then
               World.Escaped.Append (Berth.Id);
            else
               World.Destroyed.Append (Berth.Id);
            end if;
         end loop;
         World.Decks.Delete (Id);
      end if;
      World.Builds.Exclude (Id);
      World.Computers.Exclude (Id);
      World.Order_Book.Exclude (Id);
      World.Messages.Exclude (Id);
      World.Boids.Delete (Index);
      Flock.Neighbours.Clear (World.Index);
   end Remove_Boid;

   ---------------
   -- Set_Alarm --
   ---------------

   procedure Set_Alarm
     (World : in out World_Type;
      Alarm : Alarm_Type)
   is
   begin
      World.Alarm := Alarm;
   end Set_Alarm;

   ------------------
   -- Set_Fighters --
   ------------------

   procedure Set_Fighters
     (World  : in out World_Type;
      Team   : Team_Id;
      Habits : Fighter_Type := (others => <>))
   is
   begin
      World.Fighters.Include (Team, Habits);
      World.Has_Sides := @ or else Habits.Side > 0;
      Hitch_Pods (World, Team);
   end Set_Fighters;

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

   ---------------
   -- Set_Haven --
   ---------------

   procedure Set_Haven
     (World : in out World_Type;
      Team  : Team_Id)
   is
   begin
      World.Havens.Include (Team);
   end Set_Haven;

   -----------------
   -- Set_Hunters --
   -----------------

   procedure Set_Hunters
     (World  : in out World_Type;
      Team   : Team_Id;
      Habits : Hunter_Type)
   is
   begin
      World.Hunters.Include (Team, Habits);
   end Set_Hunters;

   --------------
   -- Set_Ship --
   --------------

   procedure Set_Ship
     (World  : in out World_Type;
      Team   : Team_Id;
      Build  : Flock.Builds.Build_Interface'Class;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
   is
      function Same_Build
        (Unused_Member : Positive)
         return Flock.Builds.Build_Interface'Class
      is (Build);
   begin
      World.Set_Ships (Team, Same_Build'Access, Flight);
   end Set_Ship;

   ---------------
   -- Set_Ships --
   ---------------

   procedure Set_Ships
     (World  : in out World_Type;
      Team   : Team_Id;
      Ship   : not null access
        function (Member : Positive) return Flock.Builds.Build_Interface'Class;
      Flight : Flock.Boids.Ship_Flight := Flock.Boids.Classic)
   is
      package Wing_Maps is
        new Ada.Containers.Indefinite_Ordered_Maps (String, Positive);

      procedure Board
        (Boid  : in out Flock.Boids.Boid_Type;
         Build : Flock.Builds.Build_Interface'Class);

      Wings  : Wing_Maps.Map;
      --  By the name of the design
      Member : Natural := 0;

      -----------
      -- Board --
      -----------

      procedure Board
        (Boid  : in out Flock.Boids.Boid_Type;
         Build : Flock.Builds.Build_Interface'Class)
      is
         Name : constant String := Build.Name;
      begin
         if not Wings.Contains (Name) then
            Wings.Insert (Name, Natural (Wings.Length) + 1);
         end if;
         Boid.Wing := Wings (Name);
         if Flock.Ships.Is_Large (Build.Performance) then
            declare
               use Flock.Vectors;
               Down : constant Vector_3 :=
                        Normalise (World.Gravity_At (Boid.Position));
            begin
               Boid.Velocity :=
                 @ - Down * Real'Max (0.0, Dot (Boid.Velocity, Down));
            end;
         end if;
         Flock.Boids.Board (Boid, Build, Flight);
         World.Builds.Include (Boid.Id, Build);
         Fill_Decks (World, Boid.Id, Build);
         Fit_Computers (World, Boid.Id, Build);
         World.Largest := Real'Max (@, Boid.Radius);
      end Board;

   begin
      for Boid of World.Boids loop
         if Boid.Team = Team then
            Member := @ + 1;
            Board (Boid, Ship (Member));
         end if;
      end loop;
      Hitch_Pods (World, Team);
   end Set_Ships;

   ----------
   -- Step --
   ----------

   procedure Step
     (World     : in out World_Type;
      Forces    : Flock.Vectors.Vector_Array;
      Time_Step : Positive_Real)
   is
      use type Flock.Boids.Flight_Model;
      Starts : Flock.Vectors.Vector_Array (Forces'Range);
      Aims   : Flock.Vectors.Vector_Array (Forces'Range);
      Rolls  : array (Forces'Range) of Real := [others => 0.0];
      Urgent : array (Forces'Range) of Boolean := [others => False];
   begin
      if not World.Fighters.Is_Empty then
         for I in Aims'Range loop
            if not World.Boids (I).Inert then
               Rolls (I) := Combat.Roll (World, World.Boids (I));
               if Flock.Vectors."="
                    (World.Way_From_Rock (World.Boids (I)), Flock.Vectors.Zero)
               then
                  Aims (I) := Combat.Aim (World, World.Boids (I), Time_Step);
                  Urgent (I) := Combat.Holds_Aim (World, World.Boids (I));
               end if;
            end if;
         end loop;
      end if;
      Flock.Neighbours.Clear (World.Index);

      for I in Forces'Range loop
         declare
            Boid : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            Starts (I) := Boid.Position;
            Boid.Was_Facing := Boid.Attitude;
            if Boid.Flight /= Flock.Boids.Classic then
               for Obstacle of World.Obstacles loop
                  Flock.Boids.Apply_Drag
                    (Boid         => Boid,
                     Air_Density  =>
                       Flock.Obstacles.Air_Density
                         (Obstacle, Boid.Position),
                     Air_Velocity => Obstacle.Velocity,
                     Time_Step    => Time_Step);
               end loop;
            end if;

            case Boid.Flight is
               when Flock.Boids.Free =>
                  Flock.Boids.Update
                    (Boid      => Boid,
                     Force     => Forces (I),
                     Gravity   => World.Gravity_At (Boid.Position),
                     Time_Step => Time_Step);
               when Flock.Boids.Classic =>
                  Flock.Boids.Fly
                    (Boid      => Boid,
                     Force     => Forces (I),
                     Time_Step => Time_Step,
                     Aim       => Aims (I));
               when Flock.Boids.Newtonian =>
                  Flock.Boids.Fly_Newtonian
                    (Boid      => Boid,
                     Force     => Forces (I),
                     Gravity   => World.Gravity_At (Boid.Position),
                     Time_Step => Time_Step,
                     Aim       => Aims (I),
                     Roll      => Rolls (I),
                     Urgent    => Urgent (I));
                  if Boid.Engine > 0.0
                    and then World.Builds.Contains (Boid.Id)
                  then
                     World.Builds (Boid.Id).Use_Engine
                       (Boid.Engine, Time_Step);
                     Flock.Boids.Update_Ship (Boid, World.Builds (Boid.Id));
                  end if;
            end case;
         end;
      end loop;

      Move_Obstacles (World, Time_Step);
      Remove_Lost_Boids (World, Starts, Time_Step);
      Catch_Prey (World, Time_Step);
      Welcome_Arrivals (World);
      Combat.Fight (World, Time_Step);
      Refresh_Index (World);
      Count_Contacts (World);
      Update_Journeys (World);
      Update_Alarm (World, Time_Step);
      Saving.Plan (World, Time_Step);

      World.Step_Count := @ + 1;
      World.Time := @ + Time_Step;
   end Step;

   ------------------
   -- Update_Alarm --
   ------------------

   procedure Update_Alarm
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      use Flock.Vectors;

      type Alarm_State is
         record
            Level  : Flock.Boids.Alarm_Level;
            Threat : Vector_3;
         end record;

      Settings : Alarm_Type renames World.Alarm;
      States   : array (1 .. World.Boids.Last_Index) of Alarm_State;
      --  All boids look before any of them changes

      function Next_State
        (Boid : Flock.Boids.Boid_Type)
         return Alarm_State;

      ----------------
      -- Next_State --
      ----------------

      function Next_State
        (Boid : Flock.Boids.Boid_Type)
         return Alarm_State
      is
         Calm   : constant Real :=
                    Boid.Alarm / (1.0 + Time_Step / Settings.Duration);
         Level  : Real := 0.0;
         Threat : Vector_3 := Boid.Threat;
         Near   : Real := Settings.Sight;

         procedure Look
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

         procedure Listen
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real);

         ------------
         -- Listen --
         ------------

         procedure Listen
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
            pragma Unreferenced (Offset, Distance);
         begin
            if Neighbour.Alarm * Settings.Passed_On > Level then
               Level := Neighbour.Alarm * Settings.Passed_On;
               Threat := Neighbour.Threat;
            end if;
         end Listen;

         ----------
         -- Look --
         ----------

         procedure Look
           (Neighbour : Flock.Boids.Boid_Type;
            Offset    : Vector_3;
            Distance  : Non_Negative_Real)
         is
         begin
            if World.Is_Hunter (Neighbour.Team)
              and then Distance <= Near
              and then Flock.Boids.Can_See (Boid, Offset)
            then
               Near := Distance;
               Level := 1.0;
               Threat := Neighbour.Position;
            end if;
         end Look;

      begin
         World.For_Each_Neighbour (Boid, Settings.Sight, Look'Access);
         if Level = 0.0 and then Settings.Passed_On > 0.0 then
            World.For_Each_Teammate (Boid, Settings.Hearing, Listen'Access);
         end if;
         if Level > Calm then
            return
              (Level  =>
                 Real'Min (Level, Calm + Time_Step / Settings.Rise_Time),
               Threat => Threat);
         elsif Calm < Settings.Calm_Below then
            return (Level => 0.0, Threat => Zero);
         else
            return (Level => Calm, Threat => Boid.Threat);
         end if;
      end Next_State;

   begin
      if World.Hunters.Is_Empty then
         return;
      end if;

      for I in States'Range loop
         States (I) :=
           (if World.Is_Hunter (World.Boids (I).Team) then (0.0, Zero)
            else Next_State (World.Boids (I)));
      end loop;
      for I in States'Range loop
         World.Boids (I).Alarm := States (I).Level;
         World.Boids (I).Threat := States (I).Threat;
      end loop;
   end Update_Alarm;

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

   ----------------------
   -- Welcome_Arrivals --
   ----------------------

   procedure Welcome_Arrivals (World : in out World_Type'Class) is
      use Flock.Vectors;
   begin
      if World.Havens.Is_Empty then
         return;
      end if;
      for I in reverse 1 .. World.Boids.Last_Index loop
         if World.Havens.Contains (World.Boids (I).Team) then
            declare
               Haven : constant Flock.Routes.Waypoint_Type :=
                         World.Goal (World.Boids (I).Team);
            begin
               if Norm (Haven.Position - World.Boids (I).Position)
                 <= Haven.Radius
                 and then Norm (World.Boids (I).Velocity) <= Haven.Max_Speed
               then
                  World.Arrivals.Append
                    (Arrival_Type'
                       (Boid => World.Boids (I).Id,
                        Team => World.Boids (I).Team,
                        Time => World.Time,
                        Fuel => World.Fuel_Share (World.Boids (I).Id)));
                  World.Arrived.Append (World.Boids (I).Id);
                  Remove_Boid (World, I);
               end if;
            end;
         end if;
      end loop;
   end Welcome_Arrivals;

   ----------------
   -- With_Index --
   ----------------

   procedure With_Index
     (World   : World_Type'Class;
      Process : not null access
        procedure (Index : Flock.Neighbours.Neighbour_Index))
   is
      Index : Flock.Neighbours.Neighbour_Index;
   begin
      if Flock.Neighbours.Is_Ready (World.Index) then
         Process (World.Index);
      else
         Flock.Neighbours.Build (Index, World.Boids);
         Process (Index);
      end if;
   end With_Index;

   -------------------
   -- Way_From_Rock --
   -------------------

   function Way_From_Rock
     (World : World_Type;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Vectors.Vector_3
   is (Rocks.Way_Out (World, Boid));

end Flock.Worlds;
