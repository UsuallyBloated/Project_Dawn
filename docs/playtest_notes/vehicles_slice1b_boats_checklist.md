# Vehicles, Slice 1b (Boats) Playtest Checklist — 2026-12-15

Boats (docs/design/vehicles.md, "As built: slice 1b"). A rowboat is a vehicle like the griffon:
a server entity summoned by a deed, steered by whoever sits at its helm. It lies only on water
deep and gentle enough to float all of it, the river carries it, and everyone who leaves it
goes into the water where it lay. **Shipped 2026-12-25: runs on the R720 once it is redeployed at server `d6296e2` (boot line `min_client=0.12.0`, `vehicle table kinds=5`) with the `4aa36ce` zip** (wire `PD_W0036`; a dev box needs the server from `F:\Projects\server` and the client from `F:\Projects\Project_Dawn`). Two seats (A owns the boat, B is the
other player) from section 4 on. Run `vehicles_slice1a_checklist.md` first if it has not been
run: this sheet assumes seats work. *(Places rewritten 2026-12-22 for the valley: the rivers,
meres and bridges this sheet first named went with the old map.)*

| Vehicle | Deed | Sold by | Speed | Seats | Waits empty |
|---|---|---|---|---|---|
| Rowboat | Rowboat Oar (free for now) | Elara | 6 m/s, turns 2 rad/s | 6 (the stern one is the helm) | 5 minutes |

Keys at the helm: W A S D row where your character faces (hold right-click and drag to turn);
Space and Shift do nothing (a boat has no up). The sit key and `/disembark` climb out, into the
water. Right-click a boat, or `/board`, to take a seat, from the bank or from the water.

**Where the water is** (`/loc` reads north, west, height; a minus is south or east):

| Water | `/loc` near | What a rowboat can do there |
|---|---|---|
| Coldrun's harbour | -809, 850 (the quay's edge, below the counting house) | Still, sheltered water between the quay, the piers and the mole. The oar works from the quay's edge, from a pier and from the mole. |
| The Sundered Bay | -900, 850 (straight out of the harbour) | Open sea, still, out to the edge of the world. |
| The Coldrun, its lower reach | mouth at -914, 690, just east of the harbour; the Lantern Road comes to it at -780, 490 | Rowed 1.4 km upstream from the sea, over the ford at the Sounding, to the foot of the lower rapid at 178, 178. Current 0.5 to 0.8 m/s, toward the sea. |
| The Coldrun, its middle reach | 413, 188 (above the lower rapid) | Rowed 500 m between the two rapids. |
| The tarns | Swallow Hole 167, -585; the Inkpot 933, 471; the Shiver 709, 1240; Blind Water -184, -1370; Linnet Tarn -1545, 269 | Small still lakes, 60 to 90 m across. |

`godot --headless --path . -s tools/survey_boat_water.gd` prints every stretch a rowboat floats
on and what stops it elsewhere.

Server log anchors: `vehicle summoned`, `vehicle boarded`, `vehicle left`, `vehicle ended`
(with `why`: PutAway, DeedLost, OwnerGone, Idle). An error line `aboard a vehicle that does not
hold them; set down` should never appear. Lines the player is told come on the System channel.

## Setup
- [ ] The R720 redeployed at server `d6296e2`; the boot line shows `build="d6296e2" min_client=0.12.0 dev_cmds=false` and `vehicle table kinds=5` → expected: no error. notes:
- [ ] Two clients from the `4aa36ce` zip, both in the world near the town → expected: each sees the other. notes:
- [ ] A has a Rowboat Oar (buy it from Elara for 6 silver, or GM `/give`); B has a Griffon Feather → expected: in the bags. notes:

> **Known gotcha:** a boat is launched only from the water's edge or from in the water. A
> few metres back from the bank the oar says there is no water, which is the rule, not a bug.
> And the boats moored about the harbour are scenery: they stop you and carry nobody. Somebody's
> own has a lantern on a pole at its stern.

