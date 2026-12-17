# Session 2026-12-14 and 12-15: vehicles, slice 1a (seats)

The user, on the fifteen decisions of `docs/design/vehicles.md`: "1. For now hold it and ship
once with the vehicles 2. who may board: For now anyone. Player should be able to choose who
they allow. Perhaps a "Group", "all", "friends", etc. options for filtering vehicles. but for
now in testing its open by default. 3. your rec sounds great. 4. who drives: all seats should
be accessible by anyone who is allows, this is related to 2. Keep up the great work." Read as:
player flight is held and ships once, with vehicles (decision 15); anyone may board (3); pets
as recommended (13); every seat, the helm included, open to anyone allowed (14). The other
eleven are taken as recommended until the user says otherwise.

Built on `feat/player-flight` in both repos (worktrees `F:\Projects\server-flight` and
`F:\Projects\Project_Dawn-flight`). Local commits only: nothing pushed, merged, exported or
deployed. Server `0970959` (the slice), `6f21397` (the step fixtures), `4cbeffb` (the
review's fixes). Client `90190a7` (the slice), `5259b4d` (the review's fixes). Wire
`PD_W0034`, the id player flight took and never shipped; no migration. Design as built:
`docs/design/vehicles.md`, "As built: slice 1a". Sheet:
`docs/playtest_notes/vehicles_slice1a_checklist.md` (83 rows, two seats), which replaces the
mount sheet. Rules A12 and A13.

## What a player can do

Buy a Griffon Feather (Elara, 1,200 c), a Clockwork Ornithopter Key (Hadrik, 1,500 c) or a
Gyrocopter Key (Hadrik, 2,500 c) and right-click it: the vehicle appears under you and you are
at its helm. W A S D fly where you face, Space climbs, Shift descends, no boost. The griffon
and the ornithopter have one seat and go the moment they are empty; the Gnomish Gyrocopter has
two and waits five minutes. Anyone beside a vehicle may right-click it (or `/board`) to take a
free seat, and `/seat <n>` moves between seats: whoever sits at the helm flies. Getting off is
`/disembark` (or `/dismount`, or the sit key), let only low over ground a body could walk to;
a one-seat vehicle held down onto the ground lets its rider off by itself. The same deed puts
the vehicle away. Everyone in view sees the vehicle and who sits where.

## Server (`server-flight`)

- **The model.** `world/vehicles.rs`: the kinds table (`data/vehicles.toml`, load-checked: a
  kind too fast, too thin, in two pieces, or whose fastest tick outruns its sweep does not
  load), a vehicle's pose, the step an air vehicle takes (`step_air`), where a body may be set
  down (`landing_spot`). `tick/vehicles.rs`: the vehicles themselves, their requests (a deed
  used, `Board`, `Disembark`), their step and their relay. Player flight's `tick/mounts.rs`,
  `Flight::mount`, `Dismount` and `PlayerMount` are gone.
- **The wire** (`PD_W0034`): `Board { vehicle, seat }` and `Disembark` appended to
  `ClientWorldMsg`; `VehicleSpawn`, `VehiclePosition { .., sequence, driver_ack }` and
  `PlayerAboard` to `ServerWorldMsg`. Vehicle ids from `VEHICLE_ID_BASE` (4,000,000,000); the
  pet range is closed below it on both sides.
- **The step.** The helm's Move carries a direction in the world and the driver's facing; the
  vehicle flies the direction at its kind's speed and its heading follows the facing at its
  kind's turn rate. The whole hull moves or none of it: the move and the turn, then each axis
  alone, then the turn in place; the way there tested in pieces no circle can skip a wall
  between; over flyable cells only; never into ground rising faster than a tick's reach;
  stopped by every solid from the hull's base to its top; never over 120 m above its floor.
- **Seats.** A body aboard is where its seat is and gets no Position of its own; it is filed
  in the AOI under the vehicle's position, so a vehicle and its riders enter and leave a
  watcher's view together (the vehicle shown first, then the body, then the seat). A seat is
  taken only alive, on the ground, out of a fight, out of the water, past the 2 s wait, within
  the kind's reach of the hull along a run a body could walk, on a vehicle no faster than a
  run. Taking one settles the world round the boarder as a takeoff does.
