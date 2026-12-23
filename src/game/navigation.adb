--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
with Ada.Numerics;
with Ada.Numerics.Elementary_Functions;
with Ada.Strings.Unbounded;

with Cairo;
with Cairo.Image_Surface;
with Cairo.Pattern;
with Cairo.Surface;
with Cairo.Png;
with River;
with Glib;
with Gtk.Drawing_Area;
with Gtk.Label;


package body Navigation is

   use Ada.Numerics.Elementary_Functions;
   use Ada.Strings.Unbounded;
   use Glib;
   use Road_Network;

   Size  : constant := 240;          --  minimap pixels
   Scale : constant := 0.45;         --  pixels per metre (about 270 m radius)

   Map   : Gtk.Drawing_Area.Gtk_Drawing_Area;
   Text  : Gtk.Label.Gtk_Label;

   Dest_Name    : Unbounded_String;
   Dest_X, Dest_Z : Float := 0.0;
   Has_Dest     : Boolean := False;
   Route        : Route_Vectors.Vector;
   Progress     : Natural := 0;      --  route segment we are on
   Reroute_Wait : Float := 0.0;
   Fixed        : Boolean := False;  --  a given route (Follow), not planned
   Arrived_Time : Float := 0.0;
   Me_X, Me_Z, Me_H : Float := 0.0;
   Shown_Text   : Unbounded_String;
   Visible      : Boolean := True;

   function Active return Boolean is (Has_Dest);

   type Marker is record
      X, Z : Float;
      Name : Unbounded_String;
   end record;
   Markers : array (1 .. 64) of Marker;
   Marker_Count : Natural := 0;
   Places : array (1 .. 32) of Marker;
   Place_Count : Natural := 0;

   Big          : Gtk.Drawing_Area.Gtk_Drawing_Area;
   Big_On       : Boolean := False;
   Big_Scale    : Float := 0.09;     --  pixels per metre: most of Paris
   Big_Wait     : Float := 0.0;
   Big_W        : constant := 1000;
   Big_H        : constant := 760;

   procedure Clear_Markers is
   begin
      Marker_Count := 0;
      Place_Count := 0;
   end Clear_Markers;

   procedure Add_Place (X, Z : Float; Name : String) is
   begin
      if Place_Count < Places'Last then
         Place_Count := Place_Count + 1;
         Places (Place_Count) := (X, Z, To_Unbounded_String (Name));
      end if;
   end Add_Place;

   procedure Add_Marker (X, Z : Float; Name : String := "") is
   begin
      if Marker_Count < Markers'Last then
         Marker_Count := Marker_Count + 1;
         Markers (Marker_Count) := (X, Z, To_Unbounded_String (Name));
      end if;
   end Add_Marker;

   procedure Destination (Found : out Boolean; X, Z : out Float) is
   begin
      Found := Has_Dest;
      X := Dest_X;
      Z := Dest_Z;
   end Destination;

   function Destination_Name return String is (To_String (Dest_Name));

   procedure Set_Destination (Name : String; X, Z : Float) is
   begin
      Dest_Name := To_Unbounded_String (Name);
      Dest_X := X;
      Dest_Z := Z;
      Has_Dest := True;
      Fixed := False;
      Route.Clear;
      Reroute_Wait := 0.0;
      Arrived_Time := 0.0;
   end Set_Destination;

   procedure Follow (Name : String; Path : Road_Network.Route_Vectors.Vector) is
   begin
      if Natural (Path.Length) < 2 then
         return;
      end if;
      Dest_Name := To_Unbounded_String (Name);
      Dest_X := Path.Last_Element.X;
      Dest_Z := Path.Last_Element.Z;
      Has_Dest := True;
      Fixed := True;
      Route := Path;
      Progress := 0;
      Arrived_Time := 0.0;
   end Follow;

   procedure Clear is
   begin
      Has_Dest := False;
      Fixed := False;
      Route.Clear;
   end Clear;

   procedure Show (On : Boolean) is
   begin
      Visible := On;
      if On then
         Map.Show;
      else
         Map.Hide;
         Text.Hide;
      end if;
   end Show;

   ---------------------------------------------------------------------------
   --  Following the route
   ---------------------------------------------------------------------------

   function Seg_Dist (I : Natural; X, Z : Float; T : out Float) return Float is
      A  : constant Route_Point := Route (I);
      B  : constant Route_Point := Route (I + 1);
      EX : constant Float := B.X - A.X;
      EZ : constant Float := B.Z - A.Z;
      L2 : constant Float := EX * EX + EZ * EZ;
   begin
      T := (if L2 > 1.0E-6
            then Float'Max (0.0, Float'Min (1.0, ((X - A.X) * EX + (Z - A.Z) * EZ) / L2))
            else 0.0);
      return Sqrt ((A.X + T * EX - X) ** 2 + (A.Z + T * EZ - Z) ** 2);
   end Seg_Dist;

   function Seg_Len (I : Natural) return Float is
     (Sqrt ((Route (I + 1).X - Route (I).X) ** 2 + (Route (I + 1).Z - Route (I).Z) ** 2));

   function Name_Of (W : Natural) return String is
     (To_String (Ways (W).Name));

   function Metres (D : Float) return String is
   begin
      if D >= 1000.0 then
         declare
            Tenths : constant Integer := Integer (D / 100.0);
            Img    : constant String := Integer'Image (Tenths / 10);
         begin
            return Img (Img'First + 1 .. Img'Last) & "." & Character'Val (48 + Tenths mod 10) & " km";
         end;
      else
         declare
            Img : constant String := Integer'Image (10 * Integer (D / 10.0));
         begin
            return Img (Img'First + 1 .. Img'Last) & " m";
         end;
      end if;
   end Metres;

   procedure Set_Text (Markup : String) is
   begin
      if To_String (Shown_Text) /= Markup then
         Shown_Text := To_Unbounded_String (Markup);
         if Markup = "" then
            Text.Hide;
         else
            Text.Set_Markup (Markup);
            if Visible then
               Text.Show;
            end if;
         end if;
      end if;
   end Set_Text;

   procedure Instruction (X, Z : Float) is
      T      : Float;
      D      : constant Float := Seg_Dist (Progress, X, Z, T);
      Ahead  : Float := (1.0 - T) * Seg_Len (Progress);   --  to the next route point
      Total  : Float := 0.0;
      Arrow  : Unbounded_String := To_Unbounded_String ("&#x2191;");
      Action : Unbounded_String := To_Unbounded_String ("Continue");
      Onto   : Unbounded_String;
      Found  : Boolean := False;
      Dist   : Float := 0.0;
      pragma Unreferenced (D);
   begin
      for K in Progress + 1 .. Route.Last_Index - 1 loop
         declare
            In_X  : constant Float := Route (K).X - Route (K - 1).X;
            In_Z  : constant Float := Route (K).Z - Route (K - 1).Z;
            Out_X : constant Float := Route (K + 1).X - Route (K).X;
            Out_Z : constant Float := Route (K + 1).Z - Route (K).Z;
            Li    : constant Float := Float'Max (Sqrt (In_X * In_X + In_Z * In_Z), 0.01);
            Lo    : constant Float := Float'Max (Sqrt (Out_X * Out_X + Out_Z * Out_Z), 0.01);
            --  positive: turning right (x east, z south, heading clockwise)
            Cross : constant Float := (In_X * Out_Z - In_Z * Out_X) / (Li * Lo);
            Dot   : constant Float := (In_X * Out_X + In_Z * Out_Z) / (Li * Lo);
            --  (two route points in the same place: no turn there)
            Angle : constant Float :=
              (if abs Cross + abs Dot < 1.0E-6 then 0.0
               else Arctan (Cross, Dot) * 180.0 / Ada.Numerics.Pi);
            New_Name : constant String := Name_Of (Route (K).Way);
            Old_Name : constant String := Name_Of (Route (K - 1).Way);
         begin
            if not Found
              and then ((New_Name /= Old_Name and then New_Name /= "" and then abs Angle > 20.0)
                        or else abs Angle > 55.0)
            then
               Found := True;
               Dist := Ahead;
               Onto := To_Unbounded_String (New_Name);
               if abs Angle < 35.0 then
                  Action := To_Unbounded_String (if Angle > 0.0 then "Keep right" else "Keep left");
                  Arrow := To_Unbounded_String (if Angle > 0.0 then "&#x2197;" else "&#x2196;");
               elsif abs Angle < 135.0 then
                  Action := To_Unbounded_String (if Angle > 0.0 then "Turn right" else "Turn left");
                  Arrow := To_Unbounded_String (if Angle > 0.0 then "&#x21B1;" else "&#x21B0;");
               else
                  Action := To_Unbounded_String ("Turn round");
                  Arrow := To_Unbounded_String ("&#x21BA;");
               end if;
            end if;
            Ahead := Ahead + Lo;
         end;
      end loop;
      Total := Ahead;
      if not Found then
         Dist := Ahead;
         Action := To_Unbounded_String ("Destination");
         Arrow := To_Unbounded_String ("&#x2691;");
         Onto := Dest_Name;
      end if;
      Set_Text
        ("<span font_family='sans' foreground='white' background='#1d3b72e0'>"
         & "<span size='xx-large' weight='bold'> " & To_String (Arrow) & " "
         & Metres (Dist) & " </span>" & ASCII.LF
         & "<span size='large'> " & To_String (Action)
         & (if Length (Onto) > 0 and then Found then " onto " & To_String (Onto) else "")
         & (if not Found then ": " & To_String (Onto) else "") & " </span>" & ASCII.LF
         & "<span size='small'> " & To_String (Dest_Name) & "  " & Metres (Total) & " </span>"
         & "</span>");
   end Instruction;

   Seen_Closings : Natural := 0;

   --  where the small map was last drawn: it is drawn again when you have
   --  moved or turned by half a pixel on it, and now and then for what
   --  else may have changed (a route, a closed street)
   Drawn_X, Drawn_Z, Drawn_H : Float := 1.0E9;
   Drawn_Wait : Float := 0.0;

   procedure Update (X, Z, Heading : Float; Dt : Float; Route_Allowed : Boolean) is
   begin
      Me_X := X;
      Me_Z := Z;
      Me_H := Heading;
      Drawn_Wait := Drawn_Wait - Dt;
      if Visible
        and then (Drawn_Wait <= 0.0
                  or else abs (X - Drawn_X) * Scale > 0.5 or else abs (Z - Drawn_Z) * Scale > 0.5
                  or else abs (Heading - Drawn_H) > 0.004)
      then
         Drawn_X := X;
         Drawn_Z := Z;
         Drawn_H := Heading;
         Drawn_Wait := 0.2;
         Map.Queue_Draw;
      end if;
      --  (all of Paris is a lot to draw: two or four times a second is enough)
      Big_Wait := Big_Wait - Dt;
      if Big_On and then Big_Wait <= 0.0 then
         Big_Wait := (if Big_Scale < 0.15 then 0.5 else 0.25);
         Big.Queue_Draw;
      end if;
      if not Has_Dest then
         if Arrived_Time > 0.0 then
            Arrived_Time := Arrived_Time - Dt;
            if Arrived_Time <= 0.0 then
               Set_Text ("");
            end if;
         else
            Set_Text ("");
         end if;
         return;
      end if;

      --  only arriving by car counts (not flying over it)
      if Route_Allowed and then not Fixed and then (X - Dest_X) ** 2 + (Z - Dest_Z) ** 2 < 30.0 ** 2 then
         Set_Text ("<span font_family='sans' size='x-large' weight='bold' foreground='white' "
                   & "background='#2f6b45e0'> &#x2691; You have arrived: "
                   & To_String (Dest_Name) & " </span>");
         Has_Dest := False;
         Route.Clear;
         Arrived_Time := 5.0;
         return;
      end if;
      if not Route_Allowed then
         Set_Text ("");
         return;
      end if;

      Reroute_Wait := Reroute_Wait - Dt;
      --  a street closed or opened: plan again (the way may be shut, or
      --  shorter now)
      if Road_Network.Closings /= Seen_Closings and then not Fixed then
         Seen_Closings := Road_Network.Closings;
         Route.Clear;
         Reroute_Wait := 0.0;
      end if;
      --  where are we on the route?
      if Natural (Route.Length) >= 2 then
         declare
            Best   : Float := Float'Last;
            Best_I : Natural := Progress;
            T      : Float;
         begin
            for I in Progress .. Natural'Min (Progress + 40, Route.Last_Index - 1) loop
               declare
                  D : constant Float := Seg_Dist (I, X, Z, T);
               begin
                  if D < Best then
                     Best := D;
                     Best_I := I;
                  end if;
               end;
            end loop;
            Progress := Best_I;
            if Best > 35.0 and then Reroute_Wait <= 0.0 and then not Fixed then
               Route.Clear;   --  off the route: plan again
            end if;
         end;
      end if;
      if Natural (Route.Length) < 2 and then Reroute_Wait <= 0.0 and then not Fixed then
         declare
            Found : Boolean;
         begin
            Find_Route (X, Z, Heading, Dest_X, Dest_Z, Route, Found);
            Progress := 0;
            Reroute_Wait := 2.0;
            if not Found then
               Route.Clear;
               Set_Text ("<span foreground='white' background='#7a1f1fe0'> No route to "
                         & To_String (Dest_Name) & " </span>");
               return;
            end if;
         end;
      end if;
      if Natural (Route.Length) >= 2 then
         Instruction (X, Z);
      end if;
   end Update;

   ---------------------------------------------------------------------------
   --  Minimap
   ---------------------------------------------------------------------------

   --  The streets round you, north up, drawn once into a picture (cairo
   --  takes milliseconds to stroke them), which each frame is only turned
   --  and moved under the map's window; drawn again when you have gone
   --  some way from its middle, or a street has closed or opened
   Cache_Reach : constant := 400.0;   --  metres from the middle to an edge
   Cache_Size  : constant Glib.Gint := Glib.Gint (2.0 * Cache_Reach * Scale);
   Cache_Off   : constant := 120.0;   --  metres from the middle before it is drawn again
   Cache       : Cairo.Cairo_Surface := Cairo.Null_Surface;
   Cache_X, Cache_Z : Float := 0.0;
   Cache_Closings   : Natural := Natural'Last;

   procedure Draw_Cache is
      use Cairo;
      Cr   : Cairo_Context;
      Half : constant Gdouble := Gdouble (Cache_Size) / 2.0;

      procedure To_Cache (X, Z : Float; SX, SY : out Gdouble) is
      begin
         SX := Half + Gdouble ((X - Cache_X) * Scale);
         SY := Half + Gdouble ((Z - Cache_Z) * Scale);
      end To_Cache;

      procedure Road (AX, AZ, BX, BZ, Width : Float; Named : Boolean) is
         X0, Y0, X1, Y1 : Gdouble;
      begin
         To_Cache (AX, AZ, X0, Y0);
         To_Cache (BX, BZ, X1, Y1);
         Set_Line_Width (Cr, Gdouble (Float'Max (1.5, Width * Scale * (if Named then 1.0 else 0.6))));
         Move_To (Cr, X0, Y0);
         Line_To (Cr, X1, Y1);
         Stroke (Cr);
      end Road;
      procedure Roads is new For_Segments_Near (Road);

      procedure Shut (AX, AZ, BX, BZ : Float) is
         X0, Y0, X1, Y1 : Gdouble;
      begin
         To_Cache (AX, AZ, X0, Y0);
         To_Cache (BX, BZ, X1, Y1);
         Move_To (Cr, X0, Y0);
         Line_To (Cr, X1, Y1);
      end Shut;
      procedure Shut_Ones is new For_Closed_Near (Shut);
   begin
      if Cache = Null_Surface then
         Cache := Cairo.Image_Surface.Create
           (Cairo.Image_Surface.Cairo_Format_ARGB32, Cache_Size, Cache_Size);
      end if;
      Cache_X := Me_X;
      Cache_Z := Me_Z;
      Cache_Closings := Closings;
      Cr := Create (Cache);
      Set_Operator (Cr, Cairo_Operator_Clear);
      Paint (Cr);
      Set_Operator (Cr, Cairo_Operator_Over);
      Set_Source_Rgba (Cr, 0.78, 0.78, 0.75, 0.9);
      Set_Line_Cap (Cr, Cairo_Line_Cap_Round);
      Roads (Me_X, Me_Z, Cache_Reach * 1.42);
      Set_Source_Rgba (Cr, 0.9, 0.12, 0.1, 0.95);
      Set_Line_Width (Cr, Gdouble (Float'Max (4.0, 9.0 * Scale)));
      Shut_Ones (Me_X, Me_Z, Cache_Reach * 1.42);
      Stroke (Cr);
      Destroy (Cr);
      Cairo.Surface.Flush (Cache);
   end Draw_Cache;

   function Draw
     (Self : access Gtk.Widget.Gtk_Widget_Record'Class;
      Cr   : Cairo.Cairo_Context) return Boolean
   is
      pragma Unreferenced (Self);
      use Cairo;
      C  : constant Gdouble := Gdouble (Size) / 2.0;
      R  : constant Gdouble := C - 3.0;
      Pi : constant := Ada.Numerics.Pi;
      Ch : constant Float := Cos (Me_H);
      Sh : constant Float := Sin (Me_H);

      --  world (x, z) to minimap pixels: heading is up
      procedure To_Screen (X, Z : Float; SX, SY : out Gdouble) is
         DX : constant Float := X - Me_X;
         DZ : constant Float := Z - Me_Z;
      begin
         SX := C + Gdouble ((DX * Ch + DZ * Sh) * Scale);
         SY := C + Gdouble ((-DX * Sh + DZ * Ch) * Scale);
      end To_Screen;

   begin
      --  round map window
      Arc (Cr, C, C, R, 0.0, 2.0 * Pi);
      Set_Source_Rgba (Cr, 0.12, 0.13, 0.16, 0.78);
      Fill_Preserve (Cr);
      Clip (Cr);

      --  the streets, from the picture of them
      if Cache = Null_Surface or else Closings /= Cache_Closings
        or else abs (Me_X - Cache_X) > Cache_Off or else abs (Me_Z - Cache_Z) > Cache_Off
      then
         Draw_Cache;
      end if;
      Save (Cr);
      Translate (Cr, C, C);
      Rotate (Cr, Gdouble (-Me_H));
      Set_Source_Surface (Cr, Cache,
                          -Gdouble (Cache_Size) / 2.0 + Gdouble ((Cache_X - Me_X) * Scale),
                          -Gdouble (Cache_Size) / 2.0 + Gdouble ((Cache_Z - Me_Z) * Scale));
      Cairo.Pattern.Set_Filter (Get_Source (Cr), Cairo.Pattern.Cairo_Filter_Bilinear);
      Paint (Cr);
      Restore (Cr);
      Set_Source_Rgba (Cr, 0.78, 0.78, 0.75, 0.9);

      --  route ahead
      if Has_Dest and then Natural (Route.Length) >= 2 then
         declare
            SX, SY : Gdouble;
         begin
            Set_Source_Rgba (Cr, 0.25, 0.6, 1.0, 0.95);
            Set_Line_Width (Cr, 5.0);
            Set_Line_Join (Cr, Cairo_Line_Join_Round);
            To_Screen (Me_X, Me_Z, SX, SY);
            Move_To (Cr, SX, SY);
            for I in Progress + 1 .. Route.Last_Index loop
               To_Screen (Route (I).X, Route (I).Z, SX, SY);
               Line_To (Cr, SX, SY);
            end loop;
            Stroke (Cr);
         end;
      end if;
      --  saved places
      for I in 1 .. Marker_Count loop
         declare
            SX, SY : Gdouble;
         begin
            To_Screen (Markers (I).X, Markers (I).Z, SX, SY);
            if (SX - C) ** 2 + (SY - C) ** 2 < (R - 6.0) ** 2 then
               Move_To (Cr, SX, SY - 6.0);
               Line_To (Cr, SX + 5.0, SY);
               Line_To (Cr, SX, SY + 6.0);
               Line_To (Cr, SX - 5.0, SY);
               Close_Path (Cr);
               Set_Source_Rgba (Cr, 0.2, 0.85, 0.75, 1.0);
               Fill_Preserve (Cr);
               Set_Source_Rgba (Cr, 0.0, 0.0, 0.0, 0.6);
               Set_Line_Width (Cr, 1.0);
               Stroke (Cr);
            end if;
         end;
      end loop;

      --  destination flag (pinned to the rim when far away)
      if Has_Dest then
         declare
            SX, SY : Gdouble;
            DX, DY, L : Gdouble;
         begin
            To_Screen (Dest_X, Dest_Z, SX, SY);
            DX := SX - C;
            DY := SY - C;
            L := Gdouble (Sqrt (Float (DX * DX + DY * DY)));
            if L > R - 10.0 then
               SX := C + DX / L * (R - 10.0);
               SY := C + DY / L * (R - 10.0);
            end if;
            Arc (Cr, SX, SY, 7.0, 0.0, 2.0 * Pi);
            Set_Source_Rgba (Cr, 0.9, 0.15, 0.15, 1.0);
            Fill (Cr);
         end;
      end if;

      --  you: an arrow pointing up
      Move_To (Cr, C, C - 11.0);
      Line_To (Cr, C + 7.0, C + 8.0);
      Line_To (Cr, C, C + 4.0);
      Line_To (Cr, C - 7.0, C + 8.0);
      Close_Path (Cr);
      Set_Source_Rgba (Cr, 1.0, 0.85, 0.2, 1.0);
      Fill (Cr);

      --  north marker on the rim
      declare
         NX : constant Gdouble := C - Gdouble (Sh) * (R - 12.0);
         NY : constant Gdouble := C - Gdouble (Ch) * (R - 12.0);
      begin
         Arc (Cr, NX, NY, 9.0, 0.0, 2.0 * Pi);
         Set_Source_Rgba (Cr, 0.0, 0.0, 0.0, 0.7);
         Fill (Cr);
         Select_Font_Face (Cr, "Sans", Cairo_Font_Slant_Normal, Cairo_Font_Weight_Bold);
         Set_Font_Size (Cr, 12.0);
         Set_Source_Rgba (Cr, 1.0, 0.3, 0.25, 1.0);
         Move_To (Cr, NX - 4.5, NY + 4.5);
         Show_Text (Cr, "N");
      end;
      Reset_Clip (Cr);
      New_Path (Cr);
      Arc (Cr, C, C, R, 0.0, 2.0 * Pi);
      Set_Source_Rgba (Cr, 1.0, 1.0, 1.0, 0.8);
      Set_Line_Width (Cr, 2.0);
      Stroke (Cr);
      return True;
   end Draw;

   procedure Save_Png (File_Name : String) is
      use Cairo;
      Surface : constant Cairo_Surface :=
        Cairo.Image_Surface.Create (Cairo.Image_Surface.Cairo_Format_ARGB32, Size, Size);
      Cr      : constant Cairo_Context := Create (Surface);
      Ok      : Boolean;
      Status  : Cairo_Status;
   begin
      Ok := Draw (null, Cr);
      Status := Cairo.Png.Write_To_Png (Surface, File_Name);
      pragma Unreferenced (Ok, Status);
      Destroy (Cr);
      Surface_Destroy (Surface);
   end Save_Png;

   function Current_Text return String is (To_String (Shown_Text));

   ---------------------------------------------------------------------------
   --  The big map
   ---------------------------------------------------------------------------

   function Draw_Big
     (Self : access Gtk.Widget.Gtk_Widget_Record'Class;
      Cr   : Cairo.Cairo_Context) return Boolean
   is
      pragma Unreferenced (Self);
      use Cairo;
      Pi : constant := Ada.Numerics.Pi;
      W  : constant Gdouble := Gdouble (Big_W);
      H  : constant Gdouble := Gdouble (Big_H);
      CX : constant Gdouble := W / 2.0;
      CY : constant Gdouble := H / 2.0;
      S  : constant Float := Big_Scale;

      --  north up: x to the right, z (south) down
      procedure To_Screen (X, Z : Float; SX, SY : out Gdouble) is
      begin
         SX := CX + Gdouble ((X - Me_X) * S);
         SY := CY + Gdouble ((Z - Me_Z) * S);
      end To_Screen;

      procedure Road (AX, AZ, BX, BZ, Width : Float; Named : Boolean) is
         X0, Y0, X1, Y1 : Gdouble;
      begin
         To_Screen (AX, AZ, X0, Y0);
         To_Screen (BX, BZ, X1, Y1);
         Set_Line_Width (Cr, Gdouble (Float'Max (0.6, Width * S * (if Named then 1.0 else 0.6))));
         Move_To (Cr, X0, Y0);
         Line_To (Cr, X1, Y1);
         Stroke (Cr);
      end Road;
      procedure Roads is new For_Segments_Near (Road);

      procedure Label (SX, SY : Gdouble; Text : String; Size : Gdouble) is
      begin
         Set_Font_Size (Cr, Size);
         Set_Source_Rgba (Cr, 0.0, 0.0, 0.0, 0.75);
         Move_To (Cr, SX + 7.0, SY + 5.0);
         Show_Text (Cr, Text);
         Set_Source_Rgba (Cr, 1.0, 1.0, 1.0, 0.95);
         Move_To (Cr, SX + 6.0, SY + 4.0);
         Show_Text (Cr, Text);
      end Label;
   begin
      Rectangle (Cr, 0.0, 0.0, W, H);
      Set_Source_Rgba (Cr, 0.10, 0.11, 0.14, 0.97);
      Fill_Preserve (Cr);
      Clip (Cr);

      --  the Seine
      if River.Points > 1 then
         declare
            SX, SY : Gdouble;
         begin
            Set_Source_Rgba (Cr, 0.20, 0.38, 0.62, 0.95);
            Set_Line_Width (Cr, Gdouble (Float'Max (3.0, 110.0 * S)));
            Set_Line_Cap (Cr, Cairo_Line_Cap_Round);
            Set_Line_Join (Cr, Cairo_Line_Join_Round);
            for I in 1 .. River.Points loop
               declare
                  X, Z : Float;
               begin
                  River.Point_At (I, X, Z);
                  To_Screen (X, Z, SX, SY);
                  if I = 1 then
                     Move_To (Cr, SX, SY);
                  else
                     Line_To (Cr, SX, SY);
                  end if;
               end;
            end loop;
            Stroke (Cr);
         end;
      end if;

      --  the streets
      Set_Source_Rgba (Cr, 0.70, 0.70, 0.68, 0.85);
      Set_Line_Cap (Cr, Cairo_Line_Cap_Round);
      Roads (Me_X, Me_Z, Sqrt (Float (CX * CX + CY * CY)) / S + 30.0);

      --  the route
      if Has_Dest and then Natural (Route.Length) >= 2 then
         declare
            SX, SY : Gdouble;
         begin
            Set_Source_Rgba (Cr, 0.25, 0.6, 1.0, 0.95);
            Set_Line_Width (Cr, 4.0);
            Set_Line_Join (Cr, Cairo_Line_Join_Round);
            To_Screen (Me_X, Me_Z, SX, SY);
            Move_To (Cr, SX, SY);
            for I in Progress + 1 .. Route.Last_Index loop
               To_Screen (Route (I).X, Route (I).Z, SX, SY);
               Line_To (Cr, SX, SY);
            end loop;
            Stroke (Cr);
         end;
      end if;

      Select_Font_Face (Cr, "Sans", Cairo_Font_Slant_Normal, Cairo_Font_Weight_Bold);
      --  the famous places
      for I in 1 .. Place_Count loop
         declare
            SX, SY : Gdouble;
         begin
            To_Screen (Places (I).X, Places (I).Z, SX, SY);
            Arc (Cr, SX, SY, 4.0, 0.0, 2.0 * Pi);
            Set_Source_Rgba (Cr, 1.0, 1.0, 1.0, 0.95);
            Fill (Cr);
            Label (SX, SY, To_String (Places (I).Name), 14.0);
         end;
      end loop;
      --  saved places
      for I in 1 .. Marker_Count loop
         declare
            SX, SY : Gdouble;
         begin
            To_Screen (Markers (I).X, Markers (I).Z, SX, SY);
            Move_To (Cr, SX, SY - 6.0);
            Line_To (Cr, SX + 5.0, SY);
            Line_To (Cr, SX, SY + 6.0);
            Line_To (Cr, SX - 5.0, SY);
            Close_Path (Cr);
            Set_Source_Rgba (Cr, 0.2, 0.85, 0.75, 1.0);
            Fill (Cr);
            if Length (Markers (I).Name) > 0 then
               Label (SX, SY, To_String (Markers (I).Name), 11.0);
            end if;
         end;
      end loop;
      --  the destination
      if Has_Dest then
         declare
            SX, SY : Gdouble;
         begin
            To_Screen (Dest_X, Dest_Z, SX, SY);
            Arc (Cr, SX, SY, 7.0, 0.0, 2.0 * Pi);
            Set_Source_Rgba (Cr, 0.9, 0.15, 0.15, 1.0);
            Fill (Cr);
            Label (SX, SY, To_String (Dest_Name), 13.0);
         end;
      end if;

      --  you, pointing the way you go
      declare
         FX : constant Gdouble := Gdouble (Sin (Me_H));
         FY : constant Gdouble := Gdouble (-Cos (Me_H));
         procedure P (A, B : Gdouble; First : Boolean := False) is
         begin
            --  A along, B to the right
            if First then
               Move_To (Cr, CX + A * FX - B * FY, CY + A * FY + B * FX);
            else
               Line_To (Cr, CX + A * FX - B * FY, CY + A * FY + B * FX);
            end if;
         end P;
      begin
         P (14.0, 0.0, First => True);
         P (-10.0, 9.0);
         P (-5.0, 0.0);
         P (-10.0, -9.0);
         Close_Path (Cr);
         Set_Source_Rgba (Cr, 1.0, 0.85, 0.2, 1.0);
         Fill_Preserve (Cr);
         Set_Source_Rgba (Cr, 0.0, 0.0, 0.0, 0.8);
         Set_Line_Width (Cr, 1.5);
         Stroke (Cr);
      end;

      --  a scale bar, and the keys
      declare
         Metres : constant Float :=
           (if S < 0.05 then 2000.0 elsif S < 0.2 then 1000.0 elsif S < 0.6 then 200.0 else 50.0);
         Bar : constant Gdouble := Gdouble (Metres * S);
      begin
         Set_Source_Rgba (Cr, 1.0, 1.0, 1.0, 0.9);
         Set_Line_Width (Cr, 3.0);
         Move_To (Cr, 24.0, H - 28.0);
         Line_To (Cr, 24.0 + Bar, H - 28.0);
         Stroke (Cr);
         Label (18.0 + Bar, H - 24.0,
                (if Metres >= 1000.0 then Integer'Image (Integer (Metres / 1000.0)) & " km"
                 else Integer'Image (Integer (Metres)) & " m"), 13.0);
         Label (12.0, 22.0, "Paris   (N up)        + / -  zoom      Shift+M or Esc  close", 14.0);
      end;
      Reset_Clip (Cr);
      return True;
   end Draw_Big;

   function Create_Big_Map return Gtk.Widget.Gtk_Widget is
   begin
      Gtk.Drawing_Area.Gtk_New (Big);
      Big.Set_Size_Request (Big_W, Big_H);
      Big.Set_Halign (Gtk.Widget.Align_Center);
      Big.Set_Valign (Gtk.Widget.Align_Center);
      Big.On_Draw (Draw_Big'Access);
      Big.Set_No_Show_All (True);
      return Gtk.Widget.Gtk_Widget (Big);
   end Create_Big_Map;

   procedure Show_Big (On : Boolean) is
   begin
      Big_On := On;
      if On then
         Big.Show;
         Big.Queue_Draw;
      else
         Big.Hide;
      end if;
   end Show_Big;

   function Big_Shown return Boolean is (Big_On);

   procedure Zoom_Big (Factor : Float) is
   begin
      Big_Scale := Float'Max (0.03, Float'Min (1.2, Big_Scale * Factor));
      if Big_On then
         Big.Queue_Draw;
      end if;
   end Zoom_Big;

   function Create_Minimap return Gtk.Widget.Gtk_Widget is
   begin
      Gtk.Drawing_Area.Gtk_New (Map);
      Map.Set_Size_Request (Size, Size);
      Map.Set_Halign (Gtk.Widget.Align_End);
      Map.Set_Valign (Gtk.Widget.Align_End);
      Map.Set_Margin_End (12);
      Map.Set_Margin_Bottom (34);
      Map.On_Draw (Draw'Access);
      return Gtk.Widget.Gtk_Widget (Map);
   end Create_Minimap;

   function Create_Instructions return Gtk.Widget.Gtk_Widget is
   begin
      Gtk.Label.Gtk_New (Text);
      Text.Set_Halign (Gtk.Widget.Align_Start);
      Text.Set_Valign (Gtk.Widget.Align_Start);
      Text.Set_Margin_Start (14);
      Text.Set_Margin_Top (14);
      Text.Set_No_Show_All (True);
      return Gtk.Widget.Gtk_Widget (Text);
   end Create_Instructions;

end Navigation;
