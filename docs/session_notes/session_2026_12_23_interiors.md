# Session 2026-12-22 and 12-23: every building entered, every door opened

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
  2026-12-01 (`09c5efa`). Test `a_character_left_aboard_the_ship_comes_back_aboard`.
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
(`Entity::own_walk`, `Feet::step`). Both deploy branches are merged into this branch (server `4ab5cc7`).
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

**The planted faults found three things no test caught.** Each rule of the door code was broken on
purpose in a copy, one at a time, to see which test notices (17 are caught now). Three were not:

- *Held on the way to a doorway.* The house test counted how long a creature could be struck only where
  it never arrived. It now holds every chase to one second on the way to a doorway, arrived or not
  (whoever it is after may be gone before it is round), and fails without the rule.
- *A second, nearer search* (a door within 6 m in plain view, looked for on any step something turned
  aside). With it gone the soaks and the six hundred chases came out the same to the last number, and
  it weighed doors on every glance off a street corner. Taken out.
- *A door counted as a way to one side of a creature that is held.* The same: no difference anywhere
  measured, the other rules ask for that door a step later. Taken out. A test of the case it was for
  stays (a creature in a closet hardly wider than itself comes out by the door beside it).

Held by eight new tests in `world/entity.rs` (a house in the way is gone round; the wrong house's door
is passed and the right one opened; a row of houses whose doors lead nowhere; a door that leads to
nobody is left shut; every chase from the door's side arrives, and on its way to a doorway a creature is
worth its second; a creature shut in a house comes out by its door, with a crate in the way too; one in
a closet comes out by the door beside it; the walk in a wolf's head stops at a shut door), one new and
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

## 8. Seen and left alone

- The sawmill and its wheel stand on dry grass, and the slip in 2 m of water, since the valley moved the
  river. For the new layout of the town.
- `feat/player-flight` also edits the movement step and `player.gd`, and moves to `PD_W0036`;
  `feat/portal-pit` also changes the obstacle file. Whichever merges second re-exports it.
- `feat/public-hosting` places `UseDoor` in `intent_class`, and its minimum client goes above 0.11.0, at
  its next merge.
