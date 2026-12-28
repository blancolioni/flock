with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Flock.Boids;
with Flock.Obstacles;
with Flock.Routes;
with Flock.Vectors;

package body Flock.Output.Json is

   function Trim (Image : String) return String
   is (Ada.Strings.Fixed.Trim (Image, Ada.Strings.Both));

   function To_Json (Value : Real) return String
   is (Trim (Value'Image));

   function To_Json (Value : Flock.Vectors.Vector_3) return String
   is ("[" & To_Json (Value.X)
       & ", " & To_Json (Value.Y)
       & ", " & To_Json (Value.Z) & "]");

   type Unit_Component is delta 0.000_01 digits 6;
   --  Precise enough to draw a ship, and much shorter than a Real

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
                      ", ""engine"": " & To_Json (Boid.Engine),
                   when others => "")
             & ", ""forward"": " & Direction_To_Json (Boid.Attitude.Forward)
             & ", ""up"": " & Direction_To_Json (Boid.Attitude.Up));

   function To_Json (Boid : Flock.Boids.Boid_Type) return String
   is ("{""id"": " & Trim (Boid.Id'Image)
       & ", ""team"": " & Trim (Boid.Team'Image)
       & ", ""position"": " & To_Json (Boid.Position)
       & ", ""velocity"": " & To_Json (Boid.Velocity)
       & Attitude_To_Json (Boid)
       & (if Boid.Alarm < 0.01 then ""
          else ", ""alarm"": " & Trim (Unit_Component (Boid.Alarm)'Image))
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
      Reached  : Natural)
      return String
   is ("{""team"": " & Trim (Team'Image)
       & ", ""position"": " & To_Json (Waypoint.Position)
       & ", ""radius"": " & To_Json (Waypoint.Radius)
       & ", ""reached"": " & Trim (Reached'Image) & "}");

   function To_Json (Ids : Flock.Worlds.Boid_Id_Vectors.Vector) return String;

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
         & To_Json (Time_Step) & ", ""obstacles"": [");
      for Obstacle of World.Obstacles loop
         Ada.Text_IO.Put
           (Writer.File, (if First then "" else ", ") & To_Json (Obstacle));
         First := False;
      end loop;
      Ada.Text_IO.Put_Line (Writer.File, "], ""frames"": [");
      Writer.First_Frame := True;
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
                   (Team, World.Goal (Team), World.Reached_Count (Team)));
            First := False;
         end if;
      end loop;

      Ada.Text_IO.Put (Writer.File, "], ""boids"": [");
      First := True;
      for Boid of World.Boids loop
         Ada.Text_IO.Put
           (Writer.File, (if First then "" else ", ") & To_Json (Boid));
         First := False;
      end loop;
      Ada.Text_IO.Put (Writer.File, "]}");
   end Write_Frame;

end Flock.Output.Json;
