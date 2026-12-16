# Bridges

**Status: first form, not final** (user, 2026-12-14: "make sure the bridges are saved in a way
that we can come in and refine later, please. They are not their final form."). Built 2026-12-14
on `feat/coldrun` (client `520ee98`, server `0115779`; session note
`session_2026_12_11_stand_on_everything.md` section 15). This doc is the way back in.

## What exists

| Bridge | Map point | Carries | Over | Kind |
|---|---|---|---|---|
| The Tarn Bridge | (85, 340) | the north road | the Tarnrun | stone, three arches, two refuges a side |
| The Eastrun Bridge | (1260, 693) | no road (a packhorse bridge) | the Eastrun | stone humpback, one arch |
| The Barrow Bridge | (-125, -21) | the barrow track | the Lower Coldrun | covered timber span on two stone piers |

Both road crossings in the zone are bridges; there are no road fords left.

## Where it lives

- **Data:** `data/zone_layout.gd`, `BRIDGES` (and the three points `TARN_BRIDGE`,
  `EASTRUN_BRIDGE`, `BARROW_BRIDGE`, each with a clearing in `EXTRA_CLEARINGS` so no tree or rock
  is planted through it). Moving, turning, lengthening or re-shaping a bridge is a data edit.
- **Builder:** `scripts/zone/zone_bridges.gd` (`ZoneBridges`), called once from
  `zone_landmarks.gd`. Every size it uses is a named constant at its top (parapet height, newel
  size, refuge reach, roof rise, post spacing and so on). A new look is a constant edit or a new
  function; a new kind is a new `_build_<kind>` and a branch in `build_all`.

### The data fields

| Field | Meaning |
|---|---|
| `name` | Shown nowhere yet; the piece is named from it (`TheTarnBridge`). |
| `kind` | `"stone"` or `"covered"`. |
| `at` | The map point the bridge is laid out from (on the river). |
| `toward` | The map direction of the deck. |
| `width` | The deck's width, parapet to parapet (metres). |
| `crown_over` | How far the deck's crown stands over the river's surface at `at`. |
| `crown_half` | How far the level crown runs either side of `at` before the steps begin. |
| `ends` | `[behind, ahead]`, metres along `toward`; the deck steps down to the ground there. |
| `arches` | Stone only: `[[from, to], ...]` along `toward`. The masonry between two arches is a pier, and each pier carries a refuge a side. |
| `span` | Covered only: `[from, to]`, the roofed timber part. |
| `piers` | Covered only: the middles of the stone piers under the span. |

## How a bridge is built (the rules a change must keep)

1. **No gaps.** The deck is a run of slices along the axis; each slice is a closed block from
   the deck's top down to what carries it: an arch's curved underside, or 0.5 m below the
   lowest ground under it. Nothing hangs in the air and nothing is seen through. This was the
   user's complaint about the first Eastrun bridge.
2. **Walkable.** The deck is level over the crown and steps down to the banks in even steps of
   at most `STEP_RISE` (0.3 m; the server's step up is 0.5), ending `END_OVER` over the ground.
3. **Floors and solids.** The decks, refuges and piers are built standable (floors a body must
   be able to reach; `tools/check_standables.gd` holds them). Parapets, newels and the trusses
   are ordinary solids, stood on by the bake's own rule as a wall is. Do not make something
   standable that stands more than about 1 m over the floor beside it: REACH and JUMP fail.
4. **No shared planes.** Two faces of different solids may not lie in one plane facing the same
   way (`tools/check_zone_zfight.gd`). The builder keeps them apart with named insets and sinks
   (`PARAPET_SINK`, `PARAPET_SINK_2`, `NEWEL_SINK`, `NEWEL_IN`, `PARAPET_IN`); a new piece that
   meets another flush needs its own.
5. **Arches need rise.** An arch whose underside would rise less than `MIN_RISE` (0.6 m) from
   its springing to its crown is built solid instead, and the builder now says so with a
   warning naming the bridge. Fix by raising `crown_over` or by fitting the arch to the water
   (the springing is never below the river's surface plus `SPRING_OVER`, nor below the bank).
6. **Drawn only:** the voussoir rings and the string course (`solid = false`): trim, not
   collision.

## The loop for a change

Run from the client worktree; pass the server path explicitly every time (the tools' defaults
write to the deploy checkout).

1. Edit `BRIDGES` or the constants.
2. Look at it: `godot --path . -s tools/shoot_zone.gd -- <out dir> 15 "<eye>:<target>" ...`
   (not headless; eye and target heights are metres over the ground). The views used for the
   first form, in world coordinates:
   - Tarn, from the side: `50.5,3,-345.7:85,3,-340`; its south approach: `80.1,1.7,-310.4:85,3,-340`
   - Barrow, from the side: `-114.9,3,49.2:-125,3,21`
   - Eastrun, from downstream: `1228,3,-686:1260,2,-693`; from upstream: `1290,4,-702:1260,2,-693`
3. Checks: `tools/check_standables.gd`, `tools/check_zone_zfight.gd` (`-- --list` prints every
   place), `tools/check_zone_scenery.gd`.
4. Re-export the obstacles to the client and the server:
   `tools/export_obstacles.gd -- <server>/crates/projectdawn-server/data/obstacles.bin`.
5. The server suite (the zone proofs: nobody walks, climbs or jumps out of the zone, no pocket)
   and `tools/check_all.ps1 -ServerRoot <server>`.
6. Shipping a change an older build would draw differently raises the minimum client (rule L4).

## Boats under a bridge (vehicles slice 1b, 2026-12-15)

No bridge passes a boat today. A boat's hull must be clear of every solid from its base (the
kind's draft under the water) to its top, over each of its hull circles, and float on water
at every point it is read at. For the Rowboat that is **2.10 m clear over the water** (its
top, 2.4 m, less its draft, 0.3 m) across a channel **2 m wide** with no pier in it.

| Bridge | Lowest solid over the water on the river's line | What else stops a boat |
|---|---|---|
| The Tarn Bridge | 1.89 to 2.07 m | |
| The Eastrun Bridge | 1.32 to 1.51 m | |
| The Barrow Bridge | 1.50 m (the timber span) | a pier standing on the river's line |

`godot --headless --path . -s tools/survey_boat_water.gd` prints this for every river.
Whether boats should pass is the user's call, not decided: raise `crown_over` (and keep the
piers off the river's line) on a bridge meant to be rowed under, or leave bridges as places
where a boat is put away and launched again on the far side. A change here is a scenery
change: the loop above, then the survey.

## Left for later (ideas, none decided)

- Textures: every face is a flat tone today, like the rest of the zone.
- More kinds: a timber trestle, a rope bridge in the gorge, a ruined bridge with a gap a body
  must jump, a drawbridge at a gate.
- Detail: keystones, lamps on the newels (the town's night lamps already follow
  `TimeOfDay.night_factor()`), worn treads, moss on the cutwaters.
- The covered bridge's approaches read dark from the shaded side; a lighter stone there.
- Mobs: a mob can follow a body across a bridge; one that cannot reach a body on a parapet
  evades and gives up as below any top (rule C5).
