# Standing on Scenery Playtest Checklist — 2026-12-09

> **Triage 2026-12-12 (the door plan).** 3 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag ST.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Bodies can now stand on scenery built to be stood on, jump (the server simulates the jump),
step up 0.5 m, and walk or swim under a solid whose underside is above their head. The first
pieces: a bridge over the Coldrun, two lookout tors, the Ossuary's dais, and the Wraith
Gate's and the Broken Crypt's steps. Since 2026-12-11 every other solid in a body's way is
stood on too, flat at its highest point (crates, barrels, walls, boulders, crags, roofs); tree
crowns are still walked through. Section 9 covers that; two older rows that said otherwise are
rewritten.

**Build prerequisite:** both halves of `feat/swimming-air` together (server
`F:\Projects\server-terrain`, client `F:\Projects\Project_Dawn-terrain`). Not on the R720:
run a local server from the worktree and play from the editor or a scratch export of the
worktree. The server's boot line names the obstacle file; it must match the client's
(`check_obstacle_lockstep.gd` holds them equal).

Where things are, as `/loc` prints them (north, west, height):

| Piece | `/loc` north, west | What to expect |
|---|---|---|
| Coldrun bridge | 693, -1260 | Deck 4 m wide and 30 m long, one step at each end (two at the north), rails along both sides, three piers |
| Lookout tor (east) | 292, -226 | Eleven rocky tiers stepping round the rock, the top about 7.3 m above the higher ground beside it; the base about 21 m across |
| Lookout tor (west) | 228, 414 | The same, its own shape |
| Ossuary dais | 105, 1765 | A raised floor 29.6 m round under the spires and arches |
| Wraith Gate steps | -40, -1506 | Steps of 0.45 m up to the arch |
| Broken Crypt steps | 1262, -20 | Two slabs, 0.45 m apart, at the crypt's door |

Tip: the server counts refused climbs in the once-a-minute `world health` line
(`slope_refusals`); `/loc` reads your height, which is how a row checks "on top" and not "in
it". A GM can `/fly` to each piece; land with `/fly off` a few metres away, then walk.

## Setup
- [-] Start the server from `F:\Projects\server-terrain` (`$env:PD_DEV_CMDS=1; cargo run -p projectdawn-server` for the GM tools) → the boot line has `obstacles=44742 prisms`. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [-] Log in from the terrain worktree's client (editor or a scratch export) on a GM account; a second seat for section 6 → both in the world. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.

## 1 — The jump
- [ ] **Jump on flat ground** → one hop about 1.2 m high, the same arc every time; you land where you took off when standing still. notes:
- [ ] **Hold Space** → one jump per landing, never a second one in the air. notes:
- [ ] **Jump while running** → the hop carries you forward and you land running; the run is not slowed or sped up. notes:
- [ ] **Jump while sitting, while swimming, and while dead** → sitting: no jump (stand first); swimming: Space rises, no jump; dead: nothing. notes:
- [ ] **Jump straight up into a crag or tree trunk standing beside it** → you come back down; you do not climb it, however many times you jump. notes:

## 2 — The Coldrun bridge
- [ ] **Walk onto the bridge from the south bank** → the end step takes you up without a jump; `/loc` height on the deck is about 29. notes:
- [ ] **Walk the length of the deck** → smooth, no stutter at the piers, no sinking into the boards. notes:
- [ ] **Walk into a rail** → it stops you as a wall does; you cannot walk off the side. notes:
- [-] **Jump onto a rail** → you come back down on the deck; the rail is not a floor. notes: triage 2026-12-12: SUPERSEDED, every solid in a body's way is stood on since 2026-12-11, a rail too (section 9).
- [ ] **Walk off the north end** → down the two steps onto the bank, no fall, no damage. notes:
- [ ] **Swim or wade down the river under the deck** → you pass under it between the piers; a pier stops you; you are never put on top of the deck from below. notes:
- [ ] **Jump while standing under the deck's edge on the bank** → your head stops at the underside and you drop back; you do not come out on top. notes:
- [ ] **Jump off the deck into the river** → a short drop into the water; at most a point or two of damage if the water there is shallow. notes:

## 3 — The lookout tors
Rebuilt 2026-12-10 (client `5729480`, `2de4803`): eleven tiers, each a little round from the
one below, every other rise a jump (0.8 to 0.85 m) and the rest a step (0.45 m); each tier has
a lower shoulder beside it. Leaning slabs and boulders stand round the foot. Stone spires stand
on the tiers from the third up (twelve across the two tors), at each tier's outer edge.
- [ ] **Walk into the lowest tier** → it stops you (it is higher than a step). notes:
- [ ] **Jump onto the lowest tier** → you land on top; `/loc` height is about 0.8 m above the higher ground beside it. notes:
- [ ] **Climb to the top, jumping where a rise is too high to walk and walking where it is a step** → every tier is reached; no rise needs more than one honest jump. notes:
- [ ] **Stand on the top** → `/loc` height is about 7.3 m above the ground at the foot's higher side; the view over the meadows is the point of it. notes:
- [ ] **Walk off the top tier on its steepest side** → you land on a lower tier or the ground; from the top to the ground is about 4 points of damage, never a death. notes:
- [ ] **Walk into a spire on a tier** → it stops you like any rock; it is too tall to jump onto from the tier (since 2026-12-11 you would stand on its top if you got there). notes:
- [ ] **Climb past every spire to the top** → no spire blocks the way up; there is always room to walk round one on its ledge. notes:
- [ ] **Look at a tor from 100 m and from its foot** → it reads as a rock, not a stack of cakes; the slabs and boulders round its foot are solid, the scree is not. notes:
- [ ] **Both tors** → the west tor behaves the same as the east one. notes:

