# Renders the game's Gnome as a sprite sheet for the schedule visualizer's hero
# (docs/schedule_visualizer/anim/gnome.js draws it). Read-only on its input: the
# .glb is imported into an empty scene and nothing is saved but the two outputs.
#
#   blender -b --factory-startup -P tools/blender/render_gnome_sprites.py -- <gnome.glb> <out dir>
#
# Writes <out dir>/gnome_sprites.png (one row per clip, equal cells, transparent)
# and <out dir>/gnome_sprites.json (cell size, rows, frame counts, fps, the feet
# line). Side-on (the sheet faces screen-left), orthographic, EEVEE, lit for a dawn scene:
# a warm key on his front, a cool dim fill on his back, a rim from
# behind so the silhouette reads on a dark hillside. The model carries no material
# (the game draws it in Godot's default), so it gets a plain light clay here.
#
# Rows: idle (loop), run (loop) and "wave", a happy-arrival one-shot made of the
# game's own windup, jump and land clips with a small hop added (the game lifts
# the body in code, not in the clip, so the clip alone never leaves the ground).

import json
import math
import os
import sys

import bpy
import mathutils
import numpy as np

PX_PER_M = 128.0        # cell pixels per metre: a standing gnome is about 125 px
MARGIN_PX = 4           # empty pixels round the union of every frame's outline
YAW_DEG = -15.0         # turns the face a little toward the camera from true profile
HOP_M = 0.32            # peak of the arrival hop, metres (the game's jump is 1.225)

# (row key, source clips in order, frames, loop)
ROWS = [
    ("idle", ["idle"], 12, True),
    ("run", ["run"], 14, True),
    ("wave", ["windup", "jump", "land"], 18, False),
]
HOP_CLIP = "jump"

KEY_COLOR = (1.0, 0.70, 0.54)    # dawn peach, #ffb38a
RIM_COLOR = (1.0, 0.54, 0.42)    # rose, #ff8a6b
FILL_COLOR = (0.42, 0.58, 0.62)  # cool teal
CLAY = (0.80, 0.77, 0.72)


def script_args():
    argv = sys.argv
    return argv[argv.index("--") + 1:] if "--" in argv else []


def set_action(rig, action):
    ad = rig.animation_data or rig.animation_data_create()
    ad.action = action
    slots = getattr(action, "slots", None)
    if slots and hasattr(ad, "action_slot"):
        ad.action_slot = slots[0]


def clip_length(action, fps):
    return (action.frame_range[1] - action.frame_range[0]) / fps


def samples(row, fps):
    """(action, frame, hop height) for every cell of a row."""
    _key, clips, count, loop = row
    acts = [bpy.data.actions[c] for c in clips]
    lengths = [clip_length(a, fps) for a in acts]
    total = sum(lengths)
    out = []
    for i in range(count):
        t = i * total / count if loop else i * total / (count - 1)
        start = 0.0
        for name, act, length in zip(clips, acts, lengths):
            if t <= start + length + 1e-6 or act is acts[-1]:
                local = min(max(t - start, 0.0), length)
                hop = 0.0
                if name == HOP_CLIP:
                    u = local / length
                    hop = 4.0 * HOP_M * u * (1.0 - u)
                out.append((act, act.frame_range[0] + local * fps, hop))
                break
            start += length
    return out, total


def pose(scene, rig, sample):
    act, frame, hop = sample
    set_action(rig, act)
    rig.location.z = hop
    scene.frame_set(int(math.floor(frame)), subframe=frame - math.floor(frame))


