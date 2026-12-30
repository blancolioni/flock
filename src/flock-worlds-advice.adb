with Flock.Ships;
with Flock.Worlds.Combat;
with Flock.Worlds.Missile_Combat;

package body Flock.Worlds.Advice is

   use Flock.Vectors;

   package Contact_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Contact_Report, Flock.Computers."=");

   package Missile_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Missile_Report, Flock.Computers."=");

   package Teammate_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Teammate_Report, Flock.Computers."=");

   package Letter_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Letter_Type, Flock.Computers."=");

   function Contacts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Contact_Vectors.Vector;
   --  All ships that the pilot of Boid knows of, nearest first

   function Parts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Part_Report_Array;

   function Letters
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Letter_Vectors.Vector;
   --  What the others of its team have to say, wherever they are

   function Missiles
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Missile_Vectors.Vector;
   --  All that chase Boid, nearest first. Pilots know of them too: they turn
   --  a side to waves in time.

   function Teammates
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Contacts : Contact_Vectors.Vector)
      return Teammate_Vectors.Vector;
   --  Those among Contacts

   function Ship
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Ship_Report;

   function Weapon
     (Laser     : Flock.Ships.Laser_Type;
      Loaded_In : Non_Negative_Real)
      return Flock.Computers.Weapon_Report
   is (Reach         => Laser.Reach,
       Mount         =>
         (if Laser.Turret then Laser.Mount else (1.0, 0.0, 0.0)),
       Limit         =>
         (if not Laser.Turret then 1.0
          elsif Laser.Mount = Zero then -1.0
          else -Laser.Overlap),
       Loaded_In     => Loaded_In,
       Turret        => Laser.Turret,
       Point_Defence => Laser.Point_Defence,
       Lance         => Laser.Breaks_Walls,
       In_Bands      => Laser.In_Bands);

   ---------
   -- Ask --
   ---------

   procedure Ask
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real)
   is
      Boid : Flock.Boids.Boid_Type renames
               World.Boids.Constant_Reference (Index);
   begin
      if not World.Computers.Contains (Boid.Id) then
         return;
      elsif Flock.Computers.Failure (World.Computers (Boid.Id)) /= ""
        or else World.Builds (Boid.Id).Computer_Speed = 0.0
      then
         World.Order_Book.Exclude (Boid.Id);
         return;
      end if;

      declare
         Speed     : constant Non_Negative_Real :=
                       World.Builds (Boid.Id).Computer_Speed;
         Reports   : constant Flock.Computers.Part_Report_Array :=
                       Parts (World, Boid);
         Known     : constant Contact_Vectors.Vector :=
                       Contacts (World, Boid);
         Incoming  : constant Missile_Vectors.Vector :=
                       Missiles (World, Boid);
         Team      : constant Teammate_Vectors.Vector :=
                       Teammates (World, Boid, Known);
         Mail      : constant Letter_Vectors.Vector := Letters (World, Boid);
         Situation : constant Flock.Computers.Situation_Type :=
           (Parts         => Reports'Length,
            Weapons       => Natural (Boid.Ship.Weapon_Count),
            Contacts      => Known.Last_Index,
            Missiles      => Incoming.Last_Index,
            Teammates     => Team.Last_Index,
            Letters       => Mail.Last_Index,
            Ship          => Ship (World, Boid),
            Part_List     => Reports,
            Weapon_List   =>
              [for I in 1 .. Natural (Boid.Ship.Weapon_Count) =>
                 Weapon
                   (Boid.Ship.Weapons (Flock.Ships.Weapon_Index (I)),
                    Boid.Reloads (Flock.Ships.Weapon_Index (I)))],
            Contact_List  => [for I in 1 .. Known.Last_Index => Known (I)],
            Missile_List  =>
              [for I in 1 .. Incoming.Last_Index => Incoming (I)],
            Teammate_List => [for I in 1 .. Team.Last_Index => Team (I)],
            Letter_List   => [for I in 1 .. Mail.Last_Index => Mail (I)]);
         Orders    : Flock.Computers.Orders_Type;
         Shown     : Flock.Ships.Attitude_Type;

         function Is_Known_Enemy (Id : Boid_Id'Base) return Boolean
         is (for some Contact of Known =>
               Contact.Is_Enemy and then Contact.Id = Id);
      begin
         declare
            Computer : Flock.Computers.Computer_Type renames
                         World.Computers (Boid.Id);
         begin
            Flock.Computers.Show (Computer, Situation);
            Flock.Computers.Run (Computer, Speed * Time_Step);
            Orders := Flock.Computers.Orders (Computer);
            Shown := Flock.Computers.Shown_Attitude (Computer);
         end;
         Note_Failure (World, Boid.Id);
         if not Is_Known_Enemy (Orders.Target) then
            Orders.Target := 0;
         end if;
         for Weapon of Orders.Weapons loop
            if Weapon.Target > 0 and then not Is_Known_Enemy (Weapon.Target)
            then
               Weapon.Target := 0;
            end if;
         end loop;

         --  The ship turns, but what it has to do does not turn with it. A
         --  slow program gives orders for the directions that it was shown.
         declare
            Before : constant Flock.Computers.Orders_Type :=
                       World.Orders (Boid);
         begin
            if Orders.Steered = Before.Steered then
               Orders.Steer_In := Before.Steer_In;
               Orders.Velocity := Before.Velocity;
            else
               Orders.Velocity :=
                 Flock.Ships.From_Ship (Shown, Orders.Velocity);
            end if;
            Orders.Bow :=
              (if Orders.Pointed = Before.Pointed then Before.Bow
               else Normalise
                 (Flock.Ships.From_Ship (Shown, Orders.Bow)));
            Orders.Roof :=
              (if Orders.Rolled = Before.Rolled then Before.Roof
               else Normalise
                 (Flock.Ships.From_Ship (Shown, Orders.Roof)));
         end;
         World.Order_Book.Include (Boid.Id, Orders);
      end;
   end Ask;

   --------------
   -- Contacts --
   --------------

   function Contacts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Contact_Vectors.Vector
   is
      Sight    : constant Positive_Real := World.Fighters (Boid.Team).Sight;
      Result   : Contact_Vectors.Vector;
      Attacked : Boid_Id_Vectors.Vector;
      --  The targets of the teammates that Boid follows

      procedure Add
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      procedure Ask
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      function Is_Nearer
        (Left, Right : Flock.Computers.Contact_Report)
         return Boolean
      is (Left.Gap < Right.Gap
          or else (Left.Gap = Right.Gap and then Left.Id < Right.Id));

      package Sorting is
        new Contact_Vectors.Generic_Sorting ("<" => Is_Nearer);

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
         if Neighbour.Flight in Flock.Boids.Ship_Flight
           and then Neighbour.Id <= Flock.Computers.Highest_Id
           and then Combat.Knows_Of (World, Boid, Neighbour, Offset)
         then
            Result.Append
              (Flock.Computers.Contact_Report'
                 (Id            => Neighbour.Id,
                  Gap           =>
                    Real'Max
                      (0.0,
                       Norm (Flock.Boids.Offset (Boid, Neighbour))
                       - Flock.Boids.Girth (Boid)
                       - Flock.Boids.Girth (Neighbour)),
                  Position      =>
                    Flock.Ships.To_Ship (Boid.Attitude, Offset),
                  Velocity      =>
                    Flock.Ships.To_Ship
                      (Boid.Attitude, Neighbour.Velocity - Boid.Velocity),
                  Is_Enemy      => Combat.Is_Enemy (World, Boid, Neighbour),
                  Is_Large      => Flock.Ships.Is_Large (Neighbour.Ship),
                  Is_Target     => Neighbour.Id = Boid.Target,
                  Is_Attacked   => Attacked.Contains (Neighbour.Id),
                  Is_Mothership =>
                    Flock.Ships.Is_Mothership (Neighbour.Ship),
                  Shows_Band    =>
                    Flock.Boids.Shows_Band (Neighbour, Boid.Position),
                  Has_Lance     => Flock.Ships.Has_Lance (Neighbour.Ship),
                  Is_Dangerous  =>
                    Combat.Is_In_Danger (World, Boid, Neighbour),
                  Is_Protected  =>
                    Neighbour.Team = World.Fighters (Boid.Team).Protects));
         end if;
      end Add;

      ---------
      -- Ask --
      ---------

      procedure Ask
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real)
      is
         pragma Unreferenced (Offset, Distance);
      begin
         if Neighbour.Target > 0 then
            Attacked.Append (Neighbour.Target);
         end if;
      end Ask;

   begin
      World.For_Each_Teammate (Boid, Sight, Ask'Access);
      World.For_Each_Neighbour
        (Boid, Real'Min (Sight, Boid.Ship.Sight), Add'Access);
      Sorting.Sort (Result);
      return Result;
   end Contacts;

   -------------
   -- Letters --
   -------------

   function Letters
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Letter_Vectors.Vector
   is
   begin
      return Result : Letter_Vectors.Vector do
         for Position in World.Messages.Iterate loop
            declare
               Sender : constant Boid_Id := Message_Maps.Key (Position);
            begin
               if Sender /= Boid.Id
                 and then World.Boids (World.Find (Sender)).Team = Boid.Team
               then
                  Result.Append
                    (Flock.Computers.Letter_Type'
                       (Sender, World.Messages (Position)));
               end if;
            end;
         end loop;
      end return;
   end Letters;

   --------------
   -- Missiles --
   --------------

   function Missiles
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Missile_Vectors.Vector
   is
      function Is_Nearer
        (Left, Right : Flock.Computers.Missile_Report)
         return Boolean
      is (Left.Gap < Right.Gap
          or else (Left.Gap = Right.Gap and then Left.Id < Right.Id));

      package Sorting is
        new Missile_Vectors.Generic_Sorting ("<" => Is_Nearer);
   begin
      return Result : Missile_Vectors.Vector do
         for Missile of World.Missiles loop
            if Missile.Target = Boid.Id then
               Result.Append
                 (Flock.Computers.Missile_Report'
                    (Id       => Missile.Id,
                     Gap      =>
                       Real'Max
                         (0.0,
                          Norm (Missile.Position - Boid.Position)
                          - Flock.Boids.Girth (Boid)),
                     Position =>
                       Flock.Ships.To_Ship
                         (Boid.Attitude, Missile.Position - Boid.Position),
                     Velocity =>
                       Flock.Ships.To_Ship
                         (Boid.Attitude,
                          Flock.Missiles.Velocity (Missile)
                          - Boid.Velocity)));
            end if;
         end loop;
         Sorting.Sort (Result);
      end return;
   end Missiles;

   ----------------------
   -- Pass_On_Messages --
   ----------------------

   procedure Pass_On_Messages (World : in out World_Type'Class) is
      use type Flock.Computers.Message_Type;
   begin
      World.Messages.Clear;
      for Position in World.Computers.Iterate loop
         declare
            Id      : constant Boid_Id := Computer_Maps.Key (Position);
            Message : constant Flock.Computers.Message_Type :=
                        Flock.Computers.Message (World.Computers (Position));
         begin
            --  A computer without orders is broken, or has not been asked
            if Message /= Flock.Computers.No_Message
              and then Id <= Flock.Computers.Highest_Id
              and then World.Order_Book.Contains (Id)
            then
               World.Messages.Insert (Id, Message);
            end if;
         end;
      end loop;
   end Pass_On_Messages;

   -----------
   -- Parts --
   -----------

   function Parts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Part_Report_Array
   is
   begin
      return Reports : Flock.Computers.Part_Report_Array :=
        World.Builds (Boid.Id).Part_Reports
      do
         for Report of Reports loop
            if Report.Weapon > 0 then
               Report.Loaded_In :=
                 Boid.Reloads (Flock.Ships.Weapon_Index (Report.Weapon));
            elsif Report.Launches then
               Report.Loaded_In := Boid.Missile_In;
            end if;
         end loop;
      end return;
   end Parts;

   ----------
   -- Ship --
   ----------

   function Ship
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Ship_Report
   is
      Has_Goal : constant Boolean := World.Has_Goal (Boid.Team);
      Friends  : constant Team_Id'Base :=
                   World.Fighters (Boid.Team).Protects;
      Count    : Natural := 0;
      Middle   : Vector_3 := Zero;
      Moving   : Vector_3 := Zero;
   begin
      if Friends > 0 then
         for Other of World.Boids loop
            if Other.Team = Friends then
               Count := @ + 1;
               Middle := @ + Other.Position;
               Moving := @ + Other.Velocity;
            end if;
         end loop;
      end if;
      return
        (Time      => World.Time,
         Position  => Boid.Position,
         Velocity  => Flock.Ships.To_Ship (Boid.Attitude, Boid.Velocity),
         Forward   => Boid.Attitude.Forward,
         Up        => Boid.Attitude.Up,
         Top_Speed => Flock.Boids.Top_Speed (Boid),
         Fuel      => World.Fuel_Share (Boid.Id),
         Fights_At => Pilot_Fights_At (World, Boid),
         Hit_Share =>
           (if World.Aims.Contains (Boid.Team)
            then World.Aims (Boid.Team).Hit_Share else 1.0),
         Missiles  => Boid.Missiles,
         Target    => Boid.Target,
         Reach     => Flock.Ships.Reach (Boid.Ship),
         Turn_Time =>
           Flock.Ships.Time_To_Turn
             (Boid.Ship, Flock.Boids.Full_Circle / 2.0),
         Retreats  => Boid.Retreating,
         Must_Aim  => Flock.Ships.Must_Aim (Boid.Ship),
         Id        => Boid.Id,
         Hit_By    => Boid.Hit_By,
         Hit_Ago   => Real'Max (0.0, World.Time - Boid.Last_Hit),
         Hit_From  =>
           (if Boid.Hit_By = 0 then Zero
            else Flock.Ships.To_Ship
                   (Boid.Attitude, Boid.Hit_From - Boid.Position)),
         Acceleration => Boid.Max_Thrust / Boid.Mass,
         Has_Bands => Boid.Ship.Has_Bands,
         Toughness => Boid.Toughness,
         Walls     => Boid.Ship.Walls,
         Has_Goal  => Has_Goal,
         Goal      =>
           (if Has_Goal
            then Flock.Ships.To_Ship
              (Boid.Attitude,
               World.Goal (Boid.Team).Position - Boid.Position)
            else Zero),
         Goal_Radius  =>
           (if Has_Goal then World.Goal (Boid.Team).Radius else 0.0),
         Goal_Is_Safe => World.Is_Haven (Boid.Team),
         Keeps_Course => World.Fighters (Boid.Team).Keeps_Course,
         Protects     => Count,
         Protected_Middle   =>
           (if Count = 0 then Zero
            else Flock.Ships.To_Ship
              (Boid.Attitude, Middle / Real (Count) - Boid.Position)),
         Protected_Velocity =>
           (if Count = 0 then Zero
            else Flock.Ships.To_Ship
              (Boid.Attitude,
               Moving / Real (Count) - Boid.Velocity)),
         Has_ECM    =>
           World.Fighters (Boid.Team).ECM
           and then World.Builds (Boid.Id).Has_ECM (Boid.Id),
         ECM_In     => Boid.ECM_In,
         ECM_Energy => World.Builds (Boid.Id).Energy,
         ECM_Cost   => Missile_Combat.ECM_Cost,
         ECM_Radius => Missile_Combat.ECM_Radius,
         Pods       =>
           [for Pod of Boid.Pods when Pod => 1]'Reduce ("+", 0),
         Pod_In     => Boid.Pod_In);
   end Ship;

   ---------------
   -- Teammates --
   ---------------

   function Teammates
     (World    : World_Type'Class;
      Boid     : Flock.Boids.Boid_Type;
      Contacts : Contact_Vectors.Vector)
      return Teammate_Vectors.Vector
   is
   begin
      return Result : Teammate_Vectors.Vector do
         for I in 1 .. Contacts.Last_Index loop
            declare
               Other : Flock.Boids.Boid_Type renames
                         World.Boids.Constant_Reference
                           (World.Find (Contacts (I).Id));
            begin
               if World.Are_Friends (Boid.Team, Other.Team) then
                  Result.Append
                    (Flock.Computers.Teammate_Report'
                       (Contact       => I,
                        Target        => Other.Target,
                        Is_Retreating => Other.Retreating,
                        Is_Hiding     => Other.Hiding,
                        Condition     => Other.Condition,
                        Missiles      => Other.Missiles));
               end if;
            end;
         end loop;
      end return;
   end Teammates;

end Flock.Worlds.Advice;
