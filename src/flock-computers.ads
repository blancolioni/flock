with Flock.Ships;
with Flock.Vectors;

private with Ada.Finalization;

package Flock.Computers is

   --  The computers that ships can have to choose their tactics, one or more
   --  for each ship. Each is a PDP-11 with floating point and a program of
   --  its own, which finds what the ship knows in tables in its memory, and
   --  leaves its orders there. Only this package knows about the emulator.
   --  docs/pdp11-memory-layout.md describes the tables.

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

   Max_Computers : constant := 8;
   --  How many a ship can have

   Max_Copies : constant := 8;

   subtype Copy_Count is Positive range 1 .. Max_Copies;
   --  How many copies of its tables a computer keeps

   type Unit_Type is
      record
         Program : Program_Type;
         Speed   : Non_Negative_Real := 0.0;
         --  Milliseconds of its own time that the program gets in each
         --  second. Zero if the computer does not work.
         Health  : Non_Negative_Real := 1.0;
         --  From zero for a broken one to one
         Copies  : Copy_Count := 1;
      end record;

   type Unit_Array is array (Positive range <>) of Unit_Type;
   --  The computers of a ship, as they are now

   type Ship_Report is
      record
         Time      : Non_Negative_Real := 0.0;
         Position  : Flock.Vectors.Vector_3;
         --  In the world. Without this, a program could not tell teammates
         --  where something is.
         Velocity  : Flock.Vectors.Vector_3;
         --  In the directions of the ship (see Flock.Ships.To_Ship)
         Forward   : Flock.Vectors.Vector_3 := (1.0, 0.0, 0.0);
         Up        : Flock.Vectors.Vector_3 := (0.0, 1.0, 0.0);
         Top_Speed : Non_Negative_Real := 0.0;
         Fuel      : Non_Negative_Real := 0.0;
         --  How full its tanks are, from zero to one
         Fights_At : Non_Negative_Real := 0.0;
         --  How far the pilot would stay from its target, or zero for the
         --  usual distance
         Hit_Share : Non_Negative_Real := 1.0;
         --  Of the last missiles of its team, roughly how many hit
         Missiles  : Natural := 0;
         Target    : Boid_Id'Base := 0;
         Reach     : Non_Negative_Real := 0.0;
         --  Of the weapon that reaches furthest
         Turn_Time : Non_Negative_Real := 0.0;
         --  Seconds that it takes to turn around
         Retreats  : Boolean := False;
         Must_Aim  : Boolean := False;
         --  Whether it has to point its bow at a target to use all weapons
         Id        : Boid_Id'Base := 0;
         Hit_By    : Boid_Id'Base := 0;
         --  The ship that hit it last, or zero
         Hit_Ago   : Non_Negative_Real := Real (Float'Last);
         --  Seconds since then
         Hit_From  : Flock.Vectors.Vector_3;
         --  Where that ship was then, from where this one is now, and in its
         --  directions
         Acceleration : Non_Negative_Real := 0.0;
         --  The most that its engine can do
         Has_Bands : Boolean := False;
         Toughness : Flock.Ships.Toughness_Type := [others => 0.0];
         --  How much damage each end can take, more or less
         Walls     : Flock.Ships.Wall_Array := [others => 0.0];
         --  How full they are, from zero to one
         Has_Goal     : Boolean := False;
         --  Whether there is somewhere that its team should go
         Goal         : Flock.Vectors.Vector_3;
         --  Where that is from the ship, and in its directions
         Goal_Radius  : Non_Negative_Real := 0.0;
         --  How close is close enough
         Goal_Is_Safe : Boolean := False;
         --  Whether the ship is out of danger once it is there
         Keeps_Course : Boolean := False;
         --  Whether it should go there and not fly to its target
         Protects     : Natural := 0;
         --  How many ships are left that it should protect, wherever they are
         Protected_Middle   : Flock.Vectors.Vector_3;
         Protected_Velocity : Flock.Vectors.Vector_3;
         --  Where their middle is, and how fast it moves compared with the
         --  ship, in its directions
         Has_ECM    : Boolean := False;
         --  Whether it works, and the team uses it
         ECM_In     : Non_Negative_Real := 0.0;
         --  Seconds until it can be used again, if there is enough energy
         ECM_Energy : Non_Negative_Real := 0.0;
         ECM_Cost   : Non_Negative_Real := 0.0;
         --  What there is, and what it takes to use it once
         ECM_Radius : Non_Negative_Real := 0.0;
         --  It destroys all missiles within this distance
         Pods       : Natural := 0;
         Pod_In     : Non_Negative_Real := 0.0;
         --  How many it tows, and seconds until it can launch one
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

   type Weapon_Report is
      record
         Reach         : Non_Negative_Real := 0.0;
         Mount         : Flock.Vectors.Vector_3 := (1.0, 0.0, 0.0);
         --  Which way it points when at rest, in the directions of the ship.
         --  Zero for a turret that the ship is never in the way of.
         Limit         : Real := 1.0;
         --  The cosine of the largest angle from there at which it can fire
         Loaded_In     : Non_Negative_Real := 0.0;
         --  Seconds until it can fire
         Turret        : Boolean := False;
         Point_Defence : Boolean := False;
         Lance         : Boolean := False;
         In_Bands      : Boolean := False;
         --  Whether the bands stop its shots, so that it only fires out of
         --  the face that it is on
      end record;

   type Weapon_Report_Array is array (Positive range <>) of Weapon_Report;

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
         Has_Lance     : Boolean := False;
         Is_Dangerous  : Boolean := False;
         --  Whether that lance reaches the ship, and can fire soon or now
         Is_Protected  : Boolean := False;
         --  Whether it is one that the ship should protect
      end record;

   type Contact_Report_Array is array (Positive range <>) of Contact_Report;

   type Missile_Report is
      record
         Id       : Positive := 1;
         Gap      : Non_Negative_Real := 0.0;
         --  Between the missile and the hull
         Position : Flock.Vectors.Vector_3;
         Velocity : Flock.Vectors.Vector_3;
         --  Compared with the ship, and in its directions
      end record;
   --  One that chases the ship

   type Missile_Report_Array is array (Positive range <>) of Missile_Report;

   type Teammate_Report is
      record
         Contact       : Positive := 1;
         --  Which of the contacts it is
         Target        : Boid_Id'Base := 0;
         Is_Retreating : Boolean := False;
         Is_Hiding     : Boolean := False;
         --  Whether it has a band between itself and the enemy
         Condition     : Non_Negative_Real := 1.0;
         --  How well its ship is, from zero to one
         Missiles      : Natural := 0;
      end record;

   type Teammate_Report_Array is array (Positive range <>) of Teammate_Report;

   type Word_Type is mod 2 ** 16;

   type Message_Type is array (1 .. 7) of Word_Type;
   --  What programs of the same team can tell each other. It means whatever
   --  they agree on. There is room for a vector and a number.

   No_Message : constant Message_Type := [others => 0];

   type Letter_Type is
      record
         Sender  : Boid_Id := 1;
         Channel : Word_Type := 0;
         --  Only computers that use the same channel get it
         Message : Message_Type := No_Message;
      end record;

   type Letter_Array is array (Positive range <>) of Letter_Type;

   type Situation_Type
     (Parts, Weapons, Contacts, Missiles, Teammates, Letters : Natural) is
      record
         Ship          : Ship_Report;
         Part_List     : Part_Report_Array (1 .. Parts);
         Weapon_List   : Weapon_Report_Array (1 .. Weapons);
         Contact_List  : Contact_Report_Array (1 .. Contacts);
         Missile_List  : Missile_Report_Array (1 .. Missiles);
         Teammate_List : Teammate_Report_Array (1 .. Teammates);
         Letter_List   : Letter_Array (1 .. Letters);
      end record;
   --  All that a program can know

   Max_Parts     : constant := 64;
   Max_Weapons   : constant := 32;
   Max_Contacts  : constant := 64;
   Max_Missiles  : constant := 64;
   Max_Teammates : constant := 64;
   Max_Letters   : constant := 64;
   Highest_Id    : constant := 2 ** 16 - 2;
   --  What fits in the tables. The next number is not that of a ship: as an
   --  order for a weapon, it means that it holds its fire.

   type Order_Type is (Pilot_Decides, Yes, No);

   type Weapon_Order_Type is
      record
         Holds_Fire : Boolean := False;
         Target     : Boid_Id'Base := 0;
         --  What it fires at if it can hit it. If it cannot, or for zero, the
         --  pilot chooses.
      end record;

   type Weapon_Order_Array is
     array (Flock.Ships.Weapon_Index) of Weapon_Order_Type;

   type Orders_Type is
      record
         Target    : Boid_Id'Base := 0;
         --  Zero leaves the choice to the pilot
         Launch    : Order_Type := Pilot_Decides;
         --  Whether to launch missiles, as soon as it is safe
         Distance  : Non_Negative_Real := 0.0;
         --  How far to stay from the target, between the hulls. Zero leaves
         --  that to the pilot.
         Roll_Away : Order_Type := Pilot_Decides;
         --  Whether to roll a band between the ship and waves of missiles
         Retreat   : Order_Type := Pilot_Decides;
         Point     : Order_Type := Pilot_Decides;
         --  Whether to point the bow at the target, or to show it the best
         --  side
         Steer_In  : Non_Negative_Real := 0.0;
         Velocity  : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
         --  The velocity to fly at, and the response time: how many seconds
         --  it takes to get most of the way there. Zero seconds leave the
         --  steering to the pilot. A program uses the directions of its ship,
         --  and the world keeps this in its own.
         Steered   : Natural := 0;
         --  How often the program has given this order. When this changes, it
         --  is a new one, even if it looks the same.
         Bow       : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
         Pointed   : Natural := 0;
         --  Where to point the bow, and how often this was ordered. Zero
         --  leaves it to the pilot. The directions are as for Velocity.
         Roof      : Flock.Vectors.Vector_3 := Flock.Vectors.Zero;
         Rolled    : Natural := 0;
         --  The same for the top of the ship. It rolls until this is as close
         --  as it can be, but does not turn its bow for it.
         Holds_Bow : Boolean := False;
         --  Whether the bow stays there even if the ship cannot steer then
         ECM       : Order_Type := Pilot_Decides;
         --  Whether to use it, as soon as it is ready
         Pods      : Order_Type := Pilot_Decides;
         --  The same as Launch, for the pods. If the pilot decides, Launch
         --  is for the pods too.
         Weapons   : Weapon_Order_Array := [others => <>];
      end record;

   function Combine (First, Second : Orders_Type) return Orders_Type;
   --  What First orders, and for all that it leaves to the pilot, what Second
   --  does. A velocity belongs to its response time, and Holds_Bow to Bow.

   type Shared_Memory_Type is private;
   --  Memory that all computers of a ship can read and write. It is zero at
   --  first.

   type Computer_Type is private;
   --  A copy is a computer of its own, in the same state

   function Create (Program : Program_Type) return Computer_Type
   with Pre => Program /= No_Program;
   --  A computer that has just started. The program has had some time to get
   --  ready for the first tables.

   procedure Start
     (Computer : out Computer_Type;
      Program  : Program_Type;
      Shared   : in out Shared_Memory_Type;
      Number   : Positive := 1;
      Count    : Positive := 1)
   with Pre => Program /= No_Program and then Number <= Count;
   --  The same for one of several in a ship, that can know which it is

   Line_Size : constant := 32;
   type Line_Set is array (0 .. 255) of Boolean;
   --  The memory of the tables, in lines of this many bytes. A contact, a
   --  missile and a weapon take one each.

   procedure Show
     (Computer  : in out Computer_Type;
      Situation : Situation_Type;
      Dead      : Line_Set := [others => False])
   with Pre =>
     (for all Contact of Situation.Contact_List => Contact.Id <= Highest_Id)
     and then (for all Teammate of Situation.Teammate_List =>
                 Teammate.Contact <= Situation.Contacts)
     and then (for all Letter of Situation.Letter_List =>
                 Letter.Sender <= Highest_Id);
   --  Interrupt the program, and fill in the tables for it. If it is still
   --  busy with the last ones, nothing happens: it can finish its work
   --  without the tables changing. A program that has never taken an interrupt
   --  gets new tables every time. Letters on other channels than its own are
   --  left out, and so is what does not fit, so put what matters most first.
   --  A teammate has to be among the contacts that fit. The program finds only
   --  zeros in Dead lines.

   procedure Run
     (Computer     : in out Computer_Type;
      Milliseconds : Non_Negative_Real);
   --  Let the program run for this much of its own time. It goes on from
   --  where it was the last time.

   procedure Run
     (Computer     : in out Computer_Type;
      Milliseconds : Non_Negative_Real;
      Shared       : in out Shared_Memory_Type);
   --  The same with this in its memory, which it can change

   function Shown_Attitude
     (Computer : Computer_Type)
      return Flock.Ships.Attitude_Type;
   --  How the ship was turned in the tables that the program has. The
   --  directions in its orders are from there.

   function Orders (Computer : Computer_Type) return Orders_Type;
   --  The last that the program gave. A program that has failed gives none,
   --  and an order that means nothing leaves the choice to the pilot.

   function Message (Computer : Computer_Type) return Message_Type;
   --  What the program has to say to the other ships of its team. A program
   --  that has failed says nothing.

   function Channel (Computer : Computer_Type) return Word_Type;
   --  The one on which it talks to other ships, and listens to them. It is
   --  zero if the program does not choose one.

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

   Shared_Size : constant := 8#1000#;

   type Byte_Type is mod 2 ** 8;

   type Shared_Byte_Array is array (0 .. Shared_Size - 1) of Byte_Type;

   type Shared_Memory_Type is
      record
         Bytes : Shared_Byte_Array := [others => 0];
      end record;

   type Hardware_Type;
   type Hardware_Reference is access Hardware_Type;

   type Computer_Type is new Ada.Finalization.Controlled with
      record
         Hardware : Hardware_Reference;
      end record;

   overriding procedure Adjust (Computer : in out Computer_Type);
   overriding procedure Finalize (Computer : in out Computer_Type);

end Flock.Computers;
