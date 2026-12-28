# Renders one of the gnome's clips to look at: a contact sheet and a looping video.
#
#   blender --background --factory-startup --disable-autoexec \
#       <Project_Dawn_Source>/models/characters/gnome/gnome.blend \
#       --python tools/blender/preview_gnome_anims.py -- <clip> <out dir> [numbers]
#
# <out dir> must be an absolute path. It builds the clips fresh from gnome_clips.py (the
# rig file is never saved) and writes:
#
#   <clip>_sheet.png     eight poses across the clip, from the side, front, quarter and back
#   <clip>_preview.mp4   side and front views looping. A running gait is shown as the game
#                        plays it (SHOW_SPEED: the clip sped up to the body's speed, since
#                        that is what a player sees, not the clip's own rate), then at half
#                        that, with a close strip of the feet along the bottom. A jump's
#                        clip is shown as one whole jump. A look is shown as the game plays
#                        its stand (a loop, a look, a loop, the stand's other look, a loop),
#                        and a shift of weight as the game plays both stands: that on each
#                        foot in turn, with the weight going over between.
#
# With `numbers` it renders nothing and prints the left leg every half frame instead: how
# straight it is, the knee's bend, the thigh's and shin's angles, where the ankle is and
# what touches the ground. That table is how a gait is tuned.
#
# Workbench renders in placeholder colours; the ground is put at the soles (the gnome's
# soles sit a little under its origin).

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gnome_clips as clips  # noqa: E402
from anim_measure import Measure, half_frames  # noqa: E402
from rigify_keys import Rig, find_character  # noqa: E402

TILE = (300, 380)            # one pose on the sheet
VIEW = (420, 532)            # one view in the video
STRIP_HEIGHT = 300           # the feet strip under the video's two views
# Metres a second each gait is shown at: the game's run speed, and a stroll.
SHOW_SPEED = {"run": 5.0, "walk": 1.0}
SHOW_SECONDS = 4.0           # of video at each of the two speeds
# The jump's clips are shown as one jump, the body raised along the game's own arc (player.gd:
# 7 m/s up, 20 m/s2 down), since the clips key only what the limbs do against it.
JUMP_CLIPS = ("windup", "jump", "fall", "land")
STAND_FRAMES = 12            # of the idle before and after the jump, at its own rate


def stand_sequence(name):
    """(clip, clip frame, height) for each frame of the stand's video, as the game hands its
    clips on, with a plain loop between any two. For a look: a loop of its stand, a look, a
    loop, the stand's other look, a loop. For a shift of weight: that on one foot, the weight
    going over, the same on the other foot, and the weight coming back, so the video loops."""
    def looks_from(stand):
        order = []
        for n, c in clips.CLIPS.items():
            if c.get("from_idle") == stand and c["to_idle"] == stand:
                order += [stand, n]
        return order + [stand]

    clip = clips.CLIPS[name]
    if clip["from_idle"] == clip["to_idle"]:
        order = looks_from(clip["from_idle"])
    else:
        order, stand = [], "idle"
        for _ in range(2):
            shift = next(n for n, c in clips.CLIPS.items()
                         if c.get("from_idle") == stand and c["to_idle"] != stand)
            order += looks_from(stand) + [shift]
            stand = clips.CLIPS[shift]["to_idle"]
    return [(c, float(f), 0.0) for c in order for f in range(clips.CLIPS[c]["frames"])]


def jump_sequence():
    """(clip, clip frame, height) for each frame of a jump's video: a stand, the wind-up on
    the ground, the jump on the arc, the landing, a stand; twice, the second time at half
    speed."""
    once = [("idle", float(f), 0.0) for f in range(STAND_FRAMES)]
    once += [("windup", float(f), 0.0) for f in range(clips.WINDUP_FRAMES)]
    for f in range(clips.JUMP_FRAMES + 1):
        once.append(("jump", float(f), clips.jump_height(f)))
    once += [("land", float(f), 0.0) for f in range(1, clips.LAND_FRAMES + 1)]
    once += [("idle", float(f), 0.0) for f in range(1, STAND_FRAMES)]
    slow = [step for step in once for _ in range(2)]
    return once + once + slow


