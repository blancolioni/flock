private package Flock.Worlds.Launching is

   --  Ships that leave other ships: the thargons of a Thargoid, and the
   --  fighters of a carrier, which can also come back

   procedure Launch_Drones
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Let ships that have a target launch their next thargon, if it is time.
   --  This also counts down the time until the next launch for all ships.

   procedure Launch_Fighters (World : in out World_Type'Class);
   --  Let carriers that have a target launch their next fighter. The more
   --  hangars, the faster that goes. Sooner is not better: fighters that
   --  meet the enemy one by one, far from the turrets of their carrier, do
   --  not last. Call this after Launch_Drones.

   procedure Recall
     (World     : in out World_Type'Class;
      Time_Step : Positive_Real);
   --  Send fighters back to their carrier if they are damaged, have little
   --  fuel, have fired all their missiles, or have had nothing to do for a
   --  while.
   --  If their carrier is gone or cannot take them, they go to another one
   --  of their team that has room.

   procedure Land (World : in out World_Type'Class);
   --  Take fighters aboard that are on their way back and close enough to
   --  their carrier. They leave the world until they are launched again.

end Flock.Worlds.Launching;
