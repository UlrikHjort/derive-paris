--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  Pétanque on the gravel of the Place Dauphine: three old men in caps play
--  there in the afternoon, Marcel and Jojo against Lucien, and you can make
--  up Lucien's side; and on the sand of the Arènes de Lutèce, Dédé and Momo
--  against Paulo.  Your record against each pair is kept between visits
--  (~/.derive_petanque); the losers buy the round.  Each throws two boules from the circle at the
--  cochonnet; the side with the boule nearest it scores a point for each of
--  its boules nearer than the other side's best; first to 13.

with GL;
with Math3D;

package Petanque is

   function Open (Hour, Rain : Float) return Boolean;
   --  They are out playing (afternoons until dusk, in the dry)

   function Near_Circle (X, Z : Float; Reach : Float := 7.0) return Boolean;

   function Partner return String;   --  your side's old man, here
   function Hint return String;

   procedure Join;
   procedure Leave;
   function Joined return Boolean;

   function Your_Turn return Boolean;
   --  Joined, and everything still: you are to throw

   procedure Circle (X, Z, Yaw : out Float);
   --  Where you stand to throw, facing down the piste

   procedure Waiting_Spot (X, Z, Yaw : out Float);
   --  Where you stand while the others throw, watching

   procedure Throw (Yaw, Power : Float);
   --  Your boule: Power 0 .. 1, from 3 to 12 m

   function Distance_Of (Power : Float) return Float;

   procedure Update (Dt, Hour, Rain : Float; Cam : Math3D.Vec3);

   procedure Message (Text : out String; Last : out Natural);
   --  What was said or done since last asked (Last = 0: nothing)

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Math3D.Vec3;
                   Hour, Rain : Float);

end Petanque;
