# Session 2026-12-09: the swimmer's glide, the surface from below, and the pose relay designed

The user, in the morning: "We are using another session to work on the animations. I would like
you to be working on where we left off with mechanics coding. Terrain, swimming and air will be
your task." Then, on the plan (glide and dive key, the surface from below, the pose design
written up): "sounds great. go ahead!" Midway the session moved from Fable to Opus ("please be
sure nothing is lost in translation"); everything below is in the repo.

The animation session works in `F:\Projects\Project_Dawn-anim` (`feat/gnome-animation`) and
commits records to the client deploy branch; this session does not touch either.

## 0. The branches checked first

Server `feat/swimming-air` (`28599b6`, `F:\Projects\server-terrain`): 0 behind the deploy
branch, carries the fall rule `ba95f09`; 537 unit and 215 world tests green. Client
`feat/swimming-air` (`6ff47f3`, `F:\Projects\Project_Dawn-terrain`): 20 behind the deploy
branch (records only), carries the flight camera fix `7462b6d`, merges with it cleanly; all 23
checks green against `server-terrain`.

## 1. The glide and the dive key (client `a7d2ed5`, `ab18954`, `af37edb`)

- `scripts/swim_glide.gd` (new): the swimmer's ease, `FlyGlide`'s closed-form math at rates of
  its own: `ACCEL_RATE` 6 (95% in 0.5 s), `STOP_RATE` 3.5 (a stop drifts speed / 3.5 m: 0.5 m at
  35% of a run, 1.0 m at 70%). `plan` caps the Move at length 1; `carry_over` cuts a velocity to
  the swim speed. `FlyGlide.advance` / `plan` / `rate_for` take the two rates as optional
  arguments (default the flight's), so flight is unchanged (its probes green).
- `scripts/player.gd`: `_swim_vel`; the swim branch cuts it to the swim speed, plans the Move
  from it, advances it by the frame, and `_swim_step` takes the frame's displacement (it took
  `velocity * delta`). Entering the water keeps the horizontal way (no stall at the waterline);
  leaving zeroes it; way into a face, the bed or the surface is spent; death, takeoff and a
  teleport end it. `_move_dir` keeps the last planned direction for the probe.
- The down key: the `fly_down` action (Shift) dives in water whatever the camera does; Space
  rises; together they cancel; while swimming it also stops a cast. The keybind row reads
  "Swim / Fly Down" (`autoloads/settings.gd`); the window geometry fixture re-recorded for that
  row alone.
- No server change: the server already carries a swimmer by the length of the direction sent,
  clamped to 1 (`handlers.rs`, the `conn.swimming` branch of Move).
- `tools/probe_swimming.gd`: 22 checks (was 13). New: gathering way, the drift, a run carried in
  goes on at exactly a swimmer's speed, the down key, the two keys cancelling, a model server
  swimming the body's own Moves (0.4 mm apart over 60 ticks), the pure replay (0.2 mm over 84
  ticks), no Move longer than 1, the cut. Five planted faults, each caught (the fifth, the cut
  removed, passed at first; the check now holds the fastest speed afloat too).

## 2. The surface from below (client `792b0f2`)

