# Renders one of the gnome's clips to look at: a contact sheet and a looping video.
#
#   blender --background --factory-startup --disable-autoexec \
#       <Project_Dawn_Source>/models/characters/gnome/gnome.blend \
#       --python tools/blender/preview_gnome_anims.py -- <clip> <out dir>
#
# <out dir> must be an absolute path. It builds the clips fresh from gnome_clips.py (the
# rig file is never saved) and writes:
#
#   <clip>_sheet.png     eight poses across the clip, from the side, front, quarter and back
#   <clip>_preview.mp4   side and front views looping, at speed and then at half speed; the
#                        run also has a close strip of the feet along the bottom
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
from anim_measure import Measure  # noqa: E402
from rigify_keys import Rig, find_character  # noqa: E402

TILE = (300, 380)            # one pose on the sheet
VIEW = (420, 532)            # one view in the video
STRIP_HEIGHT = 300           # the feet strip under the video's two views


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


def render_pixels(scene, out, cam, size, frame, subframe=0.0):
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.frame_set(frame, subframe=subframe)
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


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    if len(args) != 2 or args[0] not in clips.CLIPS or not os.path.isabs(args[1]):
        raise SystemExit("usage: ... -- <%s> <absolute out dir>" % "|".join(clips.CLIPS))
    name, out = args
    os.makedirs(out, exist_ok=True)
    frames = clips.CLIPS[name]["frames"]

    scene = bpy.context.scene
    scene.render.fps = clips.FPS
    armature, body = find_character()
    body.data.validate(verbose=False)
    rig = Rig(armature, body)
    clips.setup(rig)
    sole = Measure(rig).lowest()
    clips.build(rig)
    rig.show(name)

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
    quarter = make_camera(scene, "preview_quarter", 35.0, 14.0)
    back = make_camera(scene, "preview_back", 180.0, 10.0)
    strip_cam = make_camera(scene, "preview_feet", 90.0, 3.0, 0.84, (0.0, 0.05, 0.125))

    # ---- the sheet: eight poses, four views ---------------------------------
    poses = [round(i * frames / 8) for i in range(8)]
    rows = [np.concatenate([render_pixels(scene, out, cam, TILE, f) for f in poses], axis=1)
            for cam in (side, front, quarter, back)]
    sheet = np.concatenate(list(reversed(rows)), axis=0)          # image rows run bottom-up
    save_pixels(sheet, os.path.join(out, name + "_sheet.png"))
    print("wrote", os.path.join(out, name + "_sheet.png"))

    # ---- the video ----------------------------------------------------------
    feet = name == "run"
    # a short clip is rendered at every half frame so it can also be shown at half speed
    halves = frames <= 32
    steps = [(k // 2, 0.5 * (k % 2)) for k in range(2 * frames)] if halves else [(f, 0.0) for f in range(frames)]
    stills = []
    for k, (frame, sub) in enumerate(steps):
        picture = np.concatenate([render_pixels(scene, out, side, VIEW, frame, sub),
                                  render_pixels(scene, out, front, VIEW, frame, sub)], axis=1)
        if feet:
            under = render_pixels(scene, out, strip_cam, (2 * VIEW[0], STRIP_HEIGHT), frame, sub)
            picture = np.concatenate([under, picture], axis=0)    # rows run bottom-up
        still = "_vid_%03d.png" % k
        save_pixels(picture, os.path.join(out, still))
        stills.append(still)
    order = stills[::2] * 4 + stills * 3 if halves else stills * 3
    video = os.path.join(out, name + "_preview.mp4")
    editor = scene.sequence_editor_create()
    strips = editor.strips if hasattr(editor, "strips") else editor.sequences
    strip = strips.new_image(name="loop", filepath=os.path.join(out, order[0]), channel=1, frame_start=1)
    for still in order[1:]:
        strip.elements.append(still)
    scene.render.use_sequencer = True
    scene.render.resolution_x = 2 * VIEW[0]
    scene.render.resolution_y = VIEW[1] + (STRIP_HEIGHT if feet else 0)
    scene.frame_start, scene.frame_end = 1, len(order)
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
