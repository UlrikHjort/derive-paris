--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The Petite Ceinture, the old railway round Paris, closed to passengers
--  in 1934: much of it runs in cuttings, between walls under the streets'
--  bridges, and into tunnels.  OpenStreetMap seldom says which; the heights
--  do, before they are smoothed: the lowest of them along the line is the
--  floor of its cutting (the lower quarter of them, the streets' bridges
--  over it being in the heights too).  Plan finds that floor all along each stretch of
--  the line, makes each stretch where it is a metre or more below the
--  street a cutting (a cut of its own, sunk to that floor, with its walls),
--  and writes the line with its floor's height for the game, to walk along
--  it (ceinture_<id>.txt: "x y z flag" every 4 m, flag 1 in a tunnel, 2 on
--  a bridge).  Then (not Plan) each tunnel's mouth gets its dark arch.

separate (World_Builder)
procedure Ceinture (Plan : Boolean) is
   use Ada.Text_IO;

   Step     : constant := 4.0;    --  metres between the points of a line
   Half     : constant := 7.5;    --  the cutting, each side of the tracks (both of them)
   Shallow  : constant := 1.0;    --  less than this below the street: level
   Window   : constant := 7;      --  points each way for the floor's low quartile

   function Unit (P : P2) return P2 is
      L : constant Long_Float := Sqrt (P.X * P.X + P.Z * P.Z);
   begin
      return (if L < 1.0E-9 then (1.0, 0.0) else (P.X / L, P.Z / L));
   end Unit;

   function Right_Of (T : P2) return P2 is ((-T.Z, T.X));

   type Sample is record
      P      : P2;
      Tunnel : Boolean := False;
      Bridge : Boolean := False;
      Bed    : Long_Float := 0.0;
      Ground : Long_Float := 0.0;
      Covered : Boolean := False;   --  in another track's cutting already
   end record;
   package Sample_Vectors is new Ada.Containers.Vectors (Positive, Sample);

   package Id_List is new Ada.Containers.Vectors (Positive, Positive);
   package Id_Ends is new Ada.Containers.Hashed_Maps (Osm_Id, Id_List.Vector, Hash_Id, "=", Id_List."=");
   Ends : Id_Ends.Map;
   Rings : Ring_Vectors.Vector;   --  each cutting's outline, as Ceinture_Cuts
   Used : array (1 .. Natural (Ceinture_Ways.Length)) of Boolean := (others => False);

   --  The points of way K, first to last (or reversed)
   function Points (K : Positive; Reverse_It : Boolean) return Ring is
      R : Ring;
      W : Ceinture_Way renames Ceinture_Ways (K);
   begin
      for J in W.Ids.First_Index .. W.Ids.Last_Index loop
         declare
            Id : constant Osm_Id := W.Ids (if Reverse_It then W.Ids.Last_Index - (J - W.Ids.First_Index) else J);
            C  : constant Node_Maps.Cursor := Model_Ref.Nodes.Find (Id);
            X, Z : Long_Float;
         begin
            if Node_Maps.Has_Element (C) then
               Geo.To_Local (Node_Maps.Element (C).Lat, Node_Maps.Element (C).Lon, X, Z);
               R.Append ((X, Z));
            end if;
         end;
      end loop;
      return R;
   end Points;

   procedure Add_End (Id : Osm_Id; K : Positive) is
   begin
      if not Ends.Contains (Id) then
         Ends.Include (Id, Id_List.Empty_Vector);
      end if;
      Ends (Id).Append (K);
   end Add_End;

   --  The other way that goes on from node Id, if just one does
   function Next_Way (Id : Osm_Id; K : Positive) return Natural is
   begin
      if Ends.Contains (Id) and then Natural (Ends.Element (Id).Length) = 2 then
         for O of Ends.Element (Id) loop
            if O /= K and then not Used (O) then
               return O;
            end if;
         end loop;
      end if;
      return 0;
   end Next_Way;

   --  Every Step metres along the chain, with its way's flags
   procedure Sample_Way (S : in out Sample_Vectors.Vector; K : Positive; Reverse_It : Boolean) is
      R : constant Ring := Points (K, Reverse_It);
      Carry : Long_Float := 0.0;
   begin
      for I in R.First_Index .. R.Last_Index - 1 loop
         declare
            A : constant P2 := R (I);
            B : constant P2 := R (I + 1);
            L : constant Long_Float := Dist (A, B);
            D : Long_Float := Carry;
         begin
            while D < L loop
               S.Append ((P => A + (D / L) * (B - A), Tunnel => Ceinture_Ways (K).Tunnel,
                          Bridge => Ceinture_Ways (K).Bridge, others => <>));
               D := D + Step;
            end loop;
            Carry := D - L;
         end;
      end loop;
   end Sample_Way;

   function Open (S : Sample) return Boolean is (not S.Tunnel and then not S.Bridge);

   --  The floor all along: the median of the lowest heights nearby, never
   --  above the street; level where it is hardly below; across tunnels and
   --  bridges straight from one end to the other
   procedure Find_Floor (S : in out Sample_Vectors.Vector) is
      N   : constant Natural := Natural (S.Length);
      Low : array (1 .. N) of Long_Float;
      Got : array (1 .. N) of Boolean := (others => False);
   begin
      for I in 1 .. N loop
         S (I).Ground := Terrain.Height (S (I).P.X, S (I).P.Z);
         Low (I) := Terrain.Lowest_Near (S (I).P.X, S (I).P.Z, 1);
      end loop;
      for I in 1 .. N loop
         if Open (S (I)) then
            declare
               Vals : array (1 .. 2 * Window + 1) of Long_Float;
               M    : Natural := 0;
            begin
               for J in Integer'Max (1, I - Window) .. Integer'Min (N, I + Window) loop
                  if Open (S (J)) then
                     M := M + 1;
                     Vals (M) := Low (J);
                  end if;
               end loop;
               --  (a little sort: there are at most fifteen)
               for A in 2 .. M loop
                  for B in reverse 2 .. A loop
                     if Vals (B) < Vals (B - 1) then
                        declare
                           T : constant Long_Float := Vals (B);
                        begin
                           Vals (B) := Vals (B - 1);
                           Vals (B - 1) := T;
                        end;
                     end if;
                  end loop;
               end loop;
               --  (the lower quarter: a street's bridge over the cutting is
               --  in the heights too, but short)
               S (I).Bed := Long_Float'Min (Vals ((M + 3) / 4), S (I).Ground);
               if S (I).Ground - S (I).Bed < Shallow then
                  S (I).Bed := S (I).Ground;
               end if;
               Got (I) := True;
            end;
         end if;
      end loop;
      --  smoothed along, so that it slopes gently
      declare
         Was : array (1 .. N) of Long_Float;
      begin
         for I in 1 .. N loop
            Was (I) := S (I).Bed;
         end loop;
         for I in 1 .. N loop
            if Got (I) then
               declare
                  Sum : Long_Float := 0.0;
                  M   : Natural := 0;
               begin
                  for J in Integer'Max (1, I - 3) .. Integer'Min (N, I + 3) loop
                     if Got (J) then
                        Sum := Sum + Was (J);
                        M := M + 1;
                     end if;
                  end loop;
                  S (I).Bed := Long_Float'Min (Sum / Long_Float (M), S (I).Ground);
               end;
            end if;
         end loop;
      end;
      --  through the tunnels and over the bridges
      for I in 1 .. N loop
         if not Got (I) then
            declare
               A : Natural := 0;
               B : Natural := 0;
            begin
               for J in reverse 1 .. I - 1 loop
                  if Got (J) then
                     A := J;
                     exit;
                  end if;
               end loop;
               for J in I + 1 .. N loop
                  if Got (J) then
                     B := J;
                     exit;
                  end if;
               end loop;
               if A > 0 and then B > 0 then
                  S (I).Bed := S (A).Bed + (S (B).Bed - S (A).Bed) * Long_Float (I - A) / Long_Float (B - A);
               elsif A > 0 then
                  S (I).Bed := S (A).Bed;
               elsif B > 0 then
                  S (I).Bed := S (B).Bed;
               else
                  S (I).Bed := S (I).Ground;
               end if;
            end;
         end if;
      end loop;
   end Find_Floor;

   --  A cutting from point F to point L of the chain: a cut of its own
   procedure Add_Cut (S : Sample_Vectors.Vector; F, L : Positive) is
      Line : Floor_Vectors.Vector;
      Left, Right : Ring;
      Outer : Ring;
   begin
      for I in F .. L loop
         declare
            T : constant P2 := Unit (S (Integer'Min (L, I + 1)).P - S (Integer'Max (F, I - 1)).P);
            R : constant P2 := Right_Of (T);
            --  (the ends a little beyond, into the tunnel's mouth)
            P : constant P2 := S (I).P + (if I = F then -0.5 elsif I = L then 0.5 else 0.0) * T;
         begin
            Line.Append ((P => S (I).P, Y => S (I).Bed));
            Left.Append (P - Half * R);
            Right.Append (P + Half * R);
         end;
      end loop;
      for P of Left loop
         Outer.Append (P);
      end loop;
      for I in reverse Right.First_Index .. Right.Last_Index loop
         Outer.Append (Right (I));
      end loop;
      Ceinture_Cuts.Append (Line);
      Rings.Append (Outer);
      declare
         B : Box := (Long_Float'Last, Long_Float'First, Long_Float'Last, Long_Float'First);
      begin
         for F of Line loop
            B.X0 := Long_Float'Min (B.X0, F.P.X);
            B.X1 := Long_Float'Max (B.X1, F.P.X);
            B.Z0 := Long_Float'Min (B.Z0, F.P.Z);
            B.Z1 := Long_Float'Max (B.Z1, F.P.Z);
         end loop;
         Floor_Boxes.Append (B);
      end;
      if Touches_Data (Outer) then
         declare
            B : Box;
         begin
            Cut_Polys.Append ((Outer => Outer, Holes => Ring_Vectors.Empty_Vector));
            Cut_Of.Append (First_Ceinture + Ceinture_Cuts.Last_Index - 1);
            Bounds (Outer, B.X0, B.X1, B.Z0, B.Z1);
            Cut_Boxes.Append (B);
         end;
      end if;
   end Add_Cut;

   --  The lowest floor of the cuttings within 8 m of P, else Y
   function Lowest_Floor (P : P2; Y : Long_Float) return Long_Float is
      Low : Long_Float := Y;
      Reach : constant := 8.0;
   begin
      for J in Ceinture_Cuts.First_Index .. Ceinture_Cuts.Last_Index loop
         declare
            B : Box renames Floor_Boxes (J - Ceinture_Cuts.First_Index + Floor_Boxes.First_Index);
            FY, Far : Long_Float;
         begin
            if P.X >= B.X0 - Reach and then P.X <= B.X1 + Reach
              and then P.Z >= B.Z0 - Reach and then P.Z <= B.Z1 + Reach
            then
               Floor_Of (J, P.X, P.Z, FY, Far);
               if Far < Reach then
                  Low := Long_Float'Min (Low, FY);
               end if;
            end if;
         end;
      end loop;
      return Low;
   end Lowest_Floor;

   type Chain is record
      S    : Sample_Vectors.Vector;
      Name : Osm_Id;
   end record;
   package Chain_Vectors is new Ada.Containers.Vectors (Positive, Chain);
   Chains : Chain_Vectors.Vector;

   procedure Write_Line (S : Sample_Vectors.Vector; Name : Osm_Id) is
      F : File_Type;
      Inside : Boolean := False;
   begin
      for X of S loop
         Inside := Inside or else In_Data (X.P.X, X.P.Z);
      end loop;
      if not Inside or else Natural (S.Length) < 3 then
         return;
      end if;
      Create (F, Out_File, Ada.Strings.Unbounded.To_String (Output_Dir) & "/ceinture_"
              & Ada.Strings.Fixed.Trim (Osm_Id'Image (Name), Ada.Strings.Both) & ".txt");
      Put_Line (F, "ceinture");
      for X of S loop
         Put_Line (F, Long_Float'Image (X.P.X) & " "
                   & Long_Float'Image ((if X.Tunnel then X.Bed else Lowest_Floor (X.P, X.Bed))) & " "
                   & Long_Float'Image (X.P.Z) & " "
                   & (if X.Tunnel then "1" elsif X.Bridge then "2" else "0"));
      end loop;
      Close (F);
   end Write_Line;

begin
   if not Plan then
      --  each tunnel's mouth: a dark round-topped arch in the cutting's end
      --  wall; where both tracks go in side by side, one wide arch for both
      Lift_Mode := Absolute;
      declare
         Done : array (Ceinture_Mouths.First_Index .. Ceinture_Mouths.Last_Index) of Boolean :=
           (others => False);
      begin
         for I in Done'Range loop
            if not Done (I) and then In_Data (Ceinture_Mouths (I).P.X, Ceinture_Mouths (I).P.Z) then
               declare
                  M  : constant Ceinture_Mouth := Ceinture_Mouths (I);
                  R  : constant P2 := Right_Of (M.Dir);
                  Lo : Long_Float := -2.6;   --  across, from M.P
                  Hi : Long_Float := 2.6;
                  Y  : Long_Float := M.Y;
               begin
                  for J in I + 1 .. Done'Last loop
                     declare
                        O : constant Ceinture_Mouth := Ceinture_Mouths (J);
                        D : constant P2 := O.P - M.P;
                        Across : constant Long_Float := D.X * R.X + D.Z * R.Z;
                     begin
                        if not Done (J) and then Dist (O.P, M.P) < 8.0
                          and then O.Dir.X * M.Dir.X + O.Dir.Z * M.Dir.Z > 0.7
                        then
                           Done (J) := True;
                           Lo := Long_Float'Min (Lo, Across - 2.6);
                           Hi := Long_Float'Max (Hi, Across + 2.6);
                           Y := Long_Float'Min (Y, O.Y);
                        end if;
                     end;
                  end loop;
                  declare
                     F    : constant P2 := M.P - 0.05 * M.Dir;
                     Mid  : constant P2 := F + (0.5 * (Lo + Hi)) * R;
                     W    : constant Long_Float := 0.5 * (Hi - Lo);
                     Side : constant Long_Float := 3.0;              --  straight up to here
                     Rise : constant Long_Float := Long_Float'Min (W, 2.8);   --  then the vault
                     Tl   : Tile_Builder renames Tile_At (Mid).all;
                     function Pt (P : P2; H : Long_Float) return V3 is ((P.X, Y + H, P.Z));
                     procedure Both (A, B, C : V3) is
                     begin
                        Solid_Tri (Tl, A, B, C, Mat_Black, 0.0);
                        Solid_Tri (Tl, A, C, B, Mat_Black, 0.0);
                     end Both;
                     Segs : constant := 12;
                  begin
                     Both (Pt (Mid - W * R, -0.1), Pt (Mid + W * R, -0.1), Pt (Mid + W * R, Side));
                     Both (Pt (Mid - W * R, -0.1), Pt (Mid + W * R, Side), Pt (Mid - W * R, Side));
                     for K in 0 .. Segs - 1 loop
                        declare
                           A0 : constant Long_Float := Ada.Numerics.Pi * Long_Float (K) / Long_Float (Segs);
                           A1 : constant Long_Float := Ada.Numerics.Pi * Long_Float (K + 1) / Long_Float (Segs);
                        begin
                           Both (Pt (Mid, Side),
                                 Pt (Mid + (W * Cos (A0)) * R, Side + Rise * Sin (A0)),
                                 Pt (Mid + (W * Cos (A1)) * R, Side + Rise * Sin (A1)));
                        end;
                     end loop;
                  end;
               end;
            end if;
         end loop;
      end;
      --  and the old stations' platforms
      for Pf of Ceinture_Platforms loop
         declare
            M : constant P2 := 0.5 * (Pf.A + Pf.B);
         begin
            if In_Data (M.X, M.Z) then
               declare
                  Tl : Tile_Builder renames Tile_At (M).all;
               begin
                  --  (a little longer, so the pieces meet on the curves)
                  Prism (Tl, Strip (Pf.A - 0.3 * Unit (Pf.B - Pf.A), Pf.B + 0.3 * Unit (Pf.B - Pf.A),
                                    Pf.Side, Pf.Off, Half - Pf.Off),
                         Pf.Y - 1.2, Pf.Y, Mat_Stone, 0.0);
               end;
            end if;
         end;
      end loop;
      Follow_Ground;
      return;
   end if;

   for K in Ceinture_Ways.First_Index .. Ceinture_Ways.Last_Index loop
      if not Ceinture_Ways (K).Ids.Is_Empty then
         Add_End (Ceinture_Ways (K).Ids.First_Element, K);
         Add_End (Ceinture_Ways (K).Ids.Last_Element, K);
      end if;
   end loop;

   for K in Ceinture_Ways.First_Index .. Ceinture_Ways.Last_Index loop
      if not Used (K) and then Natural (Ceinture_Ways (K).Ids.Length) >= 2 then
         declare
            --  back to the start of its chain, then along it
            Start : Positive := K;
            Start_Rev : Boolean := False;
            Steps : Natural := 0;
            S : Sample_Vectors.Vector;
         begin
            Used (K) := True;
            loop
               declare
                  W   : Ceinture_Way renames Ceinture_Ways (Start);
                  Id  : constant Osm_Id := (if Start_Rev then W.Ids.Last_Element else W.Ids.First_Element);
                  O   : constant Natural := Next_Way (Id, Start);
               begin
                  exit when O = 0 or else Steps > 500;
                  Used (O) := True;
                  --  (going backwards: O ends where we are, or starts there)
                  Start_Rev := Ceinture_Ways (O).Ids.First_Element = Id;
                  Start := O;
                  Steps := Steps + 1;
               end;
            end loop;
            declare
               Cur : Positive := Start;
               Rev : Boolean := Start_Rev;
               First_Id : constant Osm_Id :=
                 (if Start_Rev then Ceinture_Ways (Start).Ids.Last_Element else Ceinture_Ways (Start).Ids.First_Element);
               Seen : array (Used'Range) of Boolean := (others => False);
            begin
               loop
                  Seen (Cur) := True;
                  Used (Cur) := True;
                  Sample_Way (S, Cur, Rev);
                  declare
                     W  : Ceinture_Way renames Ceinture_Ways (Cur);
                     Id : constant Osm_Id := (if Rev then W.Ids.First_Element else W.Ids.Last_Element);
                     O  : Natural := 0;
                  begin
                     if Ends.Contains (Id) and then Natural (Ends.Element (Id).Length) = 2 then
                        for X of Ends.Element (Id) loop
                           if X /= Cur and then not Seen (X) then
                              O := X;
                           end if;
                        end loop;
                     end if;
                     exit when O = 0;
                     Rev := Ceinture_Ways (O).Ids.Last_Element = Id;
                     Cur := O;
                  end;
               end loop;
               if Natural (S.Length) >= 3 then
                  Find_Floor (S);
                  --  the other track of a pair, in a cutting made for the
                  --  first: down on its floor, and no cutting of its own
                  for J in 1 .. Natural (S.Length) loop
                     if not S (J).Tunnel then
                        for C in Rings.First_Index .. Rings.Last_Index loop
                           if Point_In_Poly (S (J).P, (Outer => Rings (C), Holes => Ring_Vectors.Empty_Vector))
                           then
                              S (J).Bed := Ceinture_Floor (C - Rings.First_Index + 1, S (J).P.X, S (J).P.Z);
                              S (J).Covered := True;
                              exit;
                           end if;
                        end loop;
                     end if;
                  end loop;
                  --  the cuttings: open, and down below the street; gaps of
                  --  less than 50 m closed, and bits shorter than 40 m left
                  --  out unless they lead into a tunnel
                  declare
                     N : constant Natural := Natural (S.Length);
                     Dn : array (1 .. N) of Boolean;
                     I : Positive := 1;
                  begin
                     for J in 1 .. N loop
                        Dn (J) := Open (S (J)) and then not S (J).Covered
                          and then S (J).Ground - S (J).Bed >= Shallow;
                     end loop;
                     for J in 2 .. N loop
                        if not Dn (J) and then Dn (J - 1) then
                           declare
                              E : Natural := J;
                           begin
                              while E <= N and then not Dn (E) and then Open (S (E)) and then not S (E).Covered loop
                                 E := E + 1;
                              end loop;
                              if E <= N and then Dn (E) and then E - J <= 12 then
                                 for X in J .. E - 1 loop
                                    Dn (X) := True;
                                 end loop;
                              end if;
                           end;
                        end if;
                     end loop;
                     while I <= N loop
                        if Dn (I) then
                           declare
                              F : constant Positive := I;
                              L : Positive := I;
                           begin
                              while L < N and then Dn (L + 1) loop
                                 L := L + 1;
                              end loop;
                              I := L + 1;
                              declare
                                 Into_F : constant Boolean := F > 1 and then S (F - 1).Tunnel;
                                 Into_L : constant Boolean := L < N and then S (L + 1).Tunnel;
                              begin
                                 if L - F >= 9 or else ((Into_F or else Into_L) and then L - F >= 2) then
                                    if Into_F then
                                       Ceinture_Mouths.Append
                                         ((P => S (F).P, Dir => Unit (S (F - 1).P - S (F).P), Y => S (F).Bed));
                                    end if;
                                    if Into_L then
                                       Ceinture_Mouths.Append
                                         ((P => S (L).P, Dir => Unit (S (L + 1).P - S (L).P), Y => S (L).Bed));
                                    end if;
                                    Add_Cut (S, F, L);
                                 else
                                    --  (left level)
                                    for X in F .. L loop
                                       S (X).Bed := S (X).Ground;
                                    end loop;
                                 end if;
                              end;
                           end;
                        else
                           I := I + 1;
                        end if;
                     end loop;
                  end;
                  Chains.Append ((S => S, Name => First_Id));
               end if;
            end;
         end;
      end if;
   end loop;
   --  (the floors all found: where two tracks share a cutting, its own)
   for C of Chains loop
      Write_Line (C.S, C.Name);
   end loop;

   --  the old stations' platforms: by each track that passes within 70 m
   --  of one, 80 m of platform on its outer side (away from the other
   --  track, else towards the station), out to the cutting's wall, a metre
   --  above the bed
   for St of Ceinture_Stations.Stations loop
      declare
         SX, SZ : Long_Float;
      begin
         Geo.To_Local (St.Lat, St.Lon, SX, SZ);
         for C in Chains.First_Index .. Chains.Last_Index loop
            declare
               S    : Sample_Vectors.Vector renames Chains (C).S;
               Best : Long_Float := 70.0;
               At_I : Natural := 0;
            begin
               for I in S.First_Index .. S.Last_Index loop
                  if not S (I).Tunnel and then Dist (S (I).P, (SX, SZ)) < Best then
                     Best := Dist (S (I).P, (SX, SZ));
                     At_I := I;
                  end if;
               end loop;
               if At_I > S.First_Index and then At_I < S.Last_Index
                 and then In_Data (S (At_I).P.X, S (At_I).P.Z)
               then
                  declare
                     Dir : constant P2 := Unit (S (At_I + 1).P - S (At_I - 1).P);
                     R   : constant P2 := Right_Of (Dir);
                     --  which side of it another track runs, within 9 m (0: none)
                     function Other_Side return Long_Float is
                        Best : Long_Float := 9.0;
                        Side : Long_Float := 0.0;
                     begin
                        for D in Chains.First_Index .. Chains.Last_Index loop
                           if D /= C then
                              for X of Chains (D).S loop
                                 if Dist (X.P, S (At_I).P) < Best then
                                    Best := Dist (X.P, S (At_I).P);
                                    Side := (if (X.P.X - S (At_I).P.X) * R.X + (X.P.Z - S (At_I).P.Z) * R.Z >= 0.0
                                             then 1.0 else -1.0);
                                 end if;
                              end loop;
                           end if;
                        end loop;
                        return Side;
                     end Other_Side;
                     Other : constant Long_Float := Other_Side;
                     Way : constant P2 := (SX, SZ) - S (At_I).P;
                     Out_Side : constant Long_Float :=
                       (if Other /= 0.0 then -Other
                        elsif Way.X * R.X + Way.Z * R.Z >= 0.0 then 1.0 else -1.0);
                     First : constant Positive := Positive'Max (S.First_Index, At_I - 10);

                     Last  : constant Positive := Positive'Min (S.Last_Index, At_I + 10);
                  begin
                     for I in First .. Last - 1 loop
                        if not S (I).Tunnel and then not S (I + 1).Tunnel
                          and then not S (I).Bridge and then not S (I + 1).Bridge
                        then
                           declare
                              D : constant P2 := Unit (S (I + 1).P - S (I).P);
                           begin
                              Ceinture_Platforms.Append
                                ((A => S (I).P, B => S (I + 1).P,
                                  Side => Out_Side * Right_Of (D),
                                  Off => 2.4,
                                  Y => Lowest_Floor (S (I).P, S (I).Bed) + 0.9));
                           end;
                        end if;
                     end loop;
                  end;
               end if;
            end;
         end loop;
      end;
   end loop;
end Ceinture;
