--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;

with Meshes;
with Shaders;
with River;
with Terrain;
with World;

package body Plane is

   use Ada.Numerics.Elementary_Functions;
   use Math3D;

   Gravity     : constant := 9.81;
   Min_Speed   : constant := 18.0;
   Stall_Speed : constant := 24.0;
   Max_Roll    : constant := 1.2;
   Max_Pitch   : constant := 1.1;
   Start_Alt   : constant := 120.0;

   procedure Start (S : out State; X, Z, Heading : Float) is
   begin
      S := (Pos => (X, Start_Alt + Terrain.Height (X, Z), Z), Heading => Heading, others => <>);
   end Start;

   function Forward (S : State) return Vec3 is
     ((Sin (S.Heading) * Cos (S.Pitch), Sin (S.Pitch), -Cos (S.Heading) * Cos (S.Pitch)));

   function Model_Matrix (S : State) return Mat4 is
     (Translation (S.Pos) * Rotation_Y (-S.Heading) * Rotation_X (S.Pitch)
      * Rotation_Z (-S.Roll));

   procedure Approach (V : in out Float; Target, Rate : Float) is
   begin
      if V < Target then
         V := Float'Min (Target, V + Rate);
      else
         V := Float'Max (Target, V - Rate);
      end if;
   end Approach;

   --  The helipad at Issy, in the middle of the heliport's grass (48.8330 N,
   --  2.2735 E, in local metres), and how far round it the grass will take a
   --  plane (it runs east and west)
   Field_X     : constant := (2.2735 - 2.3522) * 73_260.0;
   Field_Z     : constant := -(48.8330 - 48.8566) * 111_320.0;
   Field_Reach : constant := 130.0;

   procedure Field (X, Z : out Float) is
   begin
      X := Field_X;
      Z := Field_Z;
   end Field;

   function Over_Field (X, Z : Float) return Boolean is
     ((X - Field_X) ** 2 + (Z - Field_Z) ** 2 < Field_Reach ** 2);

   procedure Update (S : in out State; C : Controls; Dt : Float) is
   begin
      if S.Crashed > 0.0 then
         --  hit: it tumbles down to the ground (rather than stopping in
         --  the air), lies there a moment, and you are off again above
         declare
            G : constant Float := Terrain.Height (S.Pos.X, S.Pos.Z) + 0.5;
         begin
            if S.Pos.Y > G then
               S.Speed := S.Speed + Gravity * Dt;   --  (falling now)
               S.Pos.Y := Float'Max (G, S.Pos.Y - S.Speed * Dt);
               Approach (S.Pitch, -1.2, 1.5 * Dt);
               S.Roll := S.Roll + 2.5 * Dt;
               S.Crashed := Float'Max (S.Crashed, 1.5);   --  (the pause starts on the ground)
            end if;
         end;
         S.Crashed := S.Crashed - Dt;
         if S.Crashed <= 0.0 then
            Start (S, S.Pos.X, S.Pos.Z, S.Heading);
         end if;
         return;
      end if;

      --  On the field: rolling out on the grass, braking with the throttle
      --  shut; with it open, off again once fast enough
      if S.Rolling then
         if C.Throttle_Up then
            S.Throttle := Float'Min (1.0, S.Throttle + 0.5 * Dt);
         elsif C.Throttle_Down then
            S.Throttle := Float'Max (0.0, S.Throttle - 0.5 * Dt);
         end if;
         S.Prop := S.Prop + Dt * (20.0 + 60.0 * S.Throttle);
         Approach (S.Roll, 0.0, 1.5 * Dt);
         Approach (S.Pitch, 0.0, 1.0 * Dt);
         if S.Throttle > 0.5 then
            S.Speed := S.Speed + 6.0 * (S.Throttle - 0.4) * Dt;
         else
            S.Speed := Float'Max (0.0, S.Speed - (4.0 + 10.0 * (0.5 - S.Throttle)) * Dt);
         end if;
         --  (steering on the ground with the rudder, gently)
         if C.Roll_Left then
            S.Heading := S.Heading - 0.4 * Dt;
         elsif C.Roll_Right then
            S.Heading := S.Heading + 0.4 * Dt;
         end if;
         S.Pos := S.Pos + (S.Speed * Dt) * Forward (S);
         S.Pos.Y := Terrain.Height (S.Pos.X, S.Pos.Z) + 1.0;
         S.Landed := S.Speed < 0.5 and then S.Throttle <= 0.5;
         if S.Speed > Stall_Speed + 4.0 and then C.Nose_Up then
            S.Rolling := False;   --  off, into the air again
            S.Landed := False;
            S.Pitch := 0.15;
            S.Pos.Y := S.Pos.Y + 1.0;
         elsif not Over_Field (S.Pos.X, S.Pos.Z) and then S.Speed <= 15.0 then
            --  (at the end of the grass: a hard stop, and safe)
            S.Pos := S.Pos - (S.Speed * Dt) * Forward (S);
            S.Speed := 0.0;
         elsif S.Speed > 2.0 and then (not Over_Field (S.Pos.X, S.Pos.Z)
                                       or else World.Obstacle_At (S.Pos.X, S.Pos.Y, S.Pos.Z, 1.0))
         then
            S.Crashed := 2.0;     --  off the end of the grass at speed, into the hedge
            S.Rolling := False;
            S.Speed := 0.0;
         end if;
         return;
      end if;

      --  Engine
      if C.Auto then
         Approach (S.Throttle, C.Want_Throttle, 0.5 * Dt);
      elsif C.Throttle_Up then
         S.Throttle := Float'Min (1.0, S.Throttle + 0.5 * Dt);
      elsif C.Throttle_Down then
         S.Throttle := Float'Max (0.0, S.Throttle - 0.5 * Dt);
      end if;
      S.Prop := S.Prop + Dt * (20.0 + 60.0 * S.Throttle);

      --  Stick: roll with left/right, pitch with up/down (up = nose down,
      --  like pushing a control stick); the plane levels itself gently
      if C.Auto then
         Approach (S.Roll, C.Want_Roll, 1.6 * Dt);
      elsif C.Roll_Left then
         Approach (S.Roll, -Max_Roll, 1.6 * Dt);
      elsif C.Roll_Right then
         Approach (S.Roll, Max_Roll, 1.6 * Dt);
      else
         Approach (S.Roll, 0.0, 0.9 * Dt);
      end if;
      if C.Auto then
         Approach (S.Pitch, C.Want_Pitch, 0.8 * Dt);
      elsif C.Nose_Down then
         Approach (S.Pitch, -Max_Pitch, 0.8 * Dt);
      elsif C.Nose_Up then
         Approach (S.Pitch, Max_Pitch, 0.8 * Dt);
      else
         Approach (S.Pitch, 0.0, 0.15 * Dt);
      end if;

      --  Too slow: the nose drops
      if S.Speed < Stall_Speed then
         S.Pitch := S.Pitch - (Stall_Speed - S.Speed) * 0.08 * Dt;
      end if;

      --  Speed follows the throttle; climbing costs speed, diving gains
      S.Speed := S.Speed
        + ((25.0 + 50.0 * S.Throttle - S.Speed) * 0.35 - Gravity * Sin (S.Pitch)) * Dt;
      S.Speed := Float'Max (Min_Speed, S.Speed);

      --  Banked turn
      S.Heading := S.Heading + Gravity * Tan (S.Roll) / S.Speed * Dt * Cos (S.Pitch);
      S.Pos := S.Pos + (S.Speed * Dt) * Forward (S);

      --  Ground and buildings
      declare
         --  over the Seine: down to just above the water, under the bridges
         G : constant Float :=
           (if River.In_Channel (S.Pos.X, S.Pos.Z)
            then Terrain.Height (S.Pos.X, S.Pos.Z) - River.Depth + River.Lowest
            else Terrain.Height (S.Pos.X, S.Pos.Z) + 1.0);
      begin
         --  down on the field at Issy, gently: not diving, wings level, slow
         --  enough, and it rolls out on its wheels
         if S.Pos.Y < G and then Over_Field (S.Pos.X, S.Pos.Z)
           and then S.Pitch > -0.2 and then abs S.Roll < 0.3 and then S.Speed < 42.0
           and then not World.Obstacle_At (S.Pos.X, S.Pos.Y, S.Pos.Z, 0.6)
         then
            S.Rolling := True;
            S.Pos.Y := G;
            S.Pitch := 0.0;
            S.Throttle := Float'Min (S.Throttle, 0.3);
            return;
         end if;
         --  (low over the field only what is right in the way: the lamps and
         --  fences round it would catch the wings)
         if S.Pos.Y < G
           or else World.Obstacle_At (S.Pos.X, S.Pos.Y, S.Pos.Z,
                                      (if Over_Field (S.Pos.X, S.Pos.Z) and then S.Pos.Y < G + 15.0 then 0.6 else 3.0),
                                      Up_Down => River.Clear)
         then
            S.Crashed := 2.0;
            S.Speed := 0.0;
            if S.Pos.Y < G then
               S.Pos.Y := G;
            else
               --  off the wall it hit, a little back the way it came
               S.Pos := S.Pos - 4.0 * Forward (S);
            end if;
         end if;
      end;
      if S.Pos.Y > 1500.0 then
         S.Pos.Y := 1500.0;
         S.Pitch := Float'Min (S.Pitch, 0.0);
      end if;
   end Update;

   ---------------------------------------------------------------------------
   --  Mesh: a Cessna-like high-wing plane, nose towards -Z
   ---------------------------------------------------------------------------

   Body_Mesh, Propeller : Meshes.Mesh;

   procedure Create_Mesh is
      use Meshes;
   begin
      Start;
      --  Fuselage, tapering to the tail
      Box (-0.6, 0.6, -0.2, 1.0, -3.4, 0.6, Mat_Paint,
           Top_Inset_X => 0.05, Top_Inset_Front => 0.9);
      Box (-0.55, 0.55, -0.15, 0.95, 0.6, 1.6, Mat_Paint);
      Box (-0.45, 0.45, 0.05, 0.85, 1.6, 4.6, Mat_Paint,
           Top_Inset_X => 0.25, Top_Inset_Back => 0.0);
      --  Cabin glazing
      Box (-0.61, 0.61, 0.35, 0.95, -1.9, 0.3, Mat_Paint, Side_Mat => Mat_Glass);
      --  High wing with red tips
      Box (-5.0, 5.0, 1.0, 1.15, -1.5, 0.0, Mat_Paint);
      Box (-5.2, -5.0, 0.98, 1.17, -1.5, 0.0, Mat_Taillight);
      Box (5.0, 5.2, 0.98, 1.17, -1.5, 0.0, Mat_Headlight);
      --  Wing struts
      Box (-2.2, -2.1, -0.1, 1.0, -0.8, -0.65, Mat_Tyre);
      Box (2.1, 2.2, -0.1, 1.0, -0.8, -0.65, Mat_Tyre);
      --  Tail
      Box (-1.9, 1.9, 0.5, 0.6, 3.7, 4.5, Mat_Paint);
      Box (-0.05, 0.05, 0.6, 2.2, 3.5, 4.6, Mat_Paint, Top_Inset_Front => 0.7);
      --  Landing gear
      Box (-1.1, -0.9, -0.85, -0.2, -0.6, -0.2, Mat_Tyre);
      Box (0.9, 1.1, -0.85, -0.2, -0.6, -0.2, Mat_Tyre);
      Box (-0.1, 0.1, -0.85, -0.2, -2.9, -2.6, Mat_Tyre);
      --  Spinner
      Box (-0.2, 0.2, 0.2, 0.6, -3.65, -3.4, Mat_Tyre);
      Finish (Body_Mesh);

      Start;
      Box (-0.06, 0.06, -0.95, 0.95, -0.04, 0.04, Mat_Tyre);
      Finish (Propeller);
   end Create_Mesh;

   procedure Draw (S : State; Model_Loc : GL.GLint) is
      M : constant Mat4 := Model_Matrix (S);
   begin
      Shaders.Set (Model_Loc, M);
      Meshes.Draw (Body_Mesh);
      Shaders.Set (Model_Loc, M * Translation ((0.0, 0.4, -3.7)) * Rotation_Z (S.Prop));
      Meshes.Draw (Propeller);
   end Draw;

   ---------------------------------------------------------------------------
   --  The helipad at Issy: a concrete square with its white circle and H,
   --  and an orange windsock on its pole
   ---------------------------------------------------------------------------

   Pad_Mesh  : Meshes.Mesh;
   Pad_Built : Boolean := False;

   procedure Draw_Field (Model_Loc : GL.GLint; Cam : Vec3) is
      Mat_Stone : constant := 2.0;    --  (world.frag: kerb stone)
      Mat_White : constant := 58.0;   --  (paper white)
      Mat_Pole  : constant := 26.0;   --  (painted iron)
   begin
      if (Cam.X - Field_X) ** 2 + (Cam.Z - Field_Z) ** 2 > 2500.0 ** 2 then
         return;
      end if;
      if not Pad_Built then
         Meshes.Start;
         Meshes.Box (-14.0, 14.0, -0.5, 0.06, -14.0, 14.0, Mat_Stone);
         for K in 0 .. 35 loop
            declare
               A : constant Float := 2.0 * Ada.Numerics.Pi * Float (K) / 36.0;
               CX : constant Float := 10.5 * Cos (A);
               CZ : constant Float := 10.5 * Sin (A);
            begin
               --  (little squares round the ring)
               Meshes.Box (CX - 0.95, CX + 0.95, 0.06, 0.08, CZ - 0.95, CZ + 0.95, Mat_White);
            end;
         end loop;
         Meshes.Box (-4.0, -2.8, 0.06, 0.09, -5.0, 5.0, Mat_White);
         Meshes.Box (2.8, 4.0, 0.06, 0.09, -5.0, 5.0, Mat_White);
         Meshes.Box (-2.8, 2.8, 0.06, 0.09, -0.6, 0.6, Mat_White);
         --  the windsock, off to the north side (out of the way of the planes
         --  landing along the field, east or west)
         Meshes.Box (-0.1, 0.1, 0.0, 6.0, -20.1, -19.9, Mat_Pole);
         Meshes.Box (0.0, 3.0, 5.2, 5.9, -20.3, -19.7, Meshes.Mat_Taillight);
         Meshes.Finish (Pad_Mesh);
         Pad_Built := True;
      end if;
      Shaders.Set (Model_Loc, Translation ((Field_X, Terrain.Height (Field_X, Field_Z), Field_Z)));
      Meshes.Draw (Pad_Mesh);
   end Draw_Field;

end Plane;
