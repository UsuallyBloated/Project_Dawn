# Builds the gnome's animated model for the game from the gnome's rigged .blend.
#
#   blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
#       <Project_Dawn_Source>/models/characters/gnome/gnome.blend \
#       --python tools/blender/build_gnome_anims.py -- [out.glb] [--blend copy.blend]
#
# It opens the rig file read-only in effect: the clips are keyed in memory and the file it
# was started on is never saved. It writes:
#
#   out.glb          the body skinned to the rig's deform bones, with one animation per
#                    clip of gnome_clips.py (default: assets/models/characters/gnome/gnome.glb)
#   out_anim.tres    beside it: what the game needs to know about the clips that the glTF
#                    cannot carry (which loop, how fast each gait covers ground and from what
#                    speed it is used) and where the model's feet are, so no number is copied
#                    by hand into the game's code
#   copy.blend       only with --blend: a copy of the rig file with the clips in it, one NLA
#                    track each, to open and look at. Script output; never edit it by hand.
#
# Before it exports, every clip is checked against the things that went wrong while the run
# was being tuned: a leg stretched past its length, a planted foot off the ground or under
# it, a knee bowed off the line from hip to foot, a hand sunk into the body, a loop whose end
# does not meet its start. A failed check stops the build with exit code 1.

import argparse
import json
import os
import shutil
import struct
import sys
import tempfile

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gnome_clips as clips  # noqa: E402
from anim_measure import Measure, half_frames  # noqa: E402
from rigify_keys import Rig, find_character  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_OUT = os.path.join(REPO, "assets", "models", "characters", "gnome", "gnome.glb")

LEG_LIMIT = 0.985        # a leg may straighten this far; past 1.0 Rigify stretches it
GROUND_SLACK = 0.004     # metres a planted foot may sit off the soles' level
KNEE_SLACK = 0.008       # metres a running knee may sit off the hip-to-ankle line
CLIP_SLACK = 0.001       # metres an arm may sink into the body
LOOP_SLACK = 0.0005      # metres any joint may differ between a loop's two ends


class Checks:
    def __init__(self):
        self.failed = 0

    def need(self, ok, what):
        print(("ok    " if ok else "FAIL  ") + what)
        self.failed += 0 if ok else 1


def joints(rig):
    return [rig.world(pb.name).copy() for pb in rig.bones if pb.name.startswith("DEF-")]


def check_loop(rig, scene, name, frames, checks):
    scene.frame_set(0)
    first = joints(rig)
    scene.frame_set(frames)
    worst = max((a - b).length for a, b in zip(first, joints(rig)))
    checks.need(worst <= LOOP_SLACK, "%s: the loop's end meets its start (joints differ by %.4f m)" % (name, worst))


def check_gait(name, rig, scene, measure, rest, sole, checks):
    gait = clips.CLIPS[name]["gait"]
    frames = gait.frames
    straightest, bowed, planted_off, sunk = 0.0, 0.0, 0.0, 0.0
    for frame, sub, phase in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side, own in (("L", phase), ("R", (phase + 0.5) % 1.0)):
            leg = measure.leg(side, rest.leg)
            straightest = max(straightest, leg["straight"])
            bowed = max(bowed, abs(leg["knee_out"]))
            low = measure.lowest(("DEF-foot", "DEF-toe"), side)
            sunk = max(sunk, sole - low)
            # on the ground from its landing until a twentieth of a cycle before it leaves
            if own < gait.stance - 0.05:
                planted_off = max(planted_off, abs(low - sole))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(bowed <= KNEE_SLACK,
                "%s: knees on the hip-to-ankle line from the front (furthest off %.3f m)" % (name, bowed))
    checks.need(planted_off <= GROUND_SLACK,
                "%s: the planted foot stays on the ground (furthest off %.3f m)" % (name, planted_off))
    checks.need(sunk <= GROUND_SLACK, "%s: no foot under the ground (deepest %.3f m)" % (name, sunk))
    deepest, where = 0.0, "-"
    for frame in range(frames):
        scene.frame_set(frame)
        depth, at = measure.arm_clip()
        if depth > deepest:
            deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))
    check_loop(rig, scene, name, frames, checks)


