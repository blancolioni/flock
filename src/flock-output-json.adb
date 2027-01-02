with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Flock.Boids;
with Flock.Builds.Modular;
with Flock.Cockpits;
with Flock.Missiles;
with Flock.Obstacles;
with Flock.Routes;
with Flock.Ships;
with Flock.Vectors;

package body Flock.Output.Json is

   package Team_Sets is new Ada.Containers.Ordered_Sets (Team_Id);

   function Trim (Image : String) return String
   is (Ada.Strings.Fixed.Trim (Image, Ada.Strings.Both));

   function To_Json (Value : Real) return String
   is (Trim (Value'Image));

   function To_Json (Value : Flock.Vectors.Vector_3) return String
   is ("[" & To_Json (Value.X)
       & ", " & To_Json (Value.Y)
       & ", " & To_Json (Value.Z) & "]");

   type Unit_Component is delta 0.000_01 digits 12;
   --  Precise enough to draw a ship, and much shorter than a Real

   type Part_Condition is delta 0.01 digits 3;

   function Direction_To_Json
     (Value : Flock.Vectors.Vector_3)
      return String
   is ("[" & Trim (Unit_Component (Value.X)'Image)
       & ", " & Trim (Unit_Component (Value.Y)'Image)
       & ", " & Trim (Unit_Component (Value.Z)'Image) & "]");

   function Attitude_To_Json
     (Boid : Flock.Boids.Boid_Type)
      return String
   is (case Boid.Flight is
          when Flock.Boids.Free        => "",
          when Flock.Boids.Ship_Flight =>
             ", ""radius"": " & To_Json (Boid.Radius)
             & (case Boid.Flight is
                   when Flock.Boids.Newtonian =>
                      ", ""engine"": " & To_Json (Boid.Engine)
                      & ", ""engine_limit"": "
                      & Trim (Unit_Component (Boid.Ship.Acceleration)'Image),
                   when others => "")
             & ", ""forward"": " & Direction_To_Json (Boid.Attitude.Forward)
             & ", ""up"": " & Direction_To_Json (Boid.Attitude.Up));

   function To_Json (Shot : Flock.Boids.Shot_Type) return String
   is ("{""end"": " & To_Json (Shot.Stop)
       & (if Shot.Hit = 0 then ""
          else ", ""hit"": " & Trim (Shot.Hit'Image))
       & (if Shot.Shielded then ", ""shielded"": true" else "")
       & (if Shot.Lance then ", ""lance"": true" else "")
       & (if Flock.Vectors."=" (Shot.From, Flock.Vectors.Zero) then ""
          else ", ""from"": " & Direction_To_Json (Shot.From))
       & "}");

   function Shots_To_Json
     (Boid  : Flock.Boids.Boid_Type;
      Since : Real)
      return String;
   --  The first one is `shot`, and the others are in the list `more_shots`

   function Parts_To_Json
     (Parts : Flock.Builds.Modular.Part_Array)
      return String;

   function Designs_To_Json
     (World : Flock.Worlds.World_Type'Class)
      return String;
   --  What the ships in World that are made from parts look like, or nothing
   --  if there are none

   function Cockpit_To_Json
     (Cockpit : Flock.Cockpits.Cockpit_Type)
      return String;
   --  Nothing if the design says nothing about it

   function Condition_To_Json
     (Condition : Flock.Ships.Condition_Type)
      return String
   is (Trim (Part_Condition
               (if Condition = 0.0 then 0.0
                else Real'Max (Condition, 0.01))'Image));
   --  Only zero if it is exactly that

   function Pods_To_Json (Pods : Flock.Ships.Pod_Set) return String;
   --  The numbers of those that are left, if any

   function Fight_To_Json
     (Boid  : Flock.Boids.Boid_Type;
      Ship  : String;
      Fuel  : Flock.Ships.Condition_Type;
      Since : Real)
      return String
   is ((if Flock.Ships.Is_Drone (Boid.Ship)
        then ", ""ship"": ""thargon"""
        elsif Boid.Home > 0 then ", ""ship"": """ & Ship & """" else "")
       & (if Boid.Returning then ", ""returning"": true" else "")
       & (if Boid.Inert then ", ""inert"": true" else "")
       & (if Boid.Hiding then ", ""hiding"": true" else "")
       & (if Fuel < 1.0 then ", ""fuel"": " & Condition_To_Json (Fuel)
          else "")
       & (if Boid.Missiles > 0
          then ", ""missiles"": " & Trim (Boid.Missiles'Image) else "")
       & Pods_To_Json (Boid.Pods)
       & (if Boid.Ship.Has_Bands
          then ", ""walls"": ["
               & Condition_To_Json (Boid.Ship.Walls (Flock.Ships.Left_Side))
               & ", "
               & Condition_To_Json (Boid.Ship.Walls (Flock.Ships.Right_Side))
               & "]"
          else "")
       & ", ""energy"": "
       & Trim (Unit_Component (Boid.Condition)'Image)
       & (if Boid.Target = 0 then ""
          else ", ""target"": " & Trim (Boid.Target'Image))
       & Shots_To_Json (Boid, Since));
   --  Only includes shots fired at or after the time Since, and Ship only if
   --  it was launched from another one

   function Computers_To_Json
     (World : Flock.Worlds.World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return String;
   --  How they are, and the target that they order. Nothing if there are none.

   function Conditions_To_Json
     (Parts : Flock.Builds.Condition_Array)
      return String;
   --  Nothing if all parts are as good as new

   function Shields_To_Json
     (Shields : Flock.Builds.Condition_Array)
      return String
   is (if Shields'Length = 0 then ""
       else ", ""shields"": [" & Condition_To_Json (Shields (1))
            & ", " & Condition_To_Json (Shields (2)) & "]");

   function To_Json
     (Boid    : Flock.Boids.Boid_Type;
      Ship    : String;
      Fuel    : Flock.Ships.Condition_Type;
      Parts   : Flock.Builds.Condition_Array;
      Shields : Flock.Builds.Condition_Array;
      Orders  : String;
      Fights  : Boolean;
      Since   : Real)
      return String
   is ("{""id"": " & Trim (Boid.Id'Image)
       & ", ""team"": " & Trim (Boid.Team'Image)
       & ", ""position"": " & To_Json (Boid.Position)
       & ", ""velocity"": " & To_Json (Boid.Velocity)
       & Attitude_To_Json (Boid)
       & (if Boid.Alarm < 0.01 then ""
          else ", ""alarm"": " & Trim (Unit_Component (Boid.Alarm)'Image))
       & (if Fights
          then Fight_To_Json (Boid, Ship, Fuel, Since)
               & Shields_To_Json (Shields)
               & Conditions_To_Json (Parts)
               & Orders
          else "")
       & "}");

   function To_Json (Obstacle : Flock.Obstacles.Obstacle_Type) return String
   is ("{""id"": " & Trim (Obstacle.Id'Image)
       & ", ""radius"": " & To_Json (Obstacle.Radius)
       & ", ""mu"": " & To_Json (Obstacle.Mu)
       & ", ""atmosphere"": "
       & (if Obstacle.Atmosphere.Surface_Density = 0.0 then "null"
          else "{""surface_density"": "
          & To_Json (Obstacle.Atmosphere.Surface_Density)
          & ", ""scale_height"": "
          & To_Json (Obstacle.Atmosphere.Scale_Height)
          & ", ""height"": " & To_Json (Obstacle.Atmosphere.Height) & "}")
       & "}");
   --  The properties of an obstacle that do not change

   function Motion_To_Json
     (Obstacle : Flock.Obstacles.Obstacle_Type)
      return String
   is ("{""id"": " & Trim (Obstacle.Id'Image)
       & ", ""position"": " & To_Json (Obstacle.Position)
       & ", ""velocity"": " & To_Json (Obstacle.Velocity) & "}");

   function Goal_To_Json
     (Team     : Team_Id;
      Waypoint : Flock.Routes.Waypoint_Type;
      Reached  : Natural;
      Haven    : Boolean)
      return String
   is ("{""team"": " & Trim (Team'Image)
       & ", ""position"": " & To_Json (Waypoint.Position)
       & ", ""radius"": " & To_Json (Waypoint.Radius)
       & ", ""reached"": " & Trim (Reached'Image)
       & (if Haven then ", ""haven"": true" else "") & "}");

   function To_Json (Missile : Flock.Missiles.Missile_Type) return String
   is ("{""id"": " & Trim (Missile.Id'Image)
       & ", ""team"": " & Trim (Missile.Team'Image)
       & ", ""target"": " & Trim (Missile.Target'Image)
       & ", ""position"": " & To_Json (Missile.Position)
       & ", ""velocity"": " & To_Json (Flock.Missiles.Velocity (Missile))
       & "}");

   function To_Json (Blast : Flock.Worlds.Blast_Type) return String
   is ("{""kind"": """
       & (case Blast.Kind is
             when Flock.Worlds.Explosion     => "explosion",
             when Flock.Worlds.Part_Exploded => "explodium",
             when Flock.Worlds.Pod_Lost      => "pod",
             when Flock.Worlds.Puff          => "puff",
             when Flock.Worlds.Pulse         => "ecm")
       & """, ""time"": " & To_Json (Blast.Time)
       & ", ""position"": " & To_Json (Blast.Position)
       & ", ""radius"": " & To_Json (Blast.Radius)
       & (if Blast.Missile > 0
          then ", ""missile"": " & Trim (Blast.Missile'Image) else "")
       & (if Blast.Stopped_By > 0
          then ", ""stopped_by"": " & Trim (Blast.Stopped_By'Image) else "")
       & (if Blast.Pod > 0
          then ", ""ship"": " & Trim (Blast.Towed_By'Image)
               & ", ""pod"": " & Trim (Blast.Pod'Image)
          else "")
       & (if Blast.Part > 0
          then ", ""ship"": " & Trim (Blast.Aboard'Image)
               & ", ""part"": " & Trim (Blast.Part'Image)
          else "")
       & "}");

   function Missiles_To_Json
     (World : Flock.Worlds.World_Type'Class;
      Since : Real)
      return String;
   --  The missiles in flight, and the blasts at or after the time Since

   function Ships_To_Json
     (World : Flock.Worlds.World_Type'Class)
      return String;
   --  The ship of each team, and which of its boids have another design

   function To_Json (Ids : Flock.Worlds.Boid_Id_Vectors.Vector) return String;

   ---------------------
   -- Cockpit_To_Json --
   ---------------------

   function Cockpit_To_Json
     (Cockpit : Flock.Cockpits.Cockpit_Type)
      return String
   is
      use Ada.Strings.Unbounded;

      function Name (Image : String) return String
      is ("""" & Ada.Characters.Handling.To_Lower (Image) & """");

      Layout : Unbounded_String;
   begin
      for Place in Cockpit.Layout'Range loop
         if not Cockpit.Layout (Place).Is_Empty then
            declare
               Components : Unbounded_String;
            begin
               for Component of Cockpit.Layout (Place) loop
                  Append (Components,
                          (if Components = "" then "" else ", ")
                          & Name (Component'Image));
               end loop;
               Append (Layout,
                       (if Layout = "" then "" else ", ")
                       & Name (Place'Image) & ": ["
                       & To_String (Components) & "]");
            end;
         end if;
      end loop;
      return (if Cockpit.Has_Position
              then ", ""eyes"": " & Direction_To_Json (Cockpit.Position)
              else "")
        & (if Cockpit.Frame in Flock.Cockpits.Chosen_Frame
           then ", ""frame"": " & Name (Cockpit.Frame'Image) else "")
        & (if Flock.Cockpits.Has_Layout (Cockpit)
           then ", ""cockpit"": {" & To_String (Layout) & "}" else "");
   end Cockpit_To_Json;

   -----------------------
   -- Computers_To_Json --
   -----------------------

   function Computers_To_Json
     (World : Flock.Worlds.World_Type'Class;
      Boid  : Flock.Boids.Boid_Type)
      return String
   is
      use Ada.Strings.Unbounded;
      Target : constant Boid_Id'Base :=
                 World.Orders (Boid).Target;
      Result : Unbounded_String;
   begin
      for State of World.Computer_States (Boid.Id) loop
         Append (Result,
                 (if Result = "" then ", ""computers"": [" else ", ")
                 & """" & Ada.Characters.Handling.To_Lower (State'Image)
                 & """");
      end loop;
      return To_String (Result) & (if Result = "" then "" else "]")
        & (if Target > 0 then ", ""ordered"": " & Trim (Target'Image) else "");
   end Computers_To_Json;

   ------------------------
   -- Conditions_To_Json --
   ------------------------

   function Conditions_To_Json
     (Parts : Flock.Builds.Condition_Array)
      return String
   is
      use Ada.Strings.Unbounded;
      Result : Unbounded_String;
   begin
      if (for all Condition of Parts => Condition = 1.0) then
         return "";
      end if;
      for Condition of Parts loop
         Append (Result,
                 (if Result = "" then ", ""parts"": [" else ", ")
                 & Condition_To_Json (Condition));
      end loop;
      return To_String (Result) & "]";
   end Conditions_To_Json;

   ------------
   -- Create --
   ------------

   procedure Create
     (Writer : in out Json_Writer;
      Path   : String)
   is
   begin
      Ada.Text_IO.Create (Writer.File, Ada.Text_IO.Out_File, Path);
   end Create;

   ---------------------
   -- Designs_To_Json --
   ---------------------

   function Designs_To_Json
     (World : Flock.Worlds.World_Type'Class)
      return String
   is
      use Ada.Strings.Unbounded;
      use Flock.Builds.Modular;

      package Design_Maps is
        new Ada.Containers.Indefinite_Ordered_Maps (String, Modular_Build);

      Designs : Design_Maps.Map;
      Result  : Unbounded_String;

      procedure Add (Build : Modular_Build);
      --  Of ships of the same design, some can have shields. They have their
      --  generator after all the parts of the others.

      ---------
      -- Add --
      ---------

      procedure Add (Build : Modular_Build) is
      begin
         if not Designs.Contains (Build.Name)
           or else Designs (Build.Name).Parts'Length < Build.Parts'Length
         then
            Designs.Include (Build.Name, Build);
         end if;
      end Add;

   begin
      for Boid of World.Boids loop
         if World.Has_Build (Boid.Id)
           and then World.Build (Boid.Id) in Modular_Build'Class
         then
            declare
               Build : constant Modular_Build :=
                         Modular_Build (World.Build (Boid.Id));
            begin
               Add (Build);
               if Build.Fighters > 0 then
                  Add (Modular_Build (Build.Fighter));
               end if;
            end;
         end if;
      end loop;

      for Build of Designs loop
         Append (Result,
                 (if Result = "" then ", ""designs"": [" else ", ")
                 & "{""ship"": """ & Build.Name & """, ""parts"": "
                 & Parts_To_Json (Build.Parts)
                 & Cockpit_To_Json (Build.Cockpit) & "}");
      end loop;
      return To_String (Result) & (if Result = "" then "" else "]");
   end Designs_To_Json;

   ----------------
   -- Finish_Run --
   ----------------

   overriding procedure Finish_Run
     (Writer : in out Json_Writer)
   is
   begin
      Ada.Text_IO.New_Line (Writer.File);
      Ada.Text_IO.Put_Line (Writer.File, "]}");
      Ada.Text_IO.Close (Writer.File);
   end Finish_Run;

   ----------------------
   -- Missiles_To_Json --
   ----------------------

   function Missiles_To_Json
     (World : Flock.Worlds.World_Type'Class;
      Since : Real)
      return String
   is
      use Ada.Strings.Unbounded;
      Missiles, Blasts : Unbounded_String;
   begin
      for I in 1 .. World.Missile_Count loop
         Append (Missiles,
                 (if I = 1 then "" else ", ") & To_Json (World.Missile (I)));
      end loop;
      for Blast of World.Blasts loop
         if Blast.Time >= Since then
            Append (Blasts,
                    (if Blasts = Null_Unbounded_String then "" else ", ")
                    & To_Json (Blast));
         end if;
      end loop;
      return ", ""missiles"": [" & To_String (Missiles)
        & "], ""blasts"": [" & To_String (Blasts) & "]";
   end Missiles_To_Json;

   -------------------
   -- Parts_To_Json --
   -------------------

   function Parts_To_Json
     (Parts : Flock.Builds.Modular.Part_Array)
      return String
   is
      use Ada.Strings.Unbounded;
      Result : Unbounded_String;
   begin
      for Part of Parts loop
         Append (Result,
                 (if Result = "" then "" else ", ")
                 & "{""kind"": """
                 & Ada.Characters.Handling.To_Lower (Part.Kind'Image)
                 & """, ""position"": " & Direction_To_Json (Part.Position)
                 & ", ""extent"": " & Direction_To_Json (Part.Extent) & "}");
      end loop;
      return "[" & To_String (Result) & "]";
   end Parts_To_Json;

   ------------------
   -- Pods_To_Json --
   ------------------

   function Pods_To_Json (Pods : Flock.Ships.Pod_Set) return String is
      use Ada.Strings.Unbounded;
      List : Unbounded_String;
   begin
      for Pod in Pods'Range loop
         if Pods (Pod) then
            Append (List, (if List = Null_Unbounded_String then "" else ", ")
                          & Trim (Pod'Image));
         end if;
      end loop;
      return (if List = Null_Unbounded_String then ""
              else ", ""pods"": [" & To_String (List) & "]");
   end Pods_To_Json;

   -------------------
   -- Shots_To_Json --
   -------------------

   function Shots_To_Json
     (Boid  : Flock.Boids.Boid_Type;
      Since : Real)
      return String
   is
      use Ada.Strings.Unbounded;
      First, Others_Text : Unbounded_String;
   begin
      for Shot of Boid.Shots loop
         if Shot.Time < Since then
            null;
         elsif First = "" then
            First := To_Unbounded_String (", ""shot"": " & To_Json (Shot));
         else
            Append (Others_Text,
                    (if Others_Text = "" then ", ""more_shots"": ["
                     else ", ") & To_Json (Shot));
         end if;
      end loop;
      return To_String (First) & To_String (Others_Text)
        & (if Others_Text = "" then "" else "]");
   end Shots_To_Json;

   -------------------
   -- Ships_To_Json --
   -------------------

   function Ships_To_Json
     (World : Flock.Worlds.World_Type'Class)
      return String
   is
      use Ada.Strings.Unbounded;
      Result : Unbounded_String;
      Seen   : Team_Sets.Set;

      function Others_To_Json (First : Flock.Boids.Boid_Type) return String;
      --  The ships in its team of another design than First, if any

      --------------------
      -- Others_To_Json --
      --------------------

      function Others_To_Json (First : Flock.Boids.Boid_Type) return String is
         List : Unbounded_String;
      begin
         if not World.Has_Build (First.Id) then
            return "";
         end if;
         for Boid of World.Boids loop
            if Boid.Team = First.Team
              and then Boid.Home = 0
              and then not Flock.Ships.Is_Drone (Boid.Ship)
              and then World.Has_Build (Boid.Id)
              and then World.Build (Boid.Id).Name
                       /= World.Build (First.Id).Name
            then
               Append (List,
                       (if List = "" then ", ""others"": [" else ", ")
                       & "{""id"": " & Trim (Boid.Id'Image)
                       & ", ""ship"": """ & World.Build (Boid.Id).Name
                       & """}");
            end if;
         end loop;
         return To_String (List) & (if List = "" then "" else "]");
      end Others_To_Json;

   begin
      for Boid of World.Boids loop
         if not Seen.Contains (Boid.Team) then
            Append (Result,
                    (if Seen.Is_Empty then "" else ", ")
                    & "{""team"": " & Trim (Boid.Team'Image)
                    & ", ""ship"": """ & (if World.Has_Build (Boid.Id)
                       then World.Build (Boid.Id).Name else "none")
                    & """" & Others_To_Json (Boid) & "}");
            Seen.Insert (Boid.Team);
         end if;
      end loop;
      return "[" & To_String (Result) & "]";
   end Ships_To_Json;

   -------------
   -- To_Json --
   -------------

   function To_Json
     (Ids : Flock.Worlds.Boid_Id_Vectors.Vector)
      return String
   is
      use Ada.Strings.Unbounded;
      Result : Unbounded_String;
   begin
      for Id of Ids loop
         Append (Result,
                 (if Result = Null_Unbounded_String then "" else ", ")
                 & Trim (Id'Image));
      end loop;
      return "[" & To_String (Result) & "]";
   end To_Json;

   ---------------
   -- Start_Run --
   ---------------

   overriding procedure Start_Run
     (Writer    : in out Json_Writer;
      World     : Flock.Worlds.World_Type'Class;
      Time_Step : Positive_Real)
   is
      First : Boolean := True;
   begin
      Ada.Text_IO.Put
        (Writer.File,
         "{""format"": ""flock-2"", ""units"": ""SI"", ""time_step"": "
         & To_Json (Time_Step)
         & (if World.Has_Fighters
            then ", ""teams"": " & Ships_To_Json (World)
                 & Designs_To_Json (World)
            else "")
         & ", ""obstacles"": [");
      for Obstacle of World.Obstacles loop
         Ada.Text_IO.Put
           (Writer.File, (if First then "" else ", ") & To_Json (Obstacle));
         First := False;
      end loop;
      Ada.Text_IO.Put_Line (Writer.File, "], ""frames"": [");
      Writer.First_Frame := True;
      Writer.Last_Time := World.Time;
   end Start_Run;

   -----------------
   -- Write_Frame --
   -----------------

   overriding procedure Write_Frame
     (Writer : in out Json_Writer;
      World  : Flock.Worlds.World_Type'Class)
   is
      First : Boolean := True;
   begin
      if not Writer.First_Frame then
         Ada.Text_IO.Put_Line (Writer.File, ",");
      end if;
      Writer.First_Frame := False;

      Ada.Text_IO.Put
        (Writer.File,
         "{""step"": " & Trim (World.Step_Count'Image)
         & ", ""time"": " & To_Json (World.Time)
         & ", ""lost"": " & Trim (World.Lost_Count'Image)
         & (if World.Has_Hunters
            then ", ""caught"": " & To_Json (World.Caught) else "")
         & (if World.Has_Fighters
            then ", ""destroyed"": " & To_Json (World.Destroyed) else "")
         & (if World.Has_Carriers
            then ", ""aboard"": " & To_Json (World.Aboard) else "")
         & (if World.Has_Haven
            then ", ""arrived"": " & To_Json (World.Arrived) else "")
         & (if World.Can_Break_Off
            then ", ""escaped"": " & To_Json (World.Escaped) else "")
         & (if World.Missile_Counts.Launched > 0
              or else not World.Blasts.Is_Empty
            then Missiles_To_Json (World, Writer.Last_Time) else "")
         & ", ""contacts"": " & Trim (World.Contact_Count'Image)
         & ", ""obstacles"": [");
      for Obstacle of World.Obstacles loop
         Ada.Text_IO.Put
           (Writer.File,
            (if First then "" else ", ") & Motion_To_Json (Obstacle));
         First := False;
      end loop;

      Ada.Text_IO.Put (Writer.File, "], ""goals"": [");
      First := True;
      for Team in 1 .. World.Last_Team loop
         if World.Has_Goal (Team) then
            Ada.Text_IO.Put
              (Writer.File,
               (if First then "" else ", ")
               & Goal_To_Json
                   (Team, World.Goal (Team), World.Reached_Count (Team),
                    World.Is_Haven (Team)));
            First := False;
         end if;
      end loop;

      Ada.Text_IO.Put (Writer.File, "], ""boids"": [");
      First := True;
      for Boid of World.Boids loop
         Ada.Text_IO.Put
           (Writer.File,
            (if First then "" else ", ")
            & To_Json (Boid,
                       Ship    => (if World.Has_Build (Boid.Id)
                                   then World.Build (Boid.Id).Name else ""),
                       Fuel    => World.Fuel_Share (Boid.Id),
                       Parts   => World.Part_Conditions (Boid.Id),
                       Shields => World.Shield_Conditions (Boid.Id),
                       Orders  => Computers_To_Json (World, Boid),
                       Fights  => World.Is_Fighter (Boid.Team),
                       Since   => Writer.Last_Time));
         First := False;
      end loop;
      Ada.Text_IO.Put (Writer.File, "]}");
      Writer.Last_Time := World.Time;
   end Write_Frame;

end Flock.Output.Json;
