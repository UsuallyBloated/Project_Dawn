# 2026-12-20 and 21: the camps, dens and lairs

Step D of the art list (pieces 35 to 40), after the owner parked the Human ("Feet and hands look awful
lol. Lets move on to something else for now."). Built on `feat/camps` in both repos, local, not merged,
pushed or exported. Client worktree `F:\Projects\Project_Dawn-pieces` (tip after this note), server
worktree `F:\Projects\server-ship` (`68fa8fa`).

## What Astra made

- **The gnoll camps** (one set of parts for the raider camp and the war camp): three hide tents, Greth's
  great tent, eight stakes, totems, two lookouts, war banners, the wrecked wagon and its wheel, log seats,
  a cook pot, litter. Two rounds.
- **The dens**: the rats' burrows and sacks, the wolves' rocks, the bat cave, Sable's crag, Rotfang's
  rocks. Four rounds; the first were lumps because my brief forced the old solids, so Astra designed the
  rocks with their own solids. Three of them are caves a body walks into.
- **The bandit outpost**: a tall lookout with a ladder, two canvas tents, two lean-tos, a cookfire, a card
  table, a strongbox, the loot pile, a black flag with a broken wheel. Two rounds.
- **The Festering Mound and the Spider Copse**: the split swelling, lesser ones, corpse carts, warning
  posts, drowned trees; webs on poles, cocoons, egg sacs, drapes, and the Crawler's burrow. Two rounds
  (the second from pictures of the first standing in the game).

## How they stand in the game

- `LowPoly.add_solids` gives a big piece its own convex solids from `data/piece_solids.gd` (written by
  `tools/install_pieces.py` from Astra's solids), cut at 2.4 m so bodies walk under overhangs and caves.
- `ZoneDressing.lie` lays a tent along its slope; `add_flame` and `assets/materials/flame.gdshader` give
  the fires moving flames; smoke darkens at night.
- The outpost's palisade has six uneven gaps; the Mound stands on a patch of dead ground
  (`COLOR_SICK_GROUND`, the paint and surface maps repainted with `--paint-only`).
- **Found and fixed:** the Crawler's burrow faced north. `tools/probe_caves.gd` now walks it from the
  south, and it is turned (`PI`).
- The scenery check looked for the gnoll camps' own nodes, which no longer exist since every part of
  them is a model; it now looks for their models.

## Checks

- Obstacles: 44,273 prisms, hash `947a3fb798c4` (both repos).
- Minimum client **0.9.4** on both sides (`MIN_CLIENT_VERSION`, `CLIENT_VERSION`), with the test
  `the_compiled_minimum_is_above_the_last_build_with_the_old_camps`; the login test refuses 0.9.3.
- Server: fmt clean, 592 unit and 226 world tests and the rest green.
- Client: all 27 checks and all 46 probes green; `probe_caves` 0 failures.
- `docs/playtest_notes/camps_checklist.md` (22 rows) and the testers' rows 28x to 28z.

## Left

- The owner's word on merging, pushing and exporting. It needs a zip and a redeploy together (no
  migration, no SQL, no wire change). If the redeploy of `2c2af02` has not happened yet, one redeploy can
  carry both.
- Not placed: the stake-wall lashings (bodies walk between the stakes).
- Seen, not changed: the Great Tor's ledge tops read as white dashes from a distance (the sunlit tops seen
  edge-on); for its own rework with the landmarks.
