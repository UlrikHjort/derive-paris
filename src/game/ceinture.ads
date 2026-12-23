--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The Petite Ceinture, the old railway round Paris: the floor of its
--  track bed, to walk along it down in its cuttings (ceinture_*.txt, made
--  by osm2tiles: "x y z flag" every 4 m, flag 1 in a tunnel, 2 on a
--  bridge).  Its tunnels are walled up.

package Ceinture is

   procedure Load (Dir : String);

   function Loaded return Boolean;

   procedure Nearest (X, Z : Float; Reach : Float;
                      Found  : out Boolean;
                      Bed    : out Float;     --  the height of its floor there
                      Across : out Float;     --  how far from the track
                      Tunnel : out Boolean;   --  in a tunnel there
                      DX, DZ : out Float;
                      PX, PZ : out Float);    --  along it (a unit)
   --  The nearest point of the line within Reach of (X, Z): (PX, PZ)

end Ceinture;
