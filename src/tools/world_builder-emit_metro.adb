--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The metro up in the open: lines 2 and 6 on their iron viaducts over
--  the boulevards, line 5 over the Seine into Austerlitz, and others at
--  the edges of the city.  Each track (a way of its own in OpenStreetMap)
--  gets its half of the deck, from its partner track out to an iron
--  girder; stone columns carry it; at each end the line goes into a
--  stone block, the mouth of its tunnel.  The platforms up there get a
--  canopy.  And a train line for each track (train_m*.txt), the way the
--  metro runs: on the right, stopping at each station.

separate (World_Builder)
procedure Emit_Metro is
   use Ada.Strings.Unbounded;

   Deck_Over  : constant := 7.0;    --  the rails above the street
   Mouth_Over : constant := 2.5;    --  ... where they go into the tunnel
   Ramp       : constant := 150.0;  --  down to the mouth, from this far off
   Outer      : constant := 2.3;    --  the deck beyond a track, outside
   Lone       : constant := 2.4;    --  each side of a track with no partner
   Span       : constant := 24.0;   --  metres between two columns
   Piece      : constant := 8.0;    --  the deck is built in pieces this long
   Min_Length : constant := 300.0;  --  shorter bits (a bridge over a canal) are left out

   type Way_Pts is record
      Ids  : Id_Vectors.Vector;
      Pts  : Ring;
      Line : Unbounded_String;
      Comp : Positive := 1;
   end record;
   package WP_Vectors is new Ada.Containers.Vectors (Positive, Way_Pts);
   Ways : WP_Vectors.Vector;

   package Id_Count is new Ada.Containers.Hashed_Maps (Osm_Id, Natural, Hash_Id, "=");
   package Id_Way is new Ada.Containers.Hashed_Maps (Osm_Id, Positive, Hash_Id, "=");
   package Id_Pos is new Ada.Containers.Hashed_Maps (Osm_Id, P2, Hash_Id, "=");
   package Id_List is new Ada.Containers.Vectors (Positive, Osm_Id);
   package Id_Links is new Ada.Containers.Hashed_Maps (Osm_Id, Id_List.Vector, Hash_Id, "=", Id_List."=");
   Uses  : Id_Count.Map;
   Where : Id_Pos.Map;
   Links : Id_Links.Map;

   type Long_Array is array (Positive range <>) of Long_Float;
   Comp_Length : Long_Array (1 .. 1000) := (others => 0.0);
   Parent      : array (1 .. 1000) of Positive;

   function Find (I : Positive) return Positive is
      R : Positive := I;
   begin
      while Parent (R) /= R loop
         R := Parent (R);
      end loop;
      return R;
   end Find;

   function Kept (W : Way_Pts) return Boolean is (Comp_Length (W.Comp) >= Min_Length);

   --  The mouths of the tunnels at the lines' ends: where, which way out
   type Mouth is record
      C, Dir : P2;
      N      : Natural := 0;
   end record;
   package Mouth_Vectors is new Ada.Containers.Vectors (Positive, Mouth);
   Mouths : Mouth_Vectors.Vector;

   function Unit (P : P2) return P2 is
      L : constant Long_Float := Sqrt (P.X * P.X + P.Z * P.Z);
   begin
      return (if L > 1.0E-9 then (P.X / L, P.Z / L) else (1.0, 0.0));
   end Unit;

   function Right_Of (T : P2) return P2 is ((-T.Z, T.X));

   --  The street round about, the river counted at the quays' level
   function Base (P : P2) return Long_Float is
      S : Long_Float := 0.0;
   begin
      for I in -1 .. 1 loop
         for J in -1 .. 1 loop
            S := S + Long_Float'Max (-2.0, Terrain.Height (P.X + 50.0 * Long_Float (I),
                                                            P.Z + 50.0 * Long_Float (J)));
         end loop;
      end loop;
      return S / 9.0;
   end Base;

   function Mouth_Distance (P : P2) return Long_Float is
      D : Long_Float := Long_Float'Last;
   begin
      for M of Mouths loop
         D := Long_Float'Min (D, Dist (P, M.C));
      end loop;
      return D;
   end Mouth_Distance;

   --  The rails' height: only from where it is, so that both tracks and
   --  every chunk agree
   function Rail_H (P : P2) return Long_Float is
      F : constant Long_Float := Long_Float'Min (1.0, Mouth_Distance (P) / Ramp);
      S : constant Long_Float := F * F * (3.0 - 2.0 * F);
   begin
      return Base (P) + Mouth_Over + (Deck_Over - Mouth_Over) * S;
   end Rail_H;

   --  The partner track beside P (going along T): how far, to the right
   --  (negative: to the left); False if there is none
   function Partner (K : Positive; P, T : P2; Off : out Long_Float) return Boolean is
      Best : Long_Float := 8.0;
      Found : Boolean := False;
   begin
      Off := 0.0;
      for J in Ways.First_Index .. Ways.Last_Index loop
         if J /= K and then Ways (J).Comp = Ways (K).Comp then
            declare
               R : Ring renames Ways (J).Pts;
            begin
               for I in R.First_Index .. R.Last_Index - 1 loop
                  declare
                     A  : constant P2 := R (I);
                     B  : constant P2 := R (I + 1);
                     AB : constant P2 := B - A;
                     L2 : constant Long_Float := AB.X * AB.X + AB.Z * AB.Z;
                     U  : constant Long_Float :=
                       (if L2 > 1.0E-9 then Long_Float'Max (0.0, Long_Float'Min
                          (1.0, ((P.X - A.X) * AB.X + (P.Z - A.Z) * AB.Z) / L2)) else 0.0);
                     Q  : constant P2 := A + U * AB;
                     D  : constant Long_Float := Dist (P, Q);
                     Par : constant Long_Float :=
                       (if L2 > 1.0E-9 then abs (AB.X * T.X + AB.Z * T.Z) / Sqrt (L2) else 0.0);
                  begin
                     if D >= 1.0 and then D < Best and then Par > 0.9 then
                        Best := D;
                        Found := True;
                        Off := (Q.X - P.X) * Right_Of (T).X + (Q.Z - P.Z) * Right_Of (T).Z;
                     end if;
                  end;
               end loop;
            end;
         end if;
      end loop;
      return Found;
   end Partner;

   function Pt (P : P2; Y : Long_Float) return V3 is ((P.X, Y, P.Z));

   procedure Quad (T : in out Tile_Builder; A, B, C, D : V3; N : V3;
                   U0, U1, V0, V1, Mat, Seed : Long_Float) is
   begin
      Solid_Quad (T, A, B, C, D, N, U0, U1, V0, V1, Mat, Seed);
   end Quad;

   --  A box standing on the ground (absolute heights), its long side along U
   procedure Block (C, U : P2; HU, HV, Y0, Y1, Mat : Long_Float; Collide : Boolean) is
      V : constant P2 := Right_Of (U);
   begin
      if not In_Data (C.X, C.Z) then
         return;
      end if;
      Frustum (Tile_At (C).all, U, V, C, HU, HV, Y0, C, HU, HV, Y1, Mat, 0.5, Caps => True);
      if Collide then
         declare
            P0 : constant P2 := C - HU * U - HV * V;
            P1 : constant P2 := C + HU * U - HV * V;
            P2v : constant P2 := C + HU * U + HV * V;
            P3 : constant P2 := C - HU * U + HV * V;
         begin
            Add_Edge (P0, P1, Y0, Y1);
            Add_Edge (P1, P2v, Y0, Y1);
            Add_Edge (P2v, P3, Y0, Y1);
            Add_Edge (P3, P0, Y0, Y1);
         end;
      end if;
   end Block;

   function Ground_Under (C : P2; R : Long_Float) return Long_Float is
     (Long_Float'Min (Long_Float'Min (Terrain.Height (C.X - R, C.Z - R), Terrain.Height (C.X + R, C.Z - R)),
                      Long_Float'Min (Terrain.Height (C.X - R, C.Z + R), Terrain.Height (C.X + R, C.Z + R))));

   ---------------------------------------------------------------------------
   --  The deck of one track, from S to E (a piece of way K)

   procedure Deck_Piece (K : Positive; S0, E0 : P2; Along : Long_Float) is
      T    : constant P2 := Unit (E0 - S0);
      R    : constant P2 := Right_Of (T);
      S    : constant P2 := S0 - 0.1 * T;   --  (a little over, for the bends)
      E    : constant P2 := E0 + 0.1 * T;
      M    : constant P2 := 0.5 * (S0 + E0);
      Len  : constant Long_Float := Dist (S, E);
      Off  : Long_Float;
      Has  : constant Boolean := Partner (K, M, T, Off);
      --  across the deck, to the right: from A to B; girders at the outer edges
      A    : constant Long_Float := (if not Has then -Lone elsif Off > 0.0 then -Outer else Off / 2.0);
      B    : constant Long_Float := (if not Has then Lone elsif Off > 0.0 then Off / 2.0 else Outer);
      Girder_A : constant Boolean := not Has or else Off > 0.0;
      Girder_B : constant Boolean := not Has or else Off < 0.0;
      Tl   : Tile_Builder renames Tile_At (M).all;
      function H (P : P2) return Long_Float is (Rail_H (P));
      SA : constant P2 := S + A * R;
      SB : constant P2 := S + B * R;
      EA : constant P2 := E + A * R;
      EB : constant P2 := E + B * R;
      Top : constant := -0.05;
      Bot : constant := -0.9;

      --  the girder at lateral offset W, its outside facing Side (+1 right)
      procedure Girder (W, Side : Long_Float) is
         P  : constant P2 := S + W * R;
         Q  : constant P2 := E + W * R;
         Pi : constant P2 := S + (W - Side * 0.25) * R;
         Qi : constant P2 := E + (W - Side * 0.25) * R;
         N  : constant V3 := (Side * R.X, 0.0, Side * R.Z);
         HP : constant Long_Float := H (P);
         HQ : constant Long_Float := H (Q);
      begin
         --  outside, inside, the top edge, the bottom edge
         Quad (Tl, Pt (P, HP - 1.8), Pt (Q, HQ - 1.8), Pt (Q, HQ + 0.7), Pt (P, HP + 0.7), N,
               Along, Along + Len, -1.8, 0.7, Mat_Girder, 0.3);
         Quad (Tl, Pt (Qi, HQ - 1.8), Pt (Pi, HP - 1.8), Pt (Pi, HP + 0.7), Pt (Qi, HQ + 0.7),
               (-N.X, 0.0, -N.Z), Along + Len, Along, -1.8, 0.7, Mat_Girder, 0.3);
         Quad (Tl, Pt (P, HP + 0.7), Pt (Q, HQ + 0.7), Pt (Qi, HQ + 0.7), Pt (Pi, HP + 0.7),
               (0.0, 1.0, 0.0), Along, Along + Len, 0.0, 0.25, Mat_Girder, 0.3);
         Quad (Tl, Pt (Pi, HP - 1.8), Pt (Qi, HQ - 1.8), Pt (Q, HQ - 1.8), Pt (P, HP - 1.8),
               (0.0, -1.0, 0.0), Along, Along + Len, 0.0, 0.25, Mat_Girder, 0.3);
      end Girder;
   begin
      --  the deck: ballast on top, iron beneath
      Quad (Tl, Pt (SA, H (SA) + Top), Pt (SB, H (SB) + Top), Pt (EB, H (EB) + Top), Pt (EA, H (EA) + Top),
            (0.0, 1.0, 0.0), A, B, Along, Along + Len, Mat_Ballast, 0.0);
      Quad (Tl, Pt (EA, H (EA) + Bot), Pt (EB, H (EB) + Bot), Pt (SB, H (SB) + Bot), Pt (SA, H (SA) + Bot),
            (0.0, -1.0, 0.0), A, B, Along + Len, Along, Mat_Girder, 0.6);
      --  the track: sleepers and rails
      declare
         L0 : constant P2 := S - 1.3 * R;
         L1 : constant P2 := S + 1.3 * R;
         L2 : constant P2 := E + 1.3 * R;
         L3 : constant P2 := E - 1.3 * R;
      begin
         Quad (Tl, Pt (L0, H (L0) + Top + 0.04), Pt (L1, H (L1) + Top + 0.04),
               Pt (L2, H (L2) + Top + 0.04), Pt (L3, H (L3) + Top + 0.04),
               (0.0, 1.0, 0.0), -1.3, 1.3, Along, Along + Len, Mat_Ballast, 1.0);
      end;
      if Girder_A then
         Girder (A, -1.0);
      end if;
      if Girder_B then
         Girder (B, 1.0);
      end if;
   end Deck_Piece;

   --  Columns under the outer girder(s), every Span metres
   procedure Columns (K : Positive; P, T : P2) is
      R   : constant P2 := Right_Of (T);
      Off : Long_Float;
      Has : constant Boolean := Partner (K, P, T, Off);

      procedure Column (W : Long_Float) is
         C : constant P2 := P + W * R;
         G : constant Long_Float := Ground_Under (C, 0.4);
         Y1 : constant Long_Float := Rail_H (C) - 1.8;
      begin
         if In_Data (C.X, C.Z) and then Y1 - G > 2.5 and then not In_River (C)
           and then not On_Carriageway (C)
           and then (Building_At (C, 0) < 0 or else Buildings (Building_At (C, 0)).Skip)
         then
            Block (C, T, 0.45, 0.45, G - 0.3, Y1, Mat_Stone, Collide => True);
         end if;
      end Column;
   begin
      if not Has then
         Column (-(Lone - 0.5));
         Column (Lone - 0.5);
      elsif Off > 0.0 then
         Column (-(Outer - 0.5));
      else
         Column (Outer - 0.5);
      end if;
   end Columns;

   ---------------------------------------------------------------------------
   --  The stations

   type Station is record
      C    : P2;
      U    : P2;           --  along the platform
      HU, HV : Long_Float;
      Side : Long_Float;   --  +1: the tracks are to the right of C (along U)
   end record;
   package Station_Vectors is new Ada.Containers.Vectors (Positive, Station);
   Stations : Station_Vectors.Vector;

   --  The nearest kept track: how far, and where
   procedure Nearest_Track (P : P2; D : out Long_Float; Q : out P2) is
   begin
      D := Long_Float'Last;
      Q := P;
      for W of Ways loop
         if Kept (W) then
            for I in W.Pts.First_Index .. W.Pts.Last_Index - 1 loop
               declare
                  A  : constant P2 := W.Pts (I);
                  AB : constant P2 := W.Pts (I + 1) - A;
                  L2 : constant Long_Float := AB.X * AB.X + AB.Z * AB.Z;
                  U  : constant Long_Float :=
                    (if L2 > 1.0E-9 then Long_Float'Max (0.0, Long_Float'Min
                       (1.0, ((P.X - A.X) * AB.X + (P.Z - A.Z) * AB.Z) / L2)) else 0.0);
                  Qq : constant P2 := A + U * AB;
               begin
                  if Dist (P, Qq) < D then
                     D := Dist (P, Qq);
                     Q := Qq;
                  end if;
               end;
            end loop;
         end if;
      end loop;
   end Nearest_Track;

   procedure Find_Stations is
   begin
      for R of Metro_Platforms loop
         declare
            C : P2;
            U, V : P2;
            HU, HV : Long_Float;
            D : Long_Float;
            Q : P2;
            Twice : Boolean := False;
         begin
            Oriented_Box (R, C, U, V, HU, HV);
            Nearest_Track (C, D, Q);
            for S of Stations loop
               if Dist (S.C, C) < 6.0 then
                  Twice := True;
               end if;
            end loop;
            if D < 12.0 and then HU > 15.0 and then HU < 70.0 and then not Twice then
               if HV < 1.0 then
                  --  (a line along its edge or its middle: a platform 3.5 m wide)
                  HV := 1.75;
               end if;
               declare
                  RV : constant P2 := Right_Of (U);
                  S  : constant Long_Float :=
                    (if (Q.X - C.X) * RV.X + (Q.Z - C.Z) * RV.Z >= 0.0 then 1.0 else -1.0);
               begin
                  Stations.Append ((C => C, U => U, HU => HU, HV => HV, Side => S));
               end;
            end if;
         end;
      end loop;
   end Find_Stations;

   procedure Emit_Station (S : Station) is
      V  : constant P2 := Right_Of (S.U);
      H  : constant Long_Float := Rail_H (S.C);
      Back : constant P2 := S.C - (S.Side * (S.HV - 0.15)) * V;   --  the side away from the tracks
   begin
      if not In_Data (S.C.X, S.C.Z) then
         return;
      end if;
      --  the platform, a metre above the rails: stone, paved on top
      Block (S.C, S.U, S.HU, S.HV, H - 0.9, H + 0.95, Mat_Stone, Collide => False);
      declare
         Tl : Tile_Builder renames Tile_At (S.C).all;
         A  : constant P2 := S.C - S.HU * S.U - S.HV * V;
         B  : constant P2 := S.C + S.HU * S.U - S.HV * V;
         C  : constant P2 := S.C + S.HU * S.U + S.HV * V;
         D  : constant P2 := S.C - S.HU * S.U + S.HV * V;
      begin
         Quad (Tl, Pt (A, H + 0.97), Pt (B, H + 0.97), Pt (C, H + 0.97), Pt (D, H + 0.97),
               (0.0, 1.0, 0.0), 0.0, 2.0 * S.HU, 0.0, 2.0 * S.HV, Mat_Square, 0.0);
      end;
      --  the canopy, out over the track
      Block (S.C + (S.Side * 1.4) * V, S.U, S.HU + 1.0, S.HV + 1.6, H + 4.3, H + 4.55, Mat_Roof,
             Collide => False);
      --  its posts and a glass wall at the back
      declare
         N : constant Natural := Natural (Long_Float'Floor (2.0 * S.HU / 10.0));
      begin
         for I in 0 .. N loop
            Block (Back + (-S.HU + 2.0 * S.HU * Long_Float (I) / Long_Float'Max (1.0, Long_Float (N))) * S.U,
                   S.U, 0.12, 0.12, H + 0.95, H + 4.3, Mat_Girder, Collide => False);
         end loop;
      end;
      declare
         A : constant P2 := Back - S.HU * S.U;
         B : constant P2 := Back + S.HU * S.U;
         N : constant V3 := (-S.Side * V.X, 0.0, -S.Side * V.Z);
         Tl : Tile_Builder renames Tile_At (S.C).all;
      begin
         Quad (Tl, Pt (A, H + 1.0), Pt (B, H + 1.0), Pt (B, H + 3.2), Pt (A, H + 3.2), N,
               0.0, 2.0 * S.HU, 0.0, 2.2, Mat_Glass_Pane, 0.0);
         Quad (Tl, Pt (B, H + 1.0), Pt (A, H + 1.0), Pt (A, H + 3.2), Pt (B, H + 3.2), (-N.X, 0.0, -N.Z),
               0.0, 2.0 * S.HU, 0.0, 2.2, Mat_Glass_Pane, 0.0);
      end;
   end Emit_Station;

   ---------------------------------------------------------------------------
   --  The train lines: one for each track, run the way the metro runs (on
   --  the right), into the tunnels at both ends

   procedure Emit_Lines is
      package Path_Vectors is new Ada.Containers.Vectors (Positive, Osm_Id);
      Done : Id_Count.Map;   --  the nodes of the lines written
      Count : Natural := 0;

      function Is_End (N : Osm_Id) return Boolean is
        (Uses.Contains (N) and then Uses (N) = 1);

      procedure Write (Path : Path_Vectors.Vector; Line : String) is
         use Ada.Text_IO;
         F    : File_Type;
         Step : constant Long_Float := 4.0;
         Tun  : constant := 120.0;
         Pts  : Ring;
         Name : constant String :=
           "m" & (if Line'Length = 1 then "0" & Line elsif Line'Length >= 2 then Line (Line'First .. Line'First + 1)
                  else "00")
           & Character'Val (Character'Pos ('a') + Count mod 26);
         Carry : Long_Float := 0.0;
      begin
         for I in Path.First_Index .. Path.Last_Index - 1 loop
            declare
               A : constant P2 := Where (Path (I));
               B : constant P2 := Where (Path (I + 1));
               L : constant Long_Float := Dist (A, B);
               T : Long_Float := Carry;
            begin
               while T < L loop
                  Pts.Append (A + (T / L) * (B - A));
                  T := T + Step;
               end loop;
               Carry := T - L;
            end;
         end loop;
         if Natural (Pts.Length) < 60 then
            return;
         end if;
         Count := Count + 1;
         Create (F, Out_File, To_String (Output_Dir) & "/train_" & Name & ".txt");
         Put_Line (F, Name & " metro");
         declare
            First : constant P2 := Pts.First_Element;
            Last  : constant P2 := Pts.Last_Element;
            D0 : constant P2 := Unit (Pts (Pts.First_Index) - Pts (Pts.First_Index + 1));
            D1 : constant P2 := Unit (Pts (Pts.Last_Index) - Pts (Pts.Last_Index - 1));
            H0 : constant Long_Float := Rail_H (First);
            H1 : constant Long_Float := Rail_H (Last);
            Stop : array (Pts.First_Index .. Pts.Last_Index) of Boolean := (others => False);
            N  : constant Natural := Natural (Tun / Step);

            procedure Out_Line (P : P2; Y : Long_Float; Flag : String) is
            begin
               Put_Line (F, Long_Float'Image (P.X) & " " & Long_Float'Image (Y) & " "
                         & Long_Float'Image (P.Z) & Flag);
            end Out_Line;
         begin
            --  a stop at each platform beside this track
            for S of Stations loop
               declare
                  Best : Long_Float := 7.0;
                  At_I : Natural := 0;
               begin
                  for I in Pts.First_Index .. Pts.Last_Index loop
                     if Dist (Pts (I), S.C) < Best then
                        Best := Dist (Pts (I), S.C);
                        At_I := I;
                     end if;
                  end loop;
                  if At_I > 0 then
                     Stop (At_I) := True;
                  end if;
               end;
            end loop;
            --  in from the tunnel (not drawn there), along, and into the other
            for I in reverse 1 .. N loop
               Out_Line (First + (Step * Long_Float (I)) * D0, H0 - 0.03 * Step * Long_Float (I), " 1");
            end loop;
            for I in Pts.First_Index .. Pts.Last_Index loop
               Out_Line (Pts (I), Rail_H (Pts (I)), (if Stop (I) then " 2" else ""));
            end loop;
            for I in 1 .. N loop
               Out_Line (Last + (Step * Long_Float (I)) * D1, H1 - 0.03 * Step * Long_Float (I), " 1");
            end loop;
         end;
         Close (F);
         Ada.Text_IO.Put_Line ("  metro line " & Name & ":" & Pts.Length'Image & " points");
      end Write;
   begin
      for W of Ways loop
         if Kept (W) then
            for E in 1 .. 2 loop
               declare
                  Start : constant Osm_Id := (if E = 1 then W.Ids.First_Element else W.Ids.Last_Element);
                  Path  : Path_Vectors.Vector;
                  Seen  : Id_Count.Map;
                  Prev  : Osm_Id := Start;
                  Cur   : Osm_Id := Start;
               begin
                  if Is_End (Start) then
                     Path.Append (Start);
                     Seen.Include (Start, 1);
                     loop
                        declare
                           Best : Osm_Id := 0;
                           Best_Turn : Long_Float := -2.0;
                        begin
                           for Nb of Links (Cur) loop
                              if not Seen.Contains (Nb) then
                                 declare
                                    In_Dir  : constant P2 :=
                                      (if Prev = Cur then (0.0, 0.0) else Unit (Where (Cur) - Where (Prev)));
                                    Out_Dir : constant P2 := Unit (Where (Nb) - Where (Cur));
                                    Turn    : constant Long_Float :=
                                      (if Prev = Cur then 1.0 else In_Dir.X * Out_Dir.X + In_Dir.Z * Out_Dir.Z);
                                 begin
                                    if Turn > Best_Turn then
                                       Best_Turn := Turn;
                                       Best := Nb;
                                    end if;
                                 end;
                              end if;
                           end loop;
                           exit when Best = 0 or else Best_Turn < 0.5;
                           Prev := Cur;
                           Cur := Best;
                           Path.Append (Cur);
                           Seen.Include (Cur, 1);
                           exit when Is_End (Cur);
                        end;
                     end loop;
                     if Natural (Path.Length) >= 3 and then Is_End (Path.Last_Element) then
                        --  the right way along: the partner track on the left
                        declare
                           Mid : constant Positive := Path.First_Index + Natural (Path.Length) / 2;
                           P   : constant P2 := Where (Path (Mid));
                           T   : constant P2 := Unit (Where (Path (Mid + 1)) - Where (Path (Mid - 1)));
                           Off : Long_Float;
                           K   : Positive := 1;
                        begin
                           for J in Ways.First_Index .. Ways.Last_Index loop
                              if Ways (J).Ids.Contains (Path (Mid)) then
                                 K := J;
                              end if;
                           end loop;
                           if Partner (K, P, T, Off) and then Off > 0.0 then
                              Path.Reverse_Elements;
                           end if;
                           --  (from the other end the same track may come out a
                           --  little different: one is enough)
                           declare
                              Old : Natural := 0;
                           begin
                              for Id of Path loop
                                 if Done.Contains (Id) then
                                    Old := Old + 1;
                                 end if;
                              end loop;
                              if 2 * Old < Natural (Path.Length) then
                                 for Id of Path loop
                                    Done.Include (Id, 1);
                                 end loop;
                                 Write (Path, To_String (W.Line));
                              end if;
                           end;
                        end;
                     end if;
                  end if;
               end;
            end loop;
         end if;
      end loop;
   end Emit_Lines;

begin
   --  the ways, with their points
   for M of Metro_Ways loop
      declare
         W  : Way_Pts;
         Ok : Boolean := True;
      begin
         W.Ids := M.Ids;
         W.Line := M.Line;
         for Id of M.Ids loop
            declare
               C : constant Node_Maps.Cursor := Model_Ref.Nodes.Find (Id);
               X, Z : Long_Float;
            begin
               if not Node_Maps.Has_Element (C) then
                  Ok := False;
               else
                  Geo.To_Local (Node_Maps.Element (C).Lat, Node_Maps.Element (C).Lon, X, Z);
                  W.Pts.Append ((X, Z));
                  Where.Include (Id, (X, Z));
               end if;
            end;
         end loop;
         if Ok and then W.Pts.Length >= 2 and then Natural (Ways.Length) < Parent'Last then
            Ways.Append (W);
         end if;
      end;
   end loop;
   if Ways.Is_Empty then
      return;
   end if;

   --  which join up (a component: a viaduct), how long, and the ends
   declare
      First_Way : Id_Way.Map;
   begin
      for I in Ways.First_Index .. Ways.Last_Index loop
         Parent (I) := I;
      end loop;
      for I in Ways.First_Index .. Ways.Last_Index loop
         for J in Ways (I).Ids.First_Index .. Ways (I).Ids.Last_Index loop
            declare
               Id : constant Osm_Id := Ways (I).Ids (J);
            begin
               if First_Way.Contains (Id) then
                  Parent (Find (I)) := Find (First_Way (Id));
               else
                  First_Way.Include (Id, I);
               end if;
               --  how often each node is used: an end is used once
               declare
                  Was : constant Natural := (if Uses.Contains (Id) then Uses.Element (Id) else 0);
               begin
                  Uses.Include (Id, Was + (if J = Ways (I).Ids.First_Index
                                               or else J = Ways (I).Ids.Last_Index then 1 else 2));
               end;
               if J > Ways (I).Ids.First_Index then
                  declare
                     A : constant Osm_Id := Ways (I).Ids (J - 1);
                  begin
                     if not Links.Contains (A) then
                        Links.Include (A, Id_List.Empty_Vector);
                     end if;
                     if not Links.Contains (Id) then
                        Links.Include (Id, Id_List.Empty_Vector);
                     end if;
                     Links (A).Append (Id);
                     Links (Id).Append (A);
                  end;
               end if;
            end;
         end loop;
      end loop;
      for I in Ways.First_Index .. Ways.Last_Index loop
         Ways (I).Comp := Find (I);
         for J in Ways (I).Pts.First_Index .. Ways (I).Pts.Last_Index - 1 loop
            Comp_Length (Ways (I).Comp) := Comp_Length (Ways (I).Comp)
              + Dist (Ways (I).Pts (J), Ways (I).Pts (J + 1));
         end loop;
      end loop;
      --  (a double track: half of the length is the viaduct's)
      for I in Comp_Length'Range loop
         Comp_Length (I) := Comp_Length (I) / 2.0;
      end loop;
   end;

   --  the mouths: the ends near each other together
   for W of Ways loop
      if Kept (W) then
         for E in 1 .. 2 loop
            declare
               Id  : constant Osm_Id := (if E = 1 then W.Ids.First_Element else W.Ids.Last_Element);
               P   : constant P2 := (if E = 1 then W.Pts.First_Element else W.Pts.Last_Element);
               Q   : constant P2 := (if E = 1 then W.Pts (W.Pts.First_Index + 1) else W.Pts (W.Pts.Last_Index - 1));
               Dir : constant P2 := Unit (P - Q);
               Joined : Boolean := False;
            begin
               if Uses (Id) = 1 then
                  for M of Mouths loop
                     if not Joined and then Dist (M.C, P) < 15.0 then
                        M.C := (1.0 / Long_Float (M.N + 1)) * (Long_Float (M.N) * M.C + P);
                        M.Dir := M.Dir + Dir;
                        M.N := M.N + 1;
                        Joined := True;
                     end if;
                  end loop;
                  if not Joined then
                     Mouths.Append ((C => P, Dir => Dir, N => 1));
                  end if;
               end if;
            end;
         end loop;
      end if;
   end loop;
   for M of Mouths loop
      M.Dir := Unit (M.Dir);
   end loop;

   Lift_Mode := Absolute;
   --  the decks and the columns
   for K in Ways.First_Index .. Ways.Last_Index loop
      if Kept (Ways (K)) then
         declare
            R     : Ring renames Ways (K).Pts;
            Along : Long_Float := 0.0;
            Next_Column : Long_Float := Span / 2.0;
         begin
            for I in R.First_Index .. R.Last_Index - 1 loop
               declare
                  A : constant P2 := R (I);
                  B : constant P2 := R (I + 1);
                  L : constant Long_Float := Dist (A, B);
                  N : constant Positive := Positive'Max (1, Natural (Long_Float'Ceiling (L / Piece)));
                  T : constant P2 := Unit (B - A);
               begin
                  if L > 0.01 then
                     for J in 0 .. N - 1 loop
                        declare
                           S : constant P2 := A + (Long_Float (J) / Long_Float (N)) * (B - A);
                           E : constant P2 := A + (Long_Float (J + 1) / Long_Float (N)) * (B - A);
                           M : constant P2 := 0.5 * (S + E);
                        begin
                           if In_Data (M.X, M.Z) then
                              Deck_Piece (K, S, E, Along + L * Long_Float (J) / Long_Float (N));
                           end if;
                        end;
                     end loop;
                     while Next_Column < Along + L loop
                        Columns (K, A + ((Next_Column - Along) / L) * (B - A), T);
                        Next_Column := Next_Column + Span;
                     end loop;
                  end if;
                  Along := Along + L;
               end;
            end loop;
         end;
      end if;
   end loop;

   --  the mouths of the tunnels: a stone block, dark where the tracks go in
   for M of Mouths loop
      declare
         H : constant Long_Float := Rail_H (M.C);
         C : constant P2 := M.C + 3.0 * M.Dir;
         R : constant P2 := Right_Of (M.Dir);
         G : constant Long_Float := Ground_Under (C, 5.0);
      begin
         if In_Data (M.C.X, M.C.Z) then
            Block (C, M.Dir, 3.0, 5.2, G - 0.5, H + 4.6, Mat_Stone, Collide => True);
            declare
               F  : constant P2 := M.C - 0.05 * M.Dir;
               A  : constant P2 := F - 4.0 * R;
               B  : constant P2 := F + 4.0 * R;
               Tl : Tile_Builder renames Tile_At (M.C).all;
            begin
               Quad (Tl, Pt (B, H - 0.2), Pt (A, H - 0.2), Pt (A, H + 3.9), Pt (B, H + 3.9),
                     (-M.Dir.X, 0.0, -M.Dir.Z), 0.0, 8.0, 0.0, 4.1, Mat_Black, 0.0);
            end;
         end if;
      end;
   end loop;

   Find_Stations;
   for S of Stations loop
      Emit_Station (S);
   end loop;
   Follow_Ground;

   Emit_Lines;
end Emit_Metro;
