# Session 2026-12-21 to 12-23: vehicles, slice 1c (walking on decks, the airship) and its reviews

The user, on the morning of the 22nd: "YOU ARE OPUS 5.6!!! CAPABLE OF INCREDIBLE
ACCOMPLISHMENTS!!!! Please review this and pick up where we left off. I know you can impress
me! Thank you!" Read as the go for slice 1c of `docs/design/vehicles.md`, the part the whole
design was asked for: "multiple characters should be able to ride on the same vehicle and move
around on the same vehicle without killing the server". That evening, with the slice built:
"Swarm that shit. I believe in you!", read as the go for a review by several agents, and later
"Please proceed as Opus 5.6".

Built on `feat/player-flight` in both repos (worktrees `F:\Projects\server-flight` and
`F:\Projects\Project_Dawn-flight`). **Local commits only: nothing pushed, merged into a deploy
branch, exported or deployed.** Wire `PD_W0035`, no migration, minimum client 0.11.0 (the deploy
branches hold `PD_W0034` and 0.10.0). Design as built: `vehicles.md`, "As built: slice 1c" and
"The reviews of slice 1c". Sheets: `vehicles_slice1a_checklist.md` (94 rows),
`vehicles_slice1b_boats_checklist.md` (62), `vehicles_slice1c_decks_checklist.md` (76, new), all
two seats, all unrun. Rules A15, A16, A17 and C6 are new; A5, A12, A13, A14, C5 and L1 are
amended.

| | Server | Client |
|---|---|---|
| The deploy branch merged in (Coldrun, the coast, the UI) | `1cdff19` | `0ad1dc4` |
| Slice 1c | `9f56410`, `3008dbf`, `f50f79d` | `372a216` |
| The world's clock on Windows | `eeecd32` | |
| A mob below a top evades without a gap | `22c612c` | |
| The cost measurements | `3d7a568` | |
| Right-clicks pass through one's own body | | `1b8f6fb` |
| The deploy branch again (the valley) | `9cb25ac` | `600e8a8` |
| Three tests for what planted faults got past | `7fd226f` | |
| The fuzz targets build again | `d82015e` | |
| The rowboat wears the art agent's boat; the film | | `18713c1`, `0798dfd` |
| Review 1: one second of grace a fight | `cc5d734` | |
| Review 1: nobody walks the world before entering it | `b079614` | |
| Review 1: the deck's step | `2f9d4ff` | `c4cf214` |
| Review 1: places, held bodies, lines of view | `256294c`, `9439454` | |
| Review 1: the client, and the deck probe's clock | | `b296404` |
| A swimming test that passed by luck; the deck tests on a busy machine | `6d1716a`, `ddbcb31` | |
| The perch rule: bridges, water, cliffs, to and fro; the keep-away soak | `ff6e410` | |
| Review 2: the perch rule, the lobby's door, off a ship by the part of her that is low | `2d3fe3f`, `b6fcbfc`, `48aa015`, `2d64d8f` | `717318e` |
| Review 3: asked at the first touch and at every turn; the lobby's leavers; endings | `074b9d0`, `10df8cf`, `fc8b81d` | |
| Review 4 and the soak: a step over a crest; left aboard a landed ship; one walk the whole way | `84fe89a`, `3159749`, `acc9efd` | `5ccfd35` |
| Tests for what planted faults and the long walk soak got past | `0bd494f`, `87d212d` | |
| The walk in the mob's own steps (the zone's rocks were a farm); its tests and the judges | `6dcca1b`, `04c9aad` | |

**A status I gave wrongly the night of the 21st.** The user was told that the swimming rules
still waited for a redeploy and a new zip. They did not: server `0e352fa` is inside `9a5023a`,
on the R720 since 2026-12-17 22:52 UTC, and client `186aa2a` is inside zip `00daaf6` and every
one after it. The records were right and were not read. (Since then the valley went live:
server `b4c4df5` on the R720 since 2026-12-23 00:44 UTC, zip `cfb46e4`.)

## What a player can do

Buy an Airship Bell (Hadrik, 12,000 c) and right-click it on open ground: a 22 m airship stands
there, a ship's hull under a gas bag, and you are at the wheel on her stern deck. Anyone may
right-click her (or `/board`) from the ground and comes aboard onto the deck, by the gangway
nearest them. On the deck everyone walks, runs, crouches, jumps and sits down as on the ground,
while she flies, climbs and turns: up the step to the stern, into the cabin, onto the crates.
Nine places are seats, taken with a right-click from beside them; the sit key or a walking key
gets up again. Twelve may be aboard. A right-click on a gangway (or `/disembark`) steps ashore
when she is low over ground a body could walk to.

