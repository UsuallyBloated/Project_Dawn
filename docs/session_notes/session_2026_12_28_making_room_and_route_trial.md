# Session 2026-12-28: creatures make room; the route map tried and designed

The user's answers to the four calls of `docs/design/mob_navigation_research.md`:

> Excellent work.
> 1. Build the route map
> 2. go ahead
> 3. Some mobs are social and help eachother, and others dont. this will be a case-by-case basis.
>    Undead and animals arent typically social, but humanoids and intelligent creatures assist
>    eachother. This all happens within a particular range also. Let me know you understand this
> 4. Understood. i like your idea.

Everything here was built on the side branch `feat/mob-navigation` in both repos (worktrees
`F:\Projects\server-nav` and `F:\Projects\Project_Dawn-nav`). **Making room was merged into the
server's deploy branch and pushed the same evening, on the user's word (section 5).** The route
trial and the design are still on the side branch. Nothing is deployed or exported, and nothing is
ticked.

## 1. Creatures make room (answer 2): built

Creatures that strike at one target stand round it instead of inside one another. One that stands
on the place of a creature that was at that target before it walks a few paces round to a free
place and fights on from there. Server only: no wire change, no migration, no zip.

**Where.** `world/entity/spread.rs` (the rule; `make_room_all` is called once a tick from
`tick/enemy_ai.rs` after every creature's own turn). `world/entity.rs` gained the field, one line in
`transition()` and a test helper (`feet_step`: one clean step by a creature's own feet).

**The rules** (rule C7 in `docs/reference/invariants.md`, which names the tests):

- Only a creature that is striking moves: in its attack, alive, its target within the reach it
  strikes from, not rooted, stunned or mezzed, not lined up on a doorway. `tick_attack` is
  untouched, so its swings come when they would have.
- Every step is taken whole by the walking rule and taken back: nothing solid touched, footing level
  within 0.3 m, its head with room where it rises, dry, on the plate, into no doorway, no further
  from its target than its reach.
- A place is one it sees its target from, walks straight at them from, and goes on striking from
  while they jump, asked of where the walk to it ends (up a stair, on the tread it would stand on;
  under a deck, on the ground under it); and every step of the walk there is held to the jump as
  well (one that strikes on through a jump where it stands takes no step to where it would not).
- The walk is taken in its head first; it sets off only for a place it gets to.
- Who was striking at that target first keeps its place (the lower id between two that began in one
  tick).
- A ring is laid round where its target stands: the floor under somebody in the air of a jump.
- Nothing of rule C5's state (the stuck clock, what it used of its second, its way along a wall,
  its doors) is read or written.
- The cost of a tick is bounded: 640 steps of the walking rule over all looks, 320 in one, six
  looks, and no look by a creature with more than 32 before it.

**What it does not do.** About ten fit round one target; the rest stand as they came. Those that
fight from a doorway stand as they came. Round somebody more than about 0.6 m above them creatures
make no room (a jump would take that target out of the reach they strike from). A creature at the
very edge of its reach, on its place or not, still steps in after somebody who moves a pace further
off and then jumps: that is `tick_attack`'s own rule, as old as the attack. A place is faced as the
doors stand, so through an open door that the creature's own chase holds to be wall it may face its
target from beside the doorway (it struck at them through that doorway from where it stood). A look
weighs the nearest places first and asks only so much: where the walks to the nearer ones are long
and come to nothing (round a post; to a place with a platform over it that the creature cannot get
onto), a slow creature can have nothing left for the place that would do, and stands where it is.

**How it was checked.**

On the final code (server `c7bed94`, making room; `55fdaa2` adds the trial), with the machine in
use and every run at low priority:

- **Unit tests:** 60 in `spread.rs` (and one measurement, run by name).
- **The soak, daily:** 400 rings drawn in every `cargo test`, 276 of them played (the rest draw a
  ground that cannot be built, or one with nowhere for a creature to start), 595,671 ticks, every
  rule held and every floor met (a soak that never went where a rule bites fails too).
- **The soak, long:** `PD_SOAK_RINGS=20000`, release: 14,429 rings played, 31.4 million ticks,
  716,303 steps to make room, 29,623 walks; a jump of the target's decided 229,090 places, 35,253
  strides of walks in the head and 1,808 steps of a creature's feet; the players stepped back from
  a creature on its walk 2,424 times. No rule broken.
- **Planted faults:** 102 rules of the making of room broken one at a time in a copy of the
  tree, each run against the unit tests and the daily soak (one against the test with real
  clients): 102 caught, none missed.
- **With real clients:** `a_pack_on_one_target_stands_round_it` passes.
- **The whole server suite:** 1,168 tests, none failed (864 in the library, 258 with real clients,
  and the small suites).
- **Lints:** clippy clean with and without the fuzzing feature, rustfmt clean. Making room alone
  (without the trial) builds and is clippy clean too.
- **Fuzzing:** the `mob_ring` target was built in WSL for the first time (it had only been
  written). Half an hour on the build before the last touches (53,440 runs) and twenty minutes on
  the final code (32,431 runs), six jobs at the lowest priority: no crash, no timeout, no
  out-of-memory.

**The reviews.** Six passes by read-only agents (`Explore` on Opus: eight each in the first four,
six in the fifth, four in the sixth; findings read in the source before any change). The first two reshaped the first build (it had walked creatures down
banks they could not climb and to places behind a wall's end; a hop ended every walk; a creature
with a doorway behind it never made room). The third (19 findings) and the soak after it:

| Found | What was done |
|---|---|
| A creature sent out to the widest ring was taken out of its attack by a jump on the spot when its target stood 0.1 m or more above it, ran in, and walked out again: a creature moved at will, its swings late. | The widest ring is no wider than the ring from which the top of a jump is within the reach it strikes from (`Entity::rings`), and every place is checked for it from where the walk ends (`strikes_through_a_jump`). Tests `a_hop_takes_none_that_made_its_room_out_of_its_attack`, `a_place_downhill_that_a_jump_would_take_it_out_of_is_not_taken`; the soak holds every creature that has made its room to striking on while its target stands there. |
| A lined-up doorway holds a creature after its target has come out to its side of the door. | Kept (a pace aside its chase would run at the frame); the comments and the limits now say so. |
| Weighing the places of a heap against one another grows with the square of the heap, and nothing bounded it. | `BEFORE_MOST` (32): past that many before it a creature does not look. Test `past_the_first_few_dozen_none_looks`. |
| The soak could fail on correct behaviour (a step INTO reach), and could not see: a walk ended in a creature's own turn for no reason, a hop that broke an attack, which ring a place was on, three ways a walk ends counted as one. | Each is a rule or a counter with a floor of its own now. |
| **The soak, on its next long run:** one step out from under the edge of a low slab, on ground rising a finger's width, was a step the creature's feet would not take back. The walking rule here asked whether the body had room and not, as the feet do, whether its head met an underside as it rose. | `one_way` asks `Terrain::head_meets_underside`, the feet's own call. Test `a_step_that_rises_under_something_too_low_is_none`. |

The fourth pass was a review of those fixes (four readers, each checked by a sceptic; eleven
findings, nine confirmed, two plausible):

| Found | What was done |
|---|---|
| **On a hillside a hop could still end a walk.** Only the place a walk ended on was held to the jump. The way round to a good place could lead below the target, where every step was within reach of them on their feet and a hop took them out of the reach the creature strikes from: the walk ended, the creature ran a pace in and became the newest at its target. | Every step of a walk is held to the jump (`sidestep`): one that strikes on through a jump where it stands takes no step to where it would not; one that does not takes none that leaves the top of the jump further from it. Tests `a_step_keeps_them_within_a_jump_or_at_least_no_further`, `a_walk_that_would_lead_below_them_is_not_set_off_on`. |
| A walk that went on after its target had moved a little (up to 0.5 m) ended on a place chosen for where they stood, from which a hop could take the creature out of its attack. | The same rule, asked of where they stand now: the walk stops where it is still within a jump, and the creature looks again. Test `a_walk_goes_no_further_than_a_jump_allows_from_where_they_stand_now`. |
| A look paid for a whole walk in its head to a place it then refused for its height below the target; on a hillside that could use up all a look may ask before the tighter ring, which had room, was weighed. | The jump is asked of the place before the walk to it (at the footing a body finds there). The daily soak's looks ask a quarter of what they did. Test `a_place_a_jump_would_take_it_out_of_costs_the_look_nothing`. |
| The soak's checks on arrival could fail on correct behaviour: a slow creature stopped up to a centimetre short of its place, where nothing had been asked. | The creature itself ends on its place now (`ARRIVED_M` 1 mm, slack for rounding only). Test `a_slow_creature_ends_on_its_place_and_not_a_step_short`. |
| The soak's floor for fights at a door was met by pairs in which the lined-up creature would never have moved; nothing held the cap on later comers a look weighs; two comments said what the code no longer does. | The pairs where the rule is what holds the creature are counted apart (`door_gates`); test `a_look_weighs_only_the_first_few_dozen_that_came_after_it`; the comments are right. |
| The widest ring leaves 7 cm to spare: a pace away and then a hop draw in a creature there (plausible, not shown to repeat). | Left, and said in the limits: it is the attack's own rule, the same for a creature whose chase ended at the edge of its reach, and the ring is laid for where its target stands. |
| A place can be faced through an open door that the creature's own chase holds to be wall (plausible; no gain for a player found, and no way to reach it constructed). | Left, and said in the limits and in `faces`. |

And the soak has two new rules for it: every step is held to the jump, by the soak's own
arithmetic; and with nothing changed, no creature that struck on through a jump where it set off
has its attack broken off on its walk.

The fifth pass was a review of the fourth's fixes (three readers, each checked by a sceptic; four
findings, all confirmed, none a gain for a player):

