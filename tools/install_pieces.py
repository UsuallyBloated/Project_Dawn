"""Brings finished pieces (crates, lamps, boats, signs, bags) from the art
source folder into the game.

Every piece in PIECES: its .glb goes to assets/models/pieces/ with the pictures
taken out and its first material named after the picture it wears, which goes
once to assets/textures/pieces/. Glass keeps the name "glass_emit": the lamps'
panes wear the town's own lit glass. Where each stands is the two builders'
business (tools/blender/town_kit.py, scripts/low_poly.gd `stand_in`); how it is
drawn is scripts/piece_models.gd.

    python tools/install_pieces.py [<the astra folder>]

Run `godot --headless --path . --import` after it, then this and the import
again the first time (it mends the pictures' import settings).
"""
import os
import sys

from install_creature_models import ASTRA, ROOT, mend_imports, split, strip

MODELS = os.path.join(ROOT, "assets", "models", "pieces")
PICTURES = os.path.join(ROOT, "assets", "textures", "pieces")
GLASS = "glass_emit"
# The approved version of each set, and the pieces of it the game draws.
PIECES = {
    "harbour_props/export_v2": [
        "crate_plain", "crate_strapped", "crate_compact", "crate_broken", "barrel_ale", "barrel_fish", "barrel_grey",
        "barrel_water", "bollard_oak", "bollard_oak_hawser", "bollard_stone", "bollard_stone_hawser", "net_frame",
        "basket_empty", "basket_herring", "sack_flour", "sack_grain", "sack_open", "coil_long", "coil_round"],
    "lamps_and_banners/export": [
        "lamp_post_iron", "lamp_post_quay", "wall_lantern_iron", "wall_lantern_ship", "banner_compact",
        "banner_watch", "wall_banner"],
    "small_boats/export": [
        "rowboat_moored_blue", "rowboat_moored_black", "boat_upturned_tar", "boat_upturned_ash", "boat_oar"],
    "signs/export_v2": ["notice_board", "signpost_town", "signpost_weathered", "signpost_wild"],
    "loot_and_bodies/export_v2": ["loot_bag", "loot_bag_rich", "loot_bundle", "body_shroud", "body_shroud_small"],
}


def main():
    os.makedirs(MODELS, exist_ok=True)
    os.makedirs(PICTURES, exist_ok=True)
    count = 0
    for folder, names in PIECES.items():
        for name in names:
            with open(os.path.join(ASTRA, folder, name + ".glb"), "rb") as f:
                doc, blob = split(f.read())
            picture = doc["images"][0]["name"]
            for m in doc["materials"]:
                if m["name"] != GLASS:
                    m["name"] = picture
            glb, pictures = strip(doc, blob)
            with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
                f.write(glb)
            with open(os.path.join(PICTURES, picture + ".png"), "wb") as f:
                f.write(pictures[picture])
            count += 1
    print("%d pieces; %d import settings mended (run this again after a first --import)" % (
        count, mend_imports(PICTURES)))


if __name__ == "__main__":
    main()
