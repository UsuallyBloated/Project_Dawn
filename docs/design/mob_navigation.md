# Creatures that find their way: the design (2026-12-28)

The user's answers of 2026-12-28 to the four calls of
[mob_navigation_research.md](mob_navigation_research.md):

> 1. Build the route map
> 2. go ahead *(creatures spreading round their target)*
> 3. Some mobs are social and help eachother, and others dont. this will be a case-by-case basis.
>    Undead and animals arent typically social, but humanoids and intelligent creatures assist
>    eachother. This all happens within a particular range also.
> 4. Understood. i like your idea. *(the leash, the shore and evade stay as they are)*

This note says what is built, what a trial on Coldrun measured, how the route map is to be made and
used, and what the user decided about it.

**Merged and pushed 2026-12-30 (server `17cc839`), on the user's word ("Go ahead. ill wait to redeploy."):
slices S, 1 and 2, all of what this note calls built. Live on the R720 since 2026-12-31 01:47 UTC. What follows is
how it stood the day before.**

**Where it stood (2026-12-29).** Making room is merged into the server's deploy branch and pushed
(server `c7bed94`), on the user's word: "yes to all three, go ahead and merge and push". It is live
once the R720 is redeployed (server only: no zip). Everything else here is on the side branch
`feat/mob-navigation` in both repos (worktrees `F:\Projects\server-nav` and
`F:\Projects\Project_Dawn-nav`), and each slice waits for the user's word before it is merged or
deployed: the route trial (server `55fdaa2`, test code); **creatures that help each other (slice
S)**, built 2026-12-28 (section 6, server `2aeb9d7`); and **the map itself (slice 1)**, built
2026-12-28 and 12-29 (section 3.1): the tool, the zone's map as a file, and the server holding it,
read five times by read-only agents as it changed, and what is written of it here checked against
the code by a sixth pass (section 3.2). No creature reads the map yet.

## 0. What the user decided (2026-12-28)

Four calls were put at the top of this note. The answer to all of them, the same day: **"yes to all
three, go ahead and merge and push"**.

| # | The call | Decided |
|---|---|---|
| 1 | **Making room** (answer 2), built and tested (section 1). Server only: no zip, no wire change, no migration. | **Merged and pushed** (server `c7bed94` on the deploy branch). The redeploy is the user's. |
| 2 | **A creature on a route can be hit for one second and then not again until it has arrived and swung** (section 4.2). This is the rule creatures on their way to a door have had since 12-23. | **Yes.** |
| 3 | **A route never takes a creature further from its target than its leash** (35 m at the least; section 4.3). So a creature comes round a house, through a door and up the stairs, and does not run 300 m to a bridge to get at somebody across the river. | **Yes.** |
| 4 | **Which creatures help each other, and from how far** (section 6 has the table of every creature). | **Yes, as proposed:** Gnoll Raiders, Gnoll Brutes (and Greth) and Bandit Scouts, each from 15 m, when they see the fight; undead and animals do not; wolf packs as today. |

Nothing here waits on a decision now but the word to merge slice S and slice 1, and one line
flagged in section 6 (the wolf packs' token of hate). What is left is building: chasing by route
(slice 2).

## 1. Making room: built

Creatures that strike at one target used to come to rest on one spot and fight from inside one
another. Now one that stands on the place of another that was there first walks a few paces round
its target to a free place and fights on from there. About ten fit round one target; the rest stand
as before. WoW's creatures do this; EverQuest's did not.

It is written so that it cannot become a way to move a creature where a player wants it, or to buy
a second of free blows:

- Only a creature that is striking moves (in its attack, its target in reach, not rooted, stunned or
  mezzed), and it goes on swinging as it walks: its swings come exactly when they would have.
- Every step is one its own feet take and take back. It never steps down a bank it could not climb,
  off a ledge, into water, through a doorway or off the map.
- A place is one it can see its target from and walk straight at them from, and one it goes on
  striking from while they jump (asked of where it would really stand: on a stair, the tread).
  Every step of the walk there is held to the same, so jumping while a creature is on its way
  pulls it nowhere.
- Who was there first keeps its place. Nobody moves on account of a later arrival, and a ring once
  sorted stands still.
- Nothing of what decides whether a creature can get to its target (rule C5) is touched.
- What it may cost the server in one tick is bounded, however many stand in one another.

Where it is: `world/entity/spread.rs` in the server (the rule and 60 unit tests), a soak
of its own (`world/fuzzing/ring.rs`, fuzz target `mob_ring`: random fights of two to ten creatures
on one or two players, on cliffs, water, crates, bridges and at doors, held to every rule above in
every tick), one test with real clients, rule C7 in `docs/reference/invariants.md`, and a sheet for
play, `docs/playtest_notes/making_room_checklist.md`.

How it was checked, on the final code (server `c7bed94`): the 60 unit tests; the soak's 400 daily
rings, and 20,000 on request (14,429 played, 31.4 million ticks, no rule broken); 102 rules broken
one at a time in a copy, each caught by a test; one test with real clients; the whole server suite (1,168 tests, none failed); clippy and rustfmt
clean; and the fuzz target `mob_ring`, built in WSL for the first time and run for fifty minutes in
two runs (no crash).

Six reviews by read-only agents (on Opus: eight each in the first four, then six and four) went
over it; every finding was read in the source before anything was changed. The third found that a creature sent out to the widest ring
could be pulled in and out by a player who jumped on the spot. The soak then found a step the
creature's feet would not take back, under the edge of a low slab. The fourth, a review of those
fixes, found that on a hillside the way round to a good place could lead below the target, where
a jump broke the walk off and drew the creature a pace in; and that a look could spend all it may
ask on places it was going to refuse. The fifth found that the fix for that last one passed over
good places up a stair (no gain for a player: the creature stood in another), and that the soak's
counters did not show the newest rule ever deciding anything; the soak now counts what the rule
decides, and its players step back from a creature on its walk and jump, as somebody trying to
pull one about would. The sixth found no way for a player to use it: one limit (below), two
counters that were not exact, and that step back aimed the wrong way. Each fault is fixed and has
a test that fails without the fix.

What it does not do (and the code says so): the eleventh creature and on stand in one another; a
slow creature whose nearer places all turn out to be ones it cannot walk to (round a post, under a
platform) can run out of what one look may ask and stay where it is;
creatures that fight from a doorway stand as they came; round somebody standing more than about
0.6 m above them they do not make room at all (a jump would take that target out of reach); and a
creature at the very edge of its reach, on its place or not, still takes a step in after somebody
who moves a pace further off and then jumps, as it always has.

## 2. The trial: is a map made by the creature's own step good enough?

The research recommended a route map made from the world itself. Before designing it I measured the
plainest way to make one, on Coldrun, with the doors open: lay a lattice of standing places 0.2 m
apart over the town and **flood it by the creature's own step**, the very code its feet take
(`Feet::step_to`). A link from one place to the next exists only if that step is taken clean and
arrives on the next place's floor. Then cut the flooded places into blocks (rectangles in which
every place steps to its neighbours both ways) and keep only the blocks and the ways out of each.