def check_idle(name, rig, scene, measure, rest, sole, checks):
    frames = clips.IDLE_FRAMES
    straightest, off, deepest, where = 0.0, 0.0, 0.0, "-"
    for frame in range(0, frames, 4):
        scene.frame_set(frame)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            off = max(off, abs(measure.lowest(("DEF-foot", "DEF-toe"), side) - sole))
        if frame % 16 == 0:
            depth, at = measure.arm_clip()
            if depth > deepest:
                deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(straightest <= LEG_LIMIT,
                "idle: no leg straighter than %.3f of its length (straightest %.3f)" % (LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "idle: both feet stay on the ground (furthest off %.3f m)" % off)
    checks.need(deepest <= CLIP_SLACK, "idle: arms clear of the body (deepest %.3f m, %s)" % (deepest, where))
    check_loop(rig, scene, "idle", frames, checks)


def arms_clear(name, rig, scene, measure, frames, checks, every=1):
    deepest, where = 0.0, "-"
    for frame in range(0, frames + 1, every):
        scene.frame_set(frame)
        depth, at = measure.arm_clip()
        if depth > deepest:
            deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))


def check_air(name, rig, scene, measure, rest, sole, checks):
    """The jump and the fall: the body is off the ground (the game lifts it), so no foot is
    held to the ground, except the jump's first frame, which is the moment it leaves."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    straightest, bowed = 0.0, 0.0
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            leg = measure.leg(side, rest.leg)
            straightest = max(straightest, leg["straight"])
            bowed = max(bowed, abs(leg["knee_out"]))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(bowed <= KNEE_SLACK,
                "%s: knees on the hip-to-ankle line from the front (furthest off %.3f m)" % (name, bowed))
    if not clip["loop"]:
        scene.frame_set(0)
        low = min(measure.lowest(("DEF-foot", "DEF-toe"), s) for s in ("L", "R"))
        checks.need(abs(low - sole) <= GROUND_SLACK,
                    "%s: it leaves from the ground, on the toes (lowest point %.3f m off it)" % (name, low - sole))
    arms_clear(name, rig, scene, measure, frames, checks, 2)
    if clip["loop"]:
        check_loop(rig, scene, name, frames, checks)


def check_land(name, rig, scene, measure, rest, sole, checks):
    """The landing: both feet stay down while the knees take the weight."""
    frames = clips.CLIPS[name]["frames"]
    straightest, off = 0.0, 0.0
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            off = max(off, abs(measure.lowest(("DEF-foot", "DEF-toe"), side) - sole))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "%s: both feet stay on the ground (furthest off %.3f m)" % (name, off))
    arms_clear(name, rig, scene, measure, frames, checks)


def check_seam(rig, scene, first, second, checks):
    """One clip ends in the pose the next begins with: (clip, frame) pairs."""
    rig.show(first[0])
    scene.frame_set(first[1])
    a = joints(rig)
    rig.show(second[0])
    scene.frame_set(second[1])
    worst = max((p - q).length for p, q in zip(a, joints(rig)))
    checks.need(worst <= LOOP_SLACK, "%s ends in the pose %s begins with (joints differ by %.4f m)" % (
        first[0], second[0], worst))


def export_glb(rig, scene, path):
    """The body, its deform bones and every clip, as one .glb."""
    rig.show_all()
    scene.frame_start, scene.frame_end = 0, max(c["frames"] for c in clips.CLIPS.values())
    scene.frame_set(0)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    rig.body.select_set(True)
    rig.arm.select_set(True)
    bpy.context.view_layer.objects.active = rig.arm
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_materials="NONE", export_extras=False,
        export_texcoords=True, export_normals=True, export_tangents=False,
        export_skins=True, export_def_bones=True, export_animations=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True,
        export_frame_range=False, export_anim_slide_to_zero=True,
        export_optimize_animation_size=True)


def read_glb(path):
    """What the written .glb holds: {clip name: seconds}, joints in the skin, triangles."""
    with open(path, "rb") as f:
        f.read(12)
        length, _ = struct.unpack("<I4s", f.read(8))
        doc = json.loads(f.read(length))
    lengths = {}
    for anim in doc.get("animations", []):
        ends = [doc["accessors"][s["input"]]["max"][0] for s in anim["samplers"]]
        lengths[anim["name"]] = max(ends)
    skin = len(doc["skins"][0]["joints"]) if doc.get("skins") else 0
    triangles = sum(doc["accessors"][p["indices"]]["count"] // 3
                    for m in doc["meshes"] for p in m["primitives"])
    return lengths, skin, triangles


def write_notes(path, feet_y):
    """The .tres beside the model: a plain Resource whose metadata the game reads."""
    lines = []
    for name in sorted(clips.CLIPS):
        clip = clips.CLIPS[name]
        fields = ['"length": %.4f' % (clip["frames"] / clips.FPS),
                  '"loop": %s' % ("true" if clip["loop"] else "false")]
        if "gait" in clip:
            fields.append('"ground_speed": %.3f' % clip["gait"].ground_speed)
            fields.append('"from_speed": %.2f' % clip["from_speed"])
        lines.append('"%s": { %s }' % (name, ", ".join(fields)))
    text = "\n".join([
        '[gd_resource type="Resource" format=3]',
        "",
        "[resource]",
        'metadata/built_by = "tools/blender/build_gnome_anims.py"',
        "metadata/feet_y = %.3f" % feet_y,
        "metadata/clips = {",
        ",\n".join(lines),
        "}",
        "",
    ])
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def main():
    parser = argparse.ArgumentParser(prog="build_gnome_anims.py")
    parser.add_argument("out", nargs="?", default=DEFAULT_OUT)
    parser.add_argument("--blend", help="also write a copy of the rig file with the clips in it")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    out = os.path.abspath(args.out)
    source = bpy.data.filepath

    scene = bpy.context.scene
    scene.render.fps = clips.FPS
    armature, body = find_character()
    # Repairs to the mesh's own bookkeeping (the exporter warns about them otherwise). In
    # memory only: the file this was started on is not saved.
    if body.data.validate(verbose=False):
        print("note  the body's mesh data needed repairs; made in memory for this export")
    rig = Rig(armature, body)
    rest = clips.setup(rig)
    measure = Measure(rig)
    sole = measure.lowest()                            # the rest pose stands on its soles
    print("rest  leg %.3f m, ankles %.3f m off centre, soles at z %+.3f, head top %.3f" % (
        rest.leg, rest.ankle_x, sole, rest.head_top))
    joint = rest.toe_joint
    checks = Checks()
    checks.need(abs(joint.y - clips.JOINT_TO_ANKLE.y) <= 0.003 and abs(joint.z - clips.JOINT_TO_ANKLE.z) <= 0.003,
                "the toe joint is where the clips hinge the foot (measured %.3f back, %.3f up)" % (joint.y, joint.z))
    toe = armature.data.bones["DEF-toe.L"]
    crease = armature.matrix_world @ toe.head_local - armature.matrix_world @ toe.tail_local
    checks.need(abs(crease.y - clips.CREASE_TO_BALL.y) <= 0.003 and abs(crease.z - clips.CREASE_TO_BALL.z) <= 0.003,
                "the toe crease is where the clips hinge the toes (measured %.3f back, %.3f up from it to the ball)" % (
                    crease.y, crease.z))

    clips.build(rig)
    kinds = {"idle": check_idle, "air": check_air, "land": check_land}
    for name, clip in clips.CLIPS.items():
        rig.show(name)
        check = check_gait if "gait" in clip else kinds[clip["kind"]]
        check(name, rig, scene, measure, rest, sole, checks)
    # the one-shots hand over without a jump in the pose
    check_seam(rig, scene, ("windup", clips.WINDUP_FRAMES), ("jump", 0), checks)
    check_seam(rig, scene, ("jump", clips.JUMP_FRAMES), ("fall", 0), checks)
    check_seam(rig, scene, ("land", clips.LAND_FRAMES), ("idle", 0), checks)
    if checks.failed:
        print("%d check(s) failed; nothing exported" % checks.failed)
        sys.exit(1)

    # Exported beside nothing the game reads, and moved into place only once the written
    # file has been read back and holds what it should.
    staging = tempfile.mkdtemp(prefix="gnome_anims_")
    staged = os.path.join(staging, "gnome.glb")
    export_glb(rig, scene, staged)
    lengths, skin, triangles = read_glb(staged)
    for name, clip in clips.CLIPS.items():
        want = clip["frames"] / clips.FPS
        checks.need(name in lengths and abs(lengths[name] - want) < 0.5 / clips.FPS,
                    "exported clip %s is %.4f s long (the file has %s)" % (
                        name, want, "%.4f" % lengths[name] if name in lengths else "no such clip"))
    checks.need(set(lengths) == set(clips.CLIPS), "the file holds these clips and no others: %s" % sorted(lengths))
    if checks.failed:
        shutil.rmtree(staging, ignore_errors=True)
        print("%d check(s) failed on the exported file; the game's model is left as it was" % checks.failed)
        sys.exit(1)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    shutil.move(staged, out)
    shutil.rmtree(staging, ignore_errors=True)
    notes = os.path.splitext(out)[0] + "_anim.tres"
    write_notes(notes, sole)
    print("wrote %s (%d bytes, %d joints, %d triangles)" % (out, os.path.getsize(out), skin, triangles))
    print("wrote %s (%s)" % (notes, ", ".join(
        "%s covers %.3f m/s at its own rate" % (name, clip["gait"].ground_speed)
        for name, clip in clips.CLIPS.items() if "gait" in clip)))

    if args.blend:
        rig.show("run")
        scene.frame_start, scene.frame_end = 0, clips.CLIPS["run"]["frames"]
        scene.frame_set(0)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.blend), copy=True)
        print("wrote %s (a copy; %s was not saved)" % (os.path.abspath(args.blend), source))


main()
