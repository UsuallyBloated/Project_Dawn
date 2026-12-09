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

## Left

- The user's eye on the glide's two rates and the underside, in play.
- The pose relay's look in play (`pose_relay_checklist.md`), and my three numbers: a seat at
  40% height, the crouch's lean, the swimmer's depth.
- Still flagged: Enduring Breath, breaking up the mountains' foot cliff, the WSL fuzz hour on
  the `walk` target, the minimum client not raised. Nothing is shipped: the user's "we arent
  done yet" stands.