- **Leaving.** Everyone who leaves a vehicle is set down on a landing spot (bare, dry ground a
  foot reaches, room for a body): under the vehicle when it is low over one (`Disembark`),
  else the vehicle's set-down spot, the last such spot its middle passed over (the vehicle put
  away, its deed gone, its owner gone, its park time run out, a death, a save). Every server
  move of a body takes it off its vehicle first. Only an owner whose deed went while they
  rode pays for the height.
- **One predicate for "untouchable"** (`PerConnection::untouchable()`: a GM in flight, or
  anyone aboard). The sites, as the handoff asked: `combat.rs` (`can_attack`, both sides, and
  `can_attack_pet_of`); `handlers.rs` (the untouchable gate: a swing dropped, a cast, a skill
  and `/pet attack` refused); `tick/enemy_ai.rs` (the mobs' target list and the unseen list);
  `tick/kills.rs` (`kill_pays`: a kill credited to someone untouchable pays no XP, quest
  credit, faction, alignment or loot; and the XP and journal share); `tick/looting.rs` (the
  coin split and both loot-turn picks); `tick/cast_rules.rs` (nobody is bound in a seat).
  Every `is_flying()` left is about flight itself (the pose, the Move's vertical, `fly off`,
  the movement step, the boarding refusal). Beside it, the aboard gate: drop, loot, bind and
  sit are refused from a seat, and a GM's `fly` and fling do nothing there.

## The soak, and its first find

`world/fuzzing/vehicles.rs` (fuzz target `vehicle_voyage`): a small basin of fields, hills,
crags, a lake, columns, crates, thin walls and decks; four players with a deed each; ticks of
the real vehicle steps, the real handler and the real body step while they summon, board,
steer into and over things, change seats, get off, are hurt, die, quit, lose their deeds and
are ported. After every tick each vehicle must be where one may be, having gone no further
than its kind allows through nothing solid; seats and bodies must agree; a seat must have been
taken only by someone who might; whoever left one must be on the ground at a landing spot,
unhurt unless they let their own deed go in the air. 400 voyages in every `cargo test`;
60,000 ran clean (54 million ticks).

**Its first run found a climb through a deck.** A hull 2.6 m tall that climbed until an
underside stopped it ended a hair inside the solid (its base plus its top rounded over the
underside; a body's 2 m never does), so it would not move from under it, and the next tick's
look overhead no longer saw the solid. A hull now stops `CEILING_GAP` (1 cm) under anything
overhead (`a_hull_stops_a_hair_under_a_deck_and_still_moves`, failing without the gap).

Of 48 faults planted in the server one at a time, 47 fail the 400 voyages and the 48th (the
gap taken out) a run of 3,000, with its unit test holding it in every run.

## The step, held for the client's copy

The client predicts its driver's step with `scripts/vehicle_step.gd`, a second copy of
`step_air` in another language. The server's test `the_step_fixtures_are_current` keeps
`data/vehicle_step_fixtures.txt`: a scenery of its own (a ground with a steep bank, a trench,
a lake, a ramp and a plateau; 87 solids; five hulls) and the server's answer for 800 steps
and 150 hull floors over it, made by scenario (a cliff's foot, the bank, a circle over a
floor's corner, straight at a thin wall, head-high at a deck, under a deck), each kept only if
its answer does not hang on the last bit of a float. `tools/check_vehicle_step.gd` (in
`check_all.ps1`) replays the file through the client's step. 20 faults planted in the
client's step and 5 in the server's each fail their side. The server compares to half a
millimetre, not byte for byte: the hull's frame takes a sine and a cosine, whose last bit
differs between builds.

## Client (`Project_Dawn-flight`)

- `RemoteVehicleManager` (an autoload) holds the vehicles and who sits where;
  `RemoteVehicle` draws one (`VehicleModel`: the two mounts' placeholder models and a
  gyrocopter, built in code, no collider), interpolates the server's positions 100 ms behind
  and puts every rider in their seat each frame; a click box on a physics layer of its own
  (7) makes it right-clickable and stops nothing.
- `player.gd`: aboard on the server's `player_aboard` only. A passenger's Moves carry a
  facing and no direction. At the helm `VehicleDriver` flies the server's step every rendered
  frame with the flight's ease, reconciled by `driver_ack`. A Teleport takes the body out of
  its seat at once.
- `/board [seat | helm]`, `/seat`, `/disembark` and `/dismount`; the sit key gets off;
  Combat, Spells, Skills and the pet panel refuse from a seat before sending; the HUD line
  says "Aboard the ..." or "At the helm of the ...". A deed is an item with a `vehicle_kind`.
- Checks: `check_vehicle_lockstep.gd` (the kinds table), `check_vehicle_step.gd`, twelve
  constant pairs, the wire-layer names, the chat commands; 27 checks in `check_all.ps1`, all
  passing against `server-flight`. `tools/probe_vehicles.gd` (92 checks; 31 planted faults
  each fail it); all 41 probes pass. `tools/shot_vehicles.gd` renders the three kinds.

## Review

`/code-review` (high) on both halves: nothing important, eight small findings. Each was
checked in the code first; seven are fixed (server `4cbeffb`, client `5259b4d`), each
with a test that fails with the old behaviour put back (ten server plants and four client
plants, all caught).

- **A `Board` was an is-it-there test.** An id that named no vehicle got "There is nothing
  there to board." and a real one anywhere in the zone got "You are too far away to board."
  (or the fight's or the wait's line), so a modified client in town could count the vehicles
  out and watch them come and go. Now what the body's own state refuses is said first, a
  vehicle that is not there and one out of reach get one line ("There is nothing in reach to
  board."), and from a seat any other id gets the seat's line. The rule the project already
  holds for inspect, skills and casts.
- **An owner alone could skip the landing.** The deed asked for a landing only from the helm,
  and a step to the passenger seat is allowed in the air: fly up, change seat, use the deed,
  and stand on the ground. Not a way out of anything (the spot is a checked one under the
  vehicle's own path), but it made the landing rule moot for any kind with two seats. The
  owner now lands whatever is theirs to fly: aboard it, with the helm their own or empty
  (`owner_lands_first`). With someone else at the helm, or from the ground, the deed still
  works from any height. The soak's rule follows, and catches the old behaviour inside its
  400 voyages.
- **A driver could camp and keep flying.** A seat counts as sitting and a body aboard never
  "moves", so nothing ended a camp begun at the helm. Steering ends one now, and none begins
  while steering (`PerConnection::steering`); a passenger still camps while carried.
- **A seat number past 255 arrived as "any seat".** `/board 256` was clamped to the wire's
  255. The command no longer makes that number, `request_board` refuses a seat the kind does
  not have ("There is no such seat."), and the DLL sends nothing for a seat outside the byte
  (rebuilt from `server-flight`).
- **A one-seat vehicle held down on a roof or a lake asked to land twice a second**, each ask
  answered "You cannot get off here." It asks once for each time it is held down there.
- A parked vehicle kept its last driver's `driver_ack` where the wire's comment says 0; it
  is 0 with nobody at the helm.
- The vehicle table was read at the first deed's use, inside the tick; it is read at boot
  (`vehicle table kinds=3` on the boot log), so a bad table stops the server where an
  operator sees it.

Not fixed, flagged: **a vehicle taken on the run starts forward at once.** The walking Moves
still on their way when the server seats the body are read as steering for about a round trip
(a metre or two at 16 to 20 m/s); the driver's prediction is then blended onto the server's.
Nothing is gained by it. "Stand still to board" would end it and is a rule the user would
feel, so it is theirs to call.

## Numbers

Server: fmt and clippy (`-D warnings`) clean; the whole workspace green, 602 unit and
229 world tests (seven end to end for vehicles). Client: all 27 checks against
`server-flight`, all 41 probes.

## Flagged for the user, after play

- A passenger cannot leave an air vehicle in the air except by `/camp`; a "bail out and pay
  for the height" option is one answer.
- The boarding filter (all, group, friends) is not built: everyone may board and take a free
  helm.
- Whether a passenger may meditate or memorize in a seat (a seat is not sitting for regen or
  the spell book today).
- The hulls are taller than a body: no griffon through a doorway.
- The sit key means "get off" aboard; there is no key for the next seat.
- A vehicle with a passenger seat puts nobody off when it lands, and is not solid to anyone.
- The client holds no flight map: at the zone's edge the reconciler pulls a vehicle back.
- The camera stays the rider's own (decision 11 said it turns with the vehicle).
- A vehicle taken on the run (above).

## Not done

- Nothing pushed, merged, exported or deployed. At the merge: the minimum client raised on
  both sides (rule L4), CLAUDE.md's protocol line to PD_W0034, `Board` and `Disembark` placed
  in `feat/public-hosting`'s `intent_class`, the deploy branch (the Coldrun build) merged in,
  the planner and Trello regenerated.
- The coverage-guided hour of `vehicle_voyage` in WSL has not been run.
- Slices 1b (boats) and 1c (walking on decks, and the cost measurements) are not started.

## Slice 1b: boats (the same day, later)

Built on the same branches, local. What it is and where it differs from the plan:
`docs/design/vehicles.md`, "As built: slice 1b". What is left of it:
`docs/design/handoff_vehicles_slice1b_finish.md` (the session ended there because the weekly
Fable allowance ran low; the user: hand off to Opus, or wait for Fable on Monday).

1. **Before it.** An hour of fuzzing on the slice 1a commit ran clean (its numbers were not
   kept). The deploy branch was merged into the flight branch in both repos, locally (server
   `31d8ec6`, client `ee70d72`), my call, so the boats were built on the Coldrun build.
2. **The Rowboat**: six seats, 6 m/s, a draft of 0.3 m; its deed the Rowboat Oar, 600 c, from
   Elara. It lies only where all of its hull floats, is carried by the river, is launched at
   the water's edge or from the water, and is left into the water. No wire change.
3. **Two rule holes found and closed, neither by play.** (a) A small fast hull rowed
   slantwise at a wall of water could hop it between two pieces of its step (the points a
   hull is read at are a cross along the world's axes): each piece is now held to the piece
   before it. Found by reasoning over the soak's own bound. (b) The air step asked the ground
   and the solids on a hull's way and never the water, so a hull skimming a low water was
   lifted onto a higher one in one tick whatever the step: old since slice 1a, found by the
   60,000-voyage soak (voyage 6,398) and by the fuzzer (ten minutes in), fixed on both sides
   with a unit test (server `3490a25`).
4. **Found in the tools.** `until_says` in the world tests returns on a timeout without
   failing, so one planted fault (a swimmer summoning a flier) was not caught until the test
   asserted the line. `tools/survey_boat_water.gd` counted the stretch under a bridge as
   floated in its tally (each leg's last sample overshot the leg); fixed.
5. **The zone, by the survey.** All four still waters float a boat; the Lower Coldrun is
   rowed end to end but for the Barrow Bridge; rapids stop boats on the other four rivers;
   **no boat passes any of the three bridges** (a Rowboat needs 2.10 m clear; they give 1.32
   to 2.07 m). The user's call.
6. **Verified.** Server (`3490a25`): 616 unit and 231 world tests, fmt, clippy. Client: all
   28 checks against the server worktree (run before the water-wall fix; `check_vehicle_step`
   and `probe_vehicles` again after it: 0 differ, PASS). Planted faults: 18 in the server's
   boat rules and 12 in the client's water step, each failing. The soak: 6,000 voyages (5.4 million ticks) ran clean on `05a4647`; a run of 60,000 then stopped at voyage 6,398 on the wall of water (hole (b), the air step); that voyage replays clean on the fix, and the 60,000 were being run again on `3490a25` when this was written (the session note's last line has the result). Fuzzing,
   an hour on `05a4647`: `walk` 2.7 million runs and `mob_chase` 0.84 million clean;
   `vehicle_voyage` stopped at 40,020 runs on hole (b) and was not run again on the fix.
7. **Not done** (the handoff has each): `/code-review` of the slice; the water-wall rule in
   the fixtures and in the soak's 400 voyages; the fuzz hour on the fix; three planted faults
   in the client's helm; every probe; the session index row, the planner and Trello.
8. **The 60,000-voyage soak on the fix (`3490a25`) ran clean** (ticks: 54000000), after the session's other records were committed.

## Slice 1b: the review and the checks it left (2026-12-16, an Opus session)

The user: "Do it all, thank yoU!", on the list of what was left of 1b that Opus could do (the
review, the water wall in the fixtures and the soak, the helm's planted faults, every probe, a
fuzz hour, the records; slice 1c left for Fable). Local on the same branches; nothing pushed,
merged, exported or deployed. Server `e5247c8` and `fb678f1`; client `b3a487d`, `0d50282` and
the records commit.

1. **The review** (`/code-review`, high, both repos; each finding and its fix in the design's
   "The review of slice 1b"). Server, seven: a boat rode over a sunken floor a swimmer at the
   surface could not pass (now it goes nowhere a swimmer could not: rule A14); older than 1b, a
   seat was reached through a floor or a roof straight over or under the body (rule A13); a
   climb out with no room under the boat went to an earlier spot (refused now); the set-down
   guard's medium; the wedge outside a bend in a rapid was flat (now as steep as its steeper
   stretch); a diver was told to stand at the water's edge ("Come up to the surface first.");
   the boats and the coast's open sea (below). Client, five: the helm's heading was corrected
   back every few Moves under 20 frames a second (the server turns a Move on for every tick
   until the next arrives, and the helm counted one); the survey's step test and its reasons;
   three in headers and comments.
2. **A session in the middle.** The review's first fixes were made and committed by a forked
   reviewer (server `e5247c8`, client `b3a487d`: the swimmer rule, the boarding rule, the
   climb-out guard, and the handoff's step 2 for the fixtures) while this session read the
   same diffs; it stopped part way through the soak's half of step 2, which this session
   finished. Nothing was lost or done twice; worth knowing that a fork's commits land on the
   shared branch.
3. **The water wall, held everywhere.** The fixtures: two shoals sunk in the still waters and
   60 air cases flown level at a 0.6 m wall of water, of which the wall holds 14 (at least 6
   asserted). The soak: an air helm's mission at the nearest wall of water within 80 m that it
   cannot climb in a tick, and a scene (the slow barge summoned under its owner, flown over the
   lower water, set down and pushed at the wall). The first form of the mission, a third of the
   time for any air vehicle within 20 m of a step, met the wall too seldom: with the fault
   planted the 400 voyages still passed, and instrumenting it showed 76 air missions drawn in
   400 voyages, 11 of them near water with a step. With the scene they fail at voyage 135.
4. **Planted faults, each caught.** Server: the bend's grade, the diver's line, the swimmer
   check, the boarding check, the open floor (its unit test, the fixtures and the 400
   voyages). Client: the ticks owed, the heading band, the current left out of the frame's
   step and of the speed the bands are measured by, the turn from the heading drawn, the bend's
   grade. Two of the client's first went uncaught: the probe's server ticked in step with the
   frames and its river ran at 0.9 m/s, where neither band is needed. The probe now flies a
   turn at 60, 15 and 10 frames a second against a server on its own clock (its ticks on the
   frames' edges and half a tick off them) and drifts in the fastest current a river may have
   (1.3 m/s): never corrected.
5. **Verified.** Server (`fb678f1`): fmt, clippy, 619 unit and 231 world tests and the rest of
   the workspace. The 400-voyage soak; the 60,000-voyage soak ran clean (54 million ticks, 3,987 of them a hull pushed at a wall of water it cannot climb; 210 s). Client: all 28
   checks against the server worktree; every probe once, all 42 passed. Fuzzing, an hour in
   WSL on `fb678f1`, clean: `vehicle_voyage` 429,838 runs (it stopped at 40,020 on the
   wall of water the last time), `walk` 2,284,241, `mob_chase` 698,762; no crash, out-of-memory
   or timeout.
6. **For the merge** (the handoff's "When it ships"): the coast took `PD_W0034` on the deploy
   branch, so this branch takes `PD_W0035`; the minimum client goes above 0.7.0, and the
   hosting branch holds 0.8.0 for itself; **the open sea is the user's call**: nothing here
   knows the coast's fatigue line, so a merged boat would cross it freely.
