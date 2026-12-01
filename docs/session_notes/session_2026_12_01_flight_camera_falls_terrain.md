# Session 2026-12-01: the flight camera at speed, falls, and the terrain sample

## 1. The flight camera at 50 m/s and above

The user, flying on the `fb88546` zip: "The flying is smooth at 25 m/s but gets jittery and
the character model flickers at 50 m/s, 100 m/s, and when i hold ctrl while on 100 m/s." Then:
"go on the flight fix".

**What it was.** The camera's spring arm was hitting the flier's own body. Measured with a
headless probe, level flight 200 m over an empty floor with nothing else in the physics
space, the camera's distance from its pivot read on every rendered frame at 144 frames a
second:

| Arm | 25 m/s | 50 m/s | 100 m/s | 100 m/s + boost |
|---|---|---|---|---|
| The 0.3 m ball (shipped 11-30), camera level | 0% pulled in | 33%, to 0.33 m | 100%, to 0.68 m | 67%, to 2.07 m |
| The same, camera 20 degrees up | 0% | 33% | 67% | 0% |
| The camera's own shape (before 11-30), camera level | 33%, to 0.12 m | 100% | 100% | 67% |
| The ball, the body excluded from the arm | 0% | 0% | 0% | 0% |

So the fault is older than the ball of the town build; the ball moved where it shows (it
cleared 25 m/s and kept 50 and up).

**Why, as I read Godot's physics (the two measured facts above are what the fix rests on; the
reason is not checked in Godot's source):** flight moves the body every rendered frame by
setting its position; the physics space takes a kinematic body's new place only at its next
step; so the capsule the arm's cast meets trails the body by a physics step of travel (0.42 m
at 25 m/s, 0.83 m at 50, 1.67 m at 100). A cast that starts inside a shape ignores it. With a
0.4 m capsule and a 0.3 m ball the cast starts clear of the trailing capsule once the body is
0.7 m ahead of it, about 42 m/s, and then sweeps back into it.

**The fix.** One line in `scripts/player.gd` `_ready`: `spring_arm.add_excluded_object(get_rid())`.
The arm should never have read the body it rides.

**Held by** `tools/probe_flight_camera_arm.gd` (9 checks): eight flights (four speeds, two
pitches) with the camera at full length on every frame, and a wall 1.5 m behind a standing
body still pulling the camera in to 0.95 m. Green at the game's own pacing, at a fixed 60 and
at a fixed 144 frames a second; with the line removed five of the eight flight checks fail.
Also green: `probe_town.gd` (79 checks, the camera swung round every room),
`probe_flight_toggle.gd`, `probe_fly_reconciler.gd`, `probe_plate_edge.gd`, all 22 checks.

**Not shown:** whether any jitter is left at 100 m/s and above once the camera holds. The
reconciler's probe says no; the live link is the test (`gm_flight_checklist.md` section 11).

Client only; the next zip. Files: `scripts/player.gd`, `tools/probe_flight_camera_arm.gd`,
`docs/playtest_notes/gm_flight_checklist.md`, `docs/reference/commands.md`.

## 2. Falls: the user's direction, not built

"I would like falls to not include a guarantee kill at any distance if the character has
enough HP to survive the fall. Does this make sense?" Today `fall::damage` takes a share of
MAX HP (nothing to 2 m, 2.5% a metre, all of it at 42 m), so 42 m kills everyone. My reading,
put to the user: a fall does an amount set by its height alone, and a character with more hit
points than that lives. Proposed curve: `0.15 x (metres past the first 2) squared` (10 m is
10 points, 20 m is 49, 30 m is 118, 60 m is 505). Two searches found no published EverQuest
fall formula, so the curve is ours. Waits on the user's yes to the reading and the numbers.
Recorded in the To-Do under "Fall damage follow-ups", (c).

## 3. The terrain sample (cliffs, large rocks, water)

The user: "I would really like to see some more interesting terrain. some cliffs and large
rocks to break up the scenery for instance. I think you can tackle this." Their calls: a
sample first; new rock shapes from the Blender generator; "a range of heights up to 30m"; a
butte's top reached by a ramp; "lets give water a shot. This zone is our sample zone so it
will need one of every mechanic we will have in the game."

**Built on `feat/terrain-sample`** (client worktree `F:\Projects\Project_Dawn-terrain`, commit
`2ca2627`, local only). Nothing on the server yet.

