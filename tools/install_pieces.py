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
import json
import os
import sys

from install_creature_models import ASTRA, ROOT, mend_imports, split, strip

MODELS = os.path.join(ROOT, "assets", "models", "pieces")
PICTURES = os.path.join(ROOT, "assets", "textures", "pieces")
GLASS = "glass_emit"
# The zone's own stone, as its boulders and crags wear it.
ROCK = "rock"
# Webs are cut out of their set's own picture.
WEB = "_web"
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
    "bandit_outpost/export": [
        "watch_tower", "pale_a", "pale_b", "pale_c", "pale_d", "pale_e", "lean_to_a", "lean_to_b", "canvas_tent_a",
        "canvas_tent_b", "black_flag", "loot_pile", "strongbox", "card_table", "cook_pot", "scatter_a", "scatter_b",
        "scatter_c"],
    "mound_and_copse/export": [
        "mound_heart", "swelling_a", "swelling_b", "swelling_c", "plague_cart", "plague_post", "dead_tree_sick", "seep_a",
        "seep_b", "seep_c", "cocoon_a", "cocoon_b", "cocoon_c", "cocoon_d", "web_great_a", "web_great_b", "web_drape",
        "burrow", "egg_sacs_a", "egg_sacs_b"],
    "dens/export": ["rat_warrens", "wolf_rocks", "bat_cave", "sable_crag", "rotfang_stones", "rotfang_lair"],
}


# Sets whose big pieces stop a body by solids of their own (the set's
# solids.json), written to data/piece_solids.gd.
SOLID_SETS = {"dens/export": "guide_%s.obj", "mound_and_copse/export": "level"}
# A solid is cut here above the ground under it, so a body walks under what
# leans out over its head (the rule asks for two metres, world/obstacles.rs).
HEAD = 2.4


def ground_of(guide):
    """The height of a guide's ground at (x, y); level where there is no guide."""
    if not os.path.isfile(guide):
        return lambda x, y: 0.0
    with open(guide) as f:
        rows = f.read().split("o ground")[1].splitlines()
    points = [tuple(map(float, r.split()[1:])) for r in rows if r.startswith("v ")]
    n = round(len(points) ** 0.5)
    edge, step = points[0][0], points[n][0] - points[0][0]

    def height(x, y):
        i = min(max(round((x - edge) / step), 0), n - 1)
        j = min(max(round((y - edge) / step), 0), n - 1)
        return points[i * n + j][2]
    return height


def cut(corners, at):
    """A convex solid's corners below and above a level plane."""
    edge = [tuple(a[k] + (b[k] - a[k]) * (at - a[2]) / (b[2] - a[2]) for k in range(3))
            for a in corners for b in corners if a[2] < at < b[2]]
    return [c for c in corners if c[2] <= at] + edge, [c for c in corners if c[2] >= at] + edge


def solids_of(folder, guide):
    """{piece: [corners]} of a set, cut at head height, in the game's axes."""
    with open(os.path.join(ASTRA, folder, "solids.json")) as f:
        found = json.load(f)
    out = {}
    for piece, solids in sorted(found.items()):
        ground = ground_of(os.path.join(ASTRA, os.path.dirname(folder), guide.replace("%s", piece)))
        parts = []
        for solid in solids:
            corners = [tuple(c) for c in solid["corners"]]
            at = max(ground(x, y) for x, y, _ in corners) + HEAD
            low, high = min(c[2] for c in corners), max(c[2] for c in corners)
            stands = low < min(ground(x, y) for x, y, _ in corners) + 0.5
            if stands and high > at + 0.3:
                parts += cut(corners, at)
            elif not stands and low < at < high:
                # A sloping roof is level at its lowest corner to the rule, so
                # what hangs lower than head height is left to the eye.
                parts.append(cut(corners, at)[1])
            else:
                parts.append(corners)
        out[piece] = [sorted({(round(x, 3), round(z, 3), round(-y, 3)) for x, y, z in p}) for p in parts]
    return out


def write_solids():
    lines = ["class_name PieceSolids", "",
             "# Made by tools/install_pieces.py from the art source's solids.json: do not edit.",
             "# What stops a body at a big piece, each a convex solid's corners in the",
             "# piece's own space (LowPoly.add_solids).", "", "const SOLIDS := {"]
    for folder, guide in SOLID_SETS.items():
        for piece, parts in solids_of(folder, guide).items():
            lines.append('\t"%s": [' % piece)
            for part in parts:
                lines.append("\t\t[%s]," % ", ".join("%g, %g, %g" % c for c in part))
            lines.append("\t],")
    lines += ["}", ""]
    with open(os.path.join(ROOT, "data", "piece_solids.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def main():
    os.makedirs(MODELS, exist_ok=True)
    os.makedirs(PICTURES, exist_ok=True)
    count = 0
    for folder, names in PIECES.items():
        for name in names:
            with open(os.path.join(ASTRA, folder, name + ".glb"), "rb") as f:
                doc, blob = split(f.read())
            # A set with one sheet or more keeps them beside its models: there a
            # material has its picture's name already.
            beside = [i["uri"] for i in doc["images"] if "uri" in i]
            if beside:
                doc.pop("images")
            else:
                picture = doc["images"][0]["name"]
                for m in doc["materials"]:
                    if m["name"] != GLASS:
                        m["name"] = picture
            glb, pictures = strip(doc, blob)
            with open(os.path.join(MODELS, name + ".glb"), "wb") as f:
                f.write(glb)
            for m in doc["materials"]:
                if m["name"] in (GLASS, ROCK) or m["name"].endswith(WEB):
                    continue
                if beside:
                    with open(os.path.join(ASTRA, folder, m["name"] + ".png"), "rb") as f:
                        pictures[m["name"]] = f.read()
                with open(os.path.join(PICTURES, m["name"] + ".png"), "wb") as f:
                    f.write(pictures[m["name"]])
            count += 1
    write_solids()
    print("%d pieces; %d import settings mended (run this again after a first --import)" % (
        count, mend_imports(PICTURES)))


if __name__ == "__main__":
    main()
