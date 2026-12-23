--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The Ménagerie of the Jardin des Plantes, opened in 1794: wallabies
--  hopping about their lawn, red pandas on their climbing logs (mostly
--  asleep), and birds wheeling in the great aviary.  Each is told once as
--  you walk up.

with GL;
with Math3D;

package Menagerie is

   procedure Update (Dt, Hour : Float; Cam : Math3D.Vec3);
   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Math3D.Vec3);

   function Told (X, Z : Float) return String;
   --  What you see as you come up to it (once each visit; "" otherwise)

end Menagerie;