def aim(cam, centre, yaw_deg, tilt_deg, dist=6.0):
    yaw, tilt = math.radians(yaw_deg), math.radians(tilt_deg)
    back = Vector((math.sin(yaw) * math.cos(tilt), -math.cos(yaw) * math.cos(tilt), math.sin(tilt)))
    cam.location = Vector(centre) + back * dist
    cam.rotation_euler = (math.radians(90.0) - tilt, 0.0, yaw)


def make_camera(scene, name, yaw_deg, tilt_deg, scale=1.45, centre=(0.0, 0.0, 0.52)):
    """An orthographic camera; `scale` is the metres across the longer side of the picture."""
    data = bpy.data.cameras.new(name)
    data.type = "ORTHO"
    data.ortho_scale = scale
    data.clip_end = 30.0
    cam = bpy.data.objects.new(name, data)
    scene.collection.objects.link(cam)
    aim(cam, centre, yaw_deg, tilt_deg)
    return cam


def render_pixels(scene, out, cam, size, at):
    """One picture of the clip at frame `at` (which may fall between two frames)."""
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.frame_set(int(at), subframe=at - int(at))
    path = os.path.join(out, "_tile.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    arr = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
    bpy.data.images.remove(img)
    os.remove(path)
    return arr


def save_pixels(arr, path):
    out = bpy.data.images.new("preview_out", width=arr.shape[1], height=arr.shape[0], alpha=True)
    out.pixels = arr.ravel().tolist()
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)