**The limit that shapes it.** The ground is 10 m cells and a slope stops a walker past 60
degrees, so a cliff made of ground is a rise of more than 17.4 m between two grid rows:
ground cliffs here are 18 to 30 m, and lower rock is scenery.

**The author's three new shapes** (`tools/author_terrain.gd`, `data/terrain_features.toml`):
- `scarp`: a tilted block with a cliff along one edge (from, to, the high ground on the left
  of that direction; `height`, `vary` for the lip, `bend` for the line, `back` for the dip
  slope, `taper` for the ends). The step at the line is a true step, so the vertices either
  side differ by the whole height.
- `butte`: a flat top with faces all round, the outline wobbled, and one causeway along a
  compass bearing.
- `lake`: composed last, after the rolling ground: the bed, the banks up to a level shore
  (the water's level plus a freeboard), a blend back into the ground; ground more than
  `keep_above` over the shore is left alone.

**The sample**, in the north-east meadows (map x 550 to 1100, z 280 to 740): the Long Scar
(640,548 to 1100,572, 26 m, lip 21 to 31 m), Watch Rock (600,330, 22 m, causeway to the
north-east), Scar Tarn (890,478, level 29, depth 6), 25 crags (`ZoneLayout.ROCKS`).

**Water** (`scripts/zone/zone_water.gd`, `assets/materials/water.gdshader`,
`ZoneLayout.WATERS`): the surface is the square of every grid cell near the water with a
corner below its level, so it follows the shore the ground makes with no outline of its own
to keep in step. The shader reads the depth buffer: clear at the edge, the shallow colour,
then the deep one by 5 m; five ripple trains of unlike length so the highlights form no grid.
Flora and grass skip any point under water.

**Crags** (`tools/blender/gen_rocks.py` `build_crag`, six rows in `scenery_variants.toml`,
exported to `assets/models/scenery/crag/`): the boulder's fractured convex block at 7 to 19 m,
52 to 60 triangles. Stood by hand through `ZoneFlora._stand_rocks`, tinted down to the cliffs'
rock. `tools/check_zone_scenery.gd`'s per-cell variant cap skips kinds marked `stood`.

**Checked:** the author's report clean; `check_zone_scenery.gd` (25 ok) and
`check_zone_zfight.gd` (0 places) pass. Three render passes, looked at; four pictures sent to
the user (`F:\Projects\terrain_sample_renders\01..04`).

**Traps met:** the zone camera's look-at height is metres above the ground there, like the
eye's (my first pass aimed at the sky); a shot taken from inside a tree's crown is black;
`git mv -k` on an untracked file does nothing and reports success.

**Not done, waiting on the user's eye:** the server side (export the terrain and the
obstacles into a server worktree, run its tests: the compiled cliff, the pass, the perch, the
roam map), the minimum client, a checklist, the same treatment across the rest of the zone,
and swimming (its own design).

## 4. The look approved, and the sample's server side

The user: "all 4 sample renders look great! nice work."

- Server worktree `F:\Projects\server-terrain` on `feat/terrain-sample` (from `5847ba2`),
  local only. `export_terrain.gd` and `export_obstacles.gd`, each given the worktree's path
  (their defaults are the deploy checkout): terrain hash `760eb831ad54`; 45547 prisms (30553
  walk, 32921 sight), hash `e0070624c2e7`. The client branch carries the same obstacle bytes.
- `cargo test --locked -p projectdawn-server` there: 512 unit, 210 world, the auth,
  persistence, ledger and migration tests, none failed, no test changed.
- `check_all.ps1 -ServerRoot F:\Projects\server-terrain`: all 22 pass. (Given to PowerShell
  directly; through bash the backslashes of the path were eaten.)
- **Found:** the tarn's bed is ordinary ground to the server, so wanderers and players walk
  the lake under its surface. The tarn waits for the server's water model.
- **Open (user):** the rest of the zone next, or the swimming design first; and the falls
  reading.

## 5. The fall rule built

The user: "yes to the fall rule". Server `ba95f09` on the deploy branch, pushed. Server only.

- `world/fall.rs`: `damage(drop)` is `FALL_DAMAGE_PER_M2` (0.15) times the square of the
  metres past `SAFE_DROP`, at least a point once it hurts. `LETHAL_DROP` and the `max_hp`
  argument are gone. `tick/movement.rs` calls it with the drop alone.
