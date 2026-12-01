# Session 2026-11-30 (night): the walk soak

The user, heading to bed after the plate's-edge redeploy: "getting some rest. got something
to work on?" I said what I would do and did it unattended: a soak of the movement step, the
same shape as the bank soak of 11-28, and an hour of fuzzing on it. **Everything is local on
a side branch in the server repo. Nothing was pushed to a deploy branch, deployed or
exported.**

- Server branch `test/movement-soak`, worktree `F:\Projects\server-soak`, two commits on the
  deploy tip `e3d0407`:
  - `917ac49` the pure move (no behaviour change),
  - `9c83522` the soak, the fuzz target and the two fixes.
- No wire change, no migration, no client change, no zip. Merging it is a fast-forward of the
  server deploy branch and an ordinary redeploy.

## Why

The two older soaks reach the message handler, which only stores a Move's direction. The step
that takes it (`tick/movement.rs`) is where a body is moved, so it is where a client could be
let off the map, through a wall, up a cliff, or down one unhurt. This morning's GM death off
the edge of the map was a hole in exactly that step.

## What was built

**The move (`917ac49`).** To run one body's tick without a `WorldState`, `run_movement`'s
per-connection body became `move_body`, and the `DevFlingIntent` and `FlyIntent` arms of the
intake's outcome router became `apply_fling` and `apply_fly` (which returns whether the GM
took off). The bodies are the same tokens as before: a script compared them with the
whitespace taken out. The whole suite was green on this commit alone (763 tests).

**The walk (`9c83522`, `world/fuzzing.rs`, fuzz target `fuzz/fuzz_targets/walk.rs`).** A walk
is built from random bytes:

- a ground of two to six cells a side (cells of 0.5 to 10 m), shaped one of six ways: a flat
  shelf, gentle ground, hills with faces among them, cliffs and terraces, anything at all
  (some of it under the floor), and steps either side of both slope limits;
- up to five solids, boxes and columns, anywhere on the plate and across its edge;
- a GM stood on it as a login stands a body (`Obstacles::place`), on the plate or just off it;
- then up to 240 ticks: Moves through the real handler (a held key, several Moves inside one
  tick, a stale sequence number, huge directions, directions with a vertical in them, any
  three floats at all, any facing), silences past the stale-move threshold, `fly`, `fly off`,
  flings of any height, a death and a respawn, a dropped link.

After every message: the handler moved nobody and the facing is still an angle. After every
tick (`Walk::tick`):

| Body | Held to |
|---|---|
| Every body | its position is a number; one that stood on the plate is still on it; it is never under the ground; moving heals nobody |
| The dead | lie still on the ground, neither falling nor flying |
| A flier | no further than its speed and boost; between the ground and the ceiling; never falling, never hurt |
| On the ground | touches no solid it did not touch; no further than a run, and nowhere on no input; climbs nothing past the slope limit; follows the ground down only onto a floor and only as far as its snap; otherwise it has left the ground from the height it stood at |
| In the air | never rises; never ends inside a solid; its fall is the one the walk's own book has; lands only on a floor, for the design's cost of the height fallen (nothing, when let go by `fly off`) |

The walk keeps its own book of each fall (where it began, whether it costs), apart from the
server's, so a fall the server forgot, shortened or forgave shows.

`random_walks_never_break_the_rules_of_where_a_body_may_be` runs 3,000 walks from a fixed seed
in every `cargo test`: 649,618 ticks in about four seconds (180,989 steps on the ground,
21,230 slope refusals, 98,333 ticks ending on the plate's very edge, 12,918 beside a solid,
193,693 in the air, 2,389 landings that cost hit points, 73,092 in flight, 20,787 dead), and
fails if the walks stop going where the rules bite.

## What it found

The first run failed. A census of 20,000 walks showed two kinds of failure, both in the
falling branch. Both are fixed on the branch, each with a test of its own in
`tick/movement.rs` that fails with its fix removed.

### 1. A falling body could be carried upward (live on the R720 since 2026-11-05)

Where two faces meet in a fold (a wall down to a line, another wall up from it), the slide
that moves a falling body clear of a face (`Terrain::slide_clear`) has nowhere lower to go.
It moves the body down one wall's gradient far enough to clear that wall's plane, which puts
it on the other wall, higher; the next pass sends it back. After its eight passes the body
stood up one of the walls, and the step set it there: above where it had been, the more so
the faster it fell. The test's fold (walls of 66 and 56 degrees) carried a body falling at
30 m/s up 1.45 m in one tick, exactly what the arithmetic says.

