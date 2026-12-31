with Shipyard.Designs;

package Shipyard.Files is

   --  Designs as text, with one property on each line:
   --
   --     # A comment
   --     ship Patrol boat
   --
   --     hull
   --       mass 30
   --
   --     drive
   --       mass 10
   --       position -5 0 0
   --       size auto 4 6
   --       ...
   --
   --  The README describes all components and properties.

   Design_Error : exception;
   --  A mistake in the text. The message says where and what it is.

   function Read (Path : String) return Shipyard.Designs.Ship_Design;
   --  The design in this file. Raises Design_Error if it is wrong or cannot
   --  be read. A design that can be read can still have Problems.

   function Parse
     (Text   : String;
      Source : String)
      return Shipyard.Designs.Ship_Design;
   --  The design in Text. Source is what messages call it. The programs
   --  of computers are looked for in its directory first, and then in
   --  share/shipyard/programs.

end Shipyard.Files;
