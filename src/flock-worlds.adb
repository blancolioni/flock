with Flock.Ships;
with Flock.Worlds.Combat;
with Flock.Worlds.Missile_Combat;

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
        or else Boid.Ship.Acceleration > 0.0
        or else (Dot (Offset, Boid.Velocity) > 0.0
                 and then Miss_Distance (Offset, Normalise (Boid.Velocity))
                          <= Haven.Radius);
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
          (for some Weapon of
             Boid.Ship.Weapons (1 .. Boid.Ship.Weapon_Count) =>
               Norm (Offset) <= Weapon.Reach
               and then
                 (Flock.Ships.Turret_Covers
                    (Weapon, Boid.Attitude, Normalise (Offset))
                  or else
                    (not Weapon.Turret
                     and then Dot (Normalise (Offset), Boid.Attitude.Forward)
                              > Wide_Angle)));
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
                  if Norm (Flock.Boids.Offset (A, B))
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
      if Id > 0 then
         for I in 1 .. World.Boids.Last_Index loop
            if World.Boids (I).Id = Id then
               return I;
            end if;
         end loop;
      end if;
      return 0;
   end Find;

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
                  (if Length = 0.0 then -1.0 else Flock.Boids.View_Cosine
                              (Boid.Senses));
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
   begin
      while Moved loop
         Moved := False;
         for I in 1 .. World.Boids.Last_Index loop
            for J in I + 1 .. World.Boids.Last_Index loop
               declare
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
                              else Flock.Boids.Girth (A)
                                   + Flock.Boids.Girth (B))
                             + Gap;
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
            else
               World.Destroyed.Append (Berth.Id);
            end if;
         end loop;
         World.Decks.Delete (Id);
      end if;
      World.Builds.Exclude (Id);
      World.Boids.Delete (Index);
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
   begin
      for Boid of World.Boids loop
         if Boid.Team = Team then
            Flock.Boids.Board (Boid, Build, Flight);
            World.Builds.Include (Boid.Id, Build);
            Fill_Decks (World, Boid.Id, Build);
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
      use type Flock.Boids.Flight_Model;
      Starts : Flock.Vectors.Vector_Array (Forces'Range);
      Aims   : Flock.Vectors.Vector_Array (Forces'Range);
      Rolls  : array (Forces'Range) of Real := [others => 0.0];
   begin
      if not World.Fighters.Is_Empty then
         for I in Aims'Range loop
            Aims (I) := Combat.Aim (World, World.Boids (I), Time_Step);
            Rolls (I) := Combat.Roll (World, World.Boids (I));
         end loop;
      end if;

      for I in Forces'Range loop
         declare
            Boid : Flock.Boids.Boid_Type renames World.Boids (I);
         begin
            Starts (I) := Boid.Position;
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
                     Roll      => Rolls (I));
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
      Count_Contacts (World);
      Update_Journeys (World);
      Update_Alarm (World, Time_Step);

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
               then
                  World.Arrived.Append (World.Boids (I).Id);
                  Remove_Boid (World, I);
               end if;
            end;
         end if;
      end loop;
   end Welcome_Arrivals;

end Flock.Worlds;
