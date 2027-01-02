with Flock.Boids;
with Flock.Ships;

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
      Side  : access function (Team : Flock.Team_Id) return Natural := null;
      Place : Place_Type := Among_Rocks;
      Home  : Natural := 0)
      return Battle_Type
   is
      function Team_Ship
        (Team          : Flock.Team_Id;
         Unused_Member : Positive)
         return Flock.Builds.Build_Interface'Class
      is (Ship (Team));
   begin
      return Create (Sizes, Team_Ship'Access, Seed, Side, Place, Home);
   end Create;

   ------------
   -- Create --
   ------------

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
   is
      function Newtonian
        (Unused_Team : Flock.Team_Id)
         return Flock.Boids.Flight_Model
      is (Flock.Boids.Newtonian);

      function Side_Of (Team : Flock.Team_Id) return Natural
      is (if Side = null then 0 else Side (Team));

      function Behaviours
        (Kind : Flock.Ships.Ship_Kind)
         return Flock.Behaviours.Behaviour_List
      is (Flock.Scenarios.Fighter_Behaviours
            (Flock.Scenarios.Ship_Character (Kind),
             Planet => Place = Around_Planet));

      function Groups return Flock.Scenarios.Team_Groups;
      --  Zero for the teams of Home. The other sides are numbered from one.

      ------------
      -- Groups --
      ------------

      function Groups return Flock.Scenarios.Team_Groups is
         Last : Natural := 0;
      begin
         return Result : Flock.Scenarios.Team_Groups (Sizes'Range) :=
           [others => 0]
         do
            for Team in Result'Range loop
               if Home = 0 or else Side_Of (Team) /= Home then
                  for Other in 1 .. Team - 1 loop
                     if Side_Of (Team) /= 0
                       and then Side_Of (Other) = Side_Of (Team)
                     then
                        Result (Team) := Result (Other);
                     end if;
                  end loop;
                  if Result (Team) = 0 then
                     Last := Last + 1;
                     Result (Team) := Last;
                  end if;
               end if;
            end loop;
         end return;
      end Groups;

   begin
      return Battle : Battle_Type :=
        (World =>
           (case Place is
               when Among_Rocks   => Flock.Scenarios.Battle (Sizes, Seed),
               when Around_Planet =>
                 Flock.Scenarios.Siege (Sizes, Groups, Seed)),
         Teams => <>)
      do
         for Team in Sizes'Range loop
            Battle.World.Set_Fighters
              (Team,
               (Share           => 1.3,
                Missiles        => Flock.Worlds.Fire_Early,
                ECM             => True,
                Shows_Best_Side => True,
                Side            => Side_Of (Team),
                Hidden_By_Obstacles => Place = Around_Planet,
                others          => <>));
         end loop;
         Flock.Scenarios.Set_All_Ships (Battle.World, Newtonian'Access, Ship);
         for Boid of Battle.World.Boids loop
            if not Battle.Teams.Has_Team (Boid.Team) then
               Battle.Teams.Set_Team (Boid.Team, Behaviours (Boid.Ship.Kind));
               --  Also for the fighters that its ships launch
            end if;
            Battle.Teams.Set_Kind
              (Boid.Team, Boid.Ship.Kind, Behaviours (Boid.Ship.Kind));
         end loop;
      end return;
   end Create;

end Shipyard.Battles;
