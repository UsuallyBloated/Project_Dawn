# A longer Coldrun: proposal

**Status: PROPOSED 2026-12-13 (night, unattended), nothing built.** The user, 2026-12-13: "The
river is too tiny", "should be longer. also some points of interest." The Coldrun as built
(`rivers_and_currents.md`) is about 390 m from its spring at the eastern range's foot (map
1530, 590) to Coldrun Mere (1160, 732), 24 m wide, falling 10 m.

## The ground (survey of 2026-12-13)

`tools/survey_ground.gd -- 300 1900 250 850 50 --final`, map metres, the ground as authored:

- **The Wraith Gate plateau** stands at 88 to 110 m south of z 350 (x 1450 to 1850). Its north
  ramp falls to about 41 m by z 450, some 50 m over 100 m (about 25 degrees).
- **The flats under the range** from the ramp's foot (1600, 470) to the present spring
  (1530, 590) lie at 33 to 41 m.
- **Scar Tarn** (890, 478, level 29) is higher than **Coldrun Mere** (level 22.5, ground 19 at
  its middle), and the ground between them (1050 to 1150, 500 to 650) lies at 23 to 31 m.
  Water could run from the tarn to the mere; it could not run the other way.
- West of the mere the ground rises (36 to 44 m at x 700 to 900), so the mere stays the sink.

The picture `F:/Projects/terrain_sample_renders/coldrun_survey/custom_3.png` looks north-west
from the plateau's north edge: the tarn on the left, the Coldrun in the middle, the range on
the right.

## Proposal: a river system of about 1.1 km

1. **The Wraithfall.** The source moves up onto the Wraith Gate plateau: a spring pool among
   old stones at about map (1640, 300), level near 95 m, running north across the plateau top
   for about 100 m, then down the north ramp as a cascade: chutes of up to about 3 m between
   pools deep enough to swim, about 50 m of fall over about 150 m. The zone's rapids.
2. **The upper Coldrun.** From the cascade's foot (about 1600, 470) to the present spring,
   then the river as built, past the bridge, to the mere.
3. **The Tarnrun.** Scar Tarn's outflow, from its east shore (about 965, 490) east and north
   to join the Coldrun above the mere (about 1180, 690): about 300 m, gentle, shallow enough
   in places to wade.
4. **Coldrun Mere enlarged**, from a radius of 32 m to about 60 m, with an island.

**Points of interest along it** (each a set piece, placeholder shapes like the rest):
- the spring shrine on the plateau (old stones, a faint glow at night, in keeping with the
  Wraith Gate),
- the Wraithfall itself, seen from the flats and from the bridge,
- a ruined weir and mill at the tarn's outlet,
- stepping stones across the Tarnrun (a ford of blocks stood on, now that every object is),
- the confluence pool where the two meet,
- a fisher's hut and jetty on the mere, and the island (a lookout, reached by swimming).

## What it touches

- **Client:** `ZoneLayout.RIVERS` and `WATERS`, the terrain author's `[[river]]` and
  `[[lake]]` in `data/terrain_features.toml` (the beds dug, the scene re-authored), the set
  pieces, foam at each chute and at the confluence (the foam derives itself from the
  rivers), the obstacle export.
- **Server:** `data/waters.toml` (held in step by `tools/check_water_lockstep.gd`), the terrain
  re-exported, every test that reads the compiled ground; no code change expected, no wire
  change, no migration. A new zip and a redeploy together, the minimum client raised (rule L4).

## Exploit lens

- **A cascade is a swim route up onto the plateau.** The current rule (a fresh swimmer always
  makes headway, `rivers_and_currents.md`) makes every river swimmable upstream. The plateau
  is already reached by its north and south ramps, so this opens nothing new; it must stay
  so (no cascade up onto ground otherwise unreachable).
- **Falls into water.** Every pool under a chute is 2 m deep or more, so the fall cushion
  catches; no pool may be so shallow that a chute ends in a fall onto a bed.
- **Wanderers.** Swimming-depth water cuts the roam map; fords keep the wolves' and boars'
  ground on the plateau's north side joined to the rest.
- **Perches.** The island and the plateau's edge are places a mob may not reach; the evade
  rule (C5) holds them as it holds every top.

## Calls for the user

1. The route: (A) all four parts, (B) the Tarnrun and the bigger mere only (no cascade), or
   (C) the cascade only.
2. Which points of interest, and anything else wanted along it.
3. Whether the Wraithfall should be a true waterfall (a sheer drop drawn as falling water),
   which the river model does not have yet (it is a surface along a line; a sheer drop needs
   its own visual and a pool rule), or the cascade of chutes proposed here.
