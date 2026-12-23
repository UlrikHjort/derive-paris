--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
separate (Game)
procedure Update_Walk (Dt : Float) is
   Speed : constant Float := (if Keys.Shift then 4.2 else 1.5);
   Fwd_X : constant Float := Sin (Walk_Yaw);
   Fwd_Z : constant Float := -Cos (Walk_Yaw);
   DX, DZ : Float := 0.0;
   Turn  : constant Float := 1.8 * Dt;

   procedure Read_Keys is
   begin
      --  the arrows turn too, for those without a mouse
      if Keys.Left then
         Walk_Yaw := Walk_Yaw - Turn;
      elsif Keys.Right then
         Walk_Yaw := Walk_Yaw + Turn;
      end if;
      if Keys.Page_Up then
         Walk_Pitch := Float'Min (1.4, Walk_Pitch + Turn);
      elsif Keys.Page_Down then
         Walk_Pitch := Float'Max (-1.4, Walk_Pitch - Turn);
      end if;
      if Keys.W or else Keys.Up then
         DX := DX + Fwd_X;
         DZ := DZ + Fwd_Z;
      elsif Keys.S or else Keys.Down then
         DX := DX - Fwd_X;
         DZ := DZ - Fwd_Z;
      end if;
      if Keys.A then
         DX := DX + Fwd_Z;
         DZ := DZ - Fwd_X;
      elsif Keys.D then
         DX := DX - Fwd_Z;
         DZ := DZ + Fwd_X;
      end if;
   end Read_Keys;