The code is `world/entity/route_trial.rs` (test code, run by name; it is the measurement and is not
part of the game).

**Coldrun** (a window of 384 m by 459 m round the town's buildings; 619 named rooms, landings and
lookouts from the interiors' own proofs):

| | |
|---|---|
| Places flooded | 3,458,256, with 27.4 million links (11,818 of them one way: a drop a creature takes and cannot climb back) |
| Time to flood | 28 to 36 s on one core |
| Named spots reached | **616 of 619** |
| Blocks after cutting | 13,143 (263 places a block), 35,229 ways out; 1.2 s to cut, 0.4 s to find the ways out |
| One search from the market to a named spot, over the blocks | **0.34 to 0.48 ms** (over the raw lattice: 24 to 38 ms) |
| Length of a route over the blocks against the shortest way on the lattice | 1.07 times as long; 1.02 to 1.04 times once straightened |
| Points in a route | 126 to 134 on average, **18 to 20 once straightened** |
| Routes a creature's own feet then walk to the end, clean step by clean step | 595 to 610 of 616 as found, **598 to 615 of 616 straightened** (the better figures with the lattice set a few centimetres off round numbers; see below) |
| The same routes walked the way a chase walks (a slide along a wall counts as a step), at 0.125 and 0.225 m a step | 565 to 599 of 616 on the first lattice, **613 to 616 on the shifted one** |
| And at 0.09 m a step, the slowest creature's | 442 to 465 of 616 as found, 583 to 608 straightened |

**Open country** (a box of 128 m by 128 m on a hillside, trees and rocks, no buildings): 400,602
places in 2.1 s; 753 blocks (532 places a block) and 2,044 ways out.

What the trial shows:

- **It works, and it is the creature's own rule.** There is no second opinion about where a body
  fits: a link is a step the feet took. A map made by a library is an approximation that our step
  rule would still have to confirm link by link.
- **Searching it is cheap.** Under half a millisecond for a route across the whole town; a chase is
  never that long.
- **Round numbers bite.** Walls and lattice rows both sit on round coordinates, so a lattice row can
  lie exactly at touching distance from a wall, and a creature walking it at one step length is
  held where another is not. Shifting the lattice a few centimetres took the routes walked from 595
  to 610 of 616 (straightened: 598 to 615). The map will be laid off round numbers.

What it does not show, said plainly:

- **Three of the 619 spots are not reached** at 0.2 m, and which three depends on where the lattice
  falls (two garrets, two kitchens and the Watch house's barracks between the two runs; one garret
  in both). These are passages a body fits through with less than a lattice step to spare. On a
  0.1 m lattice round one of them the kitchen was still not reached, so at least one is a place a
  creature's step does not get to at all. I have not looked at each. A missed place costs only
  cleverness: a creature with no route does what it does today.
- **At the slowest creature's step (0.09 m) a quarter of the unstraightened routes stop early**
  when walked the way a chase walks (442 to 465 of 616 get there; straightened, 583 to 608). I have
  not found out why. It is the first thing to settle in the build; routes will be handed out
  straightened in any case.
- **The whole zone was not flooded.** From the two samples it comes to about twenty minutes of one
  core (a few minutes on all of them), roughly 400,000 blocks and a file of a few tens of megabytes.
  That is an estimate from one hillside and one town, not a measurement.
- **The library way was not run.** The research named the Rust port `rerecast`. Its own README
  lists tile generation as not done, and it leaves path queries to other crates. A trial of it
  would have meant writing both, to get an approximation that the step rule must then confirm. The
  flood needed neither.

## 3. The map

**What it is.** Standing places 0.2 m apart (set off round coordinates), each on its own floor, so
the storeys of a house are apart; flooded from the ground a creature can stand on by the creature's
own step, with every door open; cut into blocks; and for each block its ways out: a stretch of
border shared with a neighbouring block, across which the feet step both ways, or one way only (a
drop). A way out that crosses a door's leaf carries that door's number. The lattice itself is thrown
away: the map is the blocks and their ways out.

**Why a creature can trust it.** Every solid's outline, grown by a body's radius, is wider than a
lattice step, so none stands inside a lattice square whose four sides are all walked both ways:
inside a block a straight walk meets nothing. What the map cannot promise is the last few
centimetres at a top's edge or under something low (the lattice's own steps were taken; a
creature's are shorter or longer). So the map says **where to aim, never where a creature may
step**: every step on a route is still taken by the creature's own feet, and one that is refused is
refused.

**How it is made.** By a tool, not at boot: a new binary beside the obstacle export, run after any
change to the ground, the scenery or the waters (`export_obstacles.gd`, then the route tool). It
floods the zone in tiles of 64 m, on every core, and writes one file. The file carries fingerprints
of the ground, of what stands on it, of its waters and of the rules it was made by. The file is
committed and compiled into the server, as the ground and the obstacle file are (as built; the
first plan had the server load it at boot), and the boot line names it (`routes=<blocks>, ...,
hash ...`, or `routes=none (why)`): with a file that is no map, or one made from other ground, the
server runs without it and creatures do what they do today. A stale map can never be used, and a
missing one cannot keep the server from starting. Section 3.1 has what was built.

**Doors.** The map is made with every door open. A way out that crosses a door is open to a creature
that opens doors (humanoids and the undead), and to any creature while that door stands open. Coming
to a shut door on its route, a creature lines up and asks for it exactly as it does today: the door
code of the open doors build is used as it is.

**What else moves.** Nothing a creature on the ground collides with: doors are the only solids that
change. A vehicle is no obstacle to a body on the ground.

### 3.1 As built: slice 1 (2026-12-29; merged 2026-12-30)

The map, the tool that makes it, the file, and the server holding it. **No creature reads it yet**
(that is slice 2), so nothing in play changes with this slice. The server's log gains one field on
its boot line (`routes=`) and one line where the world starts (`route map`, or a warning that
there is none).

**Where it is** (server worktree `F:\Projects\server-nav`, branch `feat/mob-navigation`):

| File | What |
|---|---|
| `world/routes.rs` | The map: the lattice, floors, blocks, ways out, and what is asked of it (which block a spot is in, the nearest place to a spot, the stretch of border a way out crosses) |
| `world/routes/make.rs` | The making: where it begins, the flood, the walk down cliffs, the cut into blocks, the ways out; and the walks over a made map that say whether it is kept |
| `world/routes/file.rs` | The file: its format, what it was made from, how a world is handed it |
| `world/routes/proofs.rs` | Proofs on the zone's own map, in every `cargo test` |
| `bin/make_routes.rs` | The tool |
| `data/routes.bin` | The zone's map, 7.8 MB, committed |

**The zone, measured** (the valley as it ships, 24 threads at low priority, 2026-12-29, the last of
the day's makings):

| | |
|---|---|
| Standing places flooded | 206,403,512 (1.89 billion steps asked of a creature's feet, 1.3 to 1.4 microseconds a step) |
| Time to make | 99 to 114 s over the day's last three makings (4,096 tiles, then 284, 30 and 3 flooded again) |
| Blocks | **476,143** in 2,262 tiles: 414,415 on the ground, 61,728 on tops (floors, stairs, decks, rocks); 434 places a block on average |
| Ways out | 1,760,024; 10,520 pairs of blocks are joined one way only (the feet step from the one into the other, and no way out leads back) |
| Cliffs | 4,381,046 lattice points of faces walked down; no place on any |
| Doors | 931 blocks stand in a doorway; 274 of the 275 doors have one |
| Walked before the file is written | 2.18 billion places and steps in 118 to 140 s, **no fault** |
| The file | 7,792,111 bytes, hash `7a2a547bea12` |
| Coldrun's named rooms, landings and lookouts | **616 of 619** are places a walk over the blocks comes to from the arrival point |
| The boot line | `routes=476143 blocks, 1760024 ways out, 2262 tiles, hash 7a2a547bea12`; from the process's start to its first log line, by which the map has been read, 0.25 to 0.35 s, and to its ledger check 0.5 to 0.8 s (two runs on a busy machine; what share of it is the map was not measured) |

So the estimate of section 2 held for the blocks (about 400,000) and for the wait (a few minutes
on every core: two to make, and two more to walk, which the estimate did not count). It was low
for the work in it (about 40 to 45 minutes of one core to make, not twenty) and high for the file
(8 MB, not tens).

**What the map is, as built.**

- **It is whatever a creature's own feet come to from where one may be put, and nothing else.** A
  making begins at every lattice point of ground an animal may be put on (the wildlife's own map of
  it), on the floor a body put down there comes to rest on, and goes on by the feet's clean steps,
  eight ways from every place. The first two versions also kept the flood inside a bound read off
  the ground's triangles. That bound is gone: it was a second opinion about where a creature walks,
  and it was wrong both ways (3.2).
- **No place is on a cliff, and cliffs are walked down.** A face (ground steeper than 60 degrees)
  is nowhere a creature stands. Its feet do go down one, though: a step from a place onto a face is
  followed on down it, by the lattice's eight steps and never upward, and wherever that comes off
  the face onto a floor a body stands on, the flood goes on from there. So the ground at a cliff's
  foot that only the way down leads to is in the map. No way out of a block leads down a face (a
  route never sends a creature over a cliff), and nothing climbs one: the crest between two faces,
  which the first flood of the zone zigzagged up into the mountains (15.6 million blocks), is not
  climbed. A player cannot climb those crests either (`nobody_zigzags_up_the_crest_between_two_faces`).
- **A place is a lattice point and a floor, not a height.** A step onto a spot ends at slightly
  different heights from different sides (a hair of rounding at a top's edge), and by height one
  spot became two places. A floor is the bare ground, or the tops of one band of 5 cm; two treads
  of a stair that overlap at one spot are two floors.
- **A step that ends a hair beside a kerb has come to the kerb.** Doorsteps and stair treads in
  Coldrun end exactly on lattice rows. The feet's step to such a point ends on the low side by a
  hair, where a body standing at the point itself stands on the step. Such a step is taken to have
  come to the step's top (a step high at the most). Before this rule a proof on the zone read 588
  of the town's 619 named rooms: 28 of them, in four buildings, were whole inside and cut off at
  their own doorsteps (the other three are the ones still missed, below).
- **A place is one a body rests on.** Under a top no more than a step (0.5 m) over it (the next
  tread of a stair, a stool's seat) a body would be standing on that top, so the spot under it is
  no place. (Under a table 77 cm high it is no place for want of room.) A making begins where a body put
  down comes to rest and has room, climbing as the server's own placement does (the first version
  climbed once, and on three things stacked it began inside the third: the zone's map had stray
  one-place blocks under furniture, and has 264 blocks fewer since).
- **Feet that rest on a top are on a floor, whatever lies a centimetre over them.** A top within a
  centimetre of the feet is their floor, and "within a centimetre" is asked once (asked twice, as
  a sum and as a difference, the two round apart five metres up, and a mat a centimetre thick
  would have cut the map in two along its edge; the zone has no such spot).
- **Over deep water a place is on a top**: a pier, a jetty, a bridge, the harbour light. Nothing
  stands in swimming depth.
- **A block never has a door's leaf across it.** Places in a doorway (where a shut leaf would meet
  a body) are blocks of their own that name the door, up to two doors a block. That is what slice 2
  needs to know which blocks a shut door closes.
- **The file says what it was made from, four ways:** the ground, what stands on it, its waters,
  and the rules of the making (the numbers the flood reads, each by name, and a number raised by
  hand when the making's code changes or a number that list does not name does: `file::MAKER`). A
  world is handed the map only when all four are its own. A change to the feet that the
  fingerprint does not see still meets the three tiles walked and the two made again in every
  `cargo test`.
- **A made map is walked before it is kept**, by the same code in the tool and in the tests
  (`make::walk`), and the tool writes none with a fault. For what is wrong in it: no two blocks
  hold one place; every place is one a body rests at, on its block's floor, on no face, in the
  doorways its block names; every place steps to its neighbours in the block and back; every step
  of every way out is taken and ends in the block it names. And, of the whole zone's map, for what
  it lacks and what it has too much of: every step the feet take from a place is carried by a way
  out and comes to a place the map has; every place a making begins from is in it; and one walk
  that goes as a making goes (out by the ways, down every cliff a place steps onto) comes to every
  block, and finds the ground below every cliff. The answer is the same on any number of cores.
- **The tests are stricter than the server.** The server boots with any file (it says `routes=none
  (...)` and runs without). `cargo test` fails when the compiled file is not a map of the compiled
  ground (`the_compiled_map_is_a_map_of_the_compiled_ground`), so a change to the scenery that
  forgets the tool does not ship. Three tiles of the zone's own map are walked in every `cargo
  test` (the market, a tile of open country, a tile with a cliff's top in it), the last two are
  made again and held against the file block for block, and the town's rooms are counted.
- **The same map on Linux.** The map is made on the dev box, on Windows, and the host is Linux
  (so is the on-demand CI, whose `cargo test` makes two tiles again and walks three). On the
  final code the file made on Windows was read under Linux (WSL), taken for a map of that
  build's ground, and walked: 2.18 billion places and steps, no fault. The map made again there
  is the same 7,792,111 bytes. So the feet reckon alike on the two, to the last digit, wherever
  this zone asks them. Nothing runs that check by itself: it is worth doing again after a change
  to how the feet or the making reckon (a copy of the tree into WSL, `make_routes --check <file>
  --verify`, then `--out` to a scratch file and `cmp`).

**After any change to the ground, the scenery or the waters** (in the server repo, after
`export_obstacles.gd`, `export_terrain.gd` or the valley import have written their files):

```
cargo run --release -p projectdawn-server --bin make_routes -- --out crates/projectdawn-server/data/routes.bin
```

About four minutes on every core after the build: two to make the map, two to walk it. Commit the
file with the change (the repository grows by its 8 MB each time). The redeploy does not change:
the map is inside the binary.

**What the map does not have, said plainly.**

- **No way down a cliff, and no way down off a solid more than a step high.** A creature running
  straight at somebody takes both (its feet go down a face, and off the edge of a wall or a crate
  it slides clear). The map has the ground at the bottom and no way out that leads there, so a
  route leads round by the slope or the stair.
- **Ground that only a slanting walk across a cliff comes to.** The walk down a face goes by the
  lattice's eight steps. Where the only way that never rises runs between two of them (a terrace
  beside a strip, both falling the same way, a face between), the feet could cross and the map
  does not, and no walk over the map says so, since the walks go down a face as the making does.
  A test states it (`ground_only_a_slant_across_a_face_comes_to_is_not_in_the_map`). In the zone
  such ground would have to be shut off from every other way and from where animals are put; I
  know of none and have not searched for one.
- **A floor that only a slide off a high solid comes to** (a walled yard a creature can only drop
  into) has no place unless an animal may be put there.
- **A thin threshold on a lattice line under a lintel lower than a body's height over it.** The
  step is taken to have come to the threshold's top, where the head has no room, so that point is
  no place, though a body walks through beside it. 616 of the town's 619 rooms are joined with the
  rule as it is, and none of the three that are not is one of these (below).
- **A place in more than two doorways** is in a block that names two of them. The tool counts
  them; none today.
- **Three of Coldrun's 619 named spots**, each looked at on 2026-12-29 (the solids round it, the
  map's places, the feet's steps between them).
  - Two kitchens (`market_19_2`, `waterfront_9_1`): the walk comes in at the kitchen door, and
    the named spot lies behind the kitchen table, in a part of the floor that is in the map and
    that no walk over the blocks comes to. Every way round the table is a body wide and less
    than a lattice step more, and no row of the 0.2 m lattice lies in a band that narrow. In
    the one it runs between the table and a wall (0.936 m: a body and 13.6 cm; the table's other
    end is 0.59 m from its wall). In the other there are two: between the table and a bin
    (0.800 m: a body and nothing) and between the table and the wall (0.955 m: a body and
    15.5 cm, with a stool standing in it). In the boxes looked at, no step of the feet leads
    into the part behind either table or out of it; the only steps between a place that is
    joined and one that is not are six in the first kitchen, down off the top of a stool on the
    door's side of the table (the stool's top is a scrap of the map of its own).
  - The Watch house's barracks has no place at all. Its outside stair stands 8 cm off the wall,
    and the sill of the door upstairs reaches 3 cm out to the landing: a crack 5 cm wide is left
    under the doorway, with the yard 3.6 m below. One column of the lattice lies in the crack, and
    the feet take no step that ends with the body's middle over it (they would come down in a
    slot no body fits). So nothing of the map is upstairs there, and that door is the one door of
    the 275 with no block in its doorway. It is a fault of the town's model, older than the map.
    Read in the feet's code and not tried in play: today a creature that runs in at that door
    is refused a step that would end in the crack, and from the same spot after the same target
    it is refused it again the next tick. The zone's creatures stride 9 to 22.5 cm a tick, so a
    run in at the door has such a step between about one time in five (the fastest) and one in
    two (the slowest). An animal, which opens no doors, then stands there held. A creature that
    opens doors weighs the doorway (`Entity::weigh_doorway`), lines up before it and tries
    again, and by its stride gets in or is kept out. Held, a creature evades after a second and
    gives up after eight (rule C5), so nothing is killed from the barracks: the crack gives a
    player no more than any rock a creature must go round. Closing it means the town built
    again, an obstacle export and a re-make, with a zip and a redeploy: it waits for the next
    change to the town.

  A creature after somebody in one of the three has no route and does what it does today.
- **7,045 blocks no walk comes to from the arrival point** (469,098 of the 476,143 are joined to
  it): ground cut off by rocks, cliffs or water that an animal may still be put on, or that a way
  down a cliff leads to, and scraps indoors (the two kitchens' floors behind their tables, the
  tops of stools). Not looked into one by one; a creature there is routed within its own patch.
- **One door of the 275 has no block in its doorway**: the Watch house's door upstairs (above).
- **Which block a body is in is asked of one lattice point** (`locate`): on the outer hand's
  breadth of a stair's tread the answer can be none. The nearest place to a spot (`near`) is
  there for slice 2 to ask instead.
- **The map is the zone with every door open.** Which doors a creature may use, and what a shut
  one does to a route, is slice 2.

### 3.2 The reviews of slice 1 (2026-12-29)

Read-only agents read the slice before it was kept (Opus, one area each; ultracode was on), five
times as the code changed, and every finding was read in the source before anything was changed.
Nothing found was a way to cheat: nothing in the game reads the map yet. What they were for is
whether the map is true and whether the checks that hold it are as strong as they say.

**The first read, nine readers, 27 findings.** What was real, each mended, and each but the last
(the tool's arguments) with a test that fails without the fix:

- A file made to be read wrong could overflow a number while it was read (a panic in a test build;
  a release build wraps the number, and it was then checked like any other). Only the server's own
  compiled file is ever read, so nobody outside could have fed it one.
- A spot thousands of kilometres off the plate was given a tile number that came round to a tile on
  the plate, and one further still overflowed the search round it. A spot off the plate is nowhere
  on the map now, asked first.
- The search for the nearest place looked a fixed 0.3 m up and down, so up a hillside it found
  nothing two steps away; it now allows what the steepest walkable ground rises over the distance,
  ranks by distance in three dimensions, and looks no further than 4 m whatever it is asked.
- The fingerprint of the rules left out a dozen numbers the making reads. Each is named in it now.
- **Nothing asked whether a made map held all there was.** A map with a way out dropped walked
  clean and would have been written. The walk for what the map lacks is the mend.
- The walk's tests did not ask the step back, the neighbours along z, or tops; the shore rule and
  the file's "kept once" fold had no test; the tool passed over arguments it could not use (the
  tool has no tests of its own: its refusals are tried by hand).

**The second read, five readers, 26 findings.** The walks still could not see a region that was
missing whole: an empty map passed every one of them and would have been written over the good
file. Now every place a making begins from is asked for, and every place is asked what the making
asked before it kept one. The tool tried its output path only after four minutes of work, counted
no more than the twenty faults it printed, and let a window lying off the plate through; each is
mended.

**The third read, three readers, 19 findings, and what came of it.** The rule that kept the map
out of the mountains read the ground's triangles, and it was wrong both ways: it refused a cliff
that a creature's feet do walk down from one side, and it crossed a plain ridge that is a cliff on
both sides. No check could see either, because every check used the same reading. Corrected to
agree with the feet triangle by triangle, the next making put the mountains back in the map:
590,570 blocks, inside a bound that now took in 91% of the plate (the places made lay over about
85% of it), where an animal may be put on 52%. The tool's own walk
refused to write it, with 545,700 faults. That is when the bound was dropped and the making given
the feet themselves to go down cliffs with (3.1). The same read found that a place on the ground
under a low slab passed every walk, that nothing asked whether a roof in the map is ever come to,
and that a floor asked for again at the height it was given back at could come out another floor.
Each has its walk or its rule now, and a test.

**A proof on the zone, between the reads.** With the new making, the town's rooms proof read 588
of 619: the counting house, the harbourmaster's and others were whole inside and cut off at their
own doorsteps, whose edges lie exactly on lattice rows. The rule for a step that ends beside a
kerb (3.1) is the mend; the proof reads 616 again.

**The fourth read, ten readers (five areas, each checked by a second), on the new making: 26
findings.**

- **A making began inside furniture.** Where three things are stacked it began on the second,
  inside the third. Confirmed on the zone's own map (stray one-place blocks in the market). It
  climbs to where a body rests now, and a spot under a top a body would be standing on is no place.
- **A jetty's step over deep water was no place** when its edge ended a hair from a lattice point.
- **Feet deep under the ground were given the ground as their floor**; the lift is a step at the
  most now.
- **The counts left out every tile that is all cliff**, and counted only the last flood of a tile.
- **The walk that decides whether a map is written lived in the tool, where no test ran it.**
  Turned about, it wrote what it was given and every test passed. It is in the library now, the
  tool and the tests run the same code, and a test holds it. That test at once found that the same
  map walked on one core and on three named different blocks in its report (the counts agreed);
  the walk goes through its work in order now.
- Tests that could not fail, or held less than their names said, were written again, and twelve
  were added (a tile flooded twice, two cliffs one below the other, a stair whose treads end on
  lattice lines, a jetty's step, a body under the ground, the walk itself).
- Three limits were found that are kept and written down (3.1): the slanting walk across a cliff,
  a floor only a slide comes to, the thin threshold under a low lintel.

**The fifth read, six readers (three areas, each checked by a second), on the fourth read's
fixes: 13 findings.** Two were rules that could make a wrong map (one left a row of places out,
one began a making where no body would be put), in arrangements the zone turned out not to have:
the map made with both mended is the same map, place for place.

- **A top exactly a centimetre over the feet could be no floor at all.** Asked once as a sum and
  once as a difference, "within a centimetre" rounds apart a few metres up; the top was looked at,
  not taken, and nothing else was looked at. Along the edge of a mat or a threshold a centimetre
  thick, a row of the lattice had no place and the map was cut in two. It is asked once now.
- **A making could begin where the server would put no body**: a spot whose floor is given two
  centimetres over where the body rests (the next plank of the same floor ends a hair from it),
  beside a top that is a wall from the one height and a step from the other. A body put down is
  asked for room where it rests.
- **The fingerprint of the rules did not name how many tops a body put down climbs**, which the
  making has read since the fourth read. It does now, so every file made before today's last is
  refused (none was ever committed).
- **Seven named a rule no test would have caught, broken** (six rules: one was named by two
  readers). That the walk of everything runs the walk of the steps and the walk for blocks laid
  over one another (the very thing the walk was moved into the library to hold); the count of
  what a making lost, which every test only ever asked to be none (it is a function of the tiles'
  floods now, and a test gives it something to count); the climb to where a body rests (nothing
  in a test was piled high enough); a top under water; the order the walk that goes as a making
  goes is handed its blocks in (held by which core finished first); the walks down faces a tile
  is handed, kept from round to round. Each has its test.
- **Two were tests that did not show their own case came up, or said more than they asked** (the
  proof on a cliff's top, the stair whose treads end on lattice lines). Both ask it now.
- **`file::MAKER` had not been raised though the making had changed.** It is still 1: no file had
  ever been committed, and the number added to the fingerprint refuses the older files all the
  same.

**A check of the records against the code and the saved outputs, four readers.** Thirty
corrections to what was written here and in the other records (counts, causes, wording: this
section and 3.1 are as corrected), three to comments and to the tool's own words, and one to the
code. How near its point a step of the feet must end to have come to it was a bare number in
`feet_step`, and the fingerprint of the rules did not name it; it is named (`STEP_ENDS_WITHIN`)
and in the fingerprint now, and the map was made again for it: the same map, place for place.

**Planted faults.** Each rule of the making, the map, the walks, the file and the tool's walk was
broken one at a time in a copy, and the route tests run. The first run, on the first version,
caught 51 of 71. Of its twenty misses, eighteen were rules no test isolated (a case hidden behind a
neighbouring rule) or held at all, and each got a test; one (a place the flood steps to is a place)
no test ground can show, and the tool's walk of the whole zone holds it (below); and one, how many
ways out a file says it holds, was left out of the next list without a word and found again at the
end (below). The list grew with the code through nine forms.

The eighth, run whole twice on what was then the final code (first to last in one copy, last to
first in another, the same answer: 199 planted, 193 caught, 2 expected to pass, 4 missed), still
found four:

- **A hole in the tests.** The search for the places near a spot (`near`) lays its box in each
  tile's own numbers. Every test ground lay in the four tiles round the plate's middle, where a box
  laid in the plate's numbers loses nothing; east of the middle, half the zone, it would have found
  no place. The code was right and nothing held it. A test on tiles on every side of the middle
  does now.
- **A check hidden behind a second.** The tool's probe says when a spot is off the plate, and a
  later check said the same of every spot the test asked. The test asks the two only the first
  holds (a spot that is no number, and one just off the plate whose nearest lattice point is on
  it).
- **A condition that did nothing.** The checking walk went down from a point of a cliff only "on
  the plate"; past the plate's edge the ground is the floor, flat, so nothing there is a cliff. It
  is out of the code, and a test asks that a cliff ends where the plate does. Beside it stood "in a
  tile that has a number", held by nothing for the same reason: the keeper of the points gone down
  asks that itself now, with a test.
- **A second lock.** Where a step comes off a cliff, the walk asks again whether its end is a
  place, and the making asks the same in two places. A clean step of the feet ends only where a
  body stands, so none of the three is ever the bound: the zone's map made with all three taken out
  is the same map, byte for byte, and the walk of it finds nothing. They stay, and the list names
  them as expected to pass.

The ninth list, 203 faults, each planted in a copy of the final code (two copies, working from the
list's two ends until every fault had its answer): 198 caught by a test, 5 expected to pass and
passing, none missed. The five are those three; the same question asked by the level flood, which
no test ground turns on and the zone does, at five lattice points (with it out the map gains five
places where no body stands, and the tool's walk refuses to write it); and how near its point a
clean step of the feet must end (a step of three pieces at the most ends within a third of a
millimetre of its point, so the millimetre is never the bound).

**The file's reader, 23 more.** The lists had planted the reader's checks of a whole map (its
magic, its hash, its count of blocks, `check`); the bounds it holds each number to as it reads had
never been planted, and the count of ways out had dropped out of the list. That count turned out to
be held by two checks, each hiding the other from any test that asked only whether a file was
refused, so the reader's test asks each for its own reason. Planted then, the first run caught 15
of 23. The eight it missed were all bounds whose breaking is refused a little later and for another
reason, by `Routes::check`, by a count at the file's end or by the bytes running out (where a block
ends, where a way out ends, a corner way's place, how many blocks a tile and how many ways a block
may say it holds): second locks, each of them. The reader's tests ask each of those for its own
reason too, and the second run caught 23 of 23. One bound is left unplanted on purpose: with the
limit on how many blocks a file may say it holds gone, the reader asks the machine for 86 GB. The
test asks that count and holds the reader to its reason, so the bound's going would be told of.

## 4. How a creature uses it

### 4.1 When it asks

Nothing changes while a creature can run straight at its target. It asks for a route at the moment
its feet are held or turned aside and its own walk does not get it there: the moment it starts to
follow a wall or look for a door today. It asks again when its target has moved off the end of its
route (by more than a couple of metres, and no more often than twice a second). A tick may answer a
handful of such questions (a budget in searches and in blocks looked at); a creature whose question
waits a tick is held meanwhile, which is the safe side.

A route is a list of points to walk to, straightened. The creature's feet take each step toward the
next point. A step that is refused (a door shut since, a pace of rounding at a ledge) sends it to
ask again; with no route it is held as it is today.

### 4.2 What a route does to rule C5 (the rule that there is no free kill)

Today a creature that cannot get to its target by its own walk is worth one second of blows, then
takes no damage, and after eight seconds goes home. A creature on its way to a doorway is held in
that sense for the whole way, however freely it steps (since 12-23: before that it could be struck
for six seconds on its way round a house).

**A creature on a route is held in exactly that sense.** It can be hit for what is left of its one
second and then not again until it has arrived and swung. The one thing that changes: **it does not
give up while it is getting nearer along its route.** The eight seconds are counted from the last
time it came a metre nearer by the route, as they are counted from the last metre nearer in a
straight line today.

So the route map adds no way to hurt a creature that cannot hurt back. It takes one away: today
somebody behind a fence or indoors can stand out a creature's eight seconds and it goes home; with a
route it comes round, and it cannot be hurt on the way.

What a player sees: a creature struck from where it must go round a house says "evading" after its
first second and keeps coming. That is what it says today on its way to a door.

**Decided 2026-12-28 (user: "yes to all three").**

### 4.3 How far a route goes

A creature drops a target that is further from it than its leash (twice its aggro range, 35 m at
the least), as it does today. A route that would take it further than that from its target is not
taken: to the creature there is no route, and it does as it does today (held, evading, home after
eight seconds). So routes are short: round a building, through its doors, up its stairs, over a
footbridge beside the fight. Somebody across the Coldrun, with the bridge 300 m off, is as safe
from a wolf as today.

This follows from answer 4. If creatures are later to run for the bridge, it is the leash rule that
changes, not the map.

**Decided 2026-12-28 (user: "yes to all three").**

### 4.4 Walking home, and pets

A creature walking home is held 8 s at a wall today and then warps home; a following pet warps to
its owner. With the map both walk. They are the last slice: nothing about a fight depends on them.

### 4.5 As built: slice 2 (2026-12-29; merged 2026-12-30)

Server only: no wire change, no migration, no zip. Rule C10 in `docs/reference/invariants.md`; the
sheet is `docs/playtest_notes/creatures_find_their_way_checklist.md`.

| | |
|---|---|
| `world/routes/search.rs` | The search: from way out to way out over the map, the steps of the walk, `take` (one step by the creature's own feet) |
| `world/entity/route.rs` | When a creature asks, the tick's answers (`answer_all`, after the AI sweep), the walk (`on_route`), the heal |
| `world/entity.rs` | The chase's two lines: walk the route it is on; ask where a step was held |
| `world/fuzzing/round.rs` | The way-round soak, and fuzz target `mob_way_round` |

**What a creature does.** It runs, follows walls and finds doorways as before. A step held, with no
doorway in hand and its own walk in its head not getting there, and it asks; the answer comes after
the same tick's sweep. It walks the route by whole lattice steps, each one asked of its own feet, at
its own pace. Every 0.4 s it looks whether its own walk would get it there by now, and if so it
leaves the route and runs. They move more than 2 m from where the route ends, and it asks again and
walks on meanwhile. A "no" stands until they, it, or a door have moved.

**Decided in the build, the user's to overrule:**

1. **After eight seconds of walking routes it is at full health again, where it walks**
   (`route::HEALS_AFTER`, one number). Before, somebody behind a fence stood out the eight seconds
   and it went home and healed. With routes it keeps coming, and somebody hopping a low fence could
   rest every time it went round while it kept its wounds: wearing it down at no risk. Counted is
   the time it has walked, in all, since something last let go of it.
2. It takes nothing on its way from bystanders either: held is held for everybody.
3. A creature that opens doors pays 2 m for each shut door on its way, so it takes an open one that
   is nearly as near.
4. Rooted on its route by a pond it has not come to, it is held; in the open by the same pond, never
   on a route, it is open until it meets the water, as it always was.

**How good its routes are.** Against a search that looks at every way there is, on a small ground
with walls, a room and a deck: the longest was 2.9% longer than the shortest, and 18 of 654 were
more than one in a hundred longer. (A route follows the shortest way to each step out of a block,
wherever along the block's edge that came out; now and then another place of the edge would have
been the better one to go on from.) A diagonal step inside a block may be one the feet refuse, on a
steep hillside: 72 of 78.6 million over the zone. The creature takes a straight one there.

**What it does to fights.** On the zone's own open country nearly nothing: of 4,000 places drawn at
random a route came into 8 of 2,890 chases in the open and 14 of 1,110 among rocks and trees, and
those got there that had not (98.4 in 100 among solids without the map, 99.6 with it), as open on the
way as before. (Whether those were the leaning rocks flagged on 2026-12-23 was not looked at one by
one.) In Coldrun it is another game: a creature follows in at doors, through rooms and up stairs. From the proof on the zone: of 4,968 routes asked between
rooms, 4,504 were found and every one of them walked to its end by a creature's own feet; 456 had no
way and 8 were too far.

**Four holes in the older chase, found by the new soak, all of them on the live server until this
branch ships** (rule C5):

- A creature on a bridge, a pier or an upper floor whose target went underneath followed them
  overhead, every step free, open to a second player's blows for as long as the first walked up and
  down (measured in a test: 1,200 ticks of 1,200). Routes would have made it common, since creatures
  climb stairs now. It is held from the first such step, asks, and comes down.
- What it had seen of its own walk was good for two seconds of somebody who stands, whatever a door
  did meanwhile: a door opened for a moment was two seconds of blows at whatever stood outside.
- The same when a snare landed or wore off: a walk that comes in at a door at one pace may miss it
  at another.
- The time it stood rooted or stunned counted toward the second of running free that lets go of it.

**The proof.** The way-round soak plays fights on sixteen small grounds, each with a map of its own:
fences to hop, a deck up a stair with room to walk under, houses with one door or two, a pond to
swim, a ledge to drop off. One or two players go from place to place by the ways a creature's own
walk does not follow, shut doors behind them, draw the creatures off each other, root, stun and
snare them; one to nine creatures come after them. The soak judges every tick by itself: a second of
blows a hold, each blow past that looked at again by sending a fresh creature from the same spot
with the doors as they stood. 400 fights in every `cargo test` (five seconds).

**What it costs the server**, a release build on the development machine, creatures after a player
who walks from room to room in Coldrun (`what_routes_cost_a_tick`):

| Creatures | Without the map, a tick on average / at the worst | With it |
|---|---|---|
| 10 | 6.73 ms / 26.4 ms | 0.14 ms / 6.8 ms |
| 40 | 1.91 ms / 45.5 ms | 0.50 ms / 24.6 ms |

A creature that is held walks its own way in its head again and again, and that is dear; one on a
route has no need to. (Read the table across and not down: the player walks another way through the
town in each row.)

**The long runs, all on the final code, all clean:** 19,104 way-round fights (109 million
ticks; no creature open for longer than the rule allows), 10,000 keep-away fights, 20,000
chases, 5,000 rings, 20,000 grounds of the way test, 300 creatures of the farm search and 4,000
places of the zone chases; and forty minutes of fuzzing on each of two targets (74,849 way-round runs and 166,126 keep-away runs, no crash). Sixty-four rules of the slice were broken one at a time in a
copy, and a test caught each. (The first time through, 17 of 61 were caught by nothing. For most the
code was right and the test was missing. Writing the tests turned up three small faults in the search,
none of use to a player: the route it read back was not always the one it had priced, so routes ran up
to 9.5% long; a way that keeps within the leash was missed where the straightest step led out of it;
and a door whose doorway the map cuts in two was counted twice.)

## 5. What could go wrong (the exploit ledger)

| # | The worry | Why not |
|---|---|---|
| 1 | A wrong map puts a creature where it could not walk. | The map is never obeyed, only aimed at: every step is the feet's own. A wrong map leaves a creature held, never somewhere new. |
| 2 | A route makes a creature hittable while it cannot hit (a fence hopped to and fro, a balcony, a long way round). | On a route it is held: one second of blows, then none until it swings (4.2). Hopping the fence again does not give the second back; only its own swing does. |
| 3 | A long route is a long walk to shoot at. | Same as 2: after its second it takes nothing. And routes are short (4.3). |
| 4 | Somebody makes a camp ask for routes every tick and the server chokes. | A budget a tick, in searches and in blocks looked at; a creature asks at most twice a second; one that waits is held. A search of the whole town is under half a millisecond. |
| 5 | A stale map after a scenery change. | The file carries the hashes of what it was made from and is not loaded with any other. The boot line says so. |
| 6 | Doors: a creature that opens none walks a route through one. | Door ways out are closed to it unless the door stands open at that moment, and it is held if it shuts before it gets there. |
| 7 | A creature is led off a ledge, into water or down a bank it cannot climb back. | No way out leads down a cliff or off a solid more than a step high (3.1); water and faces are never flooded, since the feet refuse them. |
| 8 | A player stands where the map has no place (a perch, the water, a gap the lattice missed). | No route: today's rule, unchanged. |
| 9 | Nothing a client sends reaches any of it. | The map is the server's file; a route is asked for by the server's own chase. |
| 10 | Leading a creature round and round to rest between its visits (a low fence hopped to and fro). | After eight seconds of walking routes it is whole again (4.5). |
| 11 | A creature on a deck over its target, its target pacing underneath. | Held from the first step up there; it asks, and comes down (4.5). |

The proof of rule C5 on routes is the larger part of the work: the two creature soaks (`mob_chase`,
`mob_keep_away`) and the way test are run again with a map made for each of their grounds, and the
keep-away players get what a route invites: fences hopped to and fro, balconies, doors shut behind
them.

## 6. Creatures that help each other (answer 3)

**The rule as I understand it.** Whether a creature helps is set creature by creature. One that
helps joins the fight of another of its own kind when that fight is within its range. Undead and
animals do not; humanoids and intelligent creatures do. Wolf packs already help their own pack and
keep doing so.

**How it works (slice S, built 2026-12-28, merged 2026-12-30; server only).** A creature has an
`assist` range in its table line, or none (`zone_camps.toml`, `zone_roam.toml`). An idle creature
with one takes up a fight when another creature of its faction within that range is after somebody,
it can see that creature or its target (a wall between stops it; an open door does not), and the
target is one a creature may notice and stands inside nine tenths of its own leash. It takes that
target and chases. One that has come to help is itself a fight others take up, so a camp close
together comes one after another; a camp spread out does not. A GM's Test Panel spawn carries its
camp's range. The rule is `entity/assist.rs`, rule C8 in `docs/reference/invariants.md`, and the
play sheet is `docs/playtest_notes/creatures_help_checklist.md`. **The table below is approved as
proposed (user, 2026-12-28: "yes to all three") and is what the data now says.**

**Three things differ from the sentence this section used to have** ("it goes on that target's
hate list and chases, as a packmate does today"), each because a review of the first build found
what that sentence would have cost (eight read-only agents, 2026-12-28; every finding checked in
the source before anything was changed). A second read of the mended rule, by eight more, found
no way to use it and eleven places where a test or a record claimed more than was held; those
are mended too (the session note has both lists):

- **A helper writes no hate.** Helping is noticing: the helper is in exactly the state of a
  creature whose own sight found that target. A pack's token of hate would have kept a passer-by
  on a helper's list after somebody else drew it off: counted as hunted (so refused every vehicle)
  for as long as that other player kept the creature busy, and paying in standing when it died,
  for a fight they had no part in. An idle character standing by could also have collected
  standing with the gnolls' enemies that way.
- **A fight that is stuck is no fight to take up.** A creature held below a rock or a roof evades
  after a second (rule C5). Its neighbours do not run to join it there. Without this a camp under
  somebody on a perch went round for good: one came, was held, gave up, went home, healed, and
  came again because its neighbour was still "fighting".
- **A table that would misbehave stops the boot.** A range that is none, a range on a creature of
  no faction, and any key the reader does not know (a misspelt `assist` would otherwise be a
  creature that quietly helps nobody).

**Limits, for the user to judge after play:**

- **A pull from range still takes one from a camp.** A creature sets out only for somebody within
  about 31 m of where it stands (nine tenths of the 35 m leash every creature here has). Struck
  from full spell reach (30 m), the one struck comes, and with it only those of its kind that
  stand about as near to the caster; those behind it stay. That follows from the leash, which
  answer 4 kept as it is.
- **Under somebody on a perch a camp stirs and settles.** All that see it come. Each can be hurt
  while it runs in and for one second once it is held at the foot, as a single creature always
  could; after that it takes nothing, and after eight seconds it goes home and is whole again. A
  creature whose own sight keeps finding the player up there sets off again when it has been
  home, as it always did, and each time it sets off its neighbours take that up for the moment
  before it is held. Nothing that reached the foot alive is killed there; it is restless to look
  at.
- **A creature on its way round something is no fight to its kind meanwhile.** One that walks
  along a wall or to a door toward somebody it will get to is held on that way in rule C5's
  sense (it evades after a second), and a creature that evades is not helped. A gnoll it runs
  past stands where it is; once it has come clear and struck, those within 15 m of it there
  come. This will matter more when creatures walk routes (slice 2: a creature on a route is held
  the whole way), and is to be weighed again then.
- **In the camps it can seldom be told from a creature's own sight.** A Raider sees 14 m and
  helps from 15 m; a Brute sees 16 m. So the play sheet shows the rule with GM spawns dropped from
  the air (a spawned creature sees 7 to 10 m), and the camp rows are for the feel.
- **Fought among them, a camp is harder.** At Hide Rack a level 3 who walks in gets two or three
  gnolls. That is the point of the rule, and 15 m is one number per creature.
- **Wolf packs keep their own reach (30 m, their own pack), and since 2026-12-30 they join as any
  helper does, with no hate** (the user: "fix the wolves"). Their join left a token of hate from
  2026-11-16 until then, with the first fault above in a small way: somebody a pack came for stayed
  on a packmate's list while another player kept that wolf busy, and was refused every vehicle. (What
  the wolf's death then cost them was standing with Wildlife, which nothing in the game reads.)

**What each range would do.** The distances are between spawn points; a creature stands up to 3 m
from its point.

| Creature | Level | Where | Spawn points apart | Helps? | Proposed range | What that means |
|---|---|---|---|---|---|---|
| Gnoll Raider | 3 | Hide Rack (4) | 19, 22, 25, 25, 25, 38 m | **Yes** | **15 m** | Pulled to the camp's edge, one comes. Fought among them, the neighbours join as the fight drifts within 15 m. At 20 m the two nearest pairs would nearly always come together; at 25 m most of the camp. |
| Bandit Scout | 5 | Tithe Bend (3) | 34, 46, 46 m | **Yes** | **15 m** | One at a time unless the fight is taken to another's post. At 35 m the nearest pair comes together. |
| Gnoll Brute | 10 | Dog Parliament (3) | 42, 49, 87 m | **Yes** | **15 m** | One at a time, as today, unless fought beside another. |
| Greth Bonecrusher (named Gnoll Brute) | 10 | Greth's tent | 130 m and more from the Brutes | **Yes** | **15 m** | Alone in practice. A Brute dragged to the tent would bring Greth. |
| Decrepit, Rotting Skeleton; Skeleton Champion | 1, 3, 9 | Penny Graves, Drift Chapel, Roll of Honour | 30 m and more | No (undead) | | |
| Plagued Zombie, Barrow Zombie, the Undying | 6, 12 | Bile Sump, First Interment | 23 m and more | No (undead) | | |
| Bone Colossus, Ancient Wraith | 14, 16 | The White Keel, House of Names | 36, 89 m | No (undead) | | |
| Wandering Shade, Barrow Shade (night) | 7, 10 | roaming | | No (undead) | | |
| Grey Wolf, Dire Wolf, Rotfang | 1, 5 | Fern Fold, Red Jaw | 13 to 35 m | No (animal) | | The camp wolves are not packs today. Say so if a den should fight as one. |
| Prairie, Timber, Pinewood and Hill Wolf | 3 to 11 | roaming, in packs of 2 or 3 | | Their own pack, as today | | Unchanged. |
| Plague Rat, Field Rat | 2, 1 | The Riddle, roaming | 7 to 20 m | No (animal) | | |
| Wild Boar, Cave Bat, Sable, Bat | 4 | Bramble Spit, Whistle Fissure, roaming | 23 m and more | No (animal) | | |
| Giant Spider, Ancient Crawler | 7 | The Spindle | 32 m and more | No (animal) | | |
| Bears, adders, vipers, grass snakes | 2 to 12 | roaming | | No (animal) | | |

Why 15 m to begin with: it is about a creature's own aggro range (14 to 16 m for these three), so
"they help when the fight is where they would have noticed you anyway" is easy to read in play, and
at level 3 a new player who pulls with care still gets one gnoll. It is one number per creature and
costs nothing to change.

Not built, and not asked for: a creature that runs for help when it is nearly dead.

## 7. The order of the work

| Slice | What | Ships as | About |
|---|---|---|---|
| 0 | Making room | Server only | done; live since 2026-12-31 (server `17cc839`) |
| 1 | The map: the tool, the file, the loader, the boot line; proofs that every way out is a step the feet take, that cutting into blocks loses no reachable place, that a stale file is refused. No creature uses it yet. | Server only | done (section 3.1); live since 2026-12-31 |
| 2 | Chasing by route: asking, following, the door code reused, rule C5 proved again (a soak of its own with maps, fences, stairs, decks and doors), fuzzing | Server only | done (section 4.5); live since 2026-12-31 (server `17cc839`) |
| 3 | Walking home and pets by route | Server only | a few days |
| S | Creatures that help each other (the table approved 2026-12-28) | Server only | done (section 6); live since 2026-12-31 |

None of it changes the wire or needs a zip. Each slice waits for your word before it is merged or
deployed.

## 8. Still to be measured in the build

- ~~The whole zone: time to flood, the number of blocks, the size of the file.~~ Measured
  2026-12-29 (section 3.1): about 100 s to make and two minutes to walk, 476,143 blocks, 7.8 MB.
- ~~Why some routes stop early at a 0.09 m step when walked as a chase walks.~~ Answered in slice 2
  by not walking them so: a route is walked by the lattice's own whole steps, the ones it was made
  of, and every route found between Coldrun's rooms is walked to its end (4.5).
- ~~The three unreached spots in Coldrun, one by one; the one door with no block in its doorway; the
  7,045 blocks no walk comes to from the arrival point.~~ Looked at in 3.1's
  list of limits: the floors behind the tables of two kitchens, and the Watch house's barracks,
  whose outside stair stands 8 cm off its wall (the town's model, for the next change to the town).
- Whether any ground in the zone is come to only by a slanting walk across a cliff (section 3.1's
  second limit): no walk over the map can say, and nothing has searched for it.
- ~~What a tick's budget of searches should be, from a camp of ten chasing through the town.~~ Four
  searches and 8,000 ways out a tick; with forty creatures the answers took 0.98 ms at the worst
  (4.5).
- ~~What the search costs over the whole zone's map (the trial searched the town's 13,143 blocks; a
  chase's search is bounded by the leash, 4.3).~~ Between Coldrun's rooms, 0.37 ms on average and
  1.5 ms at the worst.
