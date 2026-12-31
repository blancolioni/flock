with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;

with Flock.Computers;
with Flock.Ships;
with Flock.Vectors;

with Shipyard.Components;
with Shipyard.Programs;

package body Shipyard.Files is

   use type Flock.Real;

   use Ada.Strings.Unbounded;
   use Shipyard.Components;

   Blanks : constant Ada.Strings.Maps.Character_Set :=
              Ada.Strings.Maps.To_Set
                (' ' & Ada.Characters.Latin_1.HT & Ada.Characters.Latin_1.CR);

   Byte_Order_Mark : constant String :=
                       Character'Val (16#EF#) & Character'Val (16#BB#)
                       & Character'Val (16#BF#);
   --  Some editors on Windows put this in front of the text

   Largest : constant := 1.0E6;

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
   --  How a design writes the name of a value, such as fuel-tank

   function Allowed (Kind : Component_Kind) return String
   is (case Kind is
          when Hull           => "mass shape",
          when Armour         => "mass",
          when Computer       => "mass program copies position size",
          when Drive | Thrusters | Power_Plant | Fuel_Tank
             | Shield_Generator | Cargo | Jump_Drive =>
            "mass position size",
          when Bridge | Sensors => "model position size",
          when Weapon         => "model mount position size",
          when Missile_Rack   => "missiles position size",
          when ECM            => "position size");
   --  The properties of this kind of component

   function Contains_Word (List, Word : String) return Boolean
   is (Ada.Strings.Fixed.Index (" " & List & " ", " " & Word & " ") > 0);

   function First_Word (Text : String) return String;

   function After_First_Word (Text : String) return String
   is (Trim (Text (Text'First + First_Word (Text)'Length .. Text'Last)));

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
      return Shipyard.Designs.Ship_Design
   is
      Design     : Shipyard.Designs.Ship_Design;
      Has_Name   : Boolean := False;
      Line       : Natural := 0;
      --  The line that is being read

      In_Component : Boolean := False;
      Kind         : Component_Kind := Hull;
      Start        : Positive := 1;
      Properties   : Property_Maps.Map;
      --  Of the component that is being read, and where it starts

      procedure Fail (Message : String; At_Line : Natural)
      with No_Return;

      procedure Read_Line (Content : String);

      procedure Finish_Component;
      --  Add the component that has been read, if there is one

      procedure Start_Component (Word : String);

      function Required (Key : String) return Property_Type;

      function Number (Text, Key : String; At_Line : Positive) return Real;

      function Mass return Component_Mass;

      function Whole_Number (Key : String; Maximum : Positive) return Positive;

      function Vector
        (Key  : String;
         Auto : Boolean := False)
         return Flock.Vectors.Vector_3;
      --  Three numbers. If Auto is True, one of them has to be the word
      --  auto, which gives zero, and the others have to be positive.

      function Mount return Flock.Ships.Ship_Face;

      function Program return Flock.Computers.Program_Type;
      --  From the file that a computer names

      function New_Component return Component_Type;
      --  From Properties

      generic
         type Choice_Type is (<>);
         Key : String;
      function Choice return Choice_Type;
      --  One of the values of a type

      ------------
      -- Choice --
      ------------

      function Choice return Choice_Type is
         Item : constant Property_Type := Required (Key);
         List : Unbounded_String;
      begin
         for Each in Choice_Type loop
            if Item.Value = In_File (Each'Image) then
               return Each;
            end if;
            Append (List, (if List = "" then "" else ", ")
                    & In_File (Each'Image));
         end loop;
         Fail (Key & " must be one of " & To_String (List), Item.Line);
      end Choice;

      function Bridge_Model is new Choice (Bridge_Size, "model");
      function Sensor_Model is new Choice (Sensor_Grade, "model");
      function Laser_Model is new Choice (Weapon_Model, "model");
      function Chosen_Shape is new Choice (Hull_Shape, "shape");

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

      ----------------------
      -- Finish_Component --
      ----------------------

      procedure Finish_Component is
      begin
         if not In_Component then
            return;
         end if;

         declare
            Component : constant Component_Type := New_Component;
            Inside    : constant Boolean :=
                          Shipyard.Designs.Is_Inside (Component);
         begin
            if Kind /= Hull and then Design.Hull_Count = 0 then
               Fail ("the first component must be a hull", Start);
            elsif Properties.Contains ("size") and then not Inside then
               Fail ("a turret has no size of its own",
                     Properties ("size").Line);
            end if;
            Design.Add
              (Component,
               Position =>
                 (if Kind in Hull | Armour then Flock.Vectors.Zero
                  else Vector ("position")),
               Size     =>
                 (if Properties.Contains ("size")
                  then Vector ("size", Auto => True)
                  else Shipyard.Designs.Cube));
         end;
         Properties.Clear;
         In_Component := False;
      end Finish_Component;

      ----------
      -- Mass --
      ----------

      function Mass return Component_Mass is
         Item  : constant Property_Type := Required ("mass");
         Value : constant Real :=
                   Number (To_String (Item.Value), "mass", Item.Line);
      begin
         if Value not in Component_Mass then
            Fail ("mass must be from 0.001 to 1000000", Item.Line);
         end if;
         return Value;
      end Mass;

      -----------
      -- Mount --
      -----------

      function Mount return Flock.Ships.Ship_Face is
         Item  : constant Property_Type := Required ("mount");
         Value : constant String := To_String (Item.Value);
      begin
         if Value = "up" then
            return Flock.Ships.Top;
         elsif Value = "down" then
            return Flock.Ships.Bottom;
         elsif Value = "left" then
            return Flock.Ships.Left_Side;
         elsif Value = "right" then
            return Flock.Ships.Right_Side;
         elsif Value = "forward" then
            return Flock.Ships.Bow;
         elsif Value = "back" then
            return Flock.Ships.Stern;
         else
            Fail ("mount must be up, down, left, right, forward or back",
                  Item.Line);
         end if;
      end Mount;

      -------------------
      -- New_Component --
      -------------------

      function New_Component return Component_Type is
      begin
         case Kind is
            when Hull             =>
               return Hull (Mass, (if Properties.Contains ("shape")
                                   then Chosen_Shape else Long));
            when Armour           =>
               return Armour (Mass);
            when Drive            =>
               return Drive (Mass);
            when Thrusters        =>
               return Thrusters (Mass);
            when Power_Plant      =>
               return Power_Plant (Mass);
            when Fuel_Tank        =>
               return Fuel_Tank (Mass);
            when Shield_Generator =>
               return Shield_Generator (Mass);
            when Computer         =>
               return Computer
                 (Mass, Program,
                  (if Properties.Contains ("copies")
                   then Whole_Number ("copies", Flock.Computers.Max_Copies)
                   else 1));
            when Cargo            =>
               return Cargo (Mass);
            when Jump_Drive       =>
               return Jump_Drive (Mass);
            when Bridge           =>
               return Bridge (Bridge_Model);
            when Sensors          =>
               return Sensors (Sensor_Model);
            when Weapon           =>
               declare
                  Model : constant Weapon_Model := Laser_Model;
               begin
                  if Is_Turret (Weapon (Model)) then
                     return Weapon (Model, Mount);
                  elsif Properties.Contains ("mount") then
                     Fail ("a " & In_File (Model'Image)
                           & " always points forward, and has no mount",
                           Properties ("mount").Line);
                  end if;
                  return Weapon (Model);
               end;
            when Missile_Rack     =>
               return Missile_Rack (Whole_Number ("missiles", 1_000));
            when ECM              =>
               return ECM;
         end case;
      end New_Component;

      ------------
      -- Number --
      ------------

      function Number (Text, Key : String; At_Line : Positive) return Real is
         Digit : constant Ada.Strings.Maps.Character_Set :=
                   Ada.Strings.Maps.To_Set ("0123456789");
         First : constant Positive :=
                   Text'First
                   + (if Text /= "" and then Text (Text'First) in '-' | '+'
                      then 1 else 0);
         Point : Natural := 0;
      begin
         if First > Text'Last then
            Fail (Key & " needs a number", At_Line);
         end if;
         for I in First .. Text'Last loop
            if Text (I) = '.' and then Point = 0
              and then I in First + 1 .. Text'Last - 1
            then
               Point := I;
            elsif not Ada.Strings.Maps.Is_In (Text (I), Digit) then
               Fail (Key & " needs a number such as 2.5, not """ & Text
                     & """", At_Line);
            end if;
         end loop;
         if Text'Length > 30 then
            Fail (Key & " has too many digits", At_Line);
         end if;
         return Value : constant Real := Real'Value (Text) do
            if abs Value > Largest then
               Fail (Key & " is too large", At_Line);
            end if;
         end return;
      end Number;

      -------------
      -- Program --
      -------------

      function Program return Flock.Computers.Program_Type is
         Item  : constant Property_Type := Required ("program");
         Name  : constant String := To_String (Item.Value);
         Slash : constant Natural :=
                   Ada.Strings.Fixed.Index
                     (Source, Ada.Strings.Maps.To_Set ("/\"),
                      Going => Ada.Strings.Backward);
         Path  : constant String :=
                   Shipyard.Programs.Find
                     (Name,
                      Directory =>
                        (if Slash = 0 then ""
                         else Source (Source'First .. Slash)));
      begin
         declare
            Image : constant String := Contents (Path);
         begin
            if Image'Length not in 1 .. Flock.Computers.Program_Size then
               Fail ("a program must have from 1 to 32768 bytes, and "
                     & Path & " has" & Image'Length'Image, Item.Line);
            end if;
            return Flock.Computers.To_Program (Image);
         end;
      exception
         when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
            Fail ("cannot read the program " & Path, Item.Line);
      end Program;

      ---------------
      -- Read_Line --
      ---------------

      procedure Read_Line (Content : String) is
         Comment : constant Natural :=
                     Ada.Strings.Fixed.Index (Content, "#");
         Text    : constant String :=
                     Trim (if Comment = 0 then Content
                           else Content (Content'First .. Comment - 1));
         Word    : constant String := First_Word (Text);
         Rest    : constant String := After_First_Word (Text);
      begin
         if Text = "" then
            return;
         elsif Word = "ship" then
            if Has_Name then
               Fail ("the ship already has a name", Line);
            elsif not Shipyard.Designs.Is_Name (Rest) then
               Fail ("a ship needs a name of letters, digits, spaces and"
                     & " hyphens", Line);
            end if;
            Design := Shipyard.Designs.Create (Rest);
            Has_Name := True;
         elsif not Has_Name then
            Fail ("a design starts with a line such as: ship Patrol boat",
                  Line);
         elsif Rest = "" then
            Finish_Component;
            Start_Component (Word);
         elsif not In_Component then
            Fail (Word & " must come after the component that it is about",
                  Line);
         elsif not Contains_Word (Allowed (Kind), Word) then
            Fail (In_File (Kind'Image) & " has no " & Word, Line);
         elsif Properties.Contains (Word) then
            Fail (In_File (Kind'Image) & " already has a " & Word, Line);
         else
            Properties.Insert (Word, (To_Unbounded_String (Rest), Line));
         end if;
      end Read_Line;

      --------------
      -- Required --
      --------------

      function Required (Key : String) return Property_Type is
      begin
         if not Properties.Contains (Key) then
            Fail (In_File (Kind'Image) & " has no " & Key, Start);
         end if;
         return Properties (Key);
      end Required;

      ---------------------
      -- Start_Component --
      ---------------------

      procedure Start_Component (Word : String) is
      begin
         for Each in Component_Kind loop
            if Word = In_File (Each'Image) then
               Kind := Each;
               Start := Line;
               In_Component := True;
               return;
            end if;
         end loop;
         Fail ("there is no component """ & Word & """, and a property needs"
               & " a value", Line);
      end Start_Component;

      ------------
      -- Vector --
      ------------

      function Vector
        (Key  : String;
         Auto : Boolean := False)
         return Flock.Vectors.Vector_3
      is
         Item   : constant Property_Type := Required (Key);
         Rest   : Unbounded_String := Item.Value;
         Values : array (1 .. 3) of Real := [others => 0.0];
         Autos  : Natural := 0;

         procedure Wrong with No_Return;

         -----------
         -- Wrong --
         -----------

         procedure Wrong is
         begin
            Fail
              ((if Auto
                then "size needs a length, height and width, of which one is"
                     & " auto, such as: size auto 4 6"
                else Key & " needs three numbers: forward, up and right"),
               Item.Line);
         end Wrong;

      begin
         for Value of Values loop
            declare
               Word : constant String := First_Word (To_String (Rest));
            begin
               if Word = "" then
                  Wrong;
               elsif Auto and then Word = "auto" then
                  Autos := @ + 1;
               else
                  Value := Number (Word, Key, Item.Line);
                  if Auto and then Value < 0.01 then
                     Fail ("size must be at least 0.01", Item.Line);
                  end if;
               end if;
            end;
            Rest := To_Unbounded_String (After_First_Word (To_String (Rest)));
         end loop;
         if Rest /= "" or else (Auto and then Autos /= 1) then
            Wrong;
         end if;
         return (Values (1), Values (2), Values (3));
      end Vector;

      ------------------
      -- Whole_Number --
      ------------------

      function Whole_Number (Key : String; Maximum : Positive) return Positive
      is
         Item  : constant Property_Type := Required (Key);
         Value : constant Real :=
                   Number (To_String (Item.Value), Key, Item.Line);
      begin
         if Value /= Real'Floor (Value)
           or else Value not in 1.0 .. Real (Maximum)
         then
            Fail (Key & " must be a whole number from 1 to" & Maximum'Image,
                  Item.Line);
         end if;
         return Positive (Value);
      end Whole_Number;

      First : Positive := Text'First;
   begin
      if Text'Length >= Byte_Order_Mark'Length
        and then Text (First .. First + Byte_Order_Mark'Length - 1)
                 = Byte_Order_Mark
      then
         First := @ + Byte_Order_Mark'Length;
      end if;

      while First <= Text'Last loop
         declare
            Next : constant Natural :=
                     Ada.Strings.Fixed.Index
                       (Text (First .. Text'Last),
                        [1 => Ada.Characters.Latin_1.LF]);
            Last : constant Natural :=
                     (if Next = 0 then Text'Last else Next - 1);
         begin
            Line := @ + 1;
            Read_Line (Text (First .. Last));
            First := Last + 2;
         end;
      end loop;
      Finish_Component;
      if not Has_Name then
         Fail ("there is no design in it", 0);
      end if;
      return Design;
   end Parse;

   ----------
   -- Read --
   ----------

   function Read (Path : String) return Shipyard.Designs.Ship_Design is
   begin
      return Parse (Contents (Path), Path);
   exception
      when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
         raise Design_Error with "cannot read " & Path;
   end Read;

end Shipyard.Files;