| Found | What was done |
|---|---|
| **A place up a stair was never taken.** The fourth pass asked the jump of a place before the walk, at the one footing a body finds there from the height the creature stands at. A place more than a step (0.5 m) above its feet, three treads up a broad stair, was read at the ground under the stair, from where a jump is out of reach, and passed over: on a stair a creature stood in another for as long as their target stood there. | The place is asked of every footing a body could have over it, the ground and each top (`stands_somewhere`), so the check never passes over a place the walk would end well on; and the check of where the walk ends is back as the one that decides. Tests `a_place_is_asked_of_every_footing_over_it`, `a_place_up_a_stair_is_asked_where_it_would_stand_on_it`, `a_place_under_a_deck_is_asked_where_the_walk_to_it_ends`. |
| The comment on that check named one way the footing at the end of a walk could differ from the one asked, and there was a second (a walk that goes down and ends under a top). | Rewritten with the fix; the deck test is that second way, and the end check is what holds it. |
| The soak's floors for the jump rule (steps near the furthest a jump allows) were met by level rings on which the rule never refuses anything: they showed that the rule was near, not that it bit. | The server counts what the jump rule alone decided (`spread::Held`: places passed over, strides of walks in the head and steps of a creature's feet not taken, walks that ended where it would not do), and the soak has floors on those. Counted so, a creature's own step had not once been refused for it in the daily rings. The soak's players now also shuffle a hand's breadth while creatures are on their way, and in one ring in five step back from a creature on its walk to just past what a jump allows, and hop: the move somebody would make to pull a creature about. |
| The doc of `a_walk_cut_short_is_looked_at_again_soon` named a rule that no longer ends its walk. | Fixed, and the test asserts which rule does. |

