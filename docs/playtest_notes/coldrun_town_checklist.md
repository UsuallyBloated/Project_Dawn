# Coldrun Playtest Checklist — 2026-12-17

The town has moved to the coast. **Coldrun** (`docs/design/harbour_town_plan.md`) is a walled
harbour town on the Sundered Bay under the Anvil, built in Blender on three terraces (the quay
at 2.5 m, the market at 8 m, the upper town at 15 m) with a harbour basin below. All six of the
town's people live there now, and a new character arrives in its market. The old crossroads
town is **the Old Watch**, a tower and waystation. The newbie camps moved to Coldrun's
hinterland. Wildlife keeps clear of both settlements.

**Build prerequisite:** the server and the client move **together**. The minimum client is
0.9.1 (since the fixes of section 5b), so the previous zip is refused at login, and a new zip on an old server would draw the
town where the server has open shore. Redeploy (with the `world.db` backup first) and send the
zip in the same hour. No migration.

| Place | `/loc` (north, west) | Level | Who |
|---|---|---|---|
| Market, arrival point by the cross | -739, 822 | 8 m | Elara (her stall), Brom (his shop) |
| Quay | about -770, 850 to 900 | 2.5 m | Thalia (counting house), Hadrik (forge, west end) |
| Upper town | about -695, 745 to 900 | 15 m | Sister Maelis (chapel), Aldric (by the Charter Gate) |
| The Old Watch | 0, 0 | 10 m | nobody serves here |

Diagnostics: the boot line must read `build="<new sha>" min_client=0.9.1 dev_cmds=false` with
the new terrain hash and obstacles hash `3b903a5d6776`, and `wandering wildlife ... animals=82` by day.
`/loc` and `/loc raw` for positions. The in-game console (backtick) for client errors.

## Setup
- [ ] Redeploy the server (backup first) and send the new zip. notes:
- [ ] Boot line read: build, `min_client=0.9.1`, `dev_cmds=false`, terrain and obstacle hashes, no migration error, `ledger check mismatches=0`. notes:
- [ ] **The previous zip tries to log in** → refused with the out-of-date line. notes:

## 1 — Arriving
- [ ] **Make a new character** → it appears in Coldrun's market beside the cross, standing on the ground (not in the air, not inside anything). `/loc` about -739, 822. notes:
- [ ] **Log out and back in** → the character comes back where it stood. notes:
- [ ] **Log in with a character made before this build** → it comes back where it was saved; if it dies before binding again it respawns at the Old Watch. notes:
- [ ] **Look round from the arrival point at noon and at night** → the buildings wear their painted textures (half-timbering, plaster, slate and tile roofs, cobbles); lamps and windows light at dusk; fires burn by day too. notes:

## 2 — The town's people
- [ ] **Walk from the arrival point to Elara and right-click her** → her dialogue opens, and her shop opens from it. notes:
- [ ] **Brom** (market, north side) → dialogue and shop. notes:
- [ ] **Down the stairs to the quay: Thalia** → the bank opens; a deposit and a withdrawal work. notes:
- [ ] **Hadrik** at the forge (quay, west end) → his dialogue opens. notes:
- [ ] **Up the stairs to the upper town: Sister Maelis** in front of the chapel → bind your soul; die and respawn → you come back where you bound, in the upper town. notes:
- [ ] **Aldric the Guard** by the Charter Gate → his quest dialogue opens; the wolf quest's text points to the slopes north of the harbour road. notes:
- [ ] **Walk back to the arrival point from each of them** → no step you cannot climb, no wall you cannot see. notes:

## 3 — Moving through the town
- [ ] **Climb each of the stairs between the terraces, up and down** (three flights from the quay to the market, three from the market to the upper town) → smooth, no catching, no floating. notes:
- [ ] **Walk out of each gate and back in**: the Charter Gate (north-east), the Water Gate (east, to the shore), the Shore Gate (west, to the shipyard), the Keep postern (north) → all four open. notes:
- [ ] **Walk along the town wall from outside** → solid everywhere but at the gates; nowhere to squeeze through. notes:
- [ ] **Jump onto a crate, a barrel and a market stall's counter** → you stand on top. notes:
- [ ] **Walk the plank walk out over the harbour to the fisher cottages on stilts** → you can step onto every cottage's deck, including the two east of the walk. notes:
- [ ] **Walk into the harbour basin off the quay** → you swim; climb out at the harbour's shore. notes:
- [ ] **The shipyard outside the Shore Gate** → its shed and timber stacks stand on dry ground; the ship on its stocks reaches into the water. notes:
- [ ] **Swing the camera round inside the market and the quay's arcades** → the camera stops at walls and roofs, does not see through them. notes:
- [ ] **Cast a spell at a target behind a house** → `You cannot see your target.` and no mana spent. notes:

