# Changes

## 0.8.1 (December 2026)

- **Faster at night:** each spot on the screen now looks only at the
  street lamps that reach it, not at all the lamps around. Busy streets
  at night run up to about twice as fast.
- **Fixes:** no more black marks round some windows, and lamps behind
  you no longer leave reflections on wet streets in front of you.

## 0.8.0 (December 2026)

- **Railways:** the tracks, tram rails and platforms from OpenStreetMap.
  The lines out of the Gare du Nord, the Gare de l'Est and the Gare de
  Lyon run in their cuttings and up on their embankments, with bridges
  over them and over the canals.
- **Trains:** two out of each of those stations, TGVs and a double-deck
  suburban train, out to the edge of the city and back. They have lights
  at the ends, lit windows after dark, and a horn.
- **Game controllers:** Xbox and PlayStation pads and the Steam
  Controller, besides the G29 wheel. The keyboard still works with one
  plugged in.
- **A big map of Paris** on Shift+M.
- **The plane's autopilot:** Tab flies to the GPS's destination and
  circles there; Shift+Tab circles round the spot below.
- **The green chairs** of the Luxembourg and the Tuileries.
- **Crashes:** cars glance off walls and street furniture instead of
  sticking to them, a crashed plane falls, and two-wheelers lean more
  calmly.
- **A softer plane:** a low hum and the air going by.
- **Fixes:** ground on hills no longer shows through the ground in front
  of it, the road seen from straight above no longer lets the pavement
  through, no posters on fountains and monuments, and Q leaves the
  apartment too.
- **A few more surprises in season.**

## 0.7.0 (October 2026)

- **Rain at night:** wet streets mirror every lamp as a long golden
  streak.
- **Montmartre:** painters at their easels on the Place du Tertre, and
  the vines of the Clos Montmartre.
- **The balloon** over the Parc André-Citroën, to ride up to 150 m.
- **Settings on F5**, out of the games menu.
- **Stadiums** in bare concrete, no longer blocks of flats.
- **Roads under construction** are drawn as what they will become; the
  Place Denfert-Rochereau has its avenues back.
- **Confirm boxes:** Esc asks before quitting, Shift+H before making a
  place your home.
- **A quiet terminal** (`PARIS_VERBOSE=1` for the details), and a few
  surprises in season.

## 0.6.0 (October 2026)

- **A prebuilt download for Linux** on the release page: unpack it, then
  `./city small` and `./derive`. No Ada compiler needed.
- **Faster:** the panels are drawn in OpenGL, about half as fast again
  as before. A graphics level (`graphics = low/medium/high`) helps
  slower cards.
- **Settings in the game:** F2, then Settings.
- **The Funiculaire de Montmartre**, to ride.
- **Stone rims** round the basins and fountain pools, such as the Grand
  Bassin of the Luxembourg.
- **The lower quays close to cars in summer.**
- **Esc asks before quitting.**
- **A quiet terminal:** the details only with `PARIS_VERBOSE=1`.
- **CONTRIBUTING.md** and issue templates.

## 0.5.0 (October 2026): the first public version

The city:
- **Paris from OpenStreetMap:** inside the Périphérique, with the Bois de
  Boulogne, Vincennes and a corner of La Défense. Buildings have their
  real outlines, heights and roofs. The streets have markings and traffic
  lights, and the Seine has its quays and bridges. There are trees and
  street lamps, and the ground has the real heights from IGN.
- **The landmarks** are built in detail: the Eiffel Tower, the Arc de
  Triomphe, Notre-Dame, the Pont Alexandre III, the Opéra, the Hôtel de
  Ville, the Statues of Liberty, and the Zouave of the Pont de l'Alma.
- **Day and night:** the real sun and moon for the date, rain, storms,
  snow, mist on the Seine, the winter flood, spring blossom, summer heat
  and autumn leaves.
- **Life:** traffic that follows the hours of the day, and pedestrians
  with dogs and baguettes. There are markets, Vélib' stations, café
  terraces, delivery vans, street sweepers, pigeons, roadworks,
  accidents and demonstrations. Bateaux-mouches and péniches run on the
  Seine, and snowploughs come out in the snow.
- **The calendar's days:** the 14th of July with its parade and
  fireworks, Christmas, New Year, and other surprises.

Getting around:
- **Driving** with a manual or automatic gearbox, or a Logitech G29 wheel.
  Real speed limits, a GPS with address search, and a minimap.
- **Flying** a light plane: under the bridges, and through the Arc de
  Triomphe.
- **On foot:** up the Eiffel Tower and the Arc, aboard a bateau-mouche,
  down into the metro, and into a few places worth finding.
- **On a Vélib'**, or in a motorboat of your own on the Seine.
- **Paris in 1973** (U): the cars of the time, and the city before the
  Pyramid, the Centre Pompidou and the Opéra Bastille.

Games (F2):
- **Street racing:** ready-made tracks, random races, or tracks you
  make yourself.
- **Taxi:** fares all over Paris, the meter and tips, police with speed
  guns, "follow that car!", tourists who want a sight on the way, and
  the rush on a rainy night.
- **Time trials** through Paris.
- **The morning round:** bread on a scooter at dawn.
- **The night bus:** a line of real stops after midnight.

And more:
- **Postcards** of the famous places (F4), photos (F12) and videos (F9).
- **A car radio** (Z) with the news on the hour.

To try it: the quick start in the README (`make`, `make tiles-small`,
`make run`).
