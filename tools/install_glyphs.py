"""Brings the Rime Iron glyph set (empty-slot marks, class emblems, status
marks, pointers, the list row's hover and the spin arrows) from the art source
folder into the game.

Reads the set's own list, `glyphs.json` (id to file, by folder):

- `slots/` and `kit/` are part of the frame kit: each picture goes to
  assets/ui/rime/ and gets an entry in data/rime_kit.json's pieces, so the UI
  colour picker turns it with the rest (RimeTheme.tinted). A slot mark is the
  piece `mark_<slot>`; a kit entry keeps its own id, and one with a hover
  picture gets a second piece, `<id>_hover`.
- `classes/` and `status/` keep their colours: each goes to
  assets/ui/glyphs/<kind>/ and is listed in data/glyphs.json, the list the
  game reads (scripts/glyphs.gd).

    python tools/install_glyphs.py [<the glyph folder>]

Run `godot --headless --path . --import` after it, then
tools/author_rime_theme.gd (the theme carries the marks) and
tools/check_glyphs.gd.
"""
import json
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = r"F:\Projects\Project_Dawn_Source\astra\ui\glyphs"
KIT_DIR = os.path.join(ROOT, "assets", "ui", "rime")
KIT_LIST = os.path.join(ROOT, "data", "rime_kit.json")
GLYPH_DIR = os.path.join(ROOT, "assets", "ui", "glyphs")
GLYPH_LIST = os.path.join(ROOT, "data", "glyphs.json")
# Folders that keep their own colours, and the kind each is listed under.
COLOURED = {"classes": "classes", "status": "status"}
# What a kit piece that nothing is laid out inside says about its edges.
FIXED = {"left": "fixed", "top": "fixed", "right": "fixed", "bottom": "fixed"}


def kit_piece(file: str, kind: str, entry: dict) -> dict:
    """A glyph as the kit lists its own pieces."""
    size = entry["size"]
    piece = {
        "file": file,
        "kind": kind,
        "size": size,
        "nine_slice_margins": entry.get("nine_slice_margins", [0, 0, 0, 0]),
        "content_margins": entry.get("content_margins", [0, 0, 0, 0]),
        "edges": entry.get("edges", FIXED),
        "minimum_size": entry.get("minimum_size", size),
    }
    if "hotspot" in entry:
        piece["hotspot"] = entry["hotspot"]
    return piece


def main() -> int:
    source = sys.argv[1] if len(sys.argv) > 1 else SOURCE
    with open(os.path.join(source, "glyphs.json"), encoding="utf-8") as f:
        listed = json.load(f)
    with open(KIT_LIST, encoding="utf-8") as f:
        kit = json.load(f)
    # Start from the kit without last run's glyphs, so one the set dropped goes.
    stale = [name for name, p in kit["pieces"].items() if p.get("from_glyphs")]
    for name in stale:
        del kit["pieces"][name]
    coloured = {kind: {} for kind in COLOURED.values()}
    wanted = {kind: set() for kind in COLOURED.values()}
    counts = {"marks": 0, "kit": 0}

    def to_kit(name: str, rel: str, kind: str, entry: dict) -> None:
        src = os.path.join(source, rel)
        if not os.path.isfile(src):
            raise FileNotFoundError(src)
        file = os.path.basename(rel)
        if kind == "mark":
            file = "mark_" + file
        shutil.copyfile(src, os.path.join(KIT_DIR, file))
        piece = kit_piece(file, kind, entry)
        piece["from_glyphs"] = True
        kit["pieces"][name] = piece

    for glyph, entry in sorted(listed.items()):
        rel = entry["file"]
        folder = rel.split("/")[0]
        try:
            if folder == "slots":
                to_kit("mark_" + glyph, rel, "mark", entry)
                counts["marks"] += 1
            elif folder == "kit":
                to_kit(glyph, rel, "glyph", entry)
                if "hover" in entry:
                    to_kit(glyph + "_hover", entry["hover"], "glyph", entry)
                counts["kit"] += 1
            elif folder in COLOURED:
                kind = COLOURED[folder]
                src = os.path.join(source, rel)
                if not os.path.isfile(src):
                    raise FileNotFoundError(src)
                out_dir = os.path.join(GLYPH_DIR, kind)
                os.makedirs(out_dir, exist_ok=True)
                file = os.path.basename(rel)
                shutil.copyfile(src, os.path.join(out_dir, file))
                wanted[kind].add(file)
                coloured[kind][glyph] = "res://assets/ui/glyphs/%s/%s" % (kind, file)
            else:
                print("UNKNOWN FOLDER %s for %s" % (folder, glyph))
                return 1
        except FileNotFoundError as missing:
            print("MISSING %s: %s" % (glyph, missing))
            return 1

    # A coloured picture the set no longer lists goes, with its import file.
    for kind, files in wanted.items():
        folder = os.path.join(GLYPH_DIR, kind)
        for file in os.listdir(folder):
            if file.endswith(".png") and file not in files:
                os.remove(os.path.join(folder, file))
                gone = os.path.join(folder, file + ".import")
                if os.path.isfile(gone):
                    os.remove(gone)
                print("removed %s/%s" % (kind, file))
    for name in stale:
        if name not in kit["pieces"]:
            print("dropped kit piece %s" % name)

    with open(KIT_LIST, "w", encoding="utf-8", newline="\n") as f:
        # Two spaces, as the kit's own list is written: only the glyphs differ.
        json.dump(kit, f, indent=2, ensure_ascii=False)
        f.write("\n")
    with open(GLYPH_LIST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(coloured, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("glyphs installed: %d slot marks and %d kit entries into the kit, %s" % (
        counts["marks"], counts["kit"], ", ".join("%d %s" % (len(v), k) for k, v in coloured.items())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
