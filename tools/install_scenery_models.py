"""Brings finished scenery from the art source folder into the game.

A .glb comes with its pictures' file names in it; the game dresses every model
itself (scripts/zone/scenery_models.gd), so the pictures are taken out of the
model file and copied once to assets/textures/scenery/. A model's solids file
is left alone (the server holds the same solids) unless --solids is given and
the folder brings its own, as the skeletons' did when they were laid down
(astra/bones/export_v3): then run tools/export_obstacles.gd for both repos and
raise the minimum client.

    python tools/install_scenery_models.py <art folder> [kind ...] [--solids]

The art folder holds <kind>_<n>.glb and the .png files. With kinds named, only
those models are copied (the pictures always are).
"""
import json
import os
import re
import shutil
import struct
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")


LEVELS = ("near", "mid", "far")


def name_levels(doc):
    """Each mesh node called by its level alone; a model's only mesh is near."""
    nodes = [n for n in doc["nodes"] if "mesh" in n]
    for node in nodes:
        level = node.get("name", "").rsplit("_", 1)[-1]
        node["name"] = level if level in LEVELS else "near"
    names = [n["name"] for n in nodes]
    if len(set(names)) != len(names):
        raise SystemExit("two meshes at one level: %s" % names)


def strip_pictures(data):
    """The .glb with no image, texture or sampler in it, its materials bare."""
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + length])
    for key in ("images", "textures", "samplers"):
        doc.pop(key, None)
    for material in doc.get("materials", []):
        name = material["name"]
        material.clear()
        material["name"] = name
    name_levels(doc)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    rest = data[20 + length:]
    return (struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest))
            + struct.pack("<I4s", len(text), b"JSON") + text + rest)


def one_solid_a_line(doc):
    """The solids file as tools/blender/export_scenery.py writes it."""
    head = ",\n".join('  "%s": %s' % (k, json.dumps(v)) for k, v in doc.items() if k != "solids")
    rows = ",\n".join("    " + json.dumps(solid) for solid in doc["solids"])
    return '{\n' + head + ',\n  "solids": [\n' + rows + "\n  ]\n}\n"


def main():
    solids = "--solids" in sys.argv
    source, kinds = sys.argv[1], set(sys.argv[2:]) - {"--solids"}
    pictures = os.path.join(ROOT, "textures", "scenery")
    os.makedirs(pictures, exist_ok=True)
    models = 0
    for name in sorted(os.listdir(source)):
        path = os.path.join(source, name)
        if name.endswith(".png"):
            shutil.copyfile(path, os.path.join(pictures, name))
            print("picture", name)
            continue
        match = re.fullmatch(r"([a-z_]+)_(\d+)\.glb", name)
        if not match or (kinds and match[1] not in kinds):
            continue
        folder = os.path.join(ROOT, "models", "scenery", match[1])
        os.makedirs(folder, exist_ok=True)
        with open(path, "rb") as f:
            data = strip_pictures(f.read())
        with open(os.path.join(folder, name), "wb") as f:
            f.write(data)
        beside = name.replace(".glb", ".solids.json")
        if solids and os.path.exists(os.path.join(source, beside)):
            with open(os.path.join(source, beside), encoding="utf-8") as f:
                read = json.load(f)
            with open(os.path.join(folder, beside), "w", encoding="utf-8", newline="\n") as f:
                f.write(one_solid_a_line(read))
        models += 1
    print("%d models" % models)


if __name__ == "__main__":
    main()
