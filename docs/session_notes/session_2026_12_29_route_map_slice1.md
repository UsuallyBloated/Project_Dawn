# Session 2026-12-29: the route map, slice 1 (the tool, the file, the server holding it)

The user's word for it, 2026-12-28: "1. Build the route map". And on the 29th, "Good morning!" and
"Please resume." No other instruction was given in this session, and no approval of a merge, a
push or a deploy.

Everything here is on the side branch `feat/mob-navigation` in both repos (worktrees
`F:\Projects\server-nav` and `F:\Projects\Project_Dawn-nav`), committed there, **not merged,
pushed or deployed** that day (merged and pushed on December 30 with slice 2). Nothing is ticked. The design note, `docs/design/mob_navigation.md`, has
the full account in its sections 3.1 (as built) and 3.2 (the reviews); this note is the day's
record.

## 1. What was built

The first slice of the route map: **the map, the tool that makes it, the file, and the server
holding it. No creature reads it yet** (that is slice 2), so nothing in play changes. The
server's log gains one field on its boot line and one line where the world starts (`route map`,
or a warning that there is none).

| | |
|---|---|
| `world/routes.rs` | The map: a lattice of standing places 0.2 m apart, floors, blocks, ways out; which block a spot is in; the nearest place to a spot |
| `world/routes/make.rs` | The making: where it begins, the flood by a creature's own steps, the walk down cliffs, the cut into blocks; and the walks over a made map that say whether it is kept |
| `world/routes/file.rs` | The file and what it was made from (four fingerprints) |
| `world/routes/proofs.rs` | Proofs on the zone's own map, in every `cargo test` |
| `bin/make_routes.rs` | The tool |
| `data/routes.bin` | The zone's map: 476,143 blocks, 1,760,024 ways out, 7.8 MB, compiled into the server |

