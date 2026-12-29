with Flock.Behaviours;
with Flock.Output;
with Flock.Worlds;

package Flock.Simulation is

   procedure Step
     (World      : in out Flock.Worlds.World_Type'Class;
      Behaviours : Flock.Behaviours.Behaviour_List;
      Time_Step  : Positive_Real);
   --  Every boid chooses its force from the same state of the world, before
   --  any boid moves.

   procedure Step
     (World      : in out Flock.Worlds.World_Type'Class;
      Behaviours : Flock.Behaviours.Team_Behaviours;
      Time_Step  : Positive_Real);
   --  The same, where each team has its own behaviours

   procedure Run
     (World       : in out Flock.Worlds.World_Type'Class;
      Behaviours  : Flock.Behaviours.Team_Behaviours;
      Writer      : in out Flock.Output.Writer_Interface'Class;
      Time_Step   : Positive_Real;
      Step_Count  : Natural;
      Frame_Every : Positive := 1);
   --  Run Step_Count steps, writing the initial state, every
   --  Frame_Every'th step, and the final state. A battle ends sooner:
   --  Steps_After_Battle after there is nothing left to fight for.

   Steps_After_Battle : constant := 50;

end Flock.Simulation;