- `world/fuzzing.rs`: the walk soak's own `landing_cost` restated to the new rule (written
  out, not called from `fall`).
- Tests moved with it (`tests/world/falls.rs`, `flight.rs`): the level 1 walkers of the fall
  tests would no longer survive their old drops (30 m is 118 points; they have 28), so the
  mid-air quit uses a 15.5 m ledge (27 points), the flings 12 m (15 points), the plate-edge
  fall a 14 m shelf (22 points), and the death a 50 m ledge (346 points). The first test is
  renamed `a_walk_off_a_ten_metre_ledge_costs_what_ten_metres_cost` (rule A5 names it).
- Checked: a planted `0.30` fails the unit test and the walk soak; `cargo fmt --check` and
  `clippy -D warnings` clean; 512 unit and 210 world tests green.
- Records: the fall design's header note, rule A5's wording, the systems overview's Falls
  sentence, `fall_damage_by_height_checklist.md` (12 rows).

**What it changes in play:** a tough character can jump off any cliff in the zone and live.
A cliff is a way down and a way out of a fight, never a way up; a mob that cannot reach its
target takes no damage while it tries (the evade rule).

## 6. The swimming design

The user: "design swimming first". `docs/design/water_and_swimming.md`: what EverQuest and
WoW do (and what no source reached says: EverQuest's air and drowning numbers, anything on
Star Wars Galaxies), what exists, the design, an eleven-point exploit ledger, three slices,
nine decisions. Nothing built.

Research trail: the Project 1999 wiki refuses automated readers (read only through search
summaries); Allakhazam's EQ Swimming page gave the shape without numbers; warcraft.wiki.gg
gave WoW's numbers (67% of run speed; 60 seconds of air in the original game; a mob that
cannot swim evades at the shore); the SWG wiki page refused the reader and a search found
nothing.

## 7. Swimming, slice 1, built

The user: "yes to all" (the nine decisions, each as recommended). Built on
`feat/terrain-sample` in both worktrees, after merging the deploy branches in (the fall rule,
the flight camera): server `50cad77`, client `7e626ca` and `6db0268`. Local only.

**Server** (`F:\Projects\server-terrain`): `data/waters.toml`, `world/water.rs`
(`Waters`, `level_over`, `float_height`, the four constants), `Terrain::with_waters` /
`water_level` / `float_height` (the compiled ground carries the compiled waters);
`PerConnection.swimming`; the Move handler's swimmer arm and the Sit refusal;
`tick/movement.rs`: `run_speed`, the swimming branch, the water catch in the falling branch,
the float on walking into swimming depth; `Entity::step_on`'s water rule (a land mob refused,
a pet carried); `RoamMap::build` leaving swimming depth out; `terrain_content.rs`'s walk
reading water as a road; a `still water` log line at boot.

**Client** (`F:\Projects\Project_Dawn-terrain`): `player.gd` (`is_swimming`,
`_swim_step`, swim-where-you-look, the depth blended to the server's, the sit refusal);
`ZoneWater`'s wash under a surface; `ZoneLayout.FLOAT_DRAFT`, `float_height_over`;
`check_water_lockstep.gd`, five constant pairs; the author's `_report_water` and
`_swum_heights`; `probe_swimming.gd`; rule A7; `terrain_and_swimming_checklist.md` (31 rows).

**What the client probe caught in my first cut:** the body followed the lake's bed down
(the floor snap of `move_and_slide`) instead of floating, and could not climb out (its
capsule met the bank while a clamp held it down). The swim step is now position by position,
as the server's is.

**What the auto-mode classifier caught:** a planted-fault command of mine ended in
`git checkout -- data/zone_layout.gd`, which would have thrown away uncommitted work in that
file. Planted faults now run only on a committed tree and are reverted by the reverse edit.

**Checked:** server fmt and clippy clean, 523 unit and 211 world tests; planted faults (no
clamp, a mob in swimming depth, any water catching a fall) each caught; all 23 client checks
against the server branch; `probe_swimming` 12, `probe_flight_toggle` 27,
`probe_fly_reconciler` 26, `probe_flight_camera_arm` 9, `probe_plate_edge` 9, `probe_town`
79; the author's report clean with its water section; one render from under the tarn's
surface looked at (the wash shows; the surface is not drawn from below).

**To ship:** raise the minimum client on both sides, merge both branches into the deploy
branches, export, redeploy; then the checklist.