The falling branch refused ground above the body after a step and after a turn round a
solid, but not after a slide. Now it does: ground above the body is never where a fall
takes it. The body keeps its place, rests against the wall and slides to the bottom of the
fold over the next ticks, the fall still the one that began.

How exposed the live zone is (read off the compiled terrain with a throwaway test): 12,096
faces, 1,074 folds between two faces, 578 of them within 10 m of walkable ground and 993
within 30 m. So a player who falls or slides into one can meet it. What it is worth to a
cheat looks small to me: the fall's cost is still measured from where the fall began, and
every lift needs a fall first. I did not prove there is no way to turn it into a climb. It
is a real fault in what players see: a body dropping into a ravine jumps up its wall.

Test: `a_body_falling_into_a_fold_between_two_faces_is_never_carried_up`.

### 2. The plate's edge set a falling body down inside a solid (this morning's build)

The plate's-edge hold of `e3d0407` ends the falling branch with: if the body would leave the
plate, hold it at the edge. That point at the edge is one no step was taken to, so nothing
had asked the solids about it. A body falling along the edge and turned outward by a column
standing just inside it was set down at the edge, inside the column. On foot the same turn
was already not taken; in the air it is now not taken either.

Not reachable on the live zone: no solid stands within 98 m of the plate's edge (the edge is
out in the mountains, where nothing is planted). It is a hole in the rule all the same, and
mine from this morning.

Test: `a_falling_body_turned_past_the_edge_by_a_solid_is_not_set_down_inside_it`.

## Does the soak have teeth

Twenty-eight faults planted one at a time in the live code, the soak run against each:

| Fault | Soak says |
|---|---|
| a walking step not held to the plate | a body left the plate it stood on |
| the falling branch's end guard removed | a body left the plate it stood on |
| fix 1 removed | a falling body rose |
| fix 2 removed | a falling body ended inside a solid |
| walking: solids ignored | a body walked into a solid |
| falling: solids ignored | a falling body ended inside a solid |
| the slope rule off | a step climbed steeper than the slope limit |
| the ground followed down onto a face | a body stands on a face |
| the ground followed down any distance | followed the ground down past its snap |
| a landing costs nothing | a landing that should cost 66 took 100 to 100 |
| a landing forgets where the fall began | the same |
| a body lands on a face | landed on what is no floor |
| the handler does not clamp a walker's direction | on foot with a stored direction of ... |
| the handler takes a direction that is not a number | the same |
| the handler moves the body itself | a message moved the body |
| the run twice as fast | a body went 0.5 m on a step of 0.25 |
| a flight's direction outlives the flight | on foot with a stored direction of ... |
| the dead keep walking | the dead fall, fly or are hurt |
| a silent client keeps running | a body went 0.012 m on a step of 0 |
| a linkdead body keeps running | a body went 0.25 m on a step of 0 |
| a flier under the ground | a body under the ground |
| a flier off the plate | a body left the plate it stood on |
| a flier three times as fast | a flier went further than its reach |
| a fling keeps a fall harmless | the fall is not the one that began |
| a fling forgets the higher start | the same |
| `fly off` costs a fall | the same |
| a takeoff keeps the fall | the server and the walk disagree on whether the body is falling |
| the falling branch's FIRST plate hold removed | **passes**: the end guard holds the body anyway |

Twenty-seven of twenty-eight. The survivor is a guard a second guard repeats (the note of
this morning already said removing it alone breaks no test).

Also: 150,000 walks (about 33 million ticks, a release build) with the two fixes, no failure.
fmt and clippy clean, with and without the `fuzzing` feature. The whole suite on the branch:
766 passed, 0 failed, 1 ignored (509 unit, 210 world).

## The fuzz hour

An hour in WSL (24 cores, six forks a target) on `9c83522`, all four targets, no crash, no
timeout, no out-of-memory: `walk` 9.1 million walks, `bank_sitting` 6.5 million sittings,
`handle_arbitrary` 24.2 million messages, `decode_and_handle` 34.6 million.

The first start of the hour ran on the commit before a tidy of the soak's own messages
and was stopped after about two minutes (no crash in them); the hour counted here is the one on
the final commit. Logs: `~/fuzz/soak_*.log` in WSL.

## Flagged, not built

- **A body inside a solid at the plate's very edge cannot walk out.** A GM who lands inside a
  solid from flight is put out at the nearest free point; if that point is past the edge the
  hold brings it back in. `/fly` gets out. No such solid exists on the live zone.
