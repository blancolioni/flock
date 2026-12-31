with Flock.Boids;

package body Shipyard.Battles is

   ------------
   -- Create --
   ------------

   function Create
     (Sizes : Flock.Scenarios.Team_Sizes;
      Ship  : not null access
        function (Team : Flock.Team_Id)
           return Flock.Builds.Build_Interface'Class;
      Seed  : Integer;
      Side  : access function (Team : Flock.Team_Id) return Natural := null)
      return Battle_Type
   is
      function Newtonian
        (Unused_Team : Flock.Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

   begin
      return Battle : Battle_Type :=
        (World => Flock.Scenarios.Battle (Sizes, Seed), Teams => <>)
      do
         for Team in Sizes'Range loop
            Battle.World.Set_Fighters
              (Team,
               (Share           => 1.3,
                Missiles        => Flock.Worlds.Fire_Early,
                ECM             => True,
                Shows_Best_Side => True,
                Side            => (if Side = null then 0 else Side (Team)),
                others          => <>));
            Battle.Teams.Set_Team
              (Team,
               Flock.Scenarios.Fighter_Behaviours
                 (Flock.Scenarios.Ship_Character
                    (Ship (Team).Performance.Kind)));
         end loop;
         Flock.Scenarios.Set_All_Ships (Battle.World, Newtonian'Access, Ship);
      end return;
   end Create;

end Shipyard.Battles;
