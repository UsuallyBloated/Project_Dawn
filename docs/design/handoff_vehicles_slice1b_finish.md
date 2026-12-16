# Handoff: finishing vehicles slice 1b (boats)

*Written 2026-12-15 by the session that built it, when the weekly Fable allowance ran low
(the user: "get this to a good place that can hand off to Opus, and if Opus cant handle it we
will wait for Fable's tokens on monday"). Everything below was true when the session ended.*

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
- When it ships, once, with their word: the minimum client raised above 0.6.0 (rule L4),
  CLAUDE.md's protocol line to `PD_W0034`, `Board` and `Disembark` placed in
  `feat/public-hosting`'s `intent_class`, the DLL rebuilt from the merged server, the zip and
  the redeploy together.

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
