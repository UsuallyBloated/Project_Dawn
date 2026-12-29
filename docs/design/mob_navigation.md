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

**Where it stands (2026-12-28, evening).** Making room is merged into the server's deploy branch and
pushed (server `c7bed94`), on the user's word: "yes to all three, go ahead and merge and push". It
is live once the R720 is redeployed (server only: no zip). Everything else here is on the side
branch `feat/mob-navigation` in both repos (worktrees `F:\Projects\server-nav` and
`F:\Projects\Project_Dawn-nav`): the route trial (server `55fdaa2`, test code) and whatever is
built next. Each further slice waits for the user's word before it is merged or deployed.
**Creatures that help each other (slice S) is built there** (section 6), not merged.

## 0. What the user decided (2026-12-28)

Four calls were put at the top of this note. The answer to all of them, the same day: **"yes to all
three, go ahead and merge and push"**.

| # | The call | Decided |
|---|---|---|
| 1 | **Making room** (answer 2), built and tested (section 1). Server only: no zip, no wire change, no migration. | **Merged and pushed** (server `c7bed94` on the deploy branch). The redeploy is the user's. |
| 2 | **A creature on a route can be hit for one second and then not again until it has arrived and swung** (section 4.2). This is the rule creatures on their way to a door have had since 12-23. | **Yes.** |
| 3 | **A route never takes a creature further from its target than its leash** (35 m at the least; section 4.3). So a creature comes round a house, through a door and up the stairs, and does not run 300 m to a bridge to get at somebody across the river. | **Yes.** |
| 4 | **Which creatures help each other, and from how far** (section 6 has the table of every creature). | **Yes, as proposed:** Gnoll Raiders, Gnoll Brutes (and Greth) and Bandit Scouts, each from 15 m, when they see the fight; undead and animals do not; wolf packs as today. |

Nothing here waits on a decision now but the word to merge slice S. What is left is building: the
map (section 3, slice 1), then chasing by route (slice 2).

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
change to the ground or the scenery (`export_obstacles.gd`, then the route tool). It floods the zone
in tiles of 64 m, on every core, and writes one file. The file carries the hashes of the ground and
the obstacle file it was made from. The server loads it at boot and puts it on the boot line
(`routes=<blocks>, hash ...`, or `routes=none`): with no file, or one made from other ground, the
server runs without it and creatures do what they do today. A stale map can never be used, and a
missing one cannot keep the server from starting.

**Doors.** The map is made with every door open. A way out that crosses a door is open to a creature
that opens doors (humanoids and the undead), and to any creature while that door stands open. Coming
to a shut door on its route, a creature lines up and asks for it exactly as it does today: the door
code of the open doors build is used as it is.

**What else moves.** Nothing a creature on the ground collides with: doors are the only solids that
change. A vehicle is no obstacle to a body on the ground.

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

## 5. What could go wrong (the exploit ledger)

| # | The worry | Why not |
|---|---|---|
| 1 | A wrong map puts a creature where it could not walk. | The map is never obeyed, only aimed at: every step is the feet's own. A wrong map leaves a creature held, never somewhere new. |
| 2 | A route makes a creature hittable while it cannot hit (a fence hopped to and fro, a balcony, a long way round). | On a route it is held: one second of blows, then none until it swings (4.2). Hopping the fence again does not give the second back; only its own swing does. |
| 3 | A long route is a long walk to shoot at. | Same as 2: after its second it takes nothing. And routes are short (4.3). |
| 4 | Somebody makes a camp ask for routes every tick and the server chokes. | A budget a tick, in searches and in blocks looked at; a creature asks at most twice a second; one that waits is held. A search of the whole town is under half a millisecond. |
| 5 | A stale map after a scenery change. | The file carries the hashes of what it was made from and is not loaded with any other. The boot line says so. |
| 6 | Doors: a creature that opens none walks a route through one. | Door ways out are closed to it unless the door stands open at that moment, and it is held if it shuts before it gets there. |
| 7 | A creature is led off a ledge, into water or down a bank it cannot climb back. | One-way ways out are marked and are taken only toward a target the creature can then reach; water and faces are never flooded, since the feet refuse them. |
| 8 | A player stands where the map has no place (a perch, the water, a gap the lattice missed). | No route: today's rule, unchanged. |
| 9 | Nothing a client sends reaches any of it. | The map is the server's file; a route is asked for by the server's own chase. |

The proof of rule C5 on routes is the larger part of the work: the two creature soaks (`mob_chase`,
`mob_keep_away`) and the way test are run again with a map made for each of their grounds, and the
keep-away players get what a route invites: fences hopped to and fro, balconies, doors shut behind
them.

## 6. Creatures that help each other (answer 3)

**The rule as I understand it.** Whether a creature helps is set creature by creature. One that
helps joins the fight of another of its own kind when that fight is within its range. Undead and
animals do not; humanoids and intelligent creatures do. Wolf packs already help their own pack and
keep doing so.

**How it works (built 2026-12-28 on the side branch, slice S; server only).** A creature has an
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
- **Wolf packs are untouched, and their join still leaves the token of hate** the wildlife design
  gave it (2026-11-16). It has the first fault above in a small way (somebody a pack came for
  stays on a packmate's list while another player keeps that wolf busy). One line mends it. Not
  changed here: it is live behaviour the user approved, so it is theirs to say.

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
| 0 | Making room | Server only | done; merged and pushed 2026-12-28 (server `c7bed94`), pending the redeploy |
| 1 | The map: the tool, the file, the loader, the boot line; proofs that every way out is a step the feet take, that cutting into blocks loses no reachable place, that a stale file is refused. No creature uses it yet. | Server only | a week |
| 2 | Chasing by route: asking, following, the door code reused, rule C5 proved again (the soaks with maps, the keep-away players with fences and balconies), fuzzing | Server only | two weeks |
| 3 | Walking home and pets by route | Server only | a few days |
| S | Creatures that help each other (the table approved 2026-12-28) | Server only | built 2026-12-28 on the side branch (section 6); waits for the user's word to merge |

None of it changes the wire or needs a zip. Each slice waits for your word before it is merged or
deployed.

## 8. Still to be measured in the build

- The whole zone: time to flood, the number of blocks, the size of the file (section 2 has only the
  estimate).
- Why some routes stop early at a 0.09 m step when walked as a chase walks.
- The three unreached spots in Coldrun, one by one.
- What a tick's budget of searches should be, from a camp of ten chasing through the town.