begin
   --  in the air nothing on the ground takes you in
   if Gliding then
      Read_Keys;
      if Keys.A then
         Walk_Yaw := Walk_Yaw - Turn;
      elsif Keys.D then
         Walk_Yaw := Walk_Yaw + Turn;
      end if;
      Update_Glide (Dt);
      Traffic.Set_Walker (False, 0.0, 0.0);
      return;
   end if;
   if Floating then
      Read_Keys;
      declare
         Rate : constant Float := (if Keys.Shift then 24.0 else 7.0);
         L : constant Float := Sqrt (DX * DX + DZ * DZ);
      begin
         if L > 0.0 then
            Walk_X := Walk_X + DX / L * Rate * Dt;
            Walk_Z := Walk_Z + DZ / L * Rate * Dt;
         end if;
         if Keys.Space then
            Feet_Y := Feet_Y + Rate * Dt;
         elsif Keys.Ctrl then
            Feet_Y := Feet_Y - Rate * Dt;
         end if;
         --  (down into the railway's cutting, too)
         Feet_Y := Float'Max (Terrain.Height (Walk_X, Walk_Z) - 6.0,
                              Float'Min (Feet_Y, Terrain.Height (Walk_X, Walk_Z) + 400.0));
      end;
      Traffic.Set_Walker (False, 0.0, 0.0);
      return;
   end if;
   --  in the balloon: up on its cable and down again
   if In_Balloon then
      if Balloon.Landed then
         In_Balloon := False;
         Balloon.Alight (Walk_X, Walk_Z);
         Announce := Ada.Strings.Unbounded.To_Unbounded_String ("Back on the ground, in the Parc André-Citroën");
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      else
         Balloon.Ride_Eye (Walk_X, Walk_Z, Cabin_Floor);
         return;
      end if;
   end if;
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Boat and then Balloon.At_Mark (Walk_X, Walk_Z)
   then
      Balloon.Board;
      In_Balloon := True;
      Balloon.Ride_Eye (Walk_X, Walk_Z, Cabin_Floor);
      Traffic.Set_Walker (False, 0.0, 0.0);
      Announce := Ada.Strings.Unbounded.To_Unbounded_String
        ("Aboard the balloon: up to 150 m over Paris, and down again");
      Announce_Timer := 4.0;
      Street_Timer := 1.0;
      return;
   end if;
   --  in the funicular: carried up (or down), off at the other end
   if On_Funicular then
      if Funicular.Arrived then
         On_Funicular := False;
         Funicular.Alight (Walk_X, Walk_Z);
         Announce := Ada.Strings.Unbounded.To_Unbounded_String
           ((if Walk_Z < -3200.0 then "The Sacré-Cœur, at the top of Montmartre"
             else "Place Suzanne-Valadon, at the foot of the hill"));
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      else
         Funicular.Ride_Eye (Walk_X, Walk_Z, Cabin_Floor);
         return;
      end if;
   end if;
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Boat and then Funicular.At_Station (Walk_X, Walk_Z)
   then
      Funicular.Board (Walk_X, Walk_Z);
      On_Funicular := True;
      Funicular.Ride_Eye (Walk_X, Walk_Z, Cabin_Floor);
      Traffic.Set_Walker (False, 0.0, 0.0);
      Announce := Ada.Strings.Unbounded.To_Unbounded_String
        ("Aboard the Funiculaire de Montmartre: the doors close, and off it goes");
      Announce_Timer := 4.0;
      Street_Timer := 1.0;
      return;
   end if;
   --  on a train: in the cab, carried along (the mouse looks round)
   Off_Train_Wait := Float'Max (0.0, Off_Train_Wait - Dt);
   if On_Train then
      if Trains.Terminus (Train_Id) then
         Off_The_Train ("The last station before the tunnel: all change, down in the street");
      else
         declare
            Heading : Float;
            Turned  : Float;
         begin
            Trains.Ride_Eye (Train_Id, Walk_X, Walk_Z, Train_Floor, Heading);
            --  (you turn as it does)
            Turned := Heading - Train_Way;
            while Turned > Ada.Numerics.Pi loop
               Turned := Turned - 2.0 * Ada.Numerics.Pi;
            end loop;
            while Turned < -Ada.Numerics.Pi loop
               Turned := Turned + 2.0 * Ada.Numerics.Pi;
            end loop;
            Walk_Yaw := Walk_Yaw + Turned;
            Train_Way := Heading;
         end;
         Traffic.Set_Walker (False, 0.0, 0.0);
         return;
      end if;
   end if;
   --  on a boat: carried along (the mouse looks round)
   if On_Boat then
      declare
         Heading : Float;
      begin
         Boats.Ride_Eye (Walk_X, Walk_Z, Boat_Deck, Heading);
      end;
      return;
   end if;
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then On_A_Decal
   then
      return;
   end if;
   --  into a train at its platform, or the metro stopping overhead
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not Floating and then not On_Roof
   then
      declare
         Feet : constant Float := Terrain.Height (Walk_X, Walk_Z);
         Id   : constant Natural :=
           (if Off_Train_Wait > 0.0 then 0 else Trains.Board_At (Walk_X, Walk_Z, Feet));
         Heading : Float;
      begin
         if Id > 0 then
            Board_X := Walk_X;
            Board_Z := Walk_Z;
            Train_Id := Id;
            On_Train := True;
            Trains.Ride (Id);
            Trains.Ride_Eye (Id, Walk_X, Walk_Z, Train_Floor, Heading);
            Train_Way := Heading;
            Walk_Yaw := Heading;
            Walk_Pitch := 0.0;
            Traffic.Set_Walker (False, 0.0, 0.0);
            Announce := Ada.Strings.Unbounded.To_Unbounded_String
              ((if Trains.Is_Metro (Id)
                then "Up the stairs and aboard the metro, in the cab (Q: off at a station)"
                else "Aboard, in the cab: out to the edge of Paris and back (Q: off at the platform)"));
            Announce_Timer := 5.0;
            Street_Timer := 1.0;
            return;
         end if;
         --  under a station of the metro up on its viaduct: wait for a train
         if Trains.Under_Station (Walk_X, Walk_Z, Feet) then
            if not Under_Hinted and then Off_Train_Wait <= 0.0 then
               Under_Hinted := True;
               Announce := Ada.Strings.Unbounded.To_Unbounded_String
                 ("A metro station overhead: wait here, and up you go when a train stops");
               Announce_Timer := 4.0;
               Street_Timer := 1.0;
            end if;
         else
            Under_Hinted := False;
         end if;
      end;
   end if;
   --  the yellow mark by the landing: a motorboat of your own
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then Mode = Driving and then Motorboat.At_Hire (Walk_X, Walk_Z)
   then
      Parked := Player;
      Motorboat.Launch (Player);
      Car.Set_Player_Model (Car.Vedette);
      Boating := True;
      Walking := False;
      Capture_Mouse (False);
      Traffic.Set_Walker (False, 0.0, 0.0);
      Cam_Pos := (Player.X, 4.0 + Player.Ground, Player.Z) - 9.0 * Car.Forward (Player);
      Cam_Look := (Player.X, 1.0 + Player.Ground, Player.Z);
      Announce := Ada.Strings.Unbounded.To_Unbounded_String
        ("A motorboat of your own: the Seine is yours.  Back here and Q to tie up");
      Announce_Timer := 5.0;
      Street_Timer := 1.0;
      return;
   end if;
   --  the bateaux-mouches' landing: aboard
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then Boats.At_Landing (Walk_X, Walk_Z)
   then
      declare
         Heading : Float;
      begin
         Boats.Board;
         if Boats.Riding then
            On_Boat := True;
            Boats.Ride_Eye (Walk_X, Walk_Z, Boat_Deck, Heading);
            Walk_Yaw := Heading;
            Walk_Pitch := 0.0;
            Traffic.Set_Walker (False, 0.0, 0.0);
            Announce := Ada.Strings.Unbounded.To_Unbounded_String
              ("Aboard a bateau-mouche: down the Seine to the Eiffel Tower and back (Q: ashore)");
            Announce_Timer := 5.0;
            Street_Timer := 1.0;
         end if;
      end;
      return;
   end if;
   if In_Room then
      Rooms.Set_Hour (Hour);
      Rooms.Update (Dt, Walk_X, Walk_Z);
      Rooms.Keep_Inside (Walk_X, Walk_Z, Walk_Yaw);   --  (the metro: into the car when it leaves)
      if Rooms.At_Exit (Walk_X, Walk_Z) then
         Leave_Room;
         return;
      end if;
   elsif not In_Museum and then not In_Hall_B and then not On_Tower and then not On_Arc
     and then Ufo.In_Beam (Walk_X, Walk_Z)
   then
      Enter_Room (Rooms.Room_C);
      return;
   elsif not In_Museum and then not In_Hall_B and then not On_Tower and then not On_Arc
     and then Street_Life.At_Entrance (Walk_X, Walk_Z)
   then
      Enter_Room (Rooms.Room_Metro);   --  down into the metro
      return;
   end if;
   --  a bracelet seller on the Butte has tied one on you: Space pays
   if Butte.Asking and then Keys.Space and then not Space_Was then
      Space_Was := True;
      Butte.Pay;
      return;
   end if;
   --  the animals of the Ménagerie, told as you come up to them
   if not In_Room and then not In_Museum and then not In_Hall_B then
      declare
         T : constant String := Menagerie.Told (Walk_X, Walk_Z);
      begin
         if T /= "" then
            Announce := Ada.Strings.Unbounded.To_Unbounded_String (T);
            Announce_Timer := 5.0;
            Street_Timer := 1.0;
         end if;
      end;
   end if;
   --  the Grandes Serres of the Jardin des Plantes: Space at the door
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Roof and then Serres.At_Door (Walk_X, Walk_Z)
   then
      if Keys.Space and then not Space_Was then
         Space_Was := True;
         if Serres.Open (Hour) then
            Enter_Room (Rooms.Room_Serres);
            return;
         end if;
         Announce := Ada.Strings.Unbounded.To_Unbounded_String ("The glasshouses are closed: open from 10:00 to 17:00");
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      elsif not Serres_Hinted then
         Serres_Hinted := True;
         Announce := Ada.Strings.Unbounded.To_Unbounded_String
           ("The Grandes Serres, the glasshouses (Space: go in, into the tropical rainforest)");
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      end if;
   else
      Serres_Hinted := False;
   end if;
   --  the Panthéon: Space under its portico to go in (in the day)
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Roof and then Pantheon.At_Door (Walk_X, Walk_Z)
   then
      if Keys.Space and then not Space_Was then
         Space_Was := True;
         if Pantheon.Open (Hour) then
            Enter_Room (Rooms.Room_Pantheon);
            return;
         end if;
         Announce := Ada.Strings.Unbounded.To_Unbounded_String ("The Panthéon is closed: open from 10:00 to 18:00");
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      elsif not Pantheon_Hinted then
         Pantheon_Hinted := True;
         Announce := Ada.Strings.Unbounded.To_Unbounded_String
           ("The Panthéon (Space: go in, to Foucault's pendulum)");
         Announce_Timer := 3.0;
         Street_Timer := 1.0;
      end if;
   else
      Pantheon_Hinted := False;
   end if;
   --  the flea market at Saint-Ouen (weekends and Mondays): Space at a
   --  stall to ask the price; then the offer swings up and down, and
   --  Space makes it; a step away ends the haggling
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Roof and then Puces.Open (Hour)
     and then Puces.Near_Market (Walk_X, Walk_Z)
   then
      declare
         Press : constant Boolean := Keys.Space and then not Space_Was;
         Stall : constant Natural := Puces.Near_Stall (Walk_X, Walk_Z);
         procedure Say_It (Text : String; Time : Float := 5.0) is
         begin
            Announce := Ada.Strings.Unbounded.To_Unbounded_String (Text);
            Announce_Timer := Time;
            Street_Timer := 1.0;
         end Say_It;
      begin
         if Puces.Haggling then
            if Stall = 0 then
               Puces.Leave;
               Say_It ("You walk on: « Bonne journée ! »", 2.5);
            else
               if Haggle_Rising then
                  Haggle_Swing := Haggle_Swing + 0.45 * Dt;
                  if Haggle_Swing >= 1.0 then
                     Haggle_Swing := 1.0;
                     Haggle_Rising := False;
                  end if;
               else
                  Haggle_Swing := Haggle_Swing - 0.45 * Dt;
                  if Haggle_Swing <= 0.0 then
                     Haggle_Swing := 0.0;
                     Haggle_Rising := True;
                  end if;
               end if;
               if Press then
                  Puces.Offer (Haggle_Swing);
                  Haggle_Swing := 0.0;
                  Haggle_Rising := True;
               elsif Announce_Timer < 1.5 then
                  declare
                     Bar : String (1 .. 20) := (others => '-');
                  begin
                     Bar (1 .. Natural (20.0 * Haggle_Swing)) := (others => '|');
                     Say_It ("They ask" & Natural'Image (Puces.Asking) & " euros.  Your offer  [" & Bar & "]"
                             & Natural'Image (Puces.Offer_Of (Haggle_Swing)) & " euros  (Space: offer it)", 0.3);
                  end;
               end if;
            end if;
            Space_Was := Keys.Space;
         elsif Stall > 0 then
            if Puces.Sold (Stall) then
               if Puces_Hinted /= Stall then
                  Puces_Hinted := Stall;
                  Say_It ("Bric-à-brac (you have bought the best thing here already)", 3.0);
               end if;
            elsif Press then
               Space_Was := Keys.Space;
               Haggle_Swing := 0.0;
               Haggle_Rising := True;
               Puces.Start (Stall);
            elsif Puces_Hinted /= Stall then
               Puces_Hinted := Stall;
               Say_It ("For sale: " & Puces.Ware (Stall) & "  (Space: ask the price)", 4.0);
            end if;
         else
            Puces_Hinted := 0;
         end if;
      end;
   end if;
   --  pétanque on the Place Dauphine: Space by the circle to join the old
   --  men; on your turn, aim by looking and hold Space for the swing; walk
   --  off to leave the game
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Roof and then not On_Bed and then not On_Chair
   then
      declare
         Press : constant Boolean := Keys.Space and then not Space_Was;
         procedure Say_It (Text : String; Time : Float := 5.0) is
         begin
            Announce := Ada.Strings.Unbounded.To_Unbounded_String (Text);
            Announce_Timer := Time;
            Street_Timer := 1.0;
         end Say_It;
      begin
         if Petanque.Joined then
            Read_Keys;
            if DX /= 0.0 or else DZ /= 0.0 then
               Petanque.Leave;
               Boule_Turn := False;
               Say_It ("You leave the game - " & Petanque.Partner & ": « À la prochaine ! »", 3.0);
            else
               declare
                  X, Z, Yaw : Float;
                  Turn_Now : constant Boolean := Petanque.Your_Turn;
               begin
                  if Turn_Now then
                     Petanque.Circle (X, Z, Yaw);
                  else
                     Petanque.Waiting_Spot (X, Z, Yaw);
                  end if;
                  Walk_X := X;
                  Walk_Z := Z;
                  if Turn_Now /= Boule_Turn then
                     --  (into the circle, facing down the piste; or out)
                     Walk_Yaw := Yaw;
                     Walk_Pitch := -0.15;
                     Boule_Power := 0.0;
                     Boule_Rising := True;
                     if Turn_Now then
                        Say_It ("Your boule: aim by looking, hold Space and let go - the longer, the farther", 6.0);
                     end if;
                  end if;
                  Boule_Turn := Turn_Now;
                  if Turn_Now then
                     if Keys.Space then
                        --  the swing: up to full and back down again
                        if Boule_Rising then
                           Boule_Power := Boule_Power + 0.65 * Dt;
                           if Boule_Power >= 1.0 then
                              Boule_Power := 1.0;
                              Boule_Rising := False;
                           end if;
                        else
                           Boule_Power := Boule_Power - 0.65 * Dt;
                           if Boule_Power <= 0.0 then
                              Boule_Power := 0.0;
                              Boule_Rising := True;
                           end if;
                        end if;
                        declare
                           Bar : String (1 .. 20) := (others => '-');
                           M : constant String := Natural'Image (Natural (Petanque.Distance_Of (Boule_Power)));
                        begin
                           Bar (1 .. Natural (20.0 * Boule_Power)) := (others => '|');
                           Say_It ("Swing  [" & Bar & "]" & M & " m", 0.5);
                        end;
                     elsif Space_Was and then Boule_Power > 0.0 then
                        Petanque.Throw (Walk_Yaw, Boule_Power);
                        Boule_Power := 0.0;
                        Boule_Rising := True;
                     end if;
                  end if;
               end;
            end if;
            Space_Was := Keys.Space;
            Traffic.Set_Walker (True, Walk_X, Walk_Z);
            return;
         end if;
         if Petanque.Open (Hour, Rain_Amount) and then Petanque.Near_Circle (Walk_X, Walk_Z) then
            if Press then
               Space_Was := Keys.Space;
               Boule_Turn := False;
               Petanque.Join;
               return;
            elsif not Boule_Hinted then
               Boule_Hinted := True;
               Say_It (Petanque.Hint, 4.0);
            end if;
         elsif not Petanque.Near_Circle (Walk_X, Walk_Z, 12.0) then
            Boule_Hinted := False;
         end if;
      end;
   end if;
   --  a café terrace: Space by a chair to sit down at its table, and watch
   --  the street go by (time runs faster); a coffee is brought; Space, or
   --  a step, to get up
   if not In_Museum and then not In_Hall_B and then not In_Room and then not On_Tower
     and then not On_Arc and then not On_Roof and then not On_Bed
   then
      declare
         Press : constant Boolean := Keys.Space and then not Space_Was;
         procedure Say_It (Text : String; Time : Float := 5.0) is
         begin
            Announce := Ada.Strings.Unbounded.To_Unbounded_String (Text);
            Announce_Timer := Time;
            Street_Timer := 1.0;
         end Say_It;
      begin
         if On_Chair then
            Space_Was := Keys.Space;
            Chair_Time := Chair_Time + Dt;
            if Chair_Steps = 0 and then Chair_Time > 4.0 then
               Chair_Steps := 1;
               Say_It ("The waiter: « Bonjour ! Qu'est-ce que je vous sers ? »  You: « Un café, s'il vous plaît. »");
            elsif Chair_Steps = 1 and then Chair_Time > 12.0 then
               Chair_Steps := 2;
               --  (on the table, on the chair's side of it)
               declare
                  Len : constant Float := Float'Max (0.01, Sqrt ((Walk_X - Chair_Table.X) ** 2
                                                                + (Walk_Z - Chair_Table.Z) ** 2));
               begin
                  Street_Life.Put_Cup (True, Chair_Table.X + 0.16 * (Walk_X - Chair_Table.X) / Len,
                                       Chair_Table.Y,
                                       Chair_Table.Z + 0.16 * (Walk_Z - Chair_Table.Z) / Len);
               end;
               Say_It ("« Voilà, un café. »  A little cup, black and strong; time slows down here, the street goes by");
            end if;
            Read_Keys;
            if Press or else DX /= 0.0 or else DZ /= 0.0 then
               --  up, a step back from the table
               On_Chair := False;
               Street_Life.Put_Cup (False);
               Walk_X := Walk_X + 0.6 * Sin (Walk_Yaw);   --  (a step out, towards the street)
               Walk_Z := Walk_Z - 0.6 * Cos (Walk_Yaw);
               if Chair_Steps = 2 then
                  Say_It ("You leave a coin by the saucer and get up", 3.0);
               end if;
            end if;
            Traffic.Set_Walker (True, Walk_X, Walk_Z);
            return;
         end if;
         declare
            Found : Boolean;
            SX, SZ, Yaw, TX, TY, TZ : Float;
         begin
            Street_Life.Nearest_Seat (Walk_X, Walk_Z, 1.3, Found, SX, SZ, Yaw, TX, TY, TZ);
            if Found and then Press then
               Space_Was := Keys.Space;
               On_Chair := True;
               Chair_Time := 0.0;
               Chair_Steps := 0;
               Chair_Table := (TX, TY, TZ);
               Walk_X := SX;
               Walk_Z := SZ;
               Walk_Yaw := Yaw;
               Walk_Pitch := -0.2;
               Say_It ("You sit down at a little marble table on the terrace", 3.0);
               return;
            elsif Found and then not Chair_Hinted then
               Chair_Hinted := True;
               Say_It ("A café terrace (Space: sit down at a table)", 3.0);
            elsif not Found then
               Chair_Hinted := False;
            end if;
         end;
      end;
   end if;
   --  the Petite Ceinture: Space by its parapet, down the steps to its
   --  track bed; Space down there, up again to the street
   if Ceinture.Loaded and then not In_Museum and then not In_Hall_B and then not In_Room
     and then not On_Tower and then not On_Arc and then not On_Roof
   then
      declare
         Found, Tun : Boolean;
         Bed, Across, TX, TZ, PX, PZ : Float;
         Ground : constant Float := Terrain.Height (Walk_X, Walk_Z);
         Press  : constant Boolean := Keys.Space and then not Space_Was;
         procedure Say_It (Text : String) is
         begin
            Announce := Ada.Strings.Unbounded.To_Unbounded_String (Text);
            Announce_Timer := 4.0;
            Street_Timer := 1.0;
         end Say_It;
      begin
         Space_Was := Keys.Space;
         Ceinture.Nearest (Walk_X, Walk_Z, 11.0, Found, Bed, Across, Tun, TX, TZ, PX, PZ);
         if On_Bed then
            if Press then
               --  up the steps, out to whichever side is free
               for K in 1 .. 2 loop
                  declare
                     S  : constant Float := (if K = 1 then 1.0 else -1.0);
                     CX : constant Float := PX - S * 10.0 * TZ;
                     CZ : constant Float := PZ + S * 10.0 * TX;
                  begin
                     if Terrain.Height (CX, CZ) - Bed_Y > 0.8
                       and then not World.Obstacle_At (CX, Terrain.Height (CX, CZ) + 1.0, CZ, 0.5)
                     then
                        Walk_X := CX;
                        Walk_Z := CZ;
                        On_Bed := False;
                        Bed_Hinted := True;
                        Say_It ("Up the steps, back in the street");
                        exit;
                     end if;
                  end;
               end loop;
               return;
            end if;
         elsif Found and then not Tun and then Across < 2.5 and then abs (Bed - Ground) < 0.5 then
            --  where it is level with the street: just walk on along it
            On_Bed := True;
            Bed_Y := Bed;
         elsif Found and then not Tun and then Ground - Bed >= 1.5 then
            if Press then
               Walk_X := PX;
               Walk_Z := PZ;
               On_Bed := True;
               Bed_Y := Bed;
               Walk_Yaw := Arctan (TX, -TZ) + (if Cos (Arctan (TX, -TZ) - Walk_Yaw) < 0.0 then Ada.Numerics.Pi else 0.0);
               Say_It ("The Petite Ceinture, the old railway round Paris, closed since 1934 (Space: back up)");
               return;
            elsif not Bed_Hinted and then Across > 5.0 then
               Bed_Hinted := True;
               Say_It ("Below the parapet, the Petite Ceinture's old tracks (Space: down the steps)");
            end if;
         else
            Bed_Hinted := False;
         end if;
      end;
   end if;
   Read_Keys;
   if DX /= 0.0 or else DZ /= 0.0 then
      declare
         L : constant Float := Sqrt (DX * DX + DZ * DZ);
         Hit : Boolean;
         NX, NZ : Float;
         Was_X : constant Float := Walk_X;
         Was_Z : constant Float := Walk_Z;
      begin
         Walk_X := Walk_X + DX / L * Speed * Dt;
         Walk_Z := Walk_Z + DZ / L * Speed * Dt;
         if On_Tower then
            Tower.Keep_On_Deck (Walk_X, Walk_Z);
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            return;
         end if;
         if On_Arc then
            Arc_Top.Keep_On_Roof (Walk_X, Walk_Z);
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            return;
         end if;
         if In_Room then
            Rooms.Keep_Inside (Walk_X, Walk_Z, Walk_Yaw);
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            return;
         end if;
         if In_Hall_B then
            Hall_B.Keep_Inside (Walk_X, Walk_Z);
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            if Hall_B.At_Exit (Walk_X, Walk_Z) then
               Leave_Hall_B;
            end if;
            return;
         end if;
         if In_Museum then
            Museum.Keep_Inside (Walk_X, Walk_Z);
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            if Museum.At_Exit (Walk_X, Walk_Z) then
               Leave_Museum;
            end if;
            return;
         end if;
         --  on a roof: walk about on it, but not off its edge
         if On_Roof then
            if abs (World.Roof_Below (Walk_X, Walk_Z, Feet_Y) - Feet_Y) > 0.4 then
               Walk_X := Was_X;
               Walk_Z := Was_Z;
            end if;
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            return;
         end if;
         --  down on the Petite Ceinture: along its tracks, not into its
         --  walled-up tunnels; off it where it comes up level with the street
         if On_Bed then
            declare
               Found, Tun : Boolean;
               Bed, Across, TX, TZ, PX, PZ : Float;
            begin
               Ceinture.Nearest (Walk_X, Walk_Z, 4.0, Found, Bed, Across, Tun, TX, TZ, PX, PZ);
               --  (and keep a metre from a tunnel's wall)
               if Found and then not Tun then
                  declare
                     F2 : Boolean;
                     B2, A2, X2, Z2, P2X, P2Z : Float;
                     M  : constant Float := Sqrt ((Walk_X - Was_X) ** 2 + (Walk_Z - Was_Z) ** 2);
                  begin
                     if M > 0.0001 then
                        Ceinture.Nearest (Walk_X + (Walk_X - Was_X) / M, Walk_Z + (Walk_Z - Was_Z) / M, 4.0,
                                          F2, B2, A2, Tun, X2, Z2, P2X, P2Z);
                        Tun := F2 and then Tun;
                     end if;
                  end;
               end if;
               if Found and then not Tun then
                  --  no more than 2.2 m off it: between two tracks, but not
                  --  into a platform; along that edge, not stuck on it
                  if Across > 2.2 then
                     Walk_X := PX + (Walk_X - PX) * 2.2 / Across;
                     Walk_Z := PZ + (Walk_Z - PZ) * 2.2 / Across;
                  end if;
                  Bed_Y := Bed;
                  --  by one of its old stations
                  declare
                     St : constant Natural := Ceinture.Station_Near (Walk_X, Walk_Z);
                  begin
                     if St /= Bed_Station and then St /= 0 then
                        Announce := Ada.Strings.Unbounded.To_Unbounded_String
                          (Ceinture_Stations.Stations (St).Name.all & ": "
                           & Ceinture_Stations.Stations (St).Story.all);
                        Announce_Timer := 6.0;
                        Street_Timer := 1.0;
                     end if;
                     Bed_Station := St;
                  end;
               elsif Found then
                  Walk_X := Was_X;
                  Walk_Z := Was_Z;
                  if Announce_Timer <= 0.0 then
                     Announce := Ada.Strings.Unbounded.To_Unbounded_String ("The tunnel is walled up");
                     Announce_Timer := 2.0;
                     Street_Timer := 1.0;
                  end if;
               elsif abs (Bed_Y - Terrain.Height (Walk_X, Walk_Z)) < 0.8 then
                  On_Bed := False;
               else
                  Walk_X := Was_X;
                  Walk_Z := Was_Z;
               end if;
            end;
            Walk_Step := Walk_Step + Dt * Speed * 4.2;
            Traffic.Set_Walker (True, Walk_X, Walk_Z);
            return;
         end if;
         --  walls, and the parked car, and out of a train's way
         World.Collide (Walk_X, Walk_Z, 0.35, Hit, NX, NZ);
         Trains.Push (Walk_X, Walk_Z, Walk_Eye.Y - 1.65);
         if Museum.Touching_Pyramid (Walk_X, Walk_Z) then
            Enter_Museum;
            return;
         end if;
         if Hall_B.Touching_Entrance (Walk_X, Walk_Z) then
            Enter_Hall_B;
            return;
         end if;
         if Tower.Under (Walk_X, Walk_Z) then
            Go_Up;
            return;
         end if;
         if Arc_Top.Under (Walk_X, Walk_Z) then
            Up_The_Arc;
            return;
         end if;
         declare
            CX : constant Float := Walk_X - Player.X;
            CZ : constant Float := Walk_Z - Player.Z;
            CD : constant Float := Sqrt (CX * CX + CZ * CZ);
         begin
            if CD < 1.6 and then CD > 0.01 then
               Walk_X := Player.X + CX / CD * 1.6;
               Walk_Z := Player.Z + CZ / CD * 1.6;
            end if;
         end;
         Walk_Step := Walk_Step + Dt * Speed * 4.2;
      end;
   end if;
   Traffic.Set_Walker (True, Walk_X, Walk_Z);
end Update_Walk;
