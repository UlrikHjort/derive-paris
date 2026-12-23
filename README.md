# Dérive

[![build](https://github.com/UlrikHjort/derive-paris/actions/workflows/build.yml/badge.svg)](https://github.com/UlrikHjort/derive-paris/actions/workflows/build.yml)
Version 0.7.0 ([what's in it](CHANGELOG.md))

*La dérive* is the Parisian art of drifting through a city, letting the
streets lead you.  Dérive is an open-world driving (and flying, and
walking) game in Ada and GtkAda.  The 3D city of
Paris (inside the Périphérique, plus the Bois de Boulogne, Vincennes and a
corner of La Défense) is generated from OpenStreetMap data: buildings with their
real outlines, heights and roofs, streets with markings and traffic
lights, the Seine with its quays and bridges, trees, street lamps, traffic
and pedestrians, day and night, and rain.

![The Eiffel Tower seen from the Trocadéro](docs/screenshots/eiffel.jpg)

## Quick start

**The prebuilt download** (Linux, x86_64): from the newest
[release](https://github.com/UlrikHjort/derive-paris/releases) take
`derive-<version>-linux-x86_64.tar.gz`, unpack it and read
`README-FIRST.txt`; in short:

    sudo apt install libgtk-3-0 libepoxy0 libpulse0 zlib1g curl
    ./city small     # the centre of Paris, a few minutes (./city all: all of it)
    ./derive

**From the source**, with the packages listed under [Building](#building):

    git clone https://github.com/UlrikHjort/derive-paris.git
    cd derive-paris
    make              # checks what is needed, builds the converter and the game
    make tiles-small  # builds the centre of Paris, 4 x 4 km (a few minutes), or
    make tiles        # all of Paris (a few hundred MB, much longer)
    make run

![Off from the Rue Bonaparte](docs/gifs/start.gif)

You start in your car on the Rue Bonaparte by Saint-Sulpice.  Arrow keys
or W/A/S/D to drive, **F1** for all the keys, **F2** for the games, **Q**
to get out and walk.  A racing wheel or a game controller works too, just
plug it in (see [Controls](#controls)).  Running `make tiles` later builds
all of Paris, keeping what the small build downloaded.

## In motion

| | |
|---|---|
| ![Up the Champs-Élysées](docs/gifs/champs.gif) | ![Flying past the Eiffel Tower](docs/gifs/fly.gif) |
| Up the Champs-Élysées towards the Arc de Triomphe | Flying past the Eiffel Tower |
| ![The Eiffel Tower sparkling](docs/gifs/sparkle.gif) | ![A burnout](docs/gifs/burnout.gif) |
| The Eiffel Tower sparkling, from the Trocadéro | Drop the clutch |
| ![The market in the Rue d'Aligre](docs/gifs/market.gif) | ![On a Vélib'](docs/gifs/velib.gif) |
| Market morning in the Rue d'Aligre | On a Vélib' |
| ![The night bus](docs/gifs/bus.gif) | ![The morning round](docs/gifs/round.gif) |
| The night bus, from the Gare de Lyon | The morning round, on the baker's scooter |

(Made from the game with `scripts/make_gifs.sh`.)

## Screenshots

| | |
|---|---|
| ![Driving with the GPS](docs/screenshots/gps.jpg) | ![The Champs-Élysées and the Arc de Triomphe](docs/screenshots/champs-elysees.jpg) |
| Driving with the GPS: turn-by-turn directions, compass and minimap | The Champs-Élysées and the Arc de Triomphe |
| ![The Seine and Notre-Dame at sunset](docs/screenshots/seine.jpg) | ![The Île de la Cité from above](docs/screenshots/ile-de-la-cite.jpg) |
| The Seine and Notre-Dame at sunset | The Île de la Cité and Sainte-Chapelle from above |
| ![A rainy night near Saint-Sulpice](docs/screenshots/night-rain.jpg) | ![Flying towards the Eiffel Tower](docs/screenshots/flying.jpg) |
| A rainy night near Saint-Sulpice | Flying towards the Eiffel Tower |
| ![The rooftops of Paris](docs/screenshots/rooftops.jpg) | ![A burnout](docs/screenshots/burnout.jpg) |
| The rooftops, towards Montmartre | Drop the clutch: smoke and skid marks |
| ![The Eiffel Tower sparkling](docs/screenshots/eiffel-sparkle.jpg) | ![The beacon sweeping over Paris](docs/screenshots/eiffel-night.jpg) |
| On the hour after dark the Eiffel Tower sparkles for five minutes | The beacon on top sweeps its beams over Paris until 23:45 |
| ![The green chairs round the Grand Bassin](docs/screenshots/luxembourg.jpg) | |
| The green chairs and toy boats at the Grand Bassin of the Jardin du Luxembourg | |

## Written entirely by prompting

This project started as a test of what Claude Code can do.  Every line of
code, shader, script and documentation here was written by Claude (the
Claude Opus 5.5 model, `claude-opus-5-5`, in Claude Code) from the author's
prompts; the author has not written or edited a single line of code by
hand.  The idea is to see how far one can get by describing, looking and
giving feedback only: "drive me around Saint-Sulpice", "the traffic lights
stand in the middle of the road", "the bells should be a little deeper",
"the background sounds like ocean waves".

The work happened in conversation: Claude wrote and built the code, checked
the result with screenshots and recordings it made itself, and the author
played the game and said what to change next.

Claude had access to all the authors existing Ada projects for inspiration how to 
structure the project, build setup, libraries to use, documentation layout, et cetera.

## Building

Dérive runs on Linux.  It needs:

- **GNAT** (the Ada compiler, version 10 or newer) and **gprbuild**
- **GtkAda** (the Ada binding to GTK 3) and **GTK 3**
- **libepoxy** (OpenGL), **zlib**, **PulseAudio**'s libpulse-simple
- **curl**, to download the map data and the ground heights
- a graphics card with **OpenGL 3.3**
- **ffmpeg** (optional), to record videos with F9

Every `make` target (`make`, `make game`, `make run`, `make tiles`...)
first checks that all of these are there.  If something is missing
it says what, gives the command to install it, and offers to run it.
`make check` does only the check.  The packages:

| | |
|---|---|
| Debian, Ubuntu, Mint | `sudo apt install gnat gprbuild libgtkada-dev libgtk-3-dev libepoxy-dev zlib1g-dev libpulse-dev pkg-config curl ffmpeg` (the GtkAda package is called `libgtkada20-dev` or similar on some releases) |
| Fedora | `sudo dnf install gcc-gnat gprbuild gtkada-devel gtk3-devel libepoxy-devel zlib-devel pulseaudio-libs-devel pkgconf curl ffmpeg-free` |
| Arch | `sudo pacman -S gcc-ada gprbuild gtk3 libepoxy zlib libpulse pkgconf curl ffmpeg`, and `gtkada` from the AUR |
| openSUSE | `sudo zypper install gcc-ada gprbuild gtkada-devel gtk3-devel libepoxy-devel zlib-devel libpulse-devel pkg-config curl ffmpeg` |

Then:

    make            # check, build the converter (bin/osm2tiles) and the game (bin/derive)
    make tiles      # download the map data and the ground heights, build tiles/
    make run        # play
    make test       # a quick test of the converter, no download needed

Building the city the first time downloads a few hundred MB and takes a
while; the tiles take about 800 MB.

The OSM data (`data/osm/`), the ground heights (`data/elevation/`) and
the generated tiles are not in the repository; `make tiles` recreates
them.  The map area (in
`scripts/city.sh`) is split into 2 x 2 km chunks which are downloaded one after the
other from the Overpass API (`scripts/build_city.sh`, query in
`data/query.overpassql`) and converted in parallel.  An interrupted
download simply continues where it stopped when run again; `make download`
fetches everything fresh.  Change the areas in `scripts/city.sh` to build a
smaller or larger one.

### When something goes wrong

- **`make` stops and lists missing packages**: install them with the
  command it shows (or say yes when it offers to run it).  On some
  releases the GtkAda package has a version in its name
  (`libgtkada20-dev`, `libgtkada19-dev`...).
- **The game starts but there is no city**: the tiles have not been built
  yet; run `make tiles-small` or `make tiles` (the game says so too).
- **`make tiles` reports failed chunks**: the Overpass API is busy or limits
  how much one may download.  Run it again later; it only fetches what is
  still missing.
- **The ground is flat**: the heights from IGN could not be downloaded;
  remove `data/elevation/` and run `make tiles` again.
- **A black window, or "Initialisation failed" about shaders**: the
  graphics card or its driver does not offer OpenGL 3.3; on a laptop with
  two GPUs try `DRI_PRIME=1 make run`.
- **No sound**: the game plays through PulseAudio (PipeWire's PulseAudio
  layer works too); without it the game is simply silent.  **M** switches
  the sound on and off.

## Controls

You can play with:

- **Keyboard and mouse**: everything, see the table below (F1 in the game
  shows it too).
- **A racing wheel**: the Logitech G29, with its pedals and the Driving
  Force H-shifter, and force feedback ([Racing wheel](#racing-wheel)).
- **A game controller**: Xbox and PlayStation pads, the Steam Controller,
  and other pads Linux sees as a gamepad ([Game controller](#game-controller)).

Plug a wheel or a pad in before or while the game runs; it is found by
itself.  They can all stay plugged in together: whichever you touched last
drives.  Linux only: they are read straight from `/dev/input`.

| Key | |
|---|---|
| arrows / WASD | drive |
| space | handbrake |
| B | horn |
| Q | get out and walk (mouse to look all round, W/A/S/D to walk, Shift to run); Q again to drive on (from anywhere: you are taken back to the car) |
| E | gearbox: manual (with the wheel's shifter and clutch) or automatic |
| I | instruments: the gear (H-pattern or R N D), rev counter, speed and pedals |
| L | save the place where you are |
| O | saved places: navigate there with the GPS, or go there |
| C | chase or drone camera |
| mouse wheel, + / - | zoom |
| F | take off in a plane / land and drive again |
| Tab | in the plane: autopilot to the GPS's destination, then circling over it (any flight key takes over) |
| Shift+Tab | in the plane: circle round the spot you are over now |
| W / S, arrows (in the air) | throttle, pitch (up = nose down) and bank |
| T | one hour later |
| P | weather: rain, thunderstorm, snow, dry again |
| N | street names |
| G | compass, position (lat/lon, heading, altitude) and minimap |
| Shift+M | a big map of Paris, north up, with you, the Seine, the famous places, your saved places and the GPS's route (+/- zoom, Esc closes) |
| Shift + 1 .. 0 | GPS: navigate to that place (route through the real streets, turn-by-turn with street names) |
| Y / Shift+Y | one day later / earlier (hold it to run through the calendar) |
| F3 | find an address: type a street and a number (in any order, accents and capitals don't matter), Enter sets the GPS |
| F4 | your postcards: the album of the famous places you have found (Left/Right to turn the pages) |
| F5 | settings: volume, traffic, graphics, your car... (Left/Right to change them) |
| U | Paris in 1973, or today again |
| X | stop navigating |
| J | clear the traffic around you (new cars arrive gradually) |
| M | sound on/off |
| 1 .. 9, 0 | jump to Saint-Sulpice, Notre-Dame, Louvre, Tour Eiffel, Arc de Triomphe, Sacré-Cœur, Panthéon, Concorde, Opéra, Bastille |
| H | home (asks first): Rue Bonaparte by the Place Saint-Sulpice, where the game starts |
| Shift + H | make where the car is your home (saved in `~/.deriverc` as `home`) |
| R | the car back on the nearest street, stopped (stuck against a wall, on a pavement...); in the air, the plane level again |
| F2 | games: street races and the track editor |
| F9 | record a video with sound; F9 again stops (saved in `~/Videos/Derive`) |
| F12 | take a photo (saved in `~/Pictures/Derive`) |
| F1 | show these keys in the game |

### Racing wheel

You can leave the wheel plugged in and drive on the keys: whichever you
touched last drives. On the keys the gearbox is automatic.

A Logitech G29 (with its pedals and the Driving Force H-shifter) is found
by itself when it is plugged in, also while the game runs.  It is read
straight from the Linux event device, no extra libraries.  You drive with
a manual six-speed gearbox: the gear only goes in with the clutch down
(otherwise it grinds), first gear creeps at idle, and the engine does not
stall; E switches to an automatic gearbox.  Drop the clutch at high revs
(or, in the automatic, hold the brake and floor the throttle, then let go
of the brake) and the rear wheels spin, smoke and leave black marks; so do
locked brakes and fast corners, and the tyres squeal.  Force feedback pulls the wheel back to the centre more the faster
you go and kicks over kerbs and in crashes.

| Wheel | |
|---|---|
| X | handbrake |
| square | camera |
| triangle | compass and minimap |
| circle | street names |
| R2 / L2 | one hour later / weather |
| share | clear the traffic |
| options | sound on/off |
| PS | home |
| enter (in the red dial) | horn |
| L3 | stop navigating |
| d-pad right / left | save this place / saved places |
| + / - and turning the red dial | zoom |

The plane is flown with the keyboard (or a game controller).

### Game controller

A game controller is found by itself when it is plugged in, also while the
game runs: an Xbox or PlayStation pad, or the Steam Controller (with Steam
running, through Steam Input, or with the kernel's own driver).  It is read
straight from the Linux event device, like the wheel; you may need to be in
the `input` group, or have Steam's udev rules installed, to read it.  Touch a
stick or a trigger and the pad drives; touch a key and the keyboard does.

| Controller | Driving | On foot | Flying |
|---|---|---|---|
| left stick | steer | walk | pitch and roll |
| right stick | | look round | |
| right / left trigger | throttle / brake (and reverse) | | throttle up / down |
| A | horn | | |
| B | handbrake | | |
| Y | out of the car / back in | back to the car | |
| X | camera | camera | camera |
| RB | take off | | land |
| LB | the big map | the big map | the big map |
| d-pad up / down | zoom | zoom | zoom |
| d-pad right / left | save this place / saved places | | |
| back / view | compass and minimap | | |
| start / menu | the games menu | | |
| guide / Steam | home | | |
| R3 / L3 | street names / stop navigating | | |

In the menus and lists the d-pad chooses, A takes and B goes back.

### Saved places

L saves the place where you are (named after the street) and O lists the
saved places: Enter sets the GPS to it, Space takes you there, Delete
forgets it.  They are kept in `~/.derive_places`, one per line as
`latitude longitude name`, so the names can be changed there.  Saved
places show as green diamonds on the minimap.

### The street

Besides the traffic and the people walking (some with a dog, a baguette
or a bag), the streets have the Vélib' stations where OpenStreetMap has
them (`data/velib.txt`, `scripts/download_velib.sh`), pigeons pecking
before the benches that fly off when you come close, delivery vans
unloading, and in the mornings the green street sweepers with their
brooms.  The morning after the 14th of July, the Fête de la Musique and
New Year's Eve, the pavements are strewn with flyers, cups and cans, and
the sweepers are out in force; by noon it is clean again.

### Paris in 1973

U takes you back to 1973 (or `era = 1973` in `~/.deriverc`): the traffic
is 2CVs, DSs and Renault 4s in the colours of the time, mopeds and a few
motorbikes, and you drive a DS; the people dress in browns, oranges and
mustards; the picture has the warmth of a Kodachrome slide.  There is no
Pyramid at the Louvre, no Centre Pompidou (the Plateau Beaubourg is an
open square), no Opéra Bastille and no Vélib', and at Les Halles, where
the old pavilions have just been pulled down, the great hole lies behind
its hoardings, with two tower cranes over it.  U again brings you back.

### The metro

On foot, walk down the stairs of any metro entrance: you come to a
platform under a vault of white tiles, the station's name on the wall.
Choose where to go with the arrow keys (20 stations across Paris, with
their lines, in `data/metro_stations.txt`) and Enter: you ride in the car
while the tunnel lights rush by, and come up the stairs of the entrance
nearest that station.  Q takes you back up where you came down.

Where the metro comes up into the open it runs on its viaducts, as it does
in Paris: line 2 over the Boulevards de la Chapelle and de la Villette, from
Barbès to Jaurès; line 6 from Pasteur along the Boulevards de Grenelle,
Garibaldi and Vincent-Auriol, over the Seine on the upper deck of the Pont de
Bir-Hakeim and again by Bercy; line 5 out through the Gare d'Austerlitz
and over the river.  The viaducts stand on stone columns between the
traffic, with riveted iron girders; the stations up there have their
platforms and canopies, and the lines go down into their tunnels at the
ends, under a stone mouth.  Metro trains (five cars, white and green) run on
them, each on its right-hand track, and stop at every station.  They come
from OpenStreetMap too (`data/osm/metro.osm`, downloaded once by
`make tiles`); run `make tiles` to see them.

### The railways

The tracks are on the map too: the fans of rails running into the big stations
and out across the city, the tram lines in their boulevards, and the platforms.
They come from OpenStreetMap, like everything else (`data/osm/rail.osm`,
downloaded once by `make tiles`).  If your tiles are older than this, run
`make tiles` to see them.  Out of the Gare du Nord and the Gare de l'Est the
lines run down in cuttings, under the streets' bridges; out of the Gare de Lyon
the line first runs up on an embankment, over the Boulevard de Bercy and the
Rue Proudhon, then down in a cutting.  Out of Saint-Lazare the tracks run in
their deep trench under the Place de l'Europe and the Boulevard des Batignolles,
out to the Pont Cardinet; out of Austerlitz they go under the Paris Rive Gauche
district.  Elsewhere the tracks lie at street level.

### Trains

Two trains run out of each of the Gare du Nord, the Gare de l'Est, the Gare de
Lyon, Saint-Lazare and Austerlitz, each from its own platform: TGVs,
double-deck suburban trains and, from Austerlitz, Intercités.  They run out
along their line to the edge of the city, and some minutes later back in to the
platform, where they wait before setting off again.  The two of a station share
its tracks, so one waits while the other is on the line.  A train sounds its
horn as it sets off and as it comes by you.  Their lines are found by
`make tiles` in the tracks (`train_*.txt` in `tiles/`), the way a train can run
through the switches.  On foot you are pushed out of a passing train's way.

### The Petite Ceinture

The old railway round Paris, closed to passengers since 1934, is on the map
too, with its tracks rusty and overgrown, down in its cuttings between stone
walls, and its tunnels walled up.  Walking by a cutting's parapet, press
**Space** to go down the steps to its track bed, and walk along it; **Space**
again takes you back up to the street, and where the line comes up level with
the street you just walk on and off it.  On a Vélib', stop by the parapet
and press **Space** to carry the bike down, and ride along the old tracks; stop
and press **Space** again to carry it back up.  By its old stations, whose
buildings still stand (the Gare du boulevard Ornano, now La REcyclerie; the
Gare de Charonne; the Gare de l'avenue de Saint-Ouen...), the platforms are
still there beside the tracks, and you hear what became of the station.  It comes from OpenStreetMap
(`data/osm/ceinture.osm`, downloaded once by `make tiles`), and its floor from
the elevation data; if your tiles are older than this, run `make tiles` to see
it.

### At a café

On foot by a café terrace, **Space** sits you down at one of its little marble
tables, facing the street as Parisians do.  The waiter comes for your order,
and brings a coffee; while you sit over it the time goes by faster, the light
changes and the street goes by.  **Space**, or a step, gets you up again.

### The steps of the Sacré-Cœur

Below the basilica people sit along the top of the steps looking out
over Paris: a few by day, more in the evening, and most of all as the
sun goes down (on the parvis the sunset is told).  A guitarist in a red
cap plays to them from a few steps down, with the city behind him, his
case open for coins; walk up and you hear him.  At the foot of the
steps the bracelet sellers wait with their coloured threads: one walks
up to you, all friendship, and if you stand still a moment he has knotted
a bracelet round your wrist and wants five euros.  **Space** pays; or
walk on.

### The Jardin des Plantes: the Ménagerie and the Grandes Serres

In the Ménagerie, opened in 1794 and one of the oldest zoos in the
world, wallabies sit about their lawn and now and then hop off
somewhere else; red pandas sleep on their climbing logs (one of them
pads up and down the log by day); and birds wheel under the iron of the
great aviary.  Walk up and you are told what you are looking at.

On the garden's south side, **Space** at the door of the great
glasshouse (10:00 to 17:00) takes you into the tropical rainforest of
the Jardin d'hiver of 1937: a boardwalk under a vault of glass, palms,
banana plants and tree ferns, a pool and its waterfall down the rocks.
Come in from the cold (October to April) and the lens mists over, milky
white, and clears as it warms; the air stays damp.

### The flea market at Saint-Ouen

On Saturdays, Sundays and Mondays from 10:00 to 18:00 the alley of the
Marché Biron, at the Puces de Saint-Ouen, is lined with stalls: old
frames, crates, and on each table one thing for sale (they change from
day to day): a brass Eiffel Tower from 1889, a tin 2CV, an enamel street
sign, a gramophone, a school globe, a soda siphon... On foot, **Space** at
a stall asks the price, and the haggling starts: your offer swings up and
down between a third of what they ask and all of it, and **Space** makes
it.  Too low and the dealer comes down a little, but loses patience; far
too low and they wave you away.  What you buy is kept (in
`~/.derive_shelf`), and has its place somewhere in Paris.

### Foucault's pendulum in the Panthéon

On foot under the Panthéon's portico, **Space** takes you in (from 10:00
to 18:00): the great cross of the nave in pale stone, its colonnades,
the Convention nationale in the apse, and under the dome Foucault's
pendulum, a brass bob on a long wire swinging as Léon Foucault first hung
it here in 1851 to show the Earth turning.  Its swing goes round 11.3° an
hour (15° times the sine of the latitude of Paris; with the game's clock,
that is a few degrees a minute), and one by one it knocks over the little
red pins set in a ring round it; the line at the bottom keeps count.
Look about for what things are; walk back out of the doors at the west
end.

### The Périphérique at rush hour

On weekday mornings and evenings, when the city's traffic is at its
heaviest, the Boulevard Périphérique fills up: the cars crawl bumper to
bumper on all four lanes, in waves of stop and go that run back along the
ring, while the motorbikes and scooters ride on the line between the two
left lanes, threading past at 40 km/h, as Parisians do.  Drive onto it
then and you are told what you are in for.

### Pétanque on the Place Dauphine, and in the Arènes de Lutèce

On the gravel of the Place Dauphine, under its chestnut trees, three old
men in caps play pétanque in the afternoon until dusk (not in the rain):
Marcel and Jojo against Lucien.  Walk up to their circle and **Space** asks to
join; Lucien takes you on his side, two boules each, first to 13.  You
watch from the side while the others throw; on your turn you step into
the circle: aim by looking, and hold **Space** for the swing (the bar fills
and empties again, 3 to 12 m) and let go.  The boules lob, land and roll
on, knock each other about, and now and then an old man shoots at a
boule lying too close to the cochonnet; past the end or the sides of the
piste a boule is out of play.  At the end of each mène the side with the
nearest boule scores a point for each of its boules nearer than the other
side's best.  Walk off to leave the game.

There is a second game on the sand of the Arènes de Lutèce, the Roman
arena behind the Rue Monge: Dédé and Momo against Paulo, who takes you
on.  Your record against each pair is kept between visits (in
`~/.derive_petanque`) and told when you join; the losers buy the round
at the café, as is only right.

### Up in the balloon

Over the Parc André-Citroën the tethered balloon goes up on its cable to
150 m, hangs there for the view across Paris, and comes down again.  On
foot, stand at its mark on the lawn while it is down, and go up with
it; you step out when it lands.

### Up to Montmartre

The Funiculaire de Montmartre runs up the hill from the Place
Suzanne-Valadon to the Sacré-Cœur: two green cabins, one going up as the
other comes down.  On foot, stand at the bottom (or the top) of its
track when a cabin is waiting there, and ride; you step out at the
other end.  Up there, the painters sit at their easels round the Place
du Tertre by day (not in the rain), and the vines of the Clos Montmartre
grow in rows down their slope.

### On a Vélib'

On foot by a Vélib' station, **Q** takes one of the mint-green bikes: ride
it through the town at up to 23 km/h, slipping through where a car would
not, while your car waits where you left it.  You hear the freewheel
ticking as you coast, and **B** rings the bell.  To get off, ride to another
station and press **Q** there: the bike goes back in its dock and you are
on foot again (Q once more takes you back to the car).

### On the Seine

Bateaux-mouches go up and down the river with tourists on their open
upper decks, their floodlights sweeping the quays after dark, and long
péniches carry sand and gravel, each keeping to its side.  On a misty morning they go slowly,
sounding their horns now and then.  On foot, stand
on the blue mark at the bateaux-mouches' landing by the Pont de l'Alma
(Port de la Conférence) to go aboard: you ride at the front of the deck
down to the Eiffel Tower and back up the river.  Q takes you ashore on
the quay beside the boat.

Beside it a yellow mark: step on it for a little motorboat of your own.
Drive it up and down the Seine (it turns slowly, carries on when you
let go, and keeps between the quay walls), under the bridges and past
the bateaux-mouches and péniches; bring it back to the landing and press
**Q** to tie it up.

### Time trials

F2, **Time trials**: runs through Paris against the clock, in the
traffic: Concorde to the Étoile up the Champs-Élysées, Saint-Sulpice to
Notre-Dame, the Grands Boulevards from République to the Opéra, a night
run along the Seine from the Hôtel de Ville to the Eiffel Tower, and up
to Montmartre, and **rush hour on the Périphérique on the baker's
scooter**, Porte de la Chapelle to Porte de Clichy, weaving between the
lanes of the jam (at the end you see how long a car stuck in it would
have taken).  After a countdown, the GPS takes you from checkpoint to
checkpoint to the finish; your best time for each is kept in
`~/.derive_trials`.  Enter at the end runs it again.  The runs are in
`data/trials.txt`, easy to add to (`vehicle scooter` and `rush` make a
run on the scooter, in the rush-hour jam).

On **F5**, *your car* can also be **scooter**: then you ride the baker's
50 cc everywhere (its crate empty), narrow enough to slip between the
cars where a car would not, and between the lanes of the Périphérique
jam at rush hour.

### The morning round

F2, **The morning round**: before the city wakes, on the baker's scooter
with a crate of warm baguettes standing up behind you.  Choose a bakery
(rue de Seine, rue du Bac, rue Montorgueil, rue des Martyrs, rue
Oberkampf, rue Mouffetard); six cafés, hotels, restaurants and now and
then a school canteen around it wait for their bread at real house
numbers, different every morning, each by its opening time.  Stop at
the door, where they wave under the arrow, to hand it over: on time
they tip, late they grumble, and every knock breaks a baguette in the
crate (three to spare).  The GPS goes to whoever opens first.  The round
starts a little before sunrise and the clock runs slowly, so the dawn
comes up as you ride.  The scooter slips through where a car would not,
but goes no faster than 55 km/h.  The best morning of each bakery is
kept in `~/.derive_rounds`; the bakeries are in `data/bakeries.txt`.

### The night bus

F2, **The night bus**: after midnight, at the wheel of a twelve-metre
bus on a line of real stops: from the Gare de Lyon to the Gare de l'Est,
along the left bank from Châtelet to the Invalides, or down from Pigalle
to Châtelet.  The night owls wait under the lit sign; pull in at the
stop, the doors open, some get off and some get on (a few even buy a
ticket).  Keep to the timetable, on the minute, in real time: never leave
a stop early (the doors stay open until it is time), try not to be late,
and don't drive past anyone waiting.  The bus is long: take the corners
wide.  At the terminus, the run in stars; the best of each line is kept
in `~/.derive_nightbus`, the lines are in `data/night_bus.txt`.

### Stunts in the plane

Fly through the great vault of the Arc de Triomphe, as Charles Godefroy
did in his biplane on the 7th of August 1919 (or, harder, through the
narrow side arches), and down over the Seine, below the quays, under its
bridges.  The game counts the bridges: how many in one flight, and which
ones you have ever flown under; they are kept in `~/.derive_stunts`.
Mind the quay walls in the bends.

While you fly, the altimeter on the left shows your height above what is
below you, the ground or the water, and how fast you climb or sink; its
lower 10 m are stretched.  Over the Seine it marks the band to fly in to
pass under the bridges, 0.5 to 4 m above the water: the pointer is green
inside it, red just above it, where the bridges are.

### Landing at Issy-les-Moulineaux

Just outside the Périphérique in the southwest, the Paris heliport at
Issy-les-Moulineaux is the old *champ de manœuvres* where the early
aviators flew: there, on the 13th of January 1908, Henri Farman flew the
first kilometre round a closed circuit, in a Voisin biplane.  Its pad,
with its white ring and H and an orange windsock, is in the middle of the
grass.  Coming in low you are told so; throttle back, come down slow
(under about 150 km/h), wings level and not diving, and the plane touches
down on its wheels and rolls out on the grass (left and right steer it,
W opens the throttle and the nose lifts you off again).  Too fast, too
steep, or off the end of the grass at speed, and it is a crash.  Once you
have stopped, the field's story is told, and then you are back in the car
beside it.

### Streets closed

Here and there a street is closed for roadworks: barriers, the
*travaux* sign, a trench, a little digger and a workman.  Now and then
there is an accident, with the police waving you round, and on Saturday
afternoons a demonstration marches up a boulevard.  The traffic and the
GPS go round them, and the closed stretches are red on the minimap.  The
markets on the boulevards close their street while they are there.

### Postcards

There are 28 famous places to find, from Notre-Dame and the Eiffel Tower
to the Moulin Rouge and the Palais-Royal (`data/postcards.txt`).  Come
near one with it before you and in sight, by car, on foot or flying low,
and the game takes its picture for your album, with a little of its
story.  F4 opens the album.  The cards and their pictures are kept in
`~/.derive_postcards`; delete the folder to start again.

### Games: street races

F2 opens the games menu: pick a game, then that game's own menu (Backspace
goes back). The first game is **Street racing**. **Race on a track** has
five ready-made tracks (the Champs-Élysées, the quays of the Seine, Saint-
Germain, Montmartre and the Marais) and the ones you made; **Random race
around here** lays out a new loop through the streets near you. The
streets are closed for the race: no traffic, one-way streets go both ways,
every side street is closed off with red and white barriers so there is
only one way to go, chevron boards show the way at the turns, and the
spectators line up at the gates and cheer. Five opponents start with you
on the grid (you start at the back), and after the 3-2-1 countdown it is
two or three laps, depending on the length (or choose with left/right in
the list of tracks). The GPS follows the course and tells you the turns;
if you leave the course a warning says which way it is, and at the top you
see your lap, position and time. Knocks do damage (the bar at the top):
light scrapes are free, but past 30 % the car smokes and loses power and
the steering pulls, past 60 % the engine misfires, and at 100 % you are
wrecked and out of the race. A few clean seconds at speed and the car
slowly mends. Ram an opponent hard enough and it is out too. After the
finish the others come in and park after the line, and the results come up
(Esc closes them); F2 then gives **Race again** or **Back to the city**.
During a race Esc opens the menu, where you can also give up.

**Make a track**: drive where you want the race to go and press Enter at
each checkpoint (Backspace takes the last one back); the race follows the
streets from one checkpoint to the next and from the last back to the
first.  Then F2 and **Save the track**.  Your tracks are kept in
`~/.derive_tracks` (`track <name>`, then one `latitude longitude` per
line), so they can be renamed there.

### Games: taxi

F2, **Taxi**, **Start a shift**.  Your roof sign shows green: you are
free.  Someone waves at the kerb a few hundred metres away, under a yellow
arrow (the GPS takes you there); stop beside them and they get in, the sign turns red, and they
tell you where to go: a station, a museum, a hotel, a café, all over
Paris.  The meter runs as in a real Paris taxi (tarif A on weekdays from
10 to 17, tarif B in the evening, at night and on Sundays), and a bonus
counts down from the moment they get in: the sooner you are there, the
more of it you keep.  Every passenger is different: the businessman wants
speed and stops tipping when you are late, the old lady wants a gentle
ride, the tourists don't mind much, and the night owls from Pigalle like
it fast.  Knocks upset them all.  After the ride: Enter for the next fare,
Esc to end the shift and see what you earned.

A green arrow shows where to stop at the end.

The streets have speed limits at the game's pace: 50 in the small
streets, 60 in the ordinary ones, 80 on the big roads (from the real
limits, which are 20, 30 and 50; `speed_limits = real` in `~/.deriverc`
for those).  A sign by the speedometer shows the limit and flashes when
you are too fast.  Now and then the police
stand by the road with a speed gun: 45 € up to 20 km/h too fast, 135 €
up to 40, 375 € beyond.  How often, and how much, can be changed in
`~/.deriverc` (`taxi_police = 1.0`, `taxi_fines = 1.0`).

On a rainy night (after half past nine), once a night, comes *la
ruée*, the rush: everyone wants a taxi at once.  For seven minutes the
tips are doubled, but a fare who waves for more than 75 seconds takes
another cab.  The shift's account shows what you made in the rush.

Tourists sometimes ask to go past a sight on the way: the Eiffel Tower,
Notre-Dame, the Arc de Triomphe, the Louvre's Pyramid, and others. The
GPS takes you past it first. Drive by slowly, under 30 km/h, so they can
take their photos: that pays 9 € extra, or 5 € if you go too fast. Skip
the sight and they are upset.

Now and then someone gets in and says *Suivez cette voiture !*: a car
pulls away ahead of you and the GPS follows it instead of an address.
Keep it in reach (it does not wait for you) until it stops after a few
minutes and pull up behind it, for a big bonus; lose it for too long and
your passenger gets out with only the meter paid.  (`PARIS_CHASE=1`
makes every passenger one of these.)

On a shift your car is a black Paris taxi with the white sign on its
roof (its lamp green when free, red when taken).  At rush hour (on
weekdays, 8 to 9:30 and 5 to 7:30 in the evening) and in the rain more
people want a taxi, so the next fare is nearer, and in the rain they tip
better.  Your best shift and best ride are kept in `~/.derive_taxi`.

The traffic follows the clock: busier at rush hour, thin in the middle
of the night.

### The radio

**Z** switches on the car radio. After a little tune you hear the news,
when you switch it on and again on every hour, in French with the
English beside it: the time, the weather and how warm it is, mist or a
heat wave, the Seine's level at Austerlitz (and the flood when it comes),
the traffic, streets closed for works or accidents, a demonstration on a
Saturday afternoon, and when the sun rises or sets.

### The calendar and its surprises

The game runs on today's date: the sun rises and sets as it does in Paris
in that season, the moon shows its real phase, the trees change with the
year, and the clock carries on into the next day at midnight.

The weather follows the seasons too:
- **Mist:** on many autumn, winter and spring mornings, mist lies on the
  Seine at dawn. It is thick down on the water and thin on the quays,
  and it lifts as the sun climbs.
- **Spring:** from late March into May, the cherries and horse
  chestnuts flower pink and white, and their petals end up on the paths.
- **Heat:** on hot July and August afternoons, the haze thickens and the
  far end of a long avenue turns into a shimmering mirage of sky.
- **Rain at night:** the wet streets mirror every street lamp as a long
  golden streak running towards you, longer still in the puddles.
- **Snow:** when snow lies on the streets, orange snowploughs with their
  blades and salt hoppers come out on the big roads, their amber beacons
  turning.
- **Flood:** late in winter the Seine floods. It rises over the lower
  quays, the bateaux-mouches stay moored because they can't pass under
  the bridges, and the water climbs the Zouave of the Pont de l'Alma.
  Parisians have always read their floods on that stone soldier.

Paris celebrates its days, and the game knows them: holidays, festivals,
the seasons and the evenings before them all bring something to see and
hear.  Other things happen at random, by day or at night, now and then or
only rarely.  None of them is listed here; drive around, look up at the
sky, listen, and come back on a special day.

And not every place in Paris is only to be looked at from the street.
Some can be visited, if you know where to go and how to get in.  Get out
of the car now and then, and walk.

To play on another day, put it in `~/.deriverc`:

    date = 2026-12-24

or start the game with `PARIS_DATE=2026-12-24 ./bin/derive`.  `date =
today` goes back to the real date.  Together with `start_hour` (and **T**
in the game for one hour later) you can be in Paris on any day at any
time.

## Settings

The most used ones can be changed while you play: **F5**
(volume, traffic, people, graphics level, your car, how fast time
passes, speed limits, the wheel's gearbox, compass and street names);
left and right change them, and they are kept.

`~/.deriverc` holds all the settings as `name = value` lines (`#` starts a
comment); the game writes a commented starter file on its first run.
So far: `traffic`, `pedestrians` (1.0 = normal), `volume` (0 .. 1),
`start_hour`, `time_speed` (game minutes per real second), `compass`,
`street_names` and `instruments` (yes/no), `date` (`today` or e.g.
`2026-12-24`), `christmas` and `halloween` (auto/yes/no), `car`
(`modern`, `2cv`, `ds`, `r4` or `scooter`), and for the wheel `manual_gearbox` (no:
automatic), `clutch` (no: change gear without the clutch) and
`force_feedback` (0 .. 1), `steering` (sensitivity) and `wheel_centre`
(degrees), `home` (`latitude longitude heading`, set with Shift+H in the game), and for the taxi `taxi_police` and `taxi_fines` (1.0 =
normal: how often the police check, how much they fine) and
`speed_limits` (`game` or `real`), `era` (`1973` to start in the past),
and `graphics` (`high`, `medium` or `low`: on a slower graphics card
`low` draws smaller shadows, without multisampling and at three
quarters of the window's resolution).

## How it works

- `src/tools`: `osm2tiles` reads the OSM extract and writes 250 m tiles
  (meshes, collision edges, lamps, road strips) and the road network.
- `src/game`: the GtkAda game; tiles are streamed around the player.
- `shaders`: facades, windows, roofs, water and lighting are drawn
  procedurally in GLSL, there are no textures.

`data/` holds a few hand-made details that `osm2tiles` adds to the
OpenStreetMap data.

Debug options for screenshots: `PARIS_SHOT=file.ppm`, `PARIS_SPAWN`,
`PARIS_CAM`, `PARIS_DRONE`, `PARIS_FLY`, `PARIS_TIME`, `PARIS_RAIN`,
`PARIS_ZOOM`, `PARIS_TILES`, `PARIS_TELEPORT`, `PARIS_WAV`, `PARIS_COMPASS_PNG`, `PARIS_HELP_PNG`, `PARIS_LIST_PNG`, `PARIS_RECORD`, `PARIS_DATE`, `PARIS_FIREWORKS`, `PARIS_STRIKE`, `PARIS_SANTA`, `PARIS_GHOST`, `PARIS_UFO`, `PARIS_PEAL`, `PARIS_FREEZE`, `PARIS_SURPRISE`, `PARIS_WALK`, `PARIS_ORBIT`, `PARIS_SHOT_PNG` (with the overlays), `PARIS_BURNOUT`, `PARIS_NOWHEEL`, `PARIS_NAV`, `PARIS_MAP_PNG`, `PARIS_PROFILE`, `PARIS_SEAT` (by the nearest terrace chair), `PARIS_FINAL` (the plane on a short final into Issy), `PARIS_RUSH` (rush hour on the Périphérique now), `PARIS_FOOT` (on foot at "lat lon heading"), `PARIS_HOLD` ("from to space|w", keys held; `PARIS_FOOT` also moves a Vélib' from `PARIS_VELIB` there) (see `src/game/game.adb`).

## License

The code is released under the MIT License (see `LICENSE`).  The polygon
triangulation in `src/tools/earcut.*` is a port of Mapbox's earcut and
keeps its ISC License (in those files).

The map data is not part of this repository: it is downloaded from
OpenStreetMap when you build the city.  Map data © OpenStreetMap
contributors, available under the Open Database License (ODbL); the game
shows this credit on screen.  The ground heights (the hills of Montmartre,
Belleville and the Montagne Sainte-Geneviève) come from IGN's RGE ALTI,
© IGN, under the Licence Ouverte 2.0, also downloaded when you build.
