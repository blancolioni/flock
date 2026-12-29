with Flock.Behaviours.Goals;
with Flock.Ships;

package body Flock.Behaviours.Attacking is

   Longest_Lead : constant := 3.0;
   --  Seconds. A target seldom flies straight for longer than this.

   Half_Circle : constant := Flock.Boids.Full_Circle / 2.0;

   Slowest : constant := 0.6;
   --  A ship with classic flight still closes in at this share of its speed

   Passed : constant := 0.3;
   --  A ship has passed its target if the cosine of the angle from its nose
   --  to the target is less than this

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

      Index : constant Natural := World.Find (Boid.Target);
   begin
      if Boid.Retreating or else Stays_With (Boid, Behaviour.Escorts, World)
      then
         return Zero;
      elsif Index = 0 then
         return Flock.Behaviours.Goals.Goal_Behaviour'
           (Speed            => Behaviour.Patrol_Speed,
            Slowing_Distance => 20.0,
            Response_Time    => 5.0).Force (Boid, Gravity, World);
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
         Match    : constant Vector_3 :=
                      (if Flock.Ships.Gives_Way (Boid.Ship, Target.Ship)
                       then Target.Velocity else Zero);
         --  A large ship cannot keep up with a small one that darts about
         Stop_At  : constant Real :=
                      (if Large then Behaviour.Stand_Off else 0.0);
         Slow_At  : constant Real :=
                      Behaviour.Stand_Off
                      + (if Large
                         then Speed * Flock.Ships.Time_To_Turn
                                        (Boid.Ship, Half_Circle)
                         else 0.0);
         --  A large ship takes long to turn around and brake, and does not
         --  come closer than it has to
         Share    : constant Real :=
                      (if Gap >= Slow_At then 1.0
                       elsif Gap <= Stop_At then 0.0
                       else (Gap - Stop_At) / (Slow_At - Stop_At));
         In_Reach : constant Boolean := Gap <= Flock.Ships.Reach (Boid.Ship);
         Lead     : constant Vector_3 :=
                      (if In_Reach then Zero
                       else Target.Velocity
                         * Real'Min (Gap / Real'Max (Speed, 0.1),
                                     Longest_Lead));
         --  Out of reach, take the shortest way
         Towards  : constant Vector_3 := Normalise (Offset + Lead);
      begin
         if Boid.Flight = Flock.Boids.Newtonian then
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

end Flock.Behaviours.Attacking;