`assets/materials/water.gdshader` draws both faces (`cull_disabled`); the back face is a
bright window of sky within about 49 degrees of straight up (still water's window) and a dark
mirror round it, the ripples moving the rim, all as emission times `under_light`.
`scripts/zone/zone_water.gd` sets `under_light` from `TimeOfDay.night_factor()` (1 by day,
`UNDER_NIGHT_LIGHT` 0.12 at night) while the camera is under a surface. Looked at in renders by
day, at night and from above (`tools/shoot_zone.gd` with custom viewpoints at Scar Tarn,
world 890, -478); from above it is unchanged.

## 3. Records on the branch (`ffd6e3f`)

`swimming_air_checklist.md` section 6 (13 rows; regression is now section 7); the tester README
says you can swim (Space up, Shift down) and drops "no swimming"; `commands.md` has the swim
keys and the probe's new checks.

## 4. The pose relay designed (`docs/design/pose_relay.md`)

Five decisions wait on the user. Researched: EQEmu's `OP_SpawnAppearance`
(`AppearanceType::Animation` 14; 100 standing, 105 looting, 110 sitting, 111 crouching, 115
lying, feign death included), relayed to the zone and re-sent on zone-in for anyone not
standing. Ours differs: the pose comes from the server's state, never the client's word.
Found while reading: a player's `Position.vel` is always zero on the wire.

## 5. The pose relay built (afternoon, Opus 5.5)

The user: "yes to all five, go ahead and build the pose relay." Built on `feat/swimming-air`
in both repos, local: server `804a6b8`, client `cb14868`. The design's section 9 has what the
build settled.

- **Server:** `PerConnection::pose()` and `pose_due()`, `tick/pose_relay.rs` (after regen,
  before the position fan), the newcomer rule inside `send_entity_spawn`, the crouch flag read
  in the Move handler, `buffs::is_feigning`. Wire: `PlayerPose` and `Pose` appended, `Move`'s
  trailing `crouching`; the DLL's `player_pose` signal and a five-argument `send_move`.
- **Client:** `Net.world_player_pose`, `RemotePlayerManager` to `RemotePlayer.set_pose`,
  `scripts/pose_capsule.gd`, the own body's `own_pose()` / `_draw_own_pose()`, the crouch on
  every Move, `check_wire_layer.gd`.
- **Tests:** two unit and four end to end on the server, each failing with its rule removed
  (six planted faults; the interval was at first held only by the unit test, so the burst in
  the end-to-end test was slowed to one intent a tick, and now catches it too); 539 unit and
  219 world tests, fmt and clippy clean. `tools/probe_pose_relay.gd` (21 checks, two planted
  faults); all 23 checks and all 37 probes against `server-terrain`.
- **Two traps met, both in tests:** the harness's `pump_both_for` fails on a client that has
  already sent its Disconnect (each test's teardown pumps the clients one by one, as the others
  do), and a watcher that sends nothing for ten seconds is reaped by the server (the swimming
  test beats its heart while it watches). In the probe, a hop timed in frames ran short
  headless, where frames outrun real time; it is timed by the clock.
- **Records on the branch:** rule A9 in `invariants.md`, the probe row in `commands.md`,
  `pose_relay_checklist.md` (two seats, 24 rows).

## 6. The mountains' foot broken up (client `0e1ad07`, server `6d54d45`)

The user, asked what was next for terrain: "This all sounds great. Go ahead." (in order: the
mountains' foot, a river design, bigger rocks at the Wraith Gate, a fuzz hour). On
`feat/terrain-sample`'s descendant `feat/swimming-air`, local.

- **Ground** (`tools/author_terrain.gd`, `[[mountains]]` in `data/terrain_features.toml`): the
  cliff at the zone's edge varies along its length (`cliff_height` 55 m, `cliff_vary` 45%
  either way, buttresses `buttress_height` 20 m), so the foot runs about 30 to 85 m; scree
  aprons up to 20 m in stretches, carried under the cliff and falling away inside the edge over
  70 m, none within 150 m of a road's door. The first `guard_depth` 10 m past the edge still
  rise 30 m whatever the noise, so every triangle across the edge stays a face.
- **Rocks:** at 10 m cells the ground's variation alone read as too subtle in the renders;
  clusters of large crags did the work. `tools/suggest_cliff_rocks.gd` gained a foot mode that
  walks every basin's edge and writes 546 rocks between the `FOOT_BEGIN` and `FOOT_END` markers
  in `ZoneLayout.ROCKS`, leaving out every rock the author's report would fail. I carried it all
  the way round rather than sending a sample first.
- **Check:** `check_zone_scenery.gd` held every hand-placed rock to the scatter's 1.5 m sink, and
  planted order is by bucket, not by row; it now matches each rock to its row by position and
  holds it to its own declared sink (a rock with no row fails).
- Server: `terrain.toml` hash `eb112b5511cc`, obstacles 44,716 prisms, hash `709ebfead2d7`.
  The author's report is clean (nothing outside the edge walked to); the server suite (539 unit,
  219 world: nobody walks out, no pocket) and all 23 checks and 37 probes green.
