with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Flock.Builds;
with Flock.Output.Json;
with Flock.Scenarios;
with Flock.Simulation;
with Flock.Worlds;

with Shipyard.Battles;
with Shipyard.Builds;
with Shipyard.Designs;
with Shipyard.Files;
with Shipyard.Reports;

procedure Shipyard.Driver is

   use Ada.Command_Line;
   use Ada.Strings.Unbounded;
   use Ada.Text_IO;
   use type Flock.Team_Id;
   use type Flock.Worlds.Blast_Kind;

   Usage_Error : exception;

   Steps       : constant := 1_800;
   Planet_Steps : constant := 3_000;
   Frame_Every : constant := 10;

   type Design_Array is
     array (Flock.Team_Id range <>) of Shipyard.Designs.Ship_Design;

   Max_Teams : constant := 8;

   Designs   : Design_Array (1 .. Max_Teams);
   Paths     : array (Flock.Team_Id range 1 .. Max_Teams) of Unbounded_String;
   Sizes     : Flock.Scenarios.Team_Sizes (1 .. Max_Teams);
   Last      : Flock.Team_Id'Base := 0;
   Technologies : array (Flock.Team_Id range 1 .. Max_Teams)
     of Shipyard.Builds.Technology_Type;
   Technology : Shipyard.Builds.Technology_Type;
   --  For the designs that follow
   Seed      : Integer := 1;
   Planet    : Boolean := False;
   Path      : Unbounded_String := To_Unbounded_String ("battle.json");

   function Starts_With (Text, Prefix : String) return Boolean
   is (Text'Length >= Prefix'Length
       and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

   procedure Put_Usage;
   procedure Read_Argument (Text : String);
   procedure Fight;

   function To_Factor (Image, What : String) return Flock.Positive_Real;
   function To_Integer (Image, What : String) return Integer;

   -----------
   -- Fight --
   -----------

   procedure Fight is

      function Ship
        (Team : Flock.Team_Id)
         return Flock.Builds.Build_Interface'Class
      is (Shipyard.Builds.To_Build (Designs (Team), Technologies (Team)));

      function Own_Side (Team : Flock.Team_Id) return Natural
      is (Positive (Team));

      Battle : Shipyard.Battles.Battle_Type :=
                 Shipyard.Battles.Create
                   (Sizes (1 .. Last), Ship'Access, Seed, Own_Side'Access,
                    Place => (if Planet then Shipyard.Battles.Around_Planet
                              else Shipyard.Battles.Among_Rocks),
                    Home  => 1);
      Writer : Flock.Output.Json.Json_Writer;
      Left   : Flock.Scenarios.Team_Sizes (1 .. Last) := [others => 0];
      Adrift : Flock.Scenarios.Team_Sizes (1 .. Last) := [others => 0];
      --  Those of Left that nobody flies any more
   begin
      Writer.Create (To_String (Path));
      Flock.Simulation.Run
        (Battle.World, Battle.Teams, Writer, Shipyard.Battles.Time_Step,
         (if Planet then Planet_Steps else Steps), Frame_Every);
      for Boid of Battle.World.Boids loop
         Left (Boid.Team) := @ + 1;
         if Boid.Inert then
            Adrift (Boid.Team) := @ + 1;
         end if;
      end loop;
      for Team in Left'Range loop
         Put_Line
           ("Team" & Team'Image & ":" & Left (Team)'Image & " of"
            & Sizes (Team)'Image & " "
            & Designs (Team).Name & " left"
            & (if Adrift (Team) = 0 then ""
               else "," & Adrift (Team)'Image & " adrift"));
      end loop;
      declare
         Exploded : Natural := 0;
      begin
         for Blast of Battle.World.Blasts loop
            if Blast.Kind = Flock.Worlds.Part_Exploded then
               Exploded := @ + 1;
            end if;
         end loop;
         if Exploded > 0 then
            Put_Line ("Explodium:" & Exploded'Image
                      & (if Exploded = 1 then " component" else " components")
                      & " exploded");
         end if;
      end;
      declare
         Failures : constant
           Flock.Worlds.Computer_Failure_Vectors.Vector :=
             Battle.World.Computer_Failures;
      begin
         if not Failures.Is_Empty then
            Put_Line ("Computers:" & Failures.Last_Index'Image
                      & " failures, first: "
                      & To_String (Failures.First_Element.Message));
         end if;
      end;
      Put_Line ("Wrote " & To_String (Path));
   end Fight;

   ---------------
   -- Put_Usage --
   ---------------

   procedure Put_Usage is
   begin
      Put_Line ("Usage: shipyard-driver DESIGN...");
      Put_Line ("       shipyard-driver [--seed=N] [--output=FILE] "
                & "[--planet]");
      Put_Line ("                       DESIGN:COUNT DESIGN:COUNT...");
      Put_Line ("Describe ships, or let teams of them fight and record it "
                & "for the viewer of flock.");
      Put_Line ("Before a DESIGN, --weapons=1.5, --defence=1.5 or "
                & "--computers=1.5 make that technology");
      Put_Line ("of it and all that follow so many times as good as usual.");
      Put_Line ("With --planet, team 1 starts in orbit around one, and the "
                & "others attack it.");
      Put_Line ("A DESIGN is a file, such as "
                & "share/shipyard/ships/corvette.design");
   end Put_Usage;

   -------------------
   -- Read_Argument --
   -------------------

   procedure Read_Argument (Text : String) is
      Equals : constant Natural := Ada.Strings.Fixed.Index (Text, "=");
      Colon  : constant Natural :=
                 Ada.Strings.Fixed.Index
                   (Text, ":", Going => Ada.Strings.Backward);
      Has_Count : constant Boolean :=
                    Colon > 0
                      and then Colon < Text'Last
                      and then (for all Ch of Text (Colon + 1 .. Text'Last) =>
                                  Ch in '0' .. '9');
      --  A path on Windows can have a colon too
   begin
      if Starts_With (Text, "--seed=") then
         Seed := To_Integer (Text (Equals + 1 .. Text'Last), "--seed");
      elsif Starts_With (Text, "--output=") and then Equals < Text'Last then
         Path := To_Unbounded_String (Text (Equals + 1 .. Text'Last));
      elsif Starts_With (Text, "--weapons=") then
         Technology.Weapons :=
           To_Factor (Text (Equals + 1 .. Text'Last), "--weapons");
      elsif Starts_With (Text, "--defence=") then
         Technology.Defence :=
           To_Factor (Text (Equals + 1 .. Text'Last), "--defence");
      elsif Starts_With (Text, "--computers=") then
         Technology.Computers :=
           To_Factor (Text (Equals + 1 .. Text'Last), "--computers");
      elsif Text = "--planet" then
         Planet := True;
      elsif Starts_With (Text, "-") then
         raise Usage_Error with "unknown option " & Text;
      elsif Last = Max_Teams then
         raise Usage_Error with "too many ships";
      else
         Last := @ + 1;
         Technologies (Last) := Technology;
         Designs (Last) :=
           Shipyard.Files.Read
             (if Has_Count then Text (Text'First .. Colon - 1) else Text);
         Paths (Last) :=
           To_Unbounded_String
             (if Has_Count then Text (Text'First .. Colon - 1) else Text);
         Sizes (Last) := 0;
         if Has_Count then
            declare
               Count : constant Integer :=
                         To_Integer (Text (Colon + 1 .. Text'Last), Text);
            begin
               if Count not in 1 .. 1_000 then
                  raise Usage_Error with
                    Text & " needs a number from 1 to 1000";
               end if;
               Sizes (Last) := Count;
            end;
         end if;
      end if;
   end Read_Argument;

   ---------------
   -- To_Factor --
   ---------------

   function To_Factor (Image, What : String) return Flock.Positive_Real is
   begin
      return Flock.Positive_Real'Value (Image);
   exception
      when Constraint_Error =>
         raise Usage_Error with What & " needs a number above zero";
   end To_Factor;

   ----------------
   -- To_Integer --
   ----------------

   function To_Integer (Image, What : String) return Integer is
   begin
      return Integer'Value (Image);
   exception
      when Constraint_Error =>
         raise Usage_Error with What & " needs a whole number";
   end To_Integer;

begin
   if Argument_Count = 1 and then Argument (1) = "--help" then
      Put_Usage;
      return;
   end if;

   for I in 1 .. Argument_Count loop
      Read_Argument (Argument (I));
   end loop;

   if Last = 0 then
      raise Usage_Error with "name a design, or use --help";
   elsif (for all Size of Sizes (1 .. Last) => Size = 0) then
      for Design of Designs (1 .. Last) loop
         Shipyard.Reports.Put (Design);
      end loop;
   elsif Last < 2 or else (for some Size of Sizes (1 .. Last) => Size = 0) then
      raise Usage_Error with
        "a battle needs a number for each of at least two teams, such as "
        & "share/shipyard/ships/corvette.design:4 "
        & "share/shipyard/ships/interceptor.design:12";
   else
      for Design of Designs (1 .. Last) loop
         if not Design.Can_Be_Built then
            Shipyard.Reports.Put (Design);
            raise Usage_Error with Design.Name & " cannot be built";
         end if;
      end loop;
      for I in 1 .. Last loop
         for J in 1 .. I - 1 loop
            if Designs (I).Name = Designs (J).Name
              and then Paths (I) /= Paths (J)
            then
               raise Usage_Error with
                 "two different designs are called " & Designs (I).Name;
            end if;
         end loop;
      end loop;
      --  The viewer tells designs apart by their names
      Fight;
   end if;
exception
   when E : Usage_Error | Shipyard.Files.Design_Error =>
      Put_Line (Standard_Error,
                "shipyard-driver: " & Ada.Exceptions.Exception_Message (E));
      Set_Exit_Status (Failure);
end Shipyard.Driver;