- **A pit of faces with no floor in it holds a fallen body in the air for good.** By the
  fall design's own rule a body lands only on a floor. The terrain author's report does not
  look for such a pit; the 1,074 folds are lines, not pits, and a body slides along one.
- **Mobs and pets have no soak.** Their steps go through `Entity::step_on`, other code.
- **The client's body still clamps a turn past the edge to the edge** (`player.gd`, the
  second `_hold_to_plate`, built this morning, not exported), where the server now keeps the
  body's place, on foot and in the air. The picture only, and only at a solid standing at
  the plate's edge, of which the live zone has none; the server's position wins.
- The falling branch's first plate hold is still not pinned by any test (see the table).
- The soak's body carries no speed buff, snare or load, so the speed rule is checked at a
  plain run only.

## To ship it (the user's go)

1. Server: fast-forward `fix/xp-leveling-overflow` to `test/movement-soak` (`9c83522`), push.
2. The ordinary R720 redeploy. The boot line reads `build="9c83522"`, `dev_cmds=false`, the
   same terrain and obstacle hashes. No zip, no SQL.
3. Client records: drop the `(on test/movement-soak)` tags in `docs/reference/invariants.md`.
4. `feat/public-hosting` and `feat/town-rebuild` each merge the deploy branch in again; both
   merge cleanly with the soak (checked with `git merge-tree`, no file in common).

It has no playtest surface of its own. The regression is any fall: the falls rows of
`gm_flight_checklist.md` section 10 and of the height sheet.

## Merged and pushed, 2026-12-01

The user, the next morning, on my offer to merge the soak ahead of the town rebuild: "Great
idea. merge the soak first, so one redeploy carries both."

- The server deploy branch had not moved (`e3d0407`, level with the remote), so it
  fast-forwarded to `9c83522`, the tree the suite and the fuzz hour ran on, and was pushed by
  name. Nothing deployed: the R720 still runs `e3d0407`.
- The three `(on test/movement-soak)` tags are out of `docs/reference/invariants.md`;
  `check_invariants.gd` reads 30 rules, 184 names, every rule held.
- `feat/public-hosting` merged the deploy branch in again (server `102ef3a`, a clean merge;
  fmt, clippy and the whole suite green on it), pushed.
- `feat/town-rebuild` is another session's branch and was not touched. It is two server
  commits behind the deploy branch now, so its fast-forward is refused until it merges the
  deploy branch in again (clean, checked with `git merge-tree` on 11-30). After that merge the
  one redeploy carries both, and its boot line names the town branch's tip and the obstacle
  hash `403bdbc67c4c`, not `9c83522`.
- If the town slips past a day or two, the soak goes out alone as an ordinary redeploy (boot
  line `build="9c83522"`, `dev_cmds=false`, the same hashes): the fold fault is live until
  then.
- The branch `test/movement-soak` and its worktree `F:\Projects\server-soak` are merged and
  can be removed on the user's word.

## Files

Server (`test/movement-soak`):
- `crates/projectdawn-server/src/world/tick/movement.rs`: `move_body`, `run_body_step`, the
  two fixes, the two tests.
- `crates/projectdawn-server/src/world/tick/intake.rs`: `apply_fling`, `apply_fly`.
- `crates/projectdawn-server/src/world/tick/mod.rs`: the hooks re-exported for the soak.
- `crates/projectdawn-server/src/world/fuzzing.rs`: the walk and its soak test.
- `fuzz/fuzz_targets/walk.rs`, `fuzz/Cargo.toml`, `fuzz/README.md`.

Client (deploy branch, records only): `CLAUDE.md`, `docs/reference/invariants.md`, this note
and the index.

## Deployed (2026-12-01 20:57 UTC)

The soak went out with the town rebuild in one redeploy, as planned: R720 boot line
`build="5847ba2" min_client=0.4.0 dev_cmds=false roamers=on`, the terrain hash unchanged
(`f569ade0c331`), nobody online at the stop, `ledger check mismatches=0`. `5847ba2` holds
`9c83522`, so both falling-branch fixes are live. The town's session note (section 19) has
the journal read line by line.

## Ticked (2026-12-01)

The user: "go ahead and tick the walk soak". The To-Do entry is `[x]`, on the tests with the
build live, as the entry said it would be (no playtest surface of its own). Its "what exists"
note is in `systems_overview.md`, World & environment, "The walk soak". Not claimed: no fall
has been taken in play on `5847ba2` yet; the fall rows of `gm_flight_checklist.md` section 10
and the height sheet are the regression when they are next run.