- Renders: `F:\Projects\terrain_sample_renders\mountain_foot\before` and `\after` (custom_2 to
  custom_6, the same viewpoints).
- Sheet: `terrain_and_swimming_checklist.md` section 8.

## 7. Bigger rocks along the Wraith Gate cliff (client `5ee4929`, `a674154`; server `3a2347a`)

The 60 m wall read as flat facets with a few life-size crags at its foot. The foot rows in
`ZoneLayout.ROCKS` are now 26 crags at scale 2.0 to 3.2 in clusters, standing out from the face
by their own width, plus the four on the lip. Obstacles 44,728 prisms, hash `10ee8623f3e9` (the
terrain unchanged). Report clean, server suite and all 23 checks green. Renders:
`F:\Projects\terrain_sample_renders\wraith_gate\d_wraith_gate.png` and `custom_3.png`. Two rows
in the sheet's section 8.

## 8. The river designed (`docs/design/rivers_and_currents.md`)

Seven decisions wait on the user. Researched, with most wikis refusing automated readers:
GW2's Janthir Wilds rivers carry a player who falls in (a forum thread; a reply found them
"more annoying than fun" around fishing); Minecraft's flowing water pushes players and mobs
alike at about 1.39 m/s and not a creative flier; WoW's swimming page has no current; nothing
confirmed for EverQuest, and EQEmu's water regions carry no flow. Surveyed the candidate
ground east of Scar Tarn: about 23 to 33 m against the tarn's 29 m level, room for a gentle
stream only. Exploit points the design closes: a river as a road faster than running, the
current as an AFK Swimming farm, a fall as a clamp, a trap a fresh swimmer cannot leave.

## 9. The river built (server `b701903`, client `74a079e`)

The user: "All 7 sound great. Go ahead." Both slices together. The Coldrun runs about 390 m
from a spring at the eastern range's foot into a new lake, Coldrun Mere; the design's "into
Scar Tarn, about 600 m" did not survive the survey (the tarn sits in a hollow with lower ground
east of it, and the walkable ground ends sooner). Data: `[[river]]` in the server's
`waters.toml` (points with level and speed), `ZoneLayout.RIVERS` on the client, the author's
`[[river]]` in `terrain_features.toml` (with per-point depths: the ford 0.9 m, the chute's pool
3 m). Found while building:

- A reach of 1.5 half widths left 46 bank points open; 2.25 closes every one (`RIVER_REACH`,
  both sides, a lockstep pair).
- Where the river meets the mere both claimed the water: the river decides within its reach,
  the lake's surface and its edge check skip it.
- The ground allows a 3.2 m drop at most there, which is no face at 10 m cells, so there is a
  chute, not a fall; rule A holds on it, so it is swum up as well as down.
- Training: a roll needs a stroke of the body's own, the drift taken off.
- The soak's first run with rivers failed its own rule that a step into water never lifts the
  body: upstream the surface stands higher, so it now allows exactly that rise.

Tests: six unit tests on the river, three on the swimming step, one end to end (its drift is a
rate against elapsed time, since the fuzz load made a fixed distance flaky); `probe_river.gd`;
three planted faults (no drift; the drift training; the client body with no current) each
caught; the soak alone does not catch a current that carries nobody (it bounds the drift from
above). Suite 547 unit and 220 world, fmt and clippy clean, all 23 checks and 38 probes green.
Renders: `F:\Projects\terrain_sample_renders\river_v2` (`spring`, `from_above`, `ford`,
`chute_into_mere`). Checklist section 9, rule A10, the design's section 9.

## 10. The fuzz hour

