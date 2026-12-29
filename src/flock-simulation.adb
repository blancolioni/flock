with Flock.Boids;
with Flock.Vectors;

package body Flock.Simulation is

   procedure Step
     (World     : in out Flock.Worlds.World_Type'Class;
      Force     : not null access
        function (Boid    : Flock.Boids.Boid_Type;
                  Gravity : Flock.Vectors.Vector_3)
                  return Flock.Vectors.Vector_3;
      Time_Step : Positive_Real);
   --  Ask every boid for its Force, and then move them

   ---------
   -- Run --
   ---------

   procedure Run
     (World       : in out Flock.Worlds.World_Type'Class;
      Behaviours  : Flock.Behaviours.Team_Behaviours;
      Writer      : in out Flock.Output.Writer_Interface'Class;
      Time_Step   : Positive_Real;
      Step_Count  : Natural;
      Frame_Every : Positive := 1)
   is
      Fighting : Boolean := World.Is_Undecided;
      Last     : Natural := Step_Count;
   begin
      Writer.Start_Run (World, Time_Step);
      Writer.Write_Frame (World);
      for Index in 1 .. Step_Count loop
         Step (World, Behaviours, Time_Step);
         if Fighting and then not World.Is_Undecided then
            Fighting := False;
            Last := Natural'Min (Step_Count, Index + Steps_After_Battle);
         end if;
         if Index mod Frame_Every = 0 or else Index = Last then
            Writer.Write_Frame (World);
         end if;
         exit when Index = Last;
      end loop;
      Writer.Finish_Run;
   end Run;

   ----------
   -- Step --
   ----------

   procedure Step
     (World      : in out Flock.Worlds.World_Type'Class;
      Behaviours : Flock.Behaviours.Behaviour_List;
      Time_Step  : Positive_Real)
   is
      function Force
        (Boid    : Flock.Boids.Boid_Type;
         Gravity : Flock.Vectors.Vector_3)
         return Flock.Vectors.Vector_3
      is (Behaviours.Total_Force (Boid, Gravity, World));
   begin
      Step (World, Force'Access, Time_Step);
   end Step;

   ----------
   -- Step --
   ----------

   procedure Step
     (World      : in out Flock.Worlds.World_Type'Class;
      Behaviours : Flock.Behaviours.Team_Behaviours;
      Time_Step  : Positive_Real)
   is
      function Force
        (Boid    : Flock.Boids.Boid_Type;
         Gravity : Flock.Vectors.Vector_3)
         return Flock.Vectors.Vector_3
      is (Behaviours.Total_Force (Boid, Gravity, World));
   begin
      Step (World, Force'Access, Time_Step);
   end Step;

   ----------
   -- Step --
   ----------

   procedure Step
     (World     : in out Flock.Worlds.World_Type'Class;
      Force     : not null access
        function (Boid    : Flock.Boids.Boid_Type;
                  Gravity : Flock.Vectors.Vector_3)
                  return Flock.Vectors.Vector_3;
      Time_Step : Positive_Real)
   is
      Boids  : constant Flock.Boids.Boid_Vectors.Vector := World.Boids;
      Forces : Flock.Vectors.Vector_Array (1 .. Boids.Last_Index);
   begin
      for I in Forces'Range loop
         Forces (I) :=
           (if Boids (I).Inert then Flock.Vectors.Zero
            else Force (Boids (I), World.Gravity_At (Boids (I).Position)));
      end loop;
      World.Step (Forces, Time_Step);
   end Step;

end Flock.Simulation;
