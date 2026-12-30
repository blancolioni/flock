with Flock.Ships;
with Flock.Worlds.Combat;

package body Flock.Worlds.Advice is

   use Flock.Vectors;

   package Contact_Vectors is
     new Ada.Containers.Vectors
       (Positive, Flock.Computers.Contact_Report, Flock.Computers."=");

   function Contacts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Contact_Vectors.Vector;
   --  All ships that the pilot of Boid knows of, nearest first

   function Parts
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Part_Report_Array;

   function Ship
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Flock.Computers.Ship_Report
   is (Time      => World.Time,
       Velocity  => Flock.Ships.To_Ship (Boid.Attitude, Boid.Velocity),
       Forward   => Boid.Attitude.Forward,
       Up        => Boid.Attitude.Up,
       Top_Speed => Flock.Boids.Top_Speed (Boid),
       Fuel      => World.Fuel_Share (Boid.Id),
       Fights_At => World.Fights_At (Boid),
       Missiles  => Boid.Missiles,
       Target    => Boid.Target);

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
                    Flock.Boids.Shows_Band (Neighbour, Boid.Position)));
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

   ------------
   -- Target --
   ------------

   function Target
     (World     : in out World_Type'Class;
      Index     : Positive;
      Time_Step : Positive_Real)
      return Boid_Id'Base
   is
      Boid : Flock.Boids.Boid_Type renames
               World.Boids.Constant_Reference (Index);
   begin
      if not World.Computers.Contains (Boid.Id)
        or else Flock.Computers.Failure (World.Computers (Boid.Id)) /= ""
        or else World.Builds (Boid.Id).Computer_Speed = 0.0
      then
         return 0;
      end if;

      declare
         Known    : constant Contact_Vectors.Vector :=
                      Contacts (World, Boid);
         Speed    : constant Non_Negative_Real :=
                      World.Builds (Boid.Id).Computer_Speed;
         Reports  : constant Flock.Computers.Part_Report_Array :=
                      Parts (World, Boid);
         Ordered  : Boid_Id'Base;
      begin
         declare
            Computer : Flock.Computers.Computer_Type renames
                         World.Computers (Boid.Id);
         begin
            Flock.Computers.Show
              (Computer, Ship (World, Boid), Reports,
               [for I in 1 .. Known.Last_Index => Known (I)]);
            Flock.Computers.Run (Computer, Speed * Time_Step);
            Ordered := Flock.Computers.Orders (Computer).Target;
         end;
         Note_Failure (World, Boid.Id);
         return (if (for some Contact of Known =>
                       Contact.Is_Enemy and then Contact.Id = Ordered)
                 then Ordered else 0);
      end;
   end Target;

end Flock.Worlds.Advice;
