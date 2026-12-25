# Session 2026-12-24: the open doors build merged in under the vehicles

The user, on the offer to bring the vehicles branches up to the deploy branches: "Go ahead with
the merge." Then, while it ran: "Will this allow me to redeploy the flying and building work at
the same time? If so I would like the redeploy command when you are done."

Both repos, on `feat/player-flight` (worktrees `F:\Projects\server-flight` and
`F:\Projects\Project_Dawn-flight`). **Local commits only: nothing pushed, merged into a deploy
branch, exported or deployed.** Shipping the vehicles is still the user's word to give.

## 1. What was merged

The deploy branches as of 2026-12-24: server `e8512e1` (the open doors build: the interiors and
doors of Coldrun, the live holes of December 23, the login on a deck), client `ef3a400` and then
`123c890` (records). The vehicles had been built on wire `PD_W0035` and minimum client 0.11.0,
the numbers the open doors build shipped with, so they move up: **wire `PD_W0036`, minimum
client 0.12.0**, on both sides.

| Repo | Commit | What |
|---|---|---|
| server | `a6bc287` | the merge: eleven conflicted files, three compile fixes, the deck fixtures recorded again |
| server | `10500c4` | where a door and a vehicle meet: three rules, each with its test |
| server | `222f227` | tests only: two soak rules corrected, found by the long runs (section 5) |
| client | `6fb7068` | the merge: eight conflicted files, the deck walk brought into step |
| client | `8041a4d` | the client's share of the three rules |
| client | `4d8cab1` | the deploy branch's newest records commit merged in |

The merge and the new rules are separate commits on purpose: the merge decides nothing new.

On the wire the doors' messages keep the places they shipped with and the vehicles' follow:
`UseDoor`, then `Board` and `Disembark`; `DoorState` and `DoorStates`, then `VehicleSpawn`,
`VehiclePosition`, `PlayerAboard` and `PassengerPosition`. The world loop runs the doors, then
the vehicles, then the movement. Physics layer 6 is the doors', layer 7 the vehicles' click
boxes.

A deck walks by the ground's own step, which the interiors changed (a body's floor counts its
width; a jump up a step is taken as a jump). So the deck step fixtures were recorded again (276
of 688 lines moved, most in the last digit) and the client's `DeckWalk` follows: its `_vertical`
takes a rising body's floor as the server does, and its solids use `ZoneObstacles`' own box cull
(the parent gained one, and declaring it again was a parse error).

## 2. Where a door and a vehicle meet

The two builds were made apart. Read together with the exploit lens, three things were wrong.
None is live: neither build had the other.

