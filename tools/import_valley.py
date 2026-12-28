"""Brings the valley as the art agent designed it into the game's own files.

From <astra>/valley (ground.f32 and layout.json, held by its check_valley.py):
  data/valley/ground.f32   the ground inside the zone's edge, every 10 m
                           (tools/author_terrain.gd makes the mountains round it)
  data/valley/kinds.bin    what kind of ground each 10 m point is
                           (scripts/zone/zone_ground.gd: trees, grass, paint)
  data/valley_layout.gd    places, roads, rivers, lakes, bridges
  <server data>/waters.toml  the same lakes and rivers for the server (its sea
                           and its header are left as they stand), with --server
  scenes/zone/valley.tscn  every ready-made asset where it stands; after the
                           first import this scene is the owner's to edit in
                           Godot, so it is only written with --assets
Then: tools/author_terrain.gd, tools/export_terrain.gd, tools/export_obstacles.gd.

    python tools/import_valley.py [--assets] [--server=<the server's data folder>] [<the valley folder>]
"""
import array
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N, CELL, HALF = 401, 10.0, 2000.0
# LOCKSTEP by hand with scripts/zone/zone_ground.gd KINDS (0 is plain ground).
KINDS = ["plain", "meadow", "pinewood", "dark_wood", "birch_scrub", "heath", "dry_steppe", "gravel", "bare_rock", "bog",
         "bone_ground", "sick_ground", "trodden", "old_paving"]
# How closely a road's or river's line is kept when its points are thinned, metres.
KEPT = 0.7
# A river's current, metres a second: at rest and at its steepest (tools/author_terrain.gd RIVER_MAX_CURRENT).
CURRENT = (0.5, 1.2)
STEEP = 0.12
# How deep a river's mouth is dug through the beach and its fords are filled
# (deeper than 1.3 m is swum, ZoneLayout.FLOAT_DRAFT); how low the land beside
# the sea may lie; the client's ZoneLayout.WATER_REACH.
RIVER_DEEP, FORD_DEEP, DUNE, WATER_REACH = 2.6, 0.7, 0.4, 1.9
# The House of Names: each step's south edge and the courts' heights below and
# above it, how wide the walled terraces run, and the stairs between them.
TERRACE_STEPS = [(1080, 154.0, 166.0), (1170, 166.0, 178.0)]
TERRACE_WIDTH, TERRACE_STAIR = (1020, 1180), (1090, 1110)
# The design's names for assets that are drawn in one of several shapes.
VARIANTS = {"split_tor": "abcd", "lancet": "abc", "drift_block": "abcd", "keel": "ab",
            "name_room": "ab", "tally_wall": "ab"}
# Depths of our own in place of the design's: the bridge's deck a hand above the
# road at both its ends (as drawn it stood a metre over it, a step nobody takes).
SINKS = {"slate_span": -12.24}
# Set down again where they belong: a drift block the design had put just past the
# walkable edge (by its number in the list).
MOVED = {211: [1868, -92]}
# What stands outside the design: the wreck on the bay's beach (made to be laid
# where the first one lay, 2026-12-15).
KEPT_ASSETS = [{"asset": "beach_wreck", "at": [-1302, -729], "yaw": 20.0, "scale": 1.0}]


def thin(points, keep=KEPT):
    """Ramer-Douglas-Peucker on the first two numbers of each point."""
    if len(points) < 3:
        return points
    a, b = points[0], points[-1]
    dx, dy = b[0] - a[0], b[1] - a[1]
    long2 = max(dx * dx + dy * dy, 1e-9)
    worst, at = 0.0, 0
    for i in range(1, len(points) - 1):
        t = min(max(((points[i][0] - a[0]) * dx + (points[i][1] - a[1]) * dy) / long2, 0), 1)
        d = math.hypot(points[i][0] - a[0] - t * dx, points[i][1] - a[1] - t * dy)
        if d > worst:
            worst, at = d, i
    if worst <= keep:
        return [a, b]
    return thin(points[:at + 1], keep)[:-1] + thin(points[at:], keep)


def v2(p):
    return "Vector2(%g, %g)" % (round(p[0], 1), round(p[1], 1))


