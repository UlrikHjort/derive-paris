--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The Marché aux Puces de Saint-Ouen: on Saturdays, Sundays and Mondays
--  (10:00 to 18:00) stalls line the alley of the Marché Biron, each with
--  one old thing for sale.  Space by a stall to ask its price, then
--  haggle: an offer swings up and down, Space to make it.  Too low and
--  the dealer loses patience; meet their price and the thing is yours,
--  and it is kept (in ~/.derive_shelf) for a shelf somewhere.

with GL;
with Math3D;

package Puces is

   function Open (Hour : Float) return Boolean;

   function Near_Stall (X, Z : Float; Reach : Float := 2.6) return Natural;
   --  The stall you stand at (0: none)
   function Near_Market (X, Z : Float; Reach : Float := 60.0) return Boolean;

   function Ware (Stall : Positive) return String;
   function Sold (Stall : Positive) return Boolean;   --  already yours

   --  Haggling
   procedure Start (Stall : Positive);
   function Haggling return Boolean;
   function Asking return Natural;           --  the dealer's price now, euros
   function Offer_Of (Swing : Float) return Natural;
   --  The offer at a swing of 0 .. 1 (a third of the price .. all of it)
   procedure Offer (Swing : Float);
   procedure Leave;
   procedure Message (Text : out String; Last : out Natural);

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Math3D.Vec3; Hour : Float);

   --  The shelf at home, at the end of the room away from the kitchen
   function Bought return Natural;
   function Shelf_List return String;
   procedure Draw_Shelf (Model, Paint : GL.GLint; Origin, Along, Inward : Math3D.Vec3;
                         Floor_Y, S, D : Float);

end Puces;
