# The sky and the solar system

*Asked for 2026-12-16 (user: "Our game needs a solar system and a sky box. Read this project
lore as a point of reference! ... Maybe we can find out how most games make them."). Research,
a working prototype, and the decisions that are the user's. **In the game since the valley build of
2026-12-22, repainted by Astra (section 3e).** Renders: `F:\Projects\terrain_sample_renders\sky_before` (today's sky at noon, 18:36, 23:00
and 05:24) and `F:\Projects\terrain_sample_renders\sky_v4` (the prototype, seventeen shots
named for what they show; `sky_v1` to `sky_v3` are the tuning passes).*

## 1. How other games build their skies

Read from sources, not memory. Anything marked *not verified* could not be read.

| Game | How its sky is built | Source |
|---|---|---|
| EverQuest (classic) | Five sky variants. Each is two dome meshes: an opaque top layer and a transparent cloud layer under it, each a texture panning along one axis (normal sky 120 s, clouds 20 s a lap). The sun and moon are objects drawn between the two layers, turned by rotation alone, shared by every sky but one. The time-of-day colours are compiled into the executable: a horizon colour and a pole colour, blended, times the texture. The Plane of Sky adds moons and a ringed planet. No star field is described. | https://vegaseq.com/docs/client/guides/sky-system |
| World of Warcraft | A skybox model (an M2 under `Environments/Stars`) plus a procedural sky. Flags on the skybox say whether its animation follows the time of day and whether the stars, sun, moons and clouds are drawn as well. The colours (top sky, horizon, sun, clouds, fog) are curves keyed by time in `LightIntBand` / `LightFloatBand`, chosen per area by `Light.dbc`. How its two moons are drawn: *not verified*. | https://wowdev.wiki/LightSkybox.dbc, https://elijahketchersid.com/forums/thread-27.html |
| Morrowind (OpenMW's documentation) | Layers in order: a background colour; an atmosphere cylinder, blue to near black; a flat, scrolling cloud dome; a star dome that fades in at sunset and stops above the horizon, with constellation textures; a sun billboard with a glare that weakens when it is hidden; the two moons as billboards, their phases texture variants. | https://openmw.readthedocs.io/en/openmw-0.47.0_a/reference/modding/sky-system.html |
| Minecraft | Eight moon phases from one strip texture, `phase = day mod 8`; the moon always opposite the sun; the stars turn with the sky. | https://minecraft.wiki/w/Moon |
| BeamNG | Stars from a baked catalogue; the moon's phase lit in the shader from the direction to the sun; sun, moon and stars placed from clock, latitude and date. | https://docs.beamng.com/modding/lighting/sky/ |
| Sea of Thieves | Sixteen lore constellations, used to navigate. Rendering *not verified*. | https://seaofthieves.wiki.gg/wiki/Astronomy |
| Physically based (Preetham, Hosek-Wilkie, Bruneton, Hillaire / Unreal) | Analytic or lookup-table atmospheres. Realistic, and they fight a stylised look. Godot's `PhysicalSkyMaterial`, the one we use today, is Preetham. | https://diglib.eg.org/handle/10.1111/cgf14050 |

*Not verified, nothing readable found:* Monsters and Memories, Star Wars Galaxies, Guild Wars 2,
RuneScape. Whether EverQuest's client ever drew Luclin in ordinary zones is not verified either.

**What the classic games share:** a colour gradient keyed to the time of day (EQ's compiled
gradients, WoW's light tables), one or two panning cloud layers, and the sun and moon as simple
discs or billboards turned by the clock. Cheap, art-directed, and the look this project is after.
The modern version of the same thing is one sky shader: the gradient, the discs and the clouds
drawn per pixel, with no meshes. That is what the prototype is.

**Godot's one trap** (https://docs.godotengine.org/en/4.4/tutorials/shaders/shader_reference/sky_shader.html):
whenever a sky shader's parameters change, Godot re-makes the ambient light it takes from the sky
(the radiance cubemap); a shader that reads `TIME` does it every frame. The prototype never reads
`TIME`, pushes its parameters ten times a second, and draws the stars, moon, planet, clouds and
sun disc only where they are seen (outside `AT_CUBEMAP_PASS`), so they never colour the ground's
ambient light.

## 2. What the game has today

- `PhysicalSkyMaterial` (Preetham) with its colours blended by an hour-keyed night factor. No
  stars, no clouds, no moon in the sky: the "moon" is a second light directly opposite the sun,
  always full, never seen.
- The sun turns on a single axis and passes straight overhead at noon every day of the year
  (a zone on the equator at an equinox, forever): noon shadows fall straight down.
- **A likely cause of "the sun seems to shine through the world"** (the Fable task under World
  systems): the sun's light fades by the HOUR (`night_factor`, fully on until 19:00 and from
  05:00), not by whether it is above the horizon. The sun sets at 18:00, so from 18:00 to about
  20:00, and from about 04:00 to 06:00, the sun is under the ground and still at full strength,
  lighting the hills and walls from below. The prototype fades the sun by its own height (gone
  2 degrees under the horizon). Not confirmed against the user's own report; the report did not
  say when it was seen.

## 3. The prototype (`feat/sky`, client only)

Three files, plus the scene's sky resource:

- `assets/materials/sky.gdshader`: the sky itself.
- `data/sky_catalogue.gd`: the named stars and the sky's numbers (latitude, tilt, moon month,
  the planet's period).
- `autoloads/time_of_day.gd`: places the bodies from the clock and hands the shader its colours.
  Its public face is unchanged (`time_of_day`, `night_factor`, the server sync, `hour_changed`).
- `tools/shoot_zone.gd` gains `day=`, `wrong=`, `fov=` and `look=moon|sun|wanderer`;
  `tools/bench_sky.gd` measures a frame.

What is in the sky:

1. **The gradient.** Horizon and zenith colours, a ground colour below the horizon, and a glow
   round the sun that spreads along the horizon when the sun is low. The colours come from a
   table keyed to the sun's height in degrees (six rows, from -18, full night, to +45), WoW's
   idea with EQ's two colours. Keyed to the sun's height rather than the hour, so a long summer
   evening has a long sunset.
2. **The sun.** A disc; it sets behind cloud. Its light fades by its height (section 2).
3. **One moon.** A disc about nine times the real moon's size (stylised, EQ-sized), with seas on
   its face. **Its phase is not stored anywhere**: the shader lights the moon as a sphere from
   the sun's direction, so the phase is wherever the moon stands against the sun (BeamNG's
   method). It goes round in 29.53 days, Earth's own month (first built at exactly 30 days, full
   on every 15th; changed for the eclipses, section 3b), so its phases walk slowly through the
   calendar. Its path is tilted 12 degrees from the sun's, and the two cross at points (nodes)
   that turn once in 540 days. Its light on the ground follows how much of it is lit, how high
   it stands, and the world's shadow.