## How it works, in short

- **The deck is walked in the ship's own frame, by the server** (`world/decks.rs`). A body's place
  on her is stored from her middle and her heading; what she does moves nobody on her. The walk
  is the ground's own rule on some twenty solids of the kind's table, with a wall round the
  outline at every height.
- **Every Move says what its sender stands on** (`frame`). One made for another place than the
  server has the body in asks for nothing.
- **Little is sent.** A walker's own place to themself every tick; to the others when it changes,
  and twice a second. Nothing for anyone seated.
- **The client predicts its own body with the same step** (`deck_walk.gd`, held to the server's
  answers by `check_deck_step.gd`) and draws everyone else a tenth of a second behind, on the
  ship as she is drawn, so nobody lags behind her or hangs in the air beside her.

## Found on the way (before the review)

- **A server run on Windows ticked 16 times a second.** Its loop counted each tick's fifty
  milliseconds from when the last one had run, and Windows wakes a sleeper up to 16 ms late.
  Every client walks at twenty a second, so on a local server each was pulled back a fifth of its
  way, all the time. A fixed grid now (`tick/mod.rs`, `world_clock`), with a test (the old
  setting takes 2.49 s for forty ticks). The R720 runs Linux and never had it.
- **The world tests' clients kept their own time** too (sixteen Moves a second); they step on the
  server's grid now (`next_tick`).
