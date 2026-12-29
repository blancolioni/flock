private with Ada.Text_IO;

package Flock.Output.Json is

   type Json_Writer is limited new Writer_Interface with private;
   --  Writes a run as a single JSON document, with one frame per line

   procedure Create
     (Writer : in out Json_Writer;
      Path   : String);
   --  Create the output file, replacing any existing file

   overriding procedure Start_Run
     (Writer    : in out Json_Writer;
      World     : Flock.Worlds.World_Type'Class;
      Time_Step : Positive_Real);

   overriding procedure Write_Frame
     (Writer : in out Json_Writer;
      World  : Flock.Worlds.World_Type'Class);

   overriding procedure Finish_Run
     (Writer : in out Json_Writer);
   --  Complete the document and close the file

private

   type Json_Writer is limited new Writer_Interface with
      record
         File        : Ada.Text_IO.File_Type;
         First_Frame : Boolean := True;
         Last_Time   : Real    := Real'First;
         --  Of the previous frame
      end record;

end Flock.Output.Json;
