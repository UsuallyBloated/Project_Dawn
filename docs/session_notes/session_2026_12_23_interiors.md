# Session 2026-12-22 to 12-24: every building entered, every door opened

The user, on the deployed Coldrun (2026-12-18): "Every building needs an interior and the doors need
to open and close." The plan (`docs/design/interiors_and_doors.md`) had eight decisions; on 12-22 they
were all answered with "Start cranking on this plan", and the build began that evening on
`feat/interiors` in both repos (worktrees `Project_Dawn-interiors` and `server-interiors`).

Wire `PD_W0035`, minimum client 0.11.0, no migration. The server and the zip go together.

## 1. What a player gets

- **75 buildings with 619 rooms, landings and lookouts**, each reached on foot: townhouses, shops, the
  counting house, inn, smithy, chapel, Watch house, fish hall, sawmill, shed, the cottages on stilts,
  nine towers, four gatehouses, the harbour light and the keep to its roof. Stairs of ten kinds, 76
  pieces of furniture, lamps and hearths, windows seen through from both sides.
- **275 doors.** A right-click opens or shuts one; it shuts by itself after ten seconds, never on
  anyone. Humanoids and the undead open doors in their way, animals are held at them.
- **Brom and Thalia are indoors**, behind their counters.
- **The town wall is walked** from the harbour round to the harbour, through every tower.

## 2. How it is built

