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

## 8. The broken ground carried across the rest of the zone

The user, after swimming slice 1: "excellent. lets keep building". Taken as: no ship yet, the
cliffs and rocks across the rest of the zone first. Built on `feat/terrain-sample` in both
repos (client `9dfe126`, server `de219a8`), local, nothing pushed, merged, exported or
deployed.

**How it was laid out.** A survey of the whole composed ground at 100 m and of six candidate
areas at 25 m (`tools/survey_ground.gd`); rules set before placing anything: ground cliffs of
18 to 30 m (the user's range), none within 450 m of the town (a level 1 dies of a fall from
about 16 m, so the newcomers' ring gets rocks and no cliffs), none on a camp's own ground, no
road crossed.

**Ground** (`data/terrain_features.toml`, map coordinates):

| Piece | Where | What |
|---|---|---|
| The Giant's Steps | (-1180, 600) to (-851, 496) | two scarps one behind the other, 18 to 26 m, facing south-west over the barrow track |
| The Anvil | (-830, -520) | a butte 25 m high, a top about 100 m across, causeway on the south-west |
| The Barrow Scar | (-1205, -650) to (-1170, -330) | a bench on the western hills' flank, 20 to 28 m, facing east |
| The Sour Shelf | (760, -840) to (330, -885) | 18 to 24 m, facing north to the Festering Mound |
| The Greywood Stair | (-1090, 1215) to (-690, 1330) | 19 to 27 m, in the western wood, facing south-east |
| The Crow's Stack | (800, 1270) | a butte 28 m high in the eastern wood, causeway on the north |

**Rocks** (`ZoneLayout.ROCKS`, 25 to 199): the feet and lips of the new cliffs, the foot of
the Wraith Gate cliff, both feet of the ridge with the pass's mouths flanked, tors and standing
stones across the open country (three near the town), and the three road doors.

**Tools written for it.**
- The terrain author's report has a **rocks section**: FAIL on a rock outside the edge, in the
  town, on a road, on a camp's spawn ground or an NPC, in a set piece's clearing or in
  swimming water. Its first run caught four rocks outside the edge beside the north and east
  doors (the basin outline rounds its corners) and, later, the ridge-crest rocks.
- `tools/suggest_cliff_rocks.gd`: finds a cliff's foot on the composed ground and prints
  `ROCKS` rows for a named scarp or butte, for any line, and says where the mountains' foot is
  along a bearing. The first version stood each rock 1.5 m INTO the face, where the ground is
  already 3 to 12 m up: every rock would have hung in the air on its low side. Caught before
  any render by reading what the rule does on a 60 m face; rocks now stand on the low ground
  a metre out from the foot, their backs in the face.
- `SceneryModels.footprint_radius` and a clearing per stood rock in the scatter's block grid:
  nothing is planted inside a rock (in the Greywood a crag's footprint would hold one to
  three trees).

**Corrected.** The crag models are 4.5 to 14 m high at scale 1 (measured from the meshes), not
the "7 to 19 m" written in the sample's comments and notes; the Meadow Tor's tallest is about
17 m, not 28. The comments in `zone_layout.gd` and `zone_flora.gd` say so now, and two
landmark tors (the Gnoll Teeth, the Crown) were scaled up so their spires reach about 30 m.

**One rule kept strict.** Ten small rocks were first set on the ridge's crest; the scenery
check failed them ("nothing is planted outside the edge"), since the ridge's face and crest
are outside the walkable edge. They were taken out and the report's rule left as "inside the
edge", the same as the scenery check's.

**Looked at.** 24 renders in two passes (`F:\Projects\terrain_sample_renders\rollout_pass_1`
and `rollout_pass_2`): each new piece from where a traveller meets it, and close-ups of the
feet to see that no rock floats or sinks. They sit on the ground.

**Verified.** The author's report clean (every camp spawn on a floor and walked to, the roads
as before, the mountains and the ridge's crest unreached, the tarn closed). Server: no code
and no test changed, the suite green on the new ground (523 unit, 211 world), fmt clean.
Client: all 23 checks against the server branch; the town (79), swimming (12), obstacle walk
(12), plate edge (9) and flight camera (9) probes.

**Hashes for the boot line, when it ships:** `terrain=400x400 cells of 10 m, floor 0, hash
aa24e556d127`; `obstacles=45420 prisms (30570 walk, 32794 sight), hash 9e5b8d857cba`.

**Not done.** The minimum client is not raised and nothing is merged (the user's word); the
mountains' foot away from the doors is still one unbroken cliff; nobody has walked the new
ground.

## 9. Swimming, slice 2: air, drowning and the Swimming skill

Built on `feat/swimming-air` in both repos (server `e12e433`, client `af5164d`), branched
from `feat/terrain-sample` so the terrain and slice 1 can ship without it. Local, nothing
pushed, merged, exported or deployed. `docs/design/water_and_swimming.md` has an "As built:
slice 2" section; the checklist is `swimming_air_checklist.md` (26 rows) on the client branch.

**Wire PD_W0033** (a bump, the DLL rebuilt from the branch): `BreathUpdate` appended to the
server's messages, `SkillKind::Utility` appended, a trailing `utility` list on the skill
snapshot. No migration.

**Server.**
- `tick/breath.rs`, a step after the movement step. Head under (feet more than 0.3 m below
  the floating height): a second of air a second. Head out: back ten times as fast. 30 s with
  no skill, 90 s at 200. Out of air: 10 damage two seconds later, then double every two
  seconds until the body breathes or dies. The dead hold no breath.
- The Swimming skill as the first of a fourth skill kind (utility): cap `5 x level + 5`, at
  most 200, every class; Trolls and Kel`varath start at 5; one roll per six seconds of
  swimming that moved the body; 35% to 70% of run speed.
- Leaving: an in-memory ledger by character gives a returning body the air, the drowning
  step and the clock it left with; a body saved in the water comes back at its depth.

**Client.** The breath bar under the cast bar; `UtilitySkills` (a fourth tracker autoload),
an "Other Skills" group in the character window, the chat's skill-up line; the body's swim
speed from the skill; `Net` wiring the two new signals by name.

**A wrong note corrected.** Slice 1's notes said corpses and dropped bags float until slice 2
sinks them. They never did: the height model puts both on the ground under the body, and
under water the ground is the bed. Found by reading the death sweep before writing code to
"sink" them. The To-Do and the design say so now, and a test holds it.

**A planted fault that taught something.** Eight faults were planted in the committed server
code, one at a time. Seven were caught. The eighth removed the branch that gave a dead body
its air back, and no test noticed: `head_under` is already false for the dead, so the branch
did nothing a second rule did not do. The branch was deleted and the test rewritten to hold
the guard that is left (with it removed, two tests fail).

**A test that failed for the right reason.** The drowning test first held the first hit to
between 30 and 36 seconds by the clock; under the whole suite it came at 39.7 s. The server
counts its own ticks, so a loaded machine makes air last longer by the clock, never shorter.
The test now holds the least times only (air never runs out sooner than it should) and waits
generously.

**Verified.** Server: 533 unit and 215 world tests, fmt and clippy clean. Client: all 23
checks against the server branch; `probe_breath_bar.gd` (19), `probe_swimming.gd` (13, with
the skilled speed), the window geometry fixture re-recorded and green (149), the cast bar,
group levels, flight and town probes. The breath bar was looked at in three states
(`F:\Projects\terrain_sample_renders\breath_bar`).

**Calls made in the build, the user's to overrule.** The first drowning hit is two seconds
after the air runs out. The racial start is `race_stats.md`'s +5; `utility_passive.md` says
+50 for Kel`varath. The air is remembered in memory, not in the database.

**Not built.** A charmed mob handed back at the nearest shore; water in the walk soak;
Enduring Breath; a swimming pose for other players.

## 10. Found on the way: Quit Game is an instant exit from a fight

Checking what happens when a diver quits, I read how the server judges a leave. A clean
`Disconnect` reaps the body at once, and the Options menu's Quit Game sends one; only a body
in mid-air is made to linger. So Quit Game (or a modified client's `Disconnect` at any
moment) takes a body out of a fight at once, saved alive. The camp design of 2026-06-20 made
it so on purpose ("Completion is client-driven"), because a finished `/camp` needed a way to
exit; rule S3 holds only the unclean drop. For drowning the new air ledger means it gains
nothing. For a fight it is a way out. Filed as its own To-Do entry under Security with a
proposed rule (a `Disconnect` is clean only after a camp that ran its full time on the
server's clock). Not built: it changes how Quit Game behaves for every tester, so it waits
on the user's go.

## 11. The user's three answers

To the three questions that closed the last round: "1. we arent dont yet 2. no, quit game
works as intended right now 3. +25".

1. **Nothing ships yet.** The terrain, swimming and air stay on their side branches, local.
2. **Quit Game stays as it is.** The entry under Security is closed by the user's decision;
   nothing was built and nothing changes.
3. **A Kel`varath is born with 25 Swimming** (the two documents said 5 and 50; both say 25
   now). A Troll keeps 5. Built on `feat/swimming-air` in both repos (server `36e56ad`,
   client `588c9e0`).

The level 1 cap is 10, so the start stands above the cap of a Kel`varath's first four
levels. Nothing lowers a score: the character window shows the cap as no less than the start
(25 / 25), and the server's roll adds to it only from level 5, where the level's cap (30)
passes it. From birth that is 38 seconds of air against 30 and 39% of run speed against 35%.
Tests: the unit test on the start; a new one in which 2,000 rolls at level 1 and at level 4
add nothing and level 5 trains to 30 and no further; a Kel`varath beside the Troll in the
end-to-end snapshot test; the breath bar probe's Kel`varath rows; two lockstep pairs in place
of one.

## 12. The walk soak swims, and what it found

The soak (random walks through the real movement step, every tick held to the rules of where
a body may be) had no water in its grounds. It has now (server `e3f3bb2`, `ae86dd6`):

- **Water:** half the grounds lie partly under one still water, a level over all the ground
  lower than it with no edge but its own shores (a real lake is closed by its banks, and the
  server's own test holds every compiled water to that). The level is a depth over the lowest
  ground (wading depth, swimming depth too shallow to catch a fall, deep) or part of the way
  up the ground's relief.
- **Shores:** a seventh ground shape, an even bank from side to side at 6, 14, 24, 42 or 56
  degrees, and half the watered walks begin at the water's edge. Left to chance one walk in a
  hundred crossed a shore.
- **Input:** a Move carries a dive or a rise some of the time; the body has a Swimming skill
  of 0, 60 or 200 and may begin short of air (a walk is twelve seconds, a breath thirty).
- **Rules, written out again in the soak and not read from the server's constants:** in the
  water a body stays between the bed and the floating height, goes no further than its
  skill's share of a run in any direction, is turned by solids and held by faces as on land,
  leaves only onto ground a walker could step onto, and a stroke hurts nobody; a fall is
  caught by water two metres deep or more, where it met the water and for nothing, and by
  nothing shallower; the handler keeps a vertical only from a body in the water; and the
  breath step, run after the movement step as a real tick runs it, is held to the walk's own
  book of the air and the drowning.

**Its first runs failed, twice, on real faults, both in the falling branch:**

1. **A body let go under the surface of deep water was carried up to the floating height in
   one tick** (13 m in the soak's walk). The catch set every caught body at the floating
   height, which is right for one falling from above and wrong for one already under: a GM
   flung, or let go out of flight, down there. It is now in the water where it is. GM only.
2. **A body that came down on the bed of water too shallow to catch it** (between 1.3 and
   2 m deep) **was not counted as in the water until the next tick**, so for the tick it
   landed its air came back instead of going and the drowning's count started over. It is in
   the water from the tick it lands. Nobody could repeat it without climbing out and falling
   in again.

A third failure was my own rule (a swimmer's climb measured on the body, which also rises by
its stroke, instead of on the ground); corrected in the soak.

Each fix has a named test in `tick/movement.rs`
(`a_body_let_go_under_deep_water_stays_at_its_depth`,
`a_body_landed_on_a_shallow_bed_is_in_the_water_at_once`). The soak is four thousand walks
now (850,000 ticks, seven seconds) so the walking rules are exercised as much as before, and
takes more on request (`PD_SOAK_WALKS`). **200,000 walks (about 42 million ticks) ran clean.
Sixteen faults planted one at a time were each caught:** no ceiling on a swimmer, a swimmer
twice as fast, rising three times as fast, through solids, up any face, half a metre counted
as no rise, a walker left on the bed in swimming depth, water one metre deep catching a fall,
no water catching one, the two fixes each reverted, the handler keeping anyone's vertical,
air at half speed, air back under water, a head a metre under still breathing, and drowning
that does not double.

Not run: the coverage-guided hour in WSL. The corpus there was made for the old byte layout,
so it starts over.

## 13. A charm that ends in the water

The last unbuilt piece of the swimming design (server `28599b6`). A charmed mob is a pet, and
a pet swims with its owner. When the charm ended out in a lake the mob it became stood in the
water, held by its own rule (a land mob's step into swimming depth is refused), evaded for
eight seconds and warped home.

A land creature that finds itself in swimming depth is now set down, before it takes a step,
on the first ground out of swimming depth on the straight line to its home, placed as every
body is placed (clear of solids, on the ground). From there it is an ordinary land mob: it
comes for the swimmer as far as the water lets it and evades at the shore. The rule lives in
the mob's own step (`Entity::step_on`), so it holds however the charm ended (expiry, the
charmer leaving, porting or taking a new pet) with no change to those four paths. A pet is
left where it swims; a mob whose home is under water too (none is) has nowhere to go and is
held as before.

Exploit lens: the mob is moved only toward its own home and only as far as the water's edge,
so it is no way to carry a mob anywhere; it takes no damage from the water once it cannot
reach its target (the standing evade rule); a charm ending in the water gains the charmer
nothing a swim did not already give.

Test: `a_land_mob_found_in_swimming_depth_is_set_down_ashore`, failing with the rule removed.
The air sheet has three rows for it (31 in all).

**State at the end of the round:** `feat/swimming-air` at server `28599b6`, client `6ff47f3`
(537 unit and 215 world tests, fmt and clippy clean, all 23 client checks green against it);
`feat/terrain-sample` unchanged (server `de219a8`, client `9dfe126`); all local, nothing
pushed, merged, exported or deployed.
