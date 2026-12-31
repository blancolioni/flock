with Flock.Behaviours.Goals;
with Flock.Ships;
with Flock.Worlds.Lines;

package body Flock.Behaviours.Attacking is

   Longest_Lead : constant := 3.0;
   --  Seconds. A target seldom flies straight for longer than this.

   Half_Circle : constant := Flock.Boids.Full_Circle / 2.0;

   Slowest : constant := 0.6;
   --  A ship with classic flight still closes in at this share of its speed

   Passed : constant := 0.3;
   --  A ship has passed its target if the cosine of the angle from its nose
   --  to the target is less than this

   Broadside_Time : constant := 10.0;
   --  The response time of a ship with bands to sideways drift in reach of
   --  its target. It has to turn an end to the enemy to use its engine, and
   --  only the speed at which it closes in is dangerous.

   Broadside_Distance : constant := 100.0;
   --  A ship with bands stays this far from its target, instead of at
   --  Stand_Off, unless its design says otherwise

   Too_Close : constant := 0.8;
   --  A small ship with an order to stay at some distance backs away if it
   --  is closer than this share of it

   Carrier_Distance : constant := 150.0;
   --  A carrier stays this far from its target instead of at Stand_Off, and
   --  leaves the rest to its fighters

   function Threat_To_Carrier
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Positive
   with Pre => World.Find (Boid.Target) > 0;
   --  The nearest large enemy that a carrier can see, or its target if there
   --  is none. It keeps away from large ships, whatever its turrets do.

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Attacking_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;
      use type Flock.Boids.Flight_Model;

      Index : constant Natural :=
                (if Boid.Ship.Hangar_Count > 0
                   and then World.Find (Boid.Target) > 0
                 then Threat_To_Carrier (Boid, World)
                 else World.Find (Boid.Target));
   begin
      if Boid.Retreating
        or else Flock.Worlds.Lines.Station (World, Boid, 0.0).Exists
        or else Stays_With (Boid, Behaviour.Escorts, World)
      then
         return Zero;
      elsif Index = 0 then
         return Flock.Behaviours.Goals.Goal_Behaviour'
           (Speed            => Behaviour.Patrol_Speed,
            Slowing_Distance => 20.0,
            Response_Time    => 5.0,
            others           => <>).Force (Boid, Gravity, World);
      elsif World.Is_Let_Go (World.Boid (Index)) then
         return -Boid.Velocity * (Boid.Mass / Behaviour.Steady_Time);
      end if;

      declare
         Speed    : constant Real :=
                      Behaviour.Share * Flock.Boids.Top_Speed (Boid);
         Target   : constant Flock.Boids.Boid_Type := World.Boid (Index);
         Offset   : constant Vector_3 := Flock.Boids.Offset (Boid, Target);
         Gap      : constant Real :=
                      Norm (Offset) - Flock.Boids.Girth (Target)
                      - Flock.Boids.Girth (Boid);
         Large    : constant Boolean := Flock.Ships.Is_Large (Boid.Ship);
         Ordered  : constant Real := World.Orders (Boid).Distance;
         --  Zero if there is no order to stay at some distance
         Keep_Off : constant Real :=
                      (if Ordered > 0.0 then Ordered
                       elsif Boid.Ship.Hangar_Count > 0 then Carrier_Distance
                       elsif Boid.Ship.Has_Bands
                       then (if World.Fights_At (Boid) > 0.0
                             then World.Fights_At (Boid)
                             else Broadside_Distance)
                       else Behaviour.Stand_Off);
         Match    : constant Vector_3 :=
                      (if Flock.Ships.Gives_Way (Boid.Ship, Target.Ship)
                       then Target.Velocity else Zero);
         --  A large ship cannot keep up with a small one that darts about
         Stop_At  : constant Real :=
                      (if Large or else Ordered > 0.0 then Keep_Off
                       else 0.0);
         Slow_At  : constant Real :=
                      Keep_Off
                      + (if Large or else Ordered > 0.0
                         then Speed * Flock.Ships.Time_To_Turn
                                        (Boid.Ship, Half_Circle)
                         else 0.0);
         --  A large ship takes long to turn around and brake, and does not
         --  come closer than it has to
         Share    : constant Real :=
                      (if Gap >= Slow_At then 1.0
                       elsif World.Backs_Away (Boid) then -1.0
                       elsif not Large and then Gap < Too_Close * Ordered
                       then -1.0
                       elsif Gap <= Stop_At
                       then (if Boid.Ship.Hangar_Count > 0
                               and then Flock.Ships.Is_Large (Target.Ship)
                             then -1.0 else 0.0)
                       else (Gap - Stop_At) / (Slow_At - Stop_At));
         In_Reach : constant Boolean :=
                      Gap <= Real'Max (Flock.Ships.Reach (Boid.Ship),
                                       World.Fights_At (Boid));
         Lead     : constant Vector_3 :=
                      (if In_Reach then Zero
                       else Target.Velocity
                         * Real'Min (Gap / Real'Max (Speed, 0.1),
                                     Longest_Lead));
         --  Out of reach, take the shortest way
         Towards  : constant Vector_3 := Normalise (Offset + Lead);
      begin
         if Boid.Flight = Flock.Boids.Newtonian
           and then Boid.Ship.Has_Bands
           and then In_Reach
         then
            declare
               Change : constant Vector_3 :=
                          Match + Towards * (Speed * Share) - Boid.Velocity;
               Ahead  : constant Vector_3 := Towards * Dot (Change, Towards);
            begin
               return (Ahead / Behaviour.Steady_Time
                       + (Change - Ahead) / Broadside_Time) * Boid.Mass;
            end;
         elsif Boid.Flight = Flock.Boids.Newtonian then
            return (Match + Towards * (Speed * Share)
                    - Boid.Velocity)
              * (Boid.Mass
                 / (if In_Reach then Behaviour.Steady_Time
                    else Behaviour.Response_Time));
         elsif Flock.Ships.Must_Aim (Boid.Ship)
           and then Gap < Behaviour.Break_Off
           and then Dot (Towards, Boid.Attitude.Forward) < Passed
         then
            return (Boid.Attitude.Forward * Speed - Boid.Velocity)
              * (Boid.Mass / Behaviour.Response_Time);
         else
            return (Towards * (Speed * Real'Max (Share, Slowest))
                    - Boid.Velocity)
              * (Boid.Mass / Behaviour.Response_Time);
         end if;
      end;
   end Force;

   -----------------------
   -- Threat_To_Carrier --
   -----------------------

   function Threat_To_Carrier
     (Boid  : Flock.Boids.Boid_Type;
      World : Flock.Worlds.World_Type'Class)
      return Positive
   is
      use Flock.Vectors;
      Nearest : Real := Boid.Ship.Sight;
   begin
      return Index : Positive := World.Find (Boid.Target) do
         for I in 1 .. World.Boid_Count loop
            declare
               Other : constant Flock.Boids.Boid_Type := World.Boid (I);
               Gap   : constant Real := Norm (Other.Position - Boid.Position);
            begin
               if Flock.Ships.Is_Large (Other.Ship)
                 and then World.Is_Fighter (Other.Team)
                 and then not World.Are_Friends (Boid.Team, Other.Team)
                 and then Gap < Nearest
               then
                  Nearest := Gap;
                  Index := I;
               end if;
            end;
         end loop;
      end return;
   end Threat_To_Carrier;

end Flock.Behaviours.Attacking;
