# Session 2026-12-12: player flight

The user: "I want us to build a flying system for the game. Something that allows a character
to hop in a small airplane or a creature and zip around under their own control. This is likely
a chore for Fable." (recorded as a To-Do entry), then "Take your time and build it. dont worry
too much. its for fun."

Built on `feat/player-flight` in both repos, from the deploy branches (server `31b9238`, client
`238b9e6`), in new worktrees `F:\Projects\server-flight` and `F:\Projects\Project_Dawn-flight`.
Local commits only: nothing pushed, merged, exported or deployed. Design as built:
`docs/design/player_flight.md`. Sheet: `docs/playtest_notes/player_flight_checklist.md`. Rule A12.

## What a player can do

Buy the Clockwork Ornithopter Key (Hadrik, 1500 c, 20 m/s) or the Griffon Feather (Elara,
1200 c, 16 m/s), right-click it and fly: WASD where the camera faces, Space up, Shift down, no
boost. Land by holding Shift onto the ground, `/dismount`, or using the item again near the
ground. Other players see the mount under the rider, wings beating, the rider seated.

## Server (`server-flight`)

- Wire `PD_W0034`: `ClientWorldMsg::Dismount` and `ServerWorldMsg::PlayerMount { id, kind,
  speed }`, both appended last. Getting on is a `UseConsumable` of the mount item.
- `Item.mount_kind` and `flight_speed` (`items.toml`, two new items; Hadrik and Elara stock
  them); `Item::is_flying_mount` holds the speed inside 5 to 40 m/s.
- `world/flight_map.rs`: where a rider may fly (cells within 120 m of ground a foot reaches
  from the town, plus enclosed holes, never the plate's outer ring) and land (that ground).
  Built lazily on the terrain (`Terrain::flight_map`). The roam map's flood can now count water
  as floor (`RoamMap::build_floors`). The margin was 40 m first; the printed map showed the
  Greywood ridge closed to riders except through the pass, so it is 120 m.
- `Flight` gained `mount: Option<Mount>` (the kind, the item, the last landable spot, which is
  where a rider is saved). `movement::mount_step` moves a rider: the flight map an axis at a
  time, ground rising faster than a tick's reach is a wall, every solid stops it, between its
  floor (ground, a top, a lake's surface) and 120 m over it.
- `tick/mounts.rs`: getting on (refused in a fight, while falling, held, dead, or within 2 s of
  the last change), getting off (within 3 m of the floor over landable ground, then a harmless
  drop), and the relay that tells the rider and the players in view, and drops a rider who no
  longer holds the item into a real fall. The takeoff's world effects (hate wiped, pets stood
  down, song stopped) moved into `spawning::settle_takeoffs`, shared with GM flight.
- `combat::can_attack`: no PvP to or from a flier. `Sit` refused on a mount.
- Tests: 9 unit (the flight map on three grounds and the real zone, the step, the refusals,
  PvP, the mount items) and 2 integration with real clients (`tests/world/mounts.rs`). The
  whole workspace green: 583 unit, 224 world. fmt and clippy clean.

## Client (`Project_Dawn-flight`)

- `player.gd`: a rider flies on the server's `player_mount` only, through the GM flight code
  (`_take_off` factored out of `start_flight`), with no boost and `_mount_move` predicting the
  server's step (not the flight map); landing asks (`request_dismount`); a Teleport or a death
  ends the ride. Three lockstep pairs (`MOUNT_MAX_HEIGHT`, `MOUNT_LAND_HEIGHT`,
  `MOUNT_RISE_SLACK`).
- `scripts/mount_model.gd` (`MountModel`): the ornithopter and the griffon from primitive
  meshes, wings beating and a propeller spinning, no collider; a mounted body is drawn seated.
  `RemotePlayer.set_mount`, routed by `RemotePlayerManager`.
- `Net.world_player_mount`, `Net.dismount()` (both by name); `MountManager.summon` sends a
  flying mount's use; `ItemData.mount_kind` / `flight_speed`; two `.tres` items; the vendor
  lists; `/dismount`.
- Checks: all 25 pass against `server-flight` (the item, vendor, wire-layer, constant and chat
  checks among them). New probe `tools/probe_player_mount.gd` (23 checks); the GM flight,
  reconciler, camera-arm, pose and plate-edge probes pass unchanged. `tools/shot_mounts.gd`
  renders the mounts (`F:\Projects\flight_renders`).

## Review

`/code-review` (high) on the server commit `46299f9`: ten findings, four important, six
nits. Each was checked against the code before fixing; all are fixed in server `9fcfc6d`
and the client's `_mount_move` (its `_mount_room` mirrors the server's), and each fix has a
test that fails with the fix planted back out (six unit plants, one integration plant).

- **A caster could fly off a PvP fight.** The lockout read only blows dealt and taken;
  `last_attack_at` is set by swings and skills, not spells. A new `last_hostile_cast_at` is
  stamped where a hostile cast (ENEMY, AOE, PET_CHARM) is accepted, and the lockout reads it.
  Kept apart from `last_attack_at`, which also drives the regen lockout.