WSL, on server `3a2347a` (before the river), an hour each: `walk` 12.6 million walks,
`handle_arbitrary` 13.5 million messages, `decode_and_handle` 19.7 million. No crash, timeout
or out-of-memory.

## 11. The second fuzz hour, the foam handoff, standing on scenery designed

The user: "go ahead with 1 then 3. Please write the plan for 2 and i will pass it to a Fable
session." The walk fuzz on `b701903` stopped after 44 s on a soak rule: a body far off a 2 m
random plate walked across the edge of a random river's reach where the river stood 2 m over the
floor (a wall of water) and was set afloat 0.7 m up. The zone cannot have such an edge (the
compiled waters are held closed), so the soak now reads the surface at each end of the step
whatever the ground and counts a step in across an open edge without judging its lift (server
`d26ce3b`); the crash input passes and is in the corpus; the hour reran, clean (19.5 million
walks). Foam:
`docs/design/handoff_river_foam.md`. Standing on scenery: `docs/design/standing_on_scenery.md`,
seven decisions for the user.

## 12. Standing on scenery built (server `ec8f09c`, `fa5af01`, `915063f`; client `a2465f9`)

The user: "yes to all seven, go ahead and build it". Slices 1 and 2 together, on
`feat/swimming-air`, local, no wire change, no migration; the design's section 9 has the
as-built detail. The server: obstacle file version 2 with a standable flag; a body's span
(feet, and a 0.5 m step on foot) decides what meets it; the floor is the higher of the ground
and a standable top within the step; a top over the head is a ceiling, over the body's whole
radius; the jump is simulated (7 m/s, the exact parabola, 1.225 m) and taken only from a
footing; mobs and pets step and walk under the same way and never jump. The old per-tick fall
step lost 0.17 m off a jump's top, so the integrator is now exact. The client mirrors the rule
(`check_obstacle_rule.gd` replays step, top and ceiling answers) and its remote hop is gone.

Content: the Coldrun bridge, two lookout tors, the Ossuary's dais (a column sunk 5 m into the
hill, its spires and stones lifted onto it), the Wraith Gate's and the crypt's steps.
`tools/check_standables.gd` holds every top reachable, leavable, dry, out of the 1.1 to 1.4 m
band (the client's jump peaks at 1.28 m, the server's at 1.225) and hiding no sunk column; its
first run found the dais's foot stones and arch bases, now lifted. `nobody_jumps_out_of_the_zone`
runs the real step from every free walkable triangle with the jump held; its first runs
flagged starts that `place` had moved out of a crag past the mountain face, so it starts only
from free ground (`place` not knowing the zone's edge is flagged). The exporter's default
output is the deploy checkout: it wrote there once and was reverted at once.

Found on the way: `a_swimmer_is_carried_down_a_river_and_can_swim_up_it` failed 1 run in 3
alone, reading 0.96 m/s for a 1.2 m/s current by the wall clock (the world loop delays a late
tick). It now takes the median drift between consecutive Positions (`median_step`, now
horizontal); 5 of 5 pass and a river at 0.9 fails it. The crest drop of
`probe_zone_world_loads.gd` sat inside the new dais and moved 22 m off it.

Green: the server suite (559 unit, 220 world, the rest), fmt and clippy; all 24 client checks
and all 39 probes against the branch. Sheet: `standing_on_scenery_checklist.md` (36 rows).
Renders: `F:\Projects\terrain_sample_renders\standing_pass_1`. Rule A11.

## 13. The fuzz hours on standing on scenery (2026-12-10)

The user: "Go ahead with fuzz". Six runs of the `walk` target in WSL at `-fork=20` (the user
asked to keep 20 workers). The first five each stopped on a find; the sixth, on `ad861c7`, ran
the full hour clean: 12.4 million walks, 0/0/0. Each find was replayed on Windows with a
temporary test reading the crash file, fixed, and given a test that fails without the fix.

1. Under a minute in: a step bent along a hillside by the slope rule ended on a standable
   block's edge and left the body on the ground under the block's top. `foot_step` chose the
   ground or the top by where the step was aimed; the ground step's end now stands on its
   footing, as the client's body already did (server `927caf2`,
   `a_step_bent_onto_a_top_stands_on_it`).