def fill(grid, polygon, value):
    """Every grid point inside a polygon (even-odd), row by row."""
    ys = [p[1] for p in polygon]
    for i in range(max(0, math.ceil((HALF - max(ys)) / CELL)), min(N - 1, math.floor((HALF - min(ys)) / CELL)) + 1):
        y = HALF - i * CELL + 1e-6
        cuts = sorted(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0])
                      for a, b in zip(polygon, polygon[1:] + polygon[:1]) if (a[1] > y) != (b[1] > y))
        for lo, hi in zip(cuts[::2], cuts[1::2]):
            for j in range(max(0, math.ceil((lo + HALF) / CELL)), min(N - 1, math.floor((hi + HALF) / CELL)) + 1):
                grid[i * N + j] = value


def along(points, step):
    """Every `step` metres of a line of tuples, whatever they hold."""
    for a, b in zip(points, points[1:]):
        n = max(1, int(math.dist(a[:2], b[:2]) / step))
        for k in range(n):
            yield tuple(u + (v - u) * k / n for u, v in zip(a, b))
    yield tuple(points[-1])


def near(x, y, reach):
    """The grid points within `reach` metres of a map point: [index, distance]."""
    for i in range(max(0, math.ceil((HALF - y - reach) / CELL)), min(N - 1, math.floor((HALF - y + reach) / CELL)) + 1):
        for j in range(max(0, math.ceil((x + HALF - reach) / CELL)), min(N - 1, math.floor((x + HALF + reach) / CELL)) + 1):
            d = math.hypot(j * CELL - HALF - x, HALF - i * CELL - y)
            if d <= reach:
                yield i * N + j, d


def settle_water(heights, mask, layout):
    """What the game's waters ask of the ground, put right where the design's
    ground misses it by a little: a river swum down its whole line, a road over
    it at a ford that is waded, no low ground inside the sea's outline beside
    the bay, and each lake's radius the one its reach is reckoned from
    (ZoneLayout.WATER_REACH), so no hollow beyond the lake fills with it."""
    moved = 0
    for river in layout["rivers"]:
        line = [(p["at"][0], p["at"][1], p["level"]) for p in river["points"]]
        half = river["width"] / 2
        for x, y, level in along(line, 4.0):
            for i, d in near(x, y, half - 3):
                if mask[i] == 2 and heights[i] > level - RIVER_DEEP:
                    heights[i] = level - RIVER_DEEP
                    moved += 1
        for road in layout["roads"]:
            for x, y in along([tuple(p) for p in road["points"]], 3.0):
                level = min(((math.dist((x, y), q[:2]), q[2]) for q in along(line, 4.0)))
                if level[0] > half:
                    continue
                for i, d in near(x, y, 13.0):
                    if heights[i] < level[1] - FORD_DEEP:
                        heights[i] = level[1] - FORD_DEEP
                        moved += 1
    rivers = [q for river in layout["rivers"] for q in along([tuple(p["at"]) for p in river["points"]], 4.0)]
    for i, h in enumerate(heights):
        if mask[i] in (1, 3) and h < DUNE:
            x, y = i % N * CELL - HALF, HALF - i // N * CELL
            if all(math.dist((x, y), q) > 25.0 for q in rivers):
                heights[i] = DUNE
                moved += 1
    for lake in layout["lakes"]:
        x, y = lake["center"]
        wet = {i: d for i, d in near(x, y, lake["radius"] * 2.5) if mask[i] == 1 and heights[i] < lake["level"]}
        found, edge = set(), [min(wet, key=wet.get)]
        while edge:
            i = edge.pop()
            if i in wet and i not in found:
                found.add(i)
                edge += [i + a * N + b for a in (-1, 0, 1) for b in (-1, 0, 1)]
        # Past the furthest wet point by the 15 m the server's test reads either
        # side of the reach's edge, and by the cells whose corners that point is.
        reach = max(wet[i] for i in found) + 29.0
        lake["radius"] = round(reach / WATER_REACH, 1)
        for i, d in near(x, y, reach + 29.0):
            if i not in found and heights[i] < lake["level"] + 0.2:
                heights[i] = lake["level"] + 0.2
                moved += 1
    return moved


