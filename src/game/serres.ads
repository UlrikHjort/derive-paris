--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  Inside the great glasshouse of the Jardin des Plantes, the Jardin
--  d'hiver of 1937, now the glasshouse of the tropical rainforest: under a
--  vault of glass, palms, banana plants and tree ferns, a pool and a
--  little waterfall, and the air warm and wet.  Come in from the cold and
--  the lens mists up; it clears as it warms.  Open 10:00 to 17:00.

with GL;

package Serres is

   function At_Door (X, Z : Float) return Boolean;
   function Open (Hour : Float) return Boolean;

   procedure Enter (From_X, From_Z : Float; Cold : Boolean);
   procedure Entrance (X, Z, Yaw : out Float);
   procedure Way_Out (X, Z, Yaw : out Float);
   function Floor_Y return Float;
   procedure Keep_Inside (X, Z : in out Float);
   function At_Exit (X, Z : Float) return Boolean;
   procedure Update (Dt : Float; X, Z : Float);
   function Caption (X, Z, Yaw : Float) return String;
   function Heading return String;
   function Arrival return String;
   function Leaving return String;
   procedure Draw (Model, Paint, Skin, Gallery : GL.GLint);

   function Fog return Float;
   --  The haze inside (per metre): thick on a misted lens, thinning to the
   --  damp air's

end Serres;