The server's boot line gains `routes=476143 blocks, 1760024 ways out, 2262 tiles, hash
7a2a547bea12` (or `routes=none (why)`: a file that is no map of the build's ground never stops a
boot). **Of the 62 must-play rows this touches one, and only when it is merged: the boot line's
expected text.**

**After any change to the ground, the scenery or the waters** the map is made again, in the
server repo, after the exporters have written their files (about four minutes on every core):

```
cargo run --release -p projectdawn-server --bin make_routes -- --out crates/projectdawn-server/data/routes.bin
```

The server's tests fail until that is done, so a change that forgets it does not ship. The file
is binary and 8 MB: the repository grows by that with each re-make.

## 2. How the making came to be what it is

The tool wrote the map ten times over the day and refused it once, and what changed it each
time is worth keeping.

1. **The first version kept the flood inside a bound read off the ground's triangles** (the map
   may be only on ground a walk comes to by the slope rule), because the first flood of the whole
   zone had climbed the crests between cliff faces into the mountains (15.6 million blocks).
   475,569 blocks; two reads by agents; walked clean.
2. **The third read found the bound wrong both ways.** It refused a cliff that a creature's feet
   do walk down from one side, and it crossed a plain ridge that is a cliff on both sides. No
   check could see either, since every check read the ground the same way.
3. **Mended to agree with the feet, the bound let the mountains back in**: 590,570 blocks, inside
   a bound that now took in 91% of the plate (the places made lay over about 85% of it), where an
   animal may be put on 52%. The tool's own walk refused to write it, with 545,700 faults. A check
   added after the second read did its job after the third.
4. **The bound was dropped.** The making begins where an animal may be put and goes only by the
   feet's own steps; where a step from a place comes onto a cliff's face, it follows the feet
   down the face (never up), with no place on it, and goes on from where they come off. No
   second opinion about where a creature walks is left in it.
5. **A proof on the zone then read 588 of 619 rooms.** Twenty-eight of the 31 it missed, in four
   buildings (the counting house, the harbourmaster's, the chapel, the Watch house below stairs),
   were whole inside and cut off at their own doorsteps, whose edges lie exactly on lattice rows:
   a step to such a point ends on the street by a hair, where a body at the point stands on the
   step. A step that ends beside a kerb that holds the point has come to the kerb. 616 of 619
   since; the other three are still missed (section 5).
6. **The fourth read** found that a making began inside furniture (stray one-place blocks under
   tables, confirmed on the zone's map), that a jetty's step over deep water was no place, that
   the counts left out tiles that are all cliff, and that the walk that decides whether a map is
   written lived in the tool where no test ran it.
7. **The fifth read** found two rules that could make a wrong map in arrangements the zone does
   not have (a top exactly a centimetre over the feet was no floor at all, by two float
   comparisons that round apart, which leaves a row of places out; a making could begin where the
   server would put no body), one number missing from the fingerprint of the rules, six rules no
   test would have caught broken, and two tests that did not show their own case came up. The map
   made with all of it mended is the same map as before, place for place.
8. **A check of the records against the code** (four more readers, in the afternoon) found thirty
   things written wrong or loosely, three of them in comments and the tool's own words, and one
   number the fingerprint of the rules did not name (how near its point a step of the feet ends,
   a bare number in `feet_step`). Named and in the fingerprint, it meant one more making: the
   same map again.

## 3. The reads

Ultracode was on, so each stage was read by read-only agents on Opus (no builds, no edits), one
area each, and in the fourth and the fifth each finding was checked by a second reader. Every
finding was then read in the source before anything was changed.

| Read | Readers | Findings | What it was of |
|---|---|---|---|
| First | 9 | 27 | The first version |
| Second | 5 | 26 | The fixes, the walks, the tool |
| Third | 3 | 19 | The bound and the walks |
| Fourth | 10 (five areas, each with a checker) | 26 | The new making: down the cliffs by the feet |
| Fifth | 6 (three areas, each with a checker) | 13 | The fourth read's fixes |
| The records | 4 (one area each) | 30 | What was written about it, against the code and the saved outputs |

None was a way to cheat: nothing in the game reads the map yet. They were about whether the map
is true, whether the checks that hold it are as strong as they say, and at the last whether what
was written about it is so. The design note's section 3.2 lists what each found.

## 4. How it was checked, on the final code

All of this was run after the last change to the live code, which the eighth list of planted
faults brought: a condition that did nothing taken out of the checking walk, and a guard moved to
the keeper of the points gone down. The making is unchanged, and the map made again is the same
bytes. The last changes of all were to tests (the file reader's own reasons); the suite, clippy
and rustfmt were run once more after them.

- **The route tests: 81** (14 of the map, 54 of the making and the walks, 10 of the file, 3
  proofs on the zone). The proofs walk three tiles of the zone's own map both ways (the market,
  open country, a cliff's top), make two of them again and hold them against the file block for
  block, and count the town's rooms: 616 of 619 joined to the arrival point.
- **The whole server suite:** 1,276 tests, none failed (966 unit tests, 264 with real clients,
  the small suites). Clippy clean with and without the fuzzing feature; rustfmt clean.
- **The zone's map made and walked by the tool:** 476,143 blocks; 2.18 billion places and steps
  asked of a creature's feet; no fault. On a quiet machine the making took 110 s and the walk
  138 s; in the last run, beside the planted-fault runs, 152 s and 302 s.
- **The boot, on a copy of the dev database:** `routes=476143 blocks, 1760024 ways out, 2262
  tiles, hash 7a2a547bea12`, `ledger check mismatches=0`. From the process's start to its first
  log line, by which the map has been read, 0.25 s; to the ledger check 0.53 s (0.35 s and 0.8 s
  in the run before, on a busier machine; what share of that is the map was not measured).
- **The tool's refusals, by hand, twelve of them:** an output path that is a directory, a window
  off the plate, `--out` with `--window` and with `--probe`, `--check` with `--spots` and with
  `--threads` alone, `--out` given twice, a value that is the next argument, a window that is
  not four numbers, an argument that is none, a file with one bit changed, a file cut short.
  Each ended with its own message and wrote nothing; the real file was taken.
- **All 36 client checks** against the side-branch server.
- **The same map on Linux** (the host is Linux; the map is made on Windows). Under WSL, on a
  copy of the tree: the Windows file is taken for a map of that build's ground and walked with no
  fault (2.18 billion places and steps), and the map made again there is the same 7,792,111
  bytes (SHA-256 `556f07c7...e585`).
- **Planted faults:** the ninth list, 203 rules of the making, the map, the walks, the file and
  the tool's walk, each broken alone in a copy of the final code and the route tests run (two
  copies, working from the list's two ends until every fault had its answer): 198 caught by a
  test, 5 passing as expected because the same is asked again elsewhere, none missed. And a
  supplement of 23 for the file reader's own refusals, which no list had planted: 23 caught. The
  design note's 3.2 says what the eighth list still missed, what the five are, and what the
  reader's first run showed.

## 5. What the map does not have, said plainly

The design note's section 3.1 has the list. The ones worth knowing:

- No way out leads down a cliff or off a solid more than a step high: a route goes round.
- Ground that only a slanting walk across a cliff comes to is not in the map, and no walk over
  the map can say so. None is known in the zone; nothing has searched for one.
- Three of Coldrun's 619 named rooms are not joined, and each was looked at (the solids round
  it, the map's places, the feet's steps). Two kitchen spots lie behind the kitchen table, and
  every way round it is a body wide and less than a lattice step more (0.936 m past a wall in
  the one; 0.800 m past a bin and 0.955 m past the wall in the other). The Watch house's
  barracks is behind a crack 5 cm wide under its door upstairs (the outside stair stands 8 cm
  off the wall), and a column of the lattice lies in the crack; that door is the one door of
  the 275 with no block.
- **Found on the way, older than the map: that crack.** By the feet's code (read, not tried in
  play) a creature running in at the Watch house's door upstairs is refused a step that would
  end with its middle over the crack, and refused it again the next tick from the same spot.
  The zone's creatures stride 9 to 22.5 cm a tick, so that is between about one run in five
  and one in two. An animal then stands there held; a creature that opens doors weighs the
  doorway, lines up and tries again, and by its stride gets in or is kept out. Held, it evades
  after a second and gives up after eight (rule C5), so nothing is killed from the barracks. A
  fault of the town's model (`tools/blender/hall_kit.py`, `watch_house`: the stair at
  `w + 0.08`, and the box meant to lap under the sill is not among the solids). Closing it
  means the town built again, an obstacle export, a re-make of the map, a zip and a redeploy:
  it waits for the next change to the town.
- 7,045 of the 476,143 blocks are not joined to the arrival point: patches cut off by rocks,
  cliffs or water, and scraps indoors (behind the two kitchen tables, the tops of stools). Not
  looked into one by one.

## 6. Still flagged from yesterday

**The wolf packs still write a token of hate when one joins a packmate's fight**
(`Entity::join_pack_fight`, `roam::PACK_JOIN_THREAT`), where creatures that help their own kind
(slice S, built yesterday on this branch) write none. One line mends it. The user's to say; not
changed.

## 7. What is next

- **The user's word** on merging slice S (creatures that help their own kind) and slice 1 (the
  map). Both are server only: no zip, no wire change, no migration.
- **Slice 2: chasing by route** (about two weeks: asking, following, the door code reused, rule
  C5 proved again with maps).
- The redeploy of `c7bed94` (making room) is still the user's to make; nothing in this session
  changes it.