def step_terraces(heights):
    """The portal's courts stand one over the other behind walls 12 m deep
    (tally_wall): the ground steps up inside a wall's depth and not in a slope
    behind it, but for the two stairs, which lie on the slope."""
    for south, low, high in TERRACE_STEPS:
        for y in (south + 10, south + 20):
            for x in range(TERRACE_WIDTH[0], TERRACE_WIDTH[1] + 1, 10):
                if not TERRACE_STAIR[0] <= x <= TERRACE_STAIR[1]:
                    heights[int((HALF - y) / CELL) * N + int((x + HALF) / CELL)] = high


def write_ground(source, layout):
    """The designed heights, not-a-number where the design holds none (its mask's
    0: the mountains, which tools/author_terrain.gd makes itself)."""
    with open(os.path.join(source, "ground.f32"), "rb") as f:
        heights = array.array("f", f.read())
    with open(os.path.join(source, "mask.u8"), "rb") as f:
        mask = f.read()
    print("%d heights moved for the waters" % settle_water(heights, mask, layout))
    step_terraces(heights)
    for i, m in enumerate(mask):
        if m == 0:
            heights[i] = math.nan
    with open(os.path.join(ROOT, "data", "valley", "ground.f32"), "wb") as f:
        f.write(heights.tobytes())


def write_kinds(layout):
    grid = bytearray(N * N)
    # The broadest first, so what lies inside another area is drawn over it, and
    # the made ground (trodden, paved, sick, bone) over everything.
    small = {"trodden", "old_paving", "sick_ground", "bone_ground"}

    def order(area):
        p = area["polygon"]
        size = abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1]))) / 2
        return area["kind"] in small, -size

    for area in sorted(layout["ground"], key=order):
        fill(grid, area["polygon"], KINDS.index(area["kind"]))
    with open(os.path.join(ROOT, "data", "valley", "kinds.bin"), "wb") as f:
        f.write(grid)
    return {KINDS[k]: grid.count(k) for k in range(len(KINDS)) if grid.count(k)}


def currents(points):
    """How fast a river runs at each of its points: the faster the more its surface falls there."""
    out = []
    for i in range(len(points)):
        a, b = points[max(i - 1, 0)], points[min(i + 1, len(points) - 1)]
        run = max(math.hypot(b["at"][0] - a["at"][0], b["at"][1] - a["at"][1]), 1.0)
        fast = min(max((a["level"] - b["level"]) / run / STEEP, 0.0), 1.0)
        out.append(round(CURRENT[0] + (CURRENT[1] - CURRENT[0]) * fast, 2))
    return out


