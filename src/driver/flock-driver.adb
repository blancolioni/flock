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

   procedure Load_Options;

   function To_Integer
     (Switch  : String;
      Image   : String;
      Default : Integer;
      Minimum : Integer)
      return Integer;

   function To_Time_Step
     (Image   : String;
      Default : Positive_Real)
      return Positive_Real;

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
         Help        => "flock (default) or orbit",
         Argument    => "NAME");
      Define_Switch
        (Config, Output_Path'Access,
         Long_Switch => "--output=",
         Help        => "JSON file to write (default flock.json)",
         Argument    => "PATH");
      Define_Switch
        (Config, Time_Step'Access,
         Long_Switch => "--time-step=",
         Help        => "Seconds per step (flock 0.1, orbit 1.0)",
         Argument    => "SECONDS");
      Define_Switch
        (Config, Step_Count'Access,
         Long_Switch => "--steps=",
         Help        => "Number of steps (flock 1200, orbit 15000)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Frame_Every'Access,
         Long_Switch => "--frame-every=",
         Help        => "Steps between output frames (flock 10, orbit 100)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Boid_Count'Access,
         Long_Switch => "--boids=",
         Help        => "Number of boids, flock only (default 100)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Team_Count'Access,
         Long_Switch => "--teams=",
         Help        => "Number of teams, flock only (default 1)",
         Argument    => "COUNT");
      Define_Switch
        (Config, Seed'Access,
         Long_Switch => "--seed=",
         Help        => "Random seed, flock only (default 1)",
         Argument    => "INTEGER");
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
      Ada.Text_IO.Put_Line (" m");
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
                 To_Time_Step (Time_Step.all, Default_Time_Step);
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

   ------------------
   -- To_Time_Step --
   ------------------

   function To_Time_Step
     (Image   : String;
      Default : Positive_Real)
      return Positive_Real
   is
   begin
      return (if Image = "" then Default else Positive_Real'Value (Image));
   exception
      when Constraint_Error =>
         raise Usage_Error with "--time-step must be a positive number";
   end To_Time_Step;

begin
   Load_Options;

   if Scenario.all in "" | "flock" then
      declare
         World : Flock.Worlds.World_Type :=
                   Flock.Scenarios.Random_Flock
                     (Boid_Count =>
                        To_Integer ("--boids", Boid_Count.all, 100, 1),
                      Team_Count =>
                        To_Integer ("--teams", Team_Count.all, 1, 1),
                      Seed       =>
                        To_Integer ("--seed", Seed.all, 1, Integer'First));
      begin
         Run (World, Flock.Scenarios.Flocking_Behaviours,
              Default_Time_Step   => 0.1,
              Default_Step_Count  => 1_200,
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
      raise Usage_Error with "--scenario must be flock or orbit";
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
