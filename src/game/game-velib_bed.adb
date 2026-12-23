--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT

with Ceinture_Stations;

separate (Game)
procedure Velib_Bed (Dt : Float) is
   pragma Unreferenced (Dt);
   Found, Tun : Boolean;
   Bed, Across, TX, TZ, PX, PZ : Float;
   Ground : constant Float := Terrain.Height (Player.X, Player.Z);
   Press  : constant Boolean := Keys.Space and then not Space_Was;
   Still  : constant Boolean := abs Player.Speed < 0.6;

   procedure Say_It (Text : String; Time : Float := 4.0) is
   begin
      Announce := Ada.Strings.Unbounded.To_Unbounded_String (Text);
      Announce_Timer := Time;
      Street_Timer := 1.0;
   end Say_It;
begin
   Space_Was := Keys.Space;
   if not Riding_Velib or else not Ceinture.Loaded then
      Player.Bed := False;
      return;
   end if;
   Ceinture.Nearest (Player.X, Player.Z, (if Player.Bed then 6.0 else 11.0),
                     Found, Bed, Across, Tun, TX, TZ, PX, PZ);
   if Player.Bed then
      if Still and then Press then
         --  up the steps, the bike on the shoulder, to whichever side is free
         for K in 1 .. 2 loop
            declare
               S  : constant Float := (if K = 1 then 1.0 else -1.0);
               CX : constant Float := PX - S * 10.0 * TZ;
               CZ : constant Float := PZ + S * 10.0 * TX;
            begin
               if Terrain.Height (CX, CZ) - Player.Ground > 0.8
                 and then not World.Obstacle_At (CX, Terrain.Height (CX, CZ) + 1.0, CZ, 0.8)
               then
                  Player.X := CX;
                  Player.Z := CZ;
                  Player.Speed := 0.0;
                  Player.Bed := False;
                  Bed_Hinted := True;
                  Say_It ("Up the steps with the bike, back in the street");
                  exit;
               end if;
            end;
         end loop;
         return;
      end if;
      if not Found then
         Player.Bed := False;   --  (cannot be: it was on it)
         return;
      end if;
      --  where it comes up level with the street: off it, on the street
      if Across > 2.0 and then abs (Bed - Ground) < 0.8 then
         Player.Bed := False;
         return;
      end if;
      --  along the track, no more than 2.2 m off it
      if Across > 2.2 then
         Player.X := PX + (Player.X - PX) * 2.2 / Across;
         Player.Z := PZ + (Player.Z - PZ) * 2.2 / Across;
      end if;
      --  a walled-up tunnel ahead: stop
      declare
         F2, Tun2 : Boolean;
         B2, A2, X2, Z2, P2X, P2Z : Float;
         Dir : constant Float := (if Player.Speed >= 0.0 then 1.0 else -1.0);
      begin
         Ceinture.Nearest (Player.X + Dir * 2.0 * Sin (Player.Heading), Player.Z - Dir * 2.0 * Cos (Player.Heading),
                           6.0, F2, B2, A2, Tun2, X2, Z2, P2X, P2Z);
         if (F2 and then Tun2) or else Tun then
            if abs Player.Speed > 0.3 and then Announce_Timer <= 0.0 then
               Say_It ("The tunnel is walled up", 2.0);
            end if;
            Player.X := Player.X - Dir * 0.3 * Sin (Player.Heading);
            Player.Z := Player.Z + Dir * 0.3 * Cos (Player.Heading);
            Player.Speed := 0.0;
         end if;
      end;
      --  by one of its old stations
      declare
         St : constant Natural := Ceinture.Station_Near (Player.X, Player.Z);
      begin
         if St /= Bed_Station and then St /= 0 then
            Say_It (Ceinture_Stations.Stations (St).Name.all & ": "
                    & Ceinture_Stations.Stations (St).Story.all, 6.0);
         end if;
         Bed_Station := St;
      end;
   elsif Found and then not Tun and then Across < 2.5 and then abs (Bed - Ground) < 0.5 then
      --  where it is level with the street: just ride on along it
      Player.Bed := True;
   elsif Found and then not Tun and then Ground - Bed >= 1.5 then
      if Still and then Press then
         Player.X := PX;
         Player.Z := PZ;
         Player.Speed := 0.0;
         Player.Bed := True;
         --  (facing along the track, the nearer way round)
         declare
            H : constant Float := Arctan (TX, -TZ);
         begin
            Player.Heading := (if Cos (H - Player.Heading) < 0.0 then H + Ada.Numerics.Pi else H);
         end;
         Say_It ("Down the steps with the bike, onto the Petite Ceinture (stop, Space: back up)");
      elsif not Bed_Hinted and then Across > 5.0 then
         Bed_Hinted := True;
         Say_It ("Below the parapet, the Petite Ceinture's old tracks (stop, Space: down the steps)");
      end if;
   else
      Bed_Hinted := False;
   end if;
end Velib_Bed;
