--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;

with Math3D;
with Meshes;
with Shaders;
with Terrain;

package body Serres is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;

   Pi : constant := Ada.Numerics.Pi;
   type Float_Array is array (Positive range <>) of Float;

   --  In the garden: the door in the middle of the north side
   Door_X : constant Float := (2.35765 - 2.3522) * 73_260.0;
   Door_Z : constant Float := -(48.84346 - 48.8566) * 111_320.0;

   --  Inside, from the middle: 50 m east to west, 24 m north to south,
   --  the door in the north wall
   Half_X : constant := 25.0;
   Half_Z : constant := 12.0;
   Wall_H : constant := 9.0;
   Vault_H : constant := 8.0;   --  the vault's rise above the walls
   Pool_X0 : constant := 8.0;
   Pool_X1 : constant := 17.0;
   Pool_Z0 : constant := 3.0;
   Pool_Z1 : constant := 9.0;

   Mat_Earth : constant := 13.0;
   Mat_Plank : constant := 60.0;
   Mat_Pane  : constant := 47.0;
   Mat_Iron  : constant := 53.0;   --  the frames, painted white
   Mat_Rock  : constant := 52.0;
   Mat_Water : constant := 16.0;
   Mat_Bush  : constant := 56.0;
   Mat_Leaf  : constant := 30.0;   --  uCarColor, matt
   Mat_Gloss : constant := 54.0;   --  uCarColor, glossy
   Mat_Trunk : constant := 13.0;

   Origin : Vec3 := (0.0, 0.0, 0.0);
   Hall, Leaves_A, Leaves_B : Meshes.Mesh;
   Built, Need_Build : Boolean := False;
   Haze  : Float := 0.02;
   Damp  : constant := 0.011;   --  the haze of the wet air, once the lens is clear
   Fall_T : Float := 0.0;

   function At_Door (X, Z : Float) return Boolean is
     ((X - Door_X) ** 2 + (Z - Door_Z) ** 2 < 6.0 ** 2);

   function Open (Hour : Float) return Boolean is (Hour >= 10.0 and then Hour < 17.0);

   function G (X, Y, Z : Float) return Vec3 is (Origin + Vec3'(X, Y, Z));

   procedure Enter (From_X, From_Z : Float; Cold : Boolean) is
      pragma Unreferenced (From_X, From_Z);
   begin
      Origin := (Door_X, Terrain.Height (Door_X, Door_Z) - 120.0, Door_Z + Half_Z);
      Need_Build := True;
      --  from the cold, the lens mists over at once
      Haze := (if Cold then 0.55 else 0.12);
   end Enter;

   procedure Entrance (X, Z, Yaw : out Float) is
   begin
      X := Origin.X;
      Z := Origin.Z - Half_Z + 1.5;
      Yaw := Pi;   --  facing south, into the glasshouse
   end Entrance;

   procedure Way_Out (X, Z, Yaw : out Float) is
   begin
      X := Door_X;
      Z := Door_Z - 4.0;
      Yaw := 0.0;
   end Way_Out;

   function Floor_Y return Float is (Origin.Y);

   function In_Pool (LX, LZ : Float) return Boolean is
     (LX > Pool_X0 - 0.3 and then LX < Pool_X1 + 0.3 and then LZ > Pool_Z0 - 0.3 and then LZ < Pool_Z1 + 3.0);

   procedure Keep_Inside (X, Z : in out Float) is
      M : constant := 0.5;
      LX : Float := Float'Max (-Half_X + M, Float'Min (Half_X - M, X - Origin.X));
      LZ : Float := Float'Max (-Half_Z + M, Float'Min (Half_Z - M, Z - Origin.Z));
   begin
      --  not into the pool (or the rocks behind it)
      if In_Pool (LX, LZ) then
         declare
            D_W : constant Float := LX - (Pool_X0 - 0.3);
            D_E : constant Float := (Pool_X1 + 0.3) - LX;
            D_N : constant Float := LZ - (Pool_Z0 - 0.3);
            Least : constant Float := Float'Min (D_W, Float'Min (D_E, D_N));
         begin
            if Least = D_N then
               LZ := Pool_Z0 - 0.3;
            elsif Least = D_W then
               LX := Pool_X0 - 0.3;
            else
               LX := Pool_X1 + 0.3;
            end if;
         end;
      end if;
      X := Origin.X + LX;
      Z := Origin.Z + LZ;
   end Keep_Inside;

   function At_Exit (X, Z : Float) return Boolean is
     (Z - Origin.Z < -Half_Z + 0.8 and then abs (X - Origin.X) < 2.0);

   procedure Update (Dt : Float; X, Z : Float) is
      pragma Unreferenced (X, Z);
   begin
      --  the lens warms and clears
      Haze := Damp + (Haze - Damp) * Exp (-Dt / 4.5);
      Fall_T := Fall_T + Dt;
   end Update;

   function Fog return Float is (Haze);

   function Caption (X, Z, Yaw : Float) return String is
      type Sight is record
         X, Z : Float;
         Reach : Float;
      end record;
      Sights : constant array (1 .. 4) of Sight :=
        ((12.5, 9.5, 14.0), (-14.0, -4.0, 9.0), (6.0, -6.0, 8.0), (0.0, -Half_Z, 6.0));
      Best : Natural := 0;
      Best_A : Float := 0.4;
      LX : constant Float := X - Origin.X;
      LZ : constant Float := Z - Origin.Z;
   begin
      if Haze > 0.15 then
         return "The lens mists up in the warm wet air: it clears in a moment";
      end if;
      for I in Sights'Range loop
         declare
            DX : constant Float := Sights (I).X - LX;
            DZ : constant Float := Sights (I).Z - LZ;
            D  : constant Float := Sqrt (DX * DX + DZ * DZ);
            A  : Float;
         begin
            if D > 1.0 and then D < Sights (I).Reach then
               A := abs (Arctan (DX, -DZ) - Yaw);
               while A > Pi loop
                  A := abs (A - 2.0 * Pi);
               end loop;
               if A < Best_A then
                  Best_A := A;
                  Best := I;
               end if;
            end if;
         end;
      end loop;
      case Best is
         when 1 => return "The waterfall, down the rocks into the pool";
         when 2 => return "Palms and tree ferns: the glasshouse of the tropical rainforest,"
                     & " warm and wet the year round";
         when 3 => return "Banana plants, their great leaves torn by their own weight";
         when 4 => return "The door, out into the Jardin des Plantes";
         when others => return "";
      end case;
   end Caption;

   function Heading return String is ("In the Grandes Serres");
   function Arrival return String is
     ("The Grandes Serres: the Jardin d'hiver of 1937, now the glasshouse of the tropical rainforest");
   function Leaving return String is ("Out into the Jardin des Plantes");

   ---------------------------------------------------------------------------
   --  Building it
   ---------------------------------------------------------------------------

   type U32 is mod 2 ** 32;
   Seed : U32 := 12345;
   function Rnd return Float is
   begin
      Seed := Seed * 1103515245 + 12345;
      return Float (Seed / 256) / 16777216.0;
   end Rnd;

   procedure Two (A, B, C, D : Vec3; Mat : Float) is
   begin
      Meshes.Quad (A, B, C, D, Mat);
      Meshes.Quad (D, C, B, A, Mat);
   end Two;

   procedure Block (X0, X1, Y0, Y1, Z0, Z1 : Float; Mat : Float) is
   begin
      Meshes.Box (Origin.X + X0, Origin.X + X1, Origin.Y + Y0, Origin.Y + Y1,
                  Origin.Z + Z0, Origin.Z + Z1, Mat);
   end Block;

   --  The vault's section: from the north wall over to the south one
   Arcs : constant := 12;
   function Vault (K : Natural; X : Float) return Vec3 is
      T : constant Float := Pi * Float (K) / Float (Arcs);
   begin
      return G (X, Wall_H + Vault_H * Sin (T), -Half_Z * Cos (T));
   end Vault;

   --  a leaf: from its base B, out along Dir (horizontal), Length long,
   --  rising by Lift at its middle and drooping by Droop at its tip
   procedure Leaf (B : Vec3; Dir : Float; Length, Width, Lift, Droop : Float; Mat : Float) is
      F : constant Vec3 := (Sin (Dir), 0.0, -Cos (Dir));
      S : constant Vec3 := (Cos (Dir), 0.0, Sin (Dir));
      P1 : constant Vec3 := B + (0.5 * Length) * F + Vec3'(0.0, Lift, 0.0);
      P2 : constant Vec3 := B + Length * F + Vec3'(0.0, Lift - Droop, 0.0);
      W  : constant Vec3 := (0.5 * Width) * S;
   begin
      Two (B - 0.3 * W, B + 0.3 * W, P1 + W, P1 - W, Mat);
      Two (P1 - W, P1 + W, P2 + 0.1 * W, P2 - 0.1 * W, Mat);
   end Leaf;

   procedure Palm (X, Z, H : Float) is
      Top : constant Vec3 := G (X, H, Z);
   begin
      Block (X - 0.22, X + 0.22, 0.0, H, Z - 0.22, Z + 0.22, Mat_Trunk);
      for K in 0 .. 10 loop
         Leaf (Top, 2.0 * Pi * Float (K) / 11.0 + Rnd, 3.0 + 1.2 * Rnd, 0.9, 0.5, 1.8 + Rnd,
               (if K mod 2 = 0 then Mat_Gloss else Mat_Leaf));
      end loop;
   end Palm;

   procedure Banana (X, Z : Float) is
      H : constant Float := 1.4 + 0.8 * Rnd;
      Top : constant Vec3 := G (X, H, Z);
   begin
      Block (X - 0.15, X + 0.15, 0.0, H, Z - 0.15, Z + 0.15, Mat_Bush);
      for K in 0 .. 6 loop
         Leaf (Top, 2.0 * Pi * Float (K) / 7.0 + Rnd, 2.0 + 0.6 * Rnd, 0.7, 0.9, 0.7, Mat_Gloss);
      end loop;
   end Banana;

   procedure Fern (X, Z : Float) is
      H : constant Float := 2.2 + 1.5 * Rnd;
      Top : constant Vec3 := G (X, H, Z);
   begin
      Block (X - 0.16, X + 0.16, 0.0, H, Z - 0.16, Z + 0.16, Mat_Trunk);
      for K in 0 .. 12 loop
         Leaf (Top, 2.0 * Pi * Float (K) / 13.0, 1.8 + 0.4 * Rnd, 0.45, 0.3, 0.9, Mat_Leaf);
      end loop;
   end Fern;

   --  on the path (from the door to the middle, and across) nothing grows
   function Free (X, Z : Float) return Boolean is
     (abs Z < 2.0 or else (abs X < 2.0 and then Z < 0.0)
      or else (X > Pool_X0 - 1.5 and then X < Pool_X1 + 1.5 and then Z > Pool_Z0 - 1.5));

   procedure Build is
      X : Float;
   begin
      Seed := 12345;
      Meshes.Start;
      --  the earth, and the boardwalk on it
      Meshes.Quad (G (-Half_X, 0.0, Half_Z), G (Half_X, 0.0, Half_Z), G (Half_X, 0.0, -Half_Z),
                   G (-Half_X, 0.0, -Half_Z), Mat_Earth);
      Block (-Half_X + 1.0, Half_X - 1.0, 0.0, 0.08, -1.3, 1.3, Mat_Plank);
      Block (-1.3, 1.3, 0.0, 0.08, -Half_Z, -1.3, Mat_Plank);
      --  the walls: panes in white iron frames
      for SZ of Float_Array'(-1.0, 1.0) loop
         Two (G (-Half_X, 0.0, SZ * Half_Z), G (Half_X, 0.0, SZ * Half_Z), G (Half_X, Wall_H, SZ * Half_Z),
              G (-Half_X, Wall_H, SZ * Half_Z), Mat_Pane);
      end loop;
      for SX of Float_Array'(-1.0, 1.0) loop
         Two (G (SX * Half_X, 0.0, -Half_Z), G (SX * Half_X, 0.0, Half_Z), G (SX * Half_X, Wall_H, Half_Z),
              G (SX * Half_X, Wall_H, -Half_Z), Mat_Pane);
         --  and the vault's ends, closed with glass
         for K in 0 .. Arcs - 1 loop
            Two (G (SX * Half_X, Wall_H, 0.0), Vault (K, SX * Half_X), Vault (K + 1, SX * Half_X),
                 G (SX * Half_X, Wall_H, 0.0), Mat_Pane);
         end loop;
      end loop;
      X := -Half_X;
      while X <= Half_X loop
         for SZ of Float_Array'(-1.0, 1.0) loop
            Block (X - 0.06, X + 0.06, 0.0, Wall_H, SZ * Half_Z - 0.06, SZ * Half_Z + 0.06, Mat_Iron);
         end loop;
         --  the vault's ribs
         for K in 0 .. Arcs - 1 loop
            declare
               A : constant Vec3 := Vault (K, X);
               B : constant Vec3 := Vault (K + 1, X);
            begin
               Two (A + Vec3'(-0.07, -0.1, 0.0), A + Vec3'(0.07, -0.1, 0.0),
                    B + Vec3'(0.07, -0.1, 0.0), B + Vec3'(-0.07, -0.1, 0.0), Mat_Iron);
            end;
         end loop;
         X := X + 2.5;
      end loop;
      for Y of Float_Array'(0.6, 3.0, 6.0, Wall_H) loop
         for SZ of Float_Array'(-1.0, 1.0) loop
            Block (-Half_X, Half_X, Y - 0.06, Y + 0.06, SZ * Half_Z - 0.07, SZ * Half_Z + 0.07, Mat_Iron);
         end loop;
         for SX of Float_Array'(-1.0, 1.0) loop
            Block (SX * Half_X - 0.07, SX * Half_X + 0.07, Y - 0.06, Y + 0.06, -Half_Z, Half_Z, Mat_Iron);
         end loop;
      end loop;
      --  the vault's panes
      for K in 0 .. Arcs - 1 loop
         Two (Vault (K, -Half_X), Vault (K, Half_X), Vault (K + 1, Half_X), Vault (K + 1, -Half_X), Mat_Pane);
      end loop;
      --  the door (dark, an opening into the garden)
      Two (G (-1.2, 0.0, -Half_Z + 0.03), G (1.2, 0.0, -Half_Z + 0.03), G (1.2, 3.0, -Half_Z + 0.03),
           G (-1.2, 3.0, -Half_Z + 0.03), 17.0);
      --  the pool, rimmed with stones, and the rocks of the waterfall
      Meshes.Quad (G (Pool_X0, 0.12, Pool_Z1), G (Pool_X1, 0.12, Pool_Z1), G (Pool_X1, 0.12, Pool_Z0),
                   G (Pool_X0, 0.12, Pool_Z0), Mat_Water);
      Block (Pool_X0 - 0.3, Pool_X1 + 0.3, 0.0, 0.3, Pool_Z0 - 0.3, Pool_Z0, Mat_Rock);
      Block (Pool_X0 - 0.3, Pool_X0, 0.0, 0.3, Pool_Z0, Pool_Z1, Mat_Rock);
      Block (Pool_X1, Pool_X1 + 0.3, 0.0, 0.3, Pool_Z0, Pool_Z1, Mat_Rock);
      Block (Pool_X0 - 0.3, Pool_X1 + 0.3, 0.0, 1.2, Pool_Z1, Pool_Z1 + 1.0, Mat_Rock);
      Block (Pool_X0 + 1.5, Pool_X1 - 1.0, 0.0, 3.0, Pool_Z1 + 0.5, Pool_Z1 + 2.5, Mat_Rock);
      Block (Pool_X0 + 3.0, Pool_X1 - 3.0, 0.0, 5.0, Pool_Z1 + 1.5, Pool_Z1 + 3.0, Mat_Rock);
      --  the undergrowth
      for K in 1 .. 140 loop
         declare
            PX : constant Float := -Half_X + 1.0 + (2.0 * Half_X - 2.0) * Rnd;
            PZ : constant Float := -Half_Z + 1.0 + (2.0 * Half_Z - 2.0) * Rnd;
            S  : constant Float := 0.3 + 0.5 * Rnd;
         begin
            if not Free (PX, PZ) then
               Block (PX - S, PX + S, 0.0, 0.4 + 1.0 * Rnd, PZ - S, PZ + S, Mat_Bush);
            end if;
         end;
      end loop;
      Meshes.Finish (Hall);

      --  the plants: the dark glossy leaves and the matt light ones are
      --  drawn in two colours
      Meshes.Start;
      for K in 1 .. 90 loop
         declare
            PX : constant Float := -Half_X + 2.0 + (2.0 * Half_X - 4.0) * Rnd;
            PZ : constant Float := -Half_Z + 2.0 + (2.0 * Half_Z - 4.0) * Rnd;
            Kind : constant Float := Rnd;
         begin
            if not Free (PX, PZ) then
               if Kind < 0.25 then
                  Palm (PX, PZ, 6.0 + 7.0 * Rnd);
               elsif Kind < 0.6 then
                  Banana (PX, PZ);
               else
                  Fern (PX, PZ);
               end if;
            end if;
         end;
      end loop;
      Meshes.Finish (Leaves_A);
      --  the fall of water, a sheet down the rocks
      Meshes.Start;
      Two (G (Pool_X0 + 4.0, 5.0, Pool_Z1 + 1.45), G (Pool_X0 + 5.0, 5.0, Pool_Z1 + 1.45),
           G (Pool_X0 + 5.0, 0.12, Pool_Z1 - 0.1), G (Pool_X0 + 4.0, 0.12, Pool_Z1 - 0.1), Mat_Gloss);
      Meshes.Finish (Leaves_B);
   end Build;

   procedure Draw (Model, Paint, Skin, Gallery : GL.GLint) is
      pragma Unreferenced (Skin);
   begin
      if Need_Build then
         Need_Build := False;
         if Built then
            Meshes.Free (Hall);
            Meshes.Free (Leaves_A);
            Meshes.Free (Leaves_B);
         end if;
         Build;
         Built := True;
      end if;
      if not Built then
         return;
      end if;
      Shaders.Set (Gallery, 1.0);
      Shaders.Set (Model, Identity);
      Meshes.Draw (Hall);
      Shaders.Set (Paint, Vec3'(0.16, 0.42, 0.14));
      Meshes.Draw (Leaves_A);
      Shaders.Set (Paint, Vec3'(0.80, 0.88, 0.92));   --  white water
      Meshes.Draw (Leaves_B);
      Shaders.Set (Gallery, 0.0);
   end Draw;

end Serres;
