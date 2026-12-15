# Town Rebuild, Readable Signs, Night Lamps and Thinner Grass: Playtest Checklist (2026-11-30)

> **Revised 2026-12-14 for the river.** The town was raised 10 m onto a rise and the Coldrun runs past its west wall; nothing inside the walls moved. The setup rows name the river build; the rise and the river have their rows in `coldrun_and_great_tor_checklist.md`. Every row still open is in `door_master_checklist.md` part 0 (fill it in this sheet).

The town is rebuilt at 100 m wall to wall (it was 180 m). Everyone who serves you now keeps
their own place on a small square; the bank, the smithy, the shop and the inn are walked
into; the notice board and the gate signposts are read with a right-click; lamps and windows
light at dusk; the grass is a sixth of what it was. This sheet verifies all of it, and that
nothing was drawn flush with anything else (z-fighting).

**Build prerequisite: both sides together.** The zip `builds/ProjectDawn-alpha-fb88546.zip` (stamped `fb88546`) and the
R720 redeployed at server `5847ba2`. Either side alone puts bodies in the other's walls. On
the R720 the boot line must read `build="5847ba2"` and:

`obstacles=45524 prisms (30529 walk, 32898 sight), hash 403bdbc67c4c`

and the terrain is unchanged: `terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331`.
No wire change, no migration, no SQL. The boot line also reads `min_client=0.4.0`: the zip
from before this build draws the old town, so the server refuses it at login.

| Who | Where on the square | What is there |
|---|---|---|
| Thalia Mourne (banker) | East | The bank: counter across the open front, a strongroom behind |
| Sister Maelis (soul binder) | North, right of the street | A walled shrine garden, the stone under a canopy |
| Hadrik (blacksmith) | North, left of the street | The smithy: open front, forge, a store room |
| Elara (general merchant) | West | A market stall under a striped awning |
| Brom (provisioner, quests) | South, right of the street | The shop: counter across the open front, a store room |
| Aldric the Guard (quests) | East, by the street to the tower gate | A lean-to, a brazier, the Watch's banner |
| (nobody) | South, left of the street | The inn: common room, three bedrooms, kitchen, back passage |

Tip: `/loc` prints north, west, height. The arrival point is `0, 0`. The in-game console
(backtick) shows client lines; on the server grep `bank op rejected`, `BuyItem rejected` and
`slope_refusals`.

## Setup
- [ ] The newest zip is installed and the server is redeployed (revised 2026-12-14 for the river: `build="0115779"` or later, `min_client=0.6.0`, `dev_cmds=false`; the full boot line is on `coldrun_and_great_tor_checklist.md`). notes:
- [-] **Launch the previous zip (`05ccfdd`) and log in** → refused on the login screen with the out-of-date line (it names version 0.3.0 and says the server needs 0.4.0 or newer); the journal has a `Login refused: the client is out of date ... client=0.3.0 min_client=0.4.0` line. The new zip logs in. notes: triage 2026-12-14: SUPERSEDED, the town moved onto a 10 m rise on 12-14 and the minimum client is 0.6.0; the old zip's refusal is `coldrun_and_great_tor_checklist.md`'s setup row.
- [ ] One GM account (flight and the Test Panel help in sections 6 and 7) and, for section 8, a second seat. notes:

