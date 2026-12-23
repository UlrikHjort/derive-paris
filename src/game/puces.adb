--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Environment_Variables;
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Numerics.Float_Random;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Almanac;
with Figures;
with Meshes;
with Shaders;
with Terrain;

package body Puces is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;
   use Ada.Strings.Unbounded;

   Pi : constant := Ada.Numerics.Pi;

   --  The alley of the Marché Biron, from the Rue des Rosiers end
   A_X : constant Float := (2.3415024 - 2.3522) * 73_260.0;
   A_Z : constant Float := -(48.9026222 - 48.8566) * 111_320.0;
   B_X : constant Float := (2.3438758 - 2.3522) * 73_260.0;
   B_Z : constant Float := -(48.9045059 - 48.8566) * 111_320.0;
   Len : constant Float := Sqrt ((B_X - A_X) ** 2 + (B_Z - A_Z) ** 2);
   Dir : constant Vec3 := ((B_X - A_X) / Len, 0.0, (B_Z - A_Z) / Len);
   Side : constant Vec3 := (-Dir.Z, 0.0, Dir.X);
   Out_Side : constant := 1.0;    --  the tables' front edge from the middle
   Mid_Off  : constant := -0.82;  --  the alley's middle, off the line in OSM

   N_Stalls : constant := 14;
   First_S  : constant := 12.0;
   Step_S   : constant := 7.0;

   type Shape is (Tower, Tin_Car, Sign, Clock, Gramophone, Carafe, Globe,
                  Siphon, Saucepan, Map, Camera, Boules);
   type Item is record
      Name  : Unbounded_String;
      Price : Natural;          --  what the dealer asks at first
      Form  : Shape;
      Main  : Vec3;             --  its colour
   end record;
   function "+" (S : String) return Unbounded_String renames To_Unbounded_String;
   Items : constant array (Shape) of Item :=
     ((+"a little brass Eiffel Tower, a souvenir of the 1889 Exposition", 45, Tower, (0.80, 0.62, 0.28)),
      (+"a tin-plate 2CV with its clockwork key", 60, Tin_Car, (0.35, 0.50, 0.70)),
      (+"an enamel street sign: « Rue Bonaparte, 6e Arr. »", 120, Sign, (0.10, 0.20, 0.48)),
      (+"an Art Deco mantel clock in black marble", 180, Clock, (0.10, 0.10, 0.11)),
      (+"a wind-up gramophone with a brass horn", 250, Gramophone, (0.36, 0.20, 0.10)),
      (+"a bistro carafe and two absinthe glasses", 35, Carafe, (0.72, 0.82, 0.70)),
      (+"a school globe from the 1950s", 90, Globe, (0.62, 0.68, 0.52)),
      (+"a soda siphon in blue glass", 40, Siphon, (0.20, 0.38, 0.75)),
      (+"a copper saucepan from an old Paris kitchen", 55, Saucepan, (0.72, 0.38, 0.20)),
      (+"a metro map of 1937, framed", 75, Map, (0.86, 0.80, 0.66)),
      (+"a box camera in brown bakelite", 50, Camera, (0.28, 0.16, 0.09)),
      (+"a set of old boules in their leather case", 30, Boules, (0.42, 0.26, 0.14)));

   Seller_Names : constant array (1 .. 7) of Unbounded_String :=
     (+"Madame Rose", +"Monsieur Albert", +"Josiane", +"Le père Morel", +"Nadia", +"Gilbert", +"Hélène");

   Owned : array (Shape) of Boolean := (others => False);
   Loaded : Boolean := False;

   --  Haggling
   Is_Haggling : Boolean := False;
   Cur_Stall   : Natural := 0;
   Ask_Now     : Natural := 0;
   First_Ask   : Natural := 0;
   Least       : Natural := 0;    --  the lowest they will go
   Patience    : Integer := 0;
   Pending     : Unbounded_String;
   Gen         : Ada.Numerics.Float_Random.Generator;
   Seeded      : Boolean := False;

   Built : Boolean := False;
   Forms : array (Shape) of Meshes.Mesh;
   Stall_M, Shelf_M : Meshes.Mesh;

   function Rnd return Float is
   begin
      if not Seeded then
         Ada.Numerics.Float_Random.Reset (Gen);
         Seeded := True;
      end if;
      return Ada.Numerics.Float_Random.Random (Gen);
   end Rnd;

   function Open (Hour : Float) return Boolean is
     ((Almanac.Saturday or else Almanac.Sunday or else Almanac.Monday
       or else Ada.Environment_Variables.Exists ("PARIS_PUCES"))
      and then Hour >= 10.0 and then Hour < 18.0);

   --  The stalls: on alternate sides, every few metres
   function Stall_S (I : Positive) return Float is (First_S + Step_S * Float ((I - 1) / 2) + 3.5 * Float ((I - 1) mod 2));
   function Stall_Side (I : Positive) return Float is (if I mod 2 = 1 then 1.0 else -1.0);
   function Stall_Front (I : Positive) return Vec3 is
     ((A_X + Stall_S (I) * Dir.X + (Mid_Off + Stall_Side (I) * Out_Side) * Side.X, 0.0,
       A_Z + Stall_S (I) * Dir.Z + (Mid_Off + Stall_Side (I) * Out_Side) * Side.Z));
   --  which ware, changing from day to day
   function Ware_Of (I : Positive) return Shape is
     (Shape'Val ((I * 5 + Almanac.Day * 7 + Almanac.Month) mod 12));

   function Near_Stall (X, Z : Float; Reach : Float := 2.6) return Natural is
      Best : Natural := 0;
      Best_D : Float := Reach ** 2;
   begin
      for I in 1 .. N_Stalls loop
         declare
            F : constant Vec3 := Stall_Front (I);
            D : constant Float := (F.X - X) ** 2 + (F.Z - Z) ** 2;
         begin
            if D < Best_D then
               Best_D := D;
               Best := I;
            end if;
         end;
      end loop;
      return Best;
   end Near_Stall;

   function Near_Market (X, Z : Float; Reach : Float := 60.0) return Boolean is
      M : constant Float := First_S + Step_S * Float (N_Stalls / 2) / 2.0;
   begin
      return (A_X + M * Dir.X - X) ** 2 + (A_Z + M * Dir.Z - Z) ** 2 < Reach ** 2;
   end Near_Market;

   ---------------------------------------------------------------------------
   --  The shelf file
   ---------------------------------------------------------------------------

   function File return String is
     (Ada.Environment_Variables.Value ("HOME", ".") & "/.derive_shelf");

   procedure Load is
      F : Ada.Text_IO.File_Type;
   begin
      Loaded := True;
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, File);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            L : constant String := Ada.Strings.Fixed.Trim (Ada.Text_IO.Get_Line (F), Ada.Strings.Both);
         begin
            Owned (Shape'Value (L)) := True;
         exception
            when Constraint_Error => null;
         end;
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others =>
         if Ada.Text_IO.Is_Open (F) then
            Ada.Text_IO.Close (F);
         end if;
   end Load;

   procedure Save is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, File);
      for S in Shape loop
         if Owned (S) then
            Ada.Text_IO.Put_Line (F, Shape'Image (S));
         end if;
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others => null;
   end Save;

   procedure Ensure_Loaded is
   begin
      if not Loaded then
         Load;
      end if;
   end Ensure_Loaded;

   function Ware (Stall : Positive) return String is (To_String (Items (Ware_Of (Stall)).Name));
   function Sold (Stall : Positive) return Boolean is
   begin
      Ensure_Loaded;
      return Owned (Ware_Of (Stall));
   end Sold;

   function Bought return Natural is
      N : Natural := 0;
   begin
      Ensure_Loaded;
      for B of Owned loop
         if B then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Bought;

   function Shelf_List return String is
      R : Unbounded_String;
   begin
      Ensure_Loaded;
      for S in Shape loop
         if Owned (S) then
            if Length (R) > 0 then
               Append (R, "; ");
            end if;
            Append (R, Items (S).Name);
         end if;
      end loop;
      return To_String (R);
   end Shelf_List;

   ---------------------------------------------------------------------------
   --  Haggling
   ---------------------------------------------------------------------------

   function Img (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   function Seller (Stall : Positive) return String is
     (To_String (Seller_Names ((Stall - 1) mod Seller_Names'Length + 1)));

   procedure Say (S : String) is
   begin
      Pending := +S;
   end Say;

   procedure Start (Stall : Positive) is
      It : constant Item := Items (Ware_Of (Stall));
      P  : constant Float := Float (It.Price) * (0.85 + 0.4 * Rnd);
   begin
      Ensure_Loaded;
      Cur_Stall := Stall;
      Ask_Now := Natural (P);
      First_Ask := Ask_Now;
      Least := Natural (P * (0.6 + 0.2 * Rnd));
      Patience := 3;
      Is_Haggling := True;
      Say (Seller (Stall) & ": « " & To_String (It.Name) & "? For you, " & Img (Ask_Now) & " euros. »");
   end Start;

   function Haggling return Boolean is (Is_Haggling);
   function Asking return Natural is (Ask_Now);

   function Offer_Of (Swing : Float) return Natural is
     (Natural (Float (Ask_Now) * (0.33 + 0.67 * Float'Max (0.0, Float'Min (1.0, Swing)))));

   procedure Offer (Swing : Float) is
      O  : constant Natural := Offer_Of (Swing);
      Who : constant String := Seller (Cur_Stall);
      S  : constant Shape := Ware_Of (Cur_Stall);
   begin
      if not Is_Haggling then
         return;
      end if;
      if O >= Least then
         Owned (S) := True;
         Save;
         Is_Haggling := False;
         Say (Who & ": « " & Img (O) & "... d'accord, c'est à vous. »  "
              & (if O * 10 < First_Ask * 7 then "A bargain! " else "")
              & "Something to put on a shelf at home");
         return;
      end if;
      --  too low: the further off, the crosser
      if Float (O) < 0.7 * Float (Least) then
         Patience := Patience - 2;
      else
         Patience := Patience - 1;
      end if;
      if Patience <= 0 then
         Is_Haggling := False;
         Say (Who & " waves you away: « Non, non, non... allez, au revoir. »");
         return;
      end if;
      --  they come down a little, never below what they would take
      Ask_Now := Natural'Max (Least, Natural (Float (Ask_Now) - 0.35 * Float (Ask_Now - Least)));
      Say ("You offer " & Img (O) & " euros.  " & Who & ": « " & Img (O) & "?! "
           & (if Float (O) < 0.7 * Float (Least) then "You are joking. " else "Impossible. ")
           & (if Ask_Now = Least then "My last word: " & Img (Ask_Now) & ". »"
              else "I could do " & Img (Ask_Now) & ", for you. »"));
   end Offer;

   procedure Leave is
   begin
      if Is_Haggling then
         Is_Haggling := False;
      end if;
   end Leave;

   procedure Message (Text : out String; Last : out Natural) is
      S : constant String := To_String (Pending);
   begin
      Last := Natural'Min (S'Length, Text'Length);
      Text (Text'First .. Text'First + Last - 1) := S (S'First .. S'First + Last - 1);
      Last := Text'First + Last - 1;
      if S'Length = 0 then
         Last := 0;
      end if;
      Pending := Null_Unbounded_String;
   end Message;

   ---------------------------------------------------------------------------
   --  The things, in their own frame: standing on Y = 0, about 0.3 m
   ---------------------------------------------------------------------------

   Mat_Paint : constant := 15.0;
   Mat_Brass : constant := 38.0;
   Mat_White : constant := 53.0;
   Mat_Dark  : constant := 26.0;
   Mat_Glass : constant := 16.0;
   Mat_Wood  : constant := 13.0;
   Mat_Paper : constant := 58.0;
   Mat_Cloth : constant := 30.0;
   Mat_Crate : constant := 60.0;
   Mat_Iron  : constant := 26.0;

   procedure Ball (C : Vec3; R : Float; Mat : Float) is
      N : constant := 8;
      function P (I, J : Natural) return Vec3 is
         La : constant Float := Pi * Float (I) / Float (N) - Pi / 2.0;
         Lo : constant Float := 2.0 * Pi * Float (J) / Float (N);
      begin
         return C + R * Vec3'(Cos (La) * Cos (Lo), Sin (La), Cos (La) * Sin (Lo));
      end P;
   begin
      for I in 0 .. N - 1 loop
         for J in 0 .. N - 1 loop
            Meshes.Quad (P (I, J), P (I + 1, J), P (I + 1, J + 1), P (I, J + 1), Mat);
         end loop;
      end loop;
   end Ball;

   --  a round thing: a stack of rings from (Y, R) to (Y, R)
   type Profile is array (Positive range <>) of Vec3;   --  (R, Y, unused)
   procedure Turned (P : Profile; Mat : Float; X : Float := 0.0; Z : Float := 0.0) is
      N : constant := 12;
      function V (K : Natural; R, Y : Float) return Vec3 is
        ((X + R * Cos (2.0 * Pi * Float (K) / Float (N)), Y, Z + R * Sin (2.0 * Pi * Float (K) / Float (N))));
   begin
      for I in P'First .. P'Last - 1 loop
         for K in 0 .. N - 1 loop
            Meshes.Quad (V (K, P (I).X, P (I).Y), V (K + 1, P (I).X, P (I).Y),
                         V (K + 1, P (I + 1).X, P (I + 1).Y), V (K, P (I + 1).X, P (I + 1).Y), Mat);
            Meshes.Quad (V (K, P (I + 1).X, P (I + 1).Y), V (K + 1, P (I + 1).X, P (I + 1).Y),
                         V (K + 1, P (I).X, P (I).Y), V (K, P (I).X, P (I).Y), Mat);
         end loop;
      end loop;
   end Turned;

   procedure Build_Form (S : Shape) is
   begin
      Meshes.Start;
      case S is
         when Tower =>
            Meshes.Box (-0.06, 0.06, 0.0, 0.02, -0.06, 0.06, Mat_Wood);
            Meshes.Box (-0.05, 0.05, 0.02, 0.08, -0.05, 0.05, Mat_Brass, Top_Inset_X => 0.025,
                        Top_Inset_Front => 0.025, Top_Inset_Back => 0.025);
            Meshes.Box (-0.025, 0.025, 0.08, 0.20, -0.025, 0.025, Mat_Brass, Top_Inset_X => 0.015,
                        Top_Inset_Front => 0.015, Top_Inset_Back => 0.015);
            Meshes.Box (-0.01, 0.01, 0.20, 0.32, -0.01, 0.01, Mat_Brass, Top_Inset_X => 0.008,
                        Top_Inset_Front => 0.008, Top_Inset_Back => 0.008);
         when Tin_Car =>
            Meshes.Box (-0.13, 0.13, 0.025, 0.08, -0.06, 0.06, Mat_Paint);
            Meshes.Box (-0.08, 0.06, 0.08, 0.13, -0.055, 0.055, Mat_Paint, Top_Inset_X => 0.02);
            Meshes.Box (-0.079, 0.059, 0.085, 0.12, -0.056, 0.056, Mat_Glass);
            for SX of Profile'((-0.08, 0.0, 0.0), (0.08, 0.0, 0.0)) loop
               Meshes.Box (SX.X - 0.025, SX.X + 0.025, 0.0, 0.05, -0.065, 0.065, Mat_Dark);
            end loop;
         when Sign =>
            Meshes.Box (-0.25, 0.25, 0.0, 0.18, -0.01, 0.01, Mat_Paint);
            Meshes.Box (-0.23, 0.23, 0.02, 0.16, -0.012, 0.012, Mat_White);
            Meshes.Box (-0.21, 0.21, 0.035, 0.145, -0.014, 0.014, Mat_Paint);
            for K in 0 .. 9 loop   --  the letters, white strokes
               Meshes.Box (-0.17 + 0.034 * Float (K), -0.15 + 0.034 * Float (K), 0.07, 0.12,
                           -0.016, 0.016, Mat_White);
            end loop;
         when Clock =>
            Meshes.Box (-0.16, 0.16, 0.0, 0.05, -0.06, 0.06, Mat_Paint);
            Meshes.Box (-0.09, 0.09, 0.05, 0.24, -0.05, 0.05, Mat_Paint);
            Meshes.Box (-0.07, 0.07, 0.08, 0.22, -0.052, 0.045, Mat_White);
            Meshes.Box (-0.004, 0.004, 0.15, 0.21, -0.056, -0.05, Mat_Dark);
            Meshes.Box (-0.004, 0.045, 0.146, 0.154, -0.056, -0.05, Mat_Dark);
            Meshes.Box (-0.11, 0.11, 0.24, 0.26, -0.06, 0.06, Mat_Brass);
         when Gramophone =>
            Meshes.Box (-0.15, 0.15, 0.0, 0.12, -0.15, 0.15, Mat_Paint);
            Turned (((0.13, 0.12, 0.0), (0.13, 0.125, 0.0)), Mat_Dark);
            Meshes.Box (-0.012, 0.012, 0.12, 0.2, 0.08, 0.1, Mat_Brass);
            Turned (((0.015, 0.0, 0.0), (0.05, 0.2, 0.0), (0.16, 0.3, 0.0)), Mat_Brass, 0.0, 0.0);
         when Carafe =>
            Turned (((0.06, 0.0, 0.0), (0.07, 0.08, 0.0), (0.06, 0.16, 0.0), (0.025, 0.2, 0.0),
                     (0.03, 0.26, 0.0)), Mat_Glass, -0.05, 0.0);
            for X of Profile'((0.06, 0.0, 0.0), (0.12, 0.0, 0.0)) loop
               Turned (((0.025, 0.0, 0.0), (0.022, 0.05, 0.0), (0.035, 0.12, 0.0)), Mat_Glass, X.X, 0.04);
            end loop;
         when Globe =>
            Meshes.Box (-0.07, 0.07, 0.0, 0.02, -0.07, 0.07, Mat_Wood);
            Meshes.Box (-0.008, 0.008, 0.02, 0.1, -0.008, 0.008, Mat_Brass);
            Ball ((0.0, 0.22, 0.0), 0.13, Mat_Paint);
            Turned (((0.14, 0.21, 0.0), (0.14, 0.23, 0.0)), Mat_Brass);
         when Siphon =>
            Turned (((0.05, 0.0, 0.0), (0.05, 0.22, 0.0), (0.035, 0.25, 0.0)), Mat_Paint);
            Meshes.Box (-0.03, 0.03, 0.25, 0.3, -0.03, 0.03, Mat_White);
            Meshes.Box (0.02, 0.07, 0.27, 0.285, -0.01, 0.01, Mat_White);
         when Saucepan =>
            Turned (((0.0, 0.0, 0.0), (0.12, 0.0, 0.0), (0.12, 0.09, 0.0)), Mat_Paint);
            Meshes.Box (0.11, 0.32, 0.075, 0.09, -0.012, 0.012, Mat_Iron);
         when Map =>
            Meshes.Box (-0.2, 0.2, 0.0, 0.3, -0.012, 0.012, Mat_Wood);
            Meshes.Box (-0.18, 0.18, 0.02, 0.28, -0.014, 0.012, Mat_Paint);
            for K in 0 .. 5 loop   --  the lines
               Meshes.Box (-0.16 + 0.05 * Float (K), -0.15 + 0.05 * Float (K), 0.04, 0.26, -0.016, -0.014,
                           (if K mod 2 = 0 then 86.0 else 26.0));
               Meshes.Box (-0.16, 0.16, 0.06 + 0.035 * Float (K), 0.065 + 0.035 * Float (K), -0.016, -0.014,
                           (if K mod 2 = 0 then 57.0 else 86.0));
            end loop;
         when Camera =>
            Meshes.Box (-0.07, 0.07, 0.0, 0.13, -0.06, 0.06, Mat_Paint);
            Turned (((0.03, 0.0, 0.0), (0.03, 0.02, 0.0)), Mat_Dark);
            Meshes.Box (-0.025, 0.025, 0.04, 0.09, -0.08, -0.06, Mat_Glass);
            Meshes.Box (-0.03, 0.03, 0.13, 0.15, -0.01, 0.01, Mat_Dark);
         when Boules =>
            Meshes.Box (-0.15, 0.15, 0.0, 0.09, -0.06, 0.06, Mat_Paint);
            for K in 0 .. 2 loop
               Ball ((-0.09 + 0.09 * Float (K), 0.1, 0.0), 0.04, Mat_Brass);
            end loop;
      end case;
      Meshes.Finish (Forms (S));
   end Build_Form;

   procedure Build is
   begin
      for S in Shape loop
         Build_Form (S);
      end loop;
      --  a stall, in its frame: the table's front edge at Z = 0, the
      --  aisle towards -Z; the dealer stands behind it
      Meshes.Start;
      Meshes.Box (-0.9, 0.9, 0.76, 0.8, 0.0, 0.6, Mat_Crate);
      Meshes.Box (-0.88, 0.88, 0.0, 0.76, 0.02, 0.58, Mat_Cloth);   --  the cloth over it
      --  crates and a trunk beside it
      Meshes.Box (0.95, 1.4, 0.0, 0.35, 0.1, 0.55, Mat_Crate);
      Meshes.Box (-1.45, -0.95, 0.0, 0.45, 0.1, 0.6, Mat_Wood);
      Meshes.Box (-1.45, -0.95, 0.45, 0.5, 0.1, 0.6, Mat_Brass);
      --  the poles and the awning, sloping down to the aisle
      for X of Profile'((-0.95, 0.0, 0.0), (0.95, 0.0, 0.0)) loop
         Meshes.Box (X.X - 0.025, X.X + 0.025, 0.0, 2.3, 1.15, 1.2, Mat_Iron);
         Meshes.Box (X.X - 0.025, X.X + 0.025, 0.0, 2.1, -0.15, -0.1, Mat_Iron);
      end loop;
      Meshes.Quad ((-1.1, 2.1, -0.3), (1.1, 2.1, -0.3), (1.1, 2.32, 1.25), (-1.1, 2.32, 1.25), Mat_Cloth);
      Meshes.Quad ((-1.1, 2.32, 1.25), (1.1, 2.32, 1.25), (1.1, 2.1, -0.3), (-1.1, 2.1, -0.3), Mat_Cloth);
      --  old frames and a mirror hung at the back, behind the dealer
      Meshes.Box (-0.9, -0.3, 1.0, 1.7, 1.12, 1.15, Mat_Wood);
      Meshes.Box (-0.85, -0.35, 1.05, 1.65, 1.11, 1.12, Mat_Glass);
      Meshes.Box (0.35, 0.9, 1.1, 1.55, 1.12, 1.15, Mat_Brass);
      Meshes.Box (0.4, 0.85, 1.15, 1.5, 1.11, 1.12, Mat_Paper);
      Meshes.Finish (Stall_M);
      --  the bookcase at home: its front at Z = 0, its back on the wall
      Meshes.Start;
      Meshes.Box (-0.85, -0.82, 0.0, 1.9, 0.0, 0.35, Mat_Paint);
      Meshes.Box (0.82, 0.85, 0.0, 1.9, 0.0, 0.35, Mat_Paint);
      Meshes.Box (-0.85, 0.85, 0.0, 1.9, 0.33, 0.35, Mat_Paint);
      for Y of Profile'((0.0, 0.08, 0.0), (0.0, 0.42, 0.0), (0.0, 0.92, 0.0), (0.0, 1.42, 0.0), (0.0, 1.88, 0.0)) loop
         Meshes.Box (-0.82, 0.82, Y.Y - 0.025, Y.Y, 0.0, 0.33, Mat_Paint);
      end loop;
      Meshes.Box (-0.85, 0.85, 0.0, 0.06, 0.0, 0.35, Mat_Paint);
      Meshes.Finish (Shelf_M);
      Built := True;
   end Build;

   Awnings : constant array (0 .. 4) of Vec3 :=
     ((0.62, 0.15, 0.12), (0.15, 0.35, 0.22), (0.80, 0.62, 0.25), (0.20, 0.28, 0.50), (0.45, 0.40, 0.36));
   Coats : constant array (0 .. 6) of Vec3 :=
     ((0.40, 0.18, 0.22), (0.22, 0.22, 0.24), (0.55, 0.45, 0.30), (0.15, 0.25, 0.40),
      (0.60, 0.30, 0.15), (0.30, 0.35, 0.25), (0.70, 0.68, 0.62));
   Skins : constant array (0 .. 3) of Vec3 :=
     ((0.86, 0.68, 0.56), (0.76, 0.57, 0.44), (0.58, 0.40, 0.29), (0.40, 0.27, 0.19));

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Vec3; Hour : Float) is
   begin
      if not Open (Hour) or else not Near_Market (Cam.X, Cam.Z, 220.0) then
         return;
      end if;
      Ensure_Loaded;
      if not Built then
         Build;
      end if;
      for I in 1 .. N_Stalls loop
         declare
            F   : Vec3 := Stall_Front (I);
            --  the stall faces the aisle: its -Z towards the middle
            In_X : constant Float := -Stall_Side (I) * Side.X;
            In_Z : constant Float := -Stall_Side (I) * Side.Z;
            Yaw : constant Float := Arctan (In_X, -In_Z);
            M   : Mat4;
            W   : constant Shape := Ware_Of (I);
         begin
            F.Y := Terrain.Height (F.X, F.Z);
            M := Translation (F) * Rotation_Y (-Yaw);
            Shaders.Set (Paint, Awnings ((I * 3) mod Awnings'Length));
            Shaders.Set (Model, M);
            Meshes.Draw (Stall_M);
            if not Owned (W) then
               Shaders.Set (Paint, Items (W).Main);
               Shaders.Set (Model, M * Translation ((0.0, 0.8, 0.28)));
               Meshes.Draw (Forms (W));
            end if;
            --  and a few other things on the table, not for haggling
            Shaders.Set (Paint, Items (Shape'Val ((I * 7 + 3) mod 12)).Main);
            Shaders.Set (Model, M * Translation ((-0.55, 0.8, 0.35)) * Rotation_Y (0.4));
            Meshes.Draw (Forms (Shape'Val ((I * 7 + 3) mod 12)));
            Shaders.Set (Paint, Items (Shape'Val ((I * 11 + 1) mod 12)).Main);
            Shaders.Set (Model, M * Translation ((0.55, 0.8, 0.38)) * Rotation_Y (-0.3));
            Meshes.Draw (Forms (Shape'Val ((I * 11 + 1) mod 12)));
            Figures.Set_Locations ((Model, Paint, Skin, Legs));
            Figures.Person (M * Translation ((0.15, 0.0, 0.85)),
                            Coats (I mod Coats'Length), Skins ((I * 5) mod 4),
                            (0.18, 0.18, 0.20),
                            Hat => (if I mod 3 = 0 then Figures.Cap else Figures.None),
                            Hat_Colour => (0.25, 0.20, 0.16),
                            Arm_Up => (if Is_Haggling and then Cur_Stall = I then 0.5 else 0.0));
         end;
      end loop;
      Shaders.Set (Model, Identity);
   end Draw;

   procedure Draw_Shelf (Model, Paint : GL.GLint; Origin, Along, Inward : Vec3;
                         Floor_Y, S, D : Float) is
      Base : constant Vec3 := Origin + S * Along + D * Inward + Vec3'(0.0, Floor_Y, 0.0);
      --  the bookcase stands against the end wall, facing down the room
      Fwd  : constant Vec3 := (if S < 1.0 then Along else (-1.0) * Along);
      Yaw  : constant Float := Arctan (Fwd.X, -Fwd.Z);
      M    : constant Mat4 := Translation (Base) * Rotation_Y (-Yaw);
      K    : Natural := 0;
   begin
      Ensure_Loaded;
      if not Built then
         Build;
      end if;
      Shaders.Set (Model, M);
      Shaders.Set (Paint, Vec3'(0.30, 0.18, 0.10));
      Meshes.Draw (Shelf_M);
      for Sh in Shape loop
         if Owned (Sh) then
            declare
               Row : constant Natural := K / 4;
               Col : constant Natural := K mod 4;
            begin
               Shaders.Set (Paint, Items (Sh).Main);
               Shaders.Set (Model, M * Translation ((-0.6 + 0.4 * Float (Col), 0.42 + 0.5 * Float (Row), 0.18)));
               Meshes.Draw (Forms (Sh));
               K := K + 1;
            end;
         end if;
      end loop;
      Shaders.Set (Model, Identity);
   end Draw_Shelf;

end Puces;