2. 73 s in: walking up a ramp under a deck, the step was judged by the span before it, so the
   head went 0.1 mm into the underside, and a jump from there did not see the deck as a
   ceiling. `Terrain::head_meets_underside`: a step that would do that is not taken, for
   players and both mob steps (server `2786de2`). The client's body had the same gap, wider:
   it walked right up through the deck (head 3.0 m against 2.6 in the probe); `player.gd`
   `_hold_head_under` mirrors the rule (client `e0e9a6d`, a probe check).
3. 349 s in: the soak's own rule was too strict. A swimmer drifted 0.16 mm by a slow current
   into a rock was put clear of it 0.26 mm further, the solids' promised slide margin; the
   soak allows it now (server `21a86cb`).
4. 35 min in: a GM's flight ended on a plate a deck covered whole, the body already in the
   deck's solid. GM-only and nowhere free; the soak's jump-head rule now judges a body that
   began free. That hid find 2, so a new exact rule on the walking step holds it; and that rule
   found `place` judging a spot at the height it was asked with, so a body asked at 0 was put
   on the ground in a low step's footprint and lifted onto the step the next tick, its head
   into a deck over it. `place` now follows tops within a step to where the body comes to
   rest (`PLACE_STEPS`) (server `492169c`,
   `a_body_is_not_put_where_it_would_be_lifted_into_a_deck`).
5. 5 min in: a jump upstream toward a river's rising surface, stopped by an underside, was
   held 3.5 cm under deep water's floating height in the air for a tick (the water's catch
   judged the rise before the clamp). Afloat there now (server `ad861c7`,
   `a_jump_stopped_under_a_floating_height_is_afloat`; the seeded soak's 200,000 walks did not
   reach it).

None was an exploit a plain player could use. Rules A7 and A11 name the new tests (client
`f32a018`, `6b95b19`, `629b0b7`, `3d84637`). Green: the server suite (564 unit, 220 world),
fmt and clippy; all 24 client checks and the movement probes.

## 14. Two flagged gaps closed, and the tors rebuilt (2026-12-10)

The user: "fixes first, then the tors", then "make them taller, add a few more tiers". All
local on `feat/swimming-air`.

1. **A body put out of a solid could be put outside the zone** (server `8284449`).
   `Obstacles::place` moved a body out of a crag at the mountains' foot onto the nearest free
   floor, which could be the top of the foot's cliff. Measured on the compiled zone: 41 of
   237,947 bodies put inside solids on walkable ground were set on the mountains, 30 m or more
   up. A placement now takes only a spot the body could walk to from where it was asked on the
   bare ground (`Terrain::walks_to`: the straight line in half-metre pieces, each a step the
   slope rule takes; downhill always, never up a face). The same measurement reads 0.
   Tests: `a_body_put_out_of_a_rock_at_a_cliff_foot_is_not_put_on_the_cliff_top` and
   `nobody_is_put_out_of_the_zone` (every walk solid within 20 m of ground the walk from the
   town does not reach), each failing with the rule removed. Rule A6 says so.
2. **The client's jump peaked at 1.283 m, the server's at 1.225** (client `27dffca`). The body
   now starts the jump at `JUMP_VELOCITY + GRAVITY x delta / 2`, which lands each physics step
   on the exact parabola the server uses: 1.2258 m in the probe. `probe_standing_on_scenery.gd`
   gained a standing-jump check (the peak within 5 mm of 1.225 m, landing where it left).
   `check_standables.gd` keeps its 1.1 to 1.4 m band.
