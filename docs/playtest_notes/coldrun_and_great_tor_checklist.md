# The Coldrun, the Town on Its Rise, the Bridges and the Great Tor Playtest Checklist — 2026-12-14

> **Triage 2026-12-14 (the door plan).** Nothing retired then; on 2026-12-16 the two setup rows (27, 28) were retired, superseded by the coast build. Every open row is in `door_master_checklist.md` under the tag CG.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

What shipped on 2026-12-14 (server `0115779`, client and zip `6d5fabb`, minimum client 0.6.0;
no wire change, no migration): the town raised onto a 10 m rise; the Coldrun across the zone
from the north door through the Greywood, down a gorge on the pass's west side and in rapids
to the Meeting Pool, then the Lower Coldrun past the west wall to the Town Mere; the old
Coldrun renamed the Eastrun, the Merebeck from Coldrun Mere into Scar Tarn (lowered from 29 m
to 19 m), the Tarnrun from the tarn to the Meeting Pool; three bridges (the Tarn Bridge, the
Eastrun Bridge, the Barrow Bridge); the Great Tor. Enduring Breath shipped in the same build;
its rows are in `swimming_air_checklist.md` section 6b.

| Place | `/loc` (north, west) | What |
|---|---|---|
| Tarn Bridge | 340, -85 | three stone arches carrying the north road over the Tarnrun |
| Eastrun Bridge | 693, -1260 | a stone humpback over the Eastrun |
| Barrow Bridge | -21, 125 | a covered timber span carrying the barrow track over the Lower Coldrun |
| The Great Tor | -580, -1000 | 118 m from its foot to its summit, 21 stairs of blocks |

Tip: `/loc` prints north, west, height; the square is at height about 10 now. On the server,
grep `slope_refusals`, `drowning` and `fall` lines. A fall from the gorge's lip costs what its
height costs (up to about 110 HP at the deepest) and there is no rail, by the user's decision
("Guard rails are for cowards.").

## Setup
- [-] **The R720's boot line** → `build="0115779"` or later, `min_client=0.6.0`, `dev_cmds=false`, `terrain=400x400 cells of 10 m, floor 0, hash 105bf318e7ec`, `obstacles=44349 prisms (31072 walk, 32295 sight), hash 9fcf0750358c`, `water waters=` naming the new waters, `ledger check mismatches=0`. notes: triage 2026-12-16: superseded by the coast build (server `30c4783`, minimum client 0.7.0), whose boot line and old-zip refusal are part A of the master (CO.28, CO.33).
- [-] **Launch the previous zip (`495dd42`) and log in** → refused on the login screen with the out-of-date line (0.5.1 against 0.6.0). notes: triage 2026-12-16: superseded by the coast build (server `30c4783`, minimum client 0.7.0), whose boot line and old-zip refusal are part A of the master (CO.28, CO.33).

## 1 — The town on its rise
- [ ] **Log in a new character** → the square, with `/loc`'s height about 10; the six people stand on the ground, not sunk or floating. notes:
- [ ] **Walk out of each gate and on down to the land** → the road slopes down off the rise; you walk it without a step you cannot take and without falling. notes:
- [ ] **Run straight down the rise's side away from any road** → a slope you can run down, no fall damage; walking back up it works. notes:
- [ ] **Pull a mob from the nearest camp up the rise to a gate** → it follows up the slope and through the gate; one that cannot reach you evades and goes home. notes:

## 2 — The Coldrun and its gorge
- [ ] **Walk the north road from the town: over the Tarn Bridge, then into the pass** → the road keeps to the pass's east side; the gorge opens on your left (the west), deep, with the river at its bottom. notes:
- [ ] **Stand at the gorge's lip and look down; walk along it** → rock walls, the river below; nothing stops you at the edge (no rail). notes:
- [ ] **A GM with full HP steps off the lip at its deepest** → you land on the dry bank, not the water, and the damage is what the drop's height costs (`fall` in the journal); a low-level character can die of it. notes:
- [ ] **From the gorge's floor, get out** → you can swim or wade out downstream (towards the town) or up into the Greywood; you cannot climb its walls, and nothing leads past the ridge. notes:
- [ ] **Swim down the rapids to the Meeting Pool** → the current carries you; foam where each run of rapids ends. notes:
- [ ] **Follow the Lower Coldrun past the west wall to the Town Mere; swim in the mere** → it swims like any lake; the air bar and drowning as elsewhere. notes:
- [ ] **Up at the north door, find the spring** → the Coldrun starts there and runs south through the Greywood's west side. notes:

## 3 — The east waters
- [ ] **Find the Eastrun (the river once called the Coldrun) and swim in it** → as before: a current that carries you, headway upstream. notes:
- [ ] **Follow the Merebeck from Coldrun Mere into Scar Tarn** → a stream you can swim; Scar Tarn's surface sits lower than it did (19 m, was 29), and the Long Scar's drop to it is higher. notes:
- [ ] **Follow the Tarnrun out of the tarn, round the Meadow Tor, to the Meeting Pool** → a stream all the way; no rock stands in its channel. notes:

## 4 — The bridges
- [ ] **Tarn Bridge: walk over it, step into a refuge, walk into a parapet** → the deck's steps carry you up and down without a jump; the refuges are floors you can stand in; the parapets stop you. notes:
- [ ] **Tarn Bridge: swim under each arch** → you pass under; the piers stop you; no gap in the stone anywhere you look. notes:
- [ ] **Eastrun Bridge: walk over the hump, then swim under its arch** → the steps carry you over; underneath you pass below the arch; the deck meets both banks with no gap. notes:
- [ ] **Barrow Bridge: walk through it, then swim under it** → the roof keeps the camera inside with you; underneath, the stone piers stop you and the gaps between them are open. notes:
- [ ] **Stand on each bridge over a mob on the bank** → the mob comes up the approach and onto the deck, or evades after a second if it cannot reach you; it never stands under you unhurt for good. notes:

## 5 — The Great Tor
- [ ] **Climb the Great Tor to the summit** → every ledge can be reached from the one below by a step or a jump; nothing stops you halfway with no way on. notes:
- [ ] **At the summit, look round** → the zone laid out below; nothing draws through the rock. notes:
- [ ] **Step off a high ledge (a GM with full HP)** → the fall costs what its height costs, as anywhere. notes:
- [ ] **Climb out of reach of a mob that followed you** → it evades after a second and goes home after eight; it never stands below you unhurt. notes:

## 6 — Regression
- [ ] **Server journal after the sitting** → no `ERROR`, no panic; `slope_refusals` only where someone pushed at a cliff or a rock. notes:

## Notes / observations
