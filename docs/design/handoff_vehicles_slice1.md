# Handoff: vehicles, slices 1a to 1c

*Written 2026-12-13 for the session that builds vehicles (the user: "i want this to be ironed
out and ready when Fable becomes available"). The design is `docs/design/vehicles.md`,
reviewed against the code the same night; this file is how to build it: where each piece
plugs in, in what order, what to test, and the traps earlier builds of this project fell into.
Every anchor below was read in the code on 2026-12-13, on `feat/player-flight` (server
`9fcfc6d`, client `c48f40d` and after).*

> **Slice 1a is BUILT (2026-12-15).** Sections 0 and 1 are history; what was built, and where
> it differs from this plan, is `vehicles.md`, "As built: slice 1a" (read it before 1b). The
> differences a builder of 1b and 1c meets first: the helm's Move steers in the world's frame
> (a direction and a facing, not a throttle and a turn); a seated body gets no Position at
> all, so `PassengerPosition` is still to add (1c); vehicles hold their own AOI cell and are
> not in the grid; the kinds table has no `medium` but `air` yet (`Medium` refuses anything
> else at load); the soak is `world/fuzzing/vehicles.rs` and the step's fixtures are
> `data/vehicle_step_fixtures.txt`, both of which a new medium or a deck must be taught
> (`PD_WRITE_FIXTURES=1` rewrites the fixtures; `tools/check_vehicle_step.gd` then holds the
> client's copy to them).
>
> **Slice 1b is BUILT and reviewed (2026-12-16), and slice 1c is BUILT (2026-12-22)**: "As
> built: slice 1b" and "As built: slice 1c". So this whole file is history, but for section 4
> (the traps) and what `handoff_vehicles_slice1b_finish.md` lists under "When it ships".

## 0. Before writing any code

1. **The decisions.** `vehicles.md` section 9 lists fifteen calls for the user. Build only
   what they answered. This handoff is written for the recommendations; where the user chose
   otherwise, find the paragraph here that names that decision and change it. **If they have
   not answered, stop and ask: do not guess.** Decision 15 decides whether player flight ships
   first on its own.
2. **Read**, in this order: `vehicles.md` whole (section 3.7 and the review section above
   all); `player_flight.md`; `docs/reference/invariants.md` rules A5 to A12 and C5;
   `docs/design/handoff_gm_flight.md` sections 3 and 5 (the flight reconciler).
3. **Where the work is.** Both repos on `feat/player-flight`, worktrees
   `F:\Projects\server-flight` and `F:\Projects\Project_Dawn-flight`. Never switch the main
   checkouts' branch. New files: `git add -N` at once (other sessions share the machine).
   Commit locally per slice; push, merge, export and deploy only on the user's word.
4. **The wire.** `PD_W0034` is on this branch and unshipped (unless decision 15 shipped it).
   Slice 1a changes it in place: `PlayerMount` and `Dismount` are **replaced** by the vehicle
   messages, not kept beside them.
5. **The order is the slices'**: 1a (seats only), then 1b (boats), then 1c (walking on decks).
   Each ends green (fmt, clippy, the whole server suite, all client checks, the probes) and
   with the soak extended to it, before the next begins.

## 1. Slice 1a: vehicles with seats

### Server (paths under `crates/`; line numbers as of `9fcfc6d`)

1. **Close the pet range first.** `protocol/src/world.rs`: `IdKind::of` (1976) answers `Pet`
   for every id at or above `PET_ID_BASE` (1958) with no bound. Add `VEHICLE_ID_BASE`
   (4,000,000,000), make the pet range end below it, and make the pet id counter refuse to
   cross it; then `IdKind::Vehicle`. Every `match IdKind` is exhaustive, so the compiler lists
   the sites to decide (most refuse a vehicle as a target). The client mirrors both constants
   (`autoloads/remote_pet_manager.gd` claims `id >= PET_ID_BASE` today and must stop at the
   vehicle base) and `tools/check_constant_lockstep.gd` holds the pairs.
2. **Messages** (same file, appended last): `ClientWorldMsg::Board { vehicle }`,
   `Disembark`; `ServerWorldMsg::VehicleSpawn { id, kind, owner, pos, yaw }`,
   `VehiclePosition { id, pos, yaw, sequence, driver_ack }`, `PlayerAboard { id, vehicle:
   Option<EntityId>, seat }`. (`PassengerPosition` comes in 1c.) Remove `PlayerMount` and
   `Dismount`.
3. **Kinds**: `projectdawn-server/data/vehicles.toml` and a new `world/vehicles.rs`, with every
   load check of design 3.2, each a unit test with a planted bad kind. Unknown keys refused (as
   `world/roam.rs` does for `zone_roam.toml`).
4. **State.** `WorldState` gains `vehicles: HashMap<EntityId, Vehicle>`; vehicles are in the
   AOI grid (`aoi.insert` / `update` / `remove`). `PerConnection` (`world/connection.rs`)
   gains `aboard: Option<Aboard>`; **`conn.pos` stays the world position**, set from the
   vehicle every tick; a passenger's AOI cell is the vehicle's.
5. **`untouchable()`** on `PerConnection` (flying or aboard), replacing `is_flying()` at every
   immunity site: `combat.rs` 54, 55 and 64; `tick/enemy_ai.rs` 50 and 65; `tick/kills.rs`
   121; the gate at `handlers.rs` 701; and any site `grep -rn is_flying` finds by then. List
   them in the session note. Also: a pet's kill pays nothing while its owner is aboard (the
   kill-credit path in `tick/kills.rs`), a guarding pet takes no new targets.
6. **The vehicle step**: a new `tick/vehicles.rs`, called just before
   `movement::run_movement` (`tick/mod.rs` 455). `move_body` (`tick/movement.rs`) returns at
   once for a body aboard. For each driven vehicle, the air step of design 3.4: one candidate
   pose, every hull circle tested over its disc up to the kind's top (`Span { feet: base, up:
   0 }` for the solids, `ceiling` at the top, the flight map at each centre, the ground under
   each disc), taken whole, else the X-only and Z-only poses whole, else held. Reuse
   `mount_step`'s pieces (`mount_floor`, the eased ceiling, `landing_spot`), not the function:
   it moves one point and slides. Track the vehicle's **set-down spot** (the last
   `landing_spot` under its hull's centre), as `Mount::landing` does now.
7. **Boarding and leaving**: a new `tick/boarding.rs` in the place of `mounts::apply_mounts`
   (`tick/mod.rs` 427). Reuse `mounts::mount_refusal` (move it) and add the boarding reach
   along `Obstacles::run_clear` (`obstacles.rs` 997), the vehicle's speed, capacity and who
   may board (decision 3). A boarding runs `spawning::settle_takeoffs`. `Disembark` and every
   vehicle ending: the rules of design 3.7, **never `Obstacles::place`** (it returns the asked
   point when a body fits, climbs onto tops, and searches 40 m with no solids check,
   `obstacles.rs` 933 and `terrain.rs` 515). Check the set-down spot again at the moment of use.
8. **The driver**: the owner at the helm; their Move steers (design 3.4). `driver_ack` is
   their last Move sequence; `sequence` the vehicle's own, rising.
9. **The fan** (`tick/position_fan.rs`): vehicles fan `VehiclePosition` every tick while driven,
   a keepalive while parked (the mob gate, `entity.rs` 1410). Seated passengers' `Position` is
   their world position in 1a (it is a seat, they do not move on the deck); 1c changes it.
10. **Newcomers** (`handlers.rs`, `send_entity_spawn`): the vehicle's spawn before the spawns
    of anyone aboard it, and `PlayerAboard` after each passenger's spawn.
11. **Detach on every server move**: `teleport_to` (`connection.rs` 1241) clears `aboard`, and
    so does every other path that moves a body (respawn, the resurrection summon, Gate, Succor,
    Evacuate's gather, a GM port: `grep -rn teleport_to` and check each). A death aboard: set
    down first, then the corpse (`tick/death_sweep.rs` 222 places it at
    `terrain.support_vec(pos)`). `saved_pos` (`connection.rs` 1225, called by
    `persistence.rs` 75) returns the set-down spot aboard. Refuse aboard: bind (self and
    others), `fly`, `DevFling`, `DropItem`, looting.
12. **The deed**: an item with a `vehicle_kind` (both sides' item tables, the item lockstep
    check), used through `inventory_ops::apply_consumables` as the mount items are now, not
    consumed. One vehicle out per player. **Every tick, whether or not the owner is aboard**,
    a vehicle whose owner no longer holds its deed ends (the owner pays the height if they were
    riding in the air; passengers are set down free). Summoned only where every hull circle is
    clear and in its medium.
13. **Remove** `tick/mounts.rs`, `Flight::mount`, `Mount`; the griffon and ornithopter items
    become deeds of one-seat kinds; a two-seat kind proves passengers.

### Client

1. `data/vehicle_definitions.gd` and `tools/check_vehicle_lockstep.gd` (numbers, and the deck
   prisms byte for byte), added to `tools/check_all.ps1`.
2. The DLL's new signals and sends (`crates/gdext-net/src/lib.rs`), connected by name in
   `autoloads/net.gd`, listed in `tools/check_wire_layer.gd`. **New signals, never a changed
   argument count** on an old one.
3. `RemoteVehicle` (a `RemoteEntity`) and `RemoteVehicleManager` (a `RemoteEntityManager`),
   placeholder models (the `MountModel` pattern, which they replace), never on the camera
   blocker layer (5). Hold a `VehiclePosition` whose spawn has not arrived.
4. Seated passengers drawn at the vehicle's interpolated transform times their seat; the
   player's own body aboard is worked out from the vehicle each frame, **not parented under a
   moving node**. The driver predicts the vehicle with the flight reconciler, keyed by
   `driver_ack`.
5. `/disembark` (`/dismount` as its alias), rows in `tools/check_chat_commands.gd`; the
   aboard refusals in Combat, Spells and Skills as the flying ones are.

### Tests for 1a

- Unit: the load checks; the whole-pose rule (a hull whose bow would cross a face holds, a
  turn into a wall refused, a mast under a bridge refused); set-down at the checked spot;
  every detach path; `untouchable()` at each site.
- Integration (`tests/world/vehicles.rs`, harness `tests/world/common/mod.rs`): an owner and a
  passenger take off and land, both told; a newcomer told the vehicle before its passenger; the
  owner logs out mid-air and the passenger is set down at the checked spot; a Gate from a seat
  not undone; a kill beside the vehicle shares no XP with the passenger.
- **The soak** (`world/fuzzing/vehicles.rs`, beside `fuzzing/mobs.rs`, on the walk soak's
  grounds; a `vehicle` fuzz target in `fuzz/fuzz_targets/` beside `mob_chase.rs`), held to the
  rules of design section 6 that apply to seats. In every `cargo test` at a few seconds,
  `PD_SOAK_*` for more; plant faults one at a time; an hour in WSL (cargo-fuzz runs there,
  under `~/fuzz/server`, not on Windows).
- A client probe of the vehicle and seated drawing, like `probe_player_mount.gd`.

## 2. Slice 1b: boats

*Built 2026-12-15. `vehicles.md`, "As built: slice 1b", says where it differs from this
paragraph: a rapid is held by the water's grade and not by the level tolerance alone, and a
body leaves into the water under the boat's middle.*

The water step of design 3.4 (draft under every circle, every circle on water the flight map
counts landable, the levels within a tolerance so no boat straddles the Coldrun's chute, the
river's current carrying the hull; amend rule A10), a boat's set-down afloat at the nearest
hull circle's centre, boarding from the water, a rowboat of six seats. The soak learns water
(the walk soak already builds lakes and rivers). Tests: a boat held at the chute, carried by
the current, its passengers put afloat when it ends.

## 3. Slice 1c: walking on decks

1. **`PassengerPosition { id, vehicle, deck_pos, deck_yaw, sequence }`** appended; the fan
   sends it to watchers in place of `Position` for a passenger, gated like a mob's; the
   passenger's own echo every tick.
2. **The deck walk** in `tick/vehicles.rs`: the walking rules (`resolve_at` with
   `Span::on_foot`, `stand_top`, `ceiling`, the jump) against the kind's deck prisms (one
   `Obstacles::from_prisms` per kind, built at load) and the deck floor, **held inside the deck
   outline polygon** after every step, jump and slide. A fall on a deck costs nothing.
3. **The client's deck body**: kinematic, like `_swim_step` in `player.gd`, predicting X, Z and
   Y in the deck's frame with the server's rule, sending its direction in the deck's frame;
   better a script of its own than more branches in `player.gd` (1,332 lines). Remote
   passengers at the vehicle's transform times their interpolated deck position. A deck
   position whose vehicle is unknown is held.
4. **An airship kind** with a long deck, rails and a cabin.
5. **The soak** learns walking (every deck position inside the outline, every world position
   the transform of the deck position).
6. **The cost** (design section 4): the step benchmark (release build, one airship, 50
   passengers, 20 walking, 1,200 ticks, under 2 ms at the 99th percentile); the fan's message
   counts against today's baseline; a release run with a dozen real clients, accounts seeded
   straight into the database (registration is throttled to 5 a minute per address), each
   client on its own pumped task, a `Config` hook handing the test the tick-health window.
   Numbers into the session note.

## 4. Traps already met in this project

- `addons/gdext_net/build.ps1` builds from `F:\Projects\server` (the deploy branch), not the
  worktree. Build the DLL by hand in `F:\Projects\server-flight`:
  `$env:RUSTFLAGS = "-C target-feature=+crt-static"; cargo build -p gdext-net --release
  --target-dir target-gdext`, copy `target-gdext\release\gdext_net.dll` into the client
  worktree's `addons\gdext_net\`. Run the client checks with
  `tools\check_all.ps1 -ServerRoot F:\Projects\server-flight`.
- `Obstacles::stand_top` answers `None` for a height that is not finite, infinity included:
  ask with `f32::MAX`.
- A fall a body steers from the air reaches perches and the mountains past the edge: never
  start one from a vehicle.
- `MAX_CLIENTS` is 64: no test or capacity near it.
- Positions are unreliable, spawns reliable: never assume one arrives before the other.
- The headless Godot import must run in the client worktree before its probes see new classes
  (`--headless --import`).
- A test that waits on the wall clock fails under load: measure per tick, as the river test
  learned (2026-12-09).
- A new intent must be placed in `feat/public-hosting`'s exhaustive `intent_class` when that
  branch meets this one.
- Scenery or terrain edits need `tools/export_obstacles.gd` and the terrain exporter run with
  explicit paths: their defaults write the deploy checkout.

## 5. When it is built

The minimum client raised on both sides (rule L4), CLAUDE.md's protocol line moved, rule A12
rewritten for vehicles and a new rule for passengers (with the tests that hold it), a playtest
sheet from `docs/playtest_notes/TEMPLATE_checklist.md` (two seats at least), the session note
(with the `untouchable()` site list and the cost numbers), the To-Do entry, and the planner and
Trello regenerated at the merge. Nothing ships without the user's word; the zip and the
redeploy go out together.
