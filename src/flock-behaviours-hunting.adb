with Flock.Behaviours.Goals;

package body Flock.Behaviours.Hunting is

   Longest_Lead : constant := 3.0;
   --  Seconds. Prey seldom fly straight for longer than this.

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Hunting_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      use Flock.Vectors;

      Pace    : constant Real := Speed (Boid, Behaviour.Pace);
      Nearest : Real     := Behaviour.Sight;
      Aim     : Vector_3 := Zero;
      --  From the boid to where it should meet its prey

      procedure Look
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real);

      ----------
      -- Look --
      ----------

      procedure Look
        (Neighbour : Flock.Boids.Boid_Type;
         Offset    : Vector_3;
         Distance  : Non_Negative_Real)
      is
      begin
         if not World.Is_Hunter (Neighbour.Team)
           and then Distance <= Nearest
           and then Flock.Boids.Can_See (Boid, Offset)
         then
            Nearest := Distance;
            Aim := Offset
              + Neighbour.Velocity
                * Real'Min (Distance / Real'Max (Pace, 0.1), Longest_Lead);
         end if;
      end Look;

   begin
      if Boid.Rest = 0.0 then
         World.For_Each_Neighbour (Boid, Behaviour.Sight, Look'Access);
      end if;

      if Aim = Zero then
         return Flock.Behaviours.Goals.Goal_Behaviour'
           (Speed            => Behaviour.Patrol_Speed,
            Slowing_Distance => 20.0,
            Response_Time    => 5.0,
            others           => <>).Force (Boid, Gravity, World);
      else
         return (Normalise (Aim) * Pace - Boid.Velocity)
           * (Boid.Mass / Behaviour.Response_Time);
      end if;
   end Force;

end Flock.Behaviours.Hunting;
