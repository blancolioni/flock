with Ada.Numerics.Generic_Elementary_Functions;

package body Flock.Behaviours is

   use type Flock.Vectors.Vector_3;

   package Real_Functions is
     new Ada.Numerics.Generic_Elementary_Functions (Real);

   package Priority_Maps is
     new Ada.Containers.Ordered_Maps (Positive, Flock.Vectors.Vector_3);

   function Add_Within
     (First   : Flock.Vectors.Vector_3;
      Extra   : Flock.Vectors.Vector_3;
      Maximum : Non_Negative_Real)
      return Flock.Vectors.Vector_3;
   --  First, and as much of Extra as fits within Maximum. The part of Extra
   --  that opposes First is left out.

   ----------------
   -- Add_Within --
   ----------------

   function Add_Within
     (First   : Flock.Vectors.Vector_3;
      Extra   : Flock.Vectors.Vector_3;
      Maximum : Non_Negative_Real)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;
      Start  : constant Vector_3 := Clamp (First, Maximum);
      Along  : constant Real := Dot (Extra, Normalise (Start));
      Useful : constant Vector_3 :=
                 (if Along < 0.0 then Extra - Normalise (Start) * Along
                  else Extra);
      --  Without this, a flock can pull a boid back into the obstacle that
      --  it is trying to avoid, however much thrust the boid has.

      A      : constant Real := Dot (Useful, Useful);
      B      : constant Real := Dot (Start, Useful);
      C      : constant Real :=
                 Real'Max (0.0, Maximum ** 2 - Dot (Start, Start));
   begin
      --  Start can be a rounding error longer than Maximum, even if there is
      --  nothing to add
      if A = 0.0 or else Norm (Start + Useful) <= Maximum then
         return Start + Useful;
      else
         --  Find the share of Useful that makes the norm exactly Maximum
         return Start
           + Useful * ((Real_Functions.Sqrt (B ** 2 + A * C) - B) / A);
      end if;
   end Add_Within;

   ------------
   -- Append --
   ------------

   procedure Append
     (List      : in out Behaviour_List;
      Behaviour : Behaviour_Interface'Class;
      Weight    : Real;
      Priority  : Positive := Positive'Last;
      Tactical  : Boolean  := False;
      Coasts    : Boolean  := False)
   is
   begin
      List.Items.Append
        (Weighted_Behaviour'
           (Behaviour => Behaviour_Holders.To_Holder (Behaviour),
            Weight    => Weight,
            Priority  => Priority,
            Tactical  => Tactical,
            Coasts    => Coasts));
   end Append;

   -----------------
   -- Set_Carried --
   -----------------

   procedure Set_Carried
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class)
   is
   begin
      Teams.Carried.Include (Team, Behaviour_List (List));
   end Set_Carried;

   ----------------
   -- Set_Drones --
   ----------------

   procedure Set_Drones
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class)
   is
   begin
      Teams.Drones.Include (Team, Behaviour_List (List));
   end Set_Drones;

   --------------
   -- Set_Kind --
   --------------

   procedure Set_Kind
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      Kind  : Flock.Ships.Ship_Kind;
      List  : Behaviour_List'Class)
   is
   begin
      Teams.Kinds.Include ((Team, Kind), Behaviour_List (List));
   end Set_Kind;

   --------------
   -- Set_Team --
   --------------

   procedure Set_Team
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class)
   is
   begin
      Teams.Lists.Include (Team, Behaviour_List (List));
   end Set_Team;

   -----------------
   -- Total_Force --
   -----------------

   function Total_Force
     (List    : Behaviour_List;
      Boid    : Flock.Boids.Boid_Type;
      Gravity : Flock.Vectors.Vector_3;
      World   : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;
      Steers : constant Boolean := World.Is_Steered (Boid);
      Sums   : Priority_Maps.Map;
      Result : Vector_3 := Zero;
   begin
      for Item of List.Items
        when not (Steers and then Item.Tactical)
          and then (Item.Coasts or else not Boid.Coasting)
      loop
         declare
            Force : constant Vector_3 :=
                      Item.Weight
                        * Item.Behaviour.Constant_Reference.Force
                            (Boid, Gravity, World);
         begin
            if Sums.Contains (Item.Priority) then
               Sums (Item.Priority) := Sums.Element (Item.Priority) + Force;
            else
               Sums.Insert (Item.Priority, Force);
            end if;
         end;
      end loop;

      for Position in Sums.Iterate loop
         Result :=
           (if Result = Zero then Sums (Position)
            else Add_Within (Result, Sums (Position), Boid.Max_Thrust));
      end loop;
      return Result;
   end Total_Force;

   -----------------
   -- Total_Force --
   -----------------

   function Total_Force
     (Teams   : Team_Behaviours;
      Boid    : Flock.Boids.Boid_Type;
      Gravity : Flock.Vectors.Vector_3;
      World   : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is (if Boid.Flight in Flock.Boids.Ship_Flight
         and then Flock.Ships.Is_Drone (Boid.Ship)
         and then Teams.Drones.Contains (Boid.Team)
       then Teams.Drones.Constant_Reference (Boid.Team)
              .Total_Force (Boid, Gravity, World)
       elsif Boid.Home > 0 and then Teams.Carried.Contains (Boid.Team)
       then Teams.Carried.Constant_Reference (Boid.Team)
              .Total_Force (Boid, Gravity, World)
       elsif Boid.Flight in Flock.Boids.Ship_Flight
         and then Boid.Home = 0
         and then Teams.Kinds.Contains ((Boid.Team, Boid.Ship.Kind))
       then Teams.Kinds.Constant_Reference ((Boid.Team, Boid.Ship.Kind))
              .Total_Force (Boid, Gravity, World)
       elsif Teams.Lists.Contains (Boid.Team)
       then Teams.Lists.Constant_Reference (Boid.Team)
              .Total_Force (Boid, Gravity, World)
       else Flock.Vectors.Zero);

end Flock.Behaviours;
