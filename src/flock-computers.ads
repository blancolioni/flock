with Flock.Vectors;

private with Ada.Finalization;

package Flock.Computers is

   --  The computers that ships can have to choose their tactics. Each is a
   --  PDP-11 with floating point and a program of its own, which finds what
   --  the ship knows in tables in its memory, and leaves its orders there.
   --  Only this package knows about the emulator. The README describes the
   --  tables.

   Program_Size : constant := 8#100000#;
   --  How many bytes there are for a program, its data and its stack

   type Program_Type is private;
   --  Copies share the program itself, so they are cheap

   No_Program : constant Program_Type;

   function To_Program (Image : String) return Program_Type
   with Pre => Image'Length in 1 .. Program_Size;
   --  Image has the bytes of the memory of the computer, from address zero

   function Size (Program : Program_Type) return Natural;

   overriding function "=" (Left, Right : Program_Type) return Boolean;
   --  Whether they have the same bytes

   type Ship_Report is
      record
         Time      : Non_Negative_Real := 0.0;
         Velocity  : Flock.Vectors.Vector_3;
         --  In the directions of the ship (see Flock.Ships.To_Ship)
         Forward   : Flock.Vectors.Vector_3 := (1.0, 0.0, 0.0);
         Up        : Flock.Vectors.Vector_3 := (0.0, 1.0, 0.0);
         Top_Speed : Non_Negative_Real := 0.0;
         Fuel      : Non_Negative_Real := 0.0;
         --  How full its tanks are, from zero to one
         Fights_At : Non_Negative_Real := 0.0;
         --  How far it stays from its target, or zero for the usual distance
         Missiles  : Natural := 0;
         Target    : Boid_Id'Base := 0;
      end record;

   type Part_Report is
      record
         Kind      : Positive := 1;
         Health    : Non_Negative_Real := 0.0;
         Full      : Non_Negative_Real := 0.0;
         --  How well it is, and how much is left of the fuel, shield or
         --  walls in it, from zero to one
         Weapon    : Natural := 0;
         --  Which weapon of the ship it is, or zero if it is not one that
         --  works
         Launches  : Boolean := False;
         --  Whether missiles come out of it
         Loaded_In : Non_Negative_Real := 0.0;
         --  Seconds until it can fire. A build does not know this.
      end record;

   type Part_Report_Array is array (Positive range <>) of Part_Report;

   type Contact_Report is
      record
         Id            : Boid_Id := 1;
         Gap           : Non_Negative_Real := 0.0;
         --  Between the hulls
         Position      : Flock.Vectors.Vector_3;
         Velocity      : Flock.Vectors.Vector_3;
         --  Compared with the ship, and in its directions
         Is_Enemy      : Boolean := False;
         Is_Large      : Boolean := False;
         Is_Target     : Boolean := False;
         --  Whether it is what the ship attacks now
         Is_Attacked   : Boolean := False;
         --  Whether it is the target of a teammate that the pilot follows
         Is_Mothership : Boolean := False;
         Shows_Band    : Boolean := False;
      end record;

   type Contact_Report_Array is array (Positive range <>) of Contact_Report;

   Max_Parts    : constant := 64;
   Max_Contacts : constant := 64;
   Highest_Id   : constant := 2 ** 16 - 1;
   --  What fits in the tables

   type Orders_Type is
      record
         Target : Boid_Id'Base := 0;
         --  Zero leaves the choice to the pilot
      end record;

   type Computer_Type is private;
   --  A copy is a computer of its own, in the same state

   function Create (Program : Program_Type) return Computer_Type
   with Pre => Program /= No_Program;
   --  A computer that has just started. The program has had some time to get
   --  ready for the first tables.

   procedure Show
     (Computer : in out Computer_Type;
      Ship     : Ship_Report;
      Parts    : Part_Report_Array;
      Contacts : Contact_Report_Array)
   with Pre => (for all Contact of Contacts => Contact.Id <= Highest_Id);
   --  Fill in the tables. What does not fit is left out, so put the most
   --  important contacts first.

   procedure Run
     (Computer     : in out Computer_Type;
      Milliseconds : Non_Negative_Real);
   --  Tell the program that there are new tables, and let it run for this
   --  much of its own time. It goes on from where it was the last time.

   function Orders (Computer : Computer_Type) return Orders_Type;
   --  The last that the program gave. A program that has failed gives none.

   function Failure (Computer : Computer_Type) return String;
   --  Why the program has stopped, or "" if it still runs

private

   type Image_Reference is access constant String;

   type Program_Type is
      record
         Image : Image_Reference;
         --  This is never freed: a run only has a few different programs
      end record;

   No_Program : constant Program_Type := (Image => null);

   function Size (Program : Program_Type) return Natural
   is (if Program.Image = null then 0 else Program.Image'Length);

   overriding function "=" (Left, Right : Program_Type) return Boolean
   is (Left.Image = Right.Image
       or else (Left.Image /= null
                and then Right.Image /= null
                and then Left.Image.all = Right.Image.all));

   type Hardware_Type;
   type Hardware_Reference is access Hardware_Type;

   type Computer_Type is new Ada.Finalization.Controlled with
      record
         Hardware : Hardware_Reference;
      end record;

   overriding procedure Adjust (Computer : in out Computer_Type);
   overriding procedure Finalize (Computer : in out Computer_Type);

end Flock.Computers;
