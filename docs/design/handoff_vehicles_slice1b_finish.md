# Handoff: finishing vehicles slice 1b (boats)

*Written 2026-12-15 by the session that built it, when the weekly Fable allowance ran low
(the user: "get this to a good place that can hand off to Opus, and if Opus cant handle it we
will wait for Fable's tokens on monday"). **Steps 1 to 6 below were done by an Opus session on
2026-12-16** (the user: "Do it all"); "Done on 2026-12-16" says what each came to. What is left
is slice 1c and, at the merge, the items under "When it ships".*

## Done on 2026-12-16

- **1. Reviewed** (`/code-review`, high, both repos): server `e5247c8` and `fb678f1`, client
  `b3a487d` and `0d50282`, then a records commit. Each finding and its fix: `docs/design/vehicles.md`, "The
  review of slice 1b". Two were real rule holes (a boat over a sunken wall a swimmer cannot
  pass; a seat reached through a floor or a roof, older than 1b), one a real client fault (the
  helm's heading corrected back at low frame rates); the rest smaller.
- **2. The water wall is held everywhere:** the fixtures (60 air cases at a 0.6 m wall, the
  wall holding 14, and two shoals) and the soak (the slow barge's scene and an air helm's
  mission at walls of water it cannot climb in a tick). With the open floor read as the ground
  alone the 400 voyages fail at voyage 135, the fixtures test and its unit test fail, and the
  client's step differs.
- **3. The fuzz hour on the final commit**: see the session note's section for its numbers.
- **4. The client's helm**: the three faults written for it, and three more (the ticks owed,
  the heading band, the bend's grade), each fail `probe_vehicles.gd` or `check_vehicle_step.gd`.
  Two of the six first went uncaught (the current left out of the speed the bands are
  measured by, and the heading band), so the probe gained a server on its own clock and the
  fastest river at 15 and 10 frames a second, where both bite.
- **5. Every probe and every check**: see the session note's section.
- **6. Records**: the session note's section, its index row, the design, the rules (A12 to
  A14), the To-Do entry, this file. The planner and the Trello board wait for the merge (the
  branch is not on the deploy branch, so nothing a planner reads has moved).

## Where it stands

- Both repos on `feat/player-flight`, worktrees `F:\Projects\server-flight` and
  `F:\Projects\Project_Dawn-flight`. **Local only: nothing pushed, merged, exported or
  deployed, and none of that happens without the user's word.** Wire `PD_W0034`, unshipped;
  slice 1b changed nothing on the wire.
- Server commits: `4cbeffb` (slice 1a and its review), `31d8ec6` (the deploy branch merged
  in), `05a4647` (slice 1b, boats), `3490a25` (a wall of water is climbed, not flown into).
- Client: slice 1a at `68bcd1a`, the deploy branch merged in at `ee70d72`, slice 1b in the
  commit that carries this file.
- What was built and how it differs from the plan: `docs/design/vehicles.md`, "As built:
  slice 1b". The rules: `docs/reference/invariants.md` A10, A12, A13, A14. The sheet:
  `docs/playtest_notes/vehicles_slice1b_boats_checklist.md` (unrun).
