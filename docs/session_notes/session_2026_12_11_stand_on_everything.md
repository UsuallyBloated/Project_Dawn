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

## Left

- **The ship (the user's word):**
  1. Merge `feat/swimming-air` into both deploy branches and push.
  2. Build the DLL, export a zip and test it.
  3. Redeploy the R720 and send the zip in the same hour.
  The boot line must read `build="034b878"` or the merge's sha, `min_client=0.5.1`, and
  `obstacles=44892 prisms (31380 walk, 32174 sight), hash 46f73ed1402d`.
- **Then the playtest:** section 9 of `standing_on_scenery_checklist.md`.