3. **The lookout tors rebuilt** (client `5729480`, `2de4803`; server obstacle files `97bf1fa`,
   `2af3452`). They were three boxes to 2.3 m. Now eleven tiers, each an angular six-cornered
   rock with a bevelled flat top and a lower shoulder beside it, each turned and moved 1.2 m
   from the one below; the rises alternate a jump (0.8 to 0.85 m) and a step (0.45 m), so the
   top is about 7.3 m over the higher ground and the base about 21 m across. Round the foot:
   three leaning slabs (4 to 6.5 m), four boulders, scree that does not collide; the clearings
   round the tors are 24 m (were 10). `LowPoly` gained `solid_begin`, `solid_end`,
   `outward_tri` and `outward_quad` for faces built from a point inside. Obstacles: 44,794
   prisms, hash `335b84d5bbdb`; the terrain is unchanged. `check_standables`: 59 tops, no
   failure. Renders: `F:\Projects\terrain_sample_renders\tors_pass_3b`.
4. The standing checklist's section 3 is rewritten for the new tors (37 rows; client
   `e57ab0a`).

Green: the server suite (566 unit, 220 world), fmt and clippy; all 24 client checks;
`check_invariants` holds 247 names.

5. **Stone spires on the tors** (user: "add the stone spires to the tors"; client `68a6366`,
   server `eab1d9a`). Twelve weathered six-sided pillars across the two tors, on the tiers
   from the third up, at each tier's outer edge, narrowing upward and broken off on a slant;
   the tallest rise 3 to 4 m over the summit. Their own random stream, so the tiers keep the
   shapes the user approved. Three things found building them:
   - **A spire on a high tier was a solid a body walked through.** The obstacle bake makes a
     solid stop a body only when its underside is within `WALK_REACH` (1 m) of the ground, so
     a spire standing on a tier 5 to 12 m up baked as sight-only. Each spire is rooted down
     through the rock to the ground, as the tiers are. The same rule applies to anything ever
     set on a standable top: it must reach the ground or it does not block (flagged; nothing
     else in the zone does this today as far as I know, not checked piece by piece).
   - **A spire cut the climb.** New `tools/check_tor_climb.gd` (in `check_all.ps1`, now 25
     checks) walks a body up each tor on a 0.25 m grid with the shipped obstacle file (a step
     or a jump up, any drop down, every point on the way free) and requires every top
     reached. It found a spire on the Shepherd's Tor that cut off the six tops above the
     ninth tier. Every spire now leaves 0.9 m (`TOR_SPIRE_PASSAGE`) to each tier and shoulder
     above it. A planted fault (wide spires anywhere) fails the check.
   - **The first spires read as candles on a cake** (thin cones); the second pass made them
     chunkier pillars with uneven sides.
   Obstacles: 44,806 prisms, hash `5040e694d485`. Rule A11 names the new check; the
   checklist is 39 rows. Renders: `F:\Projects\terrain_sample_renders\tors_spires_4`. My
   numbers, the user's to change: 1.2 to 1.9 m across, 2.4 to 4.9 m tall, a pair on about a
   third of the tiers.

Green after the spires: the server suite (566 unit, 220 world); all 25 client checks
against the server branch.

6. **Every solid in the zone checked for floating, and the bake fixed** (user: "check every
   piece in the zone for that", then "go ahead with the bake fix and the check"; client
   `16bdc63`, server `17c9643`). A scan (`tools/scan_floating_solids.gd`) ran the bake's
   own loop over all 3,989 town and landmark solids and 53,584 planted ones. **Ten on the
   Ossuary's dais were walked through**: when the dais became a floor on 2026-12-09, the five
   rim spires, the three arch piers and two fallen stones were lifted onto it, 1 to 4.7 m
   over the hillside, and the bake measured them from the hillside. A body on the dais
   walked through them and could stand inside a spire, unseen but targetable (a small PvP
   hiding spot). Nothing else in the zone was on a floor like that (the bridge rails, the
   gate and crypt steps, the tors and the flora were fine). Fixed in the bake:
   `ZoneObstacleBake.floor_under` takes the highest standable top under a solid, within
   1 m of its underside, as the floor it is measured from, so anything set on a dais, a
   deck or a tier is a wall there. It changed exactly 13 solids, all the Ossuary's (the ten
   and the arch piers' footings). `check_standables.gd` gained **ON**: every solid of the
   built scenery a body on a top would run into must be a wall, asked through the bake's
   own functions; with the old rule planted back it fails on exactly the ten. Left by the
   bake's rule and listed by the scan: 34 small bits between 1 and 2 m over the ground
   (lanterns, sills, spits over fires, hides at the gnoll camp, a barn loft's edge, two
   bandit lean-to edges, pieces of the road doors), passed through at head height; the user
   was told and nothing was changed. Obstacles 44,806 prisms (30,554 walk), hash
   `25838318e67a`. The checklist row "Walk into a spire on the dais" would have failed on
   the previous build; it is 40 rows now. Green: the server suite (566 unit, 220 world), all
   25 client checks.

