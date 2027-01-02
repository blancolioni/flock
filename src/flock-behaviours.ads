with Flock.Boids;
with Flock.Ships;
with Flock.Vectors;
with Flock.Worlds;

private with Ada.Containers.Indefinite_Holders;
private with Ada.Containers.Ordered_Maps;
private with Ada.Containers.Vectors;

package Flock.Behaviours is

   use type Flock.Ships.Ship_Kind;

   type Behaviour_Interface is interface;

   function Force
     (Behaviour : Behaviour_Interface;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
      is abstract;
   --  The force, in newtons, that Behaviour wants to apply to Boid.
   --  Gravity is the gravitational acceleration at the boid's position.

   type Pace_Type is
      record
         Share : Positive_Real;
         --  For a ship: the share of its top speed
         Free  : Positive_Real;
         --  For a boid without a ship: the speed itself
      end record;
   --  How fast to go, for a behaviour that suits any ship

   function Speed
     (Boid : Flock.Boids.Boid_Type;
      Pace : Pace_Type)
      return Non_Negative_Real
   is (if Boid.Flight in Flock.Boids.Ship_Flight
       then Pace.Share * Flock.Boids.Top_Speed (Boid) else Pace.Free);

   function Acceleration
     (Boid  : Flock.Boids.Boid_Type;
      Share : Positive_Real)
      return Non_Negative_Real
   is (Share * Boid.Max_Thrust / Boid.Mass);
   --  A share of the most that Boid can do

   function Stays_With
     (Boid  : Flock.Boids.Boid_Type;
      Team  : Team_Id'Base;
      World : Flock.Worlds.World_Type'Class)
      return Boolean
   is (Team > 0
       and then Boid.Flight in Flock.Boids.Ship_Flight
       and then Flock.Ships.Is_Large (Boid.Ship)
       and then (for some I in 1 .. World.Boid_Count =>
                   World.Boid (I).Team = Team));
   --  Whether Boid is a large ship that escorts Team, and some of that team
   --  is left. It does not leave them to chase an enemy.

   function Lands_On
     (Boid, Carrier : Flock.Boids.Boid_Type)
      return Boolean
   is (Boid.Returning and then Boid.Home = Carrier.Id);
   --  Whether Boid is a fighter that goes back to Carrier, and so should not
   --  keep away from it

   type Behaviour_List is tagged private;
   --  Behaviours and their weights. A default-initialised list is empty.

   procedure Append
     (List      : in out Behaviour_List;
      Behaviour : Behaviour_Interface'Class;
      Weight    : Real;
      Priority  : Positive := Positive'Last;
      Tactical  : Boolean  := False;
      Coasts    : Boolean  := False);
   --  Priority 1 comes first. By default, a behaviour comes last. A boid
   --  whose computer steers it leaves out the ones that are Tactical. One
   --  that coasts to save fuel leaves out all but those with Coasts.

   function Total_Force
     (List    : Behaviour_List;
      Boid    : Flock.Boids.Boid_Type;
      Gravity : Flock.Vectors.Vector_3;
      World   : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;
   --  The weighted sum of the force from each behaviour in the list. If there
   --  are several priorities, the ones that come first get the thrust they
   --  ask for, up to the boid's maximum. Later ones share what is left, and
   --  cannot push against the earlier ones.

   type Team_Behaviours is tagged private;
   --  A list of behaviours for each team. Teams without one of their own do
   --  nothing.

   procedure Set_Team
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class);
   --  Give Team its own list, in place of any earlier one

   procedure Set_Kind
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      Kind  : Flock.Ships.Ship_Kind;
      List  : Behaviour_List'Class);
   --  Give the ships of Team of this kind their own list, for a team with
   --  ships of several kinds. Thargons and fighters that have a list, as
   --  below, keep that.

   procedure Set_Drones
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class);
   --  Give the thargons of Team their own list. Otherwise they behave like
   --  the rest of the team.

   procedure Set_Carried
     (Teams : in out Team_Behaviours;
      Team  : Team_Id;
      List  : Behaviour_List'Class);
   --  Give the fighters that carriers of Team launch their own list

   function Has_Team
     (Teams : Team_Behaviours;
      Team  : Team_Id)
      return Boolean;

   function Total_Force
     (Teams   : Team_Behaviours;
      Boid    : Flock.Boids.Boid_Type;
      Gravity : Flock.Vectors.Vector_3;
      World   : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3;
   --  The total force from the list of the boid's team, or of its thargons
   --  or carried fighters

private

   package Behaviour_Holders is
     new Ada.Containers.Indefinite_Holders (Behaviour_Interface'Class);

   type Weighted_Behaviour is
      record
         Behaviour : Behaviour_Holders.Holder;
         Weight    : Real;
         Priority  : Positive;
         Tactical  : Boolean;
         Coasts    : Boolean;
      end record;

   package Weighted_Behaviour_Vectors is
     new Ada.Containers.Vectors (Positive, Weighted_Behaviour);

   type Behaviour_List is tagged
      record
         Items : Weighted_Behaviour_Vectors.Vector;
      end record;

   package Team_Maps is
     new Ada.Containers.Ordered_Maps (Team_Id, Behaviour_List);

   type Kind_Key is
      record
         Team : Team_Id;
         Kind : Flock.Ships.Ship_Kind;
      end record;

   function "<" (Left, Right : Kind_Key) return Boolean
   is (Left.Team < Right.Team
       or else (Left.Team = Right.Team and then Left.Kind < Right.Kind));

   package Kind_Maps is
     new Ada.Containers.Ordered_Maps (Kind_Key, Behaviour_List);

   type Team_Behaviours is tagged
      record
         Lists   : Team_Maps.Map;
         Kinds   : Kind_Maps.Map;
         Drones  : Team_Maps.Map;
         Carried : Team_Maps.Map;
      end record;

   function Has_Team
     (Teams : Team_Behaviours;
      Team  : Team_Id)
      return Boolean
   is (Teams.Lists.Contains (Team));

end Flock.Behaviours;
