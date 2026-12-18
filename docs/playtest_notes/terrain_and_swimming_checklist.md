# Cliffs, Large Rocks and Swimming Playtest Checklist — 2026-12-01

> **Triage 2026-12-12 (the door plan).** 2 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag TS.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

The zone gains broken ground: cliffs of 18 to 31 m (the Long Scar, the Giant's Steps, the
Barrow Scar, the Sour Shelf, the Greywood Stair), three flat-topped rocks with a way up (Watch
Rock, the Anvil, the Crow's Stack), and 199 large rocks along their feet, in tors across the
open country, at the pass and at the three road doors. The north-east meadows hold the zone's
first water (Scar Tarn), and bodies swim: slice 1 of `docs/design/water_and_swimming.md`.
There is no air yet, so nobody drowns.

**Build prerequisite: both sides together.** A zip built from the branch carrying this work
after its merge, and the R720 redeployed from the same branch. The boot line must name the
ground and rocks the branch's tip exports (on 2026-12-09, with the river: `terrain=... hash
f38b0f870655`, `obstacles=44720 prisms (30468 walk, 32094 sight), hash c10b33f44688`; the
first sitting of 2026-12-01 had `aa24e556d127` and `9e5b8d857cba`), the raised minimum client,
and a `water waters=2 (Scar Tarn, Coldrun Mere) rivers=1 (the Coldrun)` line follows it. A GM account helps (flight gets you there; `/loc` reads north, west, height).

| Place | Where (`/loc`: north, west) | What it is |
|---|---|---|
| Scar Tarn | 478, -890 | a lake 150 m across, 6 m deep in the middle |
| The Coldrun | 590, -1530 (spring) to 718, -1180 (mouth) | a river 24 m wide with a current, a ford at 698, -1335 and a chute at 704, -1213 |
| Coldrun Mere | 732, -1160 | the pool the Coldrun runs into, 4 m deep, against the ridge's foot |
| The Long Scar | 548 to 572, -640 to -1100 | a cliff 21 to 31 m high facing south over the tarn |
| Watch Rock | 330, -600 | a butte 22 m high; its ramp is on the north-east side |
| The Meadow Tor | 450, -720 | five crags standing together |
| The Giant's Steps | 420 to 680, 850 to 1180 | two cliffs one behind the other, 18 to 26 m, facing south-west over the barrow track |
| The Anvil | -520, 830 | a mesa 25 m high; its ramp is on the south-west side |
| The Barrow Scar | -330 to -650, 1190 | a cliff 20 to 28 m facing east, south of the bone fields |
| The Sour Shelf | -860, -330 to -760 | a cliff 18 to 24 m facing north towards the Festering Mound |
| The Greywood Stair | 1215 to 1330, 690 to 1090 | a cliff 19 to 27 m in the western wood, facing south-east |
| The Crow's Stack | 1270, -800 | a rock 28 m high in the eastern wood; its ramp is on the north side |
| The Teeth | -1135, -10 | standing stones either side of the south road at the vale's mouth |
| The Crown | 330, 1600 | four rocks on the western hills' skyline, the spire about 30 m |
| Near the town | 315, -255; -430, 255; 250, 440 | the Sheepstones, the Boar Stones, the Old Men |

Tip: the journal has a `fall damage` line for every landing that hurt. Swimming writes
nothing; "it did not work" is best reported with `/loc` and what you saw.

## 1 — The ground and the rocks

- [ ] **Walk from the town to Scar Tarn** → the Scar is seen from well off as a rock face; the tarn lies under it. notes:
- [ ] **Walk into the Scar's face from below, in three places** → it cannot be climbed; the body stops at its foot. notes:
- [ ] **Walk round either end of the Scar and up onto its top** → the ends fade into banks that are walked up; the top slopes gently away north. notes:
- [ ] **Walk up Watch Rock's ramp (north-east side) and stand on top** → the ramp is walked; the other sides cannot be climbed. notes:
- [-] **Walk into six of the large crags** (the Scar's foot, the tor, round Watch Rock) → each stops the body; the body slides round it; none can be stood on. notes: triage 2026-12-12: SUPERSEDED, a crag is stood on since 2026-12-11; walking into crags and sliding round them is in the door master sheet's E5 and E6 rows.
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
- [ ] **Sit while afloat (the sit key), wait, then `/camp`** → you sit and stay where you are, afloat (others see you treading water); `/camp` begins its countdown; a movement key stands you and ends it (sitting in water allowed since 2026-12-17). notes:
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
- [-] **Die on the shore, respawn, and loot the corpse** → as before. notes: triage 2026-12-12: COVERED, every death and corpse run since.
- [ ] **The journal for the sitting** → no error, no panic; `slope_refusals` only from the minutes spent at the cliffs. notes:

## 7 — The rest of the zone

- [ ] **Walk the barrow track west from the town** → the Giant's Steps are seen to the north as two cliffs, one behind the other. notes:
- [ ] **Walk into the lower step's face; go round its east end onto its top; then try the upper step** → neither face is climbed; each end is a bank that is walked up; the top of the lower step falls back to the meadow before the upper one rises. notes:
- [ ] **Walk round the Anvil, then up its ramp (south-west side)** → only the ramp is climbed; the top is level and about 100 m across. notes:
- [ ] **Walk to the Barrow Scar from the plain, up one end, and step off its lip** → the cliff faces east and is not climbed from below; the landing costs its height (38 for 18 m, 79 for 25 m, 118 for 30 m). notes:
- [ ] **Walk to the Sour Shelf from the Festering Mound** → a cliff across the south, not climbed from the north side. notes:
- [ ] **In the Greywood: find the Stair west of the crypt and the Crow's Stack east of the road; climb the Stack's ramp (north side)** → the Stair is a cliff among the trees; from the Stack's top the wood and the ridge are seen over the pines. notes:
- [ ] **Walk the south road to the war camp's vale** → standing stones either side of the road at the vale's mouth; none on the road. notes:
- [ ] **Walk a ring 150 to 450 m round the town** → rocks (the Sheepstones, the Boar Stones, the Old Men) and no cliff: nothing a new character can fall from. notes:
- [ ] **Walk each road to its end, and the north road through the pass** → rocks stand at the feet of the cliffs, beside the pass's two mouths and beside the three doors; no rock stands on a road, and the pass's floor is clear. notes:
- [ ] **Look at ten large rocks in the Greywood and along the ridge's north foot** → no tree, bush or grass grows through a rock. notes:
- [ ] **Stand on a cliff's top (walk up its end) with a mob at its foot below you, and hit it** → after a second it evades and takes no damage; after eight it walks home. notes:
- [ ] **Pull a mob so that a tor is between you and it** → it comes round the rock (it may slide along it first) and reaches you; it is not left standing for good. notes:
- [ ] **The journal's `world health` lines for the sitting** → `over_budget=0`; the worst tick no worse than before the rocks (the last reading was 13 ms). notes:

## 8 — The mountains' foot (2026-12-09)

The cliff that closes the zone now varies from about 30 to 85 m, with buttresses on top, scree
aprons up to 20 m in some stretches, and clusters of large crags all along its foot (546 rocks).

- [ ] **Walk along the foot in the east arm, the war camp's vale and under the barrow hills** → the cliff rises and falls, crags stand at its foot in clusters, and it no longer reads as one even wall. notes:
- [ ] **Walk up a scree apron to the cliff** → the slope is walkable, the cliff above it is not; nothing lets you climb out. notes:
- [ ] **Try to climb out over a crag or a buttress anywhere** → never; a crag stops a body and is never stood on, and the cliff above refuses the step. notes:
- [ ] **Walk to each of the three doors** → the ground by the doors is as before (no scree, no crags within about 90 m). notes:
- [ ] **Look at the crags from the side, on scree** → none hangs in the air on its downhill side. notes:
- [ ] **Walk the foot of the Wraith Gate cliff, north to south, and look up at it from the east road** → clusters of tall crags (two to three times the usual size) stand out from the 60 m wall along its length, with a few on the lip; the wall no longer reads as flat facets. notes:
- [ ] **Walk between those crags and the cliff** → there is room to pass behind most of them; nowhere you can get in and not get out. notes:

## 9 — The Coldrun, a river with a current (2026-12-09)

The Coldrun runs from a spring at the eastern range's foot, north-east of Scar Tarn, about 390 m
north-west to Coldrun Mere at the ridge's foot: its middle is near `/loc` 693, -1365 (north,
west), the ford near 698, -1335, the chute just before the mere near 704, -1213. Its current
carries a swimmer downstream at about 0.8 to 1.2 m/s mid-stream, less near the banks.

- [ ] **Look at the river from its bank** → the water runs between banks from the foot of the cliff to the mere; its ripples drift downstream; no surface hangs in the air past a bank. notes:
- [ ] **Swim into the middle and let go of every key** → you are carried downstream, steadily, toward the mere; not across. notes:
- [ ] **Swim upstream with a new character (no Swimming skill)** → slow, but you make headway; nowhere in the river holds you in place. notes:
- [ ] **Swim straight across** → you reach the far bank a little downstream of where you started. notes:
- [ ] **Swim downstream as fast as you can** → never faster than running on the bank beside it. notes:
- [ ] **Walk across at the ford** → wading, not swimming; the current does not push you; a wandering animal can cross there too. notes:
- [ ] **Drift down the chute into the mere** → you ride down it into the mere's deep water at no cost; in the mere the push stops. notes:
- [ ] **Try to swim back up the chute** → slow (the current is fastest there), but you make headway and come out into the river above it. notes:
- [ ] **Float in the current for a minute with no keys, then swim a minute** → no Swimming skill-up from the drifting; skill-ups from swimming as before. notes:
- [ ] **(Two seats) Watch a partner drift** → they are drawn swimming and carried smoothly, no jumps. notes:
- [ ] **Log out while drifting, log back in** → you come back where the river had carried you (a dropped link drifts on for its 30 s, as a body in a fall does). notes:
- [ ] **Stand on the bank where the chute lands in its pool, by day** → white water in broken streaks across the pool's head, drifting down the current, fading a stride or two up the chute and over the pool's length; no hard square edge anywhere in it. notes:
- [ ] **Walk to where the Coldrun meets Coldrun Mere, then look over Scar Tarn and the mere's far side** → lighter, sparser foam at the mouth; none at all on either lake away from the mouth or in the calm river upstream. notes:
- [ ] **Come back to the chute at night** → the foam is dim and pale like the moonlit rocks beside it; it does not glow. notes:

## Notes / observations
-
