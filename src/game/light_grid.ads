--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The street lamps sorted for the world shader, so that a pixel looks
--  only at the few lamps that matter to it instead of all of them.  One
--  small texture (uLightGrid) holds lists of lamps, by their place in
--  uLights (up to 64 to a list, four to a texel):
--   - rows 0 .. 15: a grid on the ground (uGrid says where), each cell
--     with the lamps that light it;
--   - rows 16 .. 31: the directions round the camera, 256 of them, each
--     with the lamps that lie that way (their streaks on wet streets
--     run towards you, so only those can show there).

with GL;
with World;

package Light_Grid is

   Cells : constant := 16;    --  across and down
   Slots : constant := World.Max_Lights;   --  a list can hold them all, the nearest first
   Dry_Reach : constant := 30.0;  --  metres a lamp lights
   Wet_Reach : constant := 80.0;  --  and shines on wet stone (as the shader has them)
   Bins  : constant := 256;   --  directions round the camera

   procedure Update (Lights : World.Light_Data; Count : Natural;
                     Cam_X, Cam_Z : Float; Wet : Boolean;
                     Grid_Loc : GL.GLint; Unit : Natural);
   --  Sort the lamps, upload the lists to the texture on that unit and set
   --  uGrid; the active texture unit is left at 0
end Light_Grid;
