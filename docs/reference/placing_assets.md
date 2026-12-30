# Placing ready-made assets in the zone

The zone's camps, ruins, dens, great rocks and landmarks are ready-made assets. Each is one
scene in `assets/placeable/`, and where they stand is one scene, `scenes/zone/valley.tscn`.
Moving one is moving a node.

## In the editor

1. Open `scenes/world.tscn` and make the assets editable (right-click the `Assets` node,
   **Editable Children**), or open `scenes/zone/valley.tscn` on its own to work without the
   ground under you.
2. Drag a scene from `assets/placeable/` into the view. Move it, turn it about the vertical,
   scale it evenly.
3. It stands itself on the ground: the height you drop it at does not matter. A quarter of a
   second after the last move it builds again where it is.
4. Save the scene.

In the inspector: **Asset** is which one it is (any node can be changed to another), **Variant**
lays the same camp out differently, **Sink** sets it down into the ground by so many metres (a
rock on a slope wants some).

## Then tell the server

Everything solid stops a body on both sides, and the server learns what stands where from a file:

```
godot --headless --path . -s tools/export_obstacles.gd -- <server>/crates/projectdawn-server/data/obstacles.bin
```

Without this the client draws a rock the server walks people through (or the other way round).

Then, in the server repo, make the route map again (the map creatures find their way by is a map of
the ground with what stands on it; once `feat/mob-navigation` is merged):

```
cargo run --release -p projectdawn-server --bin make_routes -- --out crates/projectdawn-server/data/routes.bin
```

About four minutes (two to make the map, two to walk it before it is written). Without it the server still runs (its boot line says `routes=none`), and its
tests fail until the file is made again.

Then run the checks (`tools/check_all.ps1`) and the server's tests, rebuild and redeploy the
server, and raise the minimum client version on both sides (rule L4 in `invariants.md`), since an
older build would draw the old layout.

What the checks catch: an asset in a road, in the town, in swimming water, on a camp's spawn
ground or past the zone's edge (`check_zone_scenery.gd`); two faces in one plane
(`check_zone_zfight.gd`); the two sides' files apart (`check_obstacle_lockstep.gd`); a gap a body
could get into and not out of, and any way out of the zone (the server's `obstacles_content` and
`terrain_content` tests).

A camp's creatures are the server's: moving the tents does not move the gnolls. Their spawns are in
the server's `data/zone_camps.toml` (`x`, height ignored, `z`; north is -z).

## Bringing in a new asset

From the art source (`Project_Dawn_Source/astra/<set>/export/`): name the set and its assets in
`tools/install_pieces.py` (`SETS`; an asset of several models brings a `places.json` that says where
each part stands), then:

```
<a Python with numpy, Blender's own has it> tools/install_pieces.py
godot --headless --path . --import
<the same Python> tools/install_pieces.py          # mends the new pictures' import settings
godot --headless --path . --import
godot --headless --path . -s tools/make_placeables.gd
```

It is in `assets/placeable/` now. How far each model is drawn is `scripts/piece_models.gd` `RANGES`.
A camp laid out by dice (many small pieces) is a function in `scripts/zone/zone_assets.gd` `BUILT`
instead.

## Bringing in a whole new layout

`tools/import_valley.py` writes the ground, the kinds of ground, the roads and waters, and with
`--assets` the whole of `scenes/zone/valley.tscn`. **`--assets` overwrites hand placement**: leave it
off once anything has been moved in the editor.