4. **Stars.** Three layers from a hash (2026-12-17, after the user showed Monsters & Memories'
   night sky): a sparse bright layer, a middle one, and a dense field of faint stars that crowds
   toward the galaxy's band; most white to pale yellow, some blue, some orange, a few red. No
   star is drawn under a pixel, so the field does not shimmer as the view turns. **The galaxy's
   band:** a ridge of light along a great circle, clumped into star clouds and fine wisps,
   wider, brighter and gold toward its core on one side of the sky, pale and cool on the far
   side; wandering lanes of dust that hide the stars behind them, and a dark rift down the
   middle near the core. All of it is noise in the shader, no texture. And **29 named stars from an authored list**, so a constellation is
   the same shape for every player and can be pointed at. The whole sky turns about a pole star
   that stands 40 degrees up over the north horizon, once a day, and slips a little each day
   against the sun, so the evening constellations change with the seasons.
5. **A wandering planet.** A steady, warm point on the sun's path, one lap of the sky in seven
   years (section 4).
6. **Clouds.** One layer on a flat ceiling, two bands of shade for the flat painted look of the
   scenery, drifting on the clock so everyone's drift the same way. `TimeOfDay.cloud_cover` (0 to
   1) is the hook the weather design (`docs/design/weather.md`) needs.
7. **"The sky is wrong".** `TimeOfDay.wrongness` (0 to 1) moves the stars to where the
   Architects' charts put them (section 4).

**The sun's path** now has a latitude (40 degrees) and seasons: at the equinox it rises due east
at 06:00, stands 50 degrees up in the south at noon and sets due west at 18:00; at midsummer
(Highsun 15) it stands 73 degrees up and the day is longer; at midwinter (Ironmonth 15, Solrath's
Vigil, "the longest night") 27 degrees and the day short. Noon shadows now fall north.