## 15. Shipped to the deploy branches and exported (2026-12-10, night)

The user: "I would like to play this on our regular server by morning", then "lets get
everything current! do what testing you need to do."

| | Before | After |
|---|---|---|
| Server deploy branch | `ba95f09` | `bf11514`, pushed |
| Client deploy branch | `1f69a4a` (origin; 40 local record commits) | `cc3309f`, pushed |
| The zip to send | `fb88546` | `builds/ProjectDawn-alpha-cc3309f.zip` (42,239,041 bytes) |
| Minimum client | 0.4.0 | 0.5.0 |
| Wire | PD_W0032 | PD_W0033 |

- The client deploy branch's 40 local record commits were merged into `feat/swimming-air`
  (clean); the server deploy branch had nothing the feature branch lacked. Both deploy
  branches then fast-forwarded.
- **0.5.0 on both sides** (`config::MIN_CLIENT_VERSION`, `NetProtocol.CLIENT_VERSION`; server
  `bf11514`, client `8f7165d`): a 0.4.0 build draws no cliffs, crags, lakes, river, bridge or
  tors and knows nothing of swimming, breath or poses. New test
  `the_compiled_minimum_is_above_the_last_build_without_the_water`; the login test refuses
  0.4.0.
- **The tester files in the zip** were wrong for this build ("nothing can be stood on", falls
  as a share of health, the Wraith Gate's cliff "kills"). The README now says what is new and
  how falls and standing work; the checklist gains a tor, Scar Tarn and the bridge and current
  (30 rows). The runbooks name 0.5.0.
- **Verified on the deploy checkouts:** fmt, clippy, the whole server workspace (567 unit, 220
  world, 5 auth, 5 persistence, 3 ledger, the migration and protocol suites), the DLL rebuilt
  from `F:\Projects\server` by `addons/gdext_net/build.ps1` (md5 `7852c56e`), a headless
  import, all 25 client checks.
- **The export** came from a clean detached worktree at `cc3309f`, because the main checkout
  holds the user's uncommitted edit to `town_rebuild_checklist.md`, which would have stamped
  the build `-dirty`; restoring that file over the edit was refused by the permission
  classifier, rightly. `[BuildStamp] stamped cc3309f (2026-12-11T05:03:41)`, `--export-release`,
  no dirty or debug mark. Its `debug.log` header reads `Build cc3309f | branch HEAD | exported
  2026-12-11T05:03:41 UTC | gdext 7852c56e (4554752 bytes)` (HEAD because detached; cosmetic).
  The worktree was removed after.
- **The zip, unpacked and run:** a headless boot of 300 frames exits 0 with no script error;
  from inside the pack `check_wire_layer` (send_move takes 5 arguments), `check_standables` (59
  tops, 0 failures), and the standing, pose-relay, breath-bar, swimming (22 checks), river,
  town and plate-edge probes pass. The swimming and river probes each crashed once in the
  engine's teardown after every check had passed (a camera RID and resources leaked at exit;
  a second swimming run exited 0): a probe shutdown fault, not the game.