The sixth pass was a review of the fifth's fixes (two readers, each checked by a sceptic; four
distinct findings, all confirmed, none a gain for a player), and the planted faults run again:

| Found | What was done |
|---|---|
| A top over a place that a creature cannot get onto (a platform more than a step up) is asked like any footing there, so the look pays for the walk that shows it cannot. With two such places before the good one, a slow creature's look runs out and it stands in the other. | Left, and said in the limits: it is the look's bound doing what it already does round a post, in a rarer spot. A look that went on where the last one stopped would mend both. Not built. |
| The new counters counted a place out of plain reach as "decided by a jump", so the floor on them did not show the jump rule biting. | Each counts only where the same question, asked as if the target did not jump, has the other answer. Test `a_place_out_of_reach_of_them_on_their_feet_is_no_count_of_their_jump`. |
| The soak's step back went straight away from the walking creature. On level ground every further step round where its target had stood then brought it nearer, and was taken: the rule was not reached. | The step back also goes a little against the way the creature is walking. In the daily rings 36 steps of a creature's feet are now refused for the jump alone (it was 11, most of them from other moves). |
| Two comments off by a hair: eight tops over one spot already counted as "more than it asks", and the place check asks at the place while a walk ends within a millimetre of it. | The bound is exact and has a test; the millimetre is said. |
| **The planted faults:** since the head-room clause was added to the walking rule, nothing held its last clause (the body has room where it comes to stand). | Test `a_step_down_to_where_the_body_has_no_room_is_none`. |