**The day number** comes with no wire change. The server sends only the hour, but its hour is the
wall clock (`world/clock.rs`: `unix_secs mod 1200`), so the client takes the whole day number that
puts its own wall clock nearest the server's hour. Two players' moons agree whenever their PC
clocks are within ten real minutes of the server's. Day 0 of the calendar is the Unix epoch's
first game day; nothing else reads it yet.

## 3b. Eclipses (added 2026-12-17)

Nothing is scripted: an eclipse happens wherever the orbits put the moon in front of the sun or
into the world's shadow. `scripts/sky_ephemeris.gd` works out where everything stands at any
moment (the clock paints from it), and searches it for eclipses.

- **A sun eclipse.** The moon covers part of the sun's disc. The light on the ground falls with
  the uncovered share, so a real eclipse's look holds: little changes until the last sliver. Past
  82% covered the sky darkens fast; at totality (the moon is drawn larger than the sun, so it can
  cover it whole) it is deep blue with a ring of sunset colour on every horizon, the brightest
  stars and the planet come out, the clouds go dark, and the sun's corona shows: pale streamers,
  uneven round the rim, with a thin pink fringe. A "diamond ring" (the last bead of sun at the
  moon's edge) falls out of the geometry. A dark new moon by day no longer shows as a black disc
  beside the sun: the sky in front of it hides it, as ours does, except where it crosses the sun.
- **A blood moon.** The world's shadow at the moon's distance is drawn per pixel: a half shadow
  (6.6 degrees) that dims the moon a little, and a dark shadow (3.4 degrees, larger than the moon,
  so it can swallow it whole) in which the moon turns copper red, brightest near the shadow's
  edge. The edge crosses the face as a curve. Moonlight on the ground dims and reddens with it.
- **How often, from the zone** (the tilt was raised from 5 to 12 degrees so they stay events;
  with our big moon and sun, 5 put an eclipse at most new moons). At one game year to five real
  days: a sun eclipse seen about every four real days, a total one about every two to three
  weeks; a blood moon about every three days, a total one every two to three weeks. A partial
  sun eclipse lasts about 13 real minutes, totality about 2 to 3; a blood moon about 18, its
  totality about 3.
- **Why the month changed.** At exactly 30 days every new moon fell at midnight, so no sun eclipse
  could ever be seen from the zone (a simulation over 30 game years found none), and every blood
  moon fell at midnight. At 29.53 days they walk through the hours.
- **The almanac**, `tools/sky_almanac.gd`: every eclipse to come, in the game's calendar and on
  your own wall clock (the sky runs on the wall clock, so an eclipse has a real date and time
  anyone can log in for), with its depth, length, and the body's height over the zone. Two
  seconds for a month. For 2026-12-17 it listed 39 eclipses in the next 30 real days, 20 of them
  seen from the zone.

Renders and time-lapses: `F:\Projects\terrain_sample_renders\sky_eclipse`.

## 3c. From the lore: Ashmonth, the Alignment, and the twilight band (added 2026-12-18)

A sweep of the docs for anything that touches the sky gave two things worth drawing; the third is
ordinary twilight, done properly.

- **Ashmonth's ash.** The calendar names month 9 "for the ash-fall in agricultural zones". The ash
  builds over the weeks before Ashmonth 15 and clears over the weeks after (a bell curve). By day the sky is a dull ochre and the light dusty;
  the sunset goes deep orange; the moon is orange and dim with a warm halo; about half the faint
  starlight is lost. (`ash_at` in `scripts/sky_ephemeris.gd`, `_ash_row` in `time_of_day.gd`, the
  `ash` uniform.) The month is also the Convergence Tide's.
- **The Architect Alignment.** The calendar has it every seventh Greenrise: "The Architect sites'
  astronomical calibrations all point to the same configuration", and a way into the Vault opens
  for 24 game hours (20 real minutes). The Wanderer's seven-year lap is now timed to it. At
  midnight on Greenrise 15 the planet stands beside a new named star, **the Keystone**, at its
  brightest, with a soft glow and a faint pale ring round the pair, 40 degrees up and next to the
  galaxy's core. It builds and fades over a few game nights. (`alignment_at`, `next_alignment`.)
  **Mine, not the lore's:** the Keystone, the ring, the 15th, and which year it falls in.
- **The twilight band.** Opposite the sun just after sunset and before dawn, a band of pink with
  the world's own shadow, blue-grey, rising under it (the Belt of Venus). In the starting zone the
  mountains hide most of the shadow; it shows in the gaps and would show over open sea.

`tools/sky_almanac.gd` lists the next Alignment with its real date. On the wall clock the next is
Thursday 2027-01-07 at 17:40 local (day 1499474), and then one every 35 real days (seven five-day
years). Ashmonth 15 comes round every five real days, next about 05:40 on 2026-12-21.

**Left for the user, found in the same sweep:**

- `revenant_territory.md`: at night the sky over the Marches "takes on a color that nearby zone
  residents have learned to avoid looking at". The colour is never named. (Built the same day:
  section 3d.)