def write_layout(layout):
    out = ["class_name ValleyLayout", "",
           "# Made by tools/import_valley.py from the art agent's layout.json: do not edit.",
           "# The valley's places, roads and waters, in map metres (x east, y north). What",
           "# each table means is said where data/zone_layout.gd takes it up.", "",
           "const STORY := %s" % json.dumps(layout["story"]), "", "const PLACES := ["]
    for p in layout["places"]:
        out.append('\t{"name": %s, "about": %s, "at": %s, "radius": %g, "home_of": %s, "level": %d, "spawns": [%s]},' % (
            json.dumps(p["name"]), json.dumps(p["about"]), v2(p["at"]), p["radius"], json.dumps(p["home_of"]), p["level"] or 0,
            ", ".join(v2(s) for s in p.get("spawns", []))))
    out += ["]", "", "const ROADS := ["]
    for r in layout["roads"]:
        out.append('\t{"name": %s, "width": %g, "points": [%s]},' % (json.dumps(r["name"]), r["width"], ", ".join(v2(p) for p in thin(r["points"]))))
    out += ["]", "", "const LAKES := ["]
    for w in layout["lakes"]:
        out.append('\t{"name": %s, "center": %s, "level": %g, "radius": %g},' % (json.dumps(w["name"]), v2(w["center"]), w["level"], w["radius"]))
    out += ["]", "", "const RIVERS := ["]
    for r in layout["rivers"]:
        pts = r["points"]
        out.append('\t{"name": %s, "width": %g, "points": [' % (json.dumps("the " + r["name"]), r["width"]))
        for p, speed in zip(pts, currents(pts)):
            out.append('\t\t{"at": %s, "level": %g, "speed": %g},' % (v2(p["at"]), round(p["level"], 2), speed))
        out.append("\t]},")
    out += ["]", ""]
    with open(os.path.join(ROOT, "data", "valley_layout.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))


def write_assets(layout):
    """scenes/zone/valley.tscn: a PlacedAsset for every row, grouped by asset."""
    placeable = os.path.join(ROOT, "assets", "placeable")
    rows, missing = [], {}
    for n, a in enumerate(layout["assets"]):
        asset = a["asset"]
        if asset in VARIANTS:
            letters = VARIANTS[asset]
            # Masonry stands in even rows, where the spot's own number never turns.
            spot = n if asset in ("name_room", "tally_wall") else int(abs(a["at"][0])) * 7 + int(abs(a["at"][1])) * 13
            asset += "_" + letters[spot % len(letters)]
        if not os.path.isfile(os.path.join(placeable, asset + ".tscn")):
            missing[asset] = missing.get(asset, 0) + 1
            continue
        rows.append((asset, n, a))
    for n, a in enumerate(KEPT_ASSETS):
        rows.append((a["asset"], len(layout["assets"]) + n, a))
    kinds = sorted({r[0] for r in rows})
    out = ['[gd_scene load_steps=%d format=3]' % (len(kinds) + 2), "",
           '[ext_resource type="Script" path="res://scripts/zone/valley_places.gd" id="places"]']
    out += ['[ext_resource type="PackedScene" path="res://assets/placeable/%s.tscn" id="%s"]' % (k, k) for k in kinds]
    out += ["", '[node name="Assets" type="Node3D"]', 'script = ExtResource("places")', ""]
    for asset, n, a in rows:
        a = dict(a, at=MOVED.get(n, a["at"]))
        t, s = math.radians(a["yaw"]), a["scale"]
        c, d = math.cos(t) * s, math.sin(t) * s
        out.append('[node name="%s_%03d" parent="." instance=ExtResource("%s")]' % (asset, n, asset))
        out.append("transform = Transform3D(%.5g, 0, %.5g, 0, %.5g, 0, %.5g, 0, %.5g, %g, 0, %g)" % (c, d, s, -d, c, a["at"][0], -a["at"][1]))
        sink = SINKS.get(a["asset"], a.get("sink", 0))
        if sink:
            out.append("sink = %g" % round(sink, 2))
        out.append("")
    with open(os.path.join(ROOT, "scenes", "zone", "valley.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    return len(rows), missing


def write_waters(layout, folder):
    """The lakes and rivers in the server's file, in world metres (north is -z), between its header and its seas."""
    path = os.path.join(folder, "waters.toml")
    with open(path, encoding="utf-8", newline="") as f:
        old = f.read()
    ends = "\r\n" if "\r\n" in old else "\n"
    old = old.replace("\r\n", "\n")
    first = min(i for i in (old.find("\n[[water]]\n"), old.find("\n[[river]]\n")) if i >= 0) + 1
    new = ""
    for lake in layout["lakes"]:
        new += "[[water]]\nname = \"%s\"\ncenter = [%.1f, %.1f]\nlevel = %.2f\nradius = %.1f\n\n" % (
            lake["name"], lake["center"][0], -lake["center"][1], lake["level"], lake["radius"])
    for river in layout["rivers"]:
        new += "[[river]]\nname = \"the %s\"\nwidth = %.1f\npoints = [\n" % (river["name"], river["width"])
        for p, speed in zip(river["points"], currents(river["points"])):
            new += "    { at = [%.1f, %.1f], level = %.2f, speed = %.2f },\n" % (p["at"][0], -p["at"][1] + 0.0, p["level"], speed)
        new += "]\n\n"
    text = old[:first] + new + old[old.index("\n[[sea]]\n") + 1:]
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(text.replace("\n", ends))


def main():
    server = [a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--server=")]
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    source = args[0] if args else "F:/Projects/Project_Dawn_Source/astra/valley"
    with open(os.path.join(source, "layout.json"), encoding="utf-8") as f:
        layout = json.load(f)
    os.makedirs(os.path.join(ROOT, "data", "valley"), exist_ok=True)
    write_ground(source, layout)
    print("ground kinds (10 m points):", write_kinds(layout))
    write_layout(layout)
    if server:
        write_waters(layout, server[0])
    if "--assets" in sys.argv:
        placed, missing = write_assets(layout)
        print("%d assets placed; not made yet: %s" % (placed, missing or "none"))


if __name__ == "__main__":
    main()