Everything comes from generators in `tools/blender/` (the design's section 9 lists the kits), so a new
layout of the town, which the user means to have made with the keep's mountain, reuses all of it, and a
piece made by the art agent takes a piece's place by its name. The build refuses to export a building
whose rooms a body cannot walk to, or with two faces in one plane.

The doors are the server's (`world/doors.rs`, `tick/doors.rs`): a shut leaf is one more solid of the
obstacle file, and every question the file answers skips a door that stands open.

## 3. What the checks found

Each of these was found by a check and not by eye, and is mended:

- **Nine buildings that could not be walked**: hearths beside doorways, plots too narrow for a stair,
  tables that sealed off a kitchen (`check_rooms.sh`).
- **Things of the outside seen from inside**: a water wheel half inside the mill, string courses
  through top rooms, crow steps in a loft, dormers running on into rooms, a line of sun down every
  corner (`poke_check.py`, new).
- **The keep hanging in the air** since the valley took its hill away (`check_held_up.gd`, new). It
  stands on the ground here.
- **Four townsfolk's names garbled** in the scene since the sky merge, so that `/con` on Thalia and
  Hadrik was refused in the zip `cfb46e4`. Put right, and held by `check_terrain_lockstep.gd`.
- **A hole in the movement rule itself, live until this build.** The proof that nobody leaves a room
  with its doors shut found a body that jumped on a stair set down in the street, through the wall of
  the house: it had come down between two treads with no room, and the search that puts a buried body
  somewhere free looks for ground to walk away over, wherever that is. Mended at the root: a player's
  floor counts its width (rule A20 in `docs/reference/invariants.md`).
- **The fuzz targets had not built** since the town moved to the coast (the bank soak asks for the
  banker's place from a function only tests had).

A review by five readers and three sceptics then read the whole branch and found eleven things that
held up (one did not). Nine are mended here, each with a test or a probe that fails without the fix:

- **A login on a deck over deep water ended the world, and does on the R720 today.** The login held the
  saved height between the ground under the body and the height a swimmer floats at. On a pier, or on
  the ship at the quay, the first is over the second, and Rust's `clamp` stops the program for that.
  Anyone who logs out there takes the server down at every login, for everyone. In the code since
  2026-12-01 (`09c5efa`). Test `a_character_left_aboard_the_ship_comes_back_aboard`. (Looked for the
  same fault elsewhere on 2026-12-24: every other `clamp` in the server whose limits are not plain
  numbers, in flight, swimming, placement, casting and factions, keeps its lower limit at or under its
  upper one by construction. This was the only one that could cross.)
- **A login on a stair set the body down in the next room, or in the street.** The search for somewhere
  to put a body asked for level ground to walk away over. A player now goes back where they stood if
  they can walk or jump away from there (`Obstacles::place_player`): of 245,615 places a body can stand
  in the town, 18,265 were moved before, up to 15.8 m, and two are now, by half a metre.
- **A bandit at a wide door met it at a slant, slid past, came back and slid past again.** It opens a
  door its way leads through, however it meets it.
- **A pet a storey below its owner thought it had arrived.** It walks to the stair, or warps up.
- **A door saw a hasted runner no further off than a walking one**, so it could shut on one.
- **A click was swallowed by a door behind a wall**: nothing was targeted, and nothing dropped. Doors
  have a physics layer of their own that only a right-click looks at.
- **Sitting down in a room, or dying there, sank the player's own body through the floor** by the 16 cm
  the floors lie over the ground. The engine's step set it on the ground it could see.
- **The forge and the fish hall emptied themselves in plain sight at 46 m.** The town's build now finds
  what lies open to the air (`tools/blender/open_air.py`) and the game draws that from 220 m. It found
  the crates and benches on the tower heads, too.
- **The doors' probe did not hold what a click asks for.** Its clicks are real ones now.

The other two are older than this branch and are live: two players nobody can reach can kill a creature
at no risk, and a client that holds back its first message walks the zone unseen. Both are mended on the
server's deploy branch since 2026-12-23 (`1f83186`, the live holes, waiting on the redeploy), and that
branch is merged into this one (section 7).

## 4. The body's floor, for whoever changes movement next

A body used to stand on what was under its middle point. Now it comes down to the lowest floor it can
reach with room all the way for its whole width (`Terrain::body_floor`; the client's copy is
`scripts/body_floor.gd`). Three earlier versions were thrown away: one that let the body catch the edge
of a top it fell past carried it up to a metre in a tick; one that asked for room only at a top's own
height missed what a push brings it against; and one that stopped looking four metres down answered
differently from above a top and from on it. The walk soak found the last two and now holds the claim
itself: a body has room wherever a tick brings it. A failing walk prints a line that plays it again and
tells every tick (`docs/reference/commands.md`).

It changes how the open world feels too: a run goes level across a gap narrower than the body, between
crates or boulders, and a jump from there works.

## 5. What it costs to draw

`tools/bench_zone.gd` on this machine's second graphics chip (the integrated one, about a tenth of the
card a player would have), the live build against this one, milliseconds a frame:

| Place | Live | With the rooms | Draw calls |
|---|---|---|---|
| Coldrun market | 29 | 41 | 1,542 to 2,446 |
| Coldrun quay | 40 | 44 | 1,245 to 2,002 |
| Coldrun upper street | 37 | 52 | 1,317 to 2,322 |
| where the inn's common room is | 39 | 55 | 1,726 to 2,458 |
| the keep's roof | 39 | 37 | 1,084 to 1,506 |
| the deep wood | 50 | 51 | 1,898 to 1,906 |

So the town now costs what the deep wood always has. The processor's share in the market went from 2.2 to
3.4 ms. The zone loads in 5.7 s against 5.3 (the rooms themselves take a quarter of a second). Not
measured on a player's own card. If it is ever too much, the first thing to cut is how far off the windows
stay clear (`town_pane.gdshader` `painted_from`, 36 m, and with it `ZoneInsides.PIECE_RANGE`).

## 6. Looked over once more, in the engine

Sixty-odd rooms, every street and the walls, photographed from eye level (`tools/shoot_zone.gd`, which
gained `doors=` and `level=1`; `tools/run_hidden.ps1` gained `-Gpu`). Pictures:
`F:/Projects/terrain_sample_renders/interiors_2026_12_23`. Four flaws of finish came out of it, all trim
(the obstacle file is the same bytes):

- **White stripes** where a passage opens into a stairwell: the panelling stopped nine centimetres short,
  as at a doorway with a case. It runs to the corner now, and both sides end in a post.
- **A pale line** along the stairwells: two centimetres of ceiling left between the stairs' hole and the
  wall. Painted as the wall.
- **A bright hairline** at the foot of a flight: the first riser stood 4 mm behind the floor's edge.
- **The stone foot of a plastered wall** stopped 30 to 50 cm short of one side of each corner, on every
  such house in the live town too. It goes round the corner.

## 7. Fuzzed, the deploy branch merged in, and how a creature uses a door

**Fuzzed.** The first run in WSL stopped on a find, mended in server `f19ed56` and client `d3a6f21`: a
body let down beside a top could come to rest where its feet had no room. `Terrain::body_floor` now asks
for room at the floor the body comes down to as well as on the way; the rule's fixture file holds the
case (four prisms, seven floors asked by hand), and the client's check replays 207 floors. An hour on that
commit then ran clean: `walk` 354,430 runs, `mob_chase` 471,706, no crash, timeout or out-of-memory.

**The deploy branch moved while this was built** (the live holes of December 23: server `1f83186`,
client `3d0dc4a`), and it rebuilt how a mob chases: a held mob takes the walk to its target in its head
(`Entity::own_walk`, `Feet::step`). Both deploy branches are merged into this branch (server `4ab5cc7`, then `a68125a` for what the planted
faults found, `ea45b62` for what the fuzzer found, and `f99aed5`, `df01fc4` and `92ff7f2` for what
its slow inputs led to; client `fb89b1b`).
The door rule was written again inside their step, the third of their stored keep-away fights was given the home it was
recorded with, and this branch's rules are **A18 to A20** (theirs took A16 and A17).

**How a creature uses a door was weak, and is built again.** Proving the merge showed two things:

- A bandit walked into any house that merely stood between it and its target, was held at the far wall
  and gave up, where a wolf walked round the house and fought.
- Of 600 chases after somebody standing in a one-room house (24 starts all round it, 25 places inside), a
  bandit got to them in 264. From the door's own side it was 106 of 175.

What it does now (`world/entity.rs`; the numbers are `DOOR_*` in `world/mod.rs`):

- **A door is opened where it leads.** A creature held at a shut door takes the walk through it in its
  head, by the steps its feet would take, lined up in the doorway. If that walk gets to its target it
  goes through. If not, the door is a wall to it, open or shut, until its target has moved half a metre;
  it keeps the newest eight such doors in mind.
- **A doorway is a place to walk to.** Held (stopped, or walking along a wall) it looks for the nearest
  door within 18 m, round a corner if need be. It lines up before the door, walks through, and the door
  it came through is a wall to it from then on, so it does not turn round and walk out again. The same
  brings it out of a house after somebody in the street.
- **On its way to a doorway it is held.** Those steps are no run at its target, so they count as held:
  it takes no damage past its one second, as along any wall (rule C5). The step that brings it through
  the door is progress, as a metre nearer is, and its giving-up clock starts again from there.
- **What it gets:** 544 of the 600, and 175 of 175 from the door's side. The 56 left start on the far
  side of the house, where the eight seconds a held mob is given run out before it is round to the door.
  That clock is the live holes' rule and is left as it is.
- **What it costs** (one creature in a row of five houses, 6,000 ticks a case, this machine): after
  somebody it gets to (pacing behind the row, or inside a house with a door) its worst tick took
  0.17 ms and the average is about a microsecond. After somebody it can never get to, pacing in a house
  with no door beside four doors that lead nowhere, a door-opening creature took 0.1 ms a tick on
  average and 0.95 ms at worst; a wolf there took 27 microseconds and 0.67 ms, which is what the walk
  in a held creature's head costs (the live holes' rule). The whole tick has 50 ms. Not measured with
  many held creatures at once, or on Coldrun's own file.

