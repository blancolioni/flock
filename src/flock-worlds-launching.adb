with Flock.Builds.Elite;
with Flock.Ships;
with Flock.Worlds.Saving;

package body Flock.Worlds.Launching is

   use Flock.Vectors;
   use type Flock.Boids.Flight_Model;

   Little_Fuel : constant := 0.2;
   --  The share of its fuel with which a fighter goes back, unless it is its
   --  habit to save fuel

   Damaged : constant := 0.5;
   --  The condition with which it does. That is well before pilots without a
   --  carrier retreat, because they have nowhere to be repaired.

   Boredom : constant := 5.0;
   --  Seconds without a target before it does. Nothing slows it down until
   --  then, so it can get far away.

   Landing_Gap   : constant := 3.0;
   Landing_Speed : constant := 6.0;
   --  A fighter can land if it is this close to the hull of its carrier, in
   --  metres, and moves no faster than this relative to it

   Refuelling_Time : constant := 15.0;
   Repair_Time     : constant := 45.0;
   --  Seconds that it takes to fill up and rearm a fighter, and how much
   --  longer to repair one of which nothing works any more

   function Can_Launch
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Launch_In < 1.0E-9
       and then Boid.Target > 0
       and then World.Is_Fighter (Boid.Team)
       and then Boid.Flight in Flock.Boids.Ship_Flight);

   function Far_Side
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Vector_3;
   --  The direction at right angles to the keel that is furthest from that of
   --  the target, or down if the target is straight ahead or behind. There,
   --  fighters have cover until enough of them are out. If they leave on the
   --  other side, the enemy destroys them one by one.

   function Has_Hangar
     (World : World_Type'Class;
      Id    : Boid_Id'Base)
      return Boolean
   is (Id > 0
       and then World.Decks.Contains (Id)
       and then World.Builds (Id).Fighters > 0);
   --  Whether this carrier exists, and can launch fighters and take them

   function Room
     (World : World_Type'Class;
      Id    : Boid_Id)
      return Integer
   is (World.Builds (Id).Fighters
       - World.Decks (Id).Last_Index
       - [for Boid of World.Boids when Boid.Home = Id => 1]
           'Reduce ("+", 0));
   --  How many fighters could still make this carrier their home

   procedure Launch
     (World : in out World_Type'Class;
      Index : Positive;
      Build : Flock.Builds.Build_Interface'Class;
      Id    : Boid_Id;
      Home  : Boid_Id'Base;
      Way   : Vector_3;
      Done  : out Boolean);
   --  Launch a ship from the side of another one that is this Way, a unit
   --  vector, if there is nothing there

   --------------
   -- Far_Side --
   --------------

   function Far_Side
     (World : World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return Vector_3
   is
      Index  : constant Natural := World.Find (Boid.Target);
      Offset : constant Vector_3 :=
                 (if Index = 0 then Zero
                  else World.Boids (Index).Position - Boid.Position);
      Across : constant Vector_3 :=
                 Offset
                 - Boid.Attitude.Forward * Dot (Offset, Boid.Attitude.Forward);
   begin
      return (if Norm (Across) < 1.0 then -Boid.Attitude.Up
              else -Normalise (Across));
   end Far_Side;

   ----------
   -- Land --
   ----------

   procedure Land (World : in out World_Type'Class) is
   begin
      for I in reverse 1 .. World.Boids.Last_Index loop
         if World.Boids (I).Returning
           and then Has_Hangar (World, World.Boids (I).Home)
         then
            declare
               Boid    : constant Flock.Boids.Boid_Type := World.Boids (I);
               Carrier : constant Flock.Boids.Boid_Type :=
                           World.Boids (World.Find (Boid.Home));
               Gap     : constant Real :=
                           Norm (Flock.Boids.Offset (Boid, Carrier))
                           - Flock.Boids.Girth (Boid)
                           - Flock.Boids.Girth (Carrier);
               Parts   : constant Flock.Builds.Condition_Array :=
                           World.Part_Conditions (Boid.Id);
               Damage  : constant Real :=
                           1.0 - Parts'Reduce ("+", 0.0)
                                 / Real (Parts'Length);
            begin
               if Gap <= Landing_Gap
                 and then Norm (Boid.Velocity - Carrier.Velocity)
                          <= Landing_Speed
               then
                  World.Decks (Boid.Home).Append
                    (Berth_Type'
                       (Id       => Boid.Id,
                        Ready_At =>
                          World.Time + Refuelling_Time
                          + Repair_Time * Damage));
                  World.Landings := @ + 1;
                  Remove_Boid (World, I);
               end if;
            end;
         end if;
      end loop;
   end Land;

   ------------
   -- Launch --
   ------------

   procedure Launch
     (World : in out World_Type'Class;
      Index : Positive;
      Build : Flock.Builds.Build_Interface'Class;
      Id    : Boid_Id;
      Home  : Boid_Id'Base;
      Way   : Vector_3;
      Done  : out Boolean)
   is
      Room_Beside : constant := 1.0;
      --  Metres between the hulls of a ship and the one that it launches
      Speed      : constant := 3.0;
      --  At which that one leaves
      Size       : constant Positive_Real := Build.Performance.Radius;

      function Is_Clear
        (Position : Vector_3;
         Radius   : Non_Negative_Real)
         return Boolean
      is ((for all Other of World.Boids =>
             Norm (Flock.Boids.Nearest_Point (Other, Position) - Position)
             > Flock.Boids.Girth (Other) + Radius)
          and then
            (for all Obstacle of World.Obstacles =>
               Norm (Obstacle.Position - Position)
               > Obstacle.Radius + Radius));

      Mother : constant Flock.Boids.Boid_Type := World.Boids (Index);
      Ship   : Flock.Boids.Boid_Type :=
                 (Id        => Id,
                  Team      => Mother.Team,
                  Wing      => Mother.Wing,
                  Mass      => Mother.Mass,
                  Drag_Area => Mother.Drag_Area,
                  Senses    => Mother.Senses,
                  Home      => Home,
                  Position  =>
                    Mother.Position
                    + Way * (Flock.Boids.Girth (Mother) + Size + Room_Beside),
                  Velocity  => Mother.Velocity,
                  others    => <>);
   begin
      Done := Is_Clear (Ship.Position, Size);
      if Done then
         Flock.Boids.Board (Ship, Build, Mother.Flight);
         Ship.Attitude :=
           (Forward => Mother.Attitude.Forward,
            Up      => Mother.Attitude.Up,
            others  => <>);
         if Mother.Flight = Flock.Boids.Newtonian then
            Ship.Velocity := @ + Way * Speed;
         end if;
         World.Add_Boid (Ship, Build);
         World.Boids (Index).Launch_In := Flock.Ships.Launch_Interval;
      end if;
   end Launch;

   -------------------
   -- Launch_Drones --
   -------------------

   procedure Launch_Drones
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      Down : Vector_3;
      Done : Boolean;
   begin
      for I in 1 .. World.Boids.Last_Index loop
         World.Boids (I).Launch_In := Real'Max (0.0, @ - Time_Step);
         if World.Boids (I).Drones > 0
           and then not World.Boids (I).Inert
           and then Can_Launch (World, World.Boids (I))
           and then World.Fighters (World.Boids (I).Team).Launches
         then
            Down := -World.Boids (I).Attitude.Up;
            Launch
              (World, I, Flock.Builds.Elite.Thargon,
               Id   => World.Highest_Id + 1,
               Home => 0,
               Way  => Down,
               Done => Done);
            if Done then
               World.Launched := @ + 1;
               World.Boids.Reference (I).Drones := @ - 1;
            end if;
         end if;
      end loop;
   end Launch_Drones;

   ---------------------
   -- Launch_Fighters --
   ---------------------

   procedure Launch_Fighters (World : in out World_Type'Class) is

      function Next_Ready (Deck : Berth_Vectors.Vector) return Natural;
      --  The berth of the first fighter that can leave, or zero

      ----------------
      -- Next_Ready --
      ----------------

      function Next_Ready (Deck : Berth_Vectors.Vector) return Natural is
      begin
         for I in 1 .. Deck.Last_Index loop
            if Deck (I).Ready_At <= World.Time then
               return I;
            end if;
         end loop;
         return 0;
      end Next_Ready;

   begin
      for I in 1 .. World.Boids.Last_Index loop
         if Has_Hangar (World, World.Boids (I).Id)
           and then not World.Boids (I).Inert
           and then not World.Is_Leaving (World.Boids (I))
           and then Can_Launch (World, World.Boids (I))
         then
            declare
               Home  : constant Boid_Id := World.Boids (I).Id;
               Way   : constant Vector_3 :=
                         Far_Side (World, World.Boids.Element (I));
               Berth : constant Natural := Next_Ready (World.Decks (Home));
               Build : constant Flock.Builds.Build_Interface'Class :=
                         World.Builds.Element (Home).Fighter;
               Done  : Boolean;
            begin
               if Berth > 0 then
                  Launch
                    (World, I, Build,
                     Id   =>
                       (if World.Decks (Home) (Berth).Id > 0
                        then World.Decks (Home) (Berth).Id
                        else World.Highest_Id + 1),
                     Home => Home,
                     Way  => Way,
                     Done => Done);
                  if Done then
                     World.Sorties := @ + 1;
                     World.Decks (Home).Delete (Berth);
                     World.Boids (I).Launch_In :=
                       @ / Real (World.Boids (I).Ship.Hangar_Count);
                  end if;
               end if;
            end;
         end if;
      end loop;
   end Launch_Fighters;

   ------------
   -- Recall --
   ------------

   procedure Recall
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real)
   is
      function Other_Home
        (Boid : Flock.Boids.Boid_Type)
         return Boid_Id'Base;
      --  The nearest carrier of its wing with room, or its old home if there
      --  is none. Carriers of another design can have other fighters.

      ----------------
      -- Other_Home --
      ----------------

      function Other_Home
        (Boid : Flock.Boids.Boid_Type)
         return Boid_Id'Base
      is
         Nearest : Real := Real'Last;
      begin
         return Id : Boid_Id'Base := Boid.Home do
            for Other of World.Boids loop
               if Other.Team = Boid.Team
                 and then Other.Wing = Boid.Wing
                 and then Has_Hangar (World, Other.Id)
                 and then Norm (Other.Position - Boid.Position) < Nearest
                 and then Room (World, Other.Id) > 0
               then
                  Nearest := Norm (Other.Position - Boid.Position);
                  Id := Other.Id;
               end if;
            end loop;
         end return;
      end Other_Home;

   begin
      for I in 1 .. World.Boids.Last_Index loop
         if World.Boids (I).Home > 0 then
            declare
               Boid : Flock.Boids.Boid_Type := World.Boids (I);
            begin
               if not Has_Hangar (World, Boid.Home) then
                  Boid.Home := Other_Home (Boid);
               end if;
               Boid.Idle :=
                 (if World.Find (Boid.Target) > 0 then 0.0
                  else @ + Time_Step);
               Boid.Returning :=
                 Has_Hangar (World, Boid.Home)
                 and then
                   (Boid.Returning
                    or else Boid.Retreating
                    or else Boid.Condition < Damaged
                    or else Boid.Idle > Boredom
                    or else
                      (if World.Fighters (Boid.Team).Saves_Fuel
                       then Saving.Must_Return (World, Boid)
                       else World.Builds (Boid.Id).Fuel_Share < Little_Fuel)
                    or else (Boid.Missiles = 0
                             and then World.Builds (Boid.Home).Fighter
                                        .Missiles > 0));
               if Boid.Returning then
                  --  It flies home instead of away from the enemy
                  Boid.Retreating := True;
                  Boid.Alarm := 0.0;
               end if;
               World.Boids (I) := Boid;
            end;
         end if;
      end loop;
   end Recall;

end Flock.Worlds.Launching;
