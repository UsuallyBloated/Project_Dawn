# Session 2026-12-11: every object stood on

Morning of the water build's deploy. The user played it on the R720 and asked to stand on
more things.

## 1. The ask and the calls

- User: "characters dont appear to be able to jump on top of some objects still, like walls
  and barrels. lets work on that."
- Why: by the design of 2026-12-09 (`standing_on_scenery.md`, decision 1), only pieces built
  standable were floors (the bridge, the tors, the dais, the steps); every other solid was a
  column from the ground up.
- A survey found 373 flat-topped solids 0.3 to 6 m tall nobody could stand on, about 130 of
  them within a jump.
- Proposed: flat-topped solids within reach. The user widened it: "If it is an object of any
  size, the player can stand on it", and on the shape problem (a boulder's top is flat at its
  peak): "we arent trying to achieve realism".
- Tree crowns stay walk-through (my recommendation; user: "excellent call on the tree crown.
  that is something a player should pass through").

## 2. What was built (server `034b878`, client `45992fc`, on `feat/swimming-air`, local)

- **The bake** (`scripts/zone/zone_obstacle_bake.gd`).
  - Every solid that stands in a body's way gets `FLAG_WALK | FLAG_STAND`.
  - `standable_floors` finds the floors lowest first until no more are, with a grid (`Floors`).
  - `floor_under` takes the highest floor that lies at least `WALK_MIN_HEIGHT` under the
    solid's top and meets it from above: the floor holds the solid's middle or a corner, or
    the solid holds a corner of the floor. This covers a merlon on a wall, a crate on a crate,
    a roof on thin walls, and an arch stone sunk into its pier.
- **No server or client movement code changed.** Both read the flag from the file.
- **Obstacles.** 44,892 prisms, 31,380 stood on, hash `46f73ed1402d`. 31 new walls have their
  underside within 2 m of the ground, and every one sits on its own support (stake points,
  lamp caps, a spit, the Ossuary's spires), so no open ground became blocked.
- **The checks.**
  - `check_standables.gd`:
    - The pieces built standable keep REACH and JUMP.
    - Every top is held to LEAVE, DRY, HIDDEN and ON.
    - ON now asks as on the ground: an underside within `WALK_REACH` is a wall, anything
      higher is walked under. Tree crowns are exempt.
    - About 20 s for 31,380 tops.
  - `check_tor_climb.gd` holds each tor's tiers, not the spires and boulders on them.
  - `ZoneObstacleBake.built_standable` and `built_key` are shared by both checks.
- **The server proof.**
  - `nobody_climbs_out_of_the_zone` (`terrain_content.rs`, `ways_up`) reads every chain of
    jumps generously: onto tops from walked floor, top to top, and down onto floor. A jump
    lifts the feet its whole 1.225 m and carries as far as a Selo's-hasted run (8.25 m/s)
    over its airtime, further when it drops. Ledges are carried on from.
  - It reaches 19,068 of 31,380 tops and finds no way out.
  - `a_stair_up_a_cliff_is_a_way_out`: a walled basin with a stair of crates up a 30 m cliff
    is found; the same stair stopped at 15 m is not.
- **The town test and the probes.**
  - `the_towns_people_and_every_arrival_point_stand_on_free_ground` asked with the old
    "every solid is a column" query. A roof over Brom's counter is now a floor, so it read
    as "inside". It now asks for a body standing on the ground.
  - `probe_town.gd` was changed the same way, since it could not walk into any building.
  - `probe_zone_world_loads.gd` dropped its body on a camp piece on the war camp's shelf.
    That drop moved 10 m to clear ground.
- **The one live caller of the column query** is the wanderers' spawn spot (`spot_ok`). It
  now also keeps clear of the space under eaves and arches, which is harmless.
- **Minimum client 0.5.1** on both sides (test
  `the_compiled_minimum_is_above_the_last_build_with_few_tops`). A 0.5.0 client takes a
  barrel for a column and would part from the server at every one.
- **Records on the branch.**
  - Rule A11 in `invariants.md` rewritten.
  - `standing_on_scenery.md` section 10.
  - `standing_on_scenery_checklist.md` section 9 (13 rows), plus two older rows rewritten.
  - The tester README and checklist (a new row 29).
  - `commands.md`, and the two deployment docs naming 0.5.1.

## 3. Verified

- **Server:** 570 unit and 220 world tests, plus auth, ledger, migrations and protocol, all
  green; fmt and clippy clean.
- **Client:** all 25 checks against `server-terrain`, and all 39 probes.

## 4. Exploit lens

- **A mob's reach is measured in 3D (1.8 m),** so it still hits a body on a crate beside it.
- **A body out of its reach** (the far edge of a barrel, a wall top) makes the mob evade after
  1 s and give up after 8 s (C5). A top is a way out of a fight, as a cliff or a tor is, and
  never a way to kill from.
- **The climb proof** shows no chain of tops reaches ground outside the zone. It is generous,
  so it overestimates reach, which is the safe direction.
- **The flag is read from the server's compiled file,** so a modified client's own scenery
  changes nothing.

## 5. Also this morning (2026-12-11)

- **The water build deployed** on the R720 at 16:27 UTC; session note 2026-12-09 section 16.
- **The slowdown was the machine, not the build.** The user first played from the Godot
  editor, with Monsters & Memories and the animation session's checks running. The `cc3309f`
  zip ran well.
- **The animation worktree's headless tools share the game's user-data folder.** They
  overwrote the session's `debug.log` and rotated its engine log out.

## 6. Shipped to the deploy branches and exported (2026-12-11, afternoon)

The user: "Go ahead with merge, push and export the zip."

| | Before | After |
|---|---|---|
| Server deploy branch | `bf11514` | `034b878`, pushed (a fast-forward) |
| Client deploy branch | `7e2ddb6` | `b0a93c5`, pushed (the records merged into `feat/swimming-air`, then a fast-forward) |
| The zip to send | `cc3309f` | `builds/ProjectDawn-alpha-b0a93c5.zip` (42,244,091 bytes) |
| Minimum client | 0.5.0 | 0.5.1 |

- **Verified on the deploy checkouts:** the whole server workspace (570 unit, 220 world, 5
  auth, 5 persistence, 3 ledger, the migration and protocol suites) and all 25 client checks
  against `F:\Projects\server`.
- **The DLL is unchanged** (`7852c56e`): the server change touches only the server crate.
- **The export** came from a clean detached worktree at `b0a93c5` (the main checkout holds the
  user's uncommitted `town_rebuild_checklist.md`), `--export-release`, `[BuildStamp] stamped
  b0a93c5`, no error in the export log. The worktree was removed after. A PowerShell call to
  Godot returned at once without running it; the same command through Bash ran.
- **The zip, unpacked and run:** a headless boot of 300 frames exits 0 with no error;
  `check_wire_layer`, `check_standables` (31,380 tops, 0 failures) and `check_tor_climb` (both
  tors, every tier) pass from inside the pack.

## 7. Deployed (2026-12-12, 14:23 UTC)

The user's redeploy. Boot line `build="034b878" min_client=0.5.1 dev_cmds=false roamers=on`,
terrain `f38b0f870655`, `obstacles=44892 prisms (31380 walk, 32174 sight), hash
46f73ed1402d`, the `water` line; nobody online at the stop (`saved=0 unsaved=0`); one corpse
loaded (the rest past their seven days); the ledger sweep folded 226 rows older than 30 days
and the check read `mismatches=0`. The zip to send is `b0a93c5`; `cc3309f` is refused at login.

## 8. The hosting branch merged forward, and two fixes (2026-12-12)

The user: "Go ahead with 1 and 2 please" (1: the hosting branch; 2: the two gaps the build
left open).

- **`feat/public-hosting` merged forward** in both repos (server `45fe431`, client `d80ceec`,
  pushed; 37 server and 117 client commits behind): clean merges; fmt, clippy and the suite
  (585 unit, 12 auth, 222 world) green; the DLL rebuilt from `server-hosting` (`b5c838c0`;
  the hosting worktree's copy was from before PD_W0033); all 26 client checks green there.
- **Only a jump the server took is shown** (server `c084a90`). The cue went out on the
  `jumping` flag's rising edge in the Move handler, before the movement step decided
  anything, so a press the server turned down showed peers a hop. The handler now only asks
  (`note_move_jump`), the movement step marks a jump it takes (`jump_taken`), and the relay
  is step 5c of the movement step (`take_jump_relay`, the same half-second rate and
  audience). The `JumpFanOut` outcome and the step 4b relay are gone. The walk soak holds the
  mark to the jump its own rule says the body takes.
- **A mob below a top really gives up (an exploit).** A new integration test
  (`a_mob_below_a_crate_gives_up_on_a_player_on_its_top`: a 2.6 m standable crate on the flat
  plate, a Cleric seeded on its top, a dummy 7 m off) failed on the old code: the dummy
  circled the crate for 26 s and never gave up. Traced: at each corner it swung out about
  3 m, the next 3 m toward its target were open (`DETOUR_LOOKAHEAD`), so it left the wall and
  ran back in straight; a clear second ended its stuck clock every lap. It evaded most of the
  time, not all: Smiting every 2 s from the top landed one at 18.3 s, with no way for it to
  hit back, so a player on a crate could chip a mob down at no risk. Older than the build (any
  small top a mob could not climb), made common by it (every crate and roof is a top now).
  Fixed in `entity.rs`: `step_on` returns a `Stride` (clear, glance, held); while a stuck
  clock runs, a step is clear only with the whole straight way to the goal open
  (`run_clear_at`), and a glance never counts toward the clear second. The dummy now gives up
  at 11 s (3 s to reach the crate, then 8), walks home and heals. A first try also measured
  progress from the closest approach instead of the clock's start; it broke the walk round a
  house (the reference crept along with every step) and was reverted.
- **Tests:** the crate fight; the unit tests of the jump mark and of the stuck clock (a glance
  run over a second no longer clears it); two planted faults (the cue raised on the edge,
  glances counted clean) each caught, the second only after the unit test's held steps were
  spaced 1.25 s apart. The whole suite green (570 unit, 221 world), fmt and clippy clean.
  Rules A11 and C5, the design's section 11, two rows in the checklist's section 9 (client
  `48df50c`).

## 9. The mob soak (2026-12-12)

The user, on the next work: "Fucking cool. Lets get after it." Server `8b80bad`, client docs
`0318b68`, on `feat/swimming-air`, local.

- **What it is.** `world/fuzzing/mobs.rs`, fuzz target `mob_chase`: random chases through
  `Entity::tick_ai` on the walk soak's grounds (`draw_ground`) plus one or two tall standable
  blocks (2 to 5 m, `with_perches`), the mob set down as a spawn is (`place`), wounded and
  pulled, the player on the ground or the highest top at a random spot on the plate, moving
  every 2 to 20 s or standing a minute. Rules every tick: a number; clear of every solid at its
  own height; out of swimming depth; on a floor; climbed at most a step plus a slope's rise
  (a warp home by the stuck clock excepted, detected exactly); a swing only within 1.2 times
  melee reach in 3D; a chase of a player who has not moved within `3 x distance / speed + 2 x
  MOB_STUCK_SECS + 5 s`; a walk home within the same bound and ending healed. A chase that
  leaves the plate is ended and counted (the soak's grounds drop to the floor at the edge with
  no face; a mob stepping back up that drop read as a climb). 1,000 chases, 120 s each, in every
  `cargo test` (about 6 s); `PD_SOAK_CHASES=20000 cargo test --release random_chases` for more;
  a failure prints `PD_SOAK_CHASE_HEX=...` to replay it alone.
- **My own mistakes on the way, each found by a run:** the first version let the player move
  before any bound could trip and had no perch a mob could not reach from beside, so the
  planted crate bug passed; a warp home read as a climb and as a body inside a solid.
- **Find 1: a mob under a bridge.** The player on a deck whose underside clears a head; the
  mob walked under and stood below, its step aimed straight up (`step_toward` is 3D, so the
  step's share over the ground was near zero) and counted clear, so no stuck clock started:
  it chased for good, never evading, open to anyone beside it. A step with less than 5% of its
  length over the ground is held now (`STRAIGHT_UP` in `step_on`). Integration test
  `a_mob_under_a_bridge_gives_up_on_a_player_on_its_deck` (fails without the fix).
- **Find 2: a mob off a tall top** (the 20,000-chase run, chase 6,106). Stepping off a deck
  3.8 m up into a notch where two decks meet, its middle left the top but its edge still
  overlapped two decks that were walls from the ground; the next step began inside a solid,
  `resolve_at` spent it in the placement search (`clear_of_at`, rings outward) and moved it
  1.5 m in one tick, round the far side of a deck, 1.6 m up a slope. It slides clear by the
  overlap now (`Obstacles::pushed_clear_at`, the push a step's pieces use) or the step is held.
  The soak's solid rule now judges a mob at the height it ends at, which catches it.
- **Planted faults, each caught:** the crate fix removed, a swing reach of 3x, `foot_step_ok`
  always true, no heal at home, a land mob let into deep water, the stuck clock never giving up,
  the straight-up fix removed, the slide removed. 20,000 chases clean after the fixes. The whole
  suite green (571 unit, 222 world), fmt and clippy clean.
- **The fuzz hours** (WSL). The first hour ran `mob_chase` at 14 forks and `walk` at 8: `walk` clean
  (6.1 million walks), `mob_chase` stopped early. Four more hours of `mob_chase` at 22 forks,
  each rerun on the fix for the last stop:
  1. **A crate a step over the mob's spot, the ground falling away toward it** (server
     `b470082`, widened in `feddee0`). From where the mob stood the top was a floor; a stride
     on it was a fraction past a step and a wall, so the slide off a top pushed the mob back
     where it began, every step judged clear. No stuck clock ever ran: it stood there for good,
     neither giving up nor evading. The second hour found the same crate from another side:
     three steps forward and a fourth slid back past the start, a loop. The slide must now
     leave the body a real step's worth along its aim (`DETOUR_BELOW` of the step), or the step
     is not taken and is held.
  2. **A loop along a wall** (`5789687`). Held along a wall, the mob worked a metre closer than
     where its clock began, which cleared it, drifted back out and was held again: a lap of
     about five seconds, the clock never reaching eight. A clock cleared by progress now leaves
     a mark (goal, distance, time) and a clock that starts again on the same goal within
     `MOB_STUCK_SECS` counts progress from the nearer of the mark and where it is held. A
     moving target carries the mark for 8 s only; a state change drops it. The walk-round tests
     (a house, a long wall, a trunk) still pass.
  3. **The soak's own setup** (`31b9238`): perches packed round a home left `place` no floor in
     reach, its fallback handed back a point inside a solid, and a warped mob landed there. No
     zone spawn can be that (the zone's tests hold every spawn clear), so the soak rejects such
     a home as it rejects a wet one.
  The fifth hour ran clean: 6.7 million chases. Each game find's input is kept in
  `the_chases_the_fuzzer_found_keep_the_rules`, played in every `cargo test`, and each fails
  with its fix removed. Suite green (572 unit, 222 world), 20,000 chases clean, fmt and clippy
  clean. Client `b631d1c` records them in rule C5 and the design's section 11.

## 10. Foam on the Coldrun (2026-12-12)

The user: "Lets see the river foam" (the handoff `docs/design/handoff_river_foam.md`, built in
this session's own worktree since it owns `feat/swimming-air` now). Client `79ef76e`, client
only, drawn only.

- **Derived, not authored.** `ZoneWater.foam_spots` reads `ZoneLayout.RIVERS`: a spot at the
  foot of every reach whose level falls faster than 0.1 (the terrain author's
  `RIVER_STEEP_GRADE`; on the Coldrun, the chute from point 6 to point 7) and one at every
  mouth. Each spot has a centre, the way the water runs, a reach downstream and upstream
  (`FOAM_FOOT_DOWN` 28 m, `FOAM_FOOT_UP` 6, `FOAM_MOUTH_DOWN` 18, `FOAM_MOUTH_UP` 5) and a
  strength from the current (`FOAM_FULL_SPEED` 1.2 m/s: the chute's foot 1.0, the mouth 0.67).
- **Per pixel, not per corner** (a change from the handoff): the spots go to every surface's
  material as uniform arrays (`foam_spot`, `foam_shape`, `foam_count`, at most 8), and the
  shader fades each with a smoothstep; on the mesh's 10 m corners a 20 m fade would have drawn
  its triangles. Every surface, lakes too, gets the same spots, so foam crosses the seam where
  the river's surface meets the mere's. The mesh question in the handoff (what `COLOR` reads
  with no colour array) is moot: no colour array is used.
- **The look.** Two octaves of value noise (a hash on the world position, so every client
  draws the same foam), stretched 2.6 times along the current into streaks, carried down it
  with the ripples' two blended phases, churning slowly in place; foam where the noise passes a
  threshold the weight lowers (`foam_cover` 0.72, so even the heart has holes). It hides the
  water, is rough and keeps the shore's fade. Albedo, not emission: at night it is pale like
  the moonlit rocks. The first version (`foam_cover` 0.9, round patches, 20 m) read as a solid
  white sheet; the second is what the user saw.
- **Checked.** `tools/probe_river_foam.gd`, 16 checks: two spots; the weight over 0.9 at the
  chute's foot and 0.67 at the mouth, fading into the pool, nothing 10 m up the chute, in the
  calm reaches (points 2 to 4), in the middles of Scar Tarn and the mere or on the mere's far
  side, never outside 0 to 1; every surface of the loaded world carrying the spots. A planted
  zero-strength fault fails three. All 25 checks and all 40 probes green against
  server-terrain. Renders, day and night: `F:\Projects\terrain_sample_renders\river_foam_v2`.
- **Not done:** spray particles (they would differ per client), any foam on the underside.
  Three rows in `terrain_and_swimming_checklist.md` section 9.

## 11. Shipped: the fixes, the mob soak and the foam (2026-12-12)

The user: "Go ahead and ship what is build." The client deploy branch's records were merged
into `feat/swimming-air` (a merge of records and another session's art-board tools, clean),
then both deploy branches fast-forwarded and were pushed by name: server `31b9238`, client
`495dd42` (two rows added to the testers' sheet first: 28b, the foam; 29b, a creature giving up
below a rock you stand on). No wire change, migration or SQL, and the minimum client stays
0.5.1, so the `b0a93c5` zip still logs in.

- **Verified on the deploy checkouts:** fmt and clippy clean, the whole server workspace green
  (572 unit, 222 world, the rest), all 25 client checks.
- **The zip:** `builds/ProjectDawn-alpha-495dd42.zip` (42,251,590 bytes), from a clean detached
  worktree (the main checkout holds the user's uncommitted `town_rebuild_checklist.md`),
  `[BuildStamp] stamped 495dd42`, no error, the DLL `7852c56e` unchanged. Unpacked: a headless
  boot of 300 frames exits 0 with no error; the foam probe, the wire-layer check and the
  standing probe pass from inside it.
- **Deployed 2026-12-13 02:09 UTC:** boot line `build="31b9238" min_client=0.5.1
  dev_cmds=false`, the same terrain and obstacle hashes, `saved=0 unsaved=0` at the stop, the
  ledger's sweep `carried=230 deleted=230` and `ledger check mismatches=0`.
- **Next (the user):** Enduring Breath (this session); weather and the sun showing through the
  world go to other sessions.

## 12. Enduring Breath (2026-12-13)

The user: "Lets go into enduring breath next, that seems like an opus task", then, on the six
recommendations, "Go ahead with Enduring Breath". Server `e6310ee`, client `0b2f63c`, local
on `feat/swimming-air`.

- **Research.** The Project 1999 wiki refuses automated reads (403). Three sources agree:
  Allakhazam's raw data for spell 86 ("RNG/20 DRU/6 SHM/12 ENC/12 BST/25", 35 mana, cast 4,
  recast 1.5, range 100, Single, Unresistable, Alteration, "18.0 mins @L6 to 27.0 mins @L9",
  Fish Scales x 1, the three messages), its spell page, and the EQ Legends wiki (the same
  levels, a flat "27 minutes").
- **Built as recommended:** those classes and levels (Beast Master for Beastlord), the scaled
  duration (180 s a level of the caster, at most 1,620 s), on a friend within 30 m or
  yourself, no reagent. Server: two fields on a spell and `Spell::water_breathing_secs`;
  `BuffEffect::WaterBreathing`; `apply_player_spell_buffs` takes the caster's level (both
  call sites); `breathes_water` in the breath step. Client: the spell and its fields,
  BuffManager's water-breathing slot filled only from the server's snapshot, the
  `water_breathing_changed` signal and its two lines, the buff bar in minutes.
- **Tests:** `enduring_breath_lasts_by_the_casters_level`,
  `water_breathing_needs_no_air_and_its_end_brings_the_need_back`,
  `enduring_breath_lets_a_diver_stay_under` (43 s; its last check first read a BreathUpdate
  the long wait had already consumed, so it keeps the last air seen during the wait); the two
  breath tests fail with the rule removed. `tools/probe_enduring_breath.gd`, 15 checks, three
  failing on a planted fault. 574 unit and 223 world tests, fmt and clippy clean; all 25
  client checks and 41 probes.
- **Found:** the spell lockstep check's TOML reader kept the quotes on `"Beast Master" = 25`
  (the first class with a space in a `class_min_levels`) and reported drift; it strips them,
  and a planted 24 is still drift.
- **To ship:** both sides together (an old client has no such spell to cast; the server alone
  changes nothing), so a zip and a redeploy. Not done; the user's word.

## 13. The night of 2026-12-13: the Great Tor, two fuzz hours, a Coldrun proposal

The user, heading to bed: "Got something to do tonight?" All of it local, nothing pushed on a
feature branch, merged, exported or deployed.

- **The Great Tor, a prototype** (the user's "the rock structure you built recently should be
  20x larger", "show me what you come up with"; renders sent the evening before, no answer
  yet on the shape). On `feat/great-tor` in both repos, branched from `feat/swimming-air`
  (client `18d933f`, server `b974409`). The lookout tors' eleven tiers 11 times as broad and
  16 times as high at map (1000, -580), the flats south-east of the town: the summit 118 m
  over its foot, about 300 m across, leaning, its cliffs banded. 21 stairs of 328 tor-sized
  blocks (a step of 0.45 or a jump of 0.82 apart, turning corners as an arc), spires of 22 to
  44 m, fallen blocks at the foot. The stair search takes about 10 s, so it is not run at
  load: `tools/author_great_tor.gd` writes `data/great_tor_stairs.gd`, the build reads it
  (77 ms), and `tools/check_great_tor_stairs.gd` (in `check_all`) fails on a stale file (a
  planted number caught). `check_tor_climb.gd` walks the Great Tor on a 0.5 m grid: all 350
  tops reached from the ground, the summit included. Three rounds to get there: a stair
  turning a sharp corner left a wedge a short jump could not cross (consecutive blocks now
  keep their middles within 1.2 spacings), which then left the 107 to 121 m cliff without a
  stair (corners are now turned as an arc), and the summit, off-centre on a small tier, had
  no ledge for one (it sits nearer the middle). Server: the obstacle file only; the whole
  suite green on it (574 unit, 223 world), `nobody_climbs_out_of_the_zone` and the pocket
  tests included. All 26 client checks green against the server branch. Renders:
  `F:/Projects/terrain_sample_renders/great_tor_v3`.
- **Found on the way, a latent fault in `check_standables`:** its key for a piece built
  standable rounded the top to centimetres, and a top snapped to a .xx5 read back from the
  obstacle file's 32-bit floats rounds the other way (63.525 is stored as 63.525001), so 29
  of the tor's pieces did not match. The key is to the millimetre now (on `feat/great-tor`).
- **Two fuzz hours on `e6310ee`** (Enduring Breath in), WSL, 16 forks: `walk` 9.3 million
  walks, `mob_chase` 6.2 million chases, no crash, timeout or out-of-memory.
- **A longer Coldrun, proposed** (`docs/design/coldrun_extension.md` on `feat/great-tor`):
  the source moved up onto the Wraith Gate plateau with a cascade down its north ramp (the
  Wraithfall, about 50 m of fall), Scar Tarn's outflow joining it above a bigger Coldrun
  Mere with an island, about 1.1 km in all, and points of interest along it. Three calls
  for the user. Nothing built.
- **Fab** (the user's link, mid-night): the two sellers are Quixel Megascans and Quixel
  Megaplants, free photoreal scans; Megascans offer glTF, Megaplants and the sample levels
  are Unreal only; Fab's license summary allows use outside Unreal. They clash with the
  low-poly look as they come.

## 14. The Coldrun across the zone, the town on a rise (2026-12-14)

The user, in the morning: "Coldrun should run by or through the town. Likely accross the
entire zone", then on the plan: "raise the town 10m, the gorge through the pass sounds cool,
yes to the east branch." Built on `feat/coldrun` in both repos, from `feat/great-tor` (so it
carries the Great Tor and Enduring Breath): client `386fffd`, server `b913af3`, local, nothing
pushed, merged, exported or deployed. Renders: `F:/Projects/terrain_sample_renders/coldrun_v1`.

- **The town on a rise.** The town was the lowest ground in the zone, on the floor at 0,
  which nothing is dug below, so no river could run past it. It now stands 10 m up
  (`town_level` and a 450 m rise in `terrain_features.toml`; `ZoneLayout.TOWN_LEVEL` and the
  server's `world::TOWN_LEVEL`, a new lockstep pair; the starter spawn stands on it). The six
  NPC nodes in `world.tscn` stand at 10.
- **The waters.** The Coldrun: from a spring under the north door through the Greywood's west
  side, down the pass's west half in a gorge up to about 30 m deep (walls of rock: a per-point
  bank blend, new in the author), then in rapids to **the Meeting Pool** north-west of the
  town; **the Lower Coldrun** on past the west wall to **the Town Mere**. The east branch: the
  old Coldrun is **the Eastrun**; **the Merebeck** drains Coldrun Mere into Scar Tarn, which is
  lowered from 29 to 19 m; **the Tarnrun** leaves the tarn in a cut south of the Meadow Tor and
  crosses the meadows to the Meeting Pool. Levels came from a scratch planner (kept in the
  session's scratchpad, not the repo): the taut line under the ground, pulled three quarters
  of the way up to it so the gorge is shallower, the corners rounded.
- **Roads.** The north road keeps to the pass's east side (`PASS_ROAD_X` 15) and fords the
  Tarnrun at map (85, 340); the barrow track fords the Lower Coldrun at (-125, -20). The
  pass's braziers and old stones stand on the road's verges (two had been left in the gorge).
- **Smaller changes.** The server takes rivers 20 to 40 m wide (a channel needs two cells), so
  the Merebeck and the Tarnrun are 20. Three rocks moved off the new channels (two by the north
  door; the Tarnrun goes round the Meadow Tor instead). Foam marks the foot of each run of
  rapids, not every steep reach, and the shader takes 16 spots (12 used). Skeletons draw from
  all sixteen races in every cell: the race #4 skeleton's few spots went under water and the
  scenery check, which wants every model to grow somewhere, caught it.
- **Tests.** The server's town tests hold the town flat at its level; the integration
  harness's default plate stands at the town's level, so the town's people stand on it; tests
  written for a ground at 0 with nothing near the town take `start_on_the_floor`, and the
  obstacle tests stand their solids on a plate at 0. Whole server suite green (575 unit, 223
  world, the rest), fmt and clippy clean; all 26 client checks; every probe (the
  interpolation probe failed once and passed three reruns, a timing flake). Minimum client
  **0.6.0** on both sides (a 0.5.1 build draws the town 10 m under the server's).
- **Hashes.** Terrain `105bf318e7ec`; obstacles 44,050 prisms, `3ffd9eb11248`.

**For the user's eye (exploit lens included):** a fall from the gorge's lip lands on its dry
bank, not the water (the deep water is the middle 12 m), so it costs what the height costs, up
to about 110 HP at the deepest: a hazard 10 to 15 m from the north road, which a low-level
character can die of. A body in the gorge swims or wades out downstream or up into the
Greywood; it opens no way past the ridge (the walk-out, climb-out and pocket proofs pass). A
mob below the lip evades as below any cliff. No bridges yet: the two road crossings are fords.
The Great Tor stays as it was; the old proposal (`coldrun_extension.md`) is superseded.

## 15. Three bridges (2026-12-14)

The user: "add some bridges, but make them interesting and make them structurable and visibly
sound. The other bridge has gaps in the geometry." The old Eastrun bridge was a slab on three
piers whose deck floated over its banks at both ends and whose piers stopped short of the bed.

`scripts/zone/zone_bridges.gd` (new) builds every bridge in `ZoneLayout.BRIDGES` (new, with
`TARN_BRIDGE`, `EASTRUN_BRIDGE`, `BARROW_BRIDGE` and a clearing each) out of closed solids. The
deck is a run of slices along the axis, each a block from the deck's top down to what carries
it: an arch's underside (an ellipse, sloped across the slice so the curve is smooth) or below
the ground under a pier or an approach. The deck is level over the crown and steps down to the
banks in even steps of at most 0.3 m (the server's step up is 0.5).

- **The Tarn Bridge** (map 85, 340, carrying the north road over the Tarnrun): three arches, a refuge with a
  cutwater off each side of both piers, parapets broken round the refuges, newels with caps.
- **The Eastrun Bridge** (map 1260, 693): a humpback, one arch over the water, 4.5 m over
  the river at its crown. Its first numbers left the arch too flat to build (0.54 m of rise
  against the 0.6 minimum), so it came out solid; raised and fitted to the water.
- **The Barrow Bridge** (map -125, -21, carrying the barrow track over the Lower Coldrun): a covered timber span on two pointed stone piers,
  truss walls (posts, a top chord, handrails, alternating braces), a gabled roof that holds the
  camera, stone approaches.

Drawn only: the voussoir rings and the string course. The decks, refuges and piers are floors
(built standable); the parapets, newels and trusses are ordinary solids, stood on by the bake's
own rule as a wall is (built standable, a newel's top at 1.2 m over the deck failed REACH and
JUMP). The z-fight check found 101 places at first, three shapes: the end newels, parapets and
deck slice sharing end faces; parapets and newels sharing their sunk undersides; the covered
bridge's chord ending flush with its end posts. Fixed with named insets and sinks; 0 places.

Checks: `check_standables` (31,072 tops, 544 built, 0 failures), `check_zone_zfight` (0),
`check_zone_scenery`, all 26 client checks against `server-terrain`, the zone, obstacle, river,
foam, swimming and standing probes; the server suite (575 unit, 223 world). Obstacles 44,349
prisms (31,072 walk, 32,295 sight), hash `9fcf0750358c`; the terrain unchanged. Commits: client
`520ee98`, server `0115779`, both on `feat/coldrun`, local. Renders:
`F:/Projects/terrain_sample_renders/bridges_v5`.

**Exploit lens:** every block a body can touch is a solid on both sides from one obstacle file;
the decks are reachable floors by the standables proof; a mob that cannot follow a body onto a
parapet evades as below any top. Both road crossings are bridges now; there are no road
fords left (a check of every road against every river found two crossings, both bridged).

**Afterwards, the same day** (user: "make sure the bridges are saved in a way that we can come
in and refine later, please. They are not their final form."): `docs/design/bridges.md` holds
what exists, every field, the rules a change must keep, the loop for a change with the camera
lines, and the ideas left; the builder warns when an arch is too flat to build (client
`e0d55ee`). Corrected here: this section first put the Tarn Bridge over the Lower Coldrun and
said the road fords were unchanged. The user on the gorge rail: "Guard rails are for cowards."
None will be built.

## 16. The Coldrun shipped (2026-12-14)

The user: "1. yes" (ship), "2. Make sure the bridges are saved in a way that we can come in and
refine later", "3. Guard rails are for cowards.", "4. go ahead" (the fuzz hour), "5. ... If
you're capable of planning go ahead" (weather).

- **Bridges refinable:** `docs/design/bridges.md` (client `e0d55ee`); `_arches` warns, naming
  the bridge, when an arch comes out too flat and is built solid.
- **The fuzz hour** on server `0115779` in WSL: `walk` 5,147,133 runs, `mob_chase` 3,155,007, no
  crash, timeout or out-of-memory.
- **Weather planned:** `docs/design/weather.md` (`389c039`), ten decisions for the user.
- **The ship:** the deploy branch merged into `feat/coldrun` (one conflict, the testers' sheet,
  both sides kept; client `6d5fabb`), both deploy branches fast-forwarded and pushed (server
  `0115779`, client `6d5fabb`). The server suite, fmt and clippy green on the deploy checkout;
  all 26 client checks green there once a `--import` rebuilt the checkout's class cache (stale
  after the fast-forward, it did not know `ZoneBridges`, and the stair check hung for 2.5 hours
  on the script error instead of failing; the same check takes 14 s in the feature worktree).
  The zip `builds/ProjectDawn-alpha-6d5fabb.zip`, built with Python's zipfile (PowerShell 5.1's
  `Compress-Archive` writes backslash paths that `unzip` rejects), boots and passes its checks
  from inside the pack. The R720 redeploy and the zip to the testers are the user's; boot line
  in the To-Do.
- **Planner note:** the door plan had the river landing around 2026-12-24 (rows b9 / o5); it
  shipped ten days early.

## Left

- **Ship the fixes and the soak** (the user's word): server only, no wire change, no
  migration, no zip; fast-forward the server deploy branch to `feat/swimming-air` and redeploy
  (boot line `build="31b9238"`, the same hashes; merged, pushed and exported 2026-12-12, section 11). The client's three doc changes ride the client branch.
- **The playtest:** section 9 of `standing_on_scenery_checklist.md` (15 rows now).
- **`feat/public-hosting`** merges the deploy branch in again after that ship.
- **The Coldrun:** shipped to the deploy branches (section 16); the R720 redeploy and the zip
  `6d5fabb` to the testers in the same hour, then rows 28 to 28f of the testers' sheet.