## 1 — Size, walls and gates
- [x] **Log in a new character** → you stand in the middle of a small square, with a shop front on every side. notes:
- [x] **Run from the square out of each of the four gates in turn** → each takes about ten seconds; the road outside is the street's own line; a signpost stands by each road. notes:
- [x] **Walk into the wall beside a gate, inside and outside** → you stop and slide; no way through but the gate. notes:
- [x] **Walk the lane just inside the wall, all the way round** → nothing blocks the loop; each quarter looks different (the drill yard and tower, the kitchen gardens, the stable and paddock, the inn's yard and washing line). notes:
- [x] **Log in a character last saved in the OLD town (60 to 90 m from the middle)** → it stands on open ground, not inside a house or the wall. notes:  No need; all these characters will be erased.

## 2 — The people on the square
Each is talked to from the square or from inside their place; all are within reach of where you arrive.

- [x] **Right-click Thalia across her counter, then deposit and withdraw an item and some coin** → the bank opens and works as before. notes:
- [x] **Right-click Sister Maelis in the shrine garden and bind** → `Your soul is bound to this place.`; she now says the unbound return to the town square. notes:
- [x] **Right-click Hadrik in the smithy, buy and sell** → the vendor window opens and works. notes:
- [x] **Right-click Elara at her stall, buy and sell** → works. notes:
- [x] **Right-click Brom across his counter: trade, and take or turn in a quest** → both work. notes:
- [x] **Right-click Aldric at his post: take or turn in a quest** → works. notes:
- [x] **Stand in the street 4 to 5 m in front of Brom's counter, right-click him and choose "Show me what you have."; the same at Elara's stall with "Let me see your wares."** → the shop opens from where you stand (it used to open only with your body against the counter). notes:
- [x] **Stand at the arrival point and use each of the six without walking** (right-click needs 6 m, so some will say you are too far; walk until it opens) → nobody is refused by the SERVER from anywhere on the square. notes:
- [x] **(Optional) Open the bank or a vendor window, walk out of a gate with it still open if it lets you, and try to use it** → refused by the server (`no banker within range`, or the vendor's refusal line); nothing moves. notes:

## 3 — Walking into buildings
- [x] **The bank: walk in round the south end of the counter, through the hall, into the strongroom** → you get behind the counter and through the inside doorway; chests and the round vault door are there. notes:
- [x] **The smithy: walk in through the open front, round the anvil, through the inside door to the store** → both rooms reached. notes:
- [x] **The shop: in round the west end of the counter, through to the store room, out by the back door on the east wall** → all reached. notes:
- [x] **The inn: in by the front door on the square; visit the common room, each of the three bedrooms, the kitchen and the back passage; leave by the side door (south street) and the back door (yard)** → every room and all three outside doors work. notes:
- [x] **Walk into every wall, counter, table, bed and hearth you pass** → you stop and slide; nothing pulls you back or lets you through. notes:
- [x] **Stand in a doorway and stop** → you are not pushed out or snapped anywhere. notes:
- [x] **Log out inside an inn bedroom and log back in** → you are in the same room. notes:
- [x] **Indoors, swing the camera all the way round and up and down, in each building** → the camera stays inside the room with you (it pulls in at walls and under the roof); it never shows the outside of the building with you hidden. Say where if it does. notes:
- [x] **Walk out of a building with the camera behind you** → it follows through the doorway without a lurch. notes:
- [x] **Anywhere, indoors and out: back the camera into a wall, a house or a big rock** → it stops a hand's breadth (0.3 m) short and never shows the wall's far side. Say if the camera now feels wrong in a fight with creatures close behind you (it pulls in a little more readily than it did). notes:
- [x] **Look for a floor, rug, beam or shelf that flickers or shimmers as you move** → none does (see section 7). notes:

## 4 — Things to read
- [x] **Right-click the notice board on the square (north-west corner, by the smithy)** → a window titled `Notice Board` opens with four things to read and `Step away.`. notes:
- [x] **Read all four bills** → the Watch's bounties, Brom's bill, the warnings, the plan of the town; each fits in the window and `Read something else.` goes back. notes:
- [x] **Check one bill against the world: follow a direction it gives** (the Bonepile west of the walls, the wolves south of the east road) → the place is where it says. notes:
- [x] **Right-click the signpost outside each gate** → each opens its own text about that road. notes:
- [x] **Right-click a sign from more than 6 m away** → `You are too far away to read that.` notes:
- [x] **Right-click the far end of a signpost's long board, and the notice board's little roof** → each opens: the whole of a sign is clickable. notes:
- [x] **Left-click the board or a signpost** → nothing happens: it is not targeted, and your target does not change. notes:
- [x] **Hold an item on the cursor and left-click a sign** → the item is not dropped. notes:

## 5 — Lamps and windows
A game day is 20 minutes; dusk is 19:00 to 21:00, night to 05:00, dawn to 07:00. A GM can set the hour on the Test Panel.

- [x] **By day** → lanterns are dull, windows are dark glass, no pool of light under a lamp post; the forge, the inn's hearth and the brazier still burn. notes:
- [x] **Watch through dusk** → lanterns and windows come up gradually; by 21:00 the square, the four gates and the streets have pools of warm light. notes:
- [x] **Stand in the square at night** → you can find every shop front and read the nameplates near the lamps. notes:
- [x] **Watch through dawn** → they fade out the same way. notes:
- [x] **Indoors at night and by day** → the bank, the shop, the smithy, the inn's common room and its bedrooms are lit either way. notes:

## 6 — Grass
- [x] **Run the plain outside any gate** → far less grass than before (about a sixth), in the same places it grew; none on roads, in the town or on the fields. notes:
- [x] **Run into the Greywood and across the southern steppe** → thinner still under the trees, dry on the steppe, as before in proportion. notes:
- [x] **Say if it is now too little or still too much** → one number changes it (`GRASS_PER_M2`). notes: Looking good for now, we might adjust later.

## 7 — Nothing drawn flush (z-fighting)
Two faces in one plane flicker as the camera moves. A check now looks for them in every build; these are the places it found and fixed, plus the new work.

- [x] **Look along a farm fence and the paddock's, close up and from a distance** → no post flickers (each corner and joint had two posts in one place). notes:
- [x] **Look at each gate's lintel where it meets its piers, from both sides** → no flickering strip. notes:
- [x] **(GM, flying) Look down on the corner towers and the watchtower** → their tops are one steady colour. notes:
- [x] **(GM) Fly to the Wraith Gate and look at the arch's stones and the steps under it** → no stone flickers against its neighbour. notes:
- [x] **Inside the four buildings, look at the floors at each doorway and under each rug** → steady. notes:
- [x] **Anything anywhere that shimmers** → note it with a `/loc`; it is a miss by the check. notes:

## 8 — Two seats
- [ ] **One seat inside the inn, the other in the square** → the one outside sees the other through the doorway and loses them behind the wall; nameplates do not show through walls. notes:
- [ ] **Heal or buff a group-mate through a wall of the inn** → `You cannot see your target.`, no mana spent; through an open doorway it lands. notes:
- [ ] **Trade and inspect across a shop counter** → both work as anywhere. notes:
- [ ] **Both stand in one doorway** → you pass through each other as before; neither is stuck. notes:

## 9 — Regression: the world outside the walls

> Revised 2026-12-14: the town now stands on a 10 m rise, so the roads leave it downhill and a mob
> pulled to a gate comes up the slope. The rise itself has rows in `coldrun_and_great_tor_checklist.md` section 1.

- [ ] **Walk each road to its first milestone** → milestones stand along the roads (their places moved with the roads' new start). notes:
- [ ] **Pull a mob from the nearest camp towards the town and in through a gate** → it follows through the gate; if it cannot reach you it evades and goes home, as at any wall. notes:
- [x] **Wildlife** → no animal wanders inside the walls or within sight of the gates. notes:
- [ ] **Bind a group-mate with Bind Affinity on the square, and again just outside a gate** → allowed on the square, refused outside (the safe area is 45 m round the middle, inside the walls). notes:
- [x] **Die far out and respawn unbound** → you wake in the square. notes:
- [ ] **Server journal after the sitting** → no `ERROR`, no panic; `slope_refusals` only where someone pushed at a cliff. notes:

## Notes / observations
-
 8 & 9 will be taken care of later.
 