- **The fuzz targets had not compiled since Coldrun** (2026-12-17: the bank soak reads the
  banker's place from a function gated to test builds). They build again, and the on-demand CI
  checks the library with the fuzzing feature on. On the deploy branch they still do not build.
- **Two tests were wrong, not the game:** an interrupted cast honestly costs nothing when the blow
  lands as the bar begins, and the test wanted at least one mana; the flight map of a test's
  small plate was flooded from the old crossroads at the origin, which went with the old map.
- **A right-click on something in front of you hit your own body** (the camera rides behind it,
  and a Gnome's blocker is as tall as a Human's). It passes through it now, everywhere in the
  game.

## The reviews (the evening of the 22nd to the morning of the 23rd)

Four rounds of read-only agents on Opus (`agentType: 'Explore'`), on the user's word. Each finding
was then read in the source, fixed alone, and given a test that fails without the fix.

| Round | What it read | Agents | Tokens | Findings |
|---|---|---|---|---|
| 1 | the slice, a lens each, with a second reader trying to refute five of them | 11 | 2.4 M | 32 (22 checked, 21 stood) |
| 2 | what round 1's fixes had changed | 9 | 1.9 M | 32 |
| 3 | the same of round 2 | 9 | 1.9 M | 17 |
| 4 | the same of round 3 | 5 | 1.1 M | 11 |

`vehicles.md`, "The reviews of slice 1c", lists what they found. What a reader of this note needs:

**Holes older than vehicles, live on the R720 until its next redeploy.** None needs a client, a
migration or a change on the wire.

1. **A mob that could not reach its attacker could still be killed at no risk** (rule C5): from a
   rock, a bridge, a roof, the far side of water, a cliff's edge or a wall, and by two people in
   two such places. `22c612c`, `cc5d734`, `ff6e410`, `2d3fe3f`, `074b9d0`, `acc9efd`.
2. **One run in 37 off a cliff stopped at its edge**, a player's with their own screen showing
   them over it (rule A5). `84fe89a`.
3. **A client that held back its EnterWorld was a ghost** that walked the zone unseen, rested, ran
   a cast bar and entered where it liked; a diver had a fresh breath by way of the lobby; a window
   closed there left the character linkdead (rule A16). `b079614`, `b6fcbfc`, `10df8cf`.
4. **A hostile spell that did no damage angered nothing** (rule C6). `074b9d0`, `0bd494f`.
5. **A root, a stun or a mez held a body only from its next Move**, PvP only (rule A17). In
   `256294c`.

**How the perch rule came to be rewritten.** Round 1 found it could be held off from the top of a
rock. The one test still missing on the list then, a player pacing a bridge, showed that the rule
was open nearly everywhere else, so it got a soak of its own that plays the cheat
(`world/fuzzing/keep_away.rs`): one or two people whom a random mob can never reach, by a flood of
its own steps, doing everything a player can. Rounds 2 to 4 read what the soak could not see yet,
the soak was made stricter each time, and what it found after that was mostly faults of the new
rule itself. In the end one honest walk answers the question for a held mob: it takes the walk to
its target in its head, by the very steps its feet would take (`Entity::own_walk`), and sees how
that ends. Four earlier answers are gone: the next three metres; the way looked at from the bare
ground; the distance a clock had begun at; and three lanes, one on the line and one to each side.

**The lanes were believed for half a day, and the zone itself was the farm.** The long keep-away
run on them stopped on 4 fights of 225,687. Three were the soak's own wording. In the fourth a
lane led round one side of a rock and the mob slid round the other, to a cliff's edge. A search
of the real zone for places like it found them everywhere: of 144,814 random fights beside its
rocks, 186 had a mob open for as long as two people cared to take turns, one of them behind a rock
and one on top of another. With the walk in its own steps the same search finds none. What that
walk says beside what mobs do that are sent down it is a test of its own
(`a_way_found_is_a_way_taken`): of 164,816 ways it calls open none ends at anything solid, and two
end at a face that begins on the very line walked, by the last digit of a number. The search is a
test too (`two_people_out_of_reach_have_one_second_of_a_mob`), with the worst place by name: on
the tip before, that mob is open for 75 seconds of 75. The soak then held the new walk to its
word three more times before it ran clean: a wall that ends at the edge of the ground (what stops
the walk is the ground, what keeps the mob out is the wall); a wall with a cliff further on (the
mob was open until it came to the cliff); and a look that said "it gets there" being kept for
eight ticks of somebody who had come out into the open for one. A second million fights, on
another seed, stopped on three more, and all three were the soak's own judge: its trial mob
did not set out on the way round that the real mob was already on, and it counted blows that
landed while the target stood where a mob walks to (a rooted mob beside a player on a rock, an
ordinary root and nuke). Both mended in the soak, not the game. Planting faults in the new walk
left four uncaught: one branch of the rule was said twice and is said once now; the patience a
held mob has left in its head has a test of its own
(`in_its_head_a_mob_has_the_patience_it_has_left`: a wall it gets round fresh and not held);
and five grounds where a look and the feet once parted are looked at every day. The soak's
second mend then let a fifth fault past (a mob rooted under the deck its target stands on):
only the soak had held that rule, and by a fight that was a fair one, so it has a test of its
own now (`a_mob_rooted_under_a_deck_is_held_there`). And eight new seeds of the search of the
zone found one fight in 55,680 where a mob was open for 12 ticks, not 10: it passes, for five
ticks in two hundred, a spot it can walk to each of them from, and the test asked whether the
fight was a fair one once a second. It asks at every tick it counts now, and still fails on
the tip before the walk (open for 75 seconds of 75 at the named place).

**The crest step was caught three times.** The mob soak found it. The walk soak, which states the
slope rule for itself, then refused the fix until its own rule said the same, and that is how the
last question about it was asked (does a body stand on the cliff's face that way? for the rest of
that tick, and never in the next). And its long run, some thousands of walks in, met the same
crest under a swimmer, where the soak still had the old rule (`87d212d`).

**The fixes for the live holes stand alone.** In a scratch copy, the deployed version (`b4c4df5`)
with only these commits on it, and `eeecd32`, `d82015e` and `6d1716a` for the tests and the
fuzzing, builds and passes its whole suite,
660 unit and 229 world tests. No branch was made in either repo; the copy is kept as a git bundle,
`F:\Projects\flight_renders\ship_ahead_2026_12_23.bundle`. **Shipped 2026-12-23 (evening), on the
user's word:** that copy, with a twenty-third commit that keeps a relog's cooldowns, is the
server's deploy branch at `1f83186`; `session_2026_12_23_live_holes.md` has it.

**The deck probe failed some runs and passed others** on this machine (a game was running on
it). The vehicle was drawn by the wall clock while the probe stepped frames of a sixtieth, so a
frame the machine took long over moved the ship further than a frame's worth. Everything a
vehicle draws from the server's word reads one clock now (`RemoteVehicleManager.deck_clock`),
which a probe or a film sets to its own count of frames; the probe refuses to run at any other
frame rate than its own (exit 2).

**A server test that passed by luck**: `a_body_that_leaves_under_water_comes_back_as_it_left`
sent eighteen strokes and wanted the body no more than 2.7 m up; the strokes and the half
second a last Move stays fresh come to 2.7 to 2.9 m since the slowest swim went to 40% of a run
(2026-12-17). Five runs of eight failed alone; a Linux run has had it since the 17th, and this
branch since the Windows clock was mended. The test stops its diver now. The game was right.

**Found and not touched:** a relog clears every spell and skill cooldown, since they live on the
connection (older than all of this; the user's call); and on the zone's ground one chase in sixty
ends with the mob standing under the edge of one of the valley's leaning rocks, evading, until it
gives up.

## What it costs

A release build over the shipped zone, on a quiet machine:

- **The step alone** (`tick/vehicles/cost.rs`): fifty aboard an airship under way, twenty of them
  walking, 1,200 ticks. The vehicle step takes 0.13 ms a tick at the median and 0.17 ms at the
  99th percentile, the relay 0.05 and 0.13 ms, the two together 0.29 ms at the 99th percentile,
  against a target of 2 ms and a tick of 50. Her own twelve with five walking: 0.08 ms.
- **The wire, counted** in the same run: fifty aboard cost 968 messages and 24 KB a tick; the
  same fifty standing together on the ground cost 2,500 messages. Her own twelve: 66 messages
  and 1.7 KB, against 144.
- **Twelve real clients** (`tests/world/deck_load.rs`, by hand): ashore 144 messages a tick and
  ticks of 0.51 ms at the median, 0.74 ms at the 99th percentile; aboard with five walking, 84
  messages, 0.54 and 0.77 ms. The ship's place and each walker's own reached every client on
  every tick; the longest wait between two was 125 ms.

Measured again after the reviews with the machine busy (the user's game and six fuzzers running):
the step 0.12 and 0.29 ms, the step and the relay together 0.44 ms at the 99th percentile, the
same message counts; twelve real clients 0.64 and 1.63 ms ashore, 0.66 and 1.70 ms aboard, the
ship's stream on 99.9% of the ticks at the least. A ship full of people costs less to carry
than the same people standing in a field.

## Checked

**Tested, on the final tips** (server `04c9aad`; client `5ccfd35` and the records after it):

- **Server:** `cargo fmt --check` and clippy (`--all-targets`, `-D warnings`) clean; the library
  builds with the fuzzing feature on; the whole suite green: 721 unit tests and the sixteen
  soaks at their everyday sizes, 246 world tests (real clients over real sockets), 29 protocol
  tests, and the auth, persistence, ledger, migration and report tests: 1,030 in all. Three
  more are run by hand: two that print a map, and the twelve-client load run.
- **Long soaks** (a release build): a million keep-aways of the cheat's soak (700,000 of them on a
  second seed), 400,000 chases of the mob soak and 20,000 voyages of the vehicle soak (18 million
  ticks; 46,381 summons, 17,745 boardings, 427,449 ticks walked on a deck, 183,903 of them under
  way, 13,282 jumps on a deck), all on the final tip; 60,000 voyages and a million walks of the
  walk soak on the tips before, whose code the last commits leave alone. On the zone's own ground:
  40,000 grounds of ways, 4,000 pairs of zone chases, and two people out of a mob's reach round
  27,000 mobs in 123,764 fights, none of which has it for more than its second. All clean.
- **Fuzzing:** in WSL: an hour of all four targets on `87d212d` (`vehicle_voyage` 25,144 runs,
  `mob_chase` 472,454, `walk` 808,561, `mob_keep_away` 92,354), an hour of the two mob targets on
  `6dcca1b` (645,671 and 121,233) and half an hour of them on the final tip (386,984 and 74,109):
  no crash, no timeout, nothing out of memory.
- **Client:** all 33 checks (`check_all.ps1` against the vehicles server; `check_invariants.gd`: 42
  rules held by 445 named tests) and 62 of the 63 probes. The one that fails,
  `probe_window_geometry.gd`, fails on this machine only: it reads the player's saved chat
  layout, which was changed in play on 2026-12-22 (the chat window sits 5 px from the fixture).
  It is the UI's probe and was left as it is. `probe_decks.gd` steps by its own clock and exits
  2 at any frame rate but its own.
- **Planted faults:** 35 in the server's deck code, 84 in what the reviews left (the mob's rule,
  the lobby's door, a vehicle's ending) and 16 in the client's vehicle code, one at a time, each
  caught by a test. Every one that got past at first ended as a test that holds its rule now, or
  as a line taken out because nothing turned on it.
- **The costs again**, after the reviews (the vehicle code the final tip has), with the machine
  busy (the user's game and six fuzzers running): fifty aboard and twenty walking, the step 0.12 ms at the median and 0.29 ms at the
  99th percentile, the relay 0.06 and 0.22 ms, the two together 0.44 ms at the 99th percentile,
  968 messages and 24.3 KB a tick; her own twelve with five walking, the two together 0.14 ms,
  66 messages. Twelve real clients: ashore 144 messages a tick and ticks of 0.64 ms at the
  median, 1.63 ms at the 99th percentile; aboard 84 messages, 0.66 and 1.70 ms; the ship's place
  and each walker's own on 99.9% of the ticks at the least, the longest wait 142 ms; the one
  long tick (110 ms, a minute in) is the minute's save. The figures further up, taken on a quiet
  machine, are the ones to plan by.

## To look at

- A film, 51 s: `F:\Projects\flight_renders\vehicles_film_v1.mp4` (the airship leaves the Water
  Gate with people walking her deck, crosses the town and the harbour; a rowboat of six passes
  under her). Stills in `F:\Projects\flight_renders\film_stills\`.
- `F:\Projects\flight_renders\airship_v2\` (24 pictures, day and night) and
  `F:\Projects\flight_renders\rowboat_v2\`, `rowboat_v2_night\`, `rowboat_v2_gnomes\`.

## Flagged, the user's to judge

- **Nobody rests aboard**: sitting on a deck or in a seat gives no seated regeneration.
  Memorizing a spell is allowed sitting on a deck (not in a seat); `/camp` from both.
- A pet stands and takes it while its owner is aboard.
- A fall on a deck costs nothing, from anything on it.
- An airship hovering under three metres comes to rest on the ground when her driver gets up.
- A stranger's corpse under a hull does not take a right-click (one's own does).
- Half a second between two places on one deck, and after a refusal for want of room.
- The airship's numbers and price (12 m/s, twelve aboard, 12,000 c); the camera turning with
  the vehicle for passengers; left-clicks going through vehicles; a walking key getting a
  passenger up; deck lamps that shine through the hull a little at night.
- The rowboat is the art agent's harbour boat: its bailer was moved from under a seat and the
  pair of oars that lies in the moored ones is left out.
- **Not closed, by design:** a mob on its way that has not yet met what will hold it is open,
  rooted there or not (a root cast from a perch is worth what it is worth on a meadow); a caster
  on a perch with a tank on the ground is fair play (the mob reaches the tank).
- Three Warriors can keep any mob stunned (Shield Bash lasts as long as it does for one); every
  mob of the zone is slower than a player, and a player's melee reach is 0.9 m longer than a
  mob's; a mob after a runner in a wood gives up eight seconds after its first bump if it gets no
  nearer; a snared slow one may give up going round a wide rock. None of it is new.
- A character in the lobby still regenerates, at the standing rate.
- `probe_window_geometry.gd` fails on this machine since the evening of the 22nd: it reads the
  player's saved `settings.cfg`, whose chat layout was changed in play. The UI thread's probe;
  not touched here.

## Left

- **The user's word** on shipping vehicles (all three slices at once, as decided): push, merge
  into both deploy branches, the zip and the redeploy together. At the merge: the DLL rebuilt
  from the merged server, `Board` and `Disembark` into the hosting branch's `intent_class`, the
  planner and the Trello board.
- **The fixes for the live holes** above could go to the R720 ahead of the vehicles (server only,
  no zip): the user's word. `handoff_vehicles_slice1b_finish.md` has the commits in order.
- The three sheets (94, 62 and 76 rows). All name places of the valley.
- **The airship's own model**: hers is placeholder shapes in the zone's paints. A brief for the
  art agent is in `docs/design/brief_airship_model.md`; no run has been made.
- Noted earlier and not built: boats that fit under what they fit under and passable-marked
  objects (`handoff_vehicles_slice1.md`), the boarding filter (all, group, friends), ground
  vehicles, building your own.
