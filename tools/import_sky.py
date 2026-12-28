"""Brings the sky as the art agent designed it into the game's own files.

From <astra>/sky (its textures and palette.json, drawn there by sky_preview.py):
  assets/textures/sky/*.png   the cloud banks round the horizon, the clouds
                              overhead, the moon's face, the galaxy's band
  data/sky_palette.gd         the sky's colours by the sun's height
                              (autoloads/time_of_day.gd blends them,
                              assets/materials/sky.gdshader paints them)

    python tools/import_sky.py [<the sky folder>]
"""
import json
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEXTURES = ["clouds_banks", "clouds_overhead", "moon", "galaxy"]
# How the engine keeps them: compressed for the card in the better of its two
# ways (the clouds' channels are data, and banding shows in a sky), with mipmaps.
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/textures/sky/%s.png"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map=0
mipmaps/generate=true
roughness/mode=0
process/fix_alpha_border=false
detect_3d/compress_to=0
"""
COLOURS = ["zenith", "mid", "horizon", "horizon_sunward", "sun_glow", "sun_disc", "cloud_lit", "cloud_shade", "cloud_edge",
           "fog", "sunlight", "ambient"]
NUMBERS = ["sunlight_energy", "ambient_energy", "glow_strength", "star_visibility"]


def colour(text):
    r, g, b = (int(text[i:i + 2], 16) / 255 for i in (1, 3, 5))
    return "Color(%.3f, %.3f, %.3f)" % (r, g, b)


def fields(row, names):
    return ", ".join('"%s": %s' % (n, colour(row[n]) if isinstance(row[n], str) else "%g" % row[n]) for n in names if n in row)


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else "F:/Projects/Project_Dawn_Source/astra/sky"
    folder = os.path.join(ROOT, "assets", "textures", "sky")
    os.makedirs(folder, exist_ok=True)
    for name in TEXTURES:
        shutil.copyfile(os.path.join(source, "textures", name + ".png"), os.path.join(folder, name + ".png"))
        settings = os.path.join(folder, name + ".png.import")
        if not os.path.exists(settings):
            with open(settings, "w", encoding="utf-8", newline="\n") as f:
                f.write(IMPORT % name)
    with open(os.path.join(source, "palette.json"), encoding="utf-8") as f:
        palette = json.load(f)
    out = ["class_name SkyPalette", "",
           "# Made by tools/import_sky.py from the art agent's palette.json: do not edit.",
           "# The sky's colours by the sun's height in degrees, lowest first; between two",
           "# rows the clock blends (autoloads/time_of_day.gd). The colours are as painted",
           "# (sRGB), and the sky shader does its sums in them.", "", "const ROWS := ["]
    for row in palette["rows"]:
        out.append('\t{"height": %g, %s,\n\t\t%s},' % (row["height"], fields(row, COLOURS), fields(row, NUMBERS)))
    out += ["]", "", "# The full moon's light on the ground.",
            'const MOONLIGHT := {"colour": %s, "energy": %g}' % (colour(palette["moonlight"]["colour"]), palette["moonlight"]["energy"]), "",
            "# What a sky wholly clouded over turns to by day, and how much sunlight it leaves.",
            "const OVERCAST := {%s}" % fields(palette["overcast"], COLOURS),
            "const OVERCAST_SUNLIGHT := %g" % palette["overcast"]["sunlight_multiplier"], ""]
    with open(os.path.join(ROOT, "data", "sky_palette.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print("%d textures and %d rows of the palette" % (len(TEXTURES), len(palette["rows"])))


if __name__ == "__main__":
    main()
