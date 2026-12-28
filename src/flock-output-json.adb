with Ada.Strings.Fixed;

with Flock.Boids;
with Flock.Obstacles;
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

   function To_Json (Boid : Flock.Boids.Boid_Type) return String
   is ("{""id"": " & Trim (Boid.Id'Image)
       & ", ""team"": " & Trim (Boid.Team'Image)
       & ", ""position"": " & To_Json (Boid.Position)
       & ", ""velocity"": " & To_Json (Boid.Velocity) & "}");

   function To_Json (Obstacle : Flock.Obstacles.Obstacle_Type) return String
   is ("{""id"": " & Trim (Obstacle.Id'Image)
       & ", ""position"": " & To_Json (Obstacle.Position)
       & ", ""radius"": " & To_Json (Obstacle.Radius)
       & ", ""mu"": " & To_Json (Obstacle.Mu) & "}");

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
         "{""format"": ""flock-1"", ""units"": ""SI"", ""time_step"": "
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
         & ", ""boids"": [");
      for Boid of World.Boids loop
         Ada.Text_IO.Put
           (Writer.File, (if First then "" else ", ") & To_Json (Boid));
         First := False;
      end loop;
      Ada.Text_IO.Put (Writer.File, "]}");
   end Write_Frame;

end Flock.Output.Json;
