with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;

with Pdp11.Addressable.Memory;
with Pdp11.Conversions;
with Pdp11.Devices;
with Pdp11.ISA;
with Pdp11.Machine;

package body Flock.Computers is

   use Pdp11;
   use type Pdp11.Machine.Fault_Type;

   --  Addresses and offsets are octal, as in the programs

   Ship_Base     : constant Address_Type := 8#100000#;
   Parts_Base    : constant Address_Type := 8#101000#;
   Contacts_Base : constant Address_Type := 8#102000#;
   Orders_Base   : constant Address_Type := 8#160000#;

   Part_Size     : constant := 8;
   Contact_Size  : constant := 32;

   Tables_Vector : constant Address_Type := 8#100#;
   --  Where the program says what to do when there are new tables

   Tables_Priority : constant Interrupt_Priority_Type := 6;

   Boot_Time : constant := 10_000.0;
   --  Microseconds that a program gets before the first tables

   --  The offsets of what is in the tables. See the README.

   Ship_Time      : constant Address_Type := 8#00#;
   Ship_Contacts  : constant Address_Type := 8#04#;
   Ship_Parts     : constant Address_Type := 8#06#;
   Ship_Target    : constant Address_Type := 8#10#;
   Ship_Missiles  : constant Address_Type := 8#12#;
   Ship_Velocity  : constant Address_Type := 8#14#;
   Ship_Forward   : constant Address_Type := 8#30#;
   Ship_Up        : constant Address_Type := 8#44#;
   Ship_Top_Speed : constant Address_Type := 8#60#;
   Ship_Fuel      : constant Address_Type := 8#64#;
   Ship_Fights_At : constant Address_Type := 8#70#;

   Part_Kind      : constant Address_Type := 8#0#;
   Part_Health    : constant Address_Type := 8#2#;
   Part_Full      : constant Address_Type := 8#4#;
   Part_Loaded_In : constant Address_Type := 8#6#;

   Contact_Id       : constant Address_Type := 8#00#;
   Contact_Flags    : constant Address_Type := 8#02#;
   Contact_Gap      : constant Address_Type := 8#04#;
   Contact_Position : constant Address_Type := 8#10#;
   Contact_Velocity : constant Address_Type := 8#24#;

   Orders_Target : constant Address_Type := 8#0#;

   type Byte_Array is array (Address_Type range <>) of Word_8;

   type Block_Type (Last : Address_Type) is
     new Pdp11.Devices.Instance with
      record
         Writable : Boolean := False;
         --  Whether the program can change it
         Bytes    : Byte_Array (0 .. Last) := [others => 0];
      end record;
   --  Memory that we can fill in directly

   type Block_Reference is access all Block_Type;

   overriding function Name (This : Block_Type) return String
   is (if This.Writable then "memory" else "table");

   overriding procedure Tick
     (This    : in out Block_Type;
      Elapsed : Pdp11.ISA.Microsecond_Duration;
      Handler : not null access
        Pdp11.Devices.Interrupt_Handler'Class) is null;

   overriding procedure Get_Word_8
     (From    : in out Block_Type;
      Address : Address_Type;
      Value   : out Word_8);

   overriding procedure Get_Word_16
     (From    : in out Block_Type;
      Address : Address_Type;
      Value   : out Word_16);

   overriding procedure Set_Word_8
     (To      : in out Block_Type;
      Address : Address_Type;
      Value   : Word_8);

   overriding procedure Set_Word_16
     (To      : in out Block_Type;
      Address : Address_Type;
      Value   : Word_16);

   type Block_Name is (Program, Ship, Parts, Contacts, Orders);

   type Block_Set is array (Block_Name) of Block_Reference;

   type Hardware_Type is
      record
         Machine : Pdp11.Machine.Instance;
         Memory  : Pdp11.Addressable.Memory.Memory_Reference;
         Blocks  : Block_Set;
         Failure : Ada.Strings.Unbounded.Unbounded_String;
      end record;

   procedure Free is
     new Ada.Unchecked_Deallocation (Hardware_Type, Hardware_Reference);

   procedure Free is
     new Ada.Unchecked_Deallocation (Block_Type, Block_Reference);

   procedure Free is
     new Ada.Unchecked_Deallocation
       (Pdp11.Addressable.Memory.Root_Memory_Type'Class,
        Pdp11.Addressable.Memory.Memory_Reference);

   function New_Block
     (Base     : Address_Type;
      Size     : Address_Type;
      Writable : Boolean)
      return Block_Reference;

   procedure Connect (Hardware : in out Hardware_Type);
   --  Give the machine a memory with these blocks

   procedure Execute
     (Hardware     : in out Hardware_Type;
      Microseconds : Pdp11.ISA.Microsecond_Duration);
   --  Run, and see whether the program has failed

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Natural);
   --  A word, or the largest that there is if Value does not fit

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Real);

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Flock.Vectors.Vector_3);

   ------------
   -- Adjust --
   ------------

   overriding procedure Adjust (Computer : in out Computer_Type) is
   begin
      if Computer.Hardware /= null then
         Computer.Hardware := new Hardware_Type'(Computer.Hardware.all);
         for Block of Computer.Hardware.Blocks loop
            Block := new Block_Type'(Block.all);
         end loop;
         Connect (Computer.Hardware.all);
      end if;
   end Adjust;

   -------------
   -- Connect --
   -------------

   procedure Connect (Hardware : in out Hardware_Type) is
   begin
      Hardware.Memory := Pdp11.Addressable.Memory.Create;
      for Block of Hardware.Blocks loop
         Hardware.Memory.Add_Device (Block);
      end loop;
      Hardware.Machine.Create (Hardware.Memory);
   end Connect;

   ------------
   -- Create --
   ------------

   function Create (Program : Program_Type) return Computer_Type is
      Hardware : constant Hardware_Reference := new Hardware_Type;
   begin
      Hardware.Blocks :=
        [Computers.Program => New_Block (0, Program_Size, Writable => True),
         Ship              => New_Block (Ship_Base, 8#1000#, False),
         Parts             =>
           New_Block (Parts_Base, Max_Parts * Part_Size, False),
         Contacts          =>
           New_Block (Contacts_Base, Max_Contacts * Contact_Size, False),
         Orders            => New_Block (Orders_Base, 8#100#, True)];
      Connect (Hardware.all);
      for I in Program.Image'Range loop
         Hardware.Blocks (Computers.Program).Bytes
           (Address_Type (I - Program.Image'First)) :=
             Character'Pos (Program.Image (I));
      end loop;
      for Register in Pdp11.Machine.Machine_Register loop
         Hardware.Machine.Set_Register (Register, 0);
      end loop;
      Execute (Hardware.all, Boot_Time);
      return (Ada.Finalization.Controlled with Hardware => Hardware);
   end Create;

   -------------
   -- Execute --
   -------------

   procedure Execute
     (Hardware     : in out Hardware_Type;
      Microseconds : Pdp11.ISA.Microsecond_Duration)
   is
   begin
      Hardware.Machine.Execute_Quantum (Microseconds);
      if Hardware.Machine.Fault /= Pdp11.Machine.No_Fault then
         Hardware.Failure :=
           Ada.Strings.Unbounded.To_Unbounded_String
             (Hardware.Machine.Fault_Message);
      end if;
   end Execute;

   -------------
   -- Failure --
   -------------

   function Failure (Computer : Computer_Type) return String
   is (Ada.Strings.Unbounded.To_String (Computer.Hardware.Failure));

   --------------
   -- Finalize --
   --------------

   overriding procedure Finalize (Computer : in out Computer_Type) is
   begin
      if Computer.Hardware /= null then
         Free (Computer.Hardware.Memory);
         for Block of Computer.Hardware.Blocks loop
            Free (Block);
         end loop;
         Free (Computer.Hardware);
      end if;
   end Finalize;

   -----------------
   -- Get_Word_16 --
   -----------------

   overriding procedure Get_Word_16
     (From    : in out Block_Type;
      Address : Address_Type;
      Value   : out Word_16)
   is
   begin
      if Address >= From.Last then
         raise Pdp11.Addressable.Bad_Address with
           "a word that is partly outside a " & From.Name;
      end if;
      Value :=
        Word_16 (From.Bytes (Address))
        + 256 * Word_16 (From.Bytes (Address + 1));
   end Get_Word_16;

   ----------------
   -- Get_Word_8 --
   ----------------

   overriding procedure Get_Word_8
     (From    : in out Block_Type;
      Address : Address_Type;
      Value   : out Word_8)
   is
   begin
      Value := From.Bytes (Address);
   end Get_Word_8;

   ---------------
   -- New_Block --
   ---------------

   function New_Block
     (Base     : Address_Type;
      Size     : Address_Type;
      Writable : Boolean)
      return Block_Reference
   is
      Block : constant Block_Reference := new Block_Type (Last => Size - 1);
   begin
      Block.Initialize (Base, Base + Size - 1);
      Block.Writable := Writable;
      return Block;
   end New_Block;

   ------------
   -- Orders --
   ------------

   function Orders (Computer : Computer_Type) return Orders_Type is
      Target : Word_16;
   begin
      if Failure (Computer) /= "" then
         return (others => <>);
      end if;
      Computer.Hardware.Blocks (Orders).Get_Word_16 (Orders_Target, Target);
      return (Target => Boid_Id'Base (Target));
   end Orders;

   ---------
   -- Put --
   ---------

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Natural)
   is
      Word : constant Natural := Natural'Min (Value, 2 ** 16 - 1);
   begin
      Block.Bytes (Address) := Word_8 (Word mod 256);
      Block.Bytes (Address + 1) := Word_8 (Word / 256);
   end Put;

   ---------
   -- Put --
   ---------

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Real)
   is
      Largest : constant Real := Real (Float_32'Last);
      Bits    : constant Word_32 :=
                  Pdp11.Conversions.As_Word_32
                    (Float_32
                       (Real'Max (-Largest, Real'Min (Value, Largest))));
   begin
      Put (Block, Address, Natural (Bits mod 2 ** 16));
      Put (Block, Address + 2, Natural (Bits / 2 ** 16));
   end Put;

   ---------
   -- Put --
   ---------

   procedure Put
     (Block   : in out Block_Type;
      Address : Address_Type;
      Value   : Flock.Vectors.Vector_3)
   is
   begin
      Put (Block, Address, Value.X);
      Put (Block, Address + 4, Value.Y);
      Put (Block, Address + 8, Value.Z);
   end Put;

   ---------
   -- Run --
   ---------

   procedure Run
     (Computer     : in out Computer_Type;
      Milliseconds : Non_Negative_Real)
   is
      use type Pdp11.ISA.Microsecond_Duration;
      Hardware : Hardware_Type renames Computer.Hardware.all;
      Time     : constant Pdp11.ISA.Microsecond_Duration :=
                   Pdp11.ISA.Microsecond_Duration (1_000.0 * Milliseconds);
   begin
      if Failure (Computer) /= "" or else Time = 0.0 then
         return;
      end if;
      --  This writes to the stack of the program, wherever that is
      Hardware.Machine.Interrupt (Tables_Priority, Tables_Vector);
      Execute (Hardware, Time);
   exception
      when E : Pdp11.Addressable.Bad_Address =>
         Hardware.Failure :=
           Ada.Strings.Unbounded.To_Unbounded_String
             ("no stack for an interrupt: "
              & Ada.Exceptions.Exception_Message (E));
   end Run;

   -----------------
   -- Set_Word_16 --
   -----------------

   overriding procedure Set_Word_16
     (To      : in out Block_Type;
      Address : Address_Type;
      Value   : Word_16)
   is
   begin
      if Address >= To.Last then
         raise Pdp11.Addressable.Bad_Address with
           "a word that is partly outside a " & To.Name;
      end if;
      To.Set_Word_8 (Address, Word_8 (Value mod 256));
      To.Set_Word_8 (Address + 1, Word_8 (Value / 256));
   end Set_Word_16;

   ----------------
   -- Set_Word_8 --
   ----------------

   overriding procedure Set_Word_8
     (To      : in out Block_Type;
      Address : Address_Type;
      Value   : Word_8)
   is
   begin
      if not To.Writable then
         raise Pdp11.Addressable.Bad_Address with
           "a program cannot write to its tables";
      end if;
      To.Bytes (Address) := Value;
   end Set_Word_8;

   ----------
   -- Show --
   ----------

   procedure Show
     (Computer : in out Computer_Type;
      Ship     : Ship_Report;
      Parts    : Part_Report_Array;
      Contacts : Contact_Report_Array)
   is
      Blocks : Block_Set renames Computer.Hardware.Blocks;

      Ship_Table     : Block_Type renames Blocks (Computers.Ship).all;
      Part_Table     : Block_Type renames Blocks (Computers.Parts).all;
      Contact_Table  : Block_Type renames Blocks (Computers.Contacts).all;

      Part_Count     : constant Natural :=
                         Natural'Min (Parts'Length, Max_Parts);
      Contact_Count  : constant Natural :=
                         Natural'Min (Contacts'Length, Max_Contacts);

      function Percent (Share : Non_Negative_Real) return Natural
      is (if Share > 0.0 then Natural (Real'Ceiling (100.0 * Share)) else 0);
      --  Only a part that is broken has zero

      Tiny : constant := 1.0E-6;
      --  Rounding errors do not make a tenth of a second more

      function Flags (Contact : Contact_Report) return Natural
      is ((if Contact.Is_Enemy then 8#01# else 0)
          + (if Contact.Is_Large then 8#02# else 0)
          + (if Contact.Is_Target then 8#04# else 0)
          + (if Contact.Is_Attacked then 8#10# else 0)
          + (if Contact.Is_Mothership then 8#20# else 0)
          + (if Contact.Shows_Band then 8#40# else 0));

   begin
      Put (Ship_Table, Ship_Time, Ship.Time);
      Put (Ship_Table, Ship_Contacts, Contact_Count);
      Put (Ship_Table, Ship_Parts, Part_Count);
      Put (Ship_Table, Ship_Target, Natural (Ship.Target));
      Put (Ship_Table, Ship_Missiles, Ship.Missiles);
      Put (Ship_Table, Ship_Velocity, Ship.Velocity);
      Put (Ship_Table, Ship_Forward, Ship.Forward);
      Put (Ship_Table, Ship_Up, Ship.Up);
      Put (Ship_Table, Ship_Top_Speed, Ship.Top_Speed);
      Put (Ship_Table, Ship_Fuel, Ship.Fuel);
      Put (Ship_Table, Ship_Fights_At, Ship.Fights_At);

      Part_Table.Bytes := [others => 0];
      for I in 1 .. Part_Count loop
         declare
            Part : Part_Report renames Parts (Parts'First + I - 1);
            Base : constant Address_Type := Address_Type ((I - 1) * Part_Size);
         begin
            Put (Part_Table, Base + Part_Kind, Part.Kind);
            Put (Part_Table, Base + Part_Health, Percent (Part.Health));
            Put (Part_Table, Base + Part_Full, Percent (Part.Full));
            Put (Part_Table, Base + Part_Loaded_In,
                 Natural
                   (Real'Ceiling
                      (10.0 * Real'Min (Part.Loaded_In, 6_000.0) - Tiny)));
         end;
      end loop;

      Contact_Table.Bytes := [others => 0];
      for I in 1 .. Contact_Count loop
         declare
            Contact : Contact_Report renames
                        Contacts (Contacts'First + I - 1);
            Base    : constant Address_Type :=
                        Address_Type ((I - 1) * Contact_Size);
         begin
            Put (Contact_Table, Base + Contact_Id, Natural (Contact.Id));
            Put (Contact_Table, Base + Contact_Flags, Flags (Contact));
            Put (Contact_Table, Base + Contact_Gap, Contact.Gap);
            Put (Contact_Table, Base + Contact_Position, Contact.Position);
            Put (Contact_Table, Base + Contact_Velocity, Contact.Velocity);
         end;
      end loop;
   end Show;

   ----------------
   -- To_Program --
   ----------------

   function To_Program (Image : String) return Program_Type
   is ((Image => new String'(Image)));

end Flock.Computers;
