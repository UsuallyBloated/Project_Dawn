# The coast and ocean: the Opus build plan (slices 1, 3 and 4)

**Status: planned 2026-12-15, nothing built.** The user: "Write the plan for the Opus only work
now, Then write the Fable work." The design is `docs/design/coast_and_ocean.md`; this is how to
build the parts that touch the server, the ground, the proofs and the exploit surface. The look
(swell, surf, the finished horizon) is Fable's: `docs/design/handoff_coast_look_fable.md`, after
Fable finishes the flying system.

**Waits on the user's nine decisions** (the design's section 8). This plan assumes every
recommended answer. Where a different answer changes the plan, the step says so in a line
starting **If decision N**.

## 0. Before starting

- **Worktrees:** a new branch `feat/coast` from the deploy tip (`fix/xp-leveling-overflow`) in
  both repos. The terrain worktrees (`F:\Projects\Project_Dawn-terrain`,
  `F:\Projects\server-terrain`) are free once `feat/coldrun` is merged (it is, since
  2026-12-14), so switch them to the new branch rather than making two more. Never switch the
  main checkouts' branch. `git add -N` new files at once.
- **After switching a client worktree to a branch that adds a `class_name`,** run
  `godot --headless --path . --import` before the checks (a stale class cache hung the stair
  check for 2.5 hours on 2026-12-14), then delete the two `docs/schedule_visualizer/*.png.import`
  files the import makes.
- **The obstacle export writes the deploy checkout by default:** always pass the server path
  explicitly (`-- <client data> <server data>/obstacles.bin`).
- **Baseline green first:** the server suite, fmt and clippy on `server-terrain`; `check_all.ps1
  -ServerRoot F:\Projects\server-terrain`, all 26.

## 1. Slice 1: the floor, the sea, the coast (the bulk of the work)

### 1.1 Move the floor to -60

The ground never goes below 0 today, in three places that must agree:
- `tools/author_terrain.gd` `height_at`: `return maxf(h, 0.0)` becomes a named `FLOOR_Y := -60.0`.
- `scenes/world.tscn`: the `Floor` StaticBody3D's transform y to -60 (`tools/export_terrain.gd`
  reads `floor_y` from it; `check_terrain_sight.gd` holds its layers).
- The server's `terrain.toml` `floor_y`, written by the export. `Terrain::ground` is
  `max(h, floor_y)`, so nothing on the server changes in code.

