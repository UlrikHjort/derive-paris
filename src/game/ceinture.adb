--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT

with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Numerics.Elementary_Functions;
with Ada.Text_IO;
with Ceinture_Stations;
with Geo;

package body Ceinture is

   use Ada.Numerics.Elementary_Functions;

   type Point is record
      X, Y, Z : Float;
      Flag    : Natural;
   end record;
   package Point_Vectors is new Ada.Containers.Vectors (Positive, Point);

   type Line is record
      Pts : Point_Vectors.Vector;
      X0, X1, Z0, Z1 : Float := 0.0;   --  round it
   end record;
   package Line_Vectors is new Ada.Containers.Vectors (Positive, Line);
   Lines : Line_Vectors.Vector;

   function Loaded return Boolean is (not Lines.Is_Empty);

   procedure Load (Dir : String) is
      use Ada.Directories;
      Search : Search_Type;
      E      : Directory_Entry_Type;
   begin
      Lines.Clear;
      if not Exists (Dir) then
         return;
      end if;
      Start_Search (Search, Dir, "ceinture_*.txt");
      while More_Entries (Search) loop
         Get_Next_Entry (Search, E);
         declare
            F : Ada.Text_IO.File_Type;
            L : Line;
         begin
            Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Full_Name (E));
            Ada.Text_IO.Skip_Line (F);   --  "ceinture"
            while not Ada.Text_IO.End_Of_File (F) loop
               declare
                  S : constant String := Ada.Text_IO.Get_Line (F);
                  V : array (1 .. 4) of Float := (others => 0.0);
                  K : Natural := 0;
                  First : Positive := S'First;
               begin
                  for I in S'First .. S'Last + 1 loop
                     if I > S'Last or else S (I) = ' ' then
                        if I > First and then K < 4 then
                           K := K + 1;
                           V (K) := Float'Value (S (First .. I - 1));
                        end if;
                        First := I + 1;
                     end if;
                  end loop;
                  if K = 4 then
                     L.Pts.Append ((V (1), V (2), V (3), Natural (V (4))));
                  end if;
               end;
            end loop;
            Ada.Text_IO.Close (F);
            if Natural (L.Pts.Length) >= 2 then
               L.X0 := Float'Last;
               L.X1 := Float'First;
               L.Z0 := Float'Last;
               L.Z1 := Float'First;
               for P of L.Pts loop
                  L.X0 := Float'Min (L.X0, P.X);
                  L.X1 := Float'Max (L.X1, P.X);
                  L.Z0 := Float'Min (L.Z0, P.Z);
                  L.Z1 := Float'Max (L.Z1, P.Z);
               end loop;
               Lines.Append (L);
            end if;
         exception
            when others =>
               if Ada.Text_IO.Is_Open (F) then
                  Ada.Text_IO.Close (F);
               end if;
         end;
      end loop;
      End_Search (Search);
   end Load;

   procedure Nearest (X, Z : Float; Reach : Float;
                      Found  : out Boolean;
                      Bed    : out Float;
                      Across : out Float;
                      Tunnel : out Boolean;
                      DX, DZ : out Float;
                      PX, PZ : out Float) is
      Best : Float := Reach * Reach;
   begin
      Found := False;
      Bed := 0.0;
      Across := 0.0;
      Tunnel := False;
      DX := 1.0;
      DZ := 0.0;
      PX := X;
      PZ := Z;
      for L of Lines loop
         if X >= L.X0 - Reach and then X <= L.X1 + Reach
           and then Z >= L.Z0 - Reach and then Z <= L.Z1 + Reach
         then
            for I in L.Pts.First_Index .. L.Pts.Last_Index - 1 loop
               declare
                  A : Point renames L.Pts (I);
                  B : Point renames L.Pts (I + 1);
                  EX : constant Float := B.X - A.X;
                  EZ : constant Float := B.Z - A.Z;
                  L2 : constant Float := Float'Max (1.0E-6, EX * EX + EZ * EZ);
                  T  : constant Float :=
                    Float'Max (0.0, Float'Min (1.0, ((X - A.X) * EX + (Z - A.Z) * EZ) / L2));
                  QX : constant Float := A.X + T * EX - X;
                  QZ : constant Float := A.Z + T * EZ - Z;
                  D2 : constant Float := QX * QX + QZ * QZ;
               begin
                  if D2 < Best then
                     Best := D2;
                     Found := True;
                     Bed := A.Y + T * (B.Y - A.Y);
                     Across := Sqrt (D2);
                     --  (a piece going in: the mouth is its open end)
                     Tunnel := A.Flag = 1 or else B.Flag = 1;
                     DX := EX / Sqrt (L2);
                     DZ := EZ / Sqrt (L2);
                     PX := X + QX;
                     PZ := Z + QZ;
                  end if;
               end;
            end loop;
         end if;
      end loop;
   end Nearest;

   function Bed_At (X, Z : Float; Default : Float) return Float is
      Found, Tun : Boolean;
      Bed, Across, DX, DZ, PX, PZ : Float;
   begin
      Nearest (X, Z, 6.0, Found, Bed, Across, Tun, DX, DZ, PX, PZ);
      return (if Found then Bed else Default);
   end Bed_At;

   function Station_Near (X, Z : Float; Reach : Float := 90.0) return Natural is
      use Ceinture_Stations;
   begin
      for I in Stations'Range loop
         declare
            SX, SZ : Long_Float;
         begin
            Geo.To_Local (Stations (I).Lat, Stations (I).Lon, SX, SZ);
            if (Float (SX) - X) ** 2 + (Float (SZ) - Z) ** 2 < Reach * Reach then
               return I;
            end if;
         end;
      end loop;
      return 0;
   end Station_Near;

end Ceinture;