- `fae_mere.md`'s map: the mere's "reflection shows wrong sky". With `wrongness` built, the water
  could reflect the Architects' stars under an ordinary sky.
- "The sky was wrong" is never described on purpose; precession (section 4) is one answer.
- Two facts that disagree: the Bonecourt map's (`09c_bonecourt.md`) "Stillmonth solstice" against the calendar's
  Ironmonth solstice; and the Alignment (every seven years) against the Calibration State
  (irregular, last about 400 years ago), which read as two different events and may be meant so.

Renders: `F:\Projects\terrain_sample_renders\sky_lore`. The GPU cost was not measured again after
this pass; it adds a few lines per pixel and no new noise.

## 3d. The night sky over the Ashen Marches (added 2026-12-18)

The lore says the sky there "takes on a color that nearby zone residents have learned to avoid
looking at for too long" and never says which. **The colour and the shapes below are proposals.**
The user liked both later designs (2026-12-18: "Both good. lets move forward"), so both are used, by season
(my reading, to overrule): **the marching stars on ordinary nights, the ash eye on the nights when
Ashmonth's ash is thick** (`MARCHES_ASH_EYE_FROM`, half its peak). It changes over at noon, when
neither shows. The battle lines stay as a spare that only the render tools show (`design=0` in
`tools/shoot_zone.gd`; 1 and 2 force the others). All keep the same hours.

### Design 0: the battle lines

- **The colour: old brass gone sour**, a dark yellow-green nothing else in this sky uses (the ash is
  orange, the blood moon red, twilight pink). The whole sky, the haze and the moonlight on the ground
  take a little of it.
- **The three battle lines, drawn across the sky.** They meet over the Convergence Point and run
  out the way the armies stand on the zone's map: the Dominion's from the east, the Coalition's from
  the west, both the same green, standing in ranks of thin light. Through the night they bend and
  push at each other and neither gains.
- **The third army's line gives no light.** It runs to the south, over the Final Encampment, as a
  band where the stars are missing, with a thin violet edge. Nobody knows whose army it was, and
  its line is the one that can only be seen by what it hides.
- **The meeting point** is a small, exactly round hole with a hair of light round it, the one clean
  edge in that sky: what the Commander's orders call "the survey point", older than the war. No cloud
  crosses it.
- **The hours** are the calendar's for the Marches' night patrols: it begins at 19:00, is full by
  20:30, and is gone by 05:00. By day the sky is an ordinary one. It is strongest in Ashmonth, the month of
  the Convergence Tide, and at 80% the rest of the year (`MARCHES_ORDINARY`).

### Design 1: the marching stars

- **The colour: wine dark**, almost black, with a dull red smoke where the armies meet.
- **The ordinary stars are gone.** In their place are ranks of lights, in regiments, each with a
  brighter one before it for its standard. The Dominion's are ember orange and come from the east; the
  Coalition's are cold blue and come from the west. They walk at each other all night and never arrive.
- **Near the meeting point the ranks come apart**: they thin, and single lights flare and go out.
- **The third army is not there at dusk.** Its lights come up in the south between 21:30 and 22:30:
  colourless, in perfect ranks with nobody missing and no standard (the lore: no flags, no
  insignia). They never move. They fade from 04:00.
- **Every night is the same night.** The march starts over each noon, so the same regiments lose the
  same lights at the same hour, as they have for three hundred years. Someone who watches twice
  could notice.

