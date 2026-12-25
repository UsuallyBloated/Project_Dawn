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
fmt and clippy clean. The fuzz hour on `222f227` (`walk`, `vehicle_voyage`) and the first hour's
two mob targets: see the To-Do entry for how they ended.

## 6. Records

`docs/reference/invariants.md` (A13: a doorway is no spot; A18: a door and a vehicle),
`docs/design/vehicles.md` ("The open doors build merged in"), the handoff, the three vehicle
sheets (the new wire and client numbers; four door rows on the decks sheet, its section 9),
the vehicles entry in the To-Do.

## 7. To ship both in one redeploy

The R720 still runs `b4c4df5`. What is on the deploy branches today is the open doors build
(`e8512e1`, minimum client 0.11.0, zip `b39dd2a`). For one redeploy to carry the vehicles too,
they have to be shipped first: both `feat/player-flight` branches pushed to the deploy branches
(each is a fast-forward as of this note), the wire layer built from the deploy server, a new zip
exported, and the boot rehearsed. The boot line would then read `min_client=0.12.0`, and the
`b39dd2a` zip would be refused at login from the first start.
