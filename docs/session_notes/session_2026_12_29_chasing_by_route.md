# Session 2026-12-29 (evening): chasing by route (the route map, slice 2)

The user's words: "Please resume as Opus. If there is work that you need Fable for save it for when
our toikens are refilled.", "Pause. i need to restart the machine." and "ready to resume". No
approval of a merge, a push or a deploy was given in this session.

Everything here is on the side branch `feat/mob-navigation` in both repos (worktrees
`F:\Projects\server-nav` and `F:\Projects\Project_Dawn-nav`), committed there, **not merged, pushed
or deployed** that day (merged and pushed on December 30: section 7). Nothing is ticked. The design note, `docs/design/mob_navigation.md`, section 4.5, is
the full account; this is the day's record. Nothing was found that needs Fable.

## 1. What was built

**A creature that its own walk does not get to whoever it is after asks the route map for a way and
walks it**: round a long fence, in by a door, through the rooms, up the stair. Every step is still
its own feet's; the map only says where to aim. Server only: no wire change, no migration, no zip.
Rule C10 in `docs/reference/invariants.md`; the sheet is
`docs/playtest_notes/creatures_find_their_way_checklist.md` (after the door).

On its way it is held as one below a rock is: what is left of a second of blows, then none, until it
has come and swung. It gives up when it gets no nearer along its route for eight seconds.

**Mine to have decided, the user's to overrule** (each is one number or a few lines):

1. A creature kept walking its routes for eight seconds in all is at full health again, where it
   walks. Without that, hopping a low fence to and fro would rest a player and not the creature,
   which before routes gave up, went home and healed.
2. On its way it takes nothing from bystanders either.
3. A shut door on the way counts as two metres more, for creatures that open doors.

## 2. Four holes in the chase that is live today

The new soak set players on doing what routes invite, and found four faults that are older than
routes. **All four are on the R720 until this branch ships.** Each is mended here with a test that
fails without the mend:

| What a player could do | For how long |
|---|---|
| Get a creature up on a bridge, a pier or an upper floor, go underneath and walk up and down, while a friend strikes it | For good (1,200 ticks of 1,200 in the test) |
| From inside a house, open the door for a moment and shut it, again and again, while a friend strikes the animal outside | Two seconds for each opening |
| The same with a snare landing or wearing off at the right spot | Up to two seconds |
| Hold a creature off, step into the open, root or stun it at once, wait, and step back | One more second for each root |

None makes or loses an item; the first is a way to kill a creature at no risk. It takes two players
and a creature that has walked onto a bridge or a pier, which until now few did.

## 3. How the soak came to be worth trusting

The way-round soak plays fights on sixteen small grounds with maps of their own and judges each tick
by itself. It failed often at first, and nearly every time it was the soak that was wrong: it judged
old blows by where the doors stood now; it sent a fresh creature where the real one was already
halfway round a house; it did not know that a second's free run may end in a drop off a deck, or
begin while the creature still evades. Each was read tick by tick before anything was changed, on
the one side or the other. After each time the judge was made kinder, the faults it is there for
were planted again to see that it still bit.

A slip worth writing down: a first test for the door fault passed with the mend taken out (its
player opened the door by the clock, and the creature never looked at the right moment). It was seen
because every test here is run both ways; the player in it now opens the door until the creature
stops evading, and shuts it at once.

## 4. Every rule broken on purpose

Sixty-one rules of the slice were broken one at a time in a scratch copy. **Seventeen were caught by
nothing.** Read one by one: for most the code was right and no test would have told if it had not
been (what burns on a creature going with its wounds, the tick's share of searching, the door asked
for being the one before its feet, a diagonal step refused on a steep hillside). Two were lines that did
nothing, taken out. And writing the tests turned up four small faults, none of use to a player:

- The search went back over how it had come to a block after others had gone on from there, so the
  route it read back was not always the one it had priced: up to 9.5% longer than the shortest. Each
  step is a record of its own now: 2.9% at the most, and 18 of 654 more than one in a hundred.