### Design 2: the ash eye

- **The colour: an old bruise**, plum in the folds and a dull yellow on the ridges.
- **Ashmonth's ash, drawn up into a storm** that covers the sky and turns slowly about the meeting
  point on three arms, one for each army. Ordinary stars show in the rifts; the moon shows through it
  and lights the ash round itself.
- **Guns with no sound:** now and then the ash lights from inside for a moment, somewhere else each
  time.
- **The eye is clear, and the sky in it is the wrong one**: the stars stand where the Architects
  charted them (section 4, `wrongness`), clean and blue and older than the war. It ties the survey
  point to the Architects without a word of text.

### All three

How: `marches_sky` (0 to 1) and `marches_focus` on `TimeOfDay`, `marches_now` and `_marches_row`
there; `marches_sky()`, `marching_stars()` and `ash_eye()` in the shader. `marches_sky` is 0 and only the render tools
set it: **the Marches zone is not built**, so no player sees this today, and the pictures show it over the
starting zone (`tools/shoot_zone.gd ... marches=1`). When the zone exists it sets both as it
loads, and `marches_focus` should follow where the player stands, so the hole hangs over the
Convergence Point from anywhere in the zone and is straight overhead at the site.

**Exploit lens:** drawn only. The lore also has the third army appear and the patrols widen at
night; those are the server's, from its own clock, never from this.

Cost, as in section 6 (1600x900, looking up, two runs each on a quiet machine; one outlier of
1.23 ms for the battle lines left out): 0.74 ms a frame with it off, 0.82 for the battle lines, 0.78 for
the marching stars, 0.91 for the ash eye. Off, the shader skips it. Renders and a time-lapse of one
night of each: `F:\Projects\terrain_sample_renders\sky_marches`.

## 3e. Astra's sky (2026-12-22)

The user, 2026-12-22: "The sky will need to be reworked by astra." What moves in it, and why, is
sections 3 to 3d unchanged (the sun, the moon's phases, eclipses, the named stars, the wanderer, the
seasons). How it is painted is Astra's (`Project_Dawn_Source/astra/sky`):

- the colours by the sun's height, in `data/sky_palette.gd` (they replace `SKY_TABLE`), so section
  7's decisions 1 and 10 are answered by the art: a clear deep blue day, lilac and rose at dusk;
- two layers of painted cloud: banks standing round the horizon and broken cloud overhead, each lit
  by the hour (`assets/textures/sky/clouds_banks.png`, `clouds_overhead.png`; their channels are
  data, not colour);
- the moon's face and the galaxy's band as pictures.

`tools/import_sky.py` brings a new version in. Two things were tuned on the way in: the galaxy waits
for full dark and fades toward the horizon (`band_shown`), and its core stays under white; a Troll's
night vision gain went from 4.0 to 2.9, since the painted night is brighter than the old one was.

Cost, on the dev machine with `tools/bench_sky.gd` looking up from the middle of the new valley
(whole frame, 1600x900): 1.01 ms at noon, 1.30 ms at 23:00. Not comparable with section 6's table,
which was measured from the old town square.

**Still the user's to say** (section 7): the calendar's epoch, whether eclipses mean anything, the
Marches' night. The weather waits for its own go (`weather.md`).

## 4. The lore, and what the sky does with it

What the lore already says, and how the prototype answers it. **Every name below is a proposal;
none is canon until the user says so.**

