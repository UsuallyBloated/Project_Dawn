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
        "basket_empty", "basket_herring", "sack_flour", "sack_grain", "sack_open", "coil_long", "coil_round",
        "lobster_pots", "hand_cart", "folded_canvas"],
    "lamps_and_banners/export": [
        "lamp_post_iron", "lamp_post_quay", "wall_lantern_iron", "wall_lantern_ship", "banner_compact",
        "banner_watch", "wall_banner"],
    "small_boats/export": [
        "rowboat_moored_blue", "rowboat_moored_black", "boat_upturned_tar", "boat_upturned_ash", "boat_oar", "boat_ribs"],
    "signs/export_v2": [
        "notice_board", "signpost_town", "signpost_weathered", "signpost_wild", "milestone_one", "milestone_cracked",
        "milestone_leaning"],
    "loot_and_bodies/export_v2": ["loot_bag", "loot_bag_rich", "loot_bundle", "body_shroud", "body_shroud_small"],
    "graves/export": [
        "bone_mound_a", "bone_mound_b", "bone_mound_c", "bone_spike_a", "bone_spike_b", "skull_beast",
        "headstone_a", "headstone_b", "headstone_c", "headstone_d", "headstone_e", "headstone_f",
        "grave_earth_a", "grave_earth_b", "grave_earth_c", "grave_earth_d", "grave_wall_low", "grave_wall_high",
        "lych_gate"],
    "gnoll_camps/export": [
        "tent_a", "tent_b", "tent_c", "greth_tent", "totem_tall", "totem_short", "stake_a", "stake_b", "stake_c",
        "stake_d", "stake_e", "stake_f", "lookout", "war_banner", "fire_ring", "fire_great", "spit", "log_seat",
        "wagon_wreck", "wagon_wheel", "litter_a", "litter_b", "litter_c", "litter_d"],
}


def main():
    os.makedirs(MODELS, exist_ok=True)
    os.makedirs(PICTURES, exist_ok=True)
    count = 0
    for folder, names in PIECES.items():
        for name in names:
            with open(os.path.join(ASTRA, folder, name + ".glb"), "rb") as f:
                doc, blob = split(f.read())
            # A set with one sheet keeps it beside its models instead of in them.
            sheet = doc["images"][0].get("uri")
            if sheet:
                doc.pop("images")
            picture = os.path.splitext(sheet)[0] if sheet else doc["images"][0]["name"]
            for m in doc["materials"]:
                if m["name"] != GLASS:
                    m["name"] = picture
            glb, pictures = strip(doc, blob)
            with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
                f.write(glb)
            if sheet:
                with open(os.path.join(ASTRA, folder, sheet), "rb") as f:
                    pictures[picture] = f.read()
            with open(os.path.join(PICTURES, picture + ".png"), "wb") as f:
                f.write(pictures[picture])
            count += 1
    print("%d pieces; %d import settings mended (run this again after a first --import)" % (
        count, mend_imports(PICTURES)))


if __name__ == "__main__":
    main()
