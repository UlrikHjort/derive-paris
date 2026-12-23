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

end Trains;
