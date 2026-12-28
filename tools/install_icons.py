"""Brings the icon set (one picture per item, spell and skill) from the art
source folder into the game.

Reads the set's own list, `icons.json` (name to file, by kind), copies every
picture to assets/ui/icons/<kind>/ and writes data/icons.json, the list the
game reads (scripts/icons.gd). Nothing else names an icon: no item file, spell
row or skill row is edited, so a new set is one run of this.

    python tools/install_icons.py [<the icon folder>]

Run `godot --headless --path . --import` after it, then tools/check_icons.gd,
which fails on an item, spell or skill with no picture and on a picture
nothing uses.
"""
import json
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = r"F:\Projects\Project_Dawn_Source\astra\ui\icons"
KINDS = ("items", "spells", "skills")
PICTURES = os.path.join(ROOT, "assets", "ui", "icons")
LIST = os.path.join(ROOT, "data", "icons.json")


def main() -> int:
    source = sys.argv[1] if len(sys.argv) > 1 else SOURCE
    with open(os.path.join(source, "icons.json"), encoding="utf-8") as f:
        listed = json.load(f)
    out = {}
    copied = 0
    for kind in KINDS:
        folder = os.path.join(PICTURES, kind)
        os.makedirs(folder, exist_ok=True)
        wanted = set()
        out[kind] = {}
        for name, rel in sorted(listed[kind].items()):
            src = os.path.join(source, rel)
            if not os.path.isfile(src):
                print("MISSING %s: %s" % (name, src))
                return 1
            file = os.path.basename(rel)
            wanted.add(file)
            shutil.copyfile(src, os.path.join(folder, file))
            out[kind][name] = "res://assets/ui/icons/%s/%s" % (kind, file)
            copied += 1
        # A picture the set no longer lists goes, with its import file.
        for file in os.listdir(folder):
            if file.endswith(".png") and file not in wanted:
                os.remove(os.path.join(folder, file))
                stale = os.path.join(folder, file + ".import")
                if os.path.isfile(stale):
                    os.remove(stale)
                print("removed %s/%s" % (kind, file))
    with open(LIST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("%d icons installed (%s)" % (copied, ", ".join("%d %s" % (len(out[k]), k) for k in KINDS)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
