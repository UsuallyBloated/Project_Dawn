# 2026-12-28: lamplight behind walls

User: "Currently lights shine through walls. can we fix that?", then yes to the four parts of the
plan (walls and floors alone block a lamp; only the nearest lamps cast shadows; a free fix for the
rest; characters follow the same rule). Built on `feat/lamp-walls` (client only, `833708d`), merged
into the client deploy branch and pushed on 2026-12-29 (user, on the pictures: "yes, merge and push
it"); it goes out with the next zip. No server, wire,
collision or minimum client change. Pictures: `F:\Projects\terrain_sample_renders\lamp_walls_2026_12_28`.

## What was wrong
None of the 851 lamps cast a shadow, and only a shadow stops a light. Turning them all on had been
measured the same day: little to see, and 43 ms a frame in the inn on integrated graphics.

## What was built
- `scripts/zone/lamp_walls.gd` (`LampWalls`, a node of `world.tscn`). The 32 lamps nearest the
  camera cast shadows, and only of what is on a caster layer: each building's unseen boxes and its
  doors. Every other room lamp lights the indoor layer alone, so none reaches the street.
- **32, not the eight first planned:** 16 visibly changed the inn, 32 could not be told from 96.
  The shadow atlas is cut to hold exactly 32.
- **Bodies** (players, creatures, pets, townsfolk, corpses, bags) go on the indoor layer while they
  stand in a room, and throw no shadow there. The engine redraws a lamp's shadow whenever a shadow
  caster moves near it, wanted or not: 5.5 ms of render CPU for one body walking in the inn, 1.8 without.
- **The builder** (`tools/blender`): the unseen boxes now close the wall over doors and under
  windows and the round towers' walls, and `insides.json` lists each room's shape. The four
  cottages on the Stilts had never had wall boxes (the walls were built before the building's
  inside existed), so the sun came in there too.
- Doors carry an unseen board a little larger than the leaf, or light drew a line through the crack.
- The moon, which has no shadow, leaves the rooms alone; the airship's and rowboat's lamps too.

## Cost (night, 1600 by 900, GPU ms a frame, today and new)
| | RX 7800 XT | Integrated, shadows on | Integrated, as shipped |
|---|---|---|---|
| Inn common room | 2.0, 2.2 | 57, 69 | 57, 56 |
| Inn from the street | 1.7, 1.9 | 53, 62 | 53, 48 |
| Alley | 1.7, 1.9 | not measured | 56, 49 |

So integrated graphics runs with no lamp shadows (`budget = 0`) and gets the rest.

## Checked
`tools/check_lamp_walls.gd` (new, in `check_all.ps1`; five planted faults each caught; it is what
found the cottages). All 36 checks and 65 probes; `check_rooms.sh`, 75 buildings good. Every
`.solids.json` is unchanged, so nothing solid moved. Of what is drawn, only the cottages' wood grain
shifted.

## Left as it is
- On integrated graphics light still goes between rooms, and the forge's behind the smithy.
- The sky still lights a character indoors at full strength while the room gets a third, so their
  unlit side looks blue. Now plainer to see, since stray lamplight used to hide it. Built next:
  `session_2026_12_29_room_shade.md`.
- The harbour light and the keep's beacon are not held by walls, on purpose.
- Rebuilding the town (`feat/portal-pit` does) must run this branch's `build_coldrun.py`.
