with Flock.Ships;

package body Flock.Behaviours.Dodging is

   -----------
   -- Force --
   -----------

   overriding function Force
     (Behaviour : Dodging_Behaviour;
      Boid      : Flock.Boids.Boid_Type;
      Gravity   : Flock.Vectors.Vector_3;
      World     : Flock.Worlds.World_Type'Class)
      return Flock.Vectors.Vector_3
   is
      pragma Unreferenced (Gravity);
      use Flock.Vectors;

      Index : constant Natural := World.Incoming_Missile (Boid);
   begin
      return
        (if Index = 0
           or else Flock.Ships.Is_Large (Boid.Ship)
           or else World.Can_Shoot_Down (Boid, Index) then Zero
         else Normalise (Boid.Position - World.Missile (Index).Position)
              * (Acceleration (Boid, Behaviour.Share) * Boid.Mass));
   end Force;

end Flock.Behaviours.Dodging;
