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
   Missiles_Base : constant Address_Type := 8#106000#;
   Team_Base     : constant Address_Type := 8#112000#;
   Letters_Base  : constant Address_Type := 8#114000#;
   Weapons_Base  : constant Address_Type := 8#116000#;
   Shared_Base   : constant Address_Type := 8#140000#;
   Orders_Base   : constant Address_Type := 8#160000#;

   Part_Size     : constant := 8;
   Contact_Size  : constant := 32;
   --  Also of a missile
   Teammate_Size : constant := 16;
   Letter_Size   : constant := 16;
   Weapon_Size   : constant := 32;

   Tables_Vector : constant Address_Type := 8#100#;
   --  Where the program says what to do when there are new tables

   Tables_Priority : constant Interrupt_Priority_Type := 6;

   Boot_Time : constant := 10_000.0;
   --  Microseconds that a program gets before the first tables

   --  The offsets of what is in the tables. If one changes, change
   --  docs/pdp11-memory-layout.md too.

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
   Ship_Incoming  : constant Address_Type := 8#74#;
   Ship_Teammates : constant Address_Type := 8#76#;
   Ship_Hit_Share : constant Address_Type := 8#100#;
   Ship_Letters   : constant Address_Type := 8#104#;
   Ship_Position  : constant Address_Type := 8#110#;
   Ship_Reach     : constant Address_Type := 8#124#;
   Ship_Turn_Time : constant Address_Type := 8#130#;
   Ship_Flags     : constant Address_Type := 8#134#;
   Ship_Weapons   : constant Address_Type := 8#136#;
   Ship_Id        : constant Address_Type := 8#140#;
   Ship_Hit_By    : constant Address_Type := 8#142#;
   Ship_Hit_Ago   : constant Address_Type := 8#144#;
   Ship_Hit_From  : constant Address_Type := 8#150#;
   Ship_Acceleration : constant Address_Type := 8#164#;
   Ship_Front     : constant Address_Type := 8#170#;
   Ship_Back      : constant Address_Type := 8#174#;
   Ship_Left      : constant Address_Type := 8#200#;
   Ship_Right     : constant Address_Type := 8#204#;
   Ship_Goal      : constant Address_Type := 8#210#;
   Ship_Goal_Radius : constant Address_Type := 8#224#;
   Ship_Protects  : constant Address_Type := 8#230#;
   Ship_Protected_Middle   : constant Address_Type := 8#234#;
   Ship_Protected_Velocity : constant Address_Type := 8#250#;
   Ship_ECM        : constant Address_Type := 8#264#;
   Ship_ECM_In     : constant Address_Type := 8#266#;
   Ship_ECM_Energy : constant Address_Type := 8#270#;
   Ship_ECM_Cost   : constant Address_Type := 8#274#;
   Ship_ECM_Radius : constant Address_Type := 8#300#;
   Ship_Pods       : constant Address_Type := 8#304#;
   Ship_Pod_In     : constant Address_Type := 8#306#;
   Ship_Computer   : constant Address_Type := 8#310#;
   Ship_Computers  : constant Address_Type := 8#312#;
   --  These two do not change after the start

   Part_Kind      : constant Address_Type := 8#0#;
   Part_Health    : constant Address_Type := 8#2#;
   Part_Full      : constant Address_Type := 8#4#;
   Part_Loaded_In : constant Address_Type := 8#6#;

   Contact_Id       : constant Address_Type := 8#00#;
   Contact_Flags    : constant Address_Type := 8#02#;
   Contact_Gap      : constant Address_Type := 8#04#;
   Contact_Position : constant Address_Type := 8#10#;
   Contact_Velocity : constant Address_Type := 8#24#;
   --  A missile has the same, but no flags

   Teammate_Id        : constant Address_Type := 8#00#;
   Teammate_Target    : constant Address_Type := 8#02#;
   Teammate_Flags     : constant Address_Type := 8#04#;
   Teammate_Condition : constant Address_Type := 8#06#;
   Teammate_Missiles  : constant Address_Type := 8#10#;
   Teammate_Contact   : constant Address_Type := 8#12#;

   Letter_Sender  : constant Address_Type := 8#00#;
   Letter_Message : constant Address_Type := 8#02#;

   Weapon_Flags     : constant Address_Type := 8#00#;
   Weapon_Loaded_In : constant Address_Type := 8#02#;
   Weapon_Reach     : constant Address_Type := 8#04#;
   Weapon_Mount     : constant Address_Type := 8#10#;
   Weapon_Limit     : constant Address_Type := 8#24#;

   Orders_Target    : constant Address_Type := 8#00#;
   Orders_Launch    : constant Address_Type := 8#02#;
   Orders_Distance  : constant Address_Type := 8#04#;
   Orders_Roll_Away : constant Address_Type := 8#10#;
   Orders_Retreat   : constant Address_Type := 8#12#;
   Orders_Point     : constant Address_Type := 8#14#;
   Orders_Message   : constant Address_Type := 8#20#;
   Orders_Channel   : constant Address_Type := 8#36#;
   Orders_Velocity  : constant Address_Type := 8#40#;
   Orders_Steer_In  : constant Address_Type := 8#54#;
   Orders_Bow       : constant Address_Type := 8#60#;
   Orders_Roof      : constant Address_Type := 8#74#;
   Orders_Hold      : constant Address_Type := 8#110#;
   Orders_ECM       : constant Address_Type := 8#112#;
   Orders_Pods      : constant Address_Type := 8#114#;
   Orders_Weapons   : constant Address_Type := 8#200#;
   --  A word for each weapon

   Hold_Fire : constant Word_16 := Highest_Id + 1;

   type Standing_Order is (Steering, Pointing, Rolling);
   --  Those with directions of the ship, which have to be converted

   Order_End : constant array (Standing_Order) of Address_Type :=
                 [Steering => Orders_Steer_In + 3,
                  Pointing => Orders_Bow + 11,
                  Rolling  => Orders_Roof + 11];
   --  A program writes the byte here last, and that makes it a new order

   type Order_Count is array (Standing_Order) of Natural;

   type Byte_Array is array (Address_Type range <>) of Word_8;

   type Block_Type (Last : Address_Type) is
     new Pdp11.Devices.Instance with
      record
         Writable : Boolean := False;
         --  Whether the program can change it
         Given    : Order_Count := [others => 0];
         --  How often it has written to the end of each, for the orders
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

   type Block_Name is
     (Program, Ship, Parts, Contacts, Missiles, Teammates, Letters, Weapons,
      Shared, Orders);

   type Block_Set is array (Block_Name) of Block_Reference;

   type Hardware_Type is
      record
         Machine : Pdp11.Machine.Instance;
         Memory  : Pdp11.Addressable.Memory.Memory_Reference;
         Blocks  : Block_Set;
         Listens : Boolean := False;
         --  Whether the program has ever taken an interrupt
         Shown   : Flock.Ships.Attitude_Type;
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

   procedure Interrupt
     (Hardware : in out Hardware_Type;
      Taken    : out Boolean);
   --  Tell the program that there are new tables. It does not take this
   --  while it is busy with the last ones. If it does, it starts with them
   --  the next time that it runs.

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
   -- Channel --
   -------------

   function Channel (Computer : Computer_Type) return Word_Type is
      Value : Word_16;
   begin
      Computer.Hardware.Blocks (Orders).Get_Word_16 (Orders_Channel, Value);
      return Word_Type (Value);
   end Channel;

   -------------
   -- Combine --
   -------------

   function Combine (First, Second : Orders_Type) return Orders_Type is

      function Combine (First, Second : Order_Type) return Order_Type
      is (if First = Pilot_Decides then Second else First);

      use type Flock.Vectors.Vector_3;
      Steering : constant Orders_Type :=
                   (if First.Steer_In > 0.0 then First else Second);
      Pointing : constant Orders_Type :=
                   (if First.Bow /= Flock.Vectors.Zero then First else Second);
      Rolling  : constant Orders_Type :=
                   (if First.Roof /= Flock.Vectors.Zero then First
                    else Second);
   begin
      return
        (Target    => (if First.Target > 0 then First.Target
                       else Second.Target),
         Launch    => Combine (First.Launch, Second.Launch),
         Distance  => (if First.Distance > 0.0 then First.Distance
                       else Second.Distance),
         Roll_Away => Combine (First.Roll_Away, Second.Roll_Away),
         Retreat   => Combine (First.Retreat, Second.Retreat),
         Point     => Combine (First.Point, Second.Point),
         Steer_In  => Steering.Steer_In,
         Velocity  => Steering.Velocity,
         Steered   => Steering.Steered,
         Bow       => Pointing.Bow,
         Pointed   => Pointing.Pointed,
         Holds_Bow => Pointing.Holds_Bow,
         Roof      => Rolling.Roof,
         Rolled    => Rolling.Rolled,
         ECM       => Combine (First.ECM, Second.ECM),
         Pods      => Combine (First.Pods, Second.Pods),
         Weapons   =>
           [for I in Flock.Ships.Weapon_Index =>
              (if First.Weapons (I) = (others => <>) then Second.Weapons (I)
               else First.Weapons (I))]);
   end Combine;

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
      Shared : Shared_Memory_Type;
   begin
      return Computer : Computer_Type do
         Start (Computer, Program, Shared);
      end return;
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
   exception
      --  The emulator does not have a fault for everything that damaged
      --  programs try to do
      when E : others =>
         Hardware.Failure :=
           Ada.Strings.Unbounded.To_Unbounded_String
             ("impossible instruction: "
              & Ada.Exceptions.Exception_Message (E));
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
   -- Interrupt --
   ---------------

   procedure Interrupt
     (Hardware : in out Hardware_Type;
      Taken    : out Boolean)
   is
      Stack  : constant Pdp11.Machine.Machine_Register := 6;
      Before : constant Word_16 := Hardware.Machine.Get_Register (Stack);
   begin
      --  This writes to the stack of the program, wherever that is
      Hardware.Machine.Interrupt (Tables_Priority, Tables_Vector);
      Taken := Hardware.Machine.Get_Register (Stack) /= Before;
      Hardware.Listens := @ or else Taken;
   exception
      when E : Pdp11.Addressable.Bad_Address =>
         Taken := False;
         Hardware.Failure :=
           Ada.Strings.Unbounded.To_Unbounded_String
             ("no stack for an interrupt: "
              & Ada.Exceptions.Exception_Message (E));
   end Interrupt;

   -------------
   -- Message --
   -------------

   function Message (Computer : Computer_Type) return Message_Type is
      Value : Word_16;
   begin
      return Result : Message_Type := No_Message do
         if Failure (Computer) = "" then
            for I in Result'Range loop
               Computer.Hardware.Blocks (Orders).Get_Word_16
                 (Orders_Message + Address_Type (2 * (I - 1)), Value);
               Result (I) := Word_Type (Value);
            end loop;
         end if;
      end return;
   end Message;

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

      function Word (Address : Address_Type) return Word_16;

      function Order (Address : Address_Type) return Order_Type
      is (case Word (Address) is
             when 1      => Yes,
             when 2      => No,
             when others => Pilot_Decides);

      function Is_Number (Address : Address_Type) return Boolean
      is ((Word (Address + 2) and 16#7F80#) /= 16#7F80#);
      --  Whether the float there is not infinite, and is a number at all

      function Number (Address : Address_Type) return Real
      is (Real (Pdp11.Conversions.As_Float_32
                  (Word (Address), Word (Address + 2))))
      with Pre => Is_Number (Address);

      function Not_Negative (Address : Address_Type) return Non_Negative_Real
      is (if Is_Number (Address) then Real'Max (0.0, Number (Address))
          else 0.0);

      function Is_Vector (Address : Address_Type) return Boolean
      is (Is_Number (Address)
          and then Is_Number (Address + 4)
          and then Is_Number (Address + 8));

      function Vector (Address : Address_Type) return Flock.Vectors.Vector_3
      is (if Is_Vector (Address)
          then (Number (Address), Number (Address + 4), Number (Address + 8))
          else Flock.Vectors.Zero);

      function Weapon_Order (Value : Word_16) return Weapon_Order_Type
      is (if Value = Hold_Fire then (Holds_Fire => True, Target => 0)
          else (Holds_Fire => False, Target => Boid_Id'Base (Value)));

      function Steers return Boolean
      is (Is_Vector (Orders_Velocity)
          and then Not_Negative (Orders_Steer_In) > 0.0);

      function Given (Order : Standing_Order) return Natural
      is (Computer.Hardware.Blocks (Computers.Orders).Given (Order));

      ----------
      -- Word --
      ----------

      function Word (Address : Address_Type) return Word_16 is
      begin
         return Value : Word_16 do
            Computer.Hardware.Blocks (Computers.Orders).Get_Word_16
              (Address, Value);
         end return;
      end Word;

   begin
      if Failure (Computer) /= "" then
         return (others => <>);
      end if;
      return
        (Target    => Boid_Id'Base (Word (Orders_Target)),
         Launch    => Order (Orders_Launch),
         Distance  => Not_Negative (Orders_Distance),
         Roll_Away => Order (Orders_Roll_Away),
         Retreat   => Order (Orders_Retreat),
         Point     => Order (Orders_Point),
         Steer_In  => (if Steers then Not_Negative (Orders_Steer_In) else 0.0),
         Velocity  =>
           (if Steers then Vector (Orders_Velocity) else Flock.Vectors.Zero),
         Steered   => Given (Steering),
         Bow       => Vector (Orders_Bow),
         Pointed   => Given (Pointing),
         Roof      => Vector (Orders_Roof),
         Rolled    => Given (Rolling),
         Holds_Bow => Word (Orders_Hold) = 1,
         ECM       => Order (Orders_ECM),
         Pods      => Order (Orders_Pods),
         Weapons   =>
           [for I in Flock.Ships.Weapon_Index =>
              Weapon_Order
                (Word (Orders_Weapons + 2 * (Address_Type (I) - 1)))]);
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
      Execute (Hardware, Time);
   end Run;

   ---------
   -- Run --
   ---------

   procedure Run
     (Computer     : in out Computer_Type;
      Milliseconds : Non_Negative_Real;
      Shared       : in out Shared_Memory_Type)
   is
      Block : Block_Type renames
                Computer.Hardware.Blocks (Computers.Shared).all;
   begin
      for I in Shared.Bytes'Range loop
         Block.Bytes (Address_Type (I)) := Word_8 (Shared.Bytes (I));
      end loop;
      Run (Computer, Milliseconds);
      for I in Shared.Bytes'Range loop
         Shared.Bytes (I) := Byte_Type (Block.Bytes (Address_Type (I)));
      end loop;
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
      for Order in Standing_Order loop
         if Address = Order_End (Order) then
            To.Given (Order) := (@ + 1) mod Natural'Last;
         end if;
      end loop;
   end Set_Word_8;

   ----------
   -- Show --
   ----------

   procedure Show
     (Computer  : in out Computer_Type;
      Situation : Situation_Type;
      Dead      : Line_Set := [others => False])
   is
      Ship     : Ship_Report renames Situation.Ship;
      Parts    : Part_Report_Array renames Situation.Part_List;
      Contacts : Contact_Report_Array renames Situation.Contact_List;

      Blocks : Block_Set renames Computer.Hardware.Blocks;

      Ship_Table     : Block_Type renames Blocks (Computers.Ship).all;
      Part_Table     : Block_Type renames Blocks (Computers.Parts).all;
      Contact_Table  : Block_Type renames Blocks (Computers.Contacts).all;
      Missile_Table  : Block_Type renames Blocks (Missiles).all;
      Teammate_Table : Block_Type renames Blocks (Teammates).all;
      Letter_Table   : Block_Type renames Blocks (Letters).all;
      Weapon_Table   : Block_Type renames Blocks (Weapons).all;

      Part_Count     : constant Natural :=
                         Natural'Min (Parts'Length, Max_Parts);
      Contact_Count  : constant Natural :=
                         Natural'Min (Contacts'Length, Max_Contacts);
      Missile_Count  : constant Natural :=
                         Natural'Min (Situation.Missiles, Max_Missiles);
      Teammate_Count : Natural := 0;
      Letter_Count   : Natural := 0;
      Weapon_Count   : constant Natural :=
                         Natural'Min (Situation.Weapons, Max_Weapons);

      function Percent (Share : Non_Negative_Real) return Natural
      is (if Share > 0.0 then Natural (Real'Ceiling (100.0 * Share)) else 0);
      --  Only a part that is broken has zero

      procedure Clear
        (Table : in out Block_Type;
         Base  : Address_Type);
      --  The dead lines of the table at this address

      Tiny : constant := 1.0E-6;
      --  Rounding errors do not make a tenth of a second more

      function Tenths (Seconds : Non_Negative_Real) return Natural
      is (Natural
            (Real'Ceiling (10.0 * Real'Min (Seconds, 6_000.0) - Tiny)));

      -----------
      -- Clear --
      -----------

      procedure Clear
        (Table : in out Block_Type;
         Base  : Address_Type)
      is
      begin
         for I in Table.Bytes'Range loop
            if Dead (Natural (Base - Ship_Base + I) / Line_Size) then
               Table.Bytes (I) := 0;
            end if;
         end loop;
      end Clear;

      function Flags (Contact : Contact_Report) return Natural
      is ((if Contact.Is_Enemy then 8#01# else 0)
          + (if Contact.Is_Large then 8#02# else 0)
          + (if Contact.Is_Target then 8#04# else 0)
          + (if Contact.Is_Attacked then 8#10# else 0)
          + (if Contact.Is_Mothership then 8#20# else 0)
          + (if Contact.Shows_Band then 8#40# else 0)
          + (if Contact.Has_Lance then 8#100# else 0)
          + (if Contact.Is_Dangerous then 8#200# else 0)
          + (if Contact.Is_Protected then 8#400# else 0));

      Is_Ready : Boolean;
   begin
      if Failure (Computer) /= "" then
         return;
      end if;
      Interrupt (Computer.Hardware.all, Is_Ready);
      if not Is_Ready and then Computer.Hardware.Listens then
         return;
      end if;

      Computer.Hardware.Shown :=
        (Forward => Ship.Forward, Up => Ship.Up, others => <>);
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
      Put (Ship_Table, Ship_Incoming, Missile_Count);
      Put (Ship_Table, Ship_Hit_Share, Ship.Hit_Share);
      Put (Ship_Table, Ship_Position, Ship.Position);
      Put (Ship_Table, Ship_Reach, Ship.Reach);
      Put (Ship_Table, Ship_Turn_Time, Ship.Turn_Time);
      Put (Ship_Table, Ship_Flags,
           (if Ship.Retreats then 1 else 0)
           + (if Ship.Must_Aim then 2 else 0)
           + (if Ship.Has_Bands then 4 else 0)
           + (if Ship.Has_Goal then 8#10# else 0)
           + (if Ship.Goal_Is_Safe then 8#20# else 0)
           + (if Ship.Keeps_Course then 8#40# else 0));
      Put (Ship_Table, Ship_Weapons, Weapon_Count);
      Put (Ship_Table, Ship_Id, Natural (Ship.Id));
      Put (Ship_Table, Ship_Hit_By, Natural (Ship.Hit_By));
      Put (Ship_Table, Ship_Hit_Ago, Ship.Hit_Ago);
      Put (Ship_Table, Ship_Hit_From, Ship.Hit_From);
      Put (Ship_Table, Ship_Acceleration, Ship.Acceleration);
      Put (Ship_Table, Ship_Front, Ship.Toughness (Flock.Ships.Front));
      Put (Ship_Table, Ship_Back, Ship.Toughness (Flock.Ships.Back));
      Put (Ship_Table, Ship_Left, Ship.Walls (Flock.Ships.Left_Side));
      Put (Ship_Table, Ship_Right, Ship.Walls (Flock.Ships.Right_Side));
      Put (Ship_Table, Ship_Goal, Ship.Goal);
      Put (Ship_Table, Ship_Goal_Radius, Ship.Goal_Radius);
      Put (Ship_Table, Ship_Protects, Ship.Protects);
      Put (Ship_Table, Ship_Protected_Middle, Ship.Protected_Middle);
      Put (Ship_Table, Ship_Protected_Velocity, Ship.Protected_Velocity);
      Put (Ship_Table, Ship_ECM, (if Ship.Has_ECM then 1 else 0));
      Put (Ship_Table, Ship_ECM_In, Tenths (Ship.ECM_In));
      Put (Ship_Table, Ship_ECM_Energy, Ship.ECM_Energy);
      Put (Ship_Table, Ship_ECM_Cost, Ship.ECM_Cost);
      Put (Ship_Table, Ship_ECM_Radius, Ship.ECM_Radius);
      Put (Ship_Table, Ship_Pods, Ship.Pods);
      Put (Ship_Table, Ship_Pod_In, Tenths (Ship.Pod_In));

      Part_Table.Bytes := [others => 0];
      for I in 1 .. Part_Count loop
         declare
            Part : Part_Report renames Parts (Parts'First + I - 1);
            Base : constant Address_Type := Address_Type ((I - 1) * Part_Size);
         begin
            Put (Part_Table, Base + Part_Kind, Part.Kind);
            Put (Part_Table, Base + Part_Health, Percent (Part.Health));
            Put (Part_Table, Base + Part_Full, Percent (Part.Full));
            Put (Part_Table, Base + Part_Loaded_In, Tenths (Part.Loaded_In));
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

      Missile_Table.Bytes := [others => 0];
      for I in 1 .. Missile_Count loop
         declare
            Missile : Missile_Report renames Situation.Missile_List (I);
            Base    : constant Address_Type :=
                        Address_Type ((I - 1) * Contact_Size);
         begin
            Put (Missile_Table, Base + Contact_Id, Missile.Id);
            Put (Missile_Table, Base + Contact_Gap, Missile.Gap);
            Put (Missile_Table, Base + Contact_Position, Missile.Position);
            Put (Missile_Table, Base + Contact_Velocity, Missile.Velocity);
         end;
      end loop;

      Teammate_Table.Bytes := [others => 0];
      for Teammate of Situation.Teammate_List loop
         if Teammate.Contact <= Contact_Count
           and then Teammate_Count < Max_Teammates
         then
            declare
               Base : constant Address_Type :=
                        Address_Type (Teammate_Count * Teammate_Size);
            begin
               Teammate_Count := @ + 1;
               Put (Teammate_Table, Base + Teammate_Id,
                    Natural (Contacts (Teammate.Contact).Id));
               Put (Teammate_Table, Base + Teammate_Target,
                    Natural (Teammate.Target));
               Put (Teammate_Table, Base + Teammate_Flags,
                    (if Teammate.Is_Retreating then 1 else 0)
                    + (if Teammate.Is_Hiding then 2 else 0));
               Put (Teammate_Table, Base + Teammate_Condition,
                    Percent (Teammate.Condition));
               Put (Teammate_Table, Base + Teammate_Missiles,
                    Teammate.Missiles);
               Put (Teammate_Table, Base + Teammate_Contact,
                    Natural (Contacts_Base)
                    + (Teammate.Contact - 1) * Contact_Size);
            end;
         end if;
      end loop;
      Put (Ship_Table, Ship_Teammates, Teammate_Count);

      Letter_Table.Bytes := [others => 0];
      for Letter of Situation.Letter_List loop
         if Letter.Channel = Channel (Computer)
           and then Letter_Count < Max_Letters
         then
            declare
               Base : constant Address_Type :=
                        Address_Type (Letter_Count * Letter_Size);
            begin
               Letter_Count := @ + 1;
               Put (Letter_Table, Base + Letter_Sender,
                    Natural (Letter.Sender));
               for J in Letter.Message'Range loop
                  Put (Letter_Table,
                       Base + Letter_Message + Address_Type (2 * (J - 1)),
                       Natural (Letter.Message (J)));
               end loop;
            end;
         end if;
      end loop;
      Put (Ship_Table, Ship_Letters, Letter_Count);

      Weapon_Table.Bytes := [others => 0];
      for I in 1 .. Weapon_Count loop
         declare
            Weapon : Weapon_Report renames Situation.Weapon_List (I);
            Base   : constant Address_Type :=
                       Address_Type ((I - 1) * Weapon_Size);
         begin
            Put (Weapon_Table, Base + Weapon_Flags,
                 (if Weapon.Turret then 8#01# else 0)
                 + (if Weapon.Point_Defence then 8#02# else 0)
                 + (if Weapon.Lance then 8#04# else 0)
                 + (if Weapon.In_Bands then 8#10# else 0));
            Put (Weapon_Table, Base + Weapon_Loaded_In,
                 Tenths (Weapon.Loaded_In));
            Put (Weapon_Table, Base + Weapon_Reach, Weapon.Reach);
            Put (Weapon_Table, Base + Weapon_Mount, Weapon.Mount);
            Put (Weapon_Table, Base + Weapon_Limit, Weapon.Limit);
         end;
      end loop;

      if (for some Line of Dead => Line) then
         Clear (Ship_Table, Ship_Base);
         Clear (Part_Table, Parts_Base);
         Clear (Contact_Table, Contacts_Base);
         Clear (Missile_Table, Missiles_Base);
         Clear (Teammate_Table, Team_Base);
         Clear (Letter_Table, Letters_Base);
         Clear (Weapon_Table, Weapons_Base);
      end if;
   end Show;

   --------------------
   -- Shown_Attitude --
   --------------------

   function Shown_Attitude
     (Computer : Computer_Type)
      return Flock.Ships.Attitude_Type
   is (Computer.Hardware.Shown);

   -----------
   -- Start --
   -----------

   procedure Start
     (Computer : out Computer_Type;
      Program  : Program_Type;
      Shared   : in out Shared_Memory_Type;
      Number   : Positive := 1;
      Count    : Positive := 1)
   is
      Hardware : constant Hardware_Reference := new Hardware_Type;
   begin
      Hardware.Blocks :=
        [Computers.Program => New_Block (0, Program_Size, Writable => True),
         Ship              => New_Block (Ship_Base, 8#1000#, False),
         Parts             =>
           New_Block (Parts_Base, Max_Parts * Part_Size, False),
         Contacts          =>
           New_Block (Contacts_Base, Max_Contacts * Contact_Size, False),
         Missiles          =>
           New_Block (Missiles_Base, Max_Missiles * Contact_Size, False),
         Teammates         =>
           New_Block (Team_Base, Max_Teammates * Teammate_Size, False),
         Letters           =>
           New_Block (Letters_Base, Max_Letters * Letter_Size, False),
         Weapons           =>
           New_Block (Weapons_Base, Max_Weapons * Weapon_Size, False),
         Computers.Shared  => New_Block (Shared_Base, Shared_Size, True),
         Orders            => New_Block (Orders_Base, 8#300#, True)];
      Connect (Hardware.all);
      for I in Program.Image'Range loop
         Hardware.Blocks (Computers.Program).Bytes
           (Address_Type (I - Program.Image'First)) :=
             Character'Pos (Program.Image (I));
      end loop;
      for Register in Pdp11.Machine.Machine_Register loop
         Hardware.Machine.Set_Register (Register, 0);
      end loop;
      Put (Hardware.Blocks (Ship).all, Ship_Computer, Number);
      Put (Hardware.Blocks (Ship).all, Ship_Computers, Count);
      Finalize (Computer);
      Computer.Hardware := Hardware;
      Run (Computer, Boot_Time / 1_000.0, Shared);
   end Start;

   ----------------
   -- To_Program --
   ----------------

   function To_Program (Image : String) return Program_Type
   is ((Image => new String'(Image)));

end Flock.Computers;