## 1 — Launching
- [ ] **In the market, A right-clicks the oar** → expected: "There is no water here to float your Rowboat. Stand at the water's edge."; no boat; the oar stays in the bag. notes:
- [ ] **Hover the oar (tooltip)** → expected: it says to right-click at the water's edge or while swimming, six seats, climb in with a right-click or /board, stops at rapids, /disembark climbs out into the water, right-click again to put it away. notes:
- [ ] **A goes down to the quay, stands at its edge over the water (about -809, 850) and right-clicks the oar** → expected: "You take the helm of your Rowboat. Use the Rowboat Oar again to put it away, or /disembark to climb out."; a rowboat on the water within a few metres, A seated in the stern; the HUD reads "At the helm of the Rowboat". notes:
- [ ] **Look at the boat** → expected: the painted blue and white boat that is moored about the harbour, with a lantern on a pole at its stern; it sits in the water (the hull's bottom under the surface, the benches above it), level, not hovering over the water and not sunk to the bed. notes:
- [ ] **Look at it again after dark (or after the lamps in town have lit)** → expected: its lantern is lit and lights the stern and the water round it; out again by day. notes:
- [ ] **Right-click the oar again** → expected: "You put your Rowboat away."; the boat is gone and A is in the water where it lay, swimming (or standing where it is shallow), unhurt. notes:
- [ ] **Swimming in the harbour, wait 2 s, right-click the oar** → expected: the boat comes up round A, who is seated at its helm. notes:
- [ ] **On the harbour's bed, right-click the oar** → expected: the boat comes up at the surface and seats A at its helm (the bed is within its reach). notes:
- [ ] **Swim out past the mole, dive more than 5 m under and right-click the oar there** → expected: "Come up to the surface first."; no boat. notes:
- [ ] **Put it away, and right-click the oar again at once** → expected: "You must wait a moment." notes:
- [ ] **Get hit by a mob (or swing at one) and use the oar within 10 s** → expected: "You cannot board in the middle of a fight." notes:
- [ ] **With the boat out, right-click the oar from the quay (not aboard)** → expected: "You put your Rowboat away." from wherever A stands. notes:

## 2 — Rowing
- [ ] **At the helm in the harbour, hold W** → expected: the boat moves the way A faces at about a run and a fifth (6 m/s); the oars sweep; turning the camera (right-drag) turns the boat after it, not at once (2 rad/s). notes:
- [ ] **Hold Space, then Shift** → expected: nothing; the boat neither rises nor sinks. notes:
- [ ] **Let go of every key in the harbour** → expected: the boat stops where it is; the oars rest. notes:
- [ ] **Row straight at the beach outside the walls** → expected: the boat stops in the shallows with water under all of it; it never rides up the shore and never grounds; pulling away again works at once. notes:
- [ ] **Row at the shore at a slant** → expected: the boat slides along it rather than stopping dead. notes:
- [ ] **Row at a pier, at the mole and at the merchant ship's side** → expected: stopped at each where you see it; no passing under a pier (its deck is lower than a rowed boat is tall), nobody aboard pushed through a deck. notes:
- [ ] **Row for a minute, turning and stopping** → expected: smooth for A; no jerks back and no swinging of the bow when a turn starts (the console shows no reconcile warnings). notes:
- [ ] **Row out past the end of the mole and across the bay, as far as you like** → expected: one unbroken run; the water's surface stays at the hull's waterline; nobody tires (swimmers do not either). notes:
- [ ] **Row on to the edge of the world** → expected: the boat is held there with all of it on the water; turning back works at once. notes:

## 3 — The river
- [ ] **From the harbour, row east along the shore into the river's mouth (about -914, 690)** → expected: you row from the sea into the river without a hop. notes:
- [ ] **On the river, at the helm, touch no key** → expected: it carries the boat toward the sea at about half a metre a second; the oars rest. notes:
- [ ] **Row upstream** → expected: slower over the ground than downstream, but steady headway; the boat rises with the river. notes:
- [ ] **Row up the river to the ford at the Sounding (about 49, 170)** → expected: down the middle, the boat passes where people wade; it does not ground. notes:
- [ ] **Row on to the foot of the rapid (about 178, 178)** → expected: the boat stops there and goes no further however long W is held; it turns and rows back down freely. notes:
- [ ] **Put the boat away there, walk round the rapid, launch again above it (about 413, 188)** → expected: works; this is how a boat is carried round a rapid. notes:

## 4 — Passengers (two seats)
- [ ] **A's boat lies by the quay (or a river bank); B stands at the edge within a few metres and right-clicks it** → expected: "You board the Rowboat."; B sits on a bench, not at the helm. notes:
- [ ] **B swims to the boat out on the water and right-clicks it (or `/board`)** → expected: B climbs in from the water. notes:
- [ ] **B dives beside the boat until the air runs out and the drowning hits begin, comes up and right-clicks the boat at once** → expected: B climbs in: drowning is no fight, so a swimmer out of air is not refused the boat beside them. notes:
- [ ] **B, swimming beside the boat, right-clicks their Griffon Feather** → expected: "You cannot board from the water."; no griffon. notes:
- [ ] **B, aboard, presses W A S D and Space** → expected: nothing moves; only A steers. notes:
- [ ] **A rows with B aboard** → expected: B rides in their seat on both screens, turning with the boat; neither body lags behind or stands in the water. notes:
- [ ] **B types `/seat 6`, then `/seat helm` (A still at the helm)** → expected: B moves to the bow seat (inside 2 s of boarding, "You must wait a moment."); the helm is refused while A has it: "That seat is taken." notes:
- [ ] **B presses the sit key (or `/disembark`) out on the deep water** → expected: "You climb out into the water."; B is afloat beside where the boat lies, unhurt; A's boat stays. notes:
- [ ] **B climbs out where the boat lies against the bank** → expected: B is put in the water under the boat, not on the bank (wade ashore from there). notes:
- [ ] **A gets off; B, alone aboard, moves to the helm (`/seat helm`) and rows** → expected: B rows A's boat (anyone aboard may take a free helm). notes:
- [ ] **A, on the bank, right-clicks the oar while B rows** → expected: "You put your Rowboat away."; B is told "The Rowboat is put away, and you are set down." and is in the water where the boat lay, unhurt. notes:

## 5 — Ending
- [ ] **A at the helm with B aboard: A closes the game window (X)** → expected: B stays aboard a boat that no longer moves by oar (on the river it drifts with the current) for about 40 s (10 s for the server to notice the dropped link, then the 30 s every unclean exit lingers; a login by A before then is refused), then the boat goes, B is told "The Rowboat's owner has left, and you are set down." and is in the water where the boat was, unhurt. notes:
- [ ] **A logs back in** → expected: A is in the water where the boat was when it went (or standing in the shallows), afloat, not on the bank and not on the bed of deep water; no boat. notes:
- [ ] **A and B both climb out and leave the boat in the harbour; wait 5 minutes** → expected: the boat goes by itself; A's oar is still in the bag. notes:
- [ ] **A leaves the boat empty on the river for a minute** → expected: it lies where it was left; the river does not carry an empty boat. notes:
- [ ] **A at the helm drags the oar to the trash out on the water (B aboard)** → expected: the boat goes; A is told "Your Rowboat is gone." and B "The Rowboat is gone, and you are set down."; both are in the water where it lay, unhurt: no fall, no "You hit the ground hard". (Dropping the oar on the ground is refused from a seat.) notes:
- [ ] **A at the helm types `/camp`, touches nothing for 30 s** → expected: A leaves the world (on the river the boat goes on drifting meanwhile; a key that rows ends the camp); logging back in, A is in the water where the boat was. notes:

## 6 — Nothing is gained from a boat
- [ ] **Row past a mob standing at the water's edge** → expected: it does not notice anyone aboard. notes:
- [ ] **A aboard targets a mob on the bank and attacks, casts, uses a skill** → expected: all refused. The line "You cannot do that while aboard." is said once a ride for a swing, a cast, a skill and `/pet attack` together: the first says it, the rest are refused without a line. notes:
- [ ] **B on the bank (PvP on for both) attacks A aboard** → expected: refused; nothing lands on anyone in a seat. notes:
- [ ] **A is chased by a mob to the water's edge and uses the oar** → expected: refused (a fight); wading in and swimming is the only way onto the water, and the mob follows to the shallows as before. notes:
- [ ] **A sends a pet at a mob on the bank and uses the oar (or right-clicks the boat) while they fight; again when the mob is dead** → expected: first "You cannot board in the middle of a fight.": the mob holds the pet's blows against A too; then A boards, and the pet stands down. notes:
- [ ] **A aboard right-clicks a loot bag (or A's own corpse) on the bank within reach and takes something; drops an item; casts Bind Affinity** → expected: the loot window opens, and taking anything from it is refused ("You cannot do that while aboard."); the drop is refused with the same line; the cast is refused as every cast is. notes:

## 7 — What the others see
- [ ] **B watches A row from the bank** → expected: the boat moves smoothly; its oars sweep while it moves and rest when it stops or only drifts; A is seated in the stern. notes:
- [ ] **B walks away out of view and back** → expected: the boat and everyone aboard are drawn again together, in their seats. notes:
- [ ] **A third client logs in near a boat with two aboard** → expected: it sees the boat, then both riders in their seats, not standing on the water. notes:
- [ ] **B swims under and around the boat** → expected: B passes through it (a boat is not solid to anyone outside it); no pushing, no standing on it. notes:

## 8 — Regression
- [ ] **A flies the griffon: take off, turn sharply left and right, stop, land** → expected: as before; no swing or snap of the heading when a turn starts (the helm's heading prediction changed for every vehicle in this build). notes:
- [ ] **B rides the gyrocopter's passenger seat while A flies** → expected: as before. notes:
- [ ] **Swim the harbour and down the river with no boat** → expected: as before: carried by the current, air only when under, no change in speed. notes:
- [ ] **Walk the piers and wade the ford at the Sounding** → expected: as before. notes:
- [ ] **Journal (server log) after the sitting** → expected: no `error` line; `vehicle ended` for each boat with the `why` that fits. notes:

## Notes / observations
-
