"""Brings finished pieces (crates, lamps, boats, signs, bags) from the art
source folder into the game.

Every piece in PIECES: its .glb goes to assets/models/pieces/ with the pictures
taken out and its first material named after the picture it wears, which goes
once to assets/textures/pieces/. Glass keeps the name "glass_emit": the lamps'
panes wear the town's own lit glass. Where each stands is the two builders'
business (tools/blender/town_kit.py, scripts/low_poly.gd `stand_in`); how it is
drawn is scripts/piece_models.gd.

    <a Python with numpy, Blender's own> tools/install_pieces.py [<the astra folder>]

Run `godot --headless --path . --import` after it, then this and the import
again the first time (it mends the pictures' import settings).
"""
import json
import os
import sys

from install_creature_models import ASTRA, ROOT, mend_imports, split, strip
from tile_even import evened

MODELS = os.path.join(ROOT, "assets", "models", "pieces")
PICTURES = os.path.join(ROOT, "assets", "textures", "pieces")
GLASS = "glass_emit"
# The zone's own stone, as its boulders and crags wear it.
ROCK = "rock"
# Webs are cut out of their set's own picture.
WEB = "_web"
# Tiling masonry, its broad light and dark evened out (tools/tile_even.py), so a
# long wall does not repeat a blotch.
EVENED = "_tile"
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
# Ready-made assets that are several models standing together: the art source's
# places.json says where each part stands about the asset's middle (map axes,
# front to the south) and what glows there; each part brings a solids.json of
# its own. A folder with no places.json holds assets of one model each (the
# valley's great rocks). Written to data/asset_sets.gd;
# scripts/zone/zone_assets.gd stands them wherever the zone wants one.
SETS = {
    "valley_rocks/export": [
        "split_tor_a", "split_tor_b", "split_tor_c", "split_tor_d", "lancet_a", "lancet_b", "lancet_c",
        "drift_block_a", "drift_block_b", "drift_block_c", "drift_block_d", "keel_a", "keel_b"],
    "old_stone/export": ["wraith_gate", "ossuary", "sunken_barrow", "broken_crypt", "overlook"],
    "portal_kit/export": [
        "mourner", "widow", "name_room_a", "name_room_b", "tally_wall_a", "tally_wall_b", "reading_walk",
        "roll_tower", "vigil_stair", "slate_span"],
    "closed_roads/export": ["beach_wreck"],
}
# Parts whose places are the game's own business (scripts/zone/zone_assets.gd):
# the two stones and the braziers that stand either side of a road.
LOOSE_PARTS = {"old_stone/export": ["pass_stone_a", "pass_stone_b", "brazier_a", "brazier_b"]}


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


def set_places(folder):
    path = os.path.join(ASTRA, folder, "places.json")
    if not os.path.isfile(path):
        return {name: {"parts": [{"part": name, "x": 0, "y": 0, "yaw_deg": 0}], "anchors": []} for name in SETS[folder]}
    with open(path) as f:
        return json.load(f)


def set_parts(folder):
    """The models the wanted assets of a set are made of, each once."""
    places = set_places(folder)
    return sorted({p["part"] for name in SETS[folder] for p in places[name]["parts"]} | set(LOOSE_PARTS.get(folder, [])))


def leans(corners):
    """Whether a solid stands out past its own foot (a rib, an arch's shoulder)."""
    low = [c for c in corners if c[2] <= HEAD]
    return any(max(c[k] for c in corners) > max(c[k] for c in low) + 0.15
               or min(c[k] for c in corners) < min(c[k] for c in low) - 0.15 for k in (0, 1))


def part_solids(folder):
    """{part: [corners]} of a set's parts, in the game's axes: a solid that
    leans out over its foot is cut at head height, a straight one is left whole."""
    out = {}
    for part in set_parts(folder):
        with open(os.path.join(ASTRA, folder, part + ".solids.json")) as f:
            solids = json.load(f)["solids"]
        pieces = []
        for solid in solids:
            corners = [tuple(c) for c in solid["corners"]]
            low, high = min(c[2] for c in corners), max(c[2] for c in corners)
            if low < 0.5 and high > HEAD + 0.3 and leans(corners):
                pieces += cut(corners, HEAD)
            else:
                pieces.append(corners)
        out[part] = [sorted({(round(x, 3), round(z, 3), round(-y, 3)) for x, y, z in p}) for p in pieces]
    return out


def write_sets():
    lines = ["class_name AssetSets", "",
             "# Made by tools/install_pieces.py from the art source's places.json: do not edit.",
             "# Ready-made assets of several parts. \"parts\": [piece, metres east, metres",
             "# north, turn in degrees counterclockwise] about the asset's middle;",
             "# \"glows\": sheets of light, four corners each as [east, north, up];",
             "# \"lights\": [east, north, up].", "", "const SETS := {"]
    for folder, names in SETS.items():
        places = set_places(folder)
        for name in names:
            parts = ", ".join('["%s", %g, %g, %g]' % (p["part"], p["x"], p["y"], p["yaw_deg"]) for p in places[name]["parts"])
            glows = [a["corners"] for a in places[name]["anchors"] if a["kind"] == "light_sheet"]
            lights = [a["at"] for a in places[name]["anchors"] if a["kind"] == "light"]
            lines.append('\t"%s": {"parts": [%s],\n\t\t"glows": %s, "lights": %s},' % (name, parts, json.dumps(glows), json.dumps(lights)))
    lines += ["}", ""]
    with open(os.path.join(ROOT, "data", "asset_sets.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def write_solids():
    lines = ["class_name PieceSolids", "",
             "# Made by tools/install_pieces.py from the art source's solids.json: do not edit.",
             "# What stops a body at a big piece, each a convex solid's corners in the",
             "# piece's own space (LowPoly.add_solids).", "", "const SOLIDS := {"]
    found = [solids_of(folder, guide) for folder, guide in SOLID_SETS.items()] + [part_solids(folder) for folder in SETS]
    for solids in found:
        for piece, parts in solids.items():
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
    even = {}
    for folder, names in list(PIECES.items()) + [(folder, set_parts(folder)) for folder in SETS]:
        for name in names:
            with open(os.path.join(ASTRA, folder, name + ".glb"), "rb") as f:
                doc, blob = split(f.read())
            # A set with one sheet or more keeps them beside its models: there a
            # material has its picture's name already.
            beside = [i["uri"] for i in doc["images"] if "uri" in i]
            if beside:
                doc.pop("images")
            elif folder not in SETS:  # A set's materials are named after their own pictures.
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
                if m["name"].endswith(EVENED):
                    if m["name"] not in even:
                        even[m["name"]] = evened(pictures[m["name"]])
                    pictures[m["name"]] = even[m["name"]]
                with open(os.path.join(PICTURES, m["name"] + ".png"), "wb") as f:
                    f.write(pictures[m["name"]])
            count += 1
    write_solids()
    write_sets()
    print("%d pieces; %d import settings mended (run this again after a first --import)" % (
        count, mend_imports(PICTURES)))


if __name__ == "__main__":
    main()
