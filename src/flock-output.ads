with Flock.Worlds;

package Flock.Output is

   type Writer_Interface is limited interface;

   procedure Start_Run
     (Writer    : in out Writer_Interface;
      World     : Flock.Worlds.World_Type'Class;
      Time_Step : Positive_Real)
      is abstract;

   procedure Write_Frame
     (Writer : in out Writer_Interface;
      World  : Flock.Worlds.World_Type'Class)
      is abstract;

   procedure Finish_Run
     (Writer : in out Writer_Interface)
      is abstract;

end Flock.Output;