def print_numbers(scene, name, measure, rest, sole):
    clip = clips.CLIPS[name]
    gait = clip.get("gait")
    print("NUM  %s: %d frames%s" % (name, clip["frames"], "" if gait is None else
          ", on the ground %.2f of the cycle, %.3f m/s at its own rate, %.2f m a cycle" % (
              gait.stance, gait.ground_speed, gait.ground_speed * gait.frames / clips.FPS)))
    for frame, sub, phase in half_frames(clip["frames"]):
        scene.frame_set(frame, subframe=sub)
        leg = measure.leg("L", rest.leg)
        where = "" if gait is None else ("ground" if phase < gait.stance else "air")
        print("NUM  f%05.1f %-6s straight %.3f knee %5.1f | thigh %+6.1f shin %+6.1f | ankle ahead %+.3f z %.3f | foot %+.3f toes %+.3f over the ground | knee out %+.3f | head %.3f" % (
            frame + sub, where, leg["straight"], leg["knee"], leg["thigh"], leg["shin"],
            leg["ankle_ahead"], leg["ankle_z"],
            measure.lowest(("DEF-foot",), "L") - sole, measure.lowest(("DEF-toe",), "L") - sole,
            leg["knee_out"], measure.rig.world("DEF-spine.006", True).z))


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    numbers = len(args) == 3 and args[2] == "numbers"
    if len(args) not in (2, 3) or args[0] not in clips.CLIPS or not os.path.isabs(args[1]) or (
            len(args) == 3 and not numbers):
        raise SystemExit("usage: ... -- <%s> <absolute out dir> [numbers]" % "|".join(clips.CLIPS))
    name, out = args[0], args[1]
    os.makedirs(out, exist_ok=True)
    frames = clips.CLIPS[name]["frames"]
    gait = clips.CLIPS[name].get("gait")

    scene = bpy.context.scene
    scene.render.fps = clips.FPS
    armature, body = find_character()
    body.data.validate(verbose=False)
    rig = Rig(armature, body)
    rest = clips.setup(rig)
    measure = Measure(rig)
    sole = measure.lowest()
    clips.build(rig)
    rig.show(name)
    if numbers:
        print_numbers(scene, name, measure, rest, sole)
        return

    # ---- the stage ----------------------------------------------------------
    for obj in scene.objects:
        obj.hide_render = obj is not body
    ground_mesh = bpy.data.meshes.new("preview_ground")
    ground_mesh.from_pydata([(-3, -3, sole), (3, -3, sole), (3, 3, sole), (-3, 3, sole)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("preview_ground", ground_mesh)
    scene.collection.objects.link(ground)
    ground.color = (0.52, 0.56, 0.48, 1.0)
    body.color = (0.86, 0.66, 0.50, 1.0)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"    # the video pass must not grade twice
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "OBJECT"
    shading.show_shadows = True
    shading.show_cavity = True
    if scene.world is None:
        scene.world = bpy.data.worlds.new("preview_world")
    scene.world.color = (0.80, 0.82, 0.84)
    side = make_camera(scene, "preview_side", 90.0, 4.0)
    front = make_camera(scene, "preview_front", 0.0, 6.0)
    # the jump's video needs room above the head for the arc's 1.2 m
    side_video, front_video = side, front
    if name in JUMP_CLIPS:
        side_video = make_camera(scene, "preview_side_tall", 90.0, 4.0, 2.6, (0.0, 0.0, 1.15))
        front_video = make_camera(scene, "preview_front_tall", 0.0, 6.0, 2.6, (0.0, 0.0, 1.15))
    quarter = make_camera(scene, "preview_quarter", 35.0, 14.0)
    back = make_camera(scene, "preview_back", 180.0, 10.0)
    strip_cam = make_camera(scene, "preview_feet", 90.0, 3.0, 0.84, (0.0, 0.05, 0.125))

    # ---- the sheet: eight poses, four views ---------------------------------
    poses = [i * frames / 8.0 for i in range(8)]
    rows = [np.concatenate([render_pixels(scene, out, cam, TILE, at) for at in poses], axis=1)
            for cam in (side, front, quarter, back)]
    sheet = np.concatenate(list(reversed(rows)), axis=0)          # image rows run bottom-up
    save_pixels(sheet, os.path.join(out, name + "_sheet.png"))
    print("wrote", os.path.join(out, name + "_sheet.png"))

    # ---- the video: the clip's frame for each frame of video ----------------
    steps = None
    if name in JUMP_CLIPS:
        steps = jump_sequence()
        times = [s[1] for s in steps]
        print("video: a standing jump, wound up and on the game's arc, twice at its own speed, then at half")
    elif "from_idle" in clips.CLIPS[name]:
        steps = stand_sequence(name)
        times = [s[1] for s in steps]
        print("video: the stand as the game plays it, %.0f seconds" % (len(steps) / clips.FPS))
    elif gait is None:
        times = [float(f) for f in range(frames)] * 3
    else:
        rate = SHOW_SPEED[name] / gait.ground_speed      # clip frames a frame of video
        count = int(SHOW_SECONDS * clips.FPS)
        times = [(k * rate) % frames for k in range(count)]
        times += [(k * rate * 0.5) % frames for k in range(count)]
        print("video: %s at %.1f m/s (the clip %.2f times its own rate), then at half that" % (
            name, SHOW_SPEED[name], rate))
    stills = []
    shown, base_z = name, armature.location.z
    for k, at in enumerate(times):
        if steps is not None:
            clip, _, height = steps[k]
            if clip != shown:
                rig.show(clip)
                shown = clip
            armature.location.z = base_z + height
        picture = np.concatenate([render_pixels(scene, out, side_video, VIEW, at),
                                  render_pixels(scene, out, front_video, VIEW, at)], axis=1)
        if gait is not None:
            under = render_pixels(scene, out, strip_cam, (2 * VIEW[0], STRIP_HEIGHT), at)
            picture = np.concatenate([under, picture], axis=0)    # rows run bottom-up
        still = "_vid_%04d.png" % k
        save_pixels(picture, os.path.join(out, still))
        stills.append(still)
    video = os.path.join(out, name + "_preview.mp4")
    editor = scene.sequence_editor_create()
    strips = editor.strips if hasattr(editor, "strips") else editor.sequences
    strip = strips.new_image(name="loop", filepath=os.path.join(out, stills[0]), channel=1, frame_start=1)
    for still in stills[1:]:
        strip.elements.append(still)
    scene.render.use_sequencer = True
    scene.render.resolution_x = 2 * VIEW[0]
    scene.render.resolution_y = VIEW[1] + (STRIP_HEIGHT if gait is not None else 0)
    scene.frame_start, scene.frame_end = 1, len(stills)
    settings = scene.render.image_settings
    if hasattr(settings, "media_type"):
        settings.media_type = "VIDEO"
    settings.file_format = "FFMPEG"
    scene.render.ffmpeg.format = "MPEG4"
    scene.render.ffmpeg.codec = "H264"
    scene.render.ffmpeg.constant_rate_factor = "HIGH"
    scene.render.ffmpeg.audio_codec = "NONE"
    scene.render.filepath = video
    bpy.ops.render.render(animation=True)
    for still in stills:
        os.remove(os.path.join(out, still))
    print("wrote", video, os.path.getsize(video))


main()