- Green at the end: server 616 unit and 231 world tests, fmt, clippy; client all 28 checks
  (`tools\check_all.ps1 -ServerRoot F:\Projects\server-flight`), `check_vehicle_step.gd` 0
  differ, `probe_vehicles.gd` PASS (129). The soak: 6,000 voyages (5.4 million ticks) ran clean on `05a4647`; a run of 60,000 then stopped at voyage 6,398 on the wall of water (hole (b), the air step); that voyage replays clean on the fix, and the 60,000 were being run again on `3490a25` when this was written (the session note's last line has the result).

## What is left, in order

1. **Review the slice** (`/code-review`, high): the server from `31d8ec6` to its tip, the
   client from `ee70d72` to its tip. It was owed and not run. Read with the exploit lens of
   A12 to A14: a boat as a way through a wall, past a rapid, out of the zone, out of a fight,
   or onto a perch; a seat as a way to earn. Fix each real finding with a test that fails
   without the fix, as slice 1a's review did.
2. **Hold the water-wall rule everywhere it should be held.** Today only the unit test
   `a_wall_of_water_is_climbed_not_flown_into` and a soak of about 6,400 voyages catch it.
   - *Fixtures.* In `world/vehicles.rs`, `step_fixtures`, the air generator's
     `match rng.gen_range(0..20)`: add a scenario with an air hull at rest on the low water
     (level -2.15: south of z = -31.7 on the trench's line x = -40, or in the pot round
     (-40, -25.7)), flown level across the 0.6 m wall onto the -1.55 water. Only the `barge`
     (reach 0.5 m, so 0.55 with the slack) is held by a 0.6 m wall; the other air kinds are
     lifted over it within their reach, which is right. Count the cases the wall held and
     assert a floor on the count, as `FIXTURE_STEPS_PAST` does for boats. Regenerate
     (`PD_WRITE_FIXTURES=1 cargo +1.95.0 test -p projectdawn-server --lib
     the_step_fixtures_are_current`), then `tools/check_vehicle_step.gd` must read 0 differ.
     Then plant the fault on each side and see it fail: the server's `open_floor` answering
     the ground alone (the unit test and the fixtures test fail), the client's `_open_floor`
     answering the ground alone (`check_vehicle_step.gd` differs).
   - *The soak.* In `world/fuzzing/vehicles.rs`, `draw_mission`: give an air helm over water
     near a step (`self.steps`) a mission that comes down onto its floor and then flies level
     and flat out across the step (a new `Plan`), so the 400 voyages of every `cargo test`
     meet a wall of water. Plant the fault and see the 400 fail. The soak's floors are set to
     about a third of what a run counts; a change to what a voyage draws shifts every count,
     so read the report and reset them.
3. **Fuzz again on the fixed commit** (WSL, not Windows; the clone fetches committed tips
   from `/mnt/f/Projects/server`, so commit first). In `~/fuzz/server`: `git fetch origin
   feat/player-flight && git checkout --detach FETCH_HEAD`, `cargo +nightly fuzz build
   vehicle_voyage`, then `cargo +nightly fuzz run vehicle_voyage -- -fork=12
   -max_total_time=3600 -max_len=4096`. Fork mode stops a target at its first crash; the
   crash file is in `fuzz/artifacts/vehicle_voyage/` and replays on Windows with
   `PD_SOAK_VOYAGE_HEX=<its bytes as hex>`.
4. **The client's helm, planted faults.** Three were written for `scripts/vehicle_driver.gd`
   and not rerun on the final tree: the current left out of `advance`, the current left out
   of the speed `record` hands the reconciler, and `record` turning on from `yaw` instead of
   `_yaw_sent`. Each must fail `tools/probe_vehicles.gd`.
5. **Run every probe once** (`docs/reference/commands.md` lists them; only
   `probe_vehicles.gd` was rerun after the last client change), and `check_all.ps1` again
   after any change.
6. **Records.** The To-Do entry, the session note
   (`docs/session_notes/session_2026_12_15_vehicles_slice1a.md`, its last section) and this
   file are current. Not done: a row in `docs/session_notes/README.md` for slice 1b, the
   planner regeneration (`python tools/schedule_detail.py`) and the Trello sync, which the
   session workflow asks for when a status changes.
7. **Then slice 1c** (walking on decks, an airship, the cost measurements):
   `docs/design/handoff_vehicles_slice1.md`, section 3.

## Waiting on the user

- **Bridges.** No boat passes any of the three (a Rowboat needs 2.10 m clear over the water;
  numbers in `docs/design/bridges.md`). Raise the bridges, lower the boat, or leave it.
- **Direction on bridges and boats (user, 2026-12-16), noted, nothing built:** "if a boat is
  small enough to fit, a boat shall go. Boats should have some sort of object outline that
  can be used to measure if it impacts the bridge. However the boats we will be using arent
  going to be little river boat bull shit. it will be larger vessels that wont fit on the
  river. In the future there will be caves that are accessible by boat so all boats,
  regardless of size should be able to pass under objects that are deemed to be passable."
  My reading, to confirm before building: (1) the outline decides, which is the rule as
  built (the hull's circles from its base to its top against every solid); no bridge passes
  the Rowboat only because of the numbers. (2) The real boats are large vessels for open
  water (the coast and ocean design), so the rivers and their bridges are not what the rule
  is sized for, and the Rowboat is a test kind. (3) New: a solid or an opening can be marked
  passable to boats, and then every boat goes through whatever its size (a cave mouth, a
  chosen arch). That is authored data compiled into the server's obstacle file, like the
  standable flag, never the client's word, and a passable thing must lead nowhere a body
  could not otherwise be. Open when it is designed: what the mark attaches to (a flag on a
  solid is my suggestion), and whether a hull gets a height for each part (a mast taller than
  the deck) in place of one top for the whole of it.
- Rapids stop boats; an empty boat does not drift; climbing out always goes into the water;
  the Rowboat is faster than a run. Each is listed in `vehicles.md` under slice 1b's flags.
- Slice 1a's flags (a passenger cannot leave an air vehicle in the air but by `/camp`; the
  boarding filter is not built) still stand.
- The user was offered parallel agents for this work ("swarm it") and did not take it up: do
  not fan the work out to agents unless they say so.
- **The open sea (new, from the review; the user's call before the merge).** The deploy
  branch's coast (shipped 2026-12-16) tires a swimmer past its open sea line
  (`Waters::in_open_sea`). Nothing on this branch knows the line, so once merged a boat would
  cross it freely: the one way to go where a swimmer tires. Either a boat stops at the line
  (`navigable` refuses open sea) or boats may cross it (the user's "larger vessels" direction
  reads as boats at sea, and fatigue is a swimmer's rule); a test either way. **CLOSED
  2026-12-17:** the user removed the open sea's fatigue ("Swimmers don't exhaust in open water.
  See EQ swimming and monster and memories swimming"; `feat/swim-rules`, both repos), so a boat
  crosses the open sea like a swimmer and the plate's hold is its edge. At the merge: a test
  that a boat sailed at the plate's edge over the sea is held there, and `BreathUpdate`'s
  always-false `fatigue` flag dropped with the vehicles' wire bump (PD_W0036 since 2026-12-24).
- When it ships, once, with their word. **Done on the branch by 2026-12-22:** the wire is
  `PD_W0035` and the minimum client 0.11.0 on both sides (the deploy branch holds `PD_W0034` and
  0.10.0); both deploy branches are merged in (the valley: server `9cb25ac`, client `600e8a8`),
  the step's and the deck's fixtures agree with the merged rules, the sheets name the valley's
  places and the water was surveyed on it. **2026-12-24:** the open doors build shipped first with
  `PD_W0035` and 0.11.0, so the vehicles are `PD_W0036` and 0.12.0 since that day's merge (server
  `a6bc287` and `10500c4`, client `6fb7068` and `8041a4d`; `vehicles.md`, "The open doors build
  merged in"; the tips after that night's second read are server `d6296e2` and client `489d4db`
  with its records). **Left for that day:**
  - whatever the deploy branches have gained since, merged in (if a wire change has shipped by
    then, the next id; if a newer minimum client, one above it), and the DLL rebuilt from the
    merged server and copied into `addons/gdext_net/`;
  - `Board` and `Disembark` placed in `feat/public-hosting`'s `intent_class` when it next takes
    the deploy branch in, and its own minimum client moved above;
  - the zip and the redeploy together (no migration, no SQL), then the three sheets, the planner
    and the Trello board.
- **The fixes on this branch that are for holes live on the R720 SHIPPED AHEAD of the vehicles on
  2026-12-23** (user: "the live fixes ahead of vehicles: Go ahead."): the copy described below,
  with one more commit for a relog's cooldowns, is the server's deploy branch at `1f83186`, pushed
  and waiting on the R720's redeploy. This branch has the deploy branch merged in again with its
  own tree kept (`54417c6`) and the cooldown ledger picked on top (`cc127bf`). What follows is how
  the copy was made.
  They were proved apart first: an ordinary redeploy, no zip, no migration, nothing on the wire (what they
  are: `vehicles.md`, "The reviews of slice 1c"). Proved 2026-12-23 in a scratch copy: the deployed
  version (`b4c4df5`) with these commits picked onto it, in this order, and nothing else of this
  branch, builds and passes its whole suite (660 unit and 229 world tests): `eeecd32` (the clock on
  Windows, and the pacing the tests wait by), `22c612c`, `cc5d734`, `ff6e410`, `b079614`,
  `d82015e`, `6d1716a`, `2d3fe3f`, `b6fcbfc`, `074b9d0`, `10df8cf`, the hold that holds in the tick
  it lands (the `acting_direction` part of `256294c`, taken out of that commit by hand), `84fe89a`,
  `acc9efd`, `0bd494f`, `87d212d`, `6dcca1b` and `04c9aad`. By hand in the picks:
  `world/fuzzing.rs`, `fuzz/Cargo.toml` and `fuzz/README.md` name the vehicles' soak beside the
  keep-away one (it stays out); `template` in `fuzzing/mobs.rs` wants `pub(super)`; the vehicle
  test files that `eeecd32` drags along are left out; the lanes of `acc9efd` wanted
  `Obstacles::top_under`, which came with `2f9d4ff`, and the copy takes it out again once `6dcca1b`
  no longer asks it; and `tests/world/spells.rs` is taken as it is here (its interrupted-cast test
  wanted a mana from a bar broken as it began). The copy is kept as a git bundle, twenty-two
  commits on `b4c4df5`, `F:\Projects\flight_renders\ship_ahead_2026_12_23.bundle` (branch
  `live-holes` inside it). It is history now: the deploy branch was fast-forwarded to that copy,
  with the cooldown commit on it, on 2026-12-23.

## Traps met in this slice

- A shell call's working directory resets, sometimes to the main checkout. `cd` into the
  worktree in every command, and never commit in `F:\Projects\Project_Dawn` or
  `F:\Projects\server` for this work.
- `until_says` in `tests/world/vehicles.rs` returns on a timeout without failing: assert
  `says(...)` on what it returned, or the test holds nothing (a planted fault showed it).
- The points a hull is read at are a cross along the world's axes. Anything that tests "is
  the hull on X" by those points alone has room on the slant for a thin thing between two
  pieces of a step. Two holes of that shape were closed here (a wall of water under a boat,
  under an air hull); ask it of every new rule.
- The fixtures file is compared to half a millimetre, not byte for byte, and only cases whose
  answer does not hang on the last bit are kept. After any change to a step: regenerate, then
  run the client's check; a regenerated file that did not change means no case met the
  change.
- `tools/survey_boat_water.gd` reads the rivers' centre lines only.
- New files: `git add -N` at once. Never a bare `git stash`.
