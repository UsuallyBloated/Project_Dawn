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

## Left

- **Ship the two fixes** (the user's word): server only, no wire change, no migration, no
  zip; fast-forward the server deploy branch to `feat/swimming-air` and redeploy (boot line
  `build="c084a90"`, the same hashes). The client's three doc changes ride the client branch.
- **The playtest:** section 9 of `standing_on_scenery_checklist.md` (15 rows now).
- **`feat/public-hosting`** merges the deploy branch in again after that ship.
