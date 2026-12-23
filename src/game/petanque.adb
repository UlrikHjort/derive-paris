--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Environment_Variables;
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Numerics.Float_Random;
with Ada.Strings.Fixed;
with Ada.Text_IO;

with Almanac;
with Figures;
with Meshes;
with Shaders;
with Terrain;

package body Petanque is

   use Math3D;
   use Ada.Numerics.Elementary_Functions;

   Pi : constant := Ada.Numerics.Pi;

   --  Two pistes.  The gravel of the Place Dauphine, a triangle: its point
   --  by the Pont Neuf, its base by the Palais de Justice; the piste runs
   --  down its middle.  And the sand of the Arènes de Lutèce, the Roman
   --  arena, across from the west to the stage.  The circle is a third of
   --  the way along.
   type Site is (Dauphine, Arenes);
   type Ends is record
      Apex_Lat, Apex_Lon, Base_Lat, Base_Lon : Float;
   end record;
   Pistes : constant array (Site) of Ends :=
     (Dauphine => (48.85679, 2.34198, 48.85638, 2.34291),
      Arenes   => (48.84505, 2.352625, 48.84505, 2.353075));
   At_Site : Site := Dauphine;
   Apex_X, Apex_Z, Len : Float := 0.0;
   Dir, Side : Vec3 := (0.0, 0.0, 0.0);   --  Side: to the right, looking down the piste
   C_X, C_Z, Piste_Yaw : Float := 0.0;

   procedure Set_Site (S : Site) is
      E : Ends renames Pistes (S);
      Base_X : constant Float := (E.Base_Lon - 2.3522) * 73_260.0;
      Base_Z : constant Float := -(E.Base_Lat - 48.8566) * 111_320.0;
   begin
      At_Site := S;
      Apex_X := (E.Apex_Lon - 2.3522) * 73_260.0;
      Apex_Z := -(E.Apex_Lat - 48.8566) * 111_320.0;
      Len := Sqrt ((Base_X - Apex_X) ** 2 + (Base_Z - Apex_Z) ** 2);
      Dir := ((Base_X - Apex_X) / Len, 0.0, (Base_Z - Apex_Z) / Len);
      Side := (-Dir.Z, 0.0, Dir.X);
      C_X := Apex_X + 0.3 * Len * Dir.X;
      C_Z := Apex_Z + 0.3 * Len * Dir.Z;
      Piste_Yaw := Arctan (Dir.X, -Dir.Z);
   end Set_Site;

   function Circle_Of (S : Site) return Vec3 is
      E : Ends renames Pistes (S);
      AX : constant Float := (E.Apex_Lon - 2.3522) * 73_260.0;
      AZ : constant Float := -(E.Apex_Lat - 48.8566) * 111_320.0;
      BX : constant Float := (E.Base_Lon - 2.3522) * 73_260.0;
      BZ : constant Float := -(E.Base_Lat - 48.8566) * 111_320.0;
   begin
      return (AX + 0.3 * (BX - AX), 0.0, AZ + 0.3 * (BZ - AZ));
   end Circle_Of;

   Seen  : constant := 150.0;   --  drawn and played this near
   Decel : constant := 1.6;     --  rolling on the gravel, m/s²
   Winning : constant := 13;

   type Team is (Theirs, Ours);   --  Marcel and Jojo; Lucien (and you)
   type Man is (Marcel, Jojo, Lucien, You, Nobody);

   R_Boule : constant := 0.045;   --  (a touch large, to be seen)
   R_Jack  : constant := 0.022;

   type Ball is record
      P, V      : Vec3 := (0.0, 0.0, 0.0);
      From, Land, Way : Vec3 := (0.0, 0.0, 0.0);
      T, Flight, Arc, Roll_V : Float := 0.0;
      Thrown, Flying, Rolling, Dead : Boolean := False;
   end record;

   --  0: the cochonnet; 1 .. 4 Marcel's and Jojo's; 5 .. 8 Lucien's (and
   --  yours, 5 and 7, when you play)
   subtype Index is Natural range 0 .. 8;
   Balls : array (Index) of Ball;

   function Owner (N : Index) return Team is (if N <= 4 then Theirs else Ours);
   function Radius (N : Index) return Float is (if N = 0 then R_Jack else R_Boule);

   Is_Joined   : Boolean := False;
   Awaiting    : Boolean := False;   --  your boule next
   Score       : array (Team) of Natural := (others => 0);
   Starter     : Team := Theirs;
   Wait        : Float := 3.0;       --  before the next throw
   Between     : Float := 0.0;       --  after a mène is counted
   Game_Over   : Boolean := False;
   Last_Thrown : Integer := -1;      --  to say how it lay, once still
   Thrower     : Man := Nobody;      --  in the circle, swinging
   Windup      : Float := 0.0;
   Pending     : Index := 0;
   Pending_Yaw, Pending_D : Float := 0.0;
   Pending_Shot : Boolean := False;
   Near_Now    : Boolean := False;

   Msg     : String (1 .. 300);
   Msg_Len : Natural := 0;

   Gen : Ada.Numerics.Float_Random.Generator;
   Seeded : Boolean := False;
   function Rnd return Float is (Ada.Numerics.Float_Random.Random (Gen));
   function Gauss return Float is (2.0 * (Rnd + Rnd + Rnd - 1.5));

   procedure Say (Text : String) is
      N : constant Natural := Natural'Min (Text'Length, Msg'Length);
   begin
      if Is_Joined then
         Msg (1 .. N) := Text (Text'First .. Text'First + N - 1);
         Msg_Len := N;
      end if;
   end Say;

   procedure Message (Text : out String; Last : out Natural) is
      N : constant Natural := Natural'Min (Msg_Len, Text'Length);
   begin
      Text (Text'First .. Text'First + N - 1) := Msg (1 .. N);
      Last := Text'First + N - 1;
      if N = 0 then
         Last := 0;
      end if;
      Msg_Len := 0;
   end Message;

   --  (at the Arènes it is Dédé and Momo against Paulo)
   function Name (M : Man) return String is
     (case M is
         when Marcel => (if At_Site = Arenes then "Dédé" else "Marcel"),
         when Jojo => (if At_Site = Arenes then "Momo" else "Jojo"),
         when Lucien => (if At_Site = Arenes then "Paulo" else "Lucien"),
         when You => "You", when Nobody => "");

   function Them return String is (Name (Marcel) & " and " & Name (Jojo));

   function Team_Name (T : Team) return String is
     (case T is
         when Theirs => Them,
         when Ours => (if Is_Joined then "you and " & Name (Lucien) else Name (Lucien)));

   function Partner return String is (Name (Lucien));
   function Hint return String is
     (if At_Site = Arenes
      then "Pétanque on the sand of the Roman arena (Space: ask to join)"
      else "Old men playing pétanque under the chestnut trees (Space: ask to join)");

   ---------------------------------------------------------------------------
   --  Your record against each pair, and the rounds bought at the café
   --  after (kept in ~/.derive_petanque)
   ---------------------------------------------------------------------------

   type Tally is record
      Won, Lost : Natural := 0;
   end record;
   Record_Of : array (Site) of Tally;
   Record_Read : Boolean := False;

   function Record_File return String is
     (Ada.Environment_Variables.Value ("HOME", ".") & "/.derive_petanque");

   procedure Read_Record is
      F : Ada.Text_IO.File_Type;
   begin
      Record_Read := True;
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Record_File);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            L : constant String := Ada.Text_IO.Get_Line (F);
            S1 : constant Natural := Ada.Strings.Fixed.Index (L, " ");
            S2 : constant Natural := (if S1 = 0 then 0 else Ada.Strings.Fixed.Index (L (S1 + 1 .. L'Last), " "));
         begin
            if S2 > 0 then
               Record_Of (Site'Value (L (L'First .. S1 - 1))) :=
                 (Won => Natural'Value (L (S1 + 1 .. S2 - 1)), Lost => Natural'Value (L (S2 + 1 .. L'Last)));
            end if;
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
   end Read_Record;

   procedure Write_Record is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Record_File);
      for S in Site loop
         Ada.Text_IO.Put_Line (F, Site'Image (S) & Natural'Image (Record_Of (S).Won)
                               & Natural'Image (Record_Of (S).Lost));
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others => null;
   end Write_Record;

   function Record_Line return String is
      T : constant Tally := Record_Of (At_Site);
   begin
      if T.Won + T.Lost = 0 then
         return "";
      end if;
      return "  (Against them so far:" & Natural'Image (T.Won) & " won," & Natural'Image (T.Lost) & " lost)";
   end Record_Line;

   function Thrower_Of (N : Index) return Man is
   begin
      if N = 0 then
         return (if Starter = Theirs then Marcel else Lucien);
      elsif N <= 4 then
         return (if N mod 2 = 1 then Marcel else Jojo);
      elsif Is_Joined and then N mod 2 = 1 then
         return You;
      else
         return Lucien;
      end if;
   end Thrower_Of;

   --  after lunch until dusk (in winter they go home early)
   function Open (Hour, Rain : Float) return Boolean is
     (Hour >= 13.5 and then Hour < 19.5 and then Rain < 0.2
      and then Almanac.Sun (Hour).Y > 0.06);

   function Near_Circle (X, Z : Float; Reach : Float := 7.0) return Boolean is
     ((X - C_X) ** 2 + (Z - C_Z) ** 2 < Reach ** 2);

   function Joined return Boolean is (Is_Joined);

   function Distance_Of (Power : Float) return Float is (3.0 + 9.0 * Power);

   procedure Circle (X, Z, Yaw : out Float) is
   begin
      X := C_X;
      Z := C_Z;
      Yaw := Piste_Yaw;
   end Circle;

   procedure Waiting_Spot (X, Z, Yaw : out Float) is
   begin
      X := C_X - 1.0 * Dir.X - 2.4 * Side.X;
      Z := C_Z - 1.0 * Dir.Z - 2.4 * Side.Z;
      Yaw := Piste_Yaw + 0.25;
   end Waiting_Spot;

   function Ground (X, Z : Float) return Float renames Terrain.Height;

   function Dist (A, B : Vec3) return Float is
     (Sqrt ((A.X - B.X) ** 2 + (A.Z - B.Z) ** 2));

   function Live (N : Index) return Boolean is (Balls (N).Thrown and then not Balls (N).Dead);

   --  How near a team's best boule lies to the cochonnet (and which)
   procedure Best (T : Team; D : out Float; Which : out Index) is
   begin
      D := Float'Last;
      Which := 0;
      for N in 1 .. 8 loop
         if Owner (N) = T and then Live (N) and then Dist (Balls (N).P, Balls (0).P) < D then
            D := Dist (Balls (N).P, Balls (0).P);
            Which := N;
         end if;
      end loop;
   end Best;

   function Left (T : Team) return Natural is
      K : Natural := 0;
   begin
      for N in 1 .. 8 loop
         if Owner (N) = T and then not Balls (N).Thrown then
            K := K + 1;
         end if;
      end loop;
      return K;
   end Left;

   function Next_Of (T : Team) return Index is
   begin
      for N in 1 .. 8 loop
         if Owner (N) = T and then not Balls (N).Thrown then
            return N;
         end if;
      end loop;
      return 0;
   end Next_Of;

   function Moving return Boolean is
   begin
      for B of Balls loop
         if B.Flying or else B.Rolling then
            return True;
         end if;
      end loop;
      return False;
   end Moving;

   procedure New_Mene is
   begin
      Balls := (others => <>);
      Wait := 3.0;
      Last_Thrown := -1;
      Awaiting := False;
      Thrower := Nobody;
   end New_Mene;

   procedure New_Game is
   begin
      Score := (others => 0);
      Game_Over := False;
      Between := 0.0;
      Starter := Theirs;
      New_Mene;
   end New_Game;

   procedure Join is
   begin
      Is_Joined := True;
      New_Game;
      if not Record_Read then
         Read_Record;
      end if;
      Say (Name (Lucien) & ": « Vous jouez ?  Allez, avec moi ! »  A new game: you and " & Name (Lucien)
           & " against " & Them & ", two boules each, first to 13" & Record_Line);
   end Join;

   procedure Leave is
   begin
      if Is_Joined then
         Is_Joined := False;
         New_Game;
      end if;
   end Leave;

   function Your_Turn return Boolean is (Is_Joined and then Awaiting);

   --  Off it goes: a lob that lands two thirds of the way and rolls the
   --  rest, or a shot that flies all the way at a boule, fast and flat
   procedure Launch (N : Index; Yaw, D : Float; Shot : Boolean := False) is
      B : Ball renames Balls (N);
      F : constant Vec3 := (Sin (Yaw), 0.0, -Cos (Yaw));
      Fly : constant Float := (if Shot then D elsif N = 0 then 0.8 * D else 0.65 * D);
      Roll : constant Float := D - Fly;
      LX : constant Float := C_X + Fly * F.X;
      LZ : constant Float := C_Z + Fly * F.Z;
   begin
      B := (others => <>);
      B.From := (C_X + 0.3 * F.X, Ground (C_X, C_Z) + 0.7, C_Z + 0.3 * F.Z);
      B.Land := (LX, Ground (LX, LZ) + Radius (N), LZ);
      B.P := B.From;
      B.Way := F;
      B.Flight := (if Shot then 0.35 + 0.045 * Fly else 0.6 + 0.07 * Fly);
      B.Arc := (if Shot then 0.12 * Fly + 0.3 else 0.35 * Fly + 0.6);
      B.Roll_V := (if Shot then 5.0 else Sqrt (2.0 * Decel * Roll));
      B.Thrown := True;
      B.Flying := True;
   end Launch;

   procedure Throw (Yaw, Power : Float) is
   begin
      if not Awaiting then
         return;
      end if;
      Awaiting := False;
      Pending := Next_Of (Ours);
      Launch (Pending, Yaw, Distance_Of (Float'Max (0.0, Float'Min (1.0, Power))));
      Last_Thrown := Pending;
   end Throw;

   --  One of the old men steps into the circle and aims: at the cochonnet,
   --  or (now and then, when the other side lies very close) right at
   --  their boule, to knock it away
   procedure Old_Man_Throws (N : Index) is
      J : constant Vec3 := Balls (0).P;
      T : Vec3 := J;
      Shot : Boolean := False;
   begin
      if N = 0 then
         --  the cochonnet, 6 to 10 m out, a little off the middle
         declare
            D : constant Float := 6.0 + 4.0 * Rnd;
            Off : constant Float := 0.12 * Gauss;
         begin
            Pending_Yaw := Piste_Yaw + Off;
            Pending_D := D;
         end;
      else
         declare
            Them : constant Team := (if Owner (N) = Theirs then Ours else Theirs);
            Their_D : Float;
            Their_B : Index;
         begin
            Best (Them, Their_D, Their_B);
            if Their_B /= 0 and then Their_D < 0.35 and then Left (Owner (N)) >= 2 and then Rnd < 0.4 then
               Shot := True;
               T := Balls (Their_B).P;
               Say (Name (Thrower_Of (N)) & " shoots at "
                    & (if Thrower_Of (Their_B) = You then "your" else Name (Thrower_Of (Their_B)) & "'s")
                    & " boule, to knock it away!");
            end if;
            declare
               D : constant Float := Sqrt ((T.X - C_X) ** 2 + (T.Z - C_Z) ** 2);
            begin
               Pending_D := Float'Max (2.0, D + (if Shot then 0.15 else 0.07 * D + 0.12) * Gauss);
               Pending_Yaw := Arctan (T.X - C_X, -(T.Z - C_Z))
                 + (if Shot then 0.012 else 0.022) * Gauss;
            end;
         end;
      end if;
      Pending := N;
      Pending_Shot := Shot;
      Thrower := Thrower_Of (N);
      Windup := 0.0;
   end Old_Man_Throws;

   --  Steel on steel: equal boules share the blow; the little wooden
   --  cochonnet flies off
   procedure Collide (I, J : Index) is
      A : Ball renames Balls (I);
      B : Ball renames Balls (J);
      D : constant Float := Dist (A.P, B.P);
      Touch : constant Float := Radius (I) + Radius (J);
   begin
      if D >= Touch or else D < 1.0E-4 then
         return;
      end if;
      declare
         N : constant Vec3 := ((B.P.X - A.P.X) / D, 0.0, (B.P.Z - A.P.Z) / D);
         MA : constant Float := (if I = 0 then 0.03 else 0.7);
         MB : constant Float := (if J = 0 then 0.03 else 0.7);
         VA : constant Float := A.V.X * N.X + A.V.Z * N.Z;
         VB : constant Float := B.V.X * N.X + B.V.Z * N.Z;
         Push : constant Float := (Touch - D) / 2.0;
      begin
         A.P := A.P - Push * N;
         B.P := B.P + Push * N;
         if VA - VB > 0.0 then
            declare
               Imp : constant Float := 1.6 * (VA - VB) / (1.0 / MA + 1.0 / MB);
            begin
               A.V := A.V - (Imp / MA) * N;
               B.V := B.V + (Imp / MB) * N;
               A.Rolling := True;
               B.Rolling := True;
            end;
         end if;
      end;
   end Collide;

   procedure Physics (Dt : Float) is
   begin
      for N in Index loop
         declare
            B : Ball renames Balls (N);
         begin
            if B.Flying then
               B.T := B.T + Dt;
               declare
                  U : constant Float := Float'Min (1.0, B.T / B.Flight);
               begin
                  B.P := B.From + U * (B.Land - B.From) + Vec3'(0.0, 4.0 * B.Arc * U * (1.0 - U), 0.0);
                  if U >= 1.0 then
                     B.Flying := False;
                     B.Rolling := True;
                     B.P := B.Land;
                     B.V := B.Roll_V * B.Way;
                  end if;
               end;
            elsif B.Rolling then
               B.P := B.P + Dt * B.V;
               declare
                  S : constant Float := Sqrt (B.V.X ** 2 + B.V.Z ** 2);
                  Slow : constant Float := (if N = 0 then 2.5 * Decel else Decel);
               begin
                  if S < 0.04 then
                     B.V := (0.0, 0.0, 0.0);
                     B.Rolling := False;
                  else
                     B.V := (Float'Max (0.0, S - Slow * Dt) / S) * B.V;
                  end if;
               end;
               B.P.Y := Ground (B.P.X, B.P.Z) + Radius (N);
               --  off the piste: out of play
               declare
                  Along : constant Float := (B.P.X - C_X) * Dir.X + (B.P.Z - C_Z) * Dir.Z;
                  Across : constant Float := (B.P.X - C_X) * Side.X + (B.P.Z - C_Z) * Side.Z;
               begin
                  if Along < 1.0 or else Along > 17.0 or else abs Across > 6.5 then
                     B.Dead := True;
                     B.Rolling := False;
                     B.V := (0.0, 0.0, 0.0);
                  end if;
               end;
            end if;
         end;
      end loop;
      for I in Index loop
         if Balls (I).Rolling then
            for J in Index loop
               if J /= I and then Live (J) and then not Balls (J).Flying then
                  Collide (I, J);
               end if;
            end loop;
         end if;
      end loop;
   end Physics;

   function Cm (D : Float) return String is
      S : constant String := Natural'Image (Natural (100.0 * D));
   begin
      return S (S'First + 1 .. S'Last) & " cm";
   end Cm;

   function Score_Line return String is
      A : constant String := Natural'Image (Score (Ours));
      B : constant String := Natural'Image (Score (Theirs));
   begin
      return Team_Name (Ours) & A & ", " & Them & B;
   end Score_Line;

   --  How the last boule lies, once it has stopped
   procedure Report is
      D_Theirs, D_Ours : Float;
      B_Theirs, B_Ours : Index;
   begin
      if Last_Thrown < 0 then
         return;
      end if;
      if Last_Thrown = 0 then
         Say (Name (Thrower_Of (0)) & " throws the cochonnet,"
              & Natural'Image (Natural (Dist (Balls (0).P, (C_X, 0.0, C_Z)))) & " m out");
      elsif not Balls (0).Dead then
         Best (Theirs, D_Theirs, B_Theirs);
         Best (Ours, D_Ours, B_Ours);
         declare
            N : constant Index := Last_Thrown;
            Who : constant String := Name (Thrower_Of (N));
            Lie : constant String :=
              (if Balls (N).Dead then "out of play"
               else Cm (Dist (Balls (N).P, Balls (0).P)) & " from the cochonnet");
            Point : constant String :=
              (if D_Theirs = Float'Last and then D_Ours = Float'Last then ""
               elsif D_Ours < D_Theirs then (if Is_Joined then " - the point is yours" else " - " & Name (Lucien) & "'s point")
               else " - " & Them & " have the point");
            Cheer : constant String :=
              (if Thrower_Of (N) = You and then D_Ours < D_Theirs and then not Balls (N).Dead
                 and then Dist (Balls (N).P, Balls (0).P) < 0.25 then "  " & Name (Lucien) & ": « Joli ! »"
               elsif Thrower_Of (N) = You and then Balls (N).Dead then "  " & Name (Lucien) & ": « Aïe... »"
               else "");
         begin
            Say ((if Who = "You" then "Your boule: " else Who & "'s boule: ") & Lie & Point & Cheer);
         end;
      end if;
      Last_Thrown := -1;
   end Report;

   procedure Count is
      D_Theirs, D_Ours : Float;
      B_Theirs, B_Ours : Index;
      W : Team;
      Points : Natural := 0;
   begin
      Best (Theirs, D_Theirs, B_Theirs);
      Best (Ours, D_Ours, B_Ours);
      if D_Theirs = Float'Last and then D_Ours = Float'Last then
         Say ("No boule left in play: the mène doesn't count");
         Between := 4.0;
         return;
      end if;
      W := (if D_Ours < D_Theirs then Ours else Theirs);
      for N in 1 .. 8 loop
         if Owner (N) = W and then Live (N)
           and then Dist (Balls (N).P, Balls (0).P) < (if W = Ours then D_Theirs else D_Ours)
         then
            Points := Points + 1;
         end if;
      end loop;
      Score (W) := Score (W) + Points;
      Starter := W;
      if Score (W) >= Winning then
         Game_Over := True;
         Between := 9.0;
         --  the losers buy the round at the café after
         if Is_Joined then
            if W = Ours then
               Record_Of (At_Site).Won := Record_Of (At_Site).Won + 1;
            else
               Record_Of (At_Site).Lost := Record_Of (At_Site).Lost + 1;
            end if;
            Write_Record;
         end if;
         if W = Ours then
            Say ("Game!" & Natural'Image (Score (Ours)) & " to" & Natural'Image (Score (Theirs))
                 & " - " & Name (Lucien) & ": « On a gagné !  " & Name (Marcel) & ", c'est ta tournée ! »"
                 & "  The losers buy the round: a pastis for you at the café after" & Record_Line);
         else
            Say (Them & " win," & Natural'Image (Score (Theirs)) & " to"
                 & Natural'Image (Score (Ours)) & " - " & Name (Jojo) & ": « Une autre ?  Mais d'abord, "
                 & (if Is_Joined then "c'est vous qui payez le pastis ! »  You owe the round at the café"
                    else Name (Lucien) & " paie sa tournée ! »")
                 & Record_Line);
         end if;
      else
         Between := 5.0;
         Say ("End of the mène: " & Team_Name (W) & " score" & Natural'Image (Points)
              & (if Points = 1 then " point" else " points") & " - " & Score_Line);
      end if;
   end Count;

   procedure Decide is
      D_Theirs, D_Ours : Float;
      B_Theirs, B_Ours : Index;
      S : Team;
      N : Index;
   begin
      if not Balls (0).Thrown then
         Old_Man_Throws (0);
         return;
      end if;
      if Balls (0).Dead then
         Say ("The cochonnet has gone off the piste: the mène doesn't count");
         Between := 3.0;
         return;
      end if;
      if Left (Theirs) = 0 and then Left (Ours) = 0 then
         Count;
         return;
      end if;
      Best (Theirs, D_Theirs, B_Theirs);
      Best (Ours, D_Ours, B_Ours);
      if Left (Theirs) + Left (Ours) = 8 then
         S := Starter;   --  the first boule: whoever threw the cochonnet
      elsif D_Theirs = Float'Last and then D_Ours = Float'Last then
         S := (if Left (Ours) >= Left (Theirs) then Ours else Theirs);
      else
         --  the side without the point plays, while it has boules
         S := (if D_Ours < D_Theirs then Theirs else Ours);
         if Left (S) = 0 then
            S := (if S = Ours then Theirs else Ours);
         end if;
      end if;
      N := Next_Of (S);
      if Thrower_Of (N) = You then
         Awaiting := True;
      else
         Old_Man_Throws (N);
      end if;
   end Decide;

   procedure Update (Dt, Hour, Rain : Float; Cam : Vec3) is
   begin
      if Len = 0.0 then
         Set_Site (Dauphine);
      end if;
      --  the nearer piste is the one being played (a game left behind
      --  starts afresh)
      if not Is_Joined then
         for S in Site loop
            declare
               C : constant Vec3 := Circle_Of (S);
            begin
               if S /= At_Site and then (Cam.X - C.X) ** 2 + (Cam.Z - C.Z) ** 2 < Seen ** 2 then
                  Set_Site (S);
                  New_Game;
               end if;
            end;
         end loop;
      end if;
      Near_Now := (Cam.X - C_X) ** 2 + (Cam.Z - C_Z) ** 2 < Seen ** 2;
      if not Near_Now or else not (Is_Joined or else Open (Hour, Rain)) then
         return;
      end if;
      if not Seeded then
         Ada.Numerics.Float_Random.Reset (Gen);
         Seeded := True;
      end if;
      for K in 1 .. 4 loop
         Physics (Dt / 4.0);
      end loop;
      --  the swing: back, forward, and let go
      if Thrower /= Nobody then
         Windup := Windup + Dt;
         if Windup >= 0.8 and then Windup - Dt < 0.8 then
            Launch (Pending, Pending_Yaw, Pending_D, Pending_Shot);
            Last_Thrown := Pending;
         end if;
         if Windup > 1.4 then
            Thrower := Nobody;
         end if;
         return;
      end if;
      if Moving or else Awaiting then
         return;
      end if;
      if Last_Thrown >= 0 then
         Report;
         Wait := 2.0;
      end if;
      if Between > 0.0 then
         Between := Between - Dt;
         if Between <= 0.0 then
            if Game_Over then
               New_Game;
            else
               New_Mene;
            end if;
         end if;
         return;
      end if;
      if Wait > 0.0 then
         Wait := Wait - Dt;
         return;
      end if;
      Decide;
   end Update;

   ---------------------------------------------------------------------------
   --  Drawing: the three men in their caps, and the boules
   ---------------------------------------------------------------------------

   Sphere : Meshes.Mesh;
   Built  : Boolean := False;

   procedure Build is
      Rings : constant := 6;
      Segs  : constant := 10;
      function P (I, J : Natural) return Vec3 is
         Lat : constant Float := Pi * Float (I) / Float (Rings) - Pi / 2.0;
         Lon : constant Float := 2.0 * Pi * Float (J) / Float (Segs);
      begin
         return (Cos (Lat) * Cos (Lon), Sin (Lat), Cos (Lat) * Sin (Lon));
      end P;
   begin
      Meshes.Start;
      for I in 0 .. Rings - 1 loop
         for J in 0 .. Segs - 1 loop
            declare
               A : constant Vec3 := P (I, J);
               B : constant Vec3 := P (I, J + 1);
               C : constant Vec3 := P (I + 1, J + 1);
               D : constant Vec3 := P (I + 1, J);
               Mid : constant Vec3 := 0.25 * (A + B + C + D);
               N : constant Vec3 := Cross (B - A, D - A);
            begin
               if N.X * Mid.X + N.Y * Mid.Y + N.Z * Mid.Z >= 0.0 then
                  Meshes.Quad (A, B, C, D, Meshes.Mat_Paint);
               else
                  Meshes.Quad (A, D, C, B, Meshes.Mat_Paint);
               end if;
            end;
         end loop;
      end loop;
      Meshes.Finish (Sphere);
      Built := True;
   end Build;

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Vec3;
                   Hour, Rain : Float) is
      Old_Skin : constant Vec3 := (0.80, 0.63, 0.52);
      Jack : constant Vec3 := Balls (0).P;
      procedure Stand (M : Man; Home : Vec3) is
         At_C : constant Boolean := Thrower = M;
         P : Vec3 := (if At_C then (C_X, 0.0, C_Z) else Home);
         Yaw : Float := Piste_Yaw;
         Arm : Float := 0.0;
      begin
         P.Y := Ground (P.X, P.Z);
         if Balls (0).Thrown and then not At_C then
            Yaw := Arctan (Jack.X - P.X, -(Jack.Z - P.Z));
         elsif At_C then
            Yaw := Pending_Yaw;
            Arm := (if Windup < 0.5 then 0.9 * Windup / 0.5
                    elsif Windup < 0.8 then 0.9 - 2.1 * (Windup - 0.5) / 0.3
                    else -1.2);
         end if;
         Figures.Person
           (Translation (P) * Rotation_Y (-Yaw),
            (if At_Site = Arenes then
               (case M is
                   when Marcel => (0.40, 0.40, 0.42),    --  Dédé, a grey jacket
                   when Jojo   => (0.25, 0.35, 0.22),    --  Momo, a green cardigan
                   when others => (0.35, 0.22, 0.12))    --  Paulo, a brown leather jacket
             else
               (case M is
                   when Marcel => (0.60, 0.50, 0.36),    --  a beige cardigan
                   when Jojo   => (0.20, 0.24, 0.36),    --  a navy jacket
                   when others => (0.17, 0.30, 0.52))),  --  a blue work jacket
            Old_Skin,
            (case M is
                when Marcel => (0.30, 0.30, 0.32),
                when Jojo   => (0.62, 0.56, 0.44),
                when others => (0.14, 0.14, 0.16)),
            Hat => Figures.Cap,
            Hat_Colour => (case M is
                              when Marcel => (0.32, 0.24, 0.17),
                              when Jojo   => (0.45, 0.45, 0.43),
                              when others => (0.10, 0.10, 0.12)),
            Arm_Up => Arm);
      end Stand;
      function Spot (A, S : Float) return Vec3 is
        ((C_X + A * Dir.X + S * Side.X, 0.0, C_Z + A * Dir.Z + S * Side.Z));
   begin
      if not Near_Now or else not (Is_Joined or else Open (Hour, Rain))
        or else (Cam.X - C_X) ** 2 + (Cam.Z - C_Z) ** 2 > Seen ** 2
      then
         return;
      end if;
      Figures.Set_Locations ((Model, Paint, Skin, Legs));
      Stand (Marcel, Spot (-1.2, 2.0));
      Stand (Jojo, Spot (-0.4, 3.0));
      Stand (Lucien, Spot (-1.7, -1.5));
      if not Built then
         Build;
      end if;
      for N in Index loop
         if Balls (N).Thrown then
            declare
               M : Mat4 := Translation (Balls (N).P);
               R : constant Float := Radius (N);
            begin
               M (0) := R;
               M (5) := R;
               M (10) := R;
               Shaders.Set (Paint, (if N = 0 then Vec3'(0.85, 0.52, 0.16)
                                    elsif Owner (N) = Theirs then Vec3'(0.40, 0.41, 0.44)
                                    else Vec3'(0.85, 0.85, 0.88)));
               Shaders.Set (Model, M);
               Meshes.Draw (Sphere);
            end;
         end if;
      end loop;
      Shaders.Set (Model, Identity);
   end Draw;

end Petanque;
