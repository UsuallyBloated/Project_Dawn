# Coast and Ocean Playtest Checklist — 2026-12-15

> **Triage 2026-12-16 (the door plan).** Two rows retired, both covered by part E of the master on this same build (the lakes and rivers in E4 and E10; the rest of the zone in E5 to E10). Every row still open is in `door_master_checklist.md` under the tag CO.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

The zone's south-west corner is now a sea, the Sundered Bay (docs/design/coast_and_ocean.md):
a sandy beach along the basin's southern edge with rocky headlands either side, a new river
(the Mere Outflow) from the Town Mere down to the bay, deep water past an open sea line where a
swimmer tires (fatigue), and a horizon. A wreck, upturned boats and driftwood lie on the sand.

**Build prerequisite:** the server and the client move together (new ground, new water, a wire
change). The redeploy and the new zip go out in the same hour, and the previous zip is refused
at login (the minimum client is raised). One seat is enough for every row but section 7.
Shipped 2026-12-16: server `30c4783`, the zip `builds/ProjectDawn-alpha-25ada02.zip`, minimum
client 0.7.0 (so the `6d5fabb` zip is refused).

| Where | /loc (north, west) | What is there |
|---|---|---|
| The beach, middle | about -735, 1000 | sand from the dunes down to the water |
| The wreck | about -729, 1302 | a hull on its side, ribs standing up, a broken mast |
| The river mouth | about -915, 760 | the Mere Outflow running into the bay |
| The open sea line | north -1550 (west 1020 to 2200), north -1750 (west 600 to 1020) | past it, fatigue |

Tip: `server.log` anchors are `drowning` (with `step` and `hp`) and the boot line's `water`
line, which must list the Sundered Bay and the Mere Outflow. In the in-game console, a breath
bar change is the server's `BreathUpdate`.

## Setup
- [ ] **Boot line** → `build="30c4783" min_client=0.7.0 dev_cmds=false`, `terrain=400x400 cells
  of 10 m, floor -60, hash df745666aac0`, `obstacles=44308 prisms (31040 walk, 32248 sight), hash
  d873ae0a3e32`, and the `water` line ending `rivers=6 (..., the Mere Outflow) seas=1 (the
  Sundered Bay)`; `ledger check mismatches=0`. notes:
- [ ] **Log in on the new zip** → the town and everything you knew are where they were. notes:
- [ ] **The previous zip (`6d5fabb`)** → refused at login with the out-of-date line (0.6.0; the
  server needs 0.7.0). notes:

## 1 — Getting there
- [ ] **Walk south-west from the town toward the coast** → the land eases down to low dunes and
  a sand beach; no cliff or wall on the way. notes:
- [ ] **Follow the Mere Outflow from the Town Mere** → a river runs down a shallow valley to the
  bay; it can be waded and swum like the other rivers, and its mouth meets the sea. notes:
- [ ] **Look along the coast** → sand, darker at the water's edge; the headlands either side are
  rock cliffs down to the water; no trees or grass on the sand. notes:

## 2 — The water
- [ ] **Walk into the sea** → you wade, then float and swim, as in the lakes. notes:
- [ ] **Dive in the bay** → you reach the sea bed (sand, at most about 16 m down before the open
  sea), your air runs down, and the screen washes under water. notes:
- [ ] **Look up from under water** → the surface from below, as in the lakes. notes:
- [ ] **Swim along the headland cliffs** → the cliffs stop you; you cannot climb them out of the
  water. notes:
- [ ] **Swim back and walk out up the beach** → you stand and walk on the sand. notes:

## 3 — The open sea and fatigue
- [ ] **Swim south past the open sea line** → the breath bar appears even with your head out of
  the water, labelled `Fatigue`, in its own colour, and runs down. notes:
- [ ] **Stay out** → when it is empty, "You are drowning! You take 10 damage.", then 20, 40...
  with your head out of the water. notes:
- [ ] **Turn back inside the line** → the bar says `Air` again and fills quickly; no more
  damage. notes:
- [ ] **(If you have it) Enduring Breath in the open sea** → it keeps you breathing under water
  but does not stop fatigue. notes:
- [ ] **Keep swimming out to the edge of the map** → you stop at the plate's edge (you will
  likely be out of fatigue first); nobody swims off the map. notes:
- [ ] **Relog while fatigued** → you come back with the bar where it was, not full. notes:

## 4 — Death at sea
- [ ] **Drown (or die) in the bay** → your corpse lies on the sea bed under you, within a dive
  of the surface, and can be reached and looted. notes:
- [ ] **Die in the open sea** → the corpse is on the bed there; note how deep it is, and whether
  you can reach it before you tire. notes:

## 5 — The beach
- [ ] **The wreck** → a hull on its side with ribs and a broken mast beside it; you can climb on
  it and step off. notes:
- [ ] **The upturned boats and driftwood** → you can stand on them and walk round them; nothing
  floats or sinks into the sand oddly. notes:
- [ ] **Look for flickering faces** on the wreck, boats or logs → none. notes:

## 6 — The horizon
- [ ] **Stand on the beach and look out to sea** → the water runs to a clean horizon; no edge or
  gap where the sea ends. notes:
- [ ] **(GM) Fly high over the bay and look out** → note how the far sea looks from height (the
  horizon is a plain plane for now; a later pass dresses it). notes:

## 7 — Creatures and other players (two seats)
- [ ] **Pull a creature to the beach and swim out** → it follows to the water's edge, stops
  where it would have to swim, and gives up; while it stands there it cannot be hurt. notes:
- [ ] **Watch another player swim** → they are drawn swimming, and their fatigue is theirs
  alone (no bar on your screen). notes:

## 8 — Regression
- [-] **The lakes, the Coldrun and the Eastrun** → swimming, air and the rivers' currents as
  before. notes: triage 2026-12-16: covered by part E of the master on this build (E4 and E10 for the waters, E5 to E10 for the zone).
- [ ] **Falls into the bay** (GM fling over deep water) → a fall into 2 m or more of water costs
  nothing. notes:
- [-] **The rest of the zone** → the town, the camps, the Great Tor and the bridges unchanged.
  notes: triage 2026-12-16: covered by part E of the master on this build (E4 and E10 for the waters, E5 to E10 for the zone).

## 9. The water's ripples (added 2026-12-16)
The ripples were rebuilt so they never repeat and fade cleanly with distance (client only, the
zip `builds/ProjectDawn-alpha-13d83f0.zip`; `docs/session_notes/session_2026_12_16_water_ripples.md`).
Every water draws them, the lakes and rivers too. Before-and-after pictures:
`F:\Projects\terrain_sample_renders\water_ripples\compare\`.
- [ ] **From the high ground behind the beach (or GM flight about 30 m up), look out over the
  bay** → no grid of crossing lines and no stripes toward the horizon; the far water is smooth
  with a soft shine. notes:
- [ ] **Stand at the water's edge for a minute** → the ripples run mostly one way, calmer and
  rougher patches drift slowly across, and nothing repeats; no straight lines or seams across the
  water. notes:
- [ ] **The lakes and the rivers** → the same ripples; the rivers' foam (the Eastrun's drop, the
  river mouths) as before. notes:
- [ ] **Swim under the surface and look up** → the surface from below as before (a bright window
  overhead). notes:
- [ ] **Your frame rate looking out over the open sea** → no drop you can feel against the
  previous zip (the new ripples do more work per pixel and have not been timed). notes:

## Notes / observations
-
