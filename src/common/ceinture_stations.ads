--  Dérive: open-world Paris in Ada
--  Copyright (c) 2026 Ulrik Hørlyk Hjort
--  SPDX-License-Identifier: MIT
--
--  The old stations of the Petite Ceinture, where their buildings still
--  stand (positions from OpenStreetMap): the converter lays their platforms
--  beside the tracks, and the game says where you are as you walk by.

package Ceinture_Stations is

   type Text is access constant String;

   type Station is record
      Lat, Lon : Long_Float;    --  the station building
      Name     : Text;
      Story    : Text;
   end record;

   type Station_Array is array (Positive range <>) of Station;

   Stations : constant Station_Array :=
     ((48.89761, 2.34403,
       new String'("Gare du boulevard Ornano"),
       new String'("Closed in 1934; today La REcyclerie, a café with a little farm on the old tracks")),
      (48.89568, 2.32867,
       new String'("Gare de l'avenue de Saint-Ouen"),
       new String'("Closed in 1934; today Le Hasard Ludique, a place for concerts")),
      (48.89545, 2.38138,
       new String'("Gare du Pont de Flandre"),
       new String'("Closed to passengers in 1934")),
      (48.85939, 2.40295,
       new String'("Gare de Charonne"),
       new String'("Closed in 1934; for years La Flèche d'Or, a rock club")),
      (48.82550, 2.37986,
       new String'("Gare d'Orléans-Ceinture"),
       new String'("The station on the boulevard Masséna, closed to passengers in 1934")),
      (48.82464, 2.32556,
       new String'("Gare de Montrouge-Ceinture"),
       new String'("Closed to passengers in 1934")),
      (48.83334, 2.29044,
       new String'("Gare de Vaugirard-Ceinture"),
       new String'("Closed to passengers in 1934")),
      (48.84834, 2.25984,
       new String'("Gare d'Auteuil-Boulogne"),
       new String'("The end of the Auteuil line, whose trains ran until 1985")),
      (48.85807, 2.27209,
       new String'("Gare de Passy-la-Muette"),
       new String'("On the Auteuil line, closed in 1985; today a restaurant")),
      (48.86441, 2.27212,
       new String'("Gare de l'avenue Henri-Martin"),
       new String'("On the Auteuil line; the RER C stops here now")),
      (48.87798, 2.28448,
       new String'("Gare de Neuilly - Porte Maillot"),
       new String'("On the Auteuil line; the RER C stops here now")));

end Ceinture_Stations;