- **A rider could be let down, or saved, on a top no foot reaches** (a crag at the
  mountains' foot, a tall tor tier, a roof): the landable test was per ground cell, and the
  floor was the highest top. Now `movement::landing_spot`: landable, dry, bare (no top of a
  solid over the spot) and room for a body; the dismount sets the body on that ground (the
  old harmless drop could be steered onto a nearby low top). Found on the way: `stand_top`
  treats an infinite height as not a number and answers `None`, so a first version of the
  bare check (asking with `f32::INFINITY`) passed everything; it asks `f32::MAX`.
- **Dropping the mount's item over the mountains or a crag left the rider there.** A lost
  mount now sets the rider down at `Mount::landing` (a Teleport) and charges the fall from
  their height over the floor where they were (nothing over cushioning water).
- **Ground rising under a deck put the rider's head into it.** With the fault back in, the
  obstacle rule then threw the rider 2.4 m sideways under the rest of the deck in one tick
  (the review expected a climb up through it; both are the same hole). The step is refused
  when the floor would be above the room under the underside, as for a body on foot.
- **The flight map was built inside the first rider's tick** after each boot; it is built at
  boot now (`flight map flyable_share=...` on the boot log).
- A takeoff from under water saved the rider on the lake bed: no takeoff while swimming.
- Off a high plateau the rider dropped up to 100 m in a tick: the mount's ceiling now comes
  down a reach a tick (the client mirrors it).
- A rider's pet on the ground could not be touched in PvP (the pet gates asked
  `can_attack` of its flying owner): `combat::can_attack_pet_of` at the five pet gates.
- Three doc comments sat on the wrong items; the margin comment said 80 m for 120.

Left as it is (the design's Flagged list): the ground lifting a rider on top of its own step
lets it cover up to 1.4 times its speed up a 45 degree slope; refusing every rise would
stall a rider against every hill, and it is no way out of anything.

After the fixes: 586 unit and 224 world tests, fmt and clippy clean; all 25 client checks;
the mount, GM flight, reconciler, camera-arm, pose and plate-edge probes pass. The checklist
is 49 rows (seven new: the spell lockout, the swimming takeoff, the plateau descent, the
roof and crag and bridge refusals, the landing on open ground, the lost mount over the
mountains, the rider's pet in PvP; the tarn landing now expects a refusal).

## Not done

- Nothing merged, pushed, exported or deployed; the minimum client is not raised (rule L4)
  until it ships. The DLL in the client worktree is built from `server-flight`.
- The planner detail and the Trello board are not regenerated (the To-Do change is on this
  branch only); at the merge.
- The client does not hold the flight map, so at the zone's edge the reconciler pulls a rider
  back. No fuzz target drives `mount_step`. Placeholder models only.

## Vehicles designed (2026-12-13)

The user, after the review: a solid vehicle design and a fuzzing tool; then "multiple
characters should be able to ride on the same vehicle and move around on the same vehicle
without killing the server", with Space Engineers and Star Citizen as references, then "Go
ahead with the design doc" before resting. Researched (Star Citizen's local physics grids and
what they cost; Space Engineers' sim speed and PCU budget; WoW's transports, `TransportInfo`
and vehicle seats; EverQuest's boats; SWG's deeds and garages; Lineage II's siege mounts) and
read the code it sits on (entity id ranges, the AOI grid, the position fan: every player's
Position goes out every tick, standing or not). Written: `docs/design/vehicles.md`, fourteen
decisions in its section 9. Nothing built; player flight's ship is held so the wire bumps
once, with the vehicles' slice 1.

## The vehicle design reviewed and handed off (2026-12-13, night)

The user, heading to bed: "Please take time and review the plan. i want this to be ironed out
and ready when Fable becomes available." An independent reviewer read `vehicles.md` against
both worktrees; its seventeen findings were checked in the code (the ones checked by hand:
`place`'s early return, its climb onto tops and its 40 m search; the pet range open above
`PET_ID_BASE` on both sides; `MAX_CLIENTS` 64; positions unreliable and spawns reliable; the
registration throttle; `run_clear`; the five `is_flying()` immunity sites) and folded into the
design (its section "The review of 2026-12-13" lists them). The worst were exploits the
first version would have built: a passenger set down by `place` onto a top no foot reaches or
through a wall; stepping or jumping off a deck into the air; a mast or a head carried through a
bridge; boat passengers earning XP while untouchable; a pet farming for an owner nobody can
touch; a port undone by the next vehicle step. Slice 1 split into 1a, 1b and 1c; a fifteenth
decision (hold player flight or ship it now). Found by me on the way: a corpse is placed on the
floor under the body (`death_sweep.rs` 222), so a death in the air could leave one on a crag top
or past the edge; no way to die in the air is known on this branch, and slice 1a closes it.
Written: the revised `vehicles.md` and the build handoff `handoff_vehicles_slice1.md`. Nothing
built.