## 4 — Steps and the dais
- [ ] **Walk up the Wraith Gate's steps** → each step is taken by walking, no jump. notes:
- [ ] **Walk up the Broken Crypt's two slabs** → the same. notes:
- [ ] **Walk onto the Ossuary's dais from several sides** → where the ground meets it low, a walk; where the hill falls away under it, a jump; once on it you walk among the spires and arches standing on its floor, not sunk into it. notes:
- [ ] **Walk into a spire on the dais** → it stops you as any solid does (before 2026-12-10's bake fix a body walked straight through the spires on the dais's rim). notes:
- [ ] **Walk into an arch's pier and a fallen stone on the dais** → each stops you; you walk under an arch's span. notes:

## 5 — What did not change
- [ ] **Run into trees, crags, house walls and the town wall** → they stop you as before; a jump does not get you onto anything taller than about 1.2 m. notes:
- [ ] **Swim and dive in Scar Tarn and the Coldrun** → as before (air bar, drift with the current, the bed). notes:
- [ ] **Fly as a GM and land on the bridge deck with `/fly off`** → you come down onto the deck, not through it. notes:
- [ ] **Walk the town and through its gates** → no new stops, no stutter on the cobbles. notes:

## 6 — Seen from another seat (two seats)
- [ ] **Seat B watches seat A jump** → B sees A rise and fall once, at the height A sees, with no second hop drawn on top. notes:
- [ ] **A stands on the bridge deck and on a tor's top** → B sees A standing on it, not sunk into it or floating above it. notes:
- [ ] **A walks under the deck on the bank or in the river** → B sees A under the deck, not on it. notes:

## 7 — Trying to break it
- [ ] **Press Space as fast as you can beside the top tier of a tor and beside a crag** → no extra height from mashing; the tor's top is reached only by the honest jump, the crag never. notes:
- [ ] **Jump and walk at the mountains' foot, at the cliffs and at the plate's edge** → no new way out of the zone and no new way up a cliff. notes:
- [ ] **Log out standing on the bridge deck and on a tor's top, then log back in** → you come back standing on it, not inside it and not dropped through. notes:

## 8 — The journal
- [ ] **Read the server's console after the sitting** → no `ERROR`; `slope_refusals` only in minutes spent pushing at cliffs. notes:

## 9 — Standing on everything (2026-12-11)
Build: server and client from `feat/swimming-air` after 2026-12-11 (minimum client 0.5.1; the
`cc3309f` zip is refused at login by that server). Tree crowns stay walk-through.
- [ ] **Jump onto a barrel and a crate in the town** → you land on top and stand there; walking off drops you back down. notes:
- [ ] **Jump onto a low wall** (the shrine garden's, a field's stone wall, a ruin's) → you land on top and can walk along it. notes:
- [ ] **Jump onto a boulder and a low crag in the open** → you stand level with its highest point, even where its sides slope away (not realism, by design). notes:
- [ ] **Climb something tall by stages** (a crate, then a barrel or a wall beside it, then higher) → each top within a jump of the last is reached; nothing taller than about 1.2 m over your feet is. notes:
- [ ] **Stand on a table, a bench and a cart in the inn and the town** → you stand on each; nothing under it is in the way. notes:
- [ ] **Walk under a tree on the ground and on a rock beside it** → the crown never stops you, on the ground or on a top. notes:
- [ ] **Walk under the lanterns, lintels and awnings in the town** → nothing at head height stops you that did not before. notes:
- [ ] **Talk to every NPC behind a counter** (Brom, Thalia, Hadrik, Sister Maelis) → as before; nothing new in the way. notes:
- [ ] **In a camp, jump onto a crate with a mob on you** → beside the crate it still hits you; if you stand out of its reach it evades (your hits do nothing) and walks home after about 8 s. notes:
- [ ] **Stand on a tall crate (or a roof) over a mob that can't reach you, and keep hitting it** → it walks round the crate trying to reach you, then gives up in about 8 to 12 s and walks home, back at full health; it never circles for good. notes:
- [ ] **Stand on the Coldrun bridge over a mob on the bank, out of its reach** (pull it with a spell first) → it comes as close as it can (under the bridge's end, or to the water's edge), then gives up in about 8 to 12 s and walks home, back at full health; it never waits below you for good, and while it is stuck your hits do nothing. notes:
- [ ] **Seat B watches A press jump twice fast (the second while still in the air) and while swimming in deep water** (two seats) → B sees a hop only for the jumps A actually makes; a press the server turns down shows B nothing. notes:
- [ ] **Try to climb out of the zone over scenery at the mountains' foot and at the three road doors** → no chain of crags, rocks or door pieces gets you onto the mountains. notes:
- [ ] **Log out standing on a barrel, a wall and a boulder, then log back in** → you come back standing on it, not inside it. notes:
- [ ] **Seat B watches A stand on a barrel and a wall** (two seats) → B sees A on top, not sunk in or floating. notes:
- [ ] **Read the server's console after this section** → no `ERROR`. notes:
