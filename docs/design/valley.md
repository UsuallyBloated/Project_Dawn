# The valley

*Asked for 2026-12-22 (user: "I would like Astra to redesign the map. I like the Spillway look, but i
think we are carrying over too much of the old map's geometry. The plateau is too gigantic and flat;
lacks anything interesting. ... The outline/shape of the zone is good, but the contents of the zone
need to be re-done. ... Ideally placing assets is as simple as placing 3D premade assets."; "Keep the
zone the same size."; "keep the beach wreck. skip the closed roads for now."). Designed by Astra,
brought into the game by Claude. It replaces the lie of the land described in `coast_and_ocean.md`,
`rivers_and_currents.md`, `bridges.md` and `standing_on_scenery.md`; the rules in those stand.*

## What it is

An old flood came down from the ice and tore the valley open: a scoured floor of gravel in braids,
bowls with tarns in them where it dug, long hills it left standing, and slate it could not shift. The
story in one line is `ValleyLayout.STORY`.

- **Same plate, same walkable outline, same mountains, bay and town** (Coldrun's terraces and
  harbour are untouched). Everything between them is new.
- **Ground:** one height for every 10 m point, painted by Astra (`data/valley/ground.f32`), from the
  beach to a terrace at about 178 m. 63.7% of it can be walked to from the town.
- **Rocks that break the view:** split tors (56 m as made), lancets (65 m), keels (88 m, set well into the
  ground) and drift blocks (13 m), about 900 of them.
- **Water:** the Coldrun, one river from the snow to the sea beside the town, with two rapids and a
  ford; five tarns (the Inkpot, Swallow Hole, the Shiver, Blind Water, Linnet Tarn).
- **Roads:** the Charter Road (north), the Lantern Road (east), the Wool Road (south), the
  Shepherd's Loop and the Walk of Names. They end under the mountains; no closed roads yet.
- **Places:** thirty-odd, sixteen with creatures (`data/valley_layout.gd` `PLACES`). The camps kept
  their creatures and levels, and lost their old names and places.
- **The House of Names** round the portal, at (1100, 1140): two terraces of roofless record halls,
  hooded mourners, a roll tower and a long stair to the gate, reached over a slate bridge.

## Where each part lives

| Part | File |
|---|---|
| The design | `Project_Dawn_Source/astra/valley` (`layout.json`, `ground.f32`, painted views) |
| Ground heights and kinds | `data/valley/ground.f32`, `kinds.bin`; `scripts/zone/zone_ground.gd` says what each kind looks like and grows |
| Places, roads, waters | `data/valley_layout.gd` (generated), read through `ZoneLayout` |
| What stands where | `scenes/zone/valley.tscn` (`docs/reference/placing_assets.md`) |
| The camps' creatures | server `data/zone_camps.toml`; wanderers `data/zone_roam.toml` |
| The mountains, the ground's paint, the report | `tools/author_terrain.gd` from `data/terrain_features.toml` |

To change the ground: `tools/import_valley.py`, `tools/author_terrain.gd` (39 s; its report must be
clean), `--import`, `tools/export_terrain.gd`, `tools/export_obstacles.gd`, then the checks and the
server's tests.

## Rules it had to keep

- Nobody walks, jumps, climbs or swims out of the zone (the server's content tests read the new
  ground and every solid on it).
- Every camp spawn stands on a floor, clear of solids, and can be walked to from the town.
- The roads are never too steep to walk; the river is closed at its banks and carries swimmers
  under the same two rules as before.
- **A wall is judged all round its foot.** A leaning or half-buried rock met the ground on one side
  only, and the bake took it for something hanging in the air: about 4,000 rock faces did not stop a
  body. `ZoneObstacleBake` now asks for the ground under the whole of a big solid's outline.
- The server's pocket test knows height: a lintel over a doorway is not a wall.

## Calls made while building it, the user's to overrule

- The portal's ruin is Astra's first idea, the House of Names. **Overruled 2026-12-22: the user chose
  the second** (`painted/portal_2.png`: the gate on an island at the bottom of a terraced pit, out of
  sight until the rim). Not built yet.
- Turf grows in patches over the open gravel (`ZoneGround.TURF_ON_GRAVEL`): all gravel, it read as
  one empty yard.
- The slate bridge's deck is set level with the road.
- The old town at the crossroads (the Old Watch), the lookout tors, the Great Tor and the three
  bridges are gone with the old map, and the tors' code with them. The bridge builder
  (`scripts/zone/zone_bridges.gd`, `bridges.md`) stays with nothing in its list, for the next one. The
  rule that lets a body stand on anything solid stays, and is tested.