**A hole of my own making, found by measuring and closed the same evening.** The first version of the
doorway walk got 536 of the 600 there, and I counted arrivals only. Counting how long a creature that
never arrives can be struck showed 26 of the other 64 open to every blow for up to six seconds: on its
way round the house to the door its steps went as aimed (at the place before the door), nothing held
it, and where its clock ran out before it was round it went home. A wolf at the same wall is open for
its one second. Somebody at a window with a spell could have taken six free seconds a time from any
creature that opens doors. Now a creature that does not arrive is open for 20 ticks, its second, in all
56 of those chases, and the house test fails on a 31st.

**The anti-farming soaks play doors now, and the second one found a third thing.** The keep-away soak
(the live holes' proof that a creature nobody can be reached by is worth one second) had no door on any
ground and no creature that opens one. One fight in eight now has a house round the mob's home or round
a spot, or a wall or two with a door, and a mob that opens doors; where it can ever get to is asked with
every door open (`PD_SOAK_DOORS=1` plays only such fights). The same for the test that a way a mob says
it has is a way its feet take (`a_way_found_is_a_way_taken`), and that one failed at once: on 2,500
grounds with doors a creature said it had a way and did not get there in 55 of 9,245 cases (none of
73,097 without doors). The walk in its head went in at a door; its feet, turned aside by the same door
shut, slid on past along the wall, went to and fro before it, or walked off a ledge further on. While
that lasts the creature is not held, so it can be struck: one traced case was open for 45% of eight
seconds. Now a door that changes a step is asked for and weighed, wherever the feet meet it (straight
on, at a slant, or along a wall): 0 of 9,245, and 0 of 39,165 on 10,000 grounds that all have doors;
six of the grounds that failed are played in every `cargo test`. The keep-away soak keeps its second
over 20,000 fights played three ways: the seed of every day, another seed, and doors only (8,015
fights with a house or a door wall on the ground).

**The planted faults found five things no test caught.** Each rule of the code was broken on purpose
in a copy, one at a time, to see which test notices (51 rules, 18 of them the doors'). Five were
caught by nothing, and each was either a missing test or code that did nothing:

- *Held on the way to a doorway.* The house test counted how long a creature could be struck only where
  it never arrived. It now holds every chase to one second on the way to a doorway, arrived or not
  (whoever it is after may be gone before it is round), and fails without the rule.
- *A second, nearer search* (a door within 6 m in plain view, looked for on any step something turned
  aside). With it gone the soaks and the six hundred chases came out the same to the last number, and
  it weighed doors on every glance off a street corner. Taken out.
- *A door counted as a way to one side of a creature that is held.* The same: no difference anywhere
  measured, the other rules ask for that door a step later. Taken out. A test of the case it was for
  stays (a creature in a closet hardly wider than itself comes out by the door beside it).
- *The check for a door straight ahead.* One of its two conditions changed nothing and is gone. Taking
  the whole check out, so that only a door that changes a step is asked for, looked as safe and was
  not: the long run found 7 of 39,165 ways not taken (held at a door it is not lined up with, the
  creature set off along the wall). The check stays, and three of those grounds are played every day.
- *A body put back at any height* (the live holes' merge had moved the code its fault pointed at). A
  body found inside a solid that a later build stood there is put beside it, never up on its top: a
  new test, `a_body_found_inside_a_block_is_not_put_up_on_it`.

Held by eight new tests in `world/entity.rs` (a house in the way is gone round; the wrong house's door
is passed and the right one opened; a row of houses whose doors lead nowhere; a door that leads to
nobody is left shut; every chase from the door's side arrives, and on its way to a doorway a creature is
worth its second; a creature shut in a house comes out by its door, with a crate in the way too; one in
a closet comes out by the door beside it; the walk in a wolf's head stops at a shut door), two new and
one widened in `world/obstacles.rs`, the two soaks, and the planted faults.

**One test of the live holes' reworked on the way.** `a_body_that_leaves_under_water_comes_back_as_it_left`
swam its diver part of the way up by the clock, and failed once while this machine was busy with soaks
(the strokes carried it out over the top). The diver's depth is now set before it enters the world, as
the harness sets positions (`seed_height`): six passes in six with twenty-four threads of other tests
running beside it.

**What it still cannot do.** It follows through one door, not two in a row: somebody in a back room
behind a second shut door is found only by luck. It does not climb stairs after anyone: upstairs is a
perch like a crate (it evades after a second and gives up after eight, so nothing is killed from there).
From the far side of a large building it gives up before it is round. One answer to all three would be a
creature that follows the way its target went, as EverQuest's did; that touches the chase rule the live
holes rebuilt and its soaks, so it is a question for the user, not built.

**Fuzzed again, on the merged code, and the find was the soak's own fault.** An hour in WSL on
`4ab5cc7`: `mob_chase` 305,149 runs and `mob_keep_away` 134,978, no crash, timeout or out-of-memory;
`walk` stopped after 19 minutes and 27,820 runs on "landed on what is no floor". Played again here, tick
by tick: a GM flew at ground height into a pile of overlapping blocks at the plate's corner and let go
there (a flight can end inside anything), inside a block 0.3 m high, under a lintel exactly a body's
height over that block's top. The server stands such a body on the top (`aloft` in `tick/movement.rs`),
and because its head stops at the lintel the height comes out the last digit of a number low (14.299999
for a top at 14.3). The soak's check for "left under a step with no room over it" compared the two
heights exactly, took the body for one left under the block, and held it to the floor below. The server
is right and unchanged; the soak now tells the two apart by its own tolerance (server `ea45b62`), and the
walk is played in every `cargo test` beside the first one the fuzzer found
(`the_walks_the_fuzzer_found_keep_the_rules`, which fails with the comparison put back). 200,000 walks
pass. Nobody but a GM in flight can be inside a solid, so no player meets the case. Then an hour on
`ea45b62`: `walk` 222,730 runs, `mob_chase` 356,692, `mob_keep_away` 167,949, no crash, timeout or
out-of-memory.

**The fuzzer's slow inputs were a real cost: one login could hold the world up for two seconds.** That
hour left "slow unit" files, inputs that took 18 to 27 seconds under the fuzz build. Timed here they
took one to two seconds each, and none of it was the movement step (15 microseconds at worst). It was
`Obstacles::place`, the search that decides where a body is put when it is asked for somewhere it
cannot stand, or cannot leave. Measured on Coldrun's own file (every 1.5 m over a square 340 m across,
at three heights, as a creature and as a player: 309,174 placements), the code this branch had
committed took 82 microseconds on average and **2.08 seconds at worst**, for a player asked for in a
closed gap by the town's west wall. The world loop does nothing else for that long. The cause was this
branch's own: the search for a way out by a stair or a hop (`climbs_away`, new with the stairs) went
through a closed gap to its last corner with every kind of stride, and the search for somewhere near
then asked the same of every spot in the same gap (in one placement taken apart, 27 searches of
35,520 places were 1.29 of its 1.33 seconds).
The live build has milder forms of the same, which this cures too: about a second at one spot on the
ship's deck, and 20 ms for a creature respawning in one den (measured further down).

What it is now (server `f99aed5`):

- **An allowance.** One placement may walk 16,000 steps of 0.1 m looking for a way out of the spot
  asked for (`CLIMB_WALK`), 2,000 more for all the spots near it together, and try four spots by the
  sixteen straight walks. With nothing left a spot has no way out, and the body is put near by, as one
  shut in is.
- **Sized from the whole zone, not a guess.** Every spot of a half-metre grid, on the ground and on
  every top, where the searches on the level are boxed in: 4,562 nooks, 4,384 of which a player can
  leave (treads of Coldrun's stairs, and gaps among its cargo and stalls that are left by a hop). Half
  take under 600 steps. The longest takes 8,612, on the market terrace.
- **A player's searches go in another order**: long strides on foot, long hops, and only then the short
  ones of each, which walk several times as far over the same floor. The first number chosen, 8,000,
  moved a player standing on the ship's deck between her two stairs (boxed in by the rails and the
  capstan's bars, left by a hop: 12,222 steps the old way round, 6,310 now). That was caught by
  comparing all 309,174 placements with the old code's, which is why the zone was measured.
- **Cheaper searches on the level**: the winding search asks each solid's bounds before its outline,
  and comes before the straight walks.
- **Tried and taken out**: a search that goes on from the furthest place first. It made the worst nooks
  worse (the longest 15,954 steps against 12,222).

The worst placement is now 65 ms and the average 17 microseconds (test build, this machine); a
creature's respawn takes 0.14 ms at worst. 60 of the 309,174 placements come out elsewhere than
before, every one a body asked for inside a solid or shut in, put at another spot near by. Nobody who
stood somewhere they could leave is moved.

Held by three new tests and seven planted faults. `a_search_for_a_way_out_costs_no_more_than_its_allowance`:
a closed room 2.8 m across, where one placement walked 800,000 steps before and walks under 18,000,
and the body is put outside. `the_search_for_a_way_out_reaches_every_nook_a_body_can_leave`: over the
whole zone, where a search with twice the allowance leaves a player the real one does too, in no more
than two thirds of the allowance, so scenery that makes a costlier nook fails before a player is
moved. `a_solids_bounds_never_change_whether_a_step_keeps_off_it`. The faults: a smaller allowance, a
search that pays nothing, the old order, straight walks for every spot, no allowance for the spots
near, bounds trusted too far, and a second look that skips spots it never weighed. Rule A20.

The measurement itself is kept, as a test run by name and not by `cargo test`, since a time is no fact
on a busy machine (`how_long_a_placement_takes`, server `df01fc4`; the command is in `commands.md`).
The zone's proof also judges a body held up by the rims of two things it does not fit down between
(server `92ff7f2`), which is how a body often stands among crates.
The step counts above hold the search for a way out; the measurement is what found that the whole
placement was slow, and would find the next slow thing in it.

**The live build has the same fault in a milder form.** Measured on the code the R720 runs
(`1f83186`): a login at one spot on the ship's deck, the gap between her two stairs that the rails and
the capstan's bars box in, takes 0.4 to 1.4 seconds (its search for somewhere near tries sixteen
straight walks from every spot it weighs, each slow among so many solids), and a creature respawning
in one den 20 ms. Today that login ends the server instead (section 3: the pier and the ship); with
only that fix shipped it is a one-second hitch for everyone, each time somebody logs in there, and
the character is put a pace away. This branch's search cures it and leaves the player where they
stood. No patch for the live branch was made: its rule for a spot a body can leave is the older one
(straight walks only), so the cure there is not a small change. The user's call.

**The planted faults, all of them, on the final code:** 51 rules broken one at a time in a copy, 51
caught (the doors' 18, and the 33 of the movement and placement code).

**A scratch export, never for sending.** No zip had been made from this branch. A release export of the
client into a scratch folder took 18 seconds (the exe 311 MB, 287 MB in the live zip; stamped
`fb89b1b-dirty`, branch `feat/interiors`). The pack carries the ten room models, the door leaves,
`insides.json` and the obstacle file the server compiles in (57,941 prisms, hash `db4793308c8d`). From
inside it, with `APPDATA` pointed at a scratch folder so the player's own files were not touched:
`check_wire_layer`, `probe_doors`, `probe_stairs`, `probe_town`, `check_interiors`,
`probe_zone_world_loads` and `check_zone_scenery` all pass, and a plain boot to the login screen logs no
error.

## 8. Two fuzz hours on the placement fix: four more finds (2026-12-24)

The hour on server `f99aed5` (the placement search's allowance) ran `mob_keep_away` clean (143,982
runs), stopped `mob_chase` after eight minutes on a crash (43,202 runs) and `walk` after 54 minutes on
another (249,027 runs), and wrote four slow walks down. With those three mended, a second hour on
`74b586e` ran both mob targets clean (`mob_chase` 355,481 runs, `mob_keep_away` 122,492) and stopped
`walk` after 29 minutes (117,406 runs) on a fourth. All four were the game's faults, none the soaks'.
Each is mended, and its input is played in every `cargo test` and fails with the fix taken out (server
`c7c856f`, `2c5a84c`, `74b586e`, `2e351ed` and `f851505`; client `c30ddbc` and `5f2bba3`). None of them
is live: doors, and a body's floor that counts its width, exist only on this branch. A third hour, on
`f851505`, ran both mob targets clean again (`mob_chase` 359,756 runs, `mob_keep_away` 123,370) and
stopped `walk` twice more (once on `f851505`, once on the commit after), both times on the soak's own
rules and not the game's (below; server `621d7c8` and `7c180d1`, test code only).

**1. A door a creature had gone through was wall to it again when its target came back.** A creature
remembers the doors that led it nowhere, or that it has gone through, as wall to it while whoever it is
after stays where they stood (`Entity::shuns`, so it does not walk in and out of a doorway). The memory
was only left out while the target was away, and came alive the moment the target stood on the old
spot again. The fuzzer's chase: through a door to somebody, who leaves; back through the same door
after them, standing open; and they step back onto the old spot with the creature in the doorway. The
leaf was wall to it, it stood inside that wall, and its next step put it out as out of any solid: 0.59 m
in a tick, 0.89 m up a steep bank. Now the memory is forgotten at the creature's first step after its
target has left (`Entity::step_on`). What a player would have seen: a creature popping out of a
doorway, and one wrongly kept out of a room (it then evades and gives up, so nothing was killed for
free). The soaks hold a new rule for it: no door is wall to a creature standing in its doorway
(`Entity::walled_in_a_doorway`, asked before every step of both mob soaks).

**2. A body nothing could free was searched for on every tick.** A GM's flight ended inside a block's
column on a stair in a doorway, on the fuzzer's small plate. The search for a way out
(`Obstacles::way_out`) found its only place off the plate, where nobody is put, so the body was held
where it stood, still inside the solid, and the movement step ran the whole search again on every tick:
3 ms of each (test build), 0.75 and 1.43 s for the whole walks, which is what the fuzzer wrote down as
slow. The step now remembers where it looked from and how many times a door had moved by then
(`PerConnection::no_way_out`, `Obstacles::door_moves`), and does not look again from the same place
until a door moves. On the real zone this needs a GM ending a flight in a rock at the plate's edge:
1,042,578 placements over every solid in the zone were played for 40 ticks each, and no body the
placement puts down is ever stuck or searched for twice, with the memory or without it
(`a_body_put_in_any_solid_comes_free_and_is_looked_for_once`, the lean pass of 139,449 in every
`cargo test`; `PD_ZONE_PLACEMENTS=all` for every corner too). So it is insurance, and cheap. What is
left for a wedged body is the resolve step's own short probe, about 0.4 ms a tick, bounded.

**3. A falling body landed for one tick on a tread it could not rest on.** Beside a stair with a wall
at its corner, a body headed for the ground is pushed off the corner of the tread just over its feet,
into the wall, and back: the four rounds of pushing the rule allows end short of free, so it "has no
room" on the way to the ground and the lower tread under its rim is its floor. Standing on that tread,
the treads straight ahead of it are walls too and push it clear in one go, so the next tick lets it
down. One fall was counted as two, each from its own top (a fall past such a tread cost less than its
height should), and for a tick a body stood where nothing rests, which is the rule of the soak's that
caught it. A falling
body now lands only on a floor it would rest on (`Terrain::landing_floor`, used by the airborne tick).
Tried first and taken out: more rounds of pushing. That changed where bodies walking among crates end
up (three of the shared fixtures) and broke two of the zone's proofs.

**4. A step set a body down on a top it could not rest on (the second hour's find).** The third
find's twin on foot, and older than it: the same walk fails the same way on `92ff7f2`, before any of
tonight's fixes. Stepping off the edge of a stack of crates at the plate's edge, a body headed for the
ground had no room (the push off the one top over its feet led off the plate), so its footing was a
top a hand lower, under its rim. From there the tops beside it pushed it clear along the edge, and the
next tick let it down: at rest for a tick where nothing rests, and its fall counted from the lower
top. A step now takes its footing as a fall takes its landing (`Terrain::body_footing` returns
`landing_floor`); where the floor the body rests on is out of the step's reach, it has left the ground
where it stepped off, and its one fall is from there. The stair by a wall of the third find shows it
too: walking off the seventh tread's side, a tick's step (0.25 m) carries the body a hand's breadth
clear of the stair, to where a tread a foot lower was its footing for a tick
(`a_step_off_the_side_of_a_stair_by_a_wall_is_one_fall_from_where_it_was_taken`). At the stair's very
edge a lower tread does hold the body by its rim, as a ledge does, and that stays: the rule is only
that a body at rest rests. Nothing to gain by it either way: the fall was at most a hand shorter.

**A fifth stop, the soak's own fault.** The hour on `f851505` stopped `walk` after six minutes (23,126
runs) on the rule added for the second find: "a way out of a solid was looked for twice" from one spot.
The game was right. A body put down inside a block, where no place near would do for a placement, was
found a way out by its first step, a pace and a half away. It died, the soak put it down on the same
spot, and the step found it the same way out again, as it should. The rule is the game's only where the
search gave the body back the spot it stood on (that is what `PerConnection::no_way_out` remembers), so
the soak now remembers a spot only when the search left the body on it (server `621d7c8`). With the
every-tick search planted the third found walk still fails on the rule, and the new walk is the sixth
of the found walks: it fails with the rule's old wording.

**A sixth stop, the soak's again.** `walk` alone on `621d7c8` stopped after 13 minutes (29,115 runs) on
"a body in the air fell through the floor under it". A body buried in a stair under a low deck (a GM
flung where it stood in the flight's side, the tread under its middle higher than its feet) fell to the
tread under its rim that `Terrain::body_floor` gives it and came to rest there, free and held. The
soak's own copy of that rule held it up a tread higher, on one the server lets a standing body down
from. The two copies differed in one place: `Terrain::has_room` asks about the plate, the ground and
the head's room only of a spot a push moves the body to, and the soak's `fits` asked them of a body
that had not moved as well; the top under the body's middle, which it had no head room to step onto,
then made every tread "no fit", and the highest was its floor. The soak asks as the server does now
(server `7c180d1`). The client's copy (`BodyFloor.has_room`) already asked as the server does, and the
shared fixtures hold those two together. The walk is the seventh of the found walks and fails with the
old `fits`.

**The client's body follows the same rule** (`BodyFloor.landing`, which `player.gd` takes in the air
and on foot), or its picture would stand on the tread for a frame where the server's does not. This is
not a hair's breadth case: the fixtures' own scene (a stair of nine treads with a wall at its corner,
added to the server's fixture scenery) has a patch of free ground several centimetres across where it
happens at every height tried. The shared fixtures gained 170 landings: 100 plain ones, 40 in that
patch where a falling body goes on past its first floor, and 30 footings there where a stepping one
does; `check_obstacle_rule.gd` replays them and requires the 70 (it reads `0 differ`, and with the
loop taken out of the client's copy 40 differed when there were 40). `probe_standing_on_scenery.gd`
drops the real player body there, fast, from six heights (with the old rule two of the six stand on a
tread on their way), and runs it off the stair's side from eight starts. On foot the client only meets
the case when a frame's step is longer than 0.115 m, a run quickened by a song or a spell (a plain run
is 0.083 m a frame, and passes over the spot by way of the tread at the edge), so the probe's bodies
run under the quickest song: with the old rule two frames are spent on a tread that would not hold
them. The server's tick meets it at a walk.

**Found on the way: a wall-clock test that the new proof starved.** `the_world_ticks_twenty_times_a_second`
measures forty real ticks, and the world's clock skips the ticks a late wake-up ran past, as it should.
With a fifth proof using every core beside it, the test was woken late and took 2.40 s of its 2.0, in
two runs of the suite. The tests that use every core (`over_cores`, the walk soak) and that one now run
one at a time (`world::every_core`, test code only). The unit suite takes 22 s where it took 18.

**Proved on the new code.** The game's code is server `f851505` and client `5f2bba3`; the server's
tip `7c180d1` adds the two corrections to the walk soak, test code only.

- On `f851505`: the whole server suite (720 unit and 238 world tests, 1,005 in all), fmt and clippy
  clean, the fuzzing-feature check; the boot rehearsed on a copy of the dev database (`build="f851505"
  ... min_client=0.11.0 dev_cmds=false`, terrain `a45ef5341205`, `obstacles=57941 prisms (46512 walk,
  48330 sight, 275 doors), hash db4793308c8d`, `ledger check mismatches=0`); the long soaks (20,000
  keep-aways three ways: 8,313 fights, 8,015 with doors on every ground, and seed 7; 20,000 chases;
  20,000 ways, `[9245, 0, 0]`, and 10,000 with doors, `[39196, 0, 0]`; 2,000 zone chases; 600 zone
  farms; 200,000 walks, 40,549,128 ticks, the report the same in all 25 counts as before the footing
  fix, so the case needs the fuzzer to find it); both mob fuzz targets for an hour, clean (`mob_chase`
  359,756 runs, `mob_keep_away` 123,370).
- Against `f851505`, the client at `5f2bba3`: all 31 checks and all 62 probes; `check_obstacle_rule.gd`
  reads `170 landings (70 past the first floor) replayed; 0 differ`.
- On `7c180d1`: the unit suite, fmt, clippy and the fuzzing-feature check again; 200,000 walks (the
  same report again); every solid's placements (`PD_ZONE_PLACEMENTS=all`: 1,042,578 bodies put in
  solids, a way out looked for after it for 244, nobody left in one); `how_long_a_placement_takes`
  alone (Coldrun: 309,174 placements, 19 microseconds on average, 48 over 10 ms, 69 ms at worst; the
  camps' respawns none over a millisecond); the planted faults, 66 rules broken one at a time in a
  copy of the server, 66 caught, none missed (the eight for these fixes among them); and **an hour of
  `walk`: 335,351 runs, no crash, timeout or out-of-memory.**

**What the night says about method.** Six stops in four fuzz hours: four the game's (each a real
fault of this branch, none live), two the soak's (a rule written the same night that said more than
the game promises, and a copy of a rule that had drifted from the original in one condition). A stop
hides whatever lies behind it, so every fix gets a fresh hour, and a clean hour is the only evidence
that counts. To tell whose fault a stop is: print both sides' answers for the tick, then ask whether
the server's outcome holds together (the body free, at rest, and still there after the next tick). If
it does, the soak's copy is the one to mend, and the walk still joins the found walks, with a note
saying so.

## 9. Seen and left alone

- The sawmill and its wheel stand on dry grass, and the slip in 2 m of water, since the valley moved the
  river. For the new layout of the town.
- `feat/player-flight` also edits the movement step and `player.gd`, and moves to `PD_W0036`;
  `feat/portal-pit` also changes the obstacle file. Whichever merges second re-exports it.
- `feat/public-hosting` places `UseDoor` in `intent_class`, and its minimum client goes above 0.11.0, at
  its next merge.

## 10. Shipped (2026-12-24)

The user, asked whether to push the login fix, and whether to ship the interiors now or hold them for
the new town: "Go ahead. And I'll handle the redeploy. Thank you!"

In order:

1. **The login fix first.** The server's deploy branch went from `1f83186` to `aafd980` (one commit: the
   fix and its test) and was pushed.
2. **The fix merged into the interiors.** `feat/interiors` took the deploy branch in (server `e8512e1`).
   One conflict, in `tests/world/common/mod.rs`: the fix's harness helper `start_in_the_zone` is this
   branch's `start_in_the_town` under another name (this branch's kept). The fix's copy of the test in
   `tests/world/sea.rs` was dropped: the test lives in `tests/world/rooms.rs` here. The merged tree is
   byte for byte the tree of `7c180d1`, the commit section 8's proofs were made on
   (`git diff --quiet 7c180d1 HEAD`).
3. **The server's deploy branch** fast-forwarded to `e8512e1`. On the deploy checkout: fmt and clippy
   clean, the fuzzing-feature check, the whole suite (720 unit and 238 world tests, 1,005 in all).
   Pushed by name.
4. **The client.** `b39dd2a` names the wire protocol in the project notes (`PD_W0035`). The deploy branch
   fast-forwarded from `3d0dc4a` to it. On the deploy checkout, after a `--import` (the branch adds
   classes and models) and with the wire layer built from the deploy server (`gdext_net.dll` `2e2a1796`,
   4,567,552 bytes): all 31 checks and all 62 probes. Pushed by name.
5. **The export**, from the clean, pushed checkout: `[BuildStamp] stamped b39dd2a`, a release export, no
   error line. `builds/ProjectDawn-alpha-b39dd2a.zip`, 182,037,004 bytes (the exe is 311 MB). It
   replaces `cfb46e4` and every zip before it.
6. **From inside the unpacked zip:** a headless boot with no error, and `check_wire_layer` (complete,
   `send_use_door` among its sends), `check_interiors` (275 doors hung in the obstacle file's 275),
   `probe_doors`, `probe_stairs`, `probe_town`, `probe_zone_world_loads`, `check_zone_scenery` and
   `probe_standing_on_scenery`, each passing.
7. **The boot rehearsed** with the deploy checkout's binary on a copy of the dev database:
   `build="e8512e1" min_client=0.11.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor
   -60, hash a45ef5341205 obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash
   db4793308c8d`, then the `water` line, `wandering wildlife roamers=on slots=89 animals=113`, and
   `ledger check mismatches=0`; no error or warning.

**What the redeploy is.** No migration and no SQL: stop, copy, start. It carries three things at once:
the live holes of December 23 (`1f83186`, if that redeploy was not made by itself), the login on a
deck, and the open doors. From its first start a 0.10.0 build (the `cfb46e4` zip) and anything older is
refused at login, so the zip goes to every tester in the same hour. The R720 could not be reached from
the dev box on the 24th (SSH timed out), so what it runs today is not known here.

**Left.**

- The user's: the redeploy and the zip; then `interiors_and_doors_checklist.md` (69 rows).
- For the other branches, each by its own session: `feat/portal-pit`, `feat/player-flight` and
  `feat/public-hosting` merge the deploy branch in. The pit takes the keep out, where here it stands on
  the ground with rooms in it: keep this branch's town and that branch's fuller `check_held_up.gd`, and
  export the obstacles again. The vehicles take `PD_W0036`, and a deck that moves must count as a door
  that moved (`Obstacles::door_moves`), since the movement step keeps what it found until that number
  changes. The hosting branch places `UseDoor` in `intent_class` and goes above 0.11.0.
- After any merge that changes what stands in the zone or where a body may be put,
  `how_long_a_placement_takes` is run by hand.

**Asked and not answered.** Whether a creature should follow the way its target went, as EverQuest's
did: through two doors in a row, up a stair, round a large building. It would be one answer to the
three limits in the To-Do entry, and it touches the live holes' chase rule and its soaks. Not built;
it waits on the user's word.
