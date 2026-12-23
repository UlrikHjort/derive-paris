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

package body Pantheon is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;

   Pi : constant := Ada.Numerics.Pi;
   type Float_Pair is array (1 .. 2) of Float;

   --  In the street: the dome over the crossing, and before the portico
   --  (the building's axis runs 289 degrees from the dome, to the Rue
   --  Soufflot)
   Dome_X : constant Float := (2.34613 - 2.3522) * 73_260.0;
   Dome_Z : constant Float := -(48.84623 - 48.8566) * 111_320.0;
   Door_X : constant Float := (2.345239 - 2.3522) * 73_260.0;
   Door_Z : constant Float := -(48.846431 - 48.8566) * 111_320.0;
   Out_Yaw : constant Float := 288.9 * Pi / 180.0;

   --  Inside (in metres from the middle of the crossing, the axis along
   --  +X to the apse, the doors at the west end)
   W_End  : constant := -45.0;
   E_End  : constant := 40.0;
   N_End  : constant := -38.0;
   S_End  : constant := 38.0;
   Half   : constant := 10.0;    --  half the width of an arm
   Wall_H : constant := 24.0;
   Drum_R : constant := 10.0;
   Drum_Top : constant := 38.0;
   Apex_Y : constant := 47.5;    --  where the wire hangs from
   Wire_L : constant := 47.0;
   Amp    : constant := 3.5;     --  the swing, either way
   Rail_R : constant := 4.6;
   Pin_R  : constant := 3.56;
   Bob_R  : constant := 0.19;
   N_Pins : constant := 48;
   Period : constant Float := 2.0 * Pi * Sqrt (Float (Wire_L) / 9.81);
   Turn_Rate : constant Float := 15.0 * Sin (48.8462 * Pi / 180.0) * Pi / 180.0;   --  per hour

   Mat_Stone : constant := 52.0;
   Mat_White : constant := 53.0;
   Mat_Inlay : constant := 13.0;   --  a warm brown marble
   Mat_Iron  : constant := 26.0;
   Mat_Band  : constant := 84.0;   --  darker stone, veined
   Mat_Sky   : constant := 47.0;
   Mat_Lamp  : constant := 50.0;
   Mat_Dark  : constant := 17.0;
   Mat_Red   : constant := 86.0;
   Mat_Brass : constant := 15.0;   --  the paint, brass

   Origin : Vec3 := (0.0, 0.0, 0.0);
   Hall, Wire_M, Bob_M, Pin_M : Meshes.Mesh;
   Built, Need_Build : Boolean := False;

   Swing_T   : Float := 0.0;
   Plane_A   : Float := 0.3;      --  the heading of its swing
   Turned    : Float := 0.0;      --  since you came in, radians
   Last_Hour : Float := -1.0;
   Bob       : Vec3 := (0.0, 0.0, 0.0);
   Wire_Mat  : Mat4 := Identity;

   type Pin is record
      Down : Boolean := False;
      Fall : Float := 0.0;        --  0 standing .. 1 lying
   end record;
   Pins : array (0 .. N_Pins - 1) of Pin;

   function Pin_Angle (I : Natural) return Float is (2.0 * Pi * Float (I) / Float (N_Pins));

   function At_Door (X, Z : Float) return Boolean is
     ((X - Door_X) ** 2 + (Z - Door_Z) ** 2 < 7.0 ** 2);

   function Open (Hour : Float) return Boolean is (Hour >= 10.0 and then Hour < 18.0);

   function G (X, Y, Z : Float) return Vec3 is (Origin + Vec3'(X, Y, Z));

   procedure Enter (From_X, From_Z : Float) is
      pragma Unreferenced (From_X, From_Z);
   begin
      Origin := (Dome_X, Terrain.Height (Dome_X, Dome_Z) - 120.0, Dome_Z);
      Need_Build := True;
      Pins := (others => <>);
      Turned := 0.0;
      Last_Hour := -1.0;
   end Enter;

   procedure Entrance (X, Z, Yaw : out Float) is
   begin
      X := Origin.X + W_End + 3.0;
      Z := Origin.Z;
      Yaw := Pi / 2.0;   --  towards the dome
   end Entrance;

   procedure Way_Out (X, Z, Yaw : out Float) is
   begin
      X := Door_X + 4.0 * Sin (Out_Yaw);
      Z := Door_Z - 4.0 * Cos (Out_Yaw);
      Yaw := Out_Yaw;
   end Way_Out;

   function Floor_Y return Float is (Origin.Y);

   procedure Keep_Inside (X, Z : in out Float) is
      M : constant := 0.4;
      LX : constant Float := X - Origin.X;
      LZ : constant Float := Z - Origin.Z;
      type Rect is record
         X0, X1, Z0, Z1 : Float;
      end record;
      Rects : constant array (1 .. 3) of Rect :=
        ((W_End + M, E_End - M, -Half + M, Half - M),
         (-Half + M, Half - M, N_End + M, -Half + M),
         (-Half + M, Half - M, Half - M, S_End - M));
      Best : Float := Float'Last;
      BX, BZ : Float := 0.0;
   begin
      for R of Rects loop
         declare
            CX : constant Float := Float'Max (R.X0, Float'Min (R.X1, LX));
            CZ : constant Float := Float'Max (R.Z0, Float'Min (R.Z1, LZ));
            D  : constant Float := (CX - LX) ** 2 + (CZ - LZ) ** 2;
         begin
            if D < Best then
               Best := D;
               BX := CX;
               BZ := CZ;
            end if;
         end;
      end loop;
      --  and not over the rail round the pendulum
      declare
         R : constant Float := Sqrt (BX * BX + BZ * BZ);
         Keep : constant Float := Rail_R + 0.35;
      begin
         if R < Keep then
            if R < 0.01 then
               BX := -Keep;
            else
               BX := BX * Keep / R;
               BZ := BZ * Keep / R;
            end if;
         end if;
      end;
      X := Origin.X + BX;
      Z := Origin.Z + BZ;
   end Keep_Inside;

   function At_Exit (X, Z : Float) return Boolean is
     (X - Origin.X < W_End + 1.2 and then abs (Z - Origin.Z) < 3.0);

   procedure Set_Hour (Hour : Float) is
   begin
      if Last_Hour >= 0.0 then
         declare
            D : Float := Hour - Last_Hour;
         begin
            if D < -12.0 then
               D := D + 24.0;   --  (past midnight)
            end if;
            if D > 0.0 and then D < 1.0 then
               Turned := Turned + Turn_Rate * D;
            end if;
         end;
      end if;
      Last_Hour := Hour;
   end Set_Hour;

   --  Where a point of the wire's own frame (hanging down -Y, swinging
   --  towards -Z) is in the world
   function Apply (M : Mat4; P : Vec3) return Vec3 is
     ((M (0) * P.X + M (4) * P.Y + M (8) * P.Z + M (12),
       M (1) * P.X + M (5) * P.Y + M (9) * P.Z + M (13),
       M (2) * P.X + M (6) * P.Y + M (10) * P.Z + M (14)));

   procedure Update (Dt : Float; X, Z : Float) is
      pragma Unreferenced (X, Z);
      Psi : constant Float := Plane_A + Turned;
      D   : constant Float := Amp * Cos (2.0 * Pi * Swing_T / Period);
      Phi : constant Float := Arcsin (D / Float (Wire_L));
   begin
      Swing_T := Swing_T + Dt;
      Wire_Mat := Translation (G (0.0, Apex_Y, 0.0)) * Rotation_Y (-Psi) * Rotation_X (Phi);
      Bob := Apply (Wire_Mat, (0.0, -Float (Wire_L), 0.0));
      --  the pins it reaches go over, away from the middle
      for I in Pins'Range loop
         declare
            P : Pin renames Pins (I);
            A : constant Float := Pin_Angle (I);
            PX : constant Float := Origin.X + Pin_R * Sin (A);
            PZ : constant Float := Origin.Z - Pin_R * Cos (A);
         begin
            if not P.Down and then (Bob.X - PX) ** 2 + (Bob.Z - PZ) ** 2 < (Bob_R + 0.03) ** 2 then
               P.Down := True;
            end if;
            if P.Down and then P.Fall < 1.0 then
               P.Fall := Float'Min (1.0, P.Fall + 3.0 * Dt);
            end if;
         end;
      end loop;
   end Update;

   function Down_Count return Natural is
      N : Natural := 0;
   begin
      for P of Pins loop
         if P.Down then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Down_Count;

   function Caption (X, Z, Yaw : Float) return String is
      type Sight is record
         X, Z : Float;
      end record;
      Sights : constant array (1 .. 5) of Sight :=
        ((0.0, 0.0), (E_End - 3.0, 0.0), (0.0, N_End + 1.0), (0.0, S_End - 1.0), (W_End + 1.0, 0.0));
      Best : Natural := 0;
      Best_A : Float := 0.35;
      LX : constant Float := X - Origin.X;
      LZ : constant Float := Z - Origin.Z;
   begin
      for I in Sights'Range loop
         declare
            DX : constant Float := Sights (I).X - LX;
            DZ : constant Float := Sights (I).Z - LZ;
            D  : constant Float := Sqrt (DX * DX + DZ * DZ);
            A  : Float;
         begin
            if D > 1.0 and then D < (if I = 1 then 16.0 else 30.0) then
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
         when 1 => return "Foucault's pendulum: here in 1851 Léon Foucault hung a 28 kg bob on a 67 m wire"
                     & " to show the Earth turning; its swing goes round 11° an hour";
         when 2 => return "La Convention nationale (François Sicard, 1920): « Vivre libre ou mourir »";
         when 3 => return "« Aux grands hommes, la patrie reconnaissante »";
         when 4 => return "Down to the crypt: Voltaire, Rousseau, Victor Hugo, Émile Zola, Jean Jaurès,"
                     & " Marie Curie, Joséphine Baker...";
         when 5 => return "The doors, out to the Place du Panthéon";
         when others => return "";
      end case;
   end Caption;

   function Status return String is
      Deg : constant Natural := Natural (Turned * 180.0 / Pi);
   begin
      return "<span font_family='sans' weight='bold'>Foucault's pendulum: its swing has turned"
        & Natural'Image (Deg) & "° since you came in;" & Natural'Image (Down_Count)
        & " of" & Natural'Image (N_Pins) & " pins down</span>";
   end Status;

   function Heading return String is ("In the Panthéon");
   function Arrival return String is
     ("The Panthéon: « Aux grands hommes, la patrie reconnaissante »");
   function Leaving return String is ("Out under the portico, on the Place du Panthéon");

   ---------------------------------------------------------------------------
   --  Building it
   ---------------------------------------------------------------------------

   --  a face seen from both sides
   procedure Two (A, B, C, D : Vec3; Mat : Float) is
   begin
      Meshes.Quad (A, B, C, D, Mat);
      Meshes.Quad (D, C, B, A, Mat);
   end Two;

   procedure Block (X0, X1, Y0, Y1, Z0, Z1 : Float; Mat : Float) is
      O : constant Vec3 := Origin;
   begin
      Meshes.Box (O.X + X0, O.X + X1, O.Y + Y0, O.Y + Y1, O.Z + Z0, O.Z + Z1, Mat);
   end Block;

   procedure Floor (X0, X1, Z0, Z1 : Float) is
      Step : constant := 2.5;
      I : Integer := Integer (Float'Floor (X0 / Step));
   begin
      while Float (I) * Step < X1 loop
         declare
            J : Integer := Integer (Float'Floor (Z0 / Step));
            A0 : constant Float := Float'Max (X0, Float (I) * Step);
            A1 : constant Float := Float'Min (X1, Float (I + 1) * Step);
         begin
            while Float (J) * Step < Z1 loop
               declare
                  B0 : constant Float := Float'Max (Z0, Float (J) * Step);
                  B1 : constant Float := Float'Min (Z1, Float (J + 1) * Step);
               begin
                  Meshes.Quad (G (A0, 0.0, B1), G (A1, 0.0, B1), G (A1, 0.0, B0), G (A0, 0.0, B0),
                               (if (I + J) mod 2 = 0 then Mat_Stone else Mat_Inlay));
                  --  and the vault above
                  Meshes.Quad (G (A0, Wall_H, B0), G (A1, Wall_H, B0), G (A1, Wall_H, B1), G (A0, Wall_H, B1),
                               Mat_White);
               end;
               J := J + 1;
            end loop;
         end;
         I := I + 1;
      end loop;
   end Floor;

   procedure Columns_Along (X0, X1, Z : Float; Along_X : Boolean) is
      P : Float := X0;
   begin
      while P <= X1 loop
         if Along_X then
            Block (P - 0.55, P + 0.55, 0.0, 15.0, Z - 0.55, Z + 0.55, Mat_White);
            Block (P - 0.8, P + 0.8, 15.0, 16.0, Z - 0.8, Z + 0.8, Mat_Stone);
         else
            Block (Z - 0.55, Z + 0.55, 0.0, 15.0, P - 0.55, P + 0.55, Mat_White);
            Block (Z - 0.8, Z + 0.8, 15.0, 16.0, P - 0.8, P + 0.8, Mat_Stone);
         end if;
         P := P + 5.0;
      end loop;
      --  the entablature along the row
      if Along_X then
         Block (X0 - 0.8, X1 + 0.8, 16.0, 17.6, Z - 0.8, Z + 0.8, Mat_White);
      else
         Block (Z - 0.8, Z + 0.8, 16.0, 17.6, X0 - 0.8, X1 + 0.8, Mat_White);
      end if;
   end Columns_Along;

   procedure Build is
      type P2 is record
         X, Z : Float;
      end record;
      Outline : constant array (0 .. 11) of P2 :=
        ((W_End, -Half), (-Half, -Half), (-Half, N_End), (Half, N_End), (Half, -Half), (E_End, -Half),
         (E_End, Half), (Half, Half), (Half, S_End), (-Half, S_End), (-Half, Half), (W_End, Half));
      Segs : constant := 36;
      function Ring (R, Y : Float; K : Natural) return Vec3 is
        (G (R * Cos (2.0 * Pi * Float (K) / Float (Segs)), Y, R * Sin (2.0 * Pi * Float (K) / Float (Segs))));
   begin
      Meshes.Start;
      --  the floor, marble in two colours, and the flat vaults of the arms
      Floor (W_End, -Half, -Half, Half);
      Floor (Half, E_End, -Half, Half);
      Floor (-Half, Half, N_End, -Half);
      Floor (-Half, Half, Half, S_End);
      --  the crossing's floor (the vault is open there, to the dome)
      for I in 0 .. 7 loop
         for J in 0 .. 7 loop
            declare
               A0 : constant Float := -Half + 2.5 * Float (I);
               B0 : constant Float := -Half + 2.5 * Float (J);
            begin
               Meshes.Quad (G (A0, 0.0, B0 + 2.5), G (A0 + 2.5, 0.0, B0 + 2.5), G (A0 + 2.5, 0.0, B0), G (A0, 0.0, B0),
                            (if (I + J) mod 2 = 0 then Mat_Stone else Mat_Inlay));
            end;
         end loop;
      end loop;
      --  the walls round the cross
      for I in Outline'Range loop
         declare
            A : constant P2 := Outline (I);
            B : constant P2 := Outline ((I + 1) mod Outline'Length);
         begin
            Two (G (A.X, 0.0, A.Z), G (B.X, 0.0, B.Z), G (B.X, Wall_H, B.Z), G (A.X, Wall_H, A.Z), Mat_Stone);
            --  bands of darker stone along the foot and the cornice, a
            --  little out from the wall
            declare
               DX : constant Float := B.X - A.X;
               DZ : constant Float := B.Z - A.Z;
               L  : constant Float := Sqrt (DX * DX + DZ * DZ);
               --  inwards (the outline goes clockwise seen from above)
               NX : constant Float := -DZ / L * 0.06;
               NZ : constant Float := DX / L * 0.06;
            begin
               for Y of Float_Pair'(0.0, 16.0) loop
                  Two (G (A.X + NX, Y, A.Z + NZ), G (B.X + NX, Y, B.Z + NZ),
                       G (B.X + NX, Y + (if Y = 0.0 then 1.2 else 1.6), B.Z + NZ),
                       G (A.X + NX, Y + (if Y = 0.0 then 1.2 else 1.6), A.Z + NZ), Mat_Band);
               end loop;
               --  pilasters, every 5 m
               declare
                  N : constant Natural := Natural (Float'Floor (L / 5.0));
               begin
                  for K in 1 .. N loop
                     if Float (K) * 5.0 < L - 1.0 then
                        declare
                           CX : constant Float := A.X + DX * Float (K) * 5.0 / L + 4.0 * NX;
                           CZ : constant Float := A.Z + DZ * Float (K) * 5.0 / L + 4.0 * NZ;
                        begin
                           Block (CX - 0.4, CX + 0.4, 1.2, 16.0, CZ - 0.4, CZ + 0.4, Mat_White);
                        end;
                     end if;
                  end loop;
               end;
            end;
         end;
      end loop;
      --  the doors at the west end, and their light
      Two (G (W_End + 0.05, 0.0, -2.2), G (W_End + 0.05, 0.0, 2.2), G (W_End + 0.05, 7.0, 2.2),
           G (W_End + 0.05, 7.0, -2.2), Mat_Dark);
      Two (G (W_End + 0.06, 7.6, -3.0), G (W_End + 0.06, 7.6, 3.0), G (W_End + 0.06, 12.0, 3.0),
           G (W_End + 0.06, 12.0, -3.0), Mat_Sky);
      --  the colonnades down the arms
      Columns_Along (W_End + 4.0, -Half - 3.0, -6.5, True);
      Columns_Along (W_End + 4.0, -Half - 3.0, 6.5, True);
      Columns_Along (Half + 3.0, E_End - 4.0, -6.5, True);
      Columns_Along (Half + 3.0, E_End - 4.0, 6.5, True);
      Columns_Along (N_End + 4.0, -Half - 3.0, -6.5, False);
      Columns_Along (N_End + 4.0, -Half - 3.0, 6.5, False);
      Columns_Along (Half + 3.0, S_End - 4.0, -6.5, False);
      Columns_Along (Half + 3.0, S_End - 4.0, 6.5, False);
      --  the four great piers at the crossing's corners
      for SX of Float_Pair'(-1.0, 1.0) loop
         for SZ of Float_Pair'(-1.0, 1.0) loop
            Block (SX * Half - 1.5, SX * Half + 1.5, 0.0, Wall_H, SZ * Half - 1.5, SZ * Half + 1.5, Mat_White);
         end loop;
      end loop;
      --  from the square crossing up to the round drum
      for K in 0 .. Segs - 1 loop
         declare
            A1 : constant Float := 2.0 * Pi * Float (K) / Float (Segs);
            A2 : constant Float := 2.0 * Pi * Float (K + 1) / Float (Segs);
            function Sq (A : Float) return Vec3 is
               C : constant Float := Cos (A);
               S : constant Float := Sin (A);
               M : constant Float := Float'Max (abs C, abs S);
            begin
               return G (Half * C / M, Wall_H, Half * S / M);
            end Sq;
         begin
            Two (Sq (A1), Sq (A2), Ring (Drum_R * 0.999, Wall_H + 0.01, K + 1), Ring (Drum_R * 0.999, Wall_H + 0.01, K),
                 Mat_White);
            --  the drum, its windows every other bay
            Two (Ring (Drum_R, Wall_H, K), Ring (Drum_R, Wall_H, K + 1),
                 Ring (Drum_R, Drum_Top, K + 1), Ring (Drum_R, Drum_Top, K), Mat_White);
            if K mod 2 = 0 then
               Two (Ring (Drum_R - 0.05, 29.0, K), Ring (Drum_R - 0.05, 29.0, K + 1),
                    Ring (Drum_R - 0.05, 35.0, K + 1), Ring (Drum_R - 0.05, 35.0, K), Mat_Sky);
            end if;
            --  the dome: coffered rings up to the oculus
            for R in 0 .. 7 loop
               declare
                  E1 : constant Float := (Pi / 2.0) * Float (R) / 8.6;
                  E2 : constant Float := (Pi / 2.0) * Float (R + 1) / 8.6;
                  R1 : constant Float := Drum_R * Cos (E1);
                  R2 : constant Float := Drum_R * Cos (E2);
                  Y1 : constant Float := Drum_Top + 0.95 * Drum_R * Sin (E1);
                  Y2 : constant Float := Drum_Top + 0.95 * Drum_R * Sin (E2);
               begin
                  Two (Ring (R1, Y1, K), Ring (R1, Y1, K + 1), Ring (R2, Y2, K + 1), Ring (R2, Y2, K),
                       (if (K + R) mod 2 = 0 then Mat_White else Mat_Stone));
               end;
            end loop;
            declare
               E : constant Float := (Pi / 2.0) * 8.0 / 8.6;
               RO : constant Float := Drum_R * Cos (E);
               YO : constant Float := Drum_Top + 0.95 * Drum_R * Sin (E);
            begin
               Two (Ring (RO, YO, K), Ring (RO, YO, K + 1), G (0.0, YO + 0.3, 0.0), G (0.0, YO + 0.3, 0.0), Mat_Lamp);
            end;
            --  the rail round the pendulum, on its posts
            Two (Ring (Rail_R, 0.85, K), Ring (Rail_R, 0.85, K + 1), Ring (Rail_R, 0.95, K + 1),
                 Ring (Rail_R, 0.95, K), Mat_Iron);
            if K mod 3 = 0 then
               declare
                  P : constant Vec3 := Ring (Rail_R, 0.0, K);
               begin
                  Meshes.Box (P.X - 0.04, P.X + 0.04, P.Y, P.Y + 0.9, P.Z - 0.04, P.Z + 0.04, Mat_Iron);
               end;
            end if;
         end;
      end loop;
      --  the circle the pins stand on, and the hour marks round it
      for K in 0 .. Segs - 1 loop
         Meshes.Quad (Ring (Pin_R - 0.12, 0.01, K + 1), Ring (Pin_R + 0.12, 0.01, K + 1),
                      Ring (Pin_R + 0.12, 0.01, K), Ring (Pin_R - 0.12, 0.01, K), Mat_Brass);
      end loop;
      --  La Convention nationale, in the apse
      Block (E_End - 7.0, E_End - 0.5, 0.0, 3.0, -4.0, 4.0, Mat_Stone);
      Block (E_End - 5.0, E_End - 2.0, 3.0, 8.5, -0.8, 0.8, Mat_White);      --  Marianne
      Block (E_End - 4.5, E_End - 2.5, 8.5, 9.4, -0.4, 0.4, Mat_White);
      for S of Float_Pair'(-1.0, 1.0) loop
         Block (E_End - 6.5, E_End - 3.0, 3.0, 6.0, S * 2.0 - 0.6, S * 2.0 + 0.6, Mat_White);   --  the deputies
         Block (E_End - 6.0, E_End - 3.5, 3.0, 5.0, S * 3.3 - 0.5, S * 3.3 + 0.5, Mat_White);   --  the soldiers
      end loop;
      --  the way down to the crypt (south arm) and the motto (north arm)
      Two (G (-2.5, 0.0, S_End - 0.05), G (2.5, 0.0, S_End - 0.05), G (2.5, 4.0, S_End - 0.05),
           G (-2.5, 4.0, S_End - 0.05), Mat_Dark);
      Two (G (-6.0, 18.5, N_End + 0.05), G (6.0, 18.5, N_End + 0.05), G (6.0, 19.5, N_End + 0.05),
           G (-6.0, 19.5, N_End + 0.05), Mat_Stone);
      Meshes.Finish (Hall);

      --  the wire (in its own frame: from the hook down -Y), the bob and a
      --  pin
      Meshes.Start;
      Meshes.Box (-0.008, 0.008, -Float (Wire_L), 0.0, -0.008, 0.008, Mat_Dark);
      Meshes.Finish (Wire_M);
      Meshes.Start;
      declare
         Rings : constant := 8;
         Sg    : constant := 12;
         function S (I, J : Natural) return Vec3 is
            La : constant Float := Pi * Float (I) / Float (Rings) - Pi / 2.0;
            Lo : constant Float := 2.0 * Pi * Float (J) / Float (Sg);
            --  pointed below, as Foucault's was
            R  : constant Float := (if La < -0.9 then 1.0 + 0.9 * (-0.9 - La) else 1.0);
         begin
            return (Cos (La) * Cos (Lo), R * Sin (La), Cos (La) * Sin (Lo));
         end S;
      begin
         for I in 0 .. Rings - 1 loop
            for J in 0 .. Sg - 1 loop
               declare
                  A : constant Vec3 := S (I, J);
                  B : constant Vec3 := S (I, J + 1);
                  C : constant Vec3 := S (I + 1, J + 1);
                  D : constant Vec3 := S (I + 1, J);
                  N : constant Vec3 := Cross (B - A, D - A);
               begin
                  if Dot (N, 0.25 * (A + B + C + D)) >= 0.0 then
                     Meshes.Quad (A, B, C, D, Mat_Brass);
                  else
                     Meshes.Quad (A, D, C, B, Mat_Brass);
                  end if;
               end;
            end loop;
         end loop;
      end;
      Meshes.Finish (Bob_M);
      Meshes.Start;
      Meshes.Box (-0.03, 0.03, 0.0, 0.5, -0.03, 0.03, Mat_Red);
      Meshes.Box (-0.045, 0.045, 0.42, 0.5, -0.045, 0.045, Mat_White);
      Meshes.Finish (Pin_M);
   end Build;

   procedure Draw (Model, Paint, Skin, Gallery : GL.GLint) is
   begin
      if Need_Build then
         Need_Build := False;
         if Built then
            Meshes.Free (Hall);
            Meshes.Free (Wire_M);
            Meshes.Free (Bob_M);
            Meshes.Free (Pin_M);
         end if;
         Build;
         Built := True;
      end if;
      if not Built then
         return;
      end if;
      Shaders.Set (Gallery, 1.0);
      Shaders.Set (Skin, Vec3'(1.0, 0.95, 0.85));    --  the daylight in the oculus
      Shaders.Set (Paint, Vec3'(0.80, 0.62, 0.28));  --  brass
      Shaders.Set (Model, Identity);
      Meshes.Draw (Hall);
      Shaders.Set (Model, Wire_Mat);
      Meshes.Draw (Wire_M);
      Shaders.Set (Model, Translation (Bob) * Scale (Bob_R));
      Meshes.Draw (Bob_M);
      for I in Pins'Range loop
         declare
            A : constant Float := Pin_Angle (I);
            P : constant Vec3 := G (Pin_R * Sin (A), 0.0, -Pin_R * Cos (A));
         begin
            --  standing, or tipped over outwards
            Shaders.Set (Model, Translation (P) * Rotation_Y (-A) * Rotation_X (-Pins (I).Fall * Pi / 2.0));
            Meshes.Draw (Pin_M);
         end;
      end loop;
      Shaders.Set (Gallery, 0.0);
      Shaders.Set (Model, Identity);
   end Draw;

end Pantheon;
