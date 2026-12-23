--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  Trains out of the big stations, two from each of the Gare du Nord, the
--  Gare de l'Est, the Gare de Lyon, Saint-Lazare and Austerlitz: TGVs,
--  double-deck suburban trains and Intercités.  Each runs its line
--  (train_*.txt, made by osm2tiles: the tracks from the platforms out to
--  the edge of the city, with their height, and which points are in a
--  tunnel) out and back again, waiting at the platform in between; the two
--  of a station take turns on its tracks.  In a long tunnel (under the
--  Paris Rive Gauche) a train is not drawn.
--
--  The metro on its viaducts (train_mNNx.txt, "metro" in the header): each
--  track one way, from tunnel mouth to tunnel mouth, its stations marked;
--  a five-car train comes out, stops at each, goes into the far tunnel and,
--  unseen, starts again.

with GL;
with Math3D;

package Trains is

   procedure Load (Dir : String);

   procedure Update (Dt : Float; Listener : Math3D.Vec3);

   procedure Draw (Model, Paint, Stripe, Roof : GL.GLint; Cam : Math3D.Vec3;
                   Night : Float := 0.0);
   --  Body in Paint, the stripe and the roof in the other two colours; the
   --  windows lit after dark

   procedure Leave_Now;
   --  Every train at a platform sets off (testing)

   procedure Push (X, Z : in out Float; Feet : Float);
   --  Someone on foot by a passing train is pushed out of its way

   --  Riding one, in the cab at the front.  A main-line train: walk into
   --  it while it stands at its platform; it takes you out to the edge of
   --  the city and back in.  The metro up on its viaduct: stand in the
   --  street under a station (the stairs up are taken as climbed) and you
   --  board the next train to stop there; off at any station, down in the
   --  street again, and at the last one before the tunnel all get off.

   function Board_At (X, Z, Feet : Float) return Natural;
   --  The train to board from there, or 0

   function Under_Station (X, Z, Feet : Float) return Boolean;
   --  On foot under a metro station on its viaduct

   function Is_Metro (Id : Positive) return Boolean;

   procedure Ride_Eye (Id : Positive; X, Z, Floor_Y, Heading : out Float);
   --  In the cab: where you stand, and the way the train goes

   function Standing (Id : Positive) return Boolean;
   --  Stopped where you can get off (a platform, a station)

   function Terminus (Id : Positive) return Boolean;
   --  The metro at the last station before its tunnel: all off

   procedure Alight (Id : Positive; X, Z : in out Float);
   --  Off: on the platform beside it, the side of (X, Z) where you got on,
   --  or down in the street

   procedure Door (Id : Positive; X, Z : out Float);
   --  Where to step in, by the middle of the train (testing); the metro:
   --  under its first station

   procedure Ride (Id : Natural);
   --  Riding it (0: none); a train you ride does not idle long at the
   --  edge of the city

end Trains;
