# Cliffs, Large Rocks and Swimming Playtest Checklist — 2026-12-01

The north-east meadows gain broken ground (the Long Scar, Watch Rock, the Meadow Tor and the
crags along them) and the zone's first water (Scar Tarn), and bodies swim: slice 1 of
`docs/design/water_and_swimming.md`. There is no air yet, so nobody drowns.

**Build prerequisite: both sides together.** A zip built from `feat/terrain-sample` after its
merge, and the R720 redeployed from the same branch. The boot line must name the new ground
and rocks (`terrain=... hash 760eb831ad54`, `obstacles=45547 prisms (30553 walk, 32921 sight),
hash e0070624c2e7`), the raised minimum client, and a `still water waters=1 (Scar Tarn)` line
follows it. A GM account helps (flight gets you there; `/loc` reads north, west, height).

| Place | Where (`/loc`: north, west) | What it is |
|---|---|---|
| Scar Tarn | 478, -890 | a lake 150 m across, 6 m deep in the middle |
| The Long Scar | 548 to 572, -640 to -1100 | a cliff 21 to 31 m high facing south over the tarn |
| Watch Rock | 330, -600 | a butte 22 m high; its ramp is on the north-east side |
| The Meadow Tor | 450, -720 | five crags standing together |

Tip: the journal has a `fall damage` line for every landing that hurt. Swimming writes
nothing; "it did not work" is best reported with `/loc` and what you saw.

## 1 — The ground and the rocks

- [ ] **Walk from the town to Scar Tarn** → the Scar is seen from well off as a rock face; the tarn lies under it. notes:
- [ ] **Walk into the Scar's face from below, in three places** → it cannot be climbed; the body stops at its foot. notes:
- [ ] **Walk round either end of the Scar and up onto its top** → the ends fade into banks that are walked up; the top slopes gently away north. notes:
- [ ] **Walk up Watch Rock's ramp (north-east side) and stand on top** → the ramp is walked; the other sides cannot be climbed. notes:
- [ ] **Walk into six of the large crags** (the Scar's foot, the tor, round Watch Rock) → each stops the body; the body slides round it; none can be stood on. notes:
- [ ] **Cast at a target with a crag between you, then step clear and cast again** → refused with the sight line behind the crag, lands in the clear. notes:
- [ ] **Step off the Scar's lip onto dry ground (not over the tarn)** → "You hit the ground hard for N damage." with N by the height (about 49 for 20 m, 118 for 30 m). notes:
- [ ] **Stand with the camera's back to a large crag** → the camera comes in at the rock and does not look through it. notes:

## 2 — Into the water

- [ ] **Walk into the tarn from the south shore** → the first metres are waded at walking speed; then the body floats, head out, and moves at about a third of running speed. notes:
- [ ] **Stand still afloat for ten seconds** → the body neither sinks nor drifts. notes:
- [ ] **Look down and swim forward** → the body dives; the screen is washed blue-green under the surface; it stops at the bed and cannot go under it. notes:
- [ ] **Hold Space under water** → the body rises to the surface and no higher. notes:
- [ ] **Look level and swim forward under water** → it stays at its depth. notes:
- [ ] **Swim to the foot of the Scar where it meets the water** → the cliff cannot be climbed from the water. notes:
- [ ] **Swim to the south shore and keep going** → the body walks out up the bank and runs at full speed again. notes:
- [ ] **Try to sit while afloat (the sit key), and `/camp`** → "You cannot sit while swimming."; no camp begins. notes:
- [ ] **Cast a spell on yourself while afloat and still; swing at nothing; open the inventory** → all work as on land. notes:

## 3 — Falls and water

- [ ] **Walk off the Scar's lip over the deep part of the tarn** → no damage and no "hit the ground" line; the body is afloat. notes:
- [ ] **GM: Fling 20 m while afloat in the middle** → the body comes back down into the water unhurt. notes:
- [ ] **GM: Fling 20 m while standing in the shallows at the shore** (water to the knees) → the landing costs its height (49): shallow water catches nothing. notes:

## 4 — Creatures and the shore

- [ ] **Get a mob chasing you, run into the tarn and swim out 10 m** → the mob wades in and stops where the water deepens; it does not swim. notes:
- [ ] **From the water, hit that mob with a spell or an arrow after it has stood a second or two** → "Your target is evading." or an Evade; it takes no damage. notes:
- [ ] **Stay afloat ten seconds more** → the mob gives up and walks home. notes:
- [ ] **Swim back to the shore beside a mob** → it attacks as soon as it can reach you. notes:
- [ ] **A pet class: swim across the tarn with the pet following** → the pet swims with you at the surface; it does not stay on the shore and does not walk the bed. notes:
- [ ] **Watch the tarn for five minutes from the Scar's top** → no wolf, rat, snake or bear walks through the water. notes:

## 5 — A second seat (optional)

- [ ] **One player swims and dives while the other watches from the shore** → the swimmer is seen riding at the surface and going under; no jitter, no body walking the bed. notes:
- [ ] **Both swim; one casts a heal on the other** → it lands. notes:

## 6 — Leaving and coming back

- [ ] **Close the game window while afloat; log back in after a minute** → the character is in the tarn where it was (it may come back on the bed and swims up from there). notes:
- [ ] **Die on the shore, respawn, and loot the corpse** → as before. notes:
- [ ] **The journal for the sitting** → no error, no panic; `slope_refusals` only from the minutes spent at the cliffs. notes:

## Notes / observations
-
