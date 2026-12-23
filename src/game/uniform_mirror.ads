--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  A lean version of a shader program (the same source with some of it
--  left out by a #define) needs the same uniforms as the full one.  The
--  game sets them on the full program; a mirror copies their values over
--  to the lean one before it draws.

with GL;

package Uniform_Mirror is

   type Mirror is private;

   procedure Prepare (M : in out Mirror; From, To : GL.GLuint);
   --  Find the uniforms of To, and where they are in From

   procedure Use_Copy (M : Mirror);
   --  Make To the program in use, with From's uniforms as they are now

private

   Max_Entries : constant := 512;

   type Entry_Type is record
      Kind     : GL.GLenum := 0;
      From, To : GL.GLint := 0;
   end record;

   type Entry_Array is array (1 .. Max_Entries) of Entry_Type;

   type Mirror is record
      From, To : GL.GLuint := 0;
      Count    : Natural := 0;
      Entries  : Entry_Array;
   end record;

end Uniform_Mirror;