def outline(scene, body, cam_right):
    """The body's extent on the camera's horizontal axis and on Z, metres."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3, dtype=np.float64)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    co = co.reshape(-1, 3)
    m = np.array(ev.matrix_world)
    world = co @ m[:3, :3].T + m[:3, 3]
    h = world @ np.array(cam_right)
    return h.min(), h.max(), world[:, 2].min(), world[:, 2].max()


def build_scene(scene):
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 100
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = bpy.data.worlds.new("dawn")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.03, 0.05, 0.055, 1.0)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    scene.world = world

    def sun(name, color, energy, direction):
        light = bpy.data.lights.new(name, "SUN")
        light.color = color
        light.energy = energy
        light.angle = math.radians(8)
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        # A sun shines along its -Z; point that along `direction`.
        obj.rotation_euler = mathutils.Vector(direction).to_track_quat("-Z", "Y").to_euler()

    # The camera is at -X looking +X, so screen-right is -Y. The gnome faces +Y, so the
    # sheet faces screen-left ("facing": -1 in the notes); the page mirrors it as needed.
    sun("key", KEY_COLOR, 3.2, (0.55, 0.85, -0.45))     # from the right and front, above
    sun("fill", FILL_COLOR, 0.9, (0.45, -0.9, -0.2))    # from the left, dim
    sun("rim", RIM_COLOR, 6.0, (-0.9, 0.35, -0.25))     # from behind, a little right


def clay(body):
    mat = bpy.data.materials.new("clay")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*CLAY, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.65
    # A faint rose edge on every silhouette, so a small figure reads on dark ground.
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.35
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.5
    nt.links.new(lw.outputs["Facing"], pw.inputs[0])
    bsdf.inputs["Emission Color"].default_value = (*RIM_COLOR, 1.0)
    nt.links.new(pw.outputs[0], bsdf.inputs["Emission Strength"])
    body.data.materials.clear()
    body.data.materials.append(mat)


def main():
    args = script_args()
    if len(args) != 2:
        raise SystemExit("usage: render_gnome_sprites.py -- <gnome.glb> <out dir>")
    glb, out_dir = os.path.abspath(args[0]), os.path.abspath(args[1])
    os.makedirs(out_dir, exist_ok=True)
    frames_dir = os.path.join(out_dir, "_frames")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    scene = bpy.context.scene
    fps = scene.render.fps / scene.render.fps_base

    print("actions:", ", ".join(sorted(a.name for a in bpy.data.actions)))
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    # The gnome is the mesh skinned to the rig; anything else (a stray helper) is hidden.
    body = None
    for o in scene.objects:
        if o.type != "MESH":
            continue
        if o.parent is rig or any(m.type == "ARMATURE" for m in o.modifiers):
            body = o
        else:
            o.hide_render = True
            o.hide_viewport = True
    if body is None:
        raise SystemExit("no skinned mesh in the glb")
    rig.rotation_mode = "XYZ"
    rig.rotation_euler = (0.0, 0.0, math.radians(YAW_DEG))
    for key, clips, _n, _l in ROWS:
        for c in clips:
            if c not in bpy.data.actions:
                raise SystemExit("clip missing: %s (row %s)" % (c, key))

    build_scene(scene)
    clay(body)

    cam_right = (0.0, -1.0, 0.0)
    plan = []
    lo_h, hi_h, lo_z, hi_z = 1e9, -1e9, 1e9, -1e9
    for row in ROWS:
        cells, total = samples(row, fps)
        plan.append((row, cells, total))
        for s in cells:
            pose(scene, rig, s)
            a, b, c, d = outline(scene, body, cam_right)
            lo_h, hi_h, lo_z, hi_z = min(lo_h, a), max(hi_h, b), min(lo_z, c), max(hi_z, d)

    # The feet line: the lowest sole of the standing idle.
    pose(scene, rig, (bpy.data.actions["idle"], 0.0, 0.0))
    _a, _b, ground_z, stand_top = outline(scene, body, cam_right)

    margin = MARGIN_PX / PX_PER_M
    lo_h, hi_h, lo_z, hi_z = lo_h - margin, hi_h + margin, lo_z - margin, hi_z + margin
    # Centre the cell horizontally on the body's own axis so the feet stay put
    # from frame to frame: as wide each side as the widest frame reaches.
    half = max(abs(lo_h), abs(hi_h))
    cell_w = int(math.ceil(2 * half * PX_PER_M)) + 1
    cell_h = int(math.ceil((hi_z - lo_z) * PX_PER_M))
    cell_w += cell_w % 2
    width_m, height_m = cell_w / PX_PER_M, cell_h / PX_PER_M
    top_z = lo_z + height_m

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(width_m, height_m)
    cam_data.sensor_fit = "AUTO"
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (-10.0, 0.0, lo_z + height_m / 2)
    cam.rotation_euler = mathutils.Vector((1.0, 0.0, 0.0)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.resolution_x = cell_w
    scene.render.resolution_y = cell_h

    os.makedirs(frames_dir, exist_ok=True)
    cols = max(len(cells) for _r, cells, _t in plan)
    sheet = np.zeros((len(plan) * cell_h, cols * cell_w, 4), dtype=np.float32)
    meta = {}
    for r, (row, cells, total) in enumerate(plan):
        key, clips, count, loop = row
        for i, s in enumerate(cells):
            pose(scene, rig, s)
            path = os.path.join(frames_dir, "%s_%02d.png" % (key, i))
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(path)
            px = np.empty(cell_w * cell_h * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            bpy.data.images.remove(img)
            px = px.reshape(cell_h, cell_w, 4)[::-1]  # Blender stores rows bottom-up
            sheet[r * cell_h:(r + 1) * cell_h, i * cell_w:(i + 1) * cell_w] = px
        info = {
            "row": r,
            "frames": count,
            "fps": round(count / total if loop else (count - 1) / total, 3),
            "loop": loop,
            "length": round(total, 4),
            "from": clips,
        }
        if key == "run":
            run = bpy.data.actions["run"]
            # The game's run covers 2.482 m a cycle (gnome_anim.tres): this is the
            # ground speed, in cell pixels a second, that keeps the feet from sliding.
            info["groundPxPerSec"] = round(2.482 * PX_PER_M / clip_length(run, fps), 2)
        meta[key] = info
        print("row", key, count, "frames", "%.3f s" % total)

    out_png = os.path.join(out_dir, "gnome_sprites.png")
    h, w = sheet.shape[:2]
    img = bpy.data.images.new("gnome_sprites", w, h, alpha=True)
    img.pixels.foreach_set(sheet[::-1].ravel())
    # save_render writes through the scene's PNG settings (compression 100); the
    # sheet is sRGB bytes already and the view transform is Standard, so it is
    # written as composed.
    img.save_render(out_png, scene=scene)

    for f in os.listdir(frames_dir):
        os.remove(os.path.join(frames_dir, f))
    os.rmdir(frames_dir)

    data = {
        "cell": [cell_w, cell_h],
        "clips": meta,
        "footY": round((top_z - ground_z) * PX_PER_M, 1),
        "footX": round(cell_w / 2, 1),
        "charH": round((stand_top - ground_z) * PX_PER_M, 1),
        "pxPerM": PX_PER_M,
        "facing": -1,
        "source": "assets/models/characters/gnome/gnome.glb via tools/blender/render_gnome_sprites.py",
    }
    with open(os.path.join(out_dir, "gnome_sprites.json"), "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=1)
        fh.write("\n")
    print("sheet", w, "x", h, "cell", cell_w, "x", cell_h, "footY", data["footY"], "charH", data["charH"])


main()
