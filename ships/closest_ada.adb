--  Attack the closest enemy, as a pilot does without orders.
--
--  Build this with ships/build.sh, which needs minerva. It does the same as
--  closest.s, but takes about four times as long. Distances are squared,
--  because we have no square root.

procedure Closest_Ada is

   type Contact is
      record
         Number               : Integer;
         Flags                : Word;
         Gap                  : Float;
         Forward, Up, Right   : Float;
      end record;

   Count  : Integer with Address => 8#100004#;
   Target : Integer with Address => 8#160000#;

   Here   : Integer := 8#102000#;
   Left   : Integer := Count;
   Best   : Integer := 0;
   Least  : Float   := 0.0;
   Far    : Float;
   Enemy, Large, Present : Word;

begin
   while Left > 0 loop
      declare
         C : Contact with Address => Here;
      begin
         Enemy := C.Flags and 1;
         if Enemy /= 0 then
            Large := C.Flags and 2;
            if Large /= 0 then
               --  From hull to hull
               Far := C.Gap * C.Gap;
            else
               --  From centre to centre
               Far := C.Forward * C.Forward + C.Up * C.Up
                 + C.Right * C.Right;
            end if;

            Present := C.Flags and 4;
            if Present /= 0 then
               --  Do not change targets all the time: 0.7 squared
               Far := Far * 0.49;
            end if;

            if Best = 0 or Far < Least then
               Least := Far;
               Best  := C.Number;
            end if;
         end if;
      end;
      Here := Here + 32;
      Left := Left - 1;
   end loop;
   Target := Best;
end Closest_Ada;
