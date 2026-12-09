# Joins folders of numbered pictures into one MP4, one folder after another.
#
#   blender --background --factory-startup --python tools/blender/frames_to_mp4.py -- \
#       <out.mp4> <frames a second> <folder> [<folder> ...]
#
# Each folder's pictures are played in name order (tools/film_race_model.gd writes
# f_00001.jpg and so on). The first picture sets the size. H.264, no sound: the same
# settings preview_gnome_anims.py writes its videos with.

import os
import sys

import bpy


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    video, fps, folders = args[0], int(args[1]), args[2:]
    scene = bpy.context.scene
    editor = scene.sequence_editor_create()
    strips = editor.strips if hasattr(editor, "strips") else editor.sequences
    start = 1
    size = None
    for i, folder in enumerate(folders):
        stills = sorted(f for f in os.listdir(folder) if f.lower().endswith((".jpg", ".png")))
        if not stills:
            sys.exit("no pictures in %s" % folder)
        strip = strips.new_image(name="take%d" % i, filepath=os.path.join(folder, stills[0]),
                                 channel=1, frame_start=start)
        for still in stills[1:]:
            strip.elements.append(still)
        if size is None:
            picture = bpy.data.images.load(os.path.join(folder, stills[0]))
            size = tuple(picture.size)
            bpy.data.images.remove(picture)
        start += len(stills)
    scene.render.use_sequencer = True
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.fps = fps
    scene.frame_start, scene.frame_end = 1, start - 1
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
    print("wrote", video, os.path.getsize(video), "bytes,", start - 1, "frames at", fps)


main()
