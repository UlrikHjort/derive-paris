--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT

with Ada.Strings.Fixed;
with Interfaces.C;
with Shaders;

package body Uniform_Mirror is

   use GL;
   use type Interfaces.C.int;
   use type Interfaces.C.unsigned;

   procedure Prepare (M : in out Mirror; From, To : GLuint) is
      Count : aliased GLint := 0;
   begin
      M.From := From;
      M.To := To;
      M.Count := 0;
      glGetProgramiv (To, GL_ACTIVE_UNIFORMS, Count'Address);
      for I in 0 .. Integer (Count) - 1 loop
         declare
            Name   : aliased Interfaces.C.char_array (0 .. 127);
            Length : aliased GLsizei := 0;
            Size   : aliased GLint := 0;
            Kind   : aliased GLenum := 0;
         begin
            glGetActiveUniform (To, GLuint (I), 128, Length'Address, Size'Address,
                                Kind'Address, Name'Address);
            declare
               Full : constant String :=
                 Interfaces.C.To_Ada (Name (0 .. Interfaces.C.size_t (Length)), False);
               Base : constant String :=   --  (an array is named "uLights[0]")
                 (if Ada.Strings.Fixed.Index (Full, "[") > 0
                  then Full (Full'First .. Ada.Strings.Fixed.Index (Full, "[") - 1)
                  else Full);
            begin
               for E in 0 .. Integer (Size) - 1 loop
                  declare
                     Element : constant String :=
                       (if Size > 1 then Base & "[" & Ada.Strings.Fixed.Trim
                          (Integer'Image (E), Ada.Strings.Left) & "]" else Base);
                     F : constant GLint := Shaders.Location (From, Element);
                     T : constant GLint := Shaders.Location (To, Element);
                  begin
                     if F >= 0 and then T >= 0 and then M.Count < Max_Entries then
                        M.Count := M.Count + 1;
                        M.Entries (M.Count) := (Kind => Kind, From => F, To => T);
                     end if;
                  end;
               end loop;
            end;
         end;
      end loop;
   end Prepare;

   procedure Use_Copy (M : Mirror) is
      F : aliased array (1 .. 16) of GLfloat := (others => 0.0);
      N : aliased array (1 .. 4) of GLint := (others => 0);
   begin
      glUseProgram (M.To);
      for I in 1 .. M.Count loop
         declare
            E : Entry_Type renames M.Entries (I);
         begin
            case E.Kind is
               when GL_FLOAT =>
                  glGetUniformfv (M.From, E.From, F'Address);
                  glUniform1fv (E.To, 1, F'Address);
               when GL_FLOAT_VEC2 =>
                  glGetUniformfv (M.From, E.From, F'Address);
                  glUniform2fv (E.To, 1, F'Address);
               when GL_FLOAT_VEC3 =>
                  glGetUniformfv (M.From, E.From, F'Address);
                  glUniform3fv (E.To, 1, F'Address);
               when GL_FLOAT_VEC4 =>
                  glGetUniformfv (M.From, E.From, F'Address);
                  glUniform4fv (E.To, 1, F'Address);
               when GL_FLOAT_MAT4 =>
                  glGetUniformfv (M.From, E.From, F'Address);
                  glUniformMatrix4fv (E.To, 1, GL_FALSE, F'Address);
               when GL_INT | GL_BOOL | GL_SAMPLER_2D | GL_SAMPLER_2D_SHADOW =>
                  glGetUniformiv (M.From, E.From, N'Address);
                  glUniform1i (E.To, N (1));
               when others =>
                  null;
            end case;
         end;
      end loop;
   end Use_Copy;

end Uniform_Mirror;
