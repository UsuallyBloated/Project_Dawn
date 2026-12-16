# Vehicles, Slice 1b (Boats) Playtest Checklist — 2026-12-15

Boats (docs/design/vehicles.md, "As built: slice 1b"). A rowboat is a vehicle like the griffon:
a server entity summoned by a deed, steered by whoever sits at its helm. It lies only on water
deep and gentle enough to float all of it, the river carries it, and everyone who leaves it
goes into the water where it lay. **Needs both sides from `feat/player-flight`:** the server
built and running from `F:\Projects\server-flight` (wire `PD_W0034`), and the client run from
`F:\Projects\Project_Dawn-flight` (or an export of it). Two seats (A owns the boat, B is the
other player) from section 4 on. Run `vehicles_slice1a_checklist.md` first if it has not been
run: this sheet assumes seats work.

| Vehicle | Deed | Sold by | Speed | Seats | Waits empty |
|---|---|---|---|---|---|
| Rowboat | Rowboat Oar (600 c) | Elara | 6 m/s, turns 2 rad/s | 6 (the stern one is the helm) | 5 minutes |

Keys at the helm: W A S D row where your character faces (hold right-click and drag to turn);
Space and Shift do nothing (a boat has no up). The sit key and `/disembark` climb out, into the
water. Right-click a boat, or `/board`, to take a seat, from the bank or from the water.

**Where the water is** (`/loc` reads north, west, height; a minus is south or east):

| Water | `/loc` near | What a rowboat can do there |
|---|---|---|
| The Lower Coldrun, west of the town | 0, 125 (out the west gate, 75 m on) | Rows the whole river, north to the Meeting Pool and south to the Town Mere, but for the Barrow Bridge at -21, 125, which it does not fit under. Current 0.5 m/s, southward. |
| The Town Mere | -275, 110 | Open still water, about 90 m across. |
| The Meeting Pool | 350, 60 | Still water where three rivers meet. North of it the Coldrun is rapids after 30 m; east of it the Tarnrun is rowed 140 m to the Tarn Bridge at 340, -85, which stops a boat. |
| Scar Tarn | 478, -890 | Open still water under the Long Scar. |
| Coldrun Mere | 732, -1160 | The small mere the Eastrun runs into. |

`godot --headless --path . -s tools/survey_boat_water.gd` prints every stretch a rowboat floats
on and what stops it elsewhere.

Server log anchors: `vehicle summoned`, `vehicle boarded`, `vehicle left`, `vehicle ended`
(with `why`: PutAway, DeedLost, OwnerGone, Idle). An error line `aboard a vehicle that does not
hold them; set down` should never appear. Lines the player is told come on the System channel.

## Setup
- [ ] Server running from `server-flight`; the boot line shows the build's sha and `dev_cmds` as you mean it → expected: no error. notes:
- [ ] Two clients from `Project_Dawn-flight` (or its export), both in the world near the town → expected: each sees the other. notes:
- [ ] A has a Rowboat Oar (buy it from Elara for 6 silver, or GM `/give`); B has a Griffon Feather → expected: in the bags. notes:

> **Known gotcha:** a boat is launched only from the water's edge or from in the water. A
> few metres back from the bank the oar says there is no water, which is the rule, not a bug.

