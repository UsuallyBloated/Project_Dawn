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

## Not done

- Nothing merged, pushed, exported or deployed; the minimum client is not raised (rule L4)
  until it ships. The DLL in the client worktree is built from `server-flight`.
- The planner detail and the Trello board are not regenerated (the To-Do change is on this
  branch only); at the merge.
- The client does not hold the flight map, so at the zone's edge the reconciler pulls a rider
  back. No fuzz target drives `mount_step`. Placeholder models only.
