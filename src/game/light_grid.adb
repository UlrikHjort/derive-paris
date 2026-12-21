--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT

with Ada.Numerics.Elementary_Functions;
with Interfaces.C;
with GL; use GL;

package body Light_Grid is

   type Natural_Array is array (1 .. Slots) of Natural;
   type Float_Array is array (1 .. Slots) of Float;

   Per   : constant := Slots / 4;          --  texels to a list, four slots to a texel
   Tex_W : constant := Cells * Per;        --  16 lists to a row
   Tex_H : constant := Cells + Bins / Cells;
   type Byte_Array is array (Natural range <>) of aliased Interfaces.Unsigned_8;
   Data : Byte_Array (0 .. Tex_W * Tex_H * 4 - 1);

   --  A list being made: the lamps, nearest first
   type List is record
      Ids  : Natural_Array := (others => 0);
      Dist : Float_Array := (others => Float'Last);
      N    : Natural := 0;
   end record;

   procedure Add (L : in out List; Id : Positive; D : Float) is
      K : Positive;
   begin
      if L.N < Slots or else D < L.Dist (Slots) then
         L.N := Natural'Min (Slots, L.N + 1);
         K := L.N;
         while K > 1 and then L.Dist (K - 1) > D loop
            L.Dist (K) := L.Dist (K - 1);
            L.Ids (K) := L.Ids (K - 1);
            K := K - 1;
         end loop;
         L.Dist (K) := D;
         L.Ids (K) := Id;
      end if;
   end Add;

   --  list number I (0 .. 255 the grid's cells, 256 .. the directions)
   procedure Store (I : Natural; L : List) is
      Row : constant Natural := I / Cells;
      Col : constant Natural := I mod Cells;
   begin
      for S in 1 .. L.N loop
         Data ((Row * Tex_W + Col * Per) * 4 + S - 1) := Interfaces.Unsigned_8 (L.Ids (S));
      end loop;
   end Store;
   Tex  : aliased GLuint := 0;

   procedure Update (Lights : World.Light_Data; Count : Natural;
                     Cam_X, Cam_Z : Float; Wet : Boolean;
                     Grid_Loc : GL.GLint; Unit : Natural)
   is
      use type Interfaces.C.unsigned;
      subtype CF is Interfaces.C.C_float;
      Reach  : constant Float := (if Wet then Wet_Reach else Dry_Reach);
      X0, Z0 : Float := Float'Last;
      X1, Z1 : Float := Float'First;
      Size, Cell : Float;
   begin
      for I in 0 .. Count - 1 loop
         X0 := Float'Min (X0, Lights (4 * I));
         X1 := Float'Max (X1, Lights (4 * I));
         Z0 := Float'Min (Z0, Lights (4 * I + 2));
         Z1 := Float'Max (Z1, Lights (4 * I + 2));
      end loop;
      if Count = 0 then
         X0 := 0.0; X1 := 0.0; Z0 := 0.0; Z1 := 0.0;
      end if;
      --  a square over the lamps and as far as they light
      X0 := X0 - Reach;
      Z0 := Z0 - Reach;
      Size := Float'Max (Float'Max (X1 - X0, Z1 - Z0) + Reach, 4.0 * Float (Cells));
      Cell := Size / Float (Cells);

      Data := (others => 0);
      for CZ in 0 .. Cells - 1 loop
         for CX in 0 .. Cells - 1 loop
            declare
               Lo_X : constant Float := X0 + Float (CX) * Cell;
               Lo_Z : constant Float := Z0 + Float (CZ) * Cell;
               Mid_X : constant Float := Lo_X + 0.5 * Cell;
               Mid_Z : constant Float := Lo_Z + 0.5 * Cell;
               L : List;
            begin
               for I in 0 .. Count - 1 loop
                  declare
                     LX : constant Float := Lights (4 * I);
                     LZ : constant Float := Lights (4 * I + 2);
                     --  from the lamp to the nearest point of the cell
                     DX : constant Float := LX - Float'Max (Lo_X, Float'Min (LX, Lo_X + Cell));
                     DZ : constant Float := LZ - Float'Max (Lo_Z, Float'Min (LZ, Lo_Z + Cell));
                  begin
                     if DX * DX + DZ * DZ < Reach * Reach then
                        --  (nearest its middle first)
                        Add (L, I + 1, (LX - Mid_X) ** 2 + (LZ - Mid_Z) ** 2);
                     end if;
                  end;
               end loop;
               Store (CZ * Cells + CX, L);
            end;
         end loop;
      end loop;

      --  The directions round the camera: a lamp in the bins within 0.02
      --  radians of its bearing (as near as the shader looks), the nearest
      --  first
      declare
         Dirs : array (0 .. Bins - 1) of List;
         Bin_Width : constant Float := 2.0 * Ada.Numerics.Pi / Float (Bins);
      begin
         for I in 0 .. Count - 1 loop
            declare
               DX : constant Float := Lights (4 * I) - Cam_X;
               DZ : constant Float := Lights (4 * I + 2) - Cam_Z;
               B  : Float;
            begin
               if DX * DX + DZ * DZ > 0.01 then
                  B := Ada.Numerics.Elementary_Functions.Arctan (DZ, DX);
                  for K in Integer (Float'Floor ((B - 0.021) / Bin_Width))
                        .. Integer (Float'Floor ((B + 0.021) / Bin_Width))
                  loop
                     Add (Dirs (K mod Bins), I + 1, DX * DX + DZ * DZ);
                  end loop;
               end if;
            end;
         end loop;
         for K in Dirs'Range loop
            Store (Bins + K, Dirs (K));
         end loop;
      end;

      glActiveTexture (GL_TEXTURE0 + GLenum (Unit));
      if Tex = 0 then
         glGenTextures (1, Tex'Address);
         glBindTexture (GL_TEXTURE_2D, Tex);
         glTexParameteri (GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
         glTexParameteri (GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
         glTexParameteri (GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
         glTexParameteri (GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
         glTexImage2D (GL_TEXTURE_2D, 0, GL_RGBA8, Tex_W, Tex_H, 0, GL_RGBA, GL_UNSIGNED_BYTE,
                       Data'Address);
      else
         glBindTexture (GL_TEXTURE_2D, Tex);
         glTexSubImage2D (GL_TEXTURE_2D, 0, 0, 0, Tex_W, Tex_H, GL_RGBA, GL_UNSIGNED_BYTE,
                          Data'Address);
      end if;
      glActiveTexture (GL_TEXTURE0);
      glUniform4f (Grid_Loc, CF (X0), CF (Z0), CF (1.0 / Cell), CF (Cells));
   end Update;

end Light_Grid;
