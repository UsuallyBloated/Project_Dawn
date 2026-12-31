# Lighting: what Godot offers, and what fits our game

> Research, 2026-12-28 (user: "I need some research done on lighting in Godot and for our game.
> Please do the research and give me some examples of what our options are, or if we are stuck in
> a particular setup because of the engine."). **Nothing in the game was changed.** The engine
> facts come from Godot 4.4's own documentation and the 4.5 to 4.7 release pages (section 9). The
> game facts were read in the client at `3d78f34`. The costs were measured on the dev machine in
> the shipped zone, and every option has a picture taken in our own town (sections 6 and 7).
> Where something was read in code and not looked at in play, or could not be verified, it says so.
>
> **Since then** (2026-12-30): sections 1 to 11 are the research as it stood and are kept as that.
> Four things in them are no longer how the game is: lamps cast shadows and stay behind their walls
> (2026-12-28), characters indoors are lit as their room is (2026-12-29), and the quality setting
> and the mist are built. **Section 12 says what was built, what it took and what it costs.**

## 1. The short answer

**We are not stuck on the renderer.** The project runs Godot's Forward+ renderer, the only one of
the three that has every lighting feature. Nothing the engine offers is closed to us for that
reason.

**We are stuck in one real way: no baked lighting.** Godot's baked light (LightmapGI) is made in
the editor, from meshes that sit in the scene, and what it bakes never changes. Our sun crosses
the sky every 20 minutes, and almost nothing of our world exists in the editor: the ground is
built from heights at load, the trees and rocks are planted at load, the town is placed by script.
So the cheap, good-looking light most games of this kind lean on is not available to us, and
everything we can add is worked out live, every frame.

**What we have today is the plainest setup the engine allows:** one sun that casts shadows, a
moon that does not, lamps that do not, and an even wash of sky light on everything. No bounce
light, no shade in corners. It is why the town reads flat by day. The rooms are held together
by three hand-made tricks (section 2).

**The live options and what they cost here** (one frame at 1600 by 900, at the market and four
other places; the full table is in section 6):

| Option | What you would see | Integrated graphics | RX 7800 XT |
|---|---|---|---|
| The game today | | 42 to 59 ms (17 to 24 fps) | 1.3 to 2.0 ms |
| SSAO (shade where surfaces meet) | corners and undersides a little darker | +9 to +16 ms | up to 0.4 ms |
| SSIL (bounce from what is on screen) | faint coloured bounce | +18 to +27 ms | up to 0.4 ms |
| SDFGI (real bounce light, whole world) | deep shade, warm bounce, rooms with depth | +28 to +43 ms | +0.1 to +0.8 ms |
| Volumetric fog | haze that lamps and sunbeams light up | +1 to +6 ms | under 0.3 ms |
| AgX tonemapper | softer, less saturated picture | nothing measurable | nothing measurable |
| Shadows on every lamp | almost nothing as the rooms are built | +1 to +2 ms outdoors, +43 ms in the inn | +0.2 ms outdoors, +4 ms in the inn |

So the engine does not limit us; the weakest machine does. On a real graphics card every option
is close to free. On integrated graphics the game is already under 25 fps before any of them, and
the sun's shadows alone are 8 to 21 ms of that.

**My read** (the calls are the user's, section 8): make lighting a graphics setting, so strong
cards get SSAO and SDFGI and weak ones get cheaper sun shadows; try tuned volumetric fog, which is
cheap everywhere; and do not upgrade the engine for lighting's sake.

## 2. What the game does today

Read in `project.godot`, `scenes/world.tscn`, `autoloads/time_of_day.gd`,
`autoloads/vision_system.gd`, `scripts/zone/zone_dressing.gd`, `scripts/zone/zone_insides.gd` and
`scripts/zone/zone_town.gd`.

| Piece | What it is |
|---|---|
| Renderer | Forward+ (`config/features` in `project.godot`; the run's first line reads `Vulkan ... Forward+`). There is no `[rendering]` section, so every renderer setting is the engine's default. |
| Sun | One `DirectionalLight3D` with shadows, the engine's default four shadow splits, reaching 320 m from the camera. Its colour and strength come from the painted sky palette by the sun's height, and it is faded out once the sun is under the horizon. |
| Moon | A second directional light made in code. No shadows. |
| Sky light (ambient) | Half from the sky shader itself, half the palette's shade colour. It falls on every surface equally, lit side and shaded side, indoors and out. |
| Bounce light, shade in corners | None. No SDFGI, VoxelGI, LightmapGI, SSAO, SSIL, screen-space reflections or reflection probes anywhere in the scenes or scripts. |
| Fog | Distance fog with aerial perspective, coloured by the palette so far hills meet the sky. No volumetric fog. |
| Final picture | Filmic tonemapper, glow, a little contrast. Night vision is a brightness multiplier after the tonemapper. |
| Lamps | 851 `OmniLight3D` nodes in the loaded zone (counted by the measuring run). None casts a shadow. Street lamps and fires are lit at night and dropped between 140 and 190 m; room lamps are always lit and dropped between 30 and 44 m. |
| Glowing things | Window glass and flames glow by their own material (emission), and the glow effect blooms them. They light nothing. |

**The three hand-made tricks that hold the rooms together** (`zone_insides.gd`):

1. Everything indoors is on a render layer of its own, and street lamps are told to skip that
   layer, because a light without shadows goes straight through a wall.
2. Every indoor material carries a flat "occlusion" texture at 0.32, which cuts the sky light in
   a room to a third. The engine itself has no idea a room is indoors.
3. Each building has invisible boxes that cast the sun's shadow for its floors and partitions.
   The rooms' real meshes cast no shadows.

**Gaps these leave, read in the code and not looked at in play** (the first two closed since:
`scripts/zone/lamp_walls.gd` and `scripts/zone/room_shade.gd`):

- A character, a creature or a dropped item standing in a room is not on the rooms' layer and does
  not wear the indoor material. By day it should be lit by the full sky while the room around it
  gets a third, and a street lamp on the far side of the wall should light it.
- Room lamps light every layer and cast no shadows, so a lamp near an outside wall should also
  light the street side of that wall.
- Past 320 m from the camera nothing is in the sun's shadow, so a far slope that should lie in a
  mountain's shade is lit. This is one candidate for the open To-Do entry "The sun seems to shine
  through the world" (the other, the sun lighting hills after it had set, was closed by the sky
  build: `time_of_day.gd` now fades the sun by its own height).

## 3. Where the engine boxes us in

1. **No baked light.** Godot's docs: lightmaps are "not viable for procedurally generated levels,
   as baking lightmaps is only possible from the editor", the meshes need a second UV layer and
   must be nodes in the scene, and the baked data is static. Our world is built at load and our sun
   moves. A light set to "Dynamic" bakes only its bounce, for the one sun position it was baked at.
   This is the constraint that matters, and it comes from how our world is made as much as from
   the engine.
2. **Forward+ is the only renderer with the good features, and we cannot easily leave it.** SDFGI,
   VoxelGI, SSAO, SSIL, screen-space reflections and volumetric fog are Forward+ only. The lighter
   Mobile renderer allows 8 omni lights per mesh, and Coldrun is a dozen large merged meshes
   (`coldrun.json` lists twelve parts) carrying the whole town's lamps between them, so its lamps
   would pop in and out. Switching renderer is not a cheap
   way to help weak machines.
3. **Sky light is the same everywhere unless something overrides it.** The docs: ambient light
   "affects every piece of geometry with the same intensity". Only global illumination or
   reflection probes change that, which is why the rooms needed trick 2.
4. **A light without shadows passes through walls.** Shadows are the only thing that stops a
   light. An omni light with shadows draws its surroundings six times (a spot light once), and
   the default shadow atlas holds 88 shadowed lights in view.
5. **Screen-space effects only know what is on screen.** The docs: SSAO, SSIL and reflections "do
   not operate on geometry that is located outside the camera view or is occluded".
6. **SDFGI does not follow moving things.** The docs: it supports "dynamic lights, but not dynamic
   occluders", and when a static object such as a door is moved "the global illumination will
   appear incorrect until the camera moves away". We have 275 doors that open.
7. **We are three versions behind** (4.4.1; 4.7 is the newest stable). Section 5 lists what the
   newer ones add. None of it lifts constraint 1.

Light counts are not a limit: Forward+ allows 512 lights, decals and probes in view at once, and
ours are dropped by distance long before that.

## 4. The options

Each with what it is, what it would do here, its catch, and my verdict. Costs are in section 6.

### Bounce light (global illumination)

**SDFGI.** Bounce light and sky shade for the whole world, worked out live around the camera. No
baking; the docs call it viable "for procedurally generated levels" and say it "scales to any
world size". It follows a moving sun. It is the one true global illumination Godot has for a
world like ours. *Here:* the biggest visible change of anything tried. The market gets real
shade, the stair wall picks up warm bounce, the inn stops being evenly lit and its corners and
ceiling fall dark. It also darkens the rooms twice over, since trick 2 already dims them, so the
rooms would be re-tuned with it. *Catch:* the docs rank it the slowest method, warn of light leaks
and "visible cascade shifts" as the camera moves, and it needs about 25 frames to settle. Doors
(constraint 6). It changes the look Astra painted: shade goes much darker. Its replacement
(HDDAGI) is an open pull request upstream, not merged. *Verdict:* a "High" setting for strong
cards, never the default. Unusable on integrated graphics.

**VoxelGI.** The same idea for one boxed space, baked in a few seconds. The docs say the bake
"can be done from both the editor and an exported project", so it could be baked at load. It is
"intended to be used for small/medium-scale 3D scenes" and is "best used when targeting dedicated
graphics cards". *Verdict:* not for the 4 km zone. Worth remembering for a dungeon, the portal pit
or one great hall.

**LightmapGI (baked).** Best looking and cheapest to draw, and closed to us by constraint 1.
*Verdict:* no, unless a future indoor zone is built as an ordinary editor scene with fixed lights.

**SSIL.** Bounce light from whatever is on screen. *Here:* a faint effect for a high price, and it
costs more than SSAO while showing less. *Verdict:* skip; SDFGI does the same job properly.

**Reflection probes as "indoor boxes".** A `ReflectionProbe` has an `interior` switch and an
ambient mode: inside its box it can replace the sky's light with a colour of our choosing ("Apply
custom ambient lighting inside the ReflectionProbe's box"), and it applies to everything in the
box, characters included. The docs call a probe that updates once "suited for integrated
graphics". *Here:* the engine's own answer to trick 2, and it would close the first gap in
section 2. *Catch:* not tried here, so the cost of one probe per building at load is unknown, and
each probe also carries a reflection capture we do not need. *Verdict:* worth one trial building,
after checking in play that characters really do look wrong indoors.

**Shade baked into our own models.** Not a Godot feature: our Blender generators could bake
corner shade into each model's vertex colours, and the materials would darken the sky light by
it. It costs nothing to draw and works on every machine. *Catch:* an idea only, nothing measured,
and it is tooling work across every generator and material. *Verdict:* the only way weak machines
would ever get corner shade; park it until the look is decided.

### Shadows

**SSAO.** Darkens sky light where surfaces meet. *Here:* a subtle change at the market (most of
what you see there is lit by the sun, and the docs note it "only acts on ambient light"); more
use indoors and under trees. *Verdict:* a "Medium and up" setting. Too dear for integrated
graphics.

**Sun shadow tuning.** The sun's shadows are the single largest lighting cost today on a weak
machine: 8 to 21 ms a frame, worst in the wood. The engine's levers are the reach (320 m now),
two splits in place of four, and the shadow map's size. Doubling the reach to 640 m cost little
extra here but spreads the same shadow map over twice the ground, so near shadows soften.
*Verdict:* a "Low" setting with a shorter reach and two splits is the cheapest real help for weak
machines.

**Shadows on lamps.** Stops lamps shining through walls and gives lamp-lit rooms real shadows.
The docs say a light's shadow is re-drawn only when something it lights has changed. *Here:*
outdoors it cost little, but in the inn it took the frame from 56 to 99 ms on integrated graphics
and from 1.7 to 5.7 ms on the big card (10,000 draw calls), and the picture hardly changed,
because the rooms' meshes are built to cast no shadows. I did not isolate why the inn's lamps
re-draw every frame; its fires flicker by changing their strength each frame, which is my first
suspect. *Verdict:* not as a blanket switch. A few chosen lights (a hearth, a forge) with the
room meshes casting would be its own small piece of work.

### Atmosphere and the final picture

**Volumetric fog.** Fog that lights and shadows show up in: beams through trees at dawn, a halo
round a lamp at night, mist over water. *Here:* cheap on both machines. At the engine's default
look it only greys the picture and hides the painted sky, so the pictures in section 7 undersell
it; it needs its own tuning (thinner, kept off the sky, strongest at dawn and at night).
*Verdict:* the best value on the list for mood. Worth a tuned sample before judging.

**AgX tonemapper.** A different curve for turning light into screen colour, in 4.4 already. Free.
*Here:* a softer, greyer picture than today's Filmic; the sky loses some of its blue. *Verdict:*
a matter of taste, and it changes Astra's palette. Look at the pictures.

**What we already use:** glow, distance fog, colour adjustments. Nothing to add.

### Free: tune what is there

Part of the flatness is our own numbers. The shade is filled by sky light at 84% of the painter's
value by day (`DAY_AMBIENT` in `time_of_day.gd`), and the SDFGI pictures look better largely
because their shade is darker. Lowering the daytime shade is a palette change with no cost on any
machine. It is Astra's palette, so it is her call with the user's.

## 5. What a newer Godot would add

From the official release pages. We are on 4.4.1.

| Version | Lighting changes |
|---|---|
| 4.5 | Specular occlusion (less false shine in crevices). A shader baker that cuts load times. Lightmap baking on more platforms. |
| 4.6 | Screen-space reflections rewritten, with a half-resolution mode. Reflection probes "cheaper to compute". Glow now blended before tonemapping, which would change how our glow looks. AgX made adjustable. Direct3D 12 the default for new projects only. |
| 4.7 | `AreaLight3D`, a rectangular light with softer shadows. HDR display output. |
| Not released | HDDAGI, the planned faster replacement for SDFGI: pull request 119869 is open, milestone "4.x", with comments through July 2026. |

None of these gives us baked light or makes bounce light affordable on a weak chip. An upgrade
means re-running every check and probe, new export templates, and checking the shaders and the
wire layer (it declares 4.4 as its minimum; an extension is meant to load in newer 4.x versions,
which I did not test). *Verdict:* not for lighting. If HDDAGI ships, look again.

## 6. Measured in our zone

The shipped zone, the world script, HUD and players left out, one feature switched on at a time at
the engine's default settings, the camera standing still. GPU time for one frame at 1600 by 900,
averaged over 90 frames after settling. Day is 16:00, night 22:30.

**Integrated graphics** (AMD Radeon graphics built into the processor: about the weakest thing a
player could have). The first column is the game today; the rest are what each option adds, in ms.

| Place | Today | Sun shadows' share | SSAO | SSIL | SSAO + SSIL | SDFGI | SDFGI half res | Vol. fog | AgX |
|---|---|---|---|---|---|---|---|---|---|
| Market, day | 41.9 | 8.3 | +10.0 | +18.4 | +21.1 | +32.1 | +26.1 | +1.8 | +0.3 |
| Upper street, day | 51.4 | 9.7 | +14.2 | +23.7 | +27.0 | +39.5 | +33.2 | +5.8 | +0.6 |
| Inn common room, day | 55.7 | 10.6 | +16.4 | +27.1 | +30.6 | +43.2 | +35.4 | +4.7 | +0.6 |
| Deep wood, day | 58.7 | 20.6 | +11.5 | +24.4 | +27.8 | +30.5 | +21.4 | +0.6 | -1.3 |
| Lowlands, day | 42.8 | 9.2 | +9.3 | +20.0 | +23.4 | +28.1 | +21.6 | +2.0 | -0.1 |

| Place | Today | Shadows on every lamp | SSAO | SDFGI | Vol. fog |
|---|---|---|---|---|---|
| Market, night | 47.3 | +0.8 | +9.4 | +31.1 | +4.4 |
| Quay, night | 50.8 | +2.2 | +14.4 | +38.8 | +2.7 |
| Inn common room, night | 56.1 | +43.0 | +14.8 | +41.1 | +3.5 |

**AMD Radeon RX 7800 XT** (a strong card). Whole frame times in ms, since the differences are
mostly smaller than the run's own noise of about 0.3 ms (several options read cheaper than the
game today).

| Place | Today | SSAO | SSIL | SSAO + SSIL | SDFGI | SDFGI half res | Vol. fog | AgX |
|---|---|---|---|---|---|---|---|---|
| Market, day | 1.79 | 1.83 | 1.67 | 1.76 | 1.93 | 1.84 | 1.70 | 1.66 |
| Upper street, day | 1.41 | 1.81 | 1.81 | 1.91 | 2.16 | 2.07 | 1.54 | 1.48 |
| Inn common room, day | 1.96 | 2.04 | 2.13 | 2.24 | 2.49 | 2.43 | 1.94 | 2.08 |
| Deep wood, day | 1.59 | 1.68 | 1.72 | 1.72 | 1.77 | 1.70 | 1.42 | 1.52 |
| Lowlands, day | 1.41 | 1.43 | 1.42 | 1.47 | 1.57 | 1.47 | 1.61 | 1.33 |

| Place | Today | Shadows on every lamp | SSAO | SDFGI | Vol. fog |
|---|---|---|---|---|---|
| Market, night | 1.56 | 1.76 | 1.61 | 2.01 | 1.57 |
| Quay, night | 1.25 | 1.38 | 1.60 | 1.94 | 1.37 |
| Inn common room, night | 1.67 | 5.65 | 1.91 | 2.41 | 1.82 |

**What the numbers do not cover:**

- The camera stood still. SDFGI re-makes part of its data as the camera moves, and a lamp's shadow
  is re-drawn when something near it moves, so both cost more in play than here.
- Engine defaults throughout. Nothing was tuned for looks or for speed. With SDFGI on, all 851
  lamps were left feeding it live (the engine's default); the docs advise against that for
  performance.
- No players, creatures or HUD were drawn.
- Only the two extremes were measured. What the friends' machines have in between is not known:
  nothing in the client records a player's graphics card.

How it was done: a scratch script outside the repo (the zone loaded as `tools/bench_zone.gd`
loads it), run through `tools/run_hidden.ps1` with `-Gpu 1` and `-Gpu 0`. The raw numbers are the
two `results.csv` files beside the pictures.

## 7. The pictures

`F:\Projects\terrain_sample_renders\lighting_options_2026_12_28\`: open `index.html` in a
browser. Every option at every place beside the game as it is today, with its frame time, for
both graphics cards (130 pictures). The ones worth looking at first:

- `compare_market_today_vs_sdfgi.jpg`: the game today on the left, SDFGI on the right. The flat
  afternoon town against real shade and bounce.
- `compare_inn_today_vs_sdfgi.jpg`: an evenly lit room against one with depth.
- `compare_market_filmic_vs_agx.jpg`: today's tonemapper on the left, AgX on the right.
- `discrete/day_market_volfog.jpg`: volumetric fog at its untuned default, which is not how it
  would ship.
- `discrete/night_inn_room_lamp_shadows.jpg`: lamp shadows changing almost nothing.

## 8. Calls for the user

> **Answered 2026-12-28** (user, on the five put to them in chat: "1. Yes 2. yes 3. yes 4. yes
> 5. no."): **yes** to a graphics quality setting (call 1), **yes** to High turning on SSAO and
> SDFGI (call 2), **yes** to Low shortening the sun's shadows (call 3), **yes** to a tuned
> volumetric fog sample (call 4; made the same day, section 10), **no** engine upgrade for
> lighting (call 9). They also asked which engine I would recommend, Unreal for one: section 11.
>
> **Answered 2026-12-30** (user, on four more): the mist goes into the game, thin and strongest at
> dawn and at night ("Yes! looks pretty cool"); the graphics card is written in `debug.log` (call 8,
> yes); the tonemapper stays Filmic (call 6, "Ill follow your recommendation"); the town's shade by
> day stays as Astra painted it (call 7, "Keep it the same"). Then: "Go ahead with the graphics
> quality setting." Call 5 was closed on 2026-12-29 another way (`room_shade.gd`). **None is open.**

My recommendation is first in each.

1. **A graphics quality setting** (Options, Graphics has none today: only window, resolution,
   VSync and UI scale). Recommended: yes, Low, Medium and High, with the first choice made from
   whether the machine's graphics are integrated. It is what lets us add anything without hurting
   weak machines.
2. **What "High" turns on.** Recommended: SSAO and SDFGI. This is a question for the eye: SDFGI
   makes the shade much darker than Astra painted it. Look at the market and inn pairs.
3. **What "Low" turns down.** Recommended: the sun's shadows to a shorter reach and two splits,
   which is where a weak machine's time goes.
4. **Volumetric fog.** Recommended: a tuned sample (dawn in the wood, a lamp-lit street at night)
   before deciding. It is cheap on both machines.
5. **Characters indoors.** Recommended: first look in play at a character standing in a room by
   day and by a wall near a street lamp at night. If they look wrong, try reflection-probe boxes
   on one building.
6. **The tonemapper.** Recommended: keep Filmic unless the AgX picture appeals. Astra's palette
   was painted under Filmic.
7. **Daytime shade.** Recommended: decide whether the town by day should have darker shade at all.
   If yes, the free palette change comes before any paid effect.
8. **Record the graphics card** in `debug.log`'s header, so a tester's log says what they play
   on. Recommended: yes. One line, and it tells us which of these settings the friends can use.
9. **Engine upgrade.** Recommended: no, not for lighting.

## 9. Sources

Godot 4.4 documentation:

- [Renderers](https://docs.godotengine.org/en/4.4/tutorials/rendering/renderers.html)
- [3D lights and shadows](https://docs.godotengine.org/en/4.4/tutorials/3d/lights_and_shadows.html)
- [Introduction to global illumination](https://docs.godotengine.org/en/4.4/tutorials/3d/global_illumination/introduction_to_global_illumination.html)
- [Using SDFGI](https://docs.godotengine.org/en/4.4/tutorials/3d/global_illumination/using_sdfgi.html)
- [Using VoxelGI](https://docs.godotengine.org/en/4.4/tutorials/3d/global_illumination/using_voxel_gi.html)
- [Using LightmapGI](https://docs.godotengine.org/en/4.4/tutorials/3d/global_illumination/using_lightmap_gi.html)
- [Reflection probes](https://docs.godotengine.org/en/4.4/tutorials/3d/global_illumination/reflection_probes.html) and the [ReflectionProbe class](https://docs.godotengine.org/en/4.4/classes/class_reflectionprobe.html)
- [Environment and post-processing](https://docs.godotengine.org/en/4.4/tutorials/3d/environment_and_post_processing.html)
- [Volumetric fog](https://docs.godotengine.org/en/4.4/tutorials/3d/volumetric_fog.html)
- [Optimizing 3D performance](https://docs.godotengine.org/en/4.4/tutorials/performance/optimizing_3d_performance.html)
- [GeometryInstance3D](https://docs.godotengine.org/en/4.4/classes/class_geometryinstance3d.html) and [Light3D](https://docs.godotengine.org/en/4.4/classes/class_light3d.html)

Releases and upstream work:

- [Godot 4.5](https://godotengine.org/releases/4.5/), [Godot 4.6](https://godotengine.org/releases/4.6/), [Godot 4.7](https://godotengine.org/releases/4.7/)
- [Pull request 119869, "Upgrade SDFGI to HDDAGI"](https://github.com/godotengine/godot/pull/119869)

Two places where the docs disagree with themselves, left unresolved: the reflection probe tutorial
says the Compatibility renderer supports two probes per mesh while the class page says probes are
not supported there; and the global illumination overview says LightmapGI has no bounce from
dynamic lights while the lightmap page describes a "Dynamic" bake mode that bakes bounce only.
Neither affects us on Forward+.

## 10. The tuned volumetric fog sample (call 4)

Made 2026-12-28 on the user's yes. Pictures only: a scratch script outside the repo switched the
fog on over the shipped zone. Nothing in the game was changed.

Pictures, the game today on the left and the fog on the right, in
`F:\Projects\terrain_sample_renders\lighting_options_2026_12_28\`:

- `compare_fog_wood_morning.jpg`: 08:24 in the wood, the sun 16 degrees up behind the pines. The
  valley fills with lit mist, the sun flares through the crowns and the trunks throw streaks.
- `compare_fog_wood_dawn.jpg`: 07:00, the sun just up. Mist lies between the crags.
- `compare_fog_quay_night.jpg`: the quay at 22:30. Each lamp lights the air round it, the ship
  stands in haze and the far houses fade to blue.
- `compare_fog_market_noon.jpg`: 13:00 with the fog thin. The picture is all but unchanged,
  which is the point: the fog need not grey the day.

The settings used (all are `Environment` properties, plus one number per light):

| | Dawn | Morning | Noon | Night |
|---|---|---|---|---|
| Density | 0.006 | 0.007 | 0.0015 | 0.012 |
| The sun's and moon's share in the fog | 1.5 | 3.0 | 1.5 | 1.5 |
| Each lamp's share in the fog | 3.0 | 3.0 | 3.0 | 6.0 |

Common to all: the fog reaches 120 m from the camera, forward scattering 0.6 (0.75 in the
morning), sky light injected at 1.0 so unlit fog is not a black veil, and the fog kept off the
sky (`volumetric_fog_sky_affect` 0), so the painted sky is untouched.

**Cost**, one frame at 1600 by 900:

| View | Integrated graphics: today, with fog | RX 7800 XT: today, with fog |
|---|---|---|
| Wood, dawn | 57.9 ms, 59.8 ms | 1.46 ms, 1.56 ms |
| Wood, morning | 40.4 ms, 43.2 ms | 1.13 ms, 1.25 ms |
| Market, noon | 40.7 ms, 44.4 ms | 1.48 ms, 1.56 ms |
| Quay, night | 49.7 ms, 52.3 ms | 1.54 ms, 1.65 ms |

So about 2 to 4 ms on the weak chip and a tenth of a millisecond on the strong card.

**What a real build would need that the sample does not have:**

- The thickness has to follow the hour (the table above is four hand-set values) and, later, the
  weather (`docs/design/weather.md`).
- The lamps cast no shadows, so a lamp behind a wall still lights the fog in front of that wall.
  It did not show in these views; it would in a narrow street.
- The docs warn that the fog smooths itself over several frames, so fast-moving lights leave a
  trail in it. Nothing here moved.
- The morning view is bright near the sun and may want less. These are first numbers by my eye;
  the look is the user's and Astra's.

## 11. Would another engine be better? (user, 2026-12-28: "what engine would you recommend? Unreal?")

**My recommendation: stay on Godot.** The limit we hit is not Godot's. It comes from two choices
of ours, a sun that moves and a world built at load, and every engine answers those the same
way: no baked light, so live light or none.

**What Unreal would give us**, from Epic's own pages (read 2026-12-28):

- Its baked light (Lightmass) has the same limit: precomputed lighting "is ideal for projects
  where lighting doesn't need to change", and dynamic global illumination is for "a time-of-day
  system". So Unreal would also put us on its live system, Lumen.
- Lumen is better bounce light than SDFGI, and it is built for strong hardware: it "is developed
  for next-generation consoles ... and high-end PCs". Its lighter mode "requires an NVIDIA GeForce
  GTX-1070 or higher card"; Epic's feature table lists "AMD RX-6000 series or newer", "Intel Arc
  A-Series Graphics Cards or newer", "NVIDIA RTX-2000 series or newer".
- On a weak machine Unreal turns it off: "Low scalability level disables Lumen features" and the
  game "uses only unshadowed skylight". That is what we have today.
- Epic's recommended hardware for working in the engine is 32 GB of memory and a graphics card
  with 8 GB or more.
- Money: a 5% royalty on a game's lifetime revenue above 1 million dollars. Epic changed these
  terms in October and December 2026, so read the current agreement if it ever matters. Godot has
  no fee.

So Unreal would improve the picture only on the cards where SDFGI already costs us under a
millisecond, and would not help the machines that are the real limit.

**What moving would cost.** The client is 354 GDScript files (about 71,000 lines), 52 autoloads,
14 shaders, and 100 checks and probes that hold it to the server. All of it is Godot-specific
and would be written again in C++ or Blueprints. The wire layer is a Godot extension. The Rust
server would stay, but the client's copies of its rules (walking, obstacles, swimming, decks,
vehicles) would have to be ported and proved against it again. The Blender generators and the
art would carry over. I would count it in months, with nothing new for players at the end.

**Fit with how we work** (my judgement, not a measured fact). Everything in this project is a
text file a session can read and a script it can run headless: GDScript, text scenes, `godot -s`
tools. Unreal keeps Blueprints and levels as binary files and its C++ builds are slow, which
suits this way of working poorly. And the look is low-poly and painted, which is not what
Unreal's strengths (Lumen, very dense geometry) are for.

**Other engines.** Unity bakes its lightmaps in the editor as well (from memory, not re-checked
today), so it lands in the same place. I know of no engine that bakes light for a world it has
not seen with a sun that moves.

**When I would say otherwise:** if the goal became realistic, high-detail graphics for strong PCs
only, with people on the team who know Unreal. And if one place ever needs baked-quality light,
the cheaper answer is to build that place (a dungeon, a great hall) as an ordinary editor scene
with fixed lights, where Godot's own baked light or VoxelGI works.

Sources for this section:
[Lumen technical details](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-technical-details-in-unreal-engine),
[Lumen performance guide](https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-performance-guide-for-unreal-engine),
[hardware and software specifications](https://dev.epicgames.com/documentation/en-us/unreal-engine/hardware-and-software-specifications-for-unreal-engine),
[global illumination in Unreal Engine](https://dev.epicgames.com/documentation/en-us/unreal-engine/global-illumination-in-unreal-engine),
[Unreal Engine licence](https://www.unrealengine.com/license) and its
[change log](https://www.unrealengine.com/en-US/eula-change-log/unreal). Epic's page on distance
field ambient occlusion did not load, so nothing here rests on it.

## 12. Built: the quality setting and the mist (2026-12-30, gone over again 2026-12-31)

Client only: no server, wire, collision or minimum client change. The levels are
`scripts/graphics_quality.gd`; `scripts/zone/zone_light.gd` puts one on the zone as it loads and at
every Apply; the mist is `scripts/zone/zone_mist.gd` and `mist.gdshader`. Held by
`tools/probe_graphics_quality.gd`, `probe_nightfall.gd`, `probe_launcher.gd` and
`check_lamp_walls.gd`, and by `tools/compare_quality.gd` for how bright a view comes out, which only
a graphics card can say (93 planted faults on the final code, each caught). Rows to play:
`docs/playtest_notes/graphics_quality_checklist.md`. Pictures:
`F:\Projects\terrain_sample_renders\graphics_quality_2026_12_30`.

| | Low | Medium | High |
|---|---|---|---|
| The sun's shadows | two pieces, to 160 m, a 2048 map | four, to 320 m, 4096 | as Medium |
| Lamps that cast shadows | none | the 32 nearest | as Medium |
| Shade in corners (SSAO), light thrown back (SDFGI) | no | no | yes |

**The rule for anything added to it: a level changes how light and shade are worked out, never what
can be seen.** The mist is as thick, the grass as high and everything drawn from as far off at each,
and no place is black at one and plain at another, or a setting would show one player what is hidden
from another. The probe compares some 15,000 drawn things, the fog and the picture's own settings at
every level; `compare_quality.gd` cuts the same view at two levels into blocks and compares the light
in each, so a doorway that goes black fails it. The first build kept the first half of that rule and broke the second (the next heading).

**Where a player starts:** Medium, or Low on a chip built into the processor; never High by itself.
What suits the card is not saved as a choice, so a new card starts where it should. Tools always
draw at Medium unless told (`quality=` on `shoot_zone.gd` and `bench_zone.gd`).

### What High took beyond two switches

- **The rooms were dimmed twice**, as section 4 feared. At High what the engine works out for itself is
  not dimmed by hand indoors as well (`RoomShade.let_in`): the walls do it.
- **What fills a shadow is only half asked of the engine.** At High it works that out itself: the light
  of the sky past everything that stands about, and nothing where little gets past. The first build
  gave it Astra's shade colour by way of the sky, a quarter by day and all of it by night, and looked
  right in the pictures. A review of the branch on 2026-12-31 measured it against Medium. At eight in
  the morning the alley behind the market had a fiftieth of Medium's light, the market two fifths, and
  at 23:00 the open lowlands nearly three times Medium's: a player at High would have been blind in an
  alley and seen further over open ground at night than anybody else. Now the engine is asked for half
  of it by day and a tenth by night (`TimeOfDay.asked_share`), and the rest is laid evenly on
  everything, as the wash at Medium is, by lamps of our own that nothing stops
  (`ZoneLight._even_lights`). Measured in thirteen places at four hours: by day a view at High has 0.67 to
  0.96 of Medium's light (the alley the least of all, and in its darkest spots 0.4 of it), at dusk 0.93 to
  1.11 and at midnight 0.98 to 1.29, and the sky is the same.
- **Those are lamps and not suns** because Godot puts a glow in the haze toward every directional light
  and has room for eight in all. They hang 100 km off, one overhead and three a little under the
  horizon, one set for out of doors and one, at a room's share, for indoors.
- **The sky's picture cannot be dimmed for the bounced light alone**: the haze and the mist take their
  colour from the same picture. The scene's background energy is turned down instead, and the sky's
  shader and the water undo it for themselves.
- **Whatever moves is left out of what throws light back** (`GI_MODE_DYNAMIC`), or a wolf would leave
  a wall where it stood. It is still lit by it. So are trees, rocks and grass: they are drawn by how
  far off they are, and in the pass that works the cells they are far off wherever you stand.
- **Only 128 lights are thrown back, the first the engine was told of and not the nearest.** So the
  nearest 90 lamps are chosen, at six tenths of their strength: a wall is thinner than the engine's
  cells, and a little comes out on its other side.
- **Water shone like the ground under it.** A see-through surface left out of SDFGI is lit by what
  lies behind it. The water now mirrors the sky by its own sums, the same at every level; against
  the old water the difference is under one part in 255 on average.

### The mist

It follows the sun's height, not the hour: thickest at dawn and by night, a thin haze by noon. It
lies on the ground and the water a few metres deep and drifts in banks. **It is one mist for
everybody.** The banks drift by the game's clock, so they lie in the same place on every screen (by
each machine's own running time one player's gap was another's bank), and it is worked out in the same
cells at every level (in Low's bigger ones, at first, it came out thinner). What it needed:

- The engine's own fog fills the air to the sky, which made the far hills the colour of the nearest
  lamp. The mist has a floor (the ground, or the water over it) and a depth.
- In fog the engine stops a lamp's light by that lamp's own shadow and by nothing else, so a room's
  lamp lights the mist only while it casts one.
- Night vision brightens the finished picture, so a lamp's glow burned white for a Troll. The glow is
  divided by the same number: every race sees one brightness.
- The fog's thickness is kept in steps of 1/1024, which drew thin mist as yellow shelves. The steps
  are dithered.
- Mornings are mistier than evenings, and it used to go from the one to the other at the stroke of
  noon, which shows at midwinter, when the noon sun stands low. It goes over from ten to two.
- The moon casts no shadow, so it lit the mist inside a closed room. To whoever is in a room it lights
  none, fading over a second at the door.

### What it costs

One frame at 1600 by 900 in ms, the camera still. On the **RX 7800 XT**, by
`tools/bench_zone.gd` (16:00, then 23:00):

| Place | Low | Medium | High | Low, night | Medium, night | High, night |
|---|---|---|---|---|---|---|
| Lowlands | 1.1 | 1.3 | 2.1 | 1.1 | 1.3 | 2.2 |
| House of Names | 0.8 | 1.1 | 1.9 | 0.9 | 1.2 | 2.0 |
| Deep wood | 1.2 | 1.7 | 2.6 | 1.2 | 1.5 | 2.4 |
| Market | 1.2 | 1.6 | 2.5 | 1.4 | 1.8 | 2.7 |
| Quay | 1.1 | 1.4 | 2.4 | 1.3 | 1.6 | 2.7 |
| Upper street | 1.3 | 1.8 | 2.7 | 1.5 | 2.0 | 3.1 |
| Brom's shop | 1.0 | 1.7 | 2.1 | 1.0 | 1.7 | 2.6 |
| Inn common room | 1.7 | 2.4 | 3.4 | 1.7 | 2.4 | 3.6 |

(High there is from before its even light, and Low from before its mist had Medium's cells. Neither
has been timed on that card again.)

On the **chip built into the processor**, the same views by a scratch script on a quiet machine
(other sessions' work slows this chip by a fifth to two fifths, so time it alone). Its Medium still
had the sun's soft edge, which has gone since; the table after it has what that saved:

| Place and hour | Low | Medium | Medium without the mist |
|---|---|---|---|
| Market, 16:00 | 27.6 | 41.7 | 38.0 |
| Upper street, 16:00 | 35.7 | 51.9 | 46.4 |
| Inn common room, 16:00 | 42.5 | 68.5 | 61.4 |
| Deep wood, 16:00 | 42.5 | 54.6 | 52.3 |
| Market, 01:00 | 33.2 | 46.9 | 43.4 |
| Quay, 01:00 | 36.4 | 49.3 | 45.1 |
| Inn common room, 01:00 | 44.0 | 69.1 | 61.4 |
| Lowlands, 01:00 | 35.4 | 41.7 | 39.4 |

Side by side on 2026-12-31 at 16:00, a game running beside it (so all of it a little slow; the same
view timed twice agreed to 3%):

| Place | Low | Medium | Medium as it was, with the soft edge |
|---|---|---|---|
| Market | 29.3 | 40.6 | 43.6 |
| Upper street | 36.9 | 50.4 | 53.5 |
| Inn common room | 44.8 | 66.0 | 72.0 |
| Deep wood | 41.1 | 51.5 | 59.0 |

So Low draws a quarter to a half more frames there than Medium does. High is 84 to 125 ms on it: not
meant for it. Those are from before the last two changes, which cost on this chip, timed the same way:
Medium's mist cells at Low 2.2 ms in the market (38.9 to 41.1) and 2.7 in the deep wood (43.4 to
46.1), a game running beside it; High's even light 4.5 in the market and 9.3 in the deep wood.

Walking is dearer than standing. On the RX 7800 XT at 5 m/s by night, the median and the slowest
hundredth: town, Medium 3.8 and 6.5 ms, High 4.0 and 6.8; deep wood, Medium 2.9 and 4.6, High 3.5
and 9.2, with five frames over 16.7 ms (the worst 26). The first switch to High holds the picture
for about half a second, 1.2 s on a machine that has never made its shaders; later ones do not.

### Left as it is

- A door is worked into the light thrown back as it hung when the camera came near, which is shut.
- The lamplight in a room burns nearly white for a race that sees in the dark, at every level: its
  night vision brightens lit rooms too. Older than this; `vision_system.gd`.
- At High, against Medium: a door to the street takes both sets of the even light, indoors' and
  outdoors', and is about a third brighter; level ground far off by night up to two fifths; the lighter
  side of leaves and grass by night up to six tenths (their own painted shade counts for less under
  lamps than under a wash); and the light thrown back ends some 80 to 100 m out, where the ground
  changes by about a tenth over a few metres. A body going in by a door takes the room's shade in one
  step instead of over a third of a second. None of them is easy to see in the pictures.
- At Low no wall stops a lamp's light, so a room is lit from the next one too: the inn by night 1.4 times
  as bright as at Medium. It shows nobody what another cannot see, because no room is without a lamp of
  its own; `check_lamp_walls.gd` (ROOMS) fails if one ever is. A dark cellar or a dungeon will need an
  answer first.
- The moon lights no mist for whoever is in a room, which means the mist they see out of the door as
  well: a little less bright a veil than from the street.
- For up to a minute after coming in, until the server's next send, the sky's clock is behind by as long
  as the zone took to load: some seconds, a few metres of the mist's drift. Older than this.
- In Ashmonth (one of the year's twelve months) the ash hides up to 45% of the stars, and the haze and
  the shade darken by the stars that are left: its nights are up to 1.6 times as light, for everybody.
  Older than this, from the sky's palette. If those nights should be as dark as the others, it is one
  line in `TimeOfDay._apply`.
- Drawing the 3D picture smaller than the window (render scale) would help a weak machine more than
  anything here. Not asked for, not built.

### Found on the way, and settled 2026-12-31: the lamps came two hours after dark

(User, asked whether the street lamps and night vision should come on when it gets dark: "yes, i think
so.") Both went by the hour, from 19:00, and so did the lit windows, the boats' lanterns, the moon on
the HUD's clock and the light under water. Since the sky got its seasons the sun sets at 16:34 at
midwinter and at 19:25 at midsummer: on a winter evening a Troll saw nothing until seven, and on a
summer morning the lamps burned on beside a sun that was up.

`TimeOfDay.night_factor()` now goes by the sun's height, and by the dark as Astra painted it: the
share of her stars that are out (`star_visibility` in `data/sky_palette.gd`), 0.03 with the sun one
degree under, a quarter at 5, three quarters at 10, all of it at 18. The haze and the shade darken by
the same number, so night vision makes up for just what the dark takes. Four curves were looked at on
one evening, on the ground seen with a Troll's eyes: by the hour it went black; a curve that was full
at 12 degrees made the picture a quarter *brighter* after sunset, and one full at 8 two fifths; hers
stays about level and then falls. Held by `tools/probe_nightfall.gd`.

**The season comes from the server** (the review of 2026-12-31). The server sends the hour, and the day
of the year came from each machine's own date. A game year is five real days, so with the lamps and
night vision going by the sun, a player whose computer's date was set two days on at midwinter would
have had nearly three more hours of evening light than everybody else. Now it is counted from the server's own time, which the login's world token already
carries (`TimeOfDay.server_time_is`); no wire change. A modified client can still draw what sky it
likes, as before.

The server's night, when its night animals are out, is still 21:00 to 05:00 all year. The two used to
be a lockstep pair of hours; nothing in the client goes by the hours any more, so the pair is gone
from `check_constant_lockstep.gd`. (The comment on `NIGHT_START_HOUR` in the server's `world/clock.rs`
still speaks of the pair: to be put right with the next server change.)

### Found on the way, and settled 2026-12-31: the sun shone through hills

The sun's soft shadow edge (`light_angular_distance` 0.05, in the scene since April) makes far
things cast no shadow. Godot 4.4 widens the blur by the distance of what casts the shadow from the
start of the sun's shadow range (`scene_forward_lights_inc.glsl`, `sample_directional_soft_shadow`:
`(blocker - depth) / (1.0 - blocker)`), so for a hill, a mountain or a tall house near that start
it is without end and the shadow is gone. Mornings and evenings the ground in front of you is
sunlit through the hill beside it. With the edge off (`light_angular_distance` 0, as Low has it)
the shade is where it belongs, and a frame is 3 to 7 ms cheaper on the weak chip. This is very
likely the To-Do "The sun seems to shine through the world" (user, 2026-12-12). The user chose the
sharp edge at every level ("yes", having seen `5_the_sun_through_the_hills.jpg`), so the sun has no
width any more and no level sets one; `probe_graphics_quality.gd` fails if either comes back. Looked
at afterwards in eleven places, in autumn and at midsummer, morning to evening, four of them at Low or
High as well: no speckle, no seams between the pieces, no shadow standing off from what throws it.
