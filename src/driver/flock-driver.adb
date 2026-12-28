with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;

with GNAT.Command_Line;
with GNAT.Strings;

with Flock.Behaviours;
with Flock.Metrics;
with Flock.Output.Json;
with Flock.Scenarios;
with Flock.Simulation;
with Flock.Worlds;

procedure Flock.Driver is

   Usage_Error : exception;

   Scenario    : aliased GNAT.Strings.String_Access;
   Output_Path : aliased GNAT.Strings.String_Access;
   Time_Step   : aliased GNAT.Strings.String_Access;
   Step_Count  : aliased GNAT.Strings.String_Access;
   Frame_Every : aliased GNAT.Strings.String_Access;
   Boid_Count  : aliased GNAT.Strings.String_Access;
   Team_Count  : aliased GNAT.Strings.String_Access;
   Seed        : aliased GNAT.Strings.String_Access;
   Cruise      : aliased GNAT.Strings.String_Access;
   No_Avoid    : aliased Boolean := False;

   procedure Load_Options;

   function To_Integer
     (Switch  : String;
      Image   : String;
      Default : Integer;
      Minimum : Integer)
      return Integer;

   function To_Positive_Real
     (Switch  : String;
      Image   : String;
      Default : Positive_Real)
      return Positive_Real;

   function Chosen_Boid_Count return Positive
   is (To_Integer ("--boids", Boid_Count.all, 100, 1));

   function Chosen_Team_Count return Positive
   is (To_Integer ("--teams", Team_Count.all, 1, 1));

   function Chosen_Seed return Integer
   is (To_Integer ("--seed", Seed.all, 1, Integer'First));

   procedure Run
     (World               : in out Flock.Worlds.World_Type;
      Behaviours          : Flock.Behaviours.Behaviour_List;
      Default_Time_Step   : Positive_Real;
      Default_Step_Count  : Natural;
      Default_Frame_Every : Positive);

   procedure Report
     (Label : String;
      World : Flock.Worlds.World_Type);

   ------------------
   -- Load_Options --
   ------------------

   procedure Load_Options is
      use GNAT.Command_Line;
      Config : Command_Line_Configuration;
   begin
      Set_Usage
        (Config,
         Usage => "[switches]",
         Help  => "Simulate flocking in space");
      Define_Switch
        (Config, Scenario'Access,
         Long_Switch => "--scenario=",
         Help        => "flock (default), tour, planet or orbit",
         Argument    => "NAME");
      Define_Switch
        (Config, Output_Path'Access,
         Long_Switch => "--output=",
         Help        => "JSON file to write (default flock.json)",
         Argument    => "PATH");
      Define_Switch
        (Config, Time_Step'Access,
         Long_Switch => "--time-step=",
         Help        => "Seconds per step (default 0.1, orbit 1.0)",
         Argument    => "SECONDS");
      Define_Switch
        (Config, Step_Count'Access,
         Long_Switch => "--steps=",
         Help        => "Steps to run (default depends on the scenario)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Frame_Every'Access,
         Long_Switch => "--frame-every=",
         Help        => "Steps between output frames (default 10, orbit 100)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Boid_Count'Access,
         Long_Switch => "--boids=",
         Help        => "Number of boids, not for orbit (default 100)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Team_Count'Access,
         Long_Switch => "--teams=",
         Help        => "Number of teams, not for orbit (default 1)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Seed'Access,
         Long_Switch => "--seed=",
         Help        => "Random seed, not for orbit (default 1)",
         Argument    => "INTEGER");
      Define_Switch
        (Config, No_Avoid'Access,
         Long_Switch => "--no-avoidance",
         Help        => "Do not steer around obstacles (planet only)");
      Define_Switch
        (Config, Cruise'Access,
         Long_Switch => "--cruise-speed=",
         Help        => "Speed for boids to keep, m/s (flock only)",
         Argument    => "SPEED");
      Getopt (Config);
   end Load_Options;

   ------------
   -- Report --
   ------------

   procedure Report
     (Label : String;
      World : Flock.Worlds.World_Type)
   is
      package Real_IO is new Ada.Text_IO.Float_IO (Real);
   begin
      Ada.Text_IO.Put (Label & ": polarisation ");
      Real_IO.Put (Flock.Metrics.Polarisation (World), 1, 3, 0);
      Ada.Text_IO.Put (", spread ");
      Real_IO.Put (Flock.Metrics.Spread (World), 1, 1, 0);
      Ada.Text_IO.Put_Line
        (" m," & World.Boid_Count'Image & " boids,"
         & World.Lost_Count'Image & " lost,"
         & World.Contact_Count'Image & " contacts");
   end Report;

   ---------
   -- Run --
   ---------

   procedure Run
     (World               : in out Flock.Worlds.World_Type;
      Behaviours          : Flock.Behaviours.Behaviour_List;
      Default_Time_Step   : Positive_Real;
      Default_Step_Count  : Natural;
      Default_Frame_Every : Positive)
   is
      Path   : constant String :=
                 (if Output_Path.all = "" then "flock.json"
                  else Output_Path.all);
      Dt     : constant Positive_Real :=
                 To_Positive_Real
                   ("--time-step", Time_Step.all, Default_Time_Step);
      Steps  : constant Natural :=
                 To_Integer
                   ("--steps", Step_Count.all, Default_Step_Count, 0);
      Every  : constant Positive :=
                 To_Integer
                   ("--frame-every", Frame_Every.all,
                    Default_Frame_Every, 1);
      Writer : Flock.Output.Json.Json_Writer;
   begin
      Writer.Create (Path);
      Report ("Start", World);
      Flock.Simulation.Run (World, Behaviours, Writer, Dt, Steps, Every);
      Report ("End", World);
      Ada.Text_IO.Put_Line ("Wrote " & Path);
   end Run;

   ----------------
   -- To_Integer --
   ----------------

   function To_Integer
     (Switch  : String;
      Image   : String;
      Default : Integer;
      Minimum : Integer)
      return Integer
   is
      Value : Integer := Default;
   begin
      if Image /= "" then
         Value := Integer'Value (Image);
      end if;
      if Value < Minimum then
         raise Constraint_Error;
      end if;
      return Value;
   exception
      when Constraint_Error =>
         raise Usage_Error with
           Switch & " must be an integer"
           & (if Minimum = Integer'First then ""
              else " and at least" & Minimum'Image);
   end To_Integer;

   ----------------------
   -- To_Positive_Real --
   ----------------------

   function To_Positive_Real
     (Switch  : String;
      Image   : String;
      Default : Positive_Real)
      return Positive_Real
   is
   begin
      return (if Image = "" then Default else Positive_Real'Value (Image));
   exception
      when Constraint_Error =>
         raise Usage_Error with Switch & " must be a positive number";
   end To_Positive_Real;

begin
   Load_Options;

   if Scenario.all in "" | "flock" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Random_Flock
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              (if Cruise.all = "" then Flock.Scenarios.Flocking_Behaviours
               else Flock.Scenarios.Cruising_Behaviours
                      (To_Positive_Real
                         ("--cruise-speed", Cruise.all, Default => 1.0))),
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_200,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "tour" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Grand_Tour
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World, Flock.Scenarios.Tour_Behaviours,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 3_000,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "planet" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Planet_Encounter
                     (Chosen_Boid_Count, Chosen_Team_Count, Chosen_Seed);
      begin
         Run (World,
              Flock.Scenarios.Planet_Behaviours
                (Avoid_Obstacles => not No_Avoid),
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_800,
              Default_Frame_Every => 10);
      end;
   elsif Scenario.all = "orbit" then
      declare
         World         : Flock.Worlds.World_Type :=
                           Flock.Scenarios.Circular_Orbit;
         No_Behaviours : Flock.Behaviours.Behaviour_List;
      begin
         Run (World, No_Behaviours,
              Default_Time_Step   => 1.0,
              Default_Step_Count  => 15_000,
              Default_Frame_Every => 100);
      end;
   else
      raise Usage_Error with "--scenario must be flock, tour, planet or orbit";
   end if;

exception
   when GNAT.Command_Line.Exit_From_Command_Line =>
      null;
   when GNAT.Command_Line.Invalid_Switch =>
      --  Getopt has already reported this
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when GNAT.Command_Line.Invalid_Parameter =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "flock-driver: missing or invalid switch value; try --help");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when E : Usage_Error | Ada.Text_IO.Name_Error | Ada.Text_IO.Use_Error =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "flock-driver: " & Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Flock.Driver;
