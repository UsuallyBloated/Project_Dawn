# Moors The Abstention, the Dockmasters' Compact's merchant ship, at Coldrun's
# middle pier: takes Astra's finished exports (the art agent, AGENTS.md; kept
# in Project_Dawn_Source/astra/merchant_ship/export_v2), stands them where the
# ship lies, and writes them the way build_coldrun.py writes a part of the town:
#
#   assets/models/town/ship.glb          one mesh, its materials by name only
#   assets/models/town/ship.solids.json  its solids in the game's world space
#   assets/models/town/ship.json         its part entry and its stern lanterns
#
# zone_town.gd reads ship.json beside coldrun.json. The ship is moved by its
# numbers here, never by hand in the .glb. Run from the client repo root:
#
#   blender --background --factory-startup --python tools/blender/place_abstention.py
#
# then --import and export_obstacles.gd, as after any change to the scenery.

import json
import os

import bpy
from mathutils import Matrix, Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(REPO, "assets", "models", "town")
SOURCE = r"F:\Projects\Project_Dawn_Source\astra\merchant_ship\export_v2"
MODELS = ("merchant_ship", "gangplank", "mooring_lines")
SOLIDS = ("merchant_ship", "gangplank")

# Where her middle lies at the waterline, on the map (x, north): her bow to the
# sea, her gangplank on the middle pier (build_coldrun.py build_harbour) and
# her mooring lines round two of its posts.
BERTH = (-819.495, -832.0)
WATERLINE = 0.0
# Her exports have the bow along +y, which is north: turned half round.
PLACE = Matrix.Translation((BERTH[0], BERTH[1], WATERLINE)) @ Matrix.Rotation(3.141592653589793, 4, "Z")

# The turns at the ends of her mooring lines (in her own space), and how much
# wider they are drawn here to go round the pier's posts, not inside them.
TURNS = ((8.155, 15.0), (8.155, -15.0))
TURN_REACH = 0.4
TURN_WIDER = 1.4

RANGE = 1600.0
# Her glass is the town's: the same picture, lit at night by the same material.
RENAME = {"glass_emit": "glass"}
# What was built to be walked on. The rest (rails, masts, cargo) stands in a
# body's way by the bake's own rule.
FLOORS = ("hull", "castle", "step", "gangplank", "hatch")
LANTERN = {"color": [1.0, 0.72, 0.4], "energy": 1.6, "reach": 11.0, "flicker": False, "night": True}
# The stern lanterns' panes are the only glass this high over the water.
LANTERN_FROM = 5.2


def world_point(v):
    """A map point (x, north, up) in the game's world (x, up, -north)."""
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]


def load_mesh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in MODELS:
        bpy.ops.import_scene.gltf(filepath=os.path.join(SOURCE, name + ".glb"))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    # One material slot a name, whichever file it came in with.
    for o in meshes:
        for slot in o.material_slots:
            base = slot.material.name.split(".")[0]
            base = RENAME.get(base, base)
            slot.material = bpy.data.materials.get(base) or bpy.data.materials.new(base)
        o.data.transform(o.matrix_world)
        if o.name.startswith("mooring"):
            for v in o.data.vertices:
                for (x, y) in TURNS:
                    off = Vector((v.co.x - x, v.co.y - y, 0.0))
                    if off.length < TURN_REACH:
                        v.co += off * (TURN_WIDER - 1.0)
        o.data.transform(PLACE)
        o.matrix_world = Matrix.Identity(4)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    ship = bpy.context.view_layer.objects.active
    ship.name = ship.data.name = "ship"
    return ship


def lanterns(ship):
    """The middle of each stern lantern's panes."""
    glass = ship.data.materials.find("glass")
    sides = {}
    for p in ship.data.polygons:
        if p.material_index == glass and p.center.z > LANTERN_FROM:
            sides.setdefault(p.center.x < BERTH[0], []).append(p.center.copy())
    return [sum(c, Vector()) / len(c) for (_, c) in sorted(sides.items())]


def main():
    ship = load_mesh()
    ship.data.calc_loop_triangles()
    triangles = len(ship.data.loop_triangles)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "ship.glb"), export_format="GLB", use_selection=True,
                              export_materials="EXPORT", export_image_format="NONE", export_texcoords=True,
                              export_normals=True, export_apply=False, export_yup=True, export_extras=False,
                              export_animations=False)
    solids = []
    for name in SOLIDS:
        with open(os.path.join(SOURCE, name + ".solids.json"), encoding="utf-8") as f:
            for s in json.load(f)["solids"]:
                solids.append({"corners": [world_point(PLACE @ Vector(c)) for c in s["corners"]],
                               "standable": s["name"].rsplit("_", 1)[0] in FLOORS, "camera": False})
    with open(os.path.join(OUT_DIR, "ship.solids.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"part": "ship", "solids": solids}, f, separators=(",", ":"))
    lights = [dict(LANTERN, pos=world_point(c)) for c in lanterns(ship)]
    with open(os.path.join(OUT_DIR, "ship.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"name": "The Abstention",
                   "parts": [{"name": "ship", "range": RANGE, "triangles": triangles, "solids": len(solids)}],
                   "lights": lights}, f, indent=1)
    print("The Abstention: %d triangles, %d solids, lanterns %s, materials %s" % (
        triangles, len(solids), [l["pos"] for l in lights], [m.name for m in ship.data.materials]))


if __name__ == "__main__":
    main()
