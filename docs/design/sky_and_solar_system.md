# The sky and the solar system

*Asked for 2026-12-16 (user: "Our game needs a solar system and a sky box. Read this project
lore as a point of reference! ... Maybe we can find out how most games make them."). Research,
a working prototype on `feat/sky` (client only, local, not merged), and the decisions that are
the user's. Renders: `F:\Projects\terrain_sample_renders\sky_before` (today's sky at noon, 18:36, 23:00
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
   method). It goes round once a calendar month: new on the 1st, full on the 15th, rising about
   48 minutes of game time later each day. Its light on the ground follows how much of it is
   lit and how high it stands.
4. **Stars.** A faint field from a hash (about half the cells of a grid round the sphere hold a
   star, a few bright and many faint, blue-white to orange); a band of faint stars across the
   sky broken by dark lanes; and **28 named stars from an authored list**, so a constellation is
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

## 4. The lore, and what the sky does with it

What the lore already says, and how the prototype answers it. **Every name below is a proposal;
none is canon until the user says so.**

| The lore | Where | The sky's answer |
|---|---|---|
| One moon: "a night with no moon", "full moon nights", the Ashfang arena "open every Heartmonth at full moon" | `blighted_wood.md`, `transformations/lycanthrope.md`, `maps/09b_ashfang_hold.md` | One moon, full on the 15th of every month. (Heartmonth is not in the calendar's twelve months: a drift to fix in one or the other.) |
| A 360-day year of twelve 30-day months; Solrath's Vigil on Ironmonth 15, "the solstice, the longest night"; Highsun "longest days"; Firstthaw "the light comes back" | `world_calendar.md` | The moon month is the calendar month, so every 15th is a full moon: Solrath's Vigil is the longest night under a full moon, Firstthaw's festival on the 15th too. The seasons tilt the sun's path to match. |
| The Architects' notation: "astronomical alignment instructions ... calibrated to star positions that predate current star charts by an estimated three to five thousand years"; a scholar's "star maps that don't match any known constellation" | `six_fingered_builders.md`, `lore/characters.md` | Real skies do this: the pole wobbles round a 26,000-year circle (precession), so a chart four thousand years old shows a different pole star and constellations in different places. The Watchlight is today's pole star; in the Architects' sky it was not. |
| "The sky was wrong": an astronomical anomaly visible to anyone, eighteen months long, during the Calibration State; matching entries in Dominion War records and the Kethara Hold Observatory's Year 407 CR log | `aelindra_sealed_archive.md`, `architects_master.md` | `wrongness`: during a Calibration State the stars stand where the Architects charted them. The pole star is wrong, the constellations shifted, the band of stars somewhere else; the sun and moon as usual. Anyone who knows the sky sees it at once; anyone who does not, does not. |
| The Architect Alignment, Greenrise every seven years | `world_calendar.md` | The wanderer: a planet whose lap of the sky is seven years. The Alignment is the Greenrise it stands at a fixed point among the named stars. (Proposal: inside the Antlers, Erindra's spring constellation.) |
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
little cheaper than Preetham. Not measured: a low-end machine, and a frame where the sky's
uniform push and the ambient light's re-make land together (the average includes them).

## 7. Decisions for the user

1. **The look.** The prototype is bluer and brighter by day than today's muted grey-amber sky,
   and the ground is lit by a sun from the south. Keep it, warm it toward today's, or something
   else.
2. **A latitude and seasons for the sun** (40 degrees; noon shadows fall north; days longer in
   summer). Or back to the sun straight overhead at noon every day (`LATITUDE_DEG = 0`, no tilt).
3. **The moon:** one, full on the 15th of every month; nine times the real moon's size. Its name,
   if any.
4. **The stars:** the proposed constellations and names, or others; how many named stars (the
   shader takes 32).
5. **The wanderer and the seven-year Alignment.**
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
10. **Golden hour** reads lilac rather than gold in the renders (`03_golden_west.png`): blue and
    orange mixing in the middle of the sky. A colour-table change, best tuned with the user
    looking (`SKY_TABLE` in `time_of_day.gd`, the rows at 3 and 14 degrees).

## 8. Not built

- The server side of anything (section 5): nothing reads the sky yet.
- The calendar's stale time scale in `world_calendar.md` ("24x real time"; the game runs 72x).
- A second cloud layer, weather (rain, overcast), lightning, shooting stars, an aurora.
- Per-zone skies (EverQuest's variants): one sky for now, the one zone.
- **Changed on the way, the user's to keep or undo:** the fog now takes the sky table's horizon
  colour (it blended an amber day colour into a blue night one by the hour), and
  `fog_sky_affect` in `world.tscn` is 0.1 (was 0.4: at 0.4 the amber fog was mixed into 40% of
  the sky and turned every sunset pink and hazy). Far hills now fade into a blue-grey by day, not
  amber.
- The Test Panel has no controls for the day, the clouds or `wrongness`.
