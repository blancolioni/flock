with Flock.Behaviours;
with Flock.Builds;
with Flock.Scenarios;
with Flock.Worlds;

package Shipyard.Battles is

   --  Sets up a battle in empty space with a few rocks, as flock-driver does,
   --  or around a big planet

   use type Flock.Team_Id;

   type Battle_Type is
      record
         World : Flock.Worlds.World_Type;
         Teams : Flock.Behaviours.Team_Behaviours;
      end record;

   type Place_Type is (Among_Rocks, Around_Planet);

   function Create
     (Sizes : Flock.Scenarios.Team_Sizes;
      Ship  : not null access
        function (Team : Flock.Team_Id)
           return Flock.Builds.Build_Interface'Class;
      Seed  : Integer;
      Side  : access function (Team : Flock.Team_Id) return Natural := null;
      Place : Place_Type := Among_Rocks;
      Home  : Natural := 0)
      return Battle_Type
   with Pre => Sizes'First = 1 and then Sizes'Last >= 2
     and then (for all Size of Sizes => Size > 0);
   --  Every team flies the ship that Ship gives it, with Newtonian flight,
   --  which is the one where mass matters most. Give World and Teams to
   --  Flock.Simulation. Teams on the same Side do not fight each other. Zero,
   --  or no function, is a side of its own for each team. Around a planet,
   --  the teams on side Home start in orbit, and other sides arrive there.

   function Create
     (Sizes : Flock.Scenarios.Team_Sizes;
      Ship  : not null access
        function (Team   : Flock.Team_Id;
                  Member : Positive)
                  return Flock.Builds.Build_Interface'Class;
      Seed  : Integer;
      Side  : access function (Team : Flock.Team_Id) return Natural := null;
      Place : Place_Type := Among_Rocks;
      Home  : Natural := 0)
      return Battle_Type
   with Pre => Sizes'First = 1 and then Sizes'Last >= 2
     and then (for all Size of Sizes => Size > 0);
   --  The same, with a ship for each member of a team, from 1 to its size.
   --  Flock numbers them in that order, team by team. Ships of different
   --  designs choose their targets together, but each design flies in a
   --  formation of its own.

   Time_Step : constant := 0.1;

end Shipyard.Battles;