1. **A rider's click on a door was answered with the flier's words.** Nobody works the world
   from a seat or a deck. The server refuses a rider's `UseDoor` with the rider's own line ("You
   cannot do that while aboard."); the client asks nothing and says the same line.
2. **A door could shut on a vehicle.** A leaf is a solid once it is shut, so a door that closed
   on a hull standing in its doorway left the vehicle inside a wall, unable to move. A door now
   waits for a hull as it waits for a body (`doors::doorway_held_by_hull`: every hull circle, at
   every height the hull fills), by itself and for a hand alike; the hand is told "Something is
   in the doorway." A body aboard counts as standing where its vehicle has it.
3. **A doorway could be the spot a vehicle remembered for setting people down.** A vehicle keeps
   the last spot that answered (`Vehicle::set_down`). Had that been a doorway whose door then
   shut, nobody aboard had anywhere to be put, and the guard behind it sends them to the town's
   arrival point: a free trip home from wherever a door stands. A doorway is never a set-down
   spot now, on the ground or in the water, open or shut (`Obstacles::in_doorway`), so what a
   place answers does not change when a door moves.

With them, an open leaf is no floor (`top_under`, both sides).

Tests: `a_door_stays_open_for_a_hull_in_its_way`, `a_door_that_may_shut_is_never_in_a_hull`
(every kind of vehicle over a grid of poses at a gate),
`a_doorway_is_no_spot_to_set_a_body_down_open_or_shut`, and with real clients
`a_door_does_not_shut_on_a_vehicle_and_is_not_worked_from_one`. Five faults planted one at a
time (a doorway allowed as a spot, the hull read at its base only, the door shutting by itself
on a hull, a hand shutting it on a hull, the rider told the flier's line) were each caught by
one of them; on the client, the rider check taken out fails `probe_doors.gd`.

The interiors' note for this merge, "a deck that moves must count as a door that moved", does
not apply: that memory (`PerConnection::no_way_out`) is of a body the movement step found no way
out for on the ground, and bodies on the ground do not collide with vehicles. A deck's solids
are its own, in the ship's frame.

## 3. Checks, on the committed tips

Server `10500c4`:
- fmt clean; clippy clean, with and without the fuzzing feature
- 783 unit tests and 17 soaks; protocol, wire layer, auth, ledger, persistence, migrations
  (again on `222f227`, whose changes are to the soaks only)
- 256 tests with real clients, run alone (1 ignored, as before)
- the plain merge `a6bc287` by itself: 780 unit tests and 17 soaks, the small suites

Client `4d8cab1`, against that server, with the wire layer built from it:
- all 35 checks (`check_all.ps1 -ServerRoot F:\Projects\server-flight`)
- all 65 probes (`probe_all.ps1`; `probe_vehicles` now runs on the real clock with the others
  that measure against it, since it failed two checks under the runner's fixed frame rate)

Long runs on the merged server: see section 5.

## 4. Flagged, not built

- The voyage soak's sceneries have no doors. The property test and the test with real clients
  hold rule 2; a soak with doors in it is the next step.
- The client's look for a door under a parked vehicle's click box has no probe check of its own
  (a sheet row asks for it).
- A hull at rest on a shut gate's top hangs in the air when the gate opens, until it next moves.
- A parked vehicle holds a door open for as long as it stands in the doorway. Harmless while
  doors have no locks; to be looked at when they do.
- Carried: the leaning valley rocks (about one chase in sixty), buffs ending at a relog, a
  relogged gem drawn as ready.

## 5. Long runs, and the two things they found

On the merged server, release builds:

| Run | Result |
|---|---|
| 200,000 walks (`PD_SOAK_WALKS`, 40.5 million ticks) | clean |
| 20,000 chases (`PD_SOAK_CHASES`) | clean |
| 20,000 keep-aways, and 20,000 with doors on every ground | clean |
| 20,000 ways (`PD_SOAK_WAYS`) | clean |
| every solid in the zone, a body put in it (`PD_ZONE_PLACEMENTS=all`) | clean |
| what a placement costs (`how_long_a_placement_takes`) | Coldrun: 309,174 placements, 17 microseconds on average, 36 over 10 ms; the camps' respawns 33,750, none over 1 ms. As on the deploy branch. |
| 60,000 voyages (`PD_SOAK_VOYAGES`, 54 million ticks) | stopped at voyage 684, then clean with the soak's rule corrected (below) |

Fuzzing in WSL on the first committed tip stopped two of four targets within minutes. Neither
stop is a fault of the game's; both were the soaks' own rules, and both are kept as tests
(server `222f227`).

**The voyage soak's jump rule.** Its book said a body in the air on a deck is never more than a
jump over where it left its footing. Since the interiors, the ground's rule is that a jump up a
step is taken as a jump (`fall::vertical_step`: a rising body that meets a floor is carried onto
it and keeps rising), and a deck is walked by the ground's rule. So on a deck a body can now
peak about 1.4 m over its footing where it peaked 1.225 m: carried onto a top within a step of
where it jumped, it rises on from there. Nothing new is reached by it (stepping onto that top
and then jumping reaches higher), and the deck's outline is a wall at every height. The book now
asks what the rule allows and no more: in one tick a body in the air goes up by its own speed,
or is carried onto a top no more than a step over where it left its footing; and it is never
more than a step and a jump over there. The bug the old line guarded against (the step going up
with the body, so that a jump mounted what stood a jump and a step up; the review of
2026-12-22) was planted back and is caught by the first of those.

**The walk soak, and a find in the open doors build as shipped.** A GM who had flown into a
rock was flung, in there, up to where a slab's underside stopped his head, a centimetre short
of the rock's top. The soak counts a top within two centimetres over a body's feet as the floor
it stands on, so it took him for a free body standing on the rock and asked of him what it asks
of one: not to fall through that floor, and to have room where he came to. The server cannot
stand a body on a top its head has no room on, and let him back down into the rock he was in,
which is right. The soak now counts a top as a body's floor only as far over its feet as its
head has room. The walk is the eighth of the found walks and fails with the soak as it was; a
real fault planted in the fall step (a falling body lands on the ground only) still fails the
walk soak at once.

**The same walk fails the same way on the deploy branch (`e8512e1`)**, so the gap is in the
open doors build's own soak; its fuzz hour ran on another corpus and never reached it. Only
flight and a fling, a GM's two tools, lead to that place, and what the server does there is
right, so it is no reason to hold the redeploy. The correction is on this branch; it reaches
the deploy branch when the vehicles ship, or by a cherry-pick of the walk half of `222f227`.

After the corrections: 200,000 walks and 60,000 voyages clean, 783 unit tests and 17 soaks,
fmt and clippy clean.

**How the fuzz hours ended.** The first hour, on `10500c4`: `mob_chase` 332,518 runs and
`mob_keep_away` 204,412 runs, clean; `walk` and `vehicle_voyage` stopped on the two soak rules
above. The second hour, on `222f227` with those corrected: `walk` 646,553 runs and
`vehicle_voyage` 170,566 runs, no crash, timeout or out-of-memory. The review's fixes
(section 8, server `d6296e2`) came after that hour, so `vehicle_voyage` was given a third hour
on that tip: 289,529 runs, no crash, timeout or out-of-memory. (`walk` was not run again: the
review changed nothing the walk soak plays.)

## 6. Records

`docs/reference/invariants.md` (A13: a doorway is no spot; A18: a door and a vehicle),
`docs/design/vehicles.md` ("The open doors build merged in"), the handoff, the three vehicle
sheets (the new wire and client numbers; four door rows on the decks sheet, its section 9),
the vehicles entry in the To-Do. Section 8's findings are in the same places.

## 7. To ship both in one redeploy

(Written before section 8; the tips to ship are now server `d6296e2` and the client tip that
carries this note.)

The R720 still runs `b4c4df5`. What is on the deploy branches today is the open doors build
(`e8512e1`, minimum client 0.11.0, zip `b39dd2a`). For one redeploy to carry the vehicles too,
they have to be shipped first: both `feat/player-flight` branches pushed to the deploy branches
(each is a fast-forward as of this note), the wire layer built from the deploy server, a new zip
exported, and the boot rehearsed. The boot line would then read `min_client=0.12.0`, and the
`b39dd2a` zip would be refused at login from the first start.

## 8. The merge read by five more readers (late evening)

The user allowed Opus assistants for this once ("if it would be beneficial for you to swarm
this issue with some Opus 5.6 assistants, you have my authorization"). Five read-only readers,
one seam each: the wire, the client, movement with decks and placement, doors against vehicles,
and the message handlers. Each finding was then checked in the source and, where it was a
fault, fixed with a test that fails without the fix. None is live: every one needs both builds.

**Fixed.**

1. **A door worked, or a bag looted, from the seat, in the tick of boarding.** The handler
   refuses a rider's `UseDoor` and loot when the message arrives. But a message that arrives
   while the body still stands on the ground is only stored, and the door and loot steps run
   after the boarding step in the same tick: `Board`, `UseDoor` and `LootAll` sent together
   were all done, the last two by a body already in its seat. The door step and both loot steps
   now ask again when they act (`handlers::untouchable_refusal`, one home for "aboard or
   flying" and its line). Test with real clients:
   `what_is_asked_in_the_tick_of_boarding_is_not_done_from_the_seat`; with the door step's
   check out it fails "the gate was worked from the seat", with the loot step's out "the loaf
   was taken from the seat". (The loot-to-cursor step has the same check and no test of its
   own.)
2. **A vehicle could set its riders down inside a closed house.** `landing_spot` asked whether
   the sky was open over the POINT under a body's middle. A point fits through a crack between
   the two halves of a roof, and Coldrun's roofs have such cracks. Measured on the town before
   the fix: 14 sampled spots along one waterfront house (`waterfront_9_0`) where no foot comes
   with the doors shut. A way into any room, and past a lock when doors have them. The question
   is now asked of a body's whole width (`Obstacles::bare_over`), and going aboard from below
   asks for no underside over a body's width either (`nothing_between`), so a hull resting on a
   roof is not boarded through the crack from inside. Tests:
   `a_crack_between_two_roofs_is_no_way_down_and_no_way_aboard`, and over the real town
   `a_vehicle_sets_nobody_down_where_no_foot_comes_with_the_doors_shut` (every landing spot in
   and about each of the 75 buildings is ground the real step walks to from the street with
   every door shut: 12,252 spots, none unreached; with the old rule planted back it fails on the
   fourteen).
3. **A leaf hung over open ground changed what the ground under it answered.** An open leaf is
   no floor, so a door hung 2 m or more over bare ground made the ground under it a set-down
   spot only while it stood open. `bare_over` counts a leaf open or shut. Test:
   `the_ground_under_a_hung_leaf_answers_the_same_open_or_shut`.
4. **The client stood a rising body on a step.** On a deck the server carries a jumping body
   onto a step and lets it rise on; the client's correction (`DeckWalker._put_right`) stood it
   there, a visible hitch in a jump beside a ship's stair. It leaves a rising body in the air.
   Two checks in `probe_deck_walker.gd`.
5. `tools/shot_windows.gd` still gave the breath signal its removed third argument.

The scan behind (2), on a 0.1 m grid over Coldrun: 9,434,443 landing spots by the old rule,
56,692 of them with part of the body under a standable top; 9,377,750 by the new rule, none.

**Wrong in my own records.** The merge commit `6fb7068` says a left click "still stops at a
door". It does not: a left click passes through every door, as on the deploy branch, and only
the right click works one. The code is right; the sentence is wrong.

**Found and not touched (the user's calls).** All older than both builds unless marked.

- A relog brings a Beast Master's warder back at full health at once: its respawn timer is not
  in the cooldown ledger that the live holes build added for spells and skills.
- A relog clears the ten seconds "in a fight" that stop a body going aboard (vehicles branch
  only). Low: a clean quit is an instant exit by the user's decision of 2026-12-01.
- `Consider` has no range or view check, so a client can ask which mob ids are alive anywhere
  in the zone, and ids are handed out in order.
- `/pet attack` on a player's id answers "Unable to attack <name>." from anywhere: an id to
  name map and an is-online test, of the kind closed for spells and skills in October.
- Merchants, quest turn-ins and the bank work from a seat within the NPC's range. Not refused,
  on purpose so far: a design question, not a hole.
- Three spots on the quay (about (-770, 793)) are nooks a set-down body must jump out of.
  `landing_spot` runs every tick for every vehicle, and the search that would rule them out
  costs up to tens of milliseconds a call, so it was not added.
- A hole in a roof wider than a body would still be a way down. The town proof above finds
  none today and fails if scenery ever makes one.

**No findings:** the wire (every message, both sides, in order), movement with decks and
placement (no lifting by a chain of bodies, the deck's outline holds at every height, the login
clamp is guarded, a body saved aboard comes back at the set-down spot).

**On the final tips** (server `d6296e2`, client `489d4db` and the records commit after it):

- server: fmt clean, clippy clean with and without the fuzzing feature, 786 unit tests and 17
  soaks, the small suites, 257 tests with real clients run alone (1 ignored, as before), 60,000
  voyages clean
- planted faults for the review's fixes, each caught by its test: the door step's check out,
  the loot step's out, the point-wide underside back in `nothing_between`, open leaves skipped
  in `bare_over`, the point rule back in `landing_spot` (the town proof: 14 unreached spots)
- client: all 35 checks against that server, all 65 probes, every rule's named tests found
  (46 rules, 524 names)
- the boot rehearsed on a copy of the dev database: `build="d6296e2" min_client=0.12.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash a45ef5341205
  obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash db4793308c8d`, then the
  water line, `wandering wildlife ... slots=89 animals=113`, `flight map flyable_share=75.7%`,
  `vehicle table kinds=5`, `ledger check mismatches=0`; no error

Three rows added to the decks sheet's section 9 (getting off over the roofs of Coldrun,
boarding from inside a house under a hull on its roof, a jump at the airship's stern step).
Rules A12, A13 and A18 carry the new sentences and the four new tests.

## 9. Shipped (2026-12-25, morning)

The user, asked whether to ship the vehicles so that one redeploy carries flying and buildings
together: "Excellent work. Go ahead."

- Neither deploy branch had moved overnight. Before the push, on the vehicles branch: the
  testers' guide and checklist name the vehicles (a paragraph at the head of the guide, rows in
  its controls and commands tables, what to hammer on; ten rows on the checklist, 29l to 29u),
  and the project notes name `PD_W0036` (client `4aa36ce`).
- Both deploy checkouts fast-forwarded to `feat/player-flight`: server `d6296e2`, client
  `4aa36ce`. Verified there before pushing: fmt and clippy clean (both feature sets), 786 unit
  tests, 17 soaks, the small suites, 257 tests with real clients run alone; the wire layer
  built from the deploy server; an `--import`; all 35 client checks and all 65 probes.
- Pushed by name, server first: `e8512e1..d6296e2` and `123c890..4aa36ce`.
- The zip: `builds/ProjectDawn-alpha-4aa36ce.zip`, 182,263,636 bytes, stamped `4aa36ce`, a
  release export from the clean pushed checkout. Unpacked into a scratch folder with its own
  `APPDATA`: a plain boot with nothing in the game's log (the engine's own lines at the end are
  from the timer stopping it), and from inside the pack `check_wire_layer` (complete),
  `probe_vehicles`, `probe_decks`, `probe_deck_walker` (25), `probe_doors`, `probe_town`,
  `probe_zone_world_loads`, `probe_standing_on_scenery`, `check_zone_scenery`,
  `check_interiors` and `check_vehicle_lockstep` all pass.
- The boot rehearsed with the deploy checkout's release binary on a copy of the dev database:
  `build="d6296e2" min_client=0.12.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m,
  floor -60, hash a45ef5341205 obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors),
  hash db4793308c8d`, the water line, `wandering wildlife roamers=on slots=89 animals=113`,
  `flight map flyable_share=75.7%`, `vehicle table kinds=5`, `ledger check mismatches=0`.
- A trap met: PowerShell 5.1's `Compress-Archive` writes backslashes as the zip's path
  separators. The zip was made again with Python's `zipfile`, with forward slashes, as the
  earlier zips have.
- Records: the vehicles entry in the To-Do, a line each on the interiors, live holes and
  login-on-a-deck entries (the one redeploy now carries all four), the five sheets that name
  the build to run on, the planner (rows b15, o10 and v15; o8 and o9 point at o10).

**Left, the user's:** the redeploy and the zip to every tester in the same hour. From the first
start on `d6296e2` every zip before `4aa36ce` is refused at login. No migration, no SQL.

```
sudo -u projectdawn -H bash
cd /opt/projectdawn/src && git pull && cargo build --release
exit
sudo systemctl stop projectdawn
sudo -u projectdawn cp /opt/projectdawn/src/target/release/projectdawn-server /opt/projectdawn/projectdawn-server
sudo systemctl start projectdawn
journalctl -u projectdawn -n 20 --no-pager
```

**Left for the other branches:** `feat/public-hosting` (takes the deploy branch in, places
`UseDoor`, `Board` and `Disembark`, and goes above 0.12.0), `feat/portal-pit`,
`feat/gnome-animation` (the riding pose).
