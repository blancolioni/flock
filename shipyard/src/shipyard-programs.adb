with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;

with GNAT.OS_Lib;

package body Shipyard.Programs is

   Crate_Variable : constant String := "SHIPYARD_ALIRE_PREFIX";
   --  Alire sets this to the directory of the crate

   function Shared (Prefix : String) return String
   is (Prefix & "/share/shipyard/programs/");

   function Executable_Prefix return String;
   --  The directory above the one of the running executable, or nothing if
   --  that is not known

   -----------------------
   -- Executable_Prefix --
   -----------------------

   function Executable_Prefix return String is
      use type GNAT.OS_Lib.String_Access;

      Found : GNAT.OS_Lib.String_Access :=
                GNAT.OS_Lib.Locate_Exec_On_Path
                  (Ada.Command_Line.Command_Name);
   begin
      if Found = null then
         return "";
      end if;

      declare
         Path : constant String := GNAT.OS_Lib.Normalize_Pathname (Found.all);
      begin
         GNAT.OS_Lib.Free (Found);
         return Ada.Directories.Containing_Directory
           (Ada.Directories.Containing_Directory (Path));
      end;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
         return "";
   end Executable_Prefix;

   ----------
   -- Find --
   ----------

   function Find (Name : String; Directory : String) return String is
      Local  : constant String := Directory & Name;
      Prefix : constant String := Executable_Prefix;
      Crate  : constant String :=
                 Ada.Environment_Variables.Value (Crate_Variable, "");
   begin
      if Ada.Strings.Fixed.Index
          (Name, Ada.Strings.Maps.To_Set ("/\")) > 0
        or else GNAT.OS_Lib.Is_Regular_File (Local)
      then
         return Local;
      elsif Prefix /= ""
        and then GNAT.OS_Lib.Is_Regular_File (Shared (Prefix) & Name)
      then
         return Shared (Prefix) & Name;
      elsif Crate /= ""
        and then GNAT.OS_Lib.Is_Regular_File (Shared (Crate) & Name)
      then
         return Shared (Crate) & Name;
      else
         return Name;
      end if;
   end Find;

end Shipyard.Programs;
