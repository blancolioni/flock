package body Flock.Behaviours is

   ------------
   -- Append --
   ------------

   procedure Append
     (List      : in out Behaviour_List;
      Behaviour : Behaviour_Interface'Class;
      Weight    : Real)
   is
   begin
      List.Items.Append
        (Weighted_Behaviour'
           (Behaviour => Behaviour_Holders.To_Holder (Behaviour),
            Weight    => Weight));
   end Append;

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
      Result : Vector_3 := Zero;
   begin
      for Item of List.Items loop
         Result := @
           + Item.Weight
             * Item.Behaviour.Constant_Reference.Force (Boid, Gravity, World);
      end loop;
      return Result;
   end Total_Force;

end Flock.Behaviours;
