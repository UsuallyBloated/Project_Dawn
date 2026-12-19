"""Brings finished creatures from the art source folder into the game.

Every creature in CREATURES: its .glb goes to assets/models/creatures/ with the
picture taken out, the pictures (a coat each) to assets/textures/creatures/, and
how long its clips are and how fast its gaits cover the ground, from the .glb
and the .notes.json beside it, into data/creature_clips.gd. Which mob wears
what is data/creature_models.gd.

    python tools/install_creature_models.py [<the astra folder>]

Run `godot --headless --path . --import` after it.
"""
import json
import os
import shutil
import struct
import sys

ASTRA = sys.argv[1] if len(sys.argv) > 1 else "F:/Projects/Project_Dawn_Source/astra"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MODELS = os.path.join(ROOT, "assets", "models", "creatures")
PICTURES = os.path.join(ROOT, "assets", "textures", "creatures")
# The approved version of each, and the .glb files in it.
CREATURES = {
    "wolf/export_v2": ["wolf"],
    "rat/export_v2": ["field_rat", "plague_rat"],
    "skeleton/export_v2": ["decrepit", "rotting", "champion"],
    "zombie/export_v3": ["plagued", "barrow"],
    "bear/export_v2": ["black_bear", "brown_bear"],
    "boar/export_v2": ["boar"],
    "bat/export_v2": ["bat"],
    "gnoll/export_v2": ["raider", "brute"],
    "spider/export": ["spider"],
    "snake/export": ["grass_snake", "viper"],
    "shade/export_v2": ["wandering_shade", "barrow_shade", "ancient_wraith"],
    "bone_colossus/export": ["bone_colossus"],
    "rotfang/export_v2": ["rotfang"],
    "sable/export": ["sable"],
    "greth/export_v2": ["greth"],
    "crawler/export_v2": ["crawler"],
    "undying/export_v2": ["undying"],
    "human/export_v2": ["bandit_scout"],
}
# One picture each, mipmapped and compressed: Godot leaves both off until the
# editor has seen a picture in a 3D scene, which nothing built by code is.
IMPORT = {"compress/mode": "2", "mipmaps/generate": "true", "detect_3d/compress_to": "0"}


def split(data):
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + length])
    return doc, data[20 + length + 8:]


def view(doc, blob, index):
    v = doc["bufferViews"][index]
    return blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]


def strip(doc, blob):
    """The .glb without its pictures, and the pictures: name to bytes."""
    pictures = {}
    gone = set()
    for image in doc.pop("images", []):
        if image.get("mimeType") != "image/png":
            raise SystemExit("not a png: %s" % image)
        pictures[image["name"]] = view(doc, blob, image["bufferView"])
        gone.add(image["bufferView"])
    doc.pop("textures", None)
    doc.pop("samplers", None)
    for m in doc["materials"]:
        for part in (m, m.get("pbrMetallicRoughness", {})):
            for key in [k for k in part if k.endswith("Texture")]:
                del part[key]
    # The other views close up over the gaps.
    out, views, moved = b"", [], {}
    for i, v in enumerate(doc["bufferViews"]):
        if i in gone:
            continue
        moved[i] = len(views)
        piece = view(doc, blob, i)
        out += b"\0" * (-len(out) % 4)
        views.append(dict(v, byteOffset=len(out)))
        out += piece
    doc["bufferViews"] = views
    for a in doc["accessors"]:
        if "bufferView" in a:
            a["bufferView"] = moved[a["bufferView"]]
    out += b"\0" * (-len(out) % 4)
    doc["buffers"] = [{"byteLength": len(out)}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    glb = struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out))
    glb += struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(out), 0x004E4942) + out
    return glb, pictures


def mend_imports(folder):
    """The IMPORT settings on every picture in `folder`; how many were wrong."""
    fixed = 0
    for name in os.listdir(folder):
        if not name.endswith(".import"):
            continue
        path = os.path.join(folder, name)
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")
        new = [("%s=%s" % (l.split("=")[0], IMPORT[l.split("=")[0]]) if l.split("=")[0] in IMPORT else l) for l in lines]
        if new != lines:
            fixed += 1
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write("\n".join(new))
    return fixed


def clips_of(doc, notes):
    """Each clip's length, its gait's ground speed, and when its blow lands."""
    said = {c["name"]: c for c in notes["clips"]}
    out = {}
    for a in doc["animations"]:
        c = said.get(a["name"], {})
        length = max(doc["accessors"][s["input"]]["max"][0] for s in a["samplers"])
        out[a["name"]] = {"length": round(length, 4), "speed": c.get("ground_speed", 0), "impact": c.get("impact")}
    return out


def size_of(doc):
    top, long, wide = 0.0, 0.0, 0.0
    for m in doc["meshes"]:
        for p in m["primitives"]:
            a = doc["accessors"][p["attributes"]["POSITION"]]
            top = max(top, a["max"][1])
            long = max(long, a["max"][2], -a["min"][2])
            wide = max(wide, a["max"][0], -a["min"][0])
    return {"height": round(top, 3), "reach": round(max(long, wide), 3)}


def main():
    os.makedirs(MODELS, exist_ok=True)
    os.makedirs(PICTURES, exist_ok=True)
    table = {}
    for folder, names in CREATURES.items():
        source = os.path.join(ASTRA, folder)
        for name in names:
            with open(os.path.join(source, name + ".glb"), "rb") as f:
                doc, blob = split(f.read())
            notes_path = os.path.join(source, name + ".notes.json")
            if not os.path.exists(notes_path):
                notes_path = os.path.join(source, folder.split("/")[0] + ".notes.json")
            with open(notes_path, encoding="utf-8") as f:
                notes = json.load(f)
            table[name] = dict(size_of(doc), clips=clips_of(doc, notes))
            glb, pictures = strip(doc, blob)
            with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
                f.write(glb)
            for picture, data in pictures.items():
                with open(os.path.join(PICTURES, picture + ".png"), "wb") as f:
                    f.write(data)
        # More coats for the same body (the wolves).
        for extra in os.listdir(source):
            if extra.endswith(".png"):
                shutil.copyfile(os.path.join(source, extra), os.path.join(PICTURES, extra))
    with open(os.path.join(ROOT, "data", "creature_clips.gd"), "w", newline="\n") as f:
        f.write("class_name CreatureClips\n\n# Written by tools/install_creature_models.py from the models; do not edit.\n")
        f.write("# Each model: its height and its furthest reach from its middle (metres), and\n")
        f.write("# each clip's length (s), ground speed (m/s) and when its blow lands (s).\n")
        f.write("const ALL := {\n")
        for name in sorted(table):
            f.write("\t%s: %s,\n" % (json.dumps(name), json.dumps(table[name], sort_keys=True)))
        f.write("}\n")
    fixed = mend_imports(PICTURES)
    print("%d models; %d import settings mended (run this again after a first --import)" % (len(table), fixed))


if __name__ == "__main__":
    main()