| The lore | Where | The sky's answer |
|---|---|---|
| One moon: "a night with no moon", "full moon nights", the Ashfang arena "open every Heartmonth at full moon" | `blighted_wood.md`, `transformations/lycanthrope.md`, `maps/09b_ashfang_hold.md` | One moon on a 29.53-day month, so every calendar month has a full moon, on a different day each month. (Heartmonth is not in the calendar's twelve months: a drift to fix in one or the other.) |
| A 360-day year of twelve 30-day months; Solrath's Vigil on Ironmonth 15, "the solstice, the longest night"; Highsun "longest days"; Firstthaw "the light comes back" | `world_calendar.md` | The seasons tilt the sun's path to match. (The first build put the full moon on every 15th, so the Vigil always had one; the eclipses needed a month that is not a whole number of days, so a full moon on the Vigil is now a sometimes thing, about every third year: decision 3.) |
| The Architects' notation: "astronomical alignment instructions ... calibrated to star positions that predate current star charts by an estimated three to five thousand years"; a scholar's "star maps that don't match any known constellation" | `six_fingered_builders.md`, `lore/characters.md` | Real skies do this: the pole wobbles round a 26,000-year circle (precession), so a chart four thousand years old shows a different pole star and constellations in different places. The Watchlight is today's pole star; in the Architects' sky it was not. |
| "The sky was wrong": an astronomical anomaly visible to anyone, eighteen months long, during the Calibration State; matching entries in Dominion War records and the Kethara Hold Observatory's Year 407 CR log | `aelindra_sealed_archive.md`, `architects_master.md` | `wrongness`: during a Calibration State the stars stand where the Architects charted them. The pole star is wrong, the constellations shifted, the band of stars somewhere else; the sun and moon as usual. Anyone who knows the sky sees it at once; anyone who does not, does not. |
| The Architect Alignment, Greenrise every seven years | `world_calendar.md` | The wanderer: a planet whose lap of the sky is seven years. The Alignment is the Greenrise midnight it stands beside a named star, the Keystone (section 3c; both are proposals). |
| Ashmonth, "named for the ash-fall in agricultural zones", and the Convergence Tide of the same month | `world_calendar.md` | Ash in the air for about a month: ochre days, red sunsets, an orange moon, dimmer stars (section 3c). |
| Observatories: the Starwatch Platform (Aelindra), the Crown of Stars, the Kethara Hold Observatory | `aelindra.md`, `maps/02_western_heartlands.md`, `maps/05_northern_industrial_belt.md` | With named stars, an observatory has something to point at. |
| The four deities | the deity files | Proposed constellations: **the Wolf** (Solrath is "the sword that kills the wolf"), **the Spinner** (Aracheth, with two red eyes), **the Ledger** (Vethis, an open book), **the Antlers** (Erindra), and the band of stars as **the Iron Road** (Durrath's symbol, "a bare iron road receding to a horizon"). Bright stars: the Watchlight (the pole star), Fang, Heartroot, the Ember, the Lamp, the Lonely. |

The moon has no name in the lore. One is the user's to give, or not.

## 5. Exploit lens

The sky is cosmetic, and nothing in it is sent by a client. A player whose PC clock is wrong by
more than ten minutes sees the wrong moon phase and nothing else. **The rule for later:** the
moment a rule reads the sky (a lycanthrope forced to change on a full moon, a quest open only
under the Alignment, a spell stronger at night), the SERVER works it out from its own clock with
the same formulas, held in lockstep with the client's like `DAY_LENGTH_SECS`, and the client only
draws it. A Calibration State ("the sky is wrong") is the server's to start and stop, sent to
everyone, so every player sees the same sky (the rule "players see what others see").

## 6. Performance

Measured with `tools/bench_sky.gd` on the dev machine, 1600x900, the camera in the town square
looking up (sky over most of the screen), the GPU time of a frame averaged over 300 frames, two
runs each (the runs agreed to 0.01 ms):

| | Today's sky | The prototype |
|---|---|---|
| Noon | 0.45 ms | 0.42 ms |
| 23:00, full moon | 0.52 ms | 0.69 ms |

The night sky costs about 0.17 ms more (the star field: eight cells a pixel); the day sky is a
little cheaper than Preetham.

**The richer star sky (2026-12-17)**, measured the same way with the camera on the galaxy's core
at 03:30 (the worst view: band and stars over the whole screen): 0.575 ms before, 0.96 ms as
first built, 0.75 ms after cutting the band's noise (single octaves where one is enough). So
about 0.17 ms more than the eclipse build on a full screen of night sky, at 1600x900; about
0.45 ms at 2560x1440. The day sky does not pay it (the stars are skipped by day). Not measured: a low-end machine, and a frame where the sky's
uniform push and the ambient light's re-make land together (the average includes them).

## 7. Decisions for the user

1. **The look.** The prototype is bluer and brighter by day than today's muted grey-amber sky,
   and the ground is lit by a sun from the south. Keep it, warm it toward today's, or something
   else.
2. **A latitude and seasons for the sun** (40 degrees; noon shadows fall north; days longer in
   summer). Or back to the sun straight overhead at noon every day (`LATITUDE_DEG = 0`, no tilt).
3. **The moon:** one, on a 29.53-day month with its path tilted 12 degrees (eclipses, section 3b),
   nine times the real moon's size. Its name, if any. Or back to a 30-day month, full on every
   15th (Solrath's Vigil always under a full moon), which means no sun eclipse is ever seen.
3b. **Eclipses:** keep them, and how often (the tilt is the dial). Whether they mean anything:
   EverQuest had nothing like this; a blood moon is an obvious hook for the lycanthropes and the
   undead, a total eclipse for the Architects. Any rule that reads one is the server's (section 5).
4. **The stars:** the proposed constellations and names, or others; how many named stars (the
   shader takes 32).
5. **The wanderer and the seven-year Alignment** (section 3c): the Keystone's name, the ring, and
   the date (Greenrise 15, in every seventh year counted from the clock's own epoch).
5b. **Ashmonth's ash** (section 3c): keep it, and how strong.
5c. **The Marches' night** (section 3d): both later designs, by season, as built; whether the
   battle lines come out.
6. **"The sky is wrong" as precession** (the stars where the Architects charted them).
7. **The calendar's epoch.** Which real moment is Firstthaw 1, Year 847. The server has no date
   yet (the weather design's decision 5 asks the same); with 20-minute days a year is five real
   days, so the seasons and the moon turn quickly. A slower calendar (a game day per real day for
   the calendar alone, the moon and the seasons riding it) is the alternative.
8. **Clouds:** one layer at 45% cover until the weather is built, or clear skies until then.
9. **Night and the seasons.** With seasons, the sky is dark from about 18:30 at midwinter and
   from about 21:30 at midsummer, but the server's night (the night animals) is fixed at 21:00 to
   05:00. Either the server's night follows the sun (its own copy of the formula, a lockstep
   pair), or the sky keeps the seasons and the animals keep the clock. The town's lamps and
   windows (`TimeOfDay.night_factor()`) are on the clock too, so at midwinter they would light an
   hour or more after the sky has gone dark; they could follow the sun's height instead.
   **The second half answered and built 2026-12-31** (user: "yes, i think so."): lamps, windows, night
   vision and the HUD's moon go by how dark the painted sky is (`lighting_research.md` section 12).
   The night animals still keep the clock: that half is open.
10. **Golden hour** reads lilac rather than gold in the renders (`03_golden_west.png`): blue and
    orange mixing in the middle of the sky. A colour-table change, best tuned with the user
    looking (`SKY_TABLE` in `time_of_day.gd`, the rows at 3 and 14 degrees).

## 8. Not built

- **Seen over Coldrun (2026-12-18, the deploy branch merged into this one):** renders before and after in
  `F:\Projects\terrain_sample_renders\sky_coldrun`. Two faults there are older than this sky and not
  fixed here: the town's lit windows are blown out to pure white at night, and a faint straight line
  crosses the sea off the quay. On an almost moonless night the roofs are darker than before.
- The server side of anything (section 5): nothing reads the sky yet.
- The calendar's stale time scale in `world_calendar.md` ("24x real time"; the game runs 72x).
- A second cloud layer, weather (rain, overcast), lightning, shooting stars, an aurora.
- Per-zone skies (EverQuest's variants), beyond the Marches' night (section 3d), which waits for its
  zone.
- **Changed on the way, the user's to keep or undo:** the fog now takes the sky table's horizon
  colour (it blended an amber day colour into a blue night one by the hour), and
  `fog_sky_affect` in `world.tscn` is 0.1 (was 0.4: at 0.4 the amber fog was mixed into 40% of
  the sky and turned every sunset pink and hazy). Far hills now fade into a blue-grey by day, not
  amber.
- The Test Panel has no controls for the day, the clouds or `wrongness`.
- An in-game almanac (a `/almanac` command listing the next eclipses seen from the zone): the
  search is ready to call; the command is not written.
- **Found and fixed on the way (2026-12-17):** on the real clock the day number is about a
  million and a half, past what the shader's 32-bit floats hold, and the cloud drift turned the
  clouds into hard-edged blocks (the prototype's renders used small test day numbers, so none
  showed it). The drift now wraps every 1,000 game days, so the clouds jump once about every two
  real weeks.