## 4 — Reading
- [ ] **Right-click the notice board in the market** → it reads Coldrun's bounties and warnings, and the town plan describes Coldrun. notes:
- [ ] **Right-click the Harbour Road Signpost outside the Charter Gate** → it names the Old Watch up the road. notes:
- [ ] **At the Old Watch, read each signpost** → they mention the harbour road to Coldrun and no longer send you to camps that moved. notes:

## 5 — The Old Watch and the road
- [ ] **Walk the harbour road from the Charter Gate to the Old Watch** → a road all the way, no cliff, no wall. notes:
- [ ] **The Old Watch at noon and at night** → a tower inside its palisade with its yard, lanterns lit at night; no flickering where the palisade's top meets the wall. notes:
- [ ] **The newbie camps** (the Rat Warrens' Plague Rats in the sawmill's log yard east of town, wolves on the slopes north of the harbour road, the Bonepile on the dunes, Rotfang half a mile east past the sawmill) → each where the quest texts say. notes:
- [ ] **Stand in the market for five minutes** → no wild animal walks in (wildlife keeps 150 m from the middle of the town). notes:

## 5b — Flush faces, stacked cargo and the streets (fixes of 2026-12-17, after the first look)
- [ ] **Walk round three townhouses, close to their corners, and move the camera** → no flickering stripes where the timber frame, the plinth, the jetty beams or the gable meet the wall. notes:
- [ ] **Look at the window and door surrounds, the chapel's arches and the counting house's pilasters up close** → no flicker. notes:
- [ ] **Every heap of crates and barrels on the quay and in the market** → no crate or barrel sunk inside another; a small crate may sit on a big one. notes:
- [ ] **The shop and inn signs, and the wall lanterns** → hang on the street side of the wall, not inside the building. notes:
- [ ] **Walk the market and the quay and look along the street, near and far** → the cobbles do not repeat; no ring round you where the stones stop; no shimmer or swirl as you move. notes:
- [ ] **Look straight down at the cobbles** → round-cornered stones of different colours and sizes, mortar between, no stretched or streaked stones. notes:
- [ ] **Frame rate in the market at noon** → about what it was before this build. notes:

## 5c — The Abstention (the ship at the middle pier, 2026-12-18; needs client 0.9.2 and its server)
- [ ] **Walk from the quay along the middle pier and up the gangplank, holding only forward** → aboard without a jump, no catch at the pier's edge or the rail. notes:
- [ ] **Climb both stairs at the stern and the one at the bow, walk round each raised deck and come back down** → no wedge behind a stair, a mast or the cargo; nobody falls through. notes:
- [ ] **Walk into the rails, the masts, the capstan, the cargo hatch and the small boat** → rails and masts stop you; the hatch is stepped onto. notes:
- [ ] **Jump the rail into the basin, swim round her and dive under her keel** → her side stops you at the surface; along the bottom you pass under. No air pocket you cannot leave. notes:
- [ ] **Swim between her and the pier, and between her stern and the quay** → room to pass, a way out at both ends. notes:
- [ ] **Two seats: one aboard, one on the quay** → each sees the other standing at the right height on deck. notes:
- [ ] **Look at her stern from the quay** → her name reads ABSTENTION, seven windows, two of them boarded. notes:
- [ ] **At dusk and at dawn** → her windows and the two stern lanterns light and go dark with the town's. notes:
- [ ] **Frame rate on the quay looking at her** → about what it was. notes:

## 6 — Regression
- [ ] **Swim the bay, take a fall, ride the current of a river** → as before. notes:
- [ ] **Trade, group, quest turn-in** → as before. notes:
- [ ] **The journal across the sitting** → no `panic`, no ERROR, no `slope_refusals` storm at the town's stairs. notes:
