with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;

with Flock.Builds.Elite;
with Flock.Cockpits;
with Flock.Computers;

package body Flock.Builds.Modular.Files is

   use Ada.Strings.Unbounded;
   use type Flock.Ships.Ship_Kind;

   Blanks : constant Ada.Strings.Maps.Character_Set :=
              Ada.Strings.Maps.To_Set
                (' ' & Ada.Characters.Latin_1.HT & Ada.Characters.Latin_1.CR);

   Byte_Order_Mark : constant String :=
                       Character'Val (16#EF#) & Character'Val (16#BB#)
                       & Character'Val (16#BF#);
   --  Some editors on Windows put this in front of the text

   Largest : constant := 1.0E6;
   --  No number in a design is larger than this

   Shortest_Interval : constant := 0.01;

   type Property_Type is
      record
         Value : Unbounded_String;
         Line  : Positive;
      end record;

   package Property_Maps is
     new Ada.Containers.Indefinite_Ordered_Maps (String, Property_Type);

   function Trim (Text : String) return String
   is (Ada.Strings.Fixed.Trim (Text, Blanks, Blanks));

   function In_File (Image : String) return String
   is (Ada.Strings.Fixed.Translate
         (Ada.Characters.Handling.To_Lower (Image),
          Ada.Strings.Maps.To_Mapping ("_", "-")));
   --  How a design writes the name of a value

   function File_Name (Kind : Part_Kind) return String
   is (In_File (Kind'Image));
   --  What a design calls this part, such as fuel-tank

   function Own_Properties (Kind : Part_Kind) return String
   is (case Kind is
          when Hull | Cargo | Jump_Drive => "",
          when Armour           => "protection",
          when Drive            => "thrust",
          when Thrusters        => "torque",
          when Power_Plant      => "output",
          when Fuel_Tank        => "capacity",
          when Weapon           => "damage reach interval turret targets",
          when Missile_Rack     => "missiles",
          when Sensors          => "sight",
          when Shield_Generator => "shield recharge",
          when Hangar           => "fighters carries",
          when Band_Drive       => "thrust wall recharge",
          when Launcher         => "missiles tubes face",
          when Computer         => "speed program copies",
          when ECM              => "energy recharge");
   --  The properties that only this kind of part has

   Cockpit_Properties : constant String :=
                          "position frame top-left top top-right left"
                          & " centre right bottom-left bottom"
                          & " bottom-right";

   function Contains_Word (List, Word : String) return Boolean
   is (Ada.Strings.Fixed.Index (" " & List & " ", " " & Word & " ") > 0);

   function First_Word (Text : String) return String;

   function Contents (Path : String) return String;
   --  All bytes of this file. Raises Name_Error or Use_Error if it cannot be
   --  read.

   --------------
   -- Contents --
   --------------

   function Contents (Path : String) return String is
      use Ada.Streams.Stream_IO;

      File : File_Type;
   begin
      Open (File, In_File, Path);
      return Text : String (1 .. Natural (Size (File))) do
         String'Read (Stream (File), Text);
         Close (File);
      end return;
   end Contents;

   ----------------
   -- First_Word --
   ----------------

   function First_Word (Text : String) return String is
   begin
      for I in Text'Range loop
         if Ada.Strings.Maps.Is_In (Text (I), Blanks) then
            return Text (Text'First .. I - 1);
         end if;
      end loop;
      return Text;
   end First_Word;

   -----------
   -- Parse --
   -----------

   function Parse
     (Text   : String;
      Source : String)
      return Modular_Build
   is
      Line       : Natural := 0;
      --  The line that is being read
      Name       : Unbounded_String;
      Flown_Like : Unbounded_String;
      Fights_At  : Property_Type := (Null_Unbounded_String, 1);
      Parts      : Part_Vectors.Vector;

      Cockpit     : Flock.Cockpits.Cockpit_Type;
      Has_Cockpit : Boolean := False;
      In_Cockpit  : Boolean := False;

      In_Part    : Boolean := False;
      Kind       : Part_Kind := Hull;
      Part_Line  : Positive := 1;
      Properties : Property_Maps.Map;
      --  Of the part that is being read, and where it starts

      procedure Fail (Message : String; At_Line : Natural)
      with No_Return;

      procedure Read_Line (Content : String);

      procedure Finish_Part;
      --  Add the part or cockpit that has been read, if there is one

      type Target_Kind is (Ships, Missiles, Walls);

      function Targets return Target_Kind;
      --  What a weapon is for

      function Carried return Modular_Kind;
      --  The design of the fighters in a hangar

      function Face return Flock.Ships.Ship_Face;
      --  Where missiles come out

      function New_Cockpit return Flock.Cockpits.Cockpit_Type;
      --  From Properties

      function New_Copies return Flock.Computers.Copy_Count;
      --  How many a computer has of its tables

      function New_Part return Part_Type;
      --  From Properties

      function New_Program return Flock.Computers.Program_Type;
      --  From the file that a computer names

      function New_Tubes return Positive;
      --  How many a launcher has

      function Number
        (Text    : String;
         Key     : String;
         At_Line : Positive)
         return Real;

      function Property
        (Key     : String;
         Minimum : Real := 0.0)
         return Real;
      --  This one must be there

      function Positive_Property (Key : String) return Positive_Real;

      function Percentage (Key : String) return Share_Type;

      function Whole_Number (Key : String) return Natural;

      function Vector (Key : String) return Flock.Vectors.Vector_3;
      --  Three numbers

      function Mount return Flock.Vectors.Vector_3;
      --  Which way a turret sticks out

      -------------
      -- Carried --
      -------------

      function Carried return Modular_Kind is
         Value : constant String :=
                   (if Properties.Contains ("carries")
                    then To_String (Properties ("carries").Value) else "");
      begin
         if Value = "" then
            Fail ("hangar has no carries", Part_Line);
         elsif Value = "light-fighter" then
            return Flock.Ships.Kind_Light_Fighter;
         elsif Value = "scout" then
            return Flock.Ships.Kind_Scout;
         else
            Fail ("carries must be light-fighter or scout",
                  Properties ("carries").Line);
         end if;
      end Carried;

      ----------
      -- Face --
      ----------

      function Face return Flock.Ships.Ship_Face is
         Value : constant String :=
                   (if Properties.Contains ("face")
                    then To_String (Properties ("face").Value) else "");
      begin
         if Value = "" then
            Fail ("launcher has no face", Part_Line);
         elsif Value = "left" then
            return Flock.Ships.Left_Side;
         elsif Value = "right" then
            return Flock.Ships.Right_Side;
         elsif Value = "forward" then
            return Flock.Ships.Bow;
         elsif Value = "back" then
            return Flock.Ships.Stern;
         elsif Value = "up" then
            return Flock.Ships.Top;
         elsif Value = "down" then
            return Flock.Ships.Bottom;
         else
            Fail ("face must be up, down, left, right, forward or back",
                  Properties ("face").Line);
         end if;
      end Face;

      ----------
      -- Fail --
      ----------

      procedure Fail (Message : String; At_Line : Natural) is
         Image : constant String := At_Line'Image;
      begin
         raise Design_Error with
           Source
           & (if At_Line = 0 then ""
              else ":" & Image (Image'First + 1 .. Image'Last))
           & ": " & Message;
      end Fail;

      -----------------
      -- Finish_Part --
      -----------------

      procedure Finish_Part is
      begin
         if In_Part then
            Parts.Append (New_Part);
         elsif In_Cockpit then
            Cockpit := New_Cockpit;
         end if;
         Properties.Clear;
         In_Part := False;
         In_Cockpit := False;
      end Finish_Part;

      -----------
      -- Mount --
      -----------

      function Mount return Flock.Vectors.Vector_3 is
         Item  : constant Property_Type := Properties ("turret");
         Value : constant String := To_String (Item.Value);
      begin
         if Value = "up" then
            return (0.0, 1.0, 0.0);
         elsif Value = "down" then
            return (0.0, -1.0, 0.0);
         elsif Value = "left" then
            return (0.0, 0.0, -1.0);
         elsif Value = "right" then
            return (0.0, 0.0, 1.0);
         elsif Value = "forward" then
            return (1.0, 0.0, 0.0);
         elsif Value = "back" then
            return (-1.0, 0.0, 0.0);
         elsif Value = "all-round" then
            return Flock.Vectors.Zero;
         else
            Fail
              ("turret must be up, down, left, right, forward, back or"
               & " all-round",
               Item.Line);
         end if;
      end Mount;

      -----------------
      -- New_Cockpit --
      -----------------

      function New_Cockpit return Flock.Cockpits.Cockpit_Type is
         use Flock.Cockpits;

         Result : Cockpit_Type;
         Used   : array (Component_Type) of Boolean := [others => False];

         procedure Add
           (Word    : String;
            Place   : Place_Type;
            At_Line : Positive);

         function Frame return Chosen_Frame;

         ---------
         -- Add --
         ---------

         procedure Add
           (Word    : String;
            Place   : Place_Type;
            At_Line : Positive)
         is
         begin
            for Component in Component_Type loop
               if Word = In_File (Component'Image) then
                  if Used (Component) then
                     Fail ("the cockpit already has " & Word, At_Line);
                  elsif Component in Overlay_Type
                    and then Place /= Centre
                  then
                     Fail (Word & " can only be in the centre", At_Line);
                  elsif Component not in Overlay_Type
                    and then Place = Centre
                  then
                     Fail ("only crosshair and markers can be in the centre",
                           At_Line);
                  end if;
                  Used (Component) := True;
                  Result.Layout (Place).Append (Component);
                  return;
               end if;
            end loop;
            Fail ("a cockpit cannot have """ & Word & """, only crosshair,"
                  & " markers, target, scanner, speed, engine, fuel, hull,"
                  & " shields, walls, missiles, pods, damage and"
                  & " warnings", At_Line);
         end Add;

         -----------
         -- Frame --
         -----------

         function Frame return Chosen_Frame is
            Item : constant Property_Type := Properties ("frame");
         begin
            for Each in Chosen_Frame loop
               if Item.Value = In_File (Each'Image) then
                  return Each;
               end if;
            end loop;
            Fail ("frame must be canopy, bridge or none", Item.Line);
         end Frame;

      begin
         if Properties.Contains ("position") then
            Result.Has_Position := True;
            Result.Position := Vector ("position");
         end if;
         if Properties.Contains ("frame") then
            Result.Frame := Frame;
         end if;
         for Place in Place_Type loop
            if Properties.Contains (In_File (Place'Image)) then
               declare
                  Item : constant Property_Type :=
                           Properties (In_File (Place'Image));
                  Rest : Unbounded_String := Item.Value;
               begin
                  while Rest /= "" loop
                     declare
                        Left : constant String := To_String (Rest);
                        Word : constant String := First_Word (Left);
                     begin
                        Add (Word, Place, Item.Line);
                        Rest :=
                          To_Unbounded_String
                            (Trim (Left (Left'First + Word'Length
                                         .. Left'Last)));
                     end;
                  end loop;
               end;
            end if;
         end loop;
         return Result;
      end New_Cockpit;

      ----------------
      -- New_Copies --
      ----------------

      function New_Copies return Flock.Computers.Copy_Count is
         Count : constant Natural :=
                   (if Properties.Contains ("copies")
                    then Whole_Number ("copies") else 1);
      begin
         if Count not in Flock.Computers.Copy_Count then
            Fail ("copies must be from 1 to 8", Properties ("copies").Line);
         end if;
         return Count;
      end New_Copies;

      --------------
      -- New_Part --
      --------------

      function New_Part return Part_Type is
         Half : Flock.Vectors.Vector_3;
      begin
         return Part : Part_Type (Kind) do
            Part.Mass := Positive_Property ("mass");
            Part.Strength := Positive_Property ("strength");
            if Properties.Contains ("position") then
               Part.Position := Vector ("position");
            end if;
            if Properties.Contains ("needs") then
               Part.Needs := Property ("needs");
            end if;
            Half := Flock.Vectors."*" (Vector ("size"), 0.5);
            if Real'Min (Half.X, Real'Min (Half.Y, Half.Z)) <= 0.0 then
               Fail ("size must be above zero each way",
                     Properties ("size").Line);
            end if;
            Part.Extent := Half;

            case Part.Kind is
               when Hull | Cargo | Jump_Drive =>
                  null;
               when Armour           =>
                  Part.Protection := Percentage ("protection");
               when Drive            =>
                  Part.Thrust := Property ("thrust");
               when Thrusters        =>
                  Part.Torque := Property ("torque");
               when Power_Plant      =>
                  Part.Output := Property ("output");
               when Fuel_Tank        =>
                  Part.Capacity := Property ("capacity");
                  Part.Fuel := Part.Capacity;
               when Weapon           =>
                  Part.Laser :=
                    (Reach    => Positive_Property ("reach"),
                     Damage   =>
                       (if Targets = Walls then 0.0
                        else Property ("damage")),
                     Interval => Property ("interval", Shortest_Interval),
                     others   => <>);
                  if Properties.Contains ("turret") then
                     Part.Laser.Turret := True;
                     Part.Laser.Mount := Mount;
                  end if;
                  Part.Laser.Point_Defence := Targets = Missiles;
                  Part.Laser.Breaks_Walls := Targets = Walls;
               when Missile_Rack     =>
                  Part.Missiles := Whole_Number ("missiles");
               when Sensors          =>
                  Part.Sight := Property ("sight");
               when Shield_Generator =>
                  Part.Shield :=
                    Flock.Builds.Shields.Full
                      (Strength      => Positive_Property ("shield"),
                       Recharge_Rate => Property ("recharge"));
               when Hangar           =>
                  Part.Fighters := Whole_Number ("fighters");
                  Part.Carries := Carried;
               when Band_Drive       =>
                  Part.Thrust := Property ("thrust");
                  Part.Bands :=
                    Flock.Builds.Bands.Full
                      (Strength      => Positive_Property ("wall"),
                       Recharge_Rate => Property ("recharge"));
               when Launcher         =>
                  Part.Missiles := Whole_Number ("missiles");
                  Part.Tubes := New_Tubes;
                  Part.Face := Face;
               when Computer         =>
                  Part.Speed := Positive_Property ("speed");
                  Part.Program := New_Program;
                  Part.Copies := New_Copies;
                  declare
                     Least : constant Positive_Real :=
                               Part.Speed / Speed_Per_Power;
                  begin
                     if not Properties.Contains ("needs") then
                        Part.Needs := Least;
                     elsif Part.Needs < Least - 1.0E-6 then
                        Fail ("needs must be at least the speed / 20",
                              Properties ("needs").Line);
                     end if;
                  end;
               when ECM              =>
                  Part.Store := Positive_Property ("energy");
                  Part.Energy := Part.Store;
                  Part.Charging := Property ("recharge");
            end case;
         end return;
      end New_Part;

      -----------------
      -- New_Program --
      -----------------

      function New_Program return Flock.Computers.Program_Type is
         Slash : constant Natural :=
                   Ada.Strings.Fixed.Index
                     (Source, Ada.Strings.Maps.To_Set ("/\"),
                      Going => Ada.Strings.Backward);
         Line  : constant Positive :=
                   (if Properties.Contains ("program")
                    then Properties ("program").Line else Part_Line);
      begin
         if not Properties.Contains ("program") then
            Fail ("computer has no program", Line);
         end if;

         declare
            Path : constant String :=
                     Source (Source'First .. Slash)
                     & To_String (Properties ("program").Value);
         begin
            declare
               Image : constant String := Contents (Path);
            begin
               if Image'Length not in 1 .. Flock.Computers.Program_Size then
                  Fail ("a program must have from 1 to 32768 bytes, and "
                        & Path & " has" & Image'Length'Image, Line);
               end if;
               return Flock.Computers.To_Program (Image);
            end;
         exception
            when Ada.IO_Exceptions.Name_Error
               | Ada.IO_Exceptions.Use_Error =>
               Fail ("cannot read the program " & Path, Line);
         end;
      end New_Program;

      ---------------
      -- New_Tubes --
      ---------------

      function New_Tubes return Positive is
         Count : constant Natural := Whole_Number ("tubes");
      begin
         if Count = 0 then
            Fail ("tubes must be above zero", Properties ("tubes").Line);
         end if;
         return Count;
      end New_Tubes;

      ------------
      -- Number --
      ------------

      function Number
        (Text    : String;
         Key     : String;
         At_Line : Positive)
         return Real
      is
         Value : Real := 0.0;
      begin
         --  Real'Value also takes numbers such as 16#F#
         if Text = ""
           or else (for some C of Text => C not in '0' .. '9' | '.' | '-')
         then
            raise Constraint_Error;
         end if;
         Value := Real'Value (Text);
         if abs Value > Largest then
            Fail (Key & " must be at most 1000000", At_Line);
         end if;
         return Value;
      exception
         when Constraint_Error =>
            Fail (Key & " must be a number, and not """ & Text & """",
                  At_Line);
      end Number;

      ----------------
      -- Percentage --
      ----------------

      function Percentage (Key : String) return Share_Type is
         Item  : constant Property_Type :=
                   (if Properties.Contains (Key) then Properties (Key)
                    else (Null_Unbounded_String, Part_Line));
         Value : constant String := To_String (Item.Value);
         Share : Real;
      begin
         if not Properties.Contains (Key) then
            Fail (File_Name (Kind) & " has no " & Key, Part_Line);
         elsif Value (Value'Last) /= '%' then
            Fail (Key & " must be a percentage, such as 20%", Item.Line);
         end if;
         Share :=
           Number (Trim (Value (Value'First .. Value'Last - 1)), Key,
                   Item.Line) / 100.0;
         if Share not in Share_Type then
            Fail (Key & " must be from 0% to 100%", Item.Line);
         end if;
         return Share;
      end Percentage;

      -----------------------
      -- Positive_Property --
      -----------------------

      function Positive_Property (Key : String) return Positive_Real is
         Value : constant Real := Property (Key);
      begin
         if Value <= 0.0 then
            Fail (Key & " must be above zero", Properties (Key).Line);
         end if;
         return Value;
      end Positive_Property;

      --------------
      -- Property --
      --------------

      function Property
        (Key     : String;
         Minimum : Real := 0.0)
         return Real
      is
         Value : Real;
      begin
         if not Properties.Contains (Key) then
            Fail (File_Name (Kind) & " has no " & Key, Part_Line);
         end if;
         Value :=
           Number (To_String (Properties (Key).Value), Key,
                   Properties (Key).Line);
         if Value < Minimum then
            Fail
              (Key & (if Minimum = 0.0 then " cannot be negative"
                      else " must be at least 0.01"),
               Properties (Key).Line);
         end if;
         return Value;
      end Property;

      ---------------
      -- Read_Line --
      ---------------

      procedure Read_Line (Content : String) is
         Hash  : constant Natural :=
                   Ada.Strings.Fixed.Index (Content, "#");
         Line_Text : constant String :=
                   Trim (if Hash = 0 then Content
                         else Content (Content'First .. Hash - 1));
         Key   : constant String := First_Word (Line_Text);
         Value : constant String :=
                   Trim
                     (Line_Text
                        (Line_Text'First + Key'Length .. Line_Text'Last));

         Section : constant String :=
                     (if In_Cockpit then "cockpit" else File_Name (Kind));
         Allowed : constant String :=
                     (if In_Cockpit then Cockpit_Properties
                      else "mass position size strength needs "
                           & Own_Properties (Kind));
      begin
         if Key = "" then
            return;
         end if;

         for Each in Part_Kind loop
            if Key = File_Name (Each) then
               if Value /= "" then
                  Fail ("put the properties of " & Key
                        & " on the lines below it", Line);
               end if;
               Finish_Part;
               In_Part := True;
               Kind := Each;
               Part_Line := Line;
               return;
            end if;
         end loop;

         if Key = "cockpit" then
            if Value /= "" then
               Fail ("put what the cockpit has on the lines below it", Line);
            elsif Has_Cockpit then
               Fail ("a ship can have only one cockpit", Line);
            end if;
            Finish_Part;
            Has_Cockpit := True;
            In_Cockpit := True;
            return;
         end if;

         if Key in "ship" | "flown-like" | "fights-at" then
            if Value = "" then
               Fail (Key & " needs a value", Line);
            elsif In_Part or else Has_Cockpit or else not Parts.Is_Empty
            then
               Fail (Key & " must come before all parts", Line);
            elsif (if Key = "ship" then Name
                   elsif Key = "fights-at" then Fights_At.Value
                   else Flown_Like) /= ""
            then
               Fail (Key & " is given twice", Line);
            elsif Key = "ship" then
               if (for some C of Value =>
                     C not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | ' '
                     | '-')
               then
                  Fail ("the name of a ship can only have letters, digits,"
                        & " spaces and hyphens", Line);
               end if;
               Name := To_Unbounded_String (Value);
            elsif Key = "fights-at" then
               if Number (Value, Key, Line) <= 0.0 then
                  Fail ("fights-at must be above zero", Line);
               end if;
               Fights_At := (To_Unbounded_String (Value), Line);
            else
               if Value not in "light-fighter" | "scout" | "trader"
                 | "capital-ship"
               then
                  Fail ("flown-like must be light-fighter, scout, trader or"
                        & " capital-ship", Line);
               end if;
               Flown_Like := To_Unbounded_String (Value);
            end if;
         elsif not In_Part and then not In_Cockpit then
            Fail ("""" & Key & """ is not a kind of part", Line);
         elsif not Contains_Word (Allowed, Key) then
            Fail
              ((if Contains_Word
                     ("mass size strength needs " & Cockpit_Properties, Key)
                  or else (for some Each in Part_Kind =>
                             Contains_Word (Own_Properties (Each), Key))
                then Section & " cannot have " & Key
                else """" & Key & """ is not a part or a property of "
                     & Section),
               Line);
         elsif Properties.Contains (Key) then
            Fail (Key & " is given twice", Line);
         elsif Value = "" then
            Fail (Key & " needs a value", Line);
         else
            Properties.Insert (Key, (To_Unbounded_String (Value), Line));
         end if;
      end Read_Line;

      -------------
      -- Targets --
      -------------

      function Targets return Target_Kind is
      begin
         if not Properties.Contains ("targets") then
            return Ships;
         elsif Properties ("targets").Value /= "missiles"
           and then Properties ("targets").Value /= "walls"
         then
            Fail ("targets must be missiles or walls, or left out",
                  Properties ("targets").Line);
         elsif not Properties.Contains ("turret") then
            Fail ("only a turret can have targets",
                  Properties ("targets").Line);
         elsif Properties ("targets").Value = "missiles" then
            return Missiles;
         elsif Properties.Contains ("damage") then
            Fail ("a weapon against walls has no damage",
                  Properties ("damage").Line);
         end if;
         return Walls;
      end Targets;

      ------------
      -- Vector --
      ------------

      function Vector (Key : String) return Flock.Vectors.Vector_3 is
         Values : array (1 .. 3) of Real;
         Rest   : Unbounded_String;
      begin
         if not Properties.Contains (Key) then
            Fail (File_Name (Kind) & " has no " & Key, Part_Line);
         end if;
         Rest := Properties (Key).Value;
         for Value of Values loop
            declare
               Left : constant String := Trim (To_String (Rest));
               Word : constant String := First_Word (Left);
            begin
               if Word = "" then
                  Fail (Key & " needs three numbers", Properties (Key).Line);
               end if;
               Value := Number (Word, Key, Properties (Key).Line);
               Rest :=
                 To_Unbounded_String
                   (Left (Left'First + Word'Length .. Left'Last));
            end;
         end loop;
         if Trim (To_String (Rest)) /= "" then
            Fail (Key & " needs three numbers", Properties (Key).Line);
         end if;
         return (Values (1), Values (2), Values (3));
      end Vector;

      ------------------
      -- Whole_Number --
      ------------------

      function Whole_Number (Key : String) return Natural is
         Value : constant Real := Property (Key);
      begin
         if Value /= Real'Floor (Value) then
            Fail (Key & " must be a whole number", Properties (Key).Line);
         end if;
         return Natural (Value);
      end Whole_Number;

      First : Positive :=
                (if Ada.Strings.Fixed.Head (Text, 3) = Byte_Order_Mark
                 then Text'First + 3 else Text'First);
   begin
      for I in Text'Range loop
         if Text (I) = Ada.Characters.Latin_1.LF then
            Line := @ + 1;
            Read_Line (Text (First .. I - 1));
            First := I + 1;
         end if;
      end loop;
      Line := @ + 1;
      Read_Line (Text (First .. Text'Last));
      Finish_Part;

      declare
         Build : Modular_Build;

         function Fitted (Kind : Part_Kind) return Natural
         is ([for Part of Parts when Part.Kind = Kind => 1]'Reduce ("+", 0));

      begin
         Build.Kind :=
           (if Flown_Like = "light-fighter"
            then Flock.Ships.Kind_Light_Fighter
            elsif Flown_Like = "trader" then Flock.Ships.Kind_Trader
            elsif Flown_Like = "capital-ship"
            then Flock.Ships.Kind_Capital_Ship
            else Flock.Ships.Kind_Scout);
         Build.Name := Name;
         Build.Parts := Parts;
         Build.Cockpit := Cockpit;
         if Fights_At.Value /= "" then
            Build.Fights_At :=
              Number (To_String (Fights_At.Value), "fights-at",
                      Fights_At.Line);
         end if;
         if Name = "" then
            Fail ("the design has no name: start it with a line such as"
                  & " ""ship Patrol boat""", 0);
         elsif Fitted (Hull) = 0 then
            Fail ("a ship needs a hull", 0);
         elsif Fights_At.Value /= "" and then Fitted (Band_Drive) = 0 then
            Fail ("fights-at is only for a ship with a band-drive",
                  Fights_At.Line);
         elsif Modular.Name (Build) = "missile"
           or else (for some Kind in Flock.Builds.Elite.Elite_Kind =>
                      Flock.Builds.Elite.Ship (Kind).Name
                      = Modular.Name (Build))
         then
            Fail ("there already is a " & To_String (Name)
                  & ", so choose another name", 0);
         elsif Fitted (Weapon) > Flock.Ships.Max_Weapons then
            Fail ("a ship can have at most 32 weapons", 0);
         elsif Fitted (Computer) > Flock.Computers.Max_Computers then
            Fail ("a ship can have at most 8 computers", 0);
         elsif Fitted (ECM) > 1 then
            Fail ("a ship can have only one ecm", 0);
         elsif Fitted (Shield_Generator) > 1 then
            Fail ("a ship can have only one shield generator", 0);
         elsif (for some Part of Parts =>
                  Part.Kind = Hangar
                  and then (for some Other of Parts =>
                              Other.Kind = Hangar
                              and then Other.Carries /= Part.Carries))
         then
            Fail ("all hangars of a ship must carry the same fighters", 0);
         end if;
         return Build;
      end;
   end Parse;

   ----------
   -- Read --
   ----------

   function Read (Path : String) return Modular_Build is
   begin
      return Parse (Contents (Path), Source => Path);
   exception
      when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
         raise Design_Error with "cannot read the design " & Path;
   end Read;

end Flock.Builds.Modular.Files;
