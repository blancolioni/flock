private package Shipyard.Programs is

   --  Where the programs of ship computers are

   function Find (Name : String; Directory : String) return String;
   --  The path of the program that a design in Directory calls Name.
   --  Directory is empty, or ends with a slash.
   --
   --  A Name with a directory of its own starts from Directory. For one
   --  without, the first of these places that has it counts:
   --
   --  1. Directory, so that a design can bring its own programs
   --  2. share/shipyard/programs of the installation or the crate that the
   --     running executable is in
   --  3. the same in the crate that Alire says shipyard is in. This is for
   --     the executables of other crates, when Alire runs them.
   --
   --  This is just Name if none has it.

end Shipyard.Programs;