- A way that keeps within the leash was missed where the straightest step out of a block led out of
  it, and the creature was told there was none.
- A door whose doorway the map cuts into two blocks was counted twice.
- What a creature saw of its own walk while it stood rooted on its route was kept for the rest of
  that route. It erred on the safe side: the creature stayed held.

My first explanation of the long routes was wrong (I took it for where a route crosses from block to
block, and mended that first); the measure said so at once, being the same after as before.

Now sixty-four, and a test catches each.

## 5. The checks, all on the final code

- fmt and clippy clean, with and without the fuzzing feature; **1,327 server tests, none failed**;
  all 36 client checks against this server.
- 19,104 way-round fights, 10,000 keep-aways, 20,000 chases, 5,000 rings, 20,000 grounds of the way
  test, 300 creatures of the farm search, 4,000 zone chases: clean.
- Forty minutes of fuzzing on each of two targets (74,849 way-round runs and 166,126 keep-away runs, no crash). (An earlier forty minutes, on the code before section 4's mends, was
  clean too.)
- The cost of a tick, in release: ten creatures after a player walking through Coldrun's rooms 0.14
  ms on average with the map and 6.73 without, forty 0.50 and 1.91; the worst tick 24.6 ms against
  45.5.
- One older test failed once in the middle of it and was mended, in a commit of its own:
  `what_happens_upstairs_stays_upstairs` walked three steps by the clock, and a busy machine took two
  of them in one tick. It walks by the server's word now.

## 6. Left

The user's word on the merge; or on taking the four mends of section 2 ahead alone. The wolf packs'
token of hate (flagged with slice S). Slice 3: walking home and pets by route.

## 7. Merged and pushed (2026-12-30)

The user, asked whether to merge the side branch (creatures helping their own kind, the route map,
chasing by route, and the four mended holes) into the deploy branches of both repos and push it:
"Go ahead.  ill wait to redeploy."

- **Server:** the deploy branch had not moved; fast-forwarded from `c7bed94` to `17cc839` and pushed
  by name. No wire change, no migration, no SQL, no zip.
- **Client:** the deploy branch had seven newer commits (lamplight behind walls, the indoor shade, the
  audit's records). They were merged into the side branch first; one conflict, the session index, both
  sides kept. What reaches the client's code is two reminder lines in `tools/export_obstacles.gd` and
  `tools/export_terrain.gd`: make the route map again after an export.
- **The must-play sheet, corrected.** The records said only its boot-line row was touched. Two rows of
  part 4 are as well: a creature going round to somebody shows "evading" on its way after the first
  second, and one below the lip of a cliff comes round where a way leads up. Both rows say so now.
- **Checks:** on the server's deploy checkout, rustfmt and clippy clean (with and without the fuzzing
  feature), the whole suite (1,327 passed, none failed, 7 run by name only); on the merged client, all
  36 checks against that server. The release build booted on a copy of the dev database:
  `build="17cc839" min_client=0.12.0 dev_cmds=false roamers=on`, terrain `a45ef5341205`, obstacles
  `db4793308c8d`, `routes=476143 blocks, 1760024 ways out, 2262 tiles, hash 7a2a547bea12`, `vehicle
  table kinds=5`, `ledger check mismatches=0`. The long soaks, the planted faults and the fuzzing
  were not run again: the server's code is the commit they ran on (section 4.5 of the design).
- **Deployed 2026-12-31 01:47 UTC** by the user, every line of the boot as expected (`build="17cc839"`,
  `routes=476143 blocks`, `ledger check mismatches=0`; nobody online at the stop).
- **Answered 2026-12-30** ("keep the first two and fix the wolves"; the wolves mended in server
  `f0cc895`, pushed, waiting for the next redeploy). The three calls were: whole
  again after eight seconds of walking round, bystanders unable to hurt it on the way, and the wolf
  packs' token of hate.
