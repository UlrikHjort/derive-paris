--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Numerics.Float_Random;

with Meshes;
with Shaders;
with Terrain;

package body Menagerie is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;

   Pi : constant := Ada.Numerics.Pi;

   function LX (Lon : Float) return Float is ((Lon - 2.3522) * 73_260.0);
   function LZ (Lat : Float) return Float is (-(Lat - 48.8566) * 111_320.0);

   --  The wallabies' lawn, the red pandas' logs, the great aviary
   Lawn_X : constant Float := LX (2.359640);
   Lawn_Z : constant Float := LZ (48.845407);
   Lawn_R : constant := 8.0;
   Panda_X : constant Float := LX (2.360119);
   Panda_Z : constant Float := LZ (48.845564);
   Aviary_X : constant Float := LX (2.35896);
   Aviary_Z : constant Float := LZ (48.84472);
   Aviary_A : constant := 17.0;   --  half its length, east to west
   Aviary_B : constant := 11.0;   --  and its width
   Aviary_H : constant := 10.0;
   Middle_X : constant Float := (Lawn_X + Panda_X + Aviary_X) / 3.0;
   Middle_Z : constant Float := (Lawn_Z + Panda_Z + Aviary_Z) / 3.0;
   Seen : constant := 160.0;

   Mat_Iron  : constant := 26.0;
   Mat_Wood  : constant := 13.0;
   Mat_Fur   : constant := 30.0;   --  uCarColor, matt
   Mat_Dark  : constant := 17.0;
   Mat_White : constant := 53.0;
   Mat_Red   : constant := 86.0;

   Gen : Ada.Numerics.Float_Random.Generator;
   Seeded : Boolean := False;
   function Rnd return Float is (Ada.Numerics.Float_Random.Random (Gen));

   type Wallaby is record
      P, From, To : Vec3 := (0.0, 0.0, 0.0);
      Yaw  : Float := 0.0;
      Rest : Float := 1.0;
      T    : Float := -1.0;      --  in a hop: 0 .. 1; -1 sitting
      Hops : Natural := 0;
   end record;
   Wallabies : array (1 .. 5) of Wallaby;

   type Bird is record
      R, H, W, A, Flap : Float := 0.0;
      Dark : Boolean := False;
   end record;
   Birds : array (1 .. 16) of Bird;

   Panda_Walk : Float := 0.0;    --  the one awake, along its log
   Started : Boolean := False;
   Night_Now : Boolean := False;
   Near_Now : Boolean := False;

   type Sight is (None, Wallabies_S, Pandas_S, Aviary_S);
   Told_Of : array (Sight) of Boolean := (others => False);

   procedure Start is
   begin
      Ada.Numerics.Float_Random.Reset (Gen);
      Seeded := True;
      for W of Wallabies loop
         declare
            A : constant Float := 2.0 * Pi * Rnd;
            R : constant Float := Lawn_R * Sqrt (Rnd);
         begin
            W.P := (Lawn_X + R * Cos (A), 0.0, Lawn_Z + R * Sin (A));
            W.Yaw := 2.0 * Pi * Rnd;
            W.Rest := 1.0 + 5.0 * Rnd;
         end;
      end loop;
      for B of Birds loop
         B.R := 3.0 + 7.0 * Rnd;
         B.H := 3.0 + 5.5 * Rnd;
         B.W := (0.35 + 0.5 * Rnd) * (if Rnd < 0.5 then -1.0 else 1.0);
         B.A := 2.0 * Pi * Rnd;
         B.Flap := 2.0 * Pi * Rnd;
         B.Dark := Rnd < 0.6;
      end loop;
      Started := True;
   end Start;

   procedure Update (Dt, Hour : Float; Cam : Vec3) is
   begin
      Near_Now := (Cam.X - Middle_X) ** 2 + (Cam.Z - Middle_Z) ** 2 < Seen ** 2;
      if not Near_Now then
         Told_Of := (others => False);
         return;
      end if;
      if not Started then
         Start;
      end if;
      Night_Now := Hour < 7.5 or else Hour > 19.5;
      --  the wallabies: sit a while, then a few hops somewhere else
      for W of Wallabies loop
         if W.T >= 0.0 then
            W.T := W.T + Dt / 0.45;
            if W.T >= 1.0 then
               W.T := -1.0;
               W.P := W.To;
               if W.Hops > 0 then
                  W.Hops := W.Hops - 1;
                  W.Rest := 0.1;
               else
                  W.Rest := 2.0 + 6.0 * Rnd;
               end if;
            else
               W.P := W.From + W.T * (W.To - W.From);
            end if;
         elsif not Night_Now then
            W.Rest := W.Rest - Dt;
            if W.Rest <= 0.0 then
               if W.Hops = 0 then
                  W.Yaw := W.Yaw + (Rnd - 0.5) * 2.5;
                  W.Hops := 1 + Natural (3.0 * Rnd);
               end if;
               declare
                  F : constant Vec3 := (Sin (W.Yaw), 0.0, -Cos (W.Yaw));
                  N : Vec3 := W.P + 1.3 * F;
               begin
                  --  turn back at the edge of the lawn
                  if (N.X - Lawn_X) ** 2 + (N.Z - Lawn_Z) ** 2 > Lawn_R ** 2
                    and then (W.P.X - Lawn_X) ** 2 + (W.P.Z - Lawn_Z) ** 2 > 0.01
                  then
                     W.Yaw := Arctan (Lawn_X - W.P.X, -(Lawn_Z - W.P.Z)) + (Rnd - 0.5);
                     N := W.P + 1.3 * Vec3'(Sin (W.Yaw), 0.0, -Cos (W.Yaw));
                  end if;
                  W.From := W.P;
                  W.To := N;
                  W.T := 0.0;
               end;
            end if;
         end if;
      end loop;
      for B of Birds loop
         B.A := B.A + B.W * Dt / Float'Max (1.0, B.R / 4.0);
         B.Flap := B.Flap + 14.0 * Dt;
      end loop;
      Panda_Walk := Panda_Walk + Dt;
   end Update;

   function Told (X, Z : Float) return String is
      function Near (CX, CZ, R : Float) return Boolean is ((X - CX) ** 2 + (Z - CZ) ** 2 < R ** 2);
      S : Sight := None;
   begin
      if Near (Lawn_X, Lawn_Z, Lawn_R + 6.0) then
         S := Wallabies_S;
      elsif Near (Panda_X, Panda_Z, 9.0) then
         S := Pandas_S;
      elsif Near (Aviary_X, Aviary_Z, Aviary_A + 4.0) then
         S := Aviary_S;
      end if;
      if S = None or else Told_Of (S) then
         return "";
      end if;
      Told_Of (S) := True;
      case S is
         when Wallabies_S =>
            return "La Ménagerie, opened in 1794, one of the oldest zoos in the world: wallabies, hopping about"
              & " their lawn";
         when Pandas_S =>
            return "Red pandas on their climbing logs: they sleep most of the day, curled up in their tails";
         when Aviary_S =>
            return "The great aviary of the Ménagerie, its birds wheeling under the iron";
         when None => return "";
      end case;
   end Told;

   ---------------------------------------------------------------------------

   Built : Boolean := False;
   Wallaby_M, Panda_M, Curled_M, Bird_Body, Wing_M, Cage_M, Logs_M : Meshes.Mesh;

   --  a thin bar from A to B, T thick
   procedure Bar (A, B : Vec3; T : Float) is
      D : constant Vec3 := B - A;
      L : constant Float := Sqrt (D.X * D.X + D.Z * D.Z);
      S : constant Vec3 := (if L > 1.0E-4 then Vec3'(-D.Z / L * T, 0.0, D.X / L * T) else Vec3'(T, 0.0, 0.0));
      U : constant Vec3 := (0.0, T, 0.0);
      procedure Two (P, Q, R, W : Vec3) is
      begin
         Meshes.Quad (P, Q, R, W, Mat_Iron);
         Meshes.Quad (W, R, Q, P, Mat_Iron);
      end Two;
   begin
      Two (A + U - S, B + U - S, B + U + S, A + U + S);
      Two (A - U - S, B - U - S, B + U - S, A + U - S);
      Two (A - U + S, B - U + S, B + U + S, A + U + S);
   end Bar;

   procedure Build is
      Segs : constant := 40;
      function E (K : Natural; Y, S : Float) return Vec3 is
        ((S * Aviary_A * Cos (2.0 * Pi * Float (K) / Float (Segs)), Y,
          S * Aviary_B * Sin (2.0 * Pi * Float (K) / Float (Segs))));
   begin
      --  a wallaby, facing -Z: sitting up on its big feet, tail behind
      Meshes.Start;
      Meshes.Box (-0.07, 0.07, 0.0, 0.06, -0.2, 0.05, Mat_Fur);            --  the feet
      Meshes.Box (-0.12, 0.12, 0.08, 0.42, -0.12, 0.14, Mat_Fur, Top_Inset_X => 0.04,
                  Top_Inset_Front => 0.03);                                --  the body
      Meshes.Box (-0.06, 0.06, 0.42, 0.56, -0.16, -0.02, Mat_Fur);         --  the head
      Meshes.Box (-0.06, -0.02, 0.56, 0.66, -0.06, -0.03, Mat_Fur);        --  the ears
      Meshes.Box (0.02, 0.06, 0.56, 0.66, -0.06, -0.03, Mat_Fur);
      Meshes.Box (-0.03, 0.03, 0.47, 0.5, -0.17, -0.16, Mat_Dark);         --  the nose
      Meshes.Box (-0.035, 0.035, 0.02, 0.1, 0.1, 0.55, Mat_Fur, Top_Inset_Back => 0.4);   --  the tail
      Meshes.Finish (Wallaby_M);
      --  a red panda walking, and one curled up asleep
      Meshes.Start;
      Meshes.Box (-0.1, 0.1, 0.12, 0.3, -0.25, 0.2, Mat_Fur);
      Meshes.Box (-0.09, 0.09, 0.15, 0.32, -0.38, -0.22, Mat_White);       --  the white face
      Meshes.Box (-0.1, -0.05, 0.3, 0.36, -0.3, -0.26, Mat_Fur);
      Meshes.Box (0.05, 0.1, 0.3, 0.36, -0.3, -0.26, Mat_Fur);
      for K in 0 .. 3 loop
         Meshes.Box (-0.08, -0.03, 0.0, 0.14, -0.2 + 0.32 * Float (K / 2), -0.14 + 0.32 * Float (K / 2), Mat_Dark);
         Meshes.Box (0.03, 0.08, 0.0, 0.14, -0.2 + 0.32 * Float (K mod 2) * 1.0, -0.14 + 0.32 * Float (K mod 2), Mat_Dark);
      end loop;
      for K in 0 .. 5 loop   --  the ringed tail
         Meshes.Box (-0.05, 0.05, 0.15, 0.25, 0.2 + 0.07 * Float (K), 0.27 + 0.07 * Float (K),
                     (if K mod 2 = 0 then Mat_Fur else Mat_Red));
      end loop;
      Meshes.Finish (Panda_M);
      Meshes.Start;
      Meshes.Box (-0.18, 0.18, 0.0, 0.18, -0.15, 0.15, Mat_Fur, Top_Inset_X => 0.05,
                  Top_Inset_Front => 0.05, Top_Inset_Back => 0.05);
      for K in 0 .. 4 loop
         Meshes.Box (-0.2 + 0.08 * Float (K), -0.13 + 0.08 * Float (K), 0.0, 0.1, -0.22, -0.14,
                     (if K mod 2 = 0 then Mat_Fur else Mat_Red));
      end loop;
      Meshes.Finish (Curled_M);
      --  a bird and its wing
      Meshes.Start;
      Meshes.Box (-0.05, 0.05, -0.04, 0.04, -0.15, 0.15, Mat_Fur, Top_Inset_Front => 0.02);
      Meshes.Box (-0.025, 0.025, -0.01, 0.03, -0.2, -0.15, Mat_Dark);
      Meshes.Finish (Bird_Body);
      Meshes.Start;
      Meshes.Quad ((0.0, 0.0, -0.08), (0.32, 0.0, -0.04), (0.32, 0.0, 0.06), (0.0, 0.0, 0.08), Mat_Fur);
      Meshes.Quad ((0.0, 0.0, 0.08), (0.32, 0.0, 0.06), (0.32, 0.0, -0.04), (0.0, 0.0, -0.08), Mat_Fur);
      Meshes.Finish (Wing_M);
      --  the aviary: iron posts round an oval, and its domed roof of bars
      Meshes.Start;
      for K in 0 .. Segs - 1 loop
         declare
            P : constant Vec3 := E (K, 0.0, 1.0);
         begin
            Meshes.Box (P.X - 0.06, P.X + 0.06, 0.0, Aviary_H * 0.6, P.Z - 0.06, P.Z + 0.06, Mat_Iron);
            --  the fine bars between, a mesh you can see through
            for J in 1 .. 3 loop
               declare
                  F : constant Float := Float (J) / 4.0;
                  Q : constant Vec3 := P + F * (E (K + 1, 0.0, 1.0) - P);
               begin
                  Meshes.Box (Q.X - 0.015, Q.X + 0.015, 0.0, Aviary_H * 0.6, Q.Z - 0.015, Q.Z + 0.015, Mat_Iron);
               end;
            end loop;
         end;
         for Ring in 0 .. 4 loop
            declare
               U  : constant Float := Float (Ring) / 5.0;
               S0 : constant Float := Cos (U * Pi / 2.0);
               Y0 : constant Float := Aviary_H * (0.6 + 0.4 * Sin (U * Pi / 2.0));
               U1 : constant Float := Float (Ring + 1) / 5.0;
               S1 : constant Float := Cos (U1 * Pi / 2.0);
               Y1 : constant Float := Aviary_H * (0.6 + 0.4 * Sin (U1 * Pi / 2.0));
               A  : constant Vec3 := E (K, Y0, S0);
               B  : constant Vec3 := E (K + 1, Y0, S0);
               C  : constant Vec3 := E (K, Y1, S1);
            begin
               --  a ring bar and a rib bar
               if Ring > 0 then
                  Bar (A, B, 0.03);
               end if;
               if K mod 4 = 0 then
                  Meshes.Quad (A + Vec3'(-0.04, 0.0, 0.0), A + Vec3'(0.04, 0.0, 0.0),
                               C + Vec3'(0.04, 0.0, 0.0), C + Vec3'(-0.04, 0.0, 0.0), Mat_Iron);
                  Meshes.Quad (C + Vec3'(-0.04, 0.0, 0.0), C + Vec3'(0.04, 0.0, 0.0),
                               A + Vec3'(0.04, 0.0, 0.0), A + Vec3'(-0.04, 0.0, 0.0), Mat_Iron);
               end if;
            end;
         end loop;
      end loop;
      for K in 0 .. Segs - 1 loop   --  the ring along the top of the wall
         declare
            A : constant Vec3 := E (K, Aviary_H * 0.6, 1.0);
            B : constant Vec3 := E (K + 1, Aviary_H * 0.6, 1.0);
         begin
            Bar (A, B, 0.06);
            Bar (E (K, 0.15, 1.0), E (K + 1, 0.15, 1.0), 0.05);
         end;
      end loop;
      Meshes.Finish (Cage_M);
      --  the pandas' logs: two posts and a long log between, at 2 m
      Meshes.Start;
      Meshes.Box (-3.0, -2.7, 0.0, 2.3, -0.15, 0.15, Mat_Wood);
      Meshes.Box (2.7, 3.0, 0.0, 2.3, -0.15, 0.15, Mat_Wood);
      Meshes.Box (-3.3, 3.3, 1.9, 2.1, -0.12, 0.12, Mat_Wood);
      Meshes.Box (-0.5, 1.6, 2.0, 2.2, 0.15, 1.1, Mat_Wood);   --  a platform beside it, to sleep on
      Meshes.Box (-1.4, -1.25, 0.0, 1.95, -0.1, 0.1, Mat_Wood);
      Meshes.Finish (Logs_M);
      Built := True;
   end Build;

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Vec3) is
      pragma Unreferenced (Skin, Legs, Cam);
      function Ground (X, Z : Float) return Float renames Terrain.Height;
   begin
      if not Near_Now or else not Started then
         return;
      end if;
      if not Built then
         Build;
      end if;
      --  the wallabies, grey-brown; up in a hop
      Shaders.Set (Paint, Vec3'(0.48, 0.40, 0.32));
      for W of Wallabies loop
         declare
            P : Vec3 := W.P;
            Up : constant Float := (if W.T >= 0.0 then 0.35 * 4.0 * W.T * (1.0 - W.T) else 0.0);
         begin
            P.Y := Ground (P.X, P.Z) + Up;
            Shaders.Set (Model, Translation (P) * Rotation_Y (-W.Yaw)
                         * Rotation_X ((if W.T >= 0.0 then -0.5 else 0.0)) * Scale (1.6));
            Meshes.Draw (Wallaby_M);
         end;
      end loop;
      --  the red pandas, one asleep on the platform, one along the log
      declare
         Base : constant Vec3 := (Panda_X, Ground (Panda_X, Panda_Z), Panda_Z);
         S : constant Float := Sin (0.25 * Panda_Walk);
         X : constant Float := 2.3 * S;
         Going : constant Float := (if Cos (0.25 * Panda_Walk) >= 0.0 then Pi / 2.0 else -Pi / 2.0);
      begin
         Shaders.Set (Model, Translation (Base));
         Meshes.Draw (Logs_M);
         Shaders.Set (Paint, Vec3'(0.62, 0.24, 0.10));
         Shaders.Set (Model, Translation (Base + Vec3'(0.6, 2.2, 0.55)) * Rotation_Y (0.6));
         Meshes.Draw (Curled_M);
         Shaders.Set (Model, Translation (Base + Vec3'(1.1, 2.2, 0.75)) * Rotation_Y (2.4) * Scale (0.9));
         Meshes.Draw (Curled_M);
         if not Night_Now then
            Shaders.Set (Model, Translation (Base + Vec3'(X, 2.1, 0.0)) * Rotation_Y (-Going));
            Meshes.Draw (Panda_M);
         end if;
      end;
      --  the aviary and its birds
      declare
         Base : constant Vec3 := (Aviary_X, Ground (Aviary_X, Aviary_Z), Aviary_Z);
      begin
         Shaders.Set (Model, Translation (Base));
         Meshes.Draw (Cage_M);
         for B of Birds loop
            declare
               P : constant Vec3 := Base + Vec3'(B.R * 1.4 * Cos (B.A), B.H, B.R * 0.9 * Sin (B.A));
               --  flying round: heading along the circle
               Head : constant Float := Arctan (-Sin (B.A) * B.W * 1.4, -(Cos (B.A) * B.W * 0.9)) ;
               M : constant Mat4 := Translation (P) * Rotation_Y (-Head);
               F : constant Float := 0.7 * Sin (B.Flap);
            begin
               Shaders.Set (Paint, (if B.Dark then Vec3'(0.12, 0.12, 0.14) else Vec3'(0.85, 0.84, 0.80)));
               Shaders.Set (Model, M);
               Meshes.Draw (Bird_Body);
               Shaders.Set (Model, M * Translation ((0.04, 0.0, 0.0)) * Rotation_Z (F));
               Meshes.Draw (Wing_M);
               Shaders.Set (Model, M * Translation ((-0.04, 0.0, 0.0)) * Rotation_Y (Pi) * Rotation_Z (F));
               Meshes.Draw (Wing_M);
            end;
         end loop;
      end;
      Shaders.Set (Model, Identity);
   end Draw;

end Menagerie;