Things the soak counts and does not ask for in the daily run: a creature in reach with a doorway
ahead that it has not lined up on (it did not come up in thirty thousand rings), a lined-up
creature that is the later of a crowded pair (asked of a run of 20,000 rings), and a walk in the
head that ended where a jump would take the creature out of its attack (it takes a place under a
top the walk passes under). The unit tests `only_a_doorway_it_has_lined_up_on_holds_it`,
`out_of_a_doorway_it_may_walk` and `a_place_under_a_deck_is_asked_where_the_walk_to_it_ends` hold
them by hand.

## 2. The route-map trial (answer 1)

`world/entity/route_trial.rs` (test code, `#[ignore]`, run by name in release; a commit of its own
so that making room can merge without it). It floods Coldrun by a creature's own step on a lattice,
cuts the flood into blocks and searches them. The numbers and what they mean are in
`docs/design/mob_navigation.md`, section 2. In short: 616 of 619 named spots reached at 0.2 m; 13,143
blocks; a search across the town under half a millisecond; routes of about twenty points once
straightened, of which a creature's own feet walk 598 to 615 of 616 to the end. The Recast port
(`rerecast`) was not run: its README lists tile generation as not done and leaves path queries to
other crates.

Not settled by the trial: three unreached spots, routes that stop early at a 0.09 m step, the cost
of the whole zone (estimated, not measured).

## 3. The design note

`docs/design/mob_navigation.md`: the map (a lattice flooded by the creature's own step, kept as
blocks and their ways out, made by a tool beside the obstacle export, refused when stale), how a
creature uses it (it asks when its feet are held; every step is still its own), what a route does to
rule C5 (a creature on a route is held: one second of blows, then none until it swings; it does not
give up while it gets nearer along the route), how far a route goes (never further from its target
than its leash), the exploit ledger, the slices, and **the table of which creatures help each other
(answer 3)**, for the user to correct. Four calls are at its top.

## 4. Records

- `docs/reference/invariants.md`: rule C7.
- `docs/playtest_notes/making_room_checklist.md` (35 rows; server only).
- `docs/reference/commands.md`: the ring soak's row.
- `fuzz/README.md` (server): the `mob_ring` target.
- CLAUDE.md, "Creatures that find their way": the answers and where things stand.
- The planner and the Trello board are not regenerated on a side branch; they move at the merge
  (section 5).

## 5. Merged and pushed; the three calls answered (the same evening)