- **The boot, rehearsed** on a copy of the dev database with a throwaway key and its own ports:
  `starting projectdawn-server build="bf11514" ... min_client=0.5.0 dev_cmds=false roamers=on
  terrain=400x400 cells of 10 m, floor 0, hash f38b0f870655 obstacles=44806 prisms (30554 walk,
  32174 sight), hash 25838318e67a`, then `water waters=2 (Scar Tarn, Coldrun Mere) rivers=1
  (the Coldrun)`, `wandering wildlife roamers=on slots=66 animals=84`, `loaded persisted corpses
  count=13`, `ledger check mismatches=0`, no error.
- Not in it: the Gnome animation branch (another session's work, in progress; the pose relay
  draws poses on the capsule, and the clips have to take over there before it merges).

### The R720 steps (the user's, in the morning)

Everyone logged out first. No migration, so the backup is only the usual precaution.

```
sudo -u projectdawn -H bash
cd /opt/projectdawn/src && git pull && cargo build --release
exit
sudo systemctl stop projectdawn
sudo -u projectdawn cp /opt/projectdawn/src/target/release/projectdawn-server /opt/projectdawn/projectdawn-server
sudo systemctl start projectdawn
journalctl -u projectdawn -n 30 --no-pager
```

The boot line must read `build="bf11514"`, `min_client=0.5.0`, `dev_cmds=false`, `roamers=on`,
`terrain=400x400 cells of 10 m, floor 0, hash f38b0f870655` and `obstacles=44806 prisms (30554
walk, 32174 sight), hash 25838318e67a`, then the `water` line and `ledger check mismatches=0`.
From that start the `fb88546` zip is refused at login, so `ProjectDawn-alpha-cc3309f.zip` goes
to every tester in the same hour. A character saved where a lake is now loads on its bed and
swims up (30 seconds of air is plenty); one saved inside a new crag is stood clear by the
server.

## 16. Deployed (2026-12-11, morning)

The user redeployed the R720 at 16:27:31 UTC. The boot line read exactly as above:
`build="bf11514" min_client=0.5.0 dev_cmds=false rate_limit=false roamers=on terrain=400x400
cells of 10 m, floor 0, hash f38b0f870655 obstacles=44806 prisms (30554 walk, 32174 sight), hash
25838318e67a`, then `water waters=2 (Scar Tarn, Coldrun Mere) rivers=1 (the Coldrun)`,
`wandering wildlife roamers=on slots=66 animals=84 roam_map_share=50.8%` (51.1% before: the new
ground, as in the rehearsal), no corpses, `ledger check mismatches=0`. Nobody was online at the
stop (`saved=0 unsaved=0`). The host's `.env` still asks for a minimum client of 0.1.0 and is
overruled with the warning; the line can come out.

The user then played and found the game slow and choppy. The cause was the machine, not the
build: the game was run from the Godot editor (the debug engine, the editor beside it) while
Monsters & Memories ran (about three cores, 3.8 GB) and the animation session ran its zone checks
back to back. On the `cc3309f` zip, with the editor and Monsters & Memories closed, it ran well.
Found on the way: the animation worktree's headless tools share the game's user-data folder
(`app_userdata/Project_Dawn`), so they overwrote the session's `debug.log` and rotated its engine
log out of the five Godot keeps; worth separating if a session's log is ever needed.

## Left

- The user's eye on the glide's two rates and the underside, in play.
- The pose relay's look in play (`pose_relay_checklist.md`), and my three numbers: a seat at
  40% height, the crouch's lean, the swimmer's depth.
- The user's eye on the mountains' foot, the Wraith Gate and the river renders.
- The river in play (`terrain_and_swimming_checklist.md` section 9); no foam yet.
- Standing on scenery in play (`standing_on_scenery_checklist.md`), and the user's eye on its
  renders and on the tors with their spires.
- Still flagged: Enduring Breath. Shipped to the deploy branches on 2026-12-10 (section 15) and
  deployed on 2026-12-11 (section 16); the zip `cc3309f` is the one to send.
- `feat/public-hosting` merges the deploy branch in again (its convention).