Then **re-read everything that leans on the floor being 0**: the fall step past the plate's edge
(A5's hold keeps bodies on the plate, so no body should ever stand on the floor), corpse and bag
placement at load, the GM fling and flight clamps, the roam map's flood, the author's paint and
report (`_flat_at` takes a level of 0 by default), the boot line text (`floor 0` becomes
`floor -60` in the runbooks' expected lines: `server_operations.md`, the R720 steps in
`CLAUDE.md`). **The land must not move:** re-author, re-export and compare every height inside the
basins against the current `terrain.toml` (a script: zero differences outside the sea's outline).

### 1.2 Reshape the south-west corner

In `data/zone_layout.gd` and `data/terrain_features.toml` (map coordinates, north up):
- **`ZoneLayout.SEAS`**, one entry: name ("the Sundered Bay", working name), level 0, an outline
  polygon that includes the bay and closes well past the plate's edge, and an `open_sea` polygon
  (section 1.6).
- **The walkable edge.** The sea is outside `BASINS` but must not be raised into mountains.
  `author_terrain.gd` `edge_distances` / `mountain_height`: a vertex inside a sea's outline is
  not mountain; the sea's own shaping sets its height. The shore between basin and sea is the
  coast. Keep headlands where the mountains come down to the water: the vale's west wall (the
  war camp's vale stays closed) and the barrow hills' south-west corner down to the plate's west
  edge, so **the sea meets the plate's edge only along the south edge and the west edge south of
  map z = -1200**.
- **A new feature kind, `[[sea]]`** in the author, applied after the rolling ground (as a lake
  is, so the shore is level): the beach from the waterline (about +1.5 m above sea level at the
  dune line down to 0) to wading depth (-1.3 m), shelving to swimming depth within 30 to 60 m of
  the shore, then a bay floor around -15 m, never deeper than -20 m inside the open sea line, and
  past it falling to -25 to -40 m toward the plate's edge. Noise on the bed so it is not a ramp.
  Rocky headlands: steep, faces into the water where the mountains meet it.
- **If decision 1 (the site) changes,** this section is redone for the new site; nothing else in
  the plan depends on where.
- **If decision 5 (depth) changes,** only the numbers here and the report's cap (1.7) move.
- **If decision 7 is "rocky cliffs with coves",** the beach becomes faces with small sand coves,
  and the shore report must find at least one way out of the water per 300 m of coast (a swimmer
  who cannot climb out must be able to swim to a cove).

### 1.3 The Mere Outflow (decision 2)

A `[[river]]` in both data files: from the Town Mere's south-west shore (map about (-140, -310),
level 4.0) to the bay (level 0), about 850 m, passing the Boar Thicket's south-east edge and
staying west of the south road. `River::check` today requires a river to **end** in still water
at its level; check that it accepts **starting** inside a lake (the mere) as well, and extend it
to accept ending in a sea. Grades within `RIVER_MAX_GRADE`, speed within `MAX_CURRENT`; the
author's river report (`_report_rivers`) must come back clean. No road crossing, so no bridge.
**If decision 2 is "no river,"** skip this section.

### 1.4 The sea as water, both sides

- **Server `world/water.rs`:** a `Sea { name, level, outline: Vec<[f32; 2]>, open_sea:
  Vec<[f32; 2]> }` (world coordinates), parsed from `[[sea]]` in `data/waters.toml`, refused at
  boot if a number is not finite or an outline has fewer than three points. `level_over`: rivers,
  then lakes, then seas (point in polygon, ground below the level). `in_open_sea(x, z)`.
  `describe` adds the seas to the `water` boot line.
- **Client `data/zone_layout.gd`:** `SEAS`, `water_level_over` and `float_height_over` taught the
  same order, `in_open_sea`.
- **Lockstep:** `tools/check_water_lockstep.gd` compares the seas (outline points, level, open
  sea polygon) between the two files after the map-to-world flip.
- **The closure tests:** `every_compiled_water_is_deep_somewhere_and_closed_at_its_edge` gets a
  sea twin: every sea is closed (ground at or over its level at the outline's edge) **everywhere
  inside the plate**, and open only where its outline leaves the plate. The author's
  `_report_water` does the same.

### 1.5 Draw it (a plain surface and a plain horizon)

`ZoneWater` lays a sea surface over every grid cell whose corner is below the sea's level and
inside its outline (as `_surface` does for a lake, from the outline instead of a circle), and
**one flat plane at sea level from the plate's edge out past the camera's far plane** (7 km),
with the existing water shader on the deep colour. Plain on purpose: Fable's handoff replaces
the horizon's look, adds the swell and the surf. The underwater wash and the surface from below
work unchanged. Nothing is planted under the sea (`ZoneLayout.inside` / the flora's water test
taught about seas).

### 1.6 The proofs (the exploit surface, test first)

All in `world/terrain_content.rs` unless named:
- **`nobody_walks_out_of_the_zone`:** today the walk from the town must reach none of the
  plate's three outer rows. The sea reaches them on purpose. Change: a reached outer-row cell is
  a failure **unless every reached outer-row cell is a sea cell** (inside a sea's outline, at
  swimming depth). Any outer-row cell reached on land fails as before. The reached share
  (45 to 56%) is re-measured and its window moved, with the reason in the comment.
- **`ways_out`'s walkers:** unchanged for land. A new test, **`nobody_swims_off_the_plate`**:
  from every sea cell beside the plate's edge, swimmers head outward and 45 degrees either side
  through the real movement step for 160 steps; none may ever be off the plate. Plant a fault
  (disable `hold_to_plate` in the swimming branch) and see it fail.
- **A gap in the mountains still fails:** the existing `a_gap_in_the_mountains_is_a_way_out`
  test keeps its corridor on land; add a second plant, a land corridor from the beach behind a
  headland to the plate's edge, and require the proof to see it.
- **`nobody_jumps_out_of_the_zone` / `nobody_climbs_out_of_the_zone`:** the same sea exception.
- **The roam map:** `roam_map_share` moves; the boot line's new number goes in the To-Do.
- **The walk soak:** no change needed (it builds its own grounds), but run it, and an hour of the
  `walk` and `mob_chase` targets in WSL on the branch before the ship.

### 1.7 The author's report

New lines in `report()`: the sea's depth inside the open sea line (FAIL past 20 m: a corpse must
be reachable with no skill), the open sea line's distance from every shore (FAIL under 300 m),
nothing that stands (a camp spawn, an NPC, a road, a stood rock) in the sea, the coast reached
by the walk from the town, every camp still reached. Renders for the user's eye from
`tools/shoot_zone.gd` (new viewpoints: the beach, the headland, the bay from the barrow hills,
the river mouth, under water on the bay floor).

### 1.8 Tests and checks for slice 1

Server: unit tests on `Sea` (point in polygon, the order rivers then lakes then seas, the open
sea test, refusal of a bad outline), the closure twin, the proofs above, an integration test
with a real client (walk down the beach into the sea, swim, dive to the bay floor, drown by the
numbers, the corpse on the bed). Client: `check_water_lockstep.gd`, `check_zone_scenery.gd`,
`check_zone_zfight.gd`, `check_standables.gd`, a new `tools/probe_sea.gd` (the body wades in,
floats, dives, the screen washes, the plain horizon is there). The whole suite, fmt, clippy,
all client checks against `server-terrain`. Rule A7 in `docs/reference/invariants.md` gains the
sea; A5 notes the sea's edge is the plate's hold.

## 2. Slice 3: fatigue in the open sea (decisions 3 and 4)

- **Server `tick/breath.rs`:** a swimmer whose position is in the open sea is **fatigued**: its
  air drains as if its head were under, whether it is or not, and refills only back inside the
  line (the air ledger, rule A8, is unchanged, so a relog keeps it). Enduring Breath
  (`breathes_water`) excuses the head-under drain and **not** the open-sea drain. A body that is
  both under and in the open sea drains once, not twice. Out of air, drowning's damage as today.
  GM flight is exempt (a dev tool); player flight is not built yet: note in the vehicles design
  that a flier over the open sea is fatigued too (WoW's rule).
- **Wire:** a trailing `fatigue: bool` on `ServerWorldMsg::BreathUpdate`. The client decoder
  ignores trailing bytes, so an old client still reads the air; the DLL is rebuilt either way.
  If slice 3 ships with slice 1 (recommended, one zip), it rides that ship's minimum-client
  raise; on its own it is a bump.
- **Client:** the breath bar reads the flag and says "Fatigue" instead of the air label;
  `Net` wires the extra argument by name, `check_wire_layer.gd` updated.
- **Tests:** unit (a swimmer at the surface in the open sea drains, refills inside the line,
  Enduring Breath does not save it, under and open drains once) and one end to end (a swimmer
  swims out past the line, is told fatigue, drowns by the numbers, and one who turns back
  refills). A planted fault each.
- **If decision 3 is "the hold alone,"** skip this slice: the plate's hold is the edge.
- **If decision 4 picks gentler numbers,** they become two constants (`FATIGUE_DRAIN_RATE`,
  `FATIGUE_DAMAGE`) beside drowning's, lockstep with nothing (the client only draws).

## 3. Slice 4: dressing

- **Ground paint** (`_write_paint`): sand, wet sand at the waterline, rock on the headlands;
  the mountains' rock paint stops at the sea's outline.
- **Scenery** in `ZoneDressing` / `ZoneLayout.ROCKS`: driftwood, beached boats, rocks along the
  headlands, a wreck on the bay floor (a set piece, standable where solid, rule A11). Prefer our
  Blender generators for natural shapes (`tools/blender/`). Nothing planted below the dune line.
  **If decision 9 adds beach wildlife now,** a roam region on the beach in `zone_roam.toml`
  (land creatures; the roam map keeps them out of swimming depth).
- **Then:** `tools/export_obstacles.gd` with the server path explicit, `check_standables`,
  `check_tor_climb`, `check_zone_zfight` (no coplanar faces: the z-fighting rule), the server
  suite on the new obstacle file.

## 4. Shipping

Slices 1, 3 and 4 in one zip and one redeploy (the user's word first, as always):
- The minimum client raised to **0.7.0** on both sides (rule L4: an old zip draws mountains where
  the server has sea), with the test that the compiled minimum is above the last build without the
  sea.
- No migration. **SQL check:** no character, bind or corpse should be saved inside the old
  mountains (nobody can stand there), but query the live database's positions against the sea's
  outline before the stop; if any is inside, the server's placement at login stands it clear.
- The boot line must read the new terrain and obstacle hashes, `floor -60`, and the `water` line
  with the sea and the Mere Outflow.
- The records: the To-Do entry, a session note, `systems_overview.md` once played, the tester
  README and checklist inside the zip, a playtest sheet (`coast_and_ocean_checklist.md`).

## 5. Exploit lens, as a checklist for the build

1. Nobody leaves the plate by sea (`nobody_swims_off_the_plate`, the hold).
2. A land route out behind a headland is still caught (the planted corridor).
3. Every corpse that can sink inside the open sea line is reachable with no skill (the 20 m cap
   in the report).
4. Fatigue is the server's alone; a modified client that hides the bar still drowns.
5. Land mobs stop at the shore and evade (C5): run the mob soak, and an integration test of a mob
   held at the waterline by a swimmer.
6. The floor move changes no height on land (the comparison script, zero differences).
7. The client's sea is drawn only (L2); the server's level is flat; the swell (Fable's) is capped.

## 6. Order and size

About two to three days: 1.1 and 1.6 first (the floor and the proofs, test first), then 1.2 to
1.5, the report and renders for the user's eye, then slice 3 (half a day), then slice 4. Stop
after the renders if the user wants changes before the rest is built.
