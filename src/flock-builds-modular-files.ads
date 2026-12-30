package Flock.Builds.Modular.Files is

   --  Ship designs as text, one property on each line:
   --
   --     # A comment
   --     ship Patrol boat
   --     flown-like scout
   --
   --     weapon
   --       mass 2
   --       position 0.1 0.47 0
   --       ...
   --
   --  The README describes all parts and properties.

   Design_Error : exception;
   --  A mistake in a design. The message says where and what it is.

   function Read (Path : String) return Modular_Build;
   --  The design in this file. Raises Design_Error if it is wrong or cannot
   --  be read.

   function Parse
     (Text   : String;
      Source : String)
      return Modular_Build;
   --  The design in Text. Source is what messages call it. If that has a
   --  directory, the program of a computer is read from there.

end Flock.Builds.Modular.Files;