The user, on the report of making room and the design note's calls:

> yes to all three, go ahead and merge and push
>
> Excellent work.

**The merge.** The server's deploy branch (`fix/xp-leveling-overflow`) fast-forwarded from
`d6296e2` to `c7bed94` (making room alone; the route trial, `55fdaa2`, stays on the side branch)
and was pushed by name. Before the push, on the deploy checkout: `cargo fmt --check` clean, clippy
clean with all targets and again with the fuzzing feature, and the whole server suite: 1,168
passed, none failed, 5 ignored (864 unit tests and soaks, 258 with real clients, 29 protocol, 5
auth, 5 persistence, 3 ledger, 3 migration, one bin test). The client's
`tools/check_invariants.gd` against that checkout: 47 rules, 554 names, every rule held. The
release binary built from the deploy checkout was booted on a copy of the dev database, on ports of
its own with a throwaway key: `build="c7bed94" min_client=0.12.0 dev_cmds=false roamers=on
terrain=400x400 cells of 10 m, floor -60, hash a45ef5341205 obstacles=57941 prisms (46512 walk,
48330 sight, 275 doors), hash db4793308c8d`, then the water line, `wandering wildlife roamers=on
slots=89 animals=113`, `flight map flyable_share=75.7%`, `vehicle table kinds=5`, `loaded persisted
corpses`, `ledger check mismatches=0`; still running ten seconds later, nothing on stderr.

**What the user does.** The redeploy, when they choose: server only, no zip to send (`4aa36ce`
keeps working), no migration, no SQL. The boot line must read `build="c7bed94"` with everything
else as on `d6296e2`.

**The must-play sheet** (the rule of 12-28: what lands says which of the 62 rows it touches). One
expectation changes: the boot line's `build=` in part 1. No other row is touched: a creature alone
on its target never moves, and no row asks for two creatures striking one player at once (at the
door in part 4 the gnoll is inside and the wolf is held outside). Part 4 is where a fault of it
would show. The sheet says so under "Landed since the cut". `making_room_checklist.md` (35 rows)
waits until after the door with every other sheet.

**The three calls, decided ("yes to all three").** (1) A creature on a route is held: one second
of blows, then none until it has arrived and swung; and it does not give up while it gets nearer
along its route. (2) A route never takes a creature further from its target than its leash (35 m
at the least). (3) Who helps whom, as proposed: Gnoll Raiders, Gnoll Brutes, Greth Bonecrusher and
Bandit Scouts help their own faction from 15 m when they see the fight; undead and animals do not;
wolf packs as today. `docs/design/mob_navigation.md` section 0 records them.

**Records at the merge.** The To-Do entry, the design note, the two sheets, the planner
(`docs/schedule_detail.toml`: rows b17, o11 and b18; regenerated; the page and the visualizer
republished). The Trello sync failed again with HTTP 401 ("invalid key"): its token has expired
and needs the user.