## 1 — Launching
- [ ] **In the town square, A right-clicks the oar** → expected: "There is no water here to float your Rowboat. Stand at the water's edge."; no boat; the oar stays in the bag. notes:
- [ ] **Hover the oar (tooltip)** → expected: it says to right-click at the water's edge or while swimming, six seats, climb in with a right-click or /board, stops at rapids, /disembark climbs out into the water, right-click again to put it away. notes:
- [ ] **A walks out the west gate to the Lower Coldrun, a little south of the Barrow Bridge, stands at the water's edge and right-clicks the oar** → expected: "You take the helm of your Rowboat. Use the Rowboat Oar again to put it away, or /disembark to climb out."; a rowboat on the water within a few metres, A seated in the stern; the HUD reads "At the helm of the Rowboat". notes:
- [ ] **Look at the boat** → expected: it sits in the water (the hull's bottom under the surface, the benches above it), level, not hovering over the water and not sunk to the bed. notes:
- [ ] **Right-click the oar again** → expected: "You put your Rowboat away."; the boat is gone and A is in the water where it lay, swimming (or standing where it is shallow), unhurt. notes:
- [ ] **Swimming in the river, wait 2 s, right-click the oar** → expected: the boat comes up round A, who is seated at its helm. notes:
- [ ] **Put it away, and right-click the oar again at once** → expected: "You must wait a moment." notes:
- [ ] **Get hit by a mob (or swing at one) and use the oar within 10 s** → expected: "You cannot board in the middle of a fight." notes:
- [ ] **With the boat out, right-click the oar from the bank (not aboard)** → expected: "You put your Rowboat away." from wherever A stands. notes:

## 2 — Rowing
- [ ] **At the helm on the Town Mere, hold W** → expected: the boat moves the way A faces at about a run and a fifth (6 m/s); the oars sweep; turning the camera (right-drag) turns the boat after it, not at once (2 rad/s). notes:
- [ ] **Hold Space, then Shift** → expected: nothing; the boat neither rises nor sinks. notes:
- [ ] **Let go of every key on the mere** → expected: the boat stops where it is; the oars rest. notes:
- [ ] **Row straight at the bank** → expected: the boat stops in the shallows with water under all of it; it never rides up the bank and never grounds; pulling away again works at once. notes:
- [ ] **Row at the bank at a slant** → expected: the boat slides along the bank rather than stopping dead. notes:
- [ ] **Row for a minute, turning and stopping** → expected: smooth for A; no jerks back and no swinging of the bow when a turn starts (the console shows no reconcile warnings). notes:
- [ ] **A long row from the bridge down to the Town Mere (250 m)** → expected: the boat rides down the gentle fall near the mere without a hop; A stays seated; the water's surface stays at the hull's waterline. notes:

## 3 — The river
- [ ] **On the Lower Coldrun, at the helm, touch no key** → expected: the river carries the boat south at about half a metre a second; the oars rest. notes:
- [ ] **Row upstream (north)** → expected: slower over the ground than downstream, but steady headway. notes:
- [ ] **Row north from the Meeting Pool up the Coldrun** → expected: after about 30 m the boat stops at the foot of the rapids and goes no further however long W is held; it turns and rows back down freely. notes:
- [ ] **Row north on the Lower Coldrun to the Barrow Bridge (-21, 125)** → expected: the boat stops at the bridge (the timber is lower than the boat is tall, and a pier stands in the stream); it does not pass under, and nobody aboard is pushed through the deck. notes:
- [ ] **Put the boat away at the bridge, swim under it, launch again on the far side** → expected: works; this is how a boat is carried round a bridge or a rapid. notes:
- [ ] **(Optional) Row east from the Meeting Pool up the Tarnrun to the Tarn Bridge (340, -85)** → expected: stopped at the bridge the same way. notes:

## 4 — Passengers (two seats)
- [ ] **A's boat lies by the bank; B stands on the bank within a few metres and right-clicks it** → expected: "You board the Rowboat."; B sits on a bench, not at the helm. notes:
- [ ] **B swims to the boat out on the water and right-clicks it (or `/board`)** → expected: B climbs in from the water. notes:
- [ ] **B, swimming beside the boat, right-clicks their Griffon Feather** → expected: "You cannot board from the water."; no griffon. notes:
- [ ] **B, aboard, presses W A S D and Space** → expected: nothing moves; only A steers. notes:
- [ ] **A rows with B aboard** → expected: B rides in their seat on both screens, turning with the boat; neither body lags behind or stands in the water. notes:
- [ ] **B types `/seat 6`, then `/seat helm` (A still at the helm)** → expected: B moves to the bow seat (inside 2 s of boarding, "You must wait a moment."); the helm is refused while A has it: "That seat is taken." notes:
- [ ] **B presses the sit key (or `/disembark`) out on the deep water** → expected: "You climb out into the water."; B is afloat beside where the boat lies, unhurt; A's boat stays. notes:
- [ ] **B climbs out where the boat lies against the bank** → expected: B is put in the water under the boat, not on the bank (wade ashore from there). notes:
- [ ] **A gets off; B, alone aboard, moves to the helm (`/seat helm`) and rows** → expected: B rows A's boat (anyone aboard may take a free helm). notes:
- [ ] **A, on the bank, right-clicks the oar while B rows** → expected: "You put your Rowboat away."; B is told "The Rowboat is put away, and you are set down." and is in the water where the boat lay, unhurt. notes:

## 5 — Ending
- [ ] **A at the helm with B aboard: A closes the game window (X)** → expected: B stays aboard a boat that no longer moves by oar (on the river it drifts with the current) for about 30 s, then the boat goes, B is told "The Rowboat's owner has left, and you are set down." and is in the water where the boat was, unhurt. notes:
- [ ] **A logs back in** → expected: A is in the water where the boat was when it went (or standing in the shallows), afloat, not on the bank and not on the bed of deep water; no boat. notes:
- [ ] **A and B both climb out and leave the boat on the mere; wait 5 minutes** → expected: the boat goes by itself; A's oar is still in the bag. notes:
- [ ] **A leaves the boat empty on the Lower Coldrun for a minute** → expected: it lies where it was left; the river does not carry an empty boat. notes:
- [ ] **A at the helm drags the oar to the trash out on the water (B aboard)** → expected: the boat goes; A is told "Your Rowboat is gone." and B "The Rowboat is gone, and you are set down."; both are in the water where it lay, unhurt: no fall, no "You hit the ground hard". (Dropping the oar on the ground is refused from a seat.) notes:
- [ ] **A at the helm types `/camp`, touches nothing for 30 s** → expected: A leaves the world (on the river the boat goes on drifting meanwhile; a key that rows ends the camp); logging back in, A is in the water where the boat was. notes:

## 6 — Nothing is gained from a boat
- [ ] **Row past a mob standing at the water's edge** → expected: it does not notice anyone aboard. notes:
- [ ] **A aboard targets a mob on the bank and attacks, casts, uses a skill** → expected: each refused ("You cannot do that while aboard."). notes:
- [ ] **B on the bank (PvP on for both) attacks A aboard** → expected: refused; nothing lands on anyone in a seat. notes:
- [ ] **A is chased by a mob to the water's edge and uses the oar** → expected: refused (a fight); wading in and swimming is the only way onto the water, and the mob follows to the shallows as before. notes:
- [ ] **A leaves a pet fighting on the bank and boards** → expected: the pet stands down; a kill it had under way pays A nothing while A is aboard. notes:
- [ ] **A aboard right-clicks a corpse or a loot bag on the bank within reach, drops an item, and binds** → expected: each refused from a seat. notes:

## 7 — What the others see
- [ ] **B watches A row from the bank** → expected: the boat moves smoothly; its oars sweep while it moves and rest when it stops or only drifts; A is seated in the stern. notes:
- [ ] **B walks away out of view and back** → expected: the boat and everyone aboard are drawn again together, in their seats. notes:
- [ ] **A third client logs in near a boat with two aboard** → expected: it sees the boat, then both riders in their seats, not standing on the water. notes:
- [ ] **B swims under and around the boat** → expected: B passes through it (a boat is not solid to anyone outside it); no pushing, no standing on it. notes:

## 8 — Regression
- [ ] **A flies the griffon: take off, turn sharply left and right, stop, land** → expected: as before; no swing or snap of the heading when a turn starts (the helm's heading prediction changed for every vehicle in this build). notes:
- [ ] **B rides the gyrocopter's passenger seat while A flies** → expected: as before. notes:
- [ ] **Swim across the Town Mere and down the Lower Coldrun with no boat** → expected: as before: carried by the current, air only when under, no change in speed. notes:
- [ ] **Walk the Barrow Bridge and the Tarn Bridge** → expected: as before. notes:
- [ ] **Journal (server log) after the sitting** → expected: no `error` line; `vehicle ended` for each boat with the `why` that fits. notes:

## Notes / observations
-
