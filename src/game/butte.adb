--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Strings.Unbounded;

with Almanac;
with Figures;
with Meshes;
with Shaders;
with Terrain;

package body Butte is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;
   use Ada.Strings.Unbounded;

   Pi : constant := Ada.Numerics.Pi;

   function LX (Lon : Float) return Float is ((Lon - 2.3522) * 73_260.0);
   function LZ (Lat : Float) return Float is (-(Lat - 48.8566) * 111_320.0);

   --  The top of the main steps, below the parvis; the guitarist a little
   --  further down, facing up at the people sitting there; the parvis;
   --  the sellers' place at the foot, by the Square Louise-Michel
   Steps_X : constant Float := LX (2.34315);
   Steps_Z : constant Float := LZ (48.88603);
   Busk_X  : constant Float := LX (2.34316);
   Busk_Z  : constant Float := LZ (48.88588);
   Parvis_X : constant Float := LX (2.34300);
   Parvis_Z : constant Float := LZ (48.88618);
   Foot_X  : constant Float := LX (2.34322);
   Foot_Z  : constant Float := LZ (48.88470);
   Seen    : constant := 170.0;

   N_Seats : constant := 44;
   type Seat is record
      X, Z, Yaw, Lean : Float := 0.0;
      Cloth, Skin, Legs : Vec3 := (0.0, 0.0, 0.0);
      Order : Float := 0.0;      --  0 .. 1: who is there first, as the crowd grows
   end record;
   Seats : array (1 .. N_Seats) of Seat;

   type Seller is record
      P, Home : Vec3 := (0.0, 0.0, 0.0);
      Yaw : Float := 0.0;
      Walk : Float := 0.0;
   end record;
   Sellers : array (1 .. 3) of Seller;

   type Approach is (Idle, Coming, Talking, Tied, Done);
   State : Approach := Idle;
   Chaser : Positive := 1;
   Still_T : Float := 0.0;
   Rest_T  : Float := 0.0;      --  after you have gone: before they try again
   Last_X, Last_Z : Float := 0.0;

   Started : Boolean := False;
   Near_Now : Boolean := False;
   Crowd   : Float := 0.0;      --  0 .. 1: how many sit on the steps
   Playing : Boolean := False;
   Selling : Boolean := False;
   Tune_Now : Natural := 0;
   Level, Pan : Float := 0.0;
   Strum : Float := 0.0;
   Sunset_Told : Boolean := False;
   Pending : Unbounded_String;

   Seed : Natural := 7;
   function Rnd return Float is
   begin
      Seed := (Seed * 75 + 74) mod 65537;
      return Float (Seed) / 65537.0;
   end Rnd;

   Cloths : constant array (0 .. 9) of Vec3 :=
     ((0.15, 0.18, 0.30), (0.55, 0.10, 0.12), (0.20, 0.20, 0.22), (0.70, 0.62, 0.48), (0.18, 0.35, 0.25),
      (0.80, 0.78, 0.72), (0.40, 0.22, 0.35), (0.85, 0.55, 0.15), (0.30, 0.42, 0.60), (0.10, 0.10, 0.10));
   Skins : constant array (0 .. 3) of Vec3 :=
     ((0.86, 0.68, 0.56), (0.76, 0.57, 0.44), (0.58, 0.40, 0.29), (0.40, 0.27, 0.19));
   Jeans : constant array (0 .. 3) of Vec3 :=
     ((0.16, 0.22, 0.38), (0.12, 0.12, 0.14), (0.40, 0.36, 0.30), (0.22, 0.30, 0.48));

   procedure Start is
      K : Natural := 0;
   begin
      --  rows across the top of the steps and along the parvis' edge,
      --  facing the view (south), a little turned this way and that
      for Row in 0 .. 3 loop
         for Col in 0 .. 10 loop
            K := K + 1;
            if K <= N_Seats then
               Seats (K) :=
                 (X => Steps_X - 14.0 + 2.8 * Float (Col) + 1.2 * (Rnd - 0.5),
                  Z => Steps_Z - 1.6 * Float (Row) + 0.4 * (Rnd - 0.5),
                  Yaw => Pi + 0.5 * (Rnd - 0.5),
                  Lean => -0.15 + 0.2 * Rnd,
                  Cloth => Cloths (Natural (Float'Floor (Rnd * 9.99))),
                  Skin => Skins (Natural (Float'Floor (Rnd * 3.99))),
                  Legs => Jeans (Natural (Float'Floor (Rnd * 3.99))),
                  Order => Rnd);
            end if;
         end loop;
      end loop;
      for I in Sellers'Range loop
         Sellers (I).Home := (Foot_X + 3.5 * Float (I - 2), 0.0, Foot_Z + 1.5 * Float (I mod 2));
         Sellers (I).P := Sellers (I).Home;
         Sellers (I).Yaw := Pi;
      end loop;
      Started := True;
   end Start;

   procedure Say (S : String) is
   begin
      Pending := To_Unbounded_String (S);
   end Say;

   procedure Update (Dt, Hour, Rain : Float; Cam : Vec3; Cam_Yaw : Float;
                     Walking : Boolean; Walk_X, Walk_Z : Float) is
      Sun : constant Vec3 := Almanac.Sun (Hour);
   begin
      Near_Now := (Cam.X - Steps_X) ** 2 + (Cam.Z - Steps_Z) ** 2 < Seen ** 2;
      Level := 0.0;
      Tune_Now := 0;
      if not Near_Now then
         State := Idle;
         Sunset_Told := False;
         return;
      end if;
      if not Started then
         Start;
      end if;
      --  how many sit out: a few by day, many in the evening, most as the
      --  sun goes down; nobody in the rain or the small hours
      Crowd :=
        (if Rain > 0.2 or else Hour < 9.0 or else Hour > 23.5 then 0.0
         elsif Sun.Y < 0.12 and then Sun.Y > -0.05 and then Hour > 12.0 then 1.0
         elsif Hour > 17.0 then 0.75
         else 0.3);
      Playing := Rain < 0.2 and then Hour >= 11.0 and then Hour < 22.5;
      Selling := Rain < 0.2 and then Hour >= 10.0 and then Hour < 20.0;
      Strum := Strum + Dt;
      --  the guitar, heard to 35 m
      if Playing then
         declare
            DX : constant Float := Busk_X - Cam.X;
            DZ : constant Float := Busk_Z - Cam.Z;
            D  : constant Float := Sqrt (DX * DX + DZ * DZ);
         begin
            if D < 35.0 then
               Tune_Now := (if Almanac.Christmas then 8 else 2);
               Level := 1.0 - D / 35.0;
               Pan := (DX * Cos (Cam_Yaw) + DZ * Sin (Cam_Yaw)) / Float'Max (0.5, D);
            end if;
         end;
      end if;
      --  the view at sunset, told once on the parvis
      if Walking and then Sun.Y < 0.1 and then Sun.Y > -0.03 and then Hour > 12.0 and then not Sunset_Told
        and then (Walk_X - Parvis_X) ** 2 + (Walk_Z - Parvis_Z) ** 2 < 40.0 ** 2
      then
         Sunset_Told := True;
         Say ("Sunset from the Butte: all Paris below you, going gold, then grey");
      end if;
      --  the bracelet sellers
      Rest_T := Float'Max (0.0, Rest_T - Dt);
      for S of Sellers loop
         S.Walk := 0.0;
      end loop;
      if not Selling or else not Walking then
         State := Idle;
      else
         declare
            C : Seller renames Sellers (Chaser);
            DX : constant Float := Walk_X - C.P.X;
            DZ : constant Float := Walk_Z - C.P.Z;
            D  : constant Float := Sqrt (DX * DX + DZ * DZ);
            Moved : constant Float := Sqrt ((Walk_X - Last_X) ** 2 + (Walk_Z - Last_Z) ** 2);
         begin
            case State is
               when Idle =>
                  --  the nearest of them comes over
                  if Rest_T = 0.0 then
                     for I in Sellers'Range loop
                        if (Walk_X - Sellers (I).P.X) ** 2 + (Walk_Z - Sellers (I).P.Z) ** 2 < 10.0 ** 2 then
                           Chaser := I;
                           State := Coming;
                           exit;
                        end if;
                     end loop;
                  end if;
               when Coming | Talking | Tied =>
                  if D > 1.0 then
                     C.Yaw := Arctan (DX, -DZ);
                  end if;
                  if D > 12.0 or else (State /= Coming and then D > 4.0) then
                     Say (if State = Tied then "You walk off down the hill, a string bracelet the richer:"
                                                 & " « Hé, my friend, five euros ! »"
                          else "« OK, OK, no problem... bonne journée ! »");
                     State := Done;
                     Rest_T := 90.0;
                  elsif D > 1.1 and then State = Coming then
                     declare
                        Step : constant Float := Float'Min (D - 1.0, 1.4 * Dt);
                     begin
                        C.P := C.P + Vec3'(Step * DX / D, 0.0, Step * DZ / D);
                        C.Walk := 1.0;
                     end;
                  elsif State = Coming then
                     State := Talking;
                     Still_T := 0.0;
                     Say ("A man with a fistful of coloured threads: « Hello my friend!  Where you from?"
                          & "  For you, a bracelet, for the friendship, gratuit! »");
                  elsif State = Talking then
                     if Moved < 0.02 then
                        Still_T := Still_T + Dt;
                     else
                        Still_T := 0.0;
                     end if;
                     if Still_T > 3.5 then
                        State := Tied;
                        Say ("Before you can say no he has knotted a string bracelet round your wrist:"
                             & " « Voilà!  Five euros, my friend. »  (Space: pay; or walk on)");
                     end if;
                  end if;
               when Done =>
                  --  back to his place
                  declare
                     HX : constant Float := C.Home.X - C.P.X;
                     HZ : constant Float := C.Home.Z - C.P.Z;
                     H  : constant Float := Sqrt (HX * HX + HZ * HZ);
                  begin
                     if H > 0.2 then
                        C.P := C.P + Vec3'(Float'Min (H, 1.0 * Dt) * HX / H, 0.0, Float'Min (H, 1.0 * Dt) * HZ / H);
                        C.Yaw := Arctan (HX, -HZ);
                        C.Walk := 1.0;
                     else
                        State := Idle;
                     end if;
                  end;
            end case;
         end;
      end if;
      Last_X := Walk_X;
      Last_Z := Walk_Z;
   end Update;

   procedure Message (Text : out String; Last : out Natural) is
      S : constant String := To_String (Pending);
      N : constant Natural := Natural'Min (S'Length, Text'Length);
   begin
      Text (Text'First .. Text'First + N - 1) := S (S'First .. S'First + N - 1);
      Last := (if N = 0 then 0 else Text'First + N - 1);
      Pending := Null_Unbounded_String;
   end Message;

   function Asking return Boolean is (State = Tied);

   procedure Pay is
   begin
      if State = Tied then
         State := Done;
         Rest_T := 600.0;   --  (word gets round: they leave you be)
         Say ("You give him five euros: « Merci, mon ami, bonne chance ! »  The bracelet stays on");
      end if;
   end Pay;

   function Busker return Natural is (Tune_Now);
   function Busker_Level return Float is (Level);
   function Busker_Pan return Float is (Pan);

   Built : Boolean := False;
   Things : Meshes.Mesh;

   procedure Build is
   begin
      --  the guitarist's open case for coins, and his little amplifier,
      --  in his own frame (facing -Z)
      Meshes.Start;
      Meshes.Box (-0.25, 0.25, 0.0, 0.08, -0.9, -0.55, 26.0);
      Meshes.Box (-0.22, 0.22, 0.02, 0.085, -0.87, -0.58, 86.0);   --  its red lining
      Meshes.Box (0.45, 0.75, 0.0, 0.35, -0.15, 0.1, 26.0);
      Meshes.Box (0.47, 0.73, 0.06, 0.3, -0.155, -0.15, 17.0);
      Meshes.Finish (Things);
      Built := True;
   end Build;

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Vec3) is
      pragma Unreferenced (Cam);
   begin
      if not Near_Now or else not Started then
         return;
      end if;
      if not Built then
         Build;
      end if;
      Figures.Set_Locations ((Model, Paint, Skin, Legs));
      for S of Seats loop
         if S.Order < Crowd then
            Figures.Seated (Translation ((S.X, Terrain.Height (S.X, S.Z), S.Z)) * Rotation_Y (-S.Yaw),
                            S.Cloth, S.Skin, S.Legs, 0.32, S.Lean);
         end if;
      end loop;
      if Playing then
         declare
            M : constant Mat4 := Translation ((Busk_X, Terrain.Height (Busk_X, Busk_Z), Busk_Z));
         begin
            --  facing up the hill at his audience, swaying a little
            Figures.Person (M * Rotation_Y (0.08 * Sin (2.2 * Strum)), (0.12, 0.12, 0.14), (0.58, 0.40, 0.29),
                            (0.16, 0.22, 0.38), Hat => Figures.Cap, Hat_Colour => (0.6, 0.15, 0.1),
                            Prop => Figures.Guitar);
            Shaders.Set (Model, M);
            Meshes.Draw (Things);
         end;
      end if;
      if Selling then
         for S of Sellers loop
            Figures.Person (Translation ((S.P.X, Terrain.Height (S.P.X, S.P.Z), S.P.Z)) * Rotation_Y (-S.Yaw),
                            (0.85, 0.82, 0.75), (0.40, 0.27, 0.19), (0.18, 0.18, 0.20),
                            Stride => S.Walk * 0.5 * Sin (9.0 * Strum),
                            Arm_Up => (if State = Talking or else State = Tied then 0.6 else 0.15));
         end loop;
      end if;
      Shaders.Set (Model, Identity);
   end Draw;

end Butte;
