--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  Inside the Panthéon: the great cross of its nave in pale stone, the
--  dome over the crossing, and under it Foucault's pendulum, swinging as
--  it has since 1851 to show the Earth turn: its plane goes round 11.3
--  degrees an hour (15 degrees times the sine of the latitude of Paris),
--  knocking down one by one the little pins set in a ring round it.  One
--  of the Rooms; in by the doors under the portico, 10:00 to 18:00.

with GL;

package Pantheon is

   function At_Door (X, Z : Float) return Boolean;
   --  In front of the portico, in the street

   function Open (Hour : Float) return Boolean;

   procedure Enter (From_X, From_Z : Float);
   procedure Entrance (X, Z, Yaw : out Float);
   procedure Way_Out (X, Z, Yaw : out Float);
   function Floor_Y return Float;
   procedure Keep_Inside (X, Z : in out Float);
   function At_Exit (X, Z : Float) return Boolean;
   procedure Set_Hour (Hour : Float);
   procedure Update (Dt : Float; X, Z : Float);
   function Caption (X, Z, Yaw : Float) return String;
   function Status return String;
   function Heading return String;
   function Arrival return String;
   function Leaving return String;
   procedure Draw (Model, Paint, Skin, Gallery : GL.GLint);

end Pantheon;
