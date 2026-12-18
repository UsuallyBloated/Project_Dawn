# Renders Coldrun in Blender on the zone's ground (the TerrainMesh's heights
# from scenes/world.tscn), for looking at the town before the game does:
# beauty shots under the samples' sky and sun. Builds the town exactly as
# build_coldrun.py does, without exporting.
#
#   blender --background --factory-startup --python tools/blender/render_coldrun.py -- <out_dir> [shots]
#
# shots: a comma list of bay, quay, market, upper, road, gate, night (all by default).

import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_coldrun as bc  # noqa: E402
import harbour_kit as h  # noqa: E402
import render_harbour_samples as rs  # noqa: E402
import town_kit as k  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(k.REPO, "..", "harbour_town_renders", "coldrun")
SHOTS = ARGS[1].split(",") if len(ARGS) > 1 else ["bay", "quay", "market", "upper", "road", "gate", "night"]

CAMS = {
    "bay": ((-700.0, -930.0, 45.0), (-830.0, -730.0, 10.0), 30),
    "quay": ((-800.0, -840.0, 7.0), (-840.0, -770.0, 6.0), 24),
    "market": ((-790.0, -748.0, 10.5), (-845.0, -722.0, 12.0), 22),
    "upper": ((-850.0, -706.0, 17.2), (-800.0, -680.0, 20.0), 22),
    "road": ((-640.0, -640.0, 38.0), (-800.0, -700.0, 16.0), 30),
    "gate": ((-712.0, -690.0, 21.0), (-737.0, -676.0, 20.0), 24),
    "night": ((-760.0, -870.0, 14.0), (-835.0, -745.0, 14.0), 26),
}


def ground_and_sea():
    grass = rs.plain_material("grass", (0.20, 0.30, 0.11), color2=(0.42, 0.42, 0.2), noise_scale=0.06)
    rock = rs.rock_material()
    sand = rs.plain_material("sand", (0.62, 0.55, 0.38))

    def fn(x, y):
        return bc.g(x, y)

    ob = rs.ground_mesh("ground", fn, -1150.0, -450.0, -1000.0, -380.0, 5.0, grass, rock)
    ob.data.materials.append(sand)
    for p in ob.data.polygons:
        if p.center.z < 1.6 and p.normal.z > 0.72:
            p.material_index = 2
    sea = rs.sea()
    sea.location = (-800.0, -700.0, 0.0)


def main():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    bc.GROUND = bc.Ground(bc.SCENE)
    k.glow_material("fire", (1.0, 0.5, 0.15), 30.0)
    bc.build()
    for b in bc.PARTS.values():
        b.object()
    ground_and_sea()
    rs.render_setup()
    os.makedirs(OUT, exist_ok=True)
    for shot in SHOTS:
        night = shot == "night"
        rs.world(night)
        rs.sun(night)
        k.set_window_glow(6.0 if night else 0.0)
        lights = []
        if night:
            for i, l in enumerate(h.LIGHTS):
                lights.append(rs.point_light("lamp_%d" % i, l["pos"], l["color"], l["energy"] * 120.0, 0.2))
        pos, target, lens = CAMS[shot]
        cam = rs.camera(shot, pos, target, lens)
        rs.shoot(cam, os.path.join(OUT, "coldrun_%s.png" % shot))
        for ob in lights:
            bpy.data.objects.remove(ob, do_unlink=True)


main()