**Next, on `feat/mob-navigation`.** Creatures that help each other (the design's slice S), then
the map (slice 1). Each slice is reported and waits for the user's word before it is merged or
deployed.

## 6. Creatures that help their own kind (answer 3): built on the side branch (the same night)

The user's rule, 2026-12-28: "Some mobs are social and help eachother, and others dont. this will
be a case-by-case basis. Undead and animals arent typically social, but humanoids and intelligent
creatures assist eachother. This all happens within a particular range also." The table of who
helps was approved the same day ("yes to all three").

**What is built** (server only, on `feat/mob-navigation`, commit `2aeb9d7`; no wire change, no
migration, no zip; not merged, not deployed). A creature's table line may carry `assist`, a range
in metres; without one it helps nobody. Gnoll Raider, Gnoll Brute (Greth's den too) and Bandit
Scout have `assist = 15.0`; nothing undead and no animal has one. The rule is
`world/entity/assist.rs`: an idle creature with a range takes up the fight of a creature of its own
faction that is within the range, is after somebody and does not evade, when it sees that creature
or its target, and the target is one a creature may notice and stands inside nine tenths of the
helper's own leash. It then has that target, exactly as if its own sight had found it
(`Entity::help_kin`), and chases. A GM's dev spawn carries its camp's range. Rule C8 in
`docs/reference/invariants.md`; the play sheet is `docs/playtest_notes/creatures_help_checklist.md`
(after the door, like every sheet but the short one); the design note's section 6 has the limits.

**Two reviews by read-only agents (Explore, on Opus), each finding checked in the source before
anything was changed.** Sixteen agents in all, about 2.7 million tokens.

*The first* (six lenses and two sceptics; 23 findings, 22 confirmed) read the first build, which
gave a helper the wolf packs' token of hate and counted every creature with a target as a fight.
It changed the rule in two places:

- **A helper writes no hate.** With the token, somebody a camp had merely come for stayed on a
  helper's list after another player drew it off. They were then "hunted" for as long as that
  player kept it busy (`tick/vehicles.rs::is_hunted` asks no distance), so refused every vehicle,
  and they paid in standing when it died (`tick/kills.rs::FactionKill` reads the hate list), for a
  fight they had no part in. An idle character standing by could also have gathered standing with
  the gnolls' enemies. Now helping is noticing: a target and nothing else.
- **A creature that evades is no fight to take up.** A gnoll held below a rock kept recruiting:
  its neighbours came, were held, gave up, went home, healed and came again.

It also bounded the cost harder (a cap on fights measured a tick beside the cap on sights, targets
looked up once a tick) and found the gaps in the first tests.

*The second* (six lenses and two sceptics; 27 findings, 25 confirmed, 2 in part) read the mended
rule and found **no way to use it**. What it found, all mended:

- Records that said more than the code does: rule C8's "wait a tick" for a crowd a GM spawned
  (they can wait as long as the crowd stands); "nobody is found through a fight who would not be
  found without one" (true only of somebody hidden or out of reach; in plain sight is the rule);
  "nothing of rule C5 is read" (the fighter's evade is read); the sheet's and the design's "none
  dies, nothing is hurt past its first second" under a perch (a creature is open on its run in, as
  it always was).
- A case the records left out: a creature on its way round a wall or to a door evades on that way
  (rule C5 holds it), so it is no fight to its kind until it has come clear and struck.
- Sheet rows that could not be staged or passed for the wrong reason: in the camps a Raider sees
  14 m and helps from 15 m and the posts are 19 m and more apart, so the sheet now shows the rule
  with GM spawns dropped from the air; a bow reaches 25 m, not the 30 m some rows asked for.
- Tests that could pass with the rule broken: the approved table's test let the Brutes' own row
  take any range (Greth's row overwrote it); no test held "no hate" where the rule is wired into
  the tick; none had a fight whose target is a pet; "its second at the foot" was asked at two
  moments only; the 35 m leash the records speak of was never read from the zone's data; a named
  dev spawn was tested as a lookup only; the hidden-player test ended on one unreliable Move.
- Two things in the code: a dev spawn read both zone tables twice, before its command budget was
  asked (now once, and only for a command that is let through); and with `PD_NO_ROAMERS=1` a
  faulty roam table was first read by a GM's dev spawn in the middle of play (now at boot either
  way: `Spawner::at_boot`). A table of a name nobody reads in `zone_roam.toml` was ignored (now
  refused, as in the camp file).

**Tests.** Unit: 14 in `assist.rs` (who helps, which fight, what it must see, the door, the leash,
only an idle creature, the nearest fight in any order, the budgets, a held creature tick by tick,
one that came to help being a fight, a helper being in the state of one that noticed for itself),
the table and its faults in `zones.rs` and `roam.rs`, the boot in `spawn_points.rs`, a wanderer's
home in `entity.rs`. With real clients, six in `tests/world/roam.rs`: gnolls help gnolls and a
bandit and a wolf do not; a GM's spawned gnolls help and spawned wolves do not; a GM's spawned
Greth helps; a hidden Rogue is not found through a fight and is the moment it steps; somebody a
camp came for is told of no standing when another player kills the helper; a fight with a pet is
a fight. The three first written waited fixed windows and one planted fault tripped a test it did
not touch, so all six wait on what must happen (20 s at most) and then watch a fixed while for
what must not.

**Checks on the final code.** fmt clean; clippy clean with every target and with the fuzzing
feature; the whole server suite, 1,194 tests, none failed, 6 ignored (884 unit tests and soaks,
264 with real clients, 29 of the protocol, the small suites); every client check against the
side-branch server (35 of 35); rule C8's 26 test names found in it. The suite ran before one
assert in a test was laid out again for rustfmt (no other change); the unit tests ran once more
after it, 884 passed.

**Planted faults.** Rules of the build broken one at a time in a copy of the tree. First round, on
the code before the second review: 53 planted, 51 caught; the two missed were a budget lowered too
little to matter and a table check whose only case also removed a required key, both mended.
Second round, on the final code: 61 planted, 61 caught. One of them (the tick's weighing budget
cut to 50) was caught by two tests while a third looped without end where it should have failed:
I stopped that run, counted the test's two loops, and planted the six faults that touch that test
again, each caught in 11 to 21 s.

**The soaks.** None of its own. The two creature soaks (`mob_chase`, `mob_keep_away`) start every
fight by handing a creature its target, so rule C5 is already soaked for a creature whose fight
was handed to it, and a helper is, field for field, a creature that noticed its target
(`one_that_helps_is_as_one_that_noticed_its_target_itself`). They ran in the whole suite above.

**Flagged for the user, not changed.**

- **Wolf packs still write the token** (the wildlife design's call of 2026-11-16, live). It has the
  first review's fault in a small way: somebody a pack came for stays on a packmate's list, hunted
  and answering in standing, while another player keeps that wolf busy. One line and two test
  lines mend it. The user's to say.
- **A pull from full spell reach takes one from a camp**: a helper sets out only for somebody
  within about 31 m of where it stands. That follows from the leash, which answer 4 kept.
- **Under somebody on a perch a camp stirs and settles**, again and again while they stay in a
  creature's sight. Nothing that reached the foot alive is killed there.
- **A creature going round something is not helped on the way.** To be weighed again with routes
  (slice 2 holds a creature on a route the whole way).

## Not done

- No fuzz hour: the two runs above are half an hour and twenty minutes at the lowest priority.
- The last touches after the sixth review (the exact counters, the soak's step back, two tests)
  were checked by the runs above and not read by a seventh review.
- The client's `tools/check_invariants.gd` was not run on the side branch (that worktree has
  never been imported by Godot); it was run at the merge and passes (section 5). The other client
  checks were not run again: nothing they read changed.
- The route trial was not run again; its numbers are from its last run, and its code has not
  changed since (it builds and its ignored tests are listed in the suite above).
- The Trello board is not synced: its token has expired (HTTP 401 again at the merge).
- Creatures that help each other (section 6) are built on the side branch and not merged: that
  waits for the user's word. No fuzz run and no soak of its own for it (section 6 says why).
- The client's `tools/check_invariants.gd` cannot run on the side branch (that worktree has never
  been imported by Godot). Rule C8's 26 test names were looked up in the side-branch server by a
  few lines of Python instead; the check itself runs at the merge.
- The R720 was not redeployed (the user's), so nothing of this is live yet.
- `feat/public-hosting` has not taken the deploy branch in again (its convention at each ship).
- A case for a stair or a platform cannot be staged in play today (Coldrun's stairs are a metre
  wide between walls, with no room for a place), so the checklist has no row for them; the unit
  tests hold them.
