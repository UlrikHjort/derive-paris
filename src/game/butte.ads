--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The steps below the Sacré-Cœur: people sitting on the slope looking
--  out over Paris (more of them in the evening, most at sunset), a
--  guitarist playing to them with the city behind him, and at the foot of
--  the steps the bracelet sellers, who walk up to you with their coloured
--  threads and, if you stand still, tie one round your wrist.  At sunset,
--  on the parvis, the view is told.

with GL;
with Math3D;

package Butte is

   procedure Update (Dt, Hour, Rain : Float; Cam : Math3D.Vec3; Cam_Yaw : Float;
                     Walking : Boolean; Walk_X, Walk_Z : Float);

   procedure Draw (Model, Paint, Skin, Legs : GL.GLint; Cam : Math3D.Vec3);

   function Asking return Boolean;   --  a bracelet tied on, five euros asked
   procedure Pay;

   procedure Message (Text : out String; Last : out Natural);
   --  What was said since last asked (Last = 0: nothing)

   --  The guitarist, for the sound
   function Busker return Natural;     --  the tune (0: none)
   function Busker_Level return Float;
   function Busker_Pan return Float;

end Butte;
