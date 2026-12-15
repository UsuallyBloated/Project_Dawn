"""The schedule visualizer's map view: the starting zone drawn as a relief.

Reads the zone the game itself uses (the server's terrain.toml, waters.toml and
zone_camps.toml, and the client's data/zone_layout.gd for the roads, the edge
of the walkable ground and the doors) and writes, into
docs/schedule_visualizer/map/:

  relief.png  a north-up, east-right hillshade of the 4 km plate, about
              1000 x 1000 px, in the page's night-to-dawn colours;
  map.json    {size, metres_per_px, landmarks, roads, route}, every point in
              image pixels. `route` is the road the schedule is drawn along:
              from the town square out of the north gate, through the pass in
              the Greywood ridge and up the north arm to the north door.

Stdlib only (no numpy, no Pillow): the PNG is written with zlib and struct.

The compass (decided 2026-11-14): north is the world's -Z and east its +X, and
data/zone_layout.gd authors in map points Vector2(east, north). An image pixel
is (east + 2000) / mpp across and (2000 - north) / mpp down, so terrain row r
(world z = -2000 + 10 r, north = 2000 - 10 r) is image row 2.5 r. The script
checks the result: the Greywood ridge must stand high north of the town and the
Gnoll Raider Camp must lie east of it, or it stops.

Run:  python tools/schedule_map_data.py   (from anywhere; paths are resolved
from this file). Optional: --server <path to the server repo>.
"""

import argparse
import json
import math
import os
import re
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
CLIENT = os.path.dirname(HERE)
OUT_DIR = os.path.join(CLIENT, "docs", "schedule_visualizer", "map")

IMG = 1000                 # image side, px
ZONE = 4000.0              # plate side, m
MPP = ZONE / IMG           # metres per pixel
FACET = 2                  # low-poly facet: this many terrain cells a side
EXAGGERATE = 1.6           # vertical exaggeration for the shading
LIGHT = (-1.0, -1.0, 1.25)  # from the north-west (image up-left), toward the light


# ---------------------------------------------------------------- reading --

def read_terrain(path):
    text = open(path, encoding="utf-8").read()
    grid = int(re.search(r"^grid_size\s*=\s*(\d+)", text, re.M).group(1))
    cell = float(re.search(r"^cell_size\s*=\s*([\d.]+)", text, re.M).group(1))
    body = text[text.index("heights = [") + len("heights = ["):]
    body = body[:body.index("]")]
    vals = [float(v) for v in re.split(r"[,\s]+", body) if v]
    n = grid + 1
    if len(vals) != n * n:
        sys.exit("terrain.toml: expected %d heights, found %d" % (n * n, len(vals)))
    rows = [vals[r * n:(r + 1) * n] for r in range(n)]
    return grid, cell, rows


def read_toml_tables(path, table):
    """A tiny reader for the server's [[table]] files: name, center, level,
    radius, width, desc, spawns and inline point lists. Enough for these files."""
    text = open(path, encoding="utf-8").read()
    out = []
    for chunk in re.split(r"^\[\[" + re.escape(table) + r"\]\]\s*$", text, flags=re.M)[1:]:
        chunk = re.split(r"^\[\[", chunk, flags=re.M)[0]
        rec = {}
        for key in ("name", "desc"):
            m = re.search(r'^%s\s*=\s*"([^"]*)"' % key, chunk, re.M)
            if m:
                rec[key] = m.group(1)
        for key in ("level", "radius", "width"):
            m = re.search(r"^%s\s*=\s*(-?[\d.]+)" % key, chunk, re.M)
            if m:
                rec[key] = float(m.group(1))
        m = re.search(r"^center\s*=\s*\[([^\]]*)\]", chunk, re.M)
        if m:
            rec["center"] = [float(v) for v in m.group(1).split(",")]
        m = re.search(r"^spawns\s*=\s*\[(.*?)^\]", chunk, re.M | re.S)
        if m:
            rec["spawns"] = [[float(v) for v in t.split(",")]
                             for t in re.findall(r"\[([^\[\]]+)\]", m.group(1))]
        m = re.search(r"^points\s*=\s*\[(.*?)^\]", chunk, re.M | re.S)
        if m:
            pts = []
            for line in re.findall(r"\{([^}]*)\}", m.group(1)):
                at = re.search(r"at\s*=\s*\[([^\]]*)\]", line).group(1).split(",")
                lv = float(re.search(r"level\s*=\s*(-?[\d.]+)", line).group(1))
                pts.append((float(at[0]), float(at[1]), lv))
            rec["points"] = pts
        out.append(rec)
    return out


def vec2s(src):
    return [(float(a), float(b)) for a, b in re.findall(r"Vector2\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)", src)]


def read_layout(path):
    """The basins, the roads and the doors from data/zone_layout.gd (map points)."""
    text = open(path, encoding="utf-8").read()
    consts = {}
    for name in ("TOWN_HALF", "SQUARE_EDGE", "PASS_X", "PASS_HALF_WIDTH", "PASS_SOUTH", "PASS_NORTH"):
        consts[name] = float(re.search(r"const %s := (-?[\d.]+)" % name, text).group(1))
    consts["GATE_RUNOUT"] = consts["TOWN_HALF"] + 14.0
    for name in ("NORTH_DOOR", "EAST_DOOR", "SOUTH_DOOR", "OVERLOOK"):
        consts[name] = vec2s(re.search(r"const %s := (Vector2\([^)]*\))" % name, text).group(1))[0]

    def resolve(src):
        # Rewrite the named constants the road lists use into numbers.
        for name in ("NORTH_DOOR", "EAST_DOOR", "SOUTH_DOOR", "OVERLOOK"):
            x, y = consts[name]
            src = src.replace(name, "Vector2(%s, %s)" % (x, y))
        for name in ("GATE_RUNOUT", "TOWN_HALF", "SQUARE_EDGE"):
            src = src.replace(name, repr(consts[name]))
        src = re.sub(r"--(\d)", r"\1", src).replace("-+", "-")
        return src

    basins_src = text[text.index("const BASINS"):text.index("const NORTH_DOOR")]
    basins = []
    for name, body in re.findall(r'"name":\s*"([^"]+)",\s*"points":\s*\[(.*?)\]\}', basins_src, re.S):
        basins.append({"name": name, "points": vec2s(body)})

    roads_src = resolve(text[text.index("const ROADS"):text.index("# --- Ground colours")])
    roads = []
    for name, width, body in re.findall(r'"name":\s*"([^"]+)",\s*"width":\s*([\d.]+),\s*"points":\s*\[(.*?)\]\}', roads_src, re.S):
        roads.append({"name": name, "width": float(width), "points": vec2s(body)})
    return consts, basins, roads


# --------------------------------------------------------------- geometry --

def cut_corners(pts, passes):
    """Chaikin's corner cutting with both ends kept (zone_layout.gd's _cut_corners)."""
    for _ in range(passes):
        nxt = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            nxt.append((a[0] + (b[0] - a[0]) * 0.25, a[1] + (b[1] - a[1]) * 0.25))
            nxt.append((a[0] + (b[0] - a[0]) * 0.75, a[1] + (b[1] - a[1]) * 0.75))
        nxt.append(pts[-1])
        pts = nxt
    return pts


def to_px(p):
    """A map point (east, north) in metres to an image pixel (x right, y down)."""
    return ((p[0] + ZONE / 2) / MPP, (ZONE / 2 - p[1]) / MPP)


def world_to_map(x, z):
    return (x, -z)


def resample(pts, step):
    out = [pts[0]]
    carry = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = math.hypot(b[0] - a[0], b[1] - a[1])
        if seg == 0:
            continue
        d = step - carry
        while d <= seg:
            t = d / seg
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            d += step
        carry = seg - (d - step)
    if math.hypot(out[-1][0] - pts[-1][0], out[-1][1] - pts[-1][1]) > step * 0.3:
        out.append(pts[-1])
    else:
        out[-1] = pts[-1]
    return out


def seg_dist(px, py, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / l2))
    return math.hypot(px - (ax + dx * t), py - (ay + dy * t)), t


# ---------------------------------------------------------------- drawing --

def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def ramp(stops, v):
    if v <= stops[0][0]:
        return stops[0][1]
    for (v0, c0), (v1, c1) in zip(stops, stops[1:]):
        if v <= v1:
            return mix(c0, c1, (v - v0) / (v1 - v0))
    return stops[-1][1]


LOW = [(0.0, hexc("#0f2b27")), (30.0, hexc("#163d37")), (80.0, hexc("#215247")), (160.0, hexc("#3b6656"))]
HIGH = [(0.0, hexc("#141d1c")), (150.0, hexc("#222c2a")), (320.0, hexc("#323b39")), (520.0, hexc("#4a504d"))]
DAWN = hexc("#ffb38a")
ROSE = hexc("#ff8a6b")
INK = hexc("#e9efe9")
TEAL = hexc("#7fd4b8")
WATER_DEEP = hexc("#0b2f3d")
WATER_SHALLOW = hexc("#1d5865")
BG = hexc("#0b1716")
FADE = 70.0


def fill_mask(polys_px, size):
    """Scanline fill of closed polygons at pixel centres (even-odd per polygon, OR between)."""
    mask = [bytearray(size) for _ in range(size)]
    for poly in polys_px:
        n = len(poly)
        for y in range(size):
            cy = y + 0.5
            xs = []
            for i in range(n):
                x0, y0 = poly[i]
                x1, y1 = poly[(i + 1) % n]
                if (y0 <= cy) != (y1 <= cy):
                    xs.append(x0 + (cy - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            row = mask[y]
            for i in range(0, len(xs) - 1, 2):
                a = max(0, int(math.ceil(xs[i] - 0.5)))
                b = min(size - 1, int(math.floor(xs[i + 1] - 0.5)))
                for x in range(a, b + 1):
                    row[x] = 1
    return mask


def write_png(path, w, h, rows):
    raw = bytearray()
    prev = bytes(w * 3)
    for row in rows:
        cur = bytes(row)
        raw.append(2)  # filter: up
        raw.extend(bytes((c - p) & 255 for c, p in zip(cur, prev)))
        prev = cur

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(png)
    os.replace(tmp, path)


# ------------------------------------------------------------------- main --

def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--server", default=os.path.join(os.path.dirname(CLIENT), "server"),
                    help="the server repo (default: F:/Projects/server beside this repo)")
    args = ap.parse_args()
    data = os.path.join(args.server, "crates", "projectdawn-server", "data")

    grid, cell, H = read_terrain(os.path.join(data, "terrain.toml"))
    if abs(grid * cell - ZONE) > 1e-6:
        sys.exit("terrain is %g m across, expected %g" % (grid * cell, ZONE))
    waters = read_toml_tables(os.path.join(data, "waters.toml"), "water")
    rivers = read_toml_tables(os.path.join(data, "waters.toml"), "river")
    camps = read_toml_tables(os.path.join(data, "zone_camps.toml"), "camp")
    consts, basins, roads = read_layout(os.path.join(CLIENT, "data", "zone_layout.gd"))

    def height_rc(r, c):
        return H[max(0, min(grid, r))][max(0, min(grid, c))]

    def ground_at_map(p):
        """Bilinear height at a map point (the terrain rows run north to south)."""
        gc = (p[0] + ZONE / 2) / cell
        gr = (ZONE / 2 - p[1]) / cell
        c0, r0 = int(math.floor(gc)), int(math.floor(gr))
        fc, fr = gc - c0, gr - r0
        a = height_rc(r0, c0) + (height_rc(r0, c0 + 1) - height_rc(r0, c0)) * fc
        b = height_rc(r0 + 1, c0) + (height_rc(r0 + 1, c0 + 1) - height_rc(r0 + 1, c0)) * fc
        return a + (b - a) * fr

    # ---- the compass, checked against the data, not assumed ---------------
    town_h = ground_at_map((0, 0))
    ridge_n = ground_at_map((-650, 900))     # the Greywood ridge on the map
    ridge_s = ground_at_map((-650, -900))    # where it would be if mirrored
    gnoll = next(c for c in camps if c.get("desc", "").startswith("Gnoll Raider Camp"))
    gx = sum(s[0] for s in gnoll["spawns"]) / len(gnoll["spawns"])
    gnoll_px = to_px(world_to_map(gx, sum(s[2] for s in gnoll["spawns"]) / len(gnoll["spawns"])))
    ridge_px = to_px((-650, 900))
    ok = ridge_n > town_h + 40 and ridge_n > ridge_s + 30 and gnoll_px[0] > IMG / 2 and ridge_px[1] < IMG / 2
    print("compass: town %.1f m, ridge north %.1f m (mirror %.1f m), ridge at image y %.0f, "
          "gnoll raiders at image x %.0f: %s" % (town_h, ridge_n, ridge_s, ridge_px[1], gnoll_px[0],
                                                "ok" if ok else "WRONG"))
    if not ok:
        sys.exit("the compass check failed: the image would be mirrored")

    # ---- the walkable edge ------------------------------------------------
    polys = [[to_px(p) for p in cut_corners(b["points"], 3)] for b in basins]
    px0, py0 = to_px((consts["PASS_X"] - consts["PASS_HALF_WIDTH"], consts["PASS_NORTH"]))
    px1, py1 = to_px((consts["PASS_X"] + consts["PASS_HALF_WIDTH"], consts["PASS_SOUTH"]))
    polys.append([(px0, py0), (px1, py0), (px1, py1), (px0, py1)])
    inside = fill_mask(polys, IMG)

    # ---- low-poly facets: flat shade and height per triangle ---------------
    nf = grid // FACET
    lx, ly, lz = LIGHT
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll
    flat = lz
    span = FACET * cell

    def tri(p0, p1, p2):
        ux, uy, uz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        vx, vy, vz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
        nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        if nz < 0:
            nx, ny, nz = -nx, -ny, -nz
        nl = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
        shade = max(0.0, (nx * lx + ny * ly + nz * lz) / nl) / flat
        slope = 1.0 - nz / nl
        return shade, (p0[2] + p1[2] + p2[2]) / 3.0 / EXAGGERATE, slope

    facets = []  # facets[fy][fx] = (upper-left triangle, lower-right triangle)
    for fy in range(nf):
        row = []
        for fx in range(nf):
            r0, c0 = fy * FACET, fx * FACET
            # (x east, y south, height) corners of the facet
            a = (0.0, 0.0, height_rc(r0, c0) * EXAGGERATE)
            b = (span, 0.0, height_rc(r0, c0 + FACET) * EXAGGERATE)
            c = (0.0, span, height_rc(r0 + FACET, c0) * EXAGGERATE)
            d = (span, span, height_rc(r0 + FACET, c0 + FACET) * EXAGGERATE)
            row.append((tri(a, b, c), tri(b, d, c)))
        facets.append(row)

    cfacet = FACET * 2
    nfc = grid // cfacet
    cspan = cfacet * cell
    coarse = []
    for fy in range(nfc):
        row = []
        for fx in range(nfc):
            r0, c0 = fy * cfacet, fx * cfacet
            a = (0.0, 0.0, height_rc(r0, c0) * EXAGGERATE)
            b = (cspan, 0.0, height_rc(r0, c0 + cfacet) * EXAGGERATE)
            c = (0.0, cspan, height_rc(r0 + cfacet, c0) * EXAGGERATE)
            d = (cspan, cspan, height_rc(r0 + cfacet, c0 + cfacet) * EXAGGERATE)
            row.append((tri(a, b, c), tri(b, d, c)))
        coarse.append(row)
    cscale = cell * cfacet / MPP

    # ---- water: lakes and the river, at pixel resolution --------------------
    water = {}  # (x, y) -> depth
    for w in waters:
        cx, cz = w["center"]
        cpx = to_px(world_to_map(cx, cz))
        reach = w["radius"] * 1.9 / MPP
        for y in range(int(cpx[1] - reach), int(cpx[1] + reach) + 2):
            for x in range(int(cpx[0] - reach), int(cpx[0] + reach) + 2):
                if 0 <= x < IMG and 0 <= y < IMG and math.hypot(x + 0.5 - cpx[0], y + 0.5 - cpx[1]) <= reach:
                    mp = ((x + 0.5) * MPP - ZONE / 2, ZONE / 2 - (y + 0.5) * MPP)
                    depth = w["level"] - ground_at_map(mp)
                    if depth > 0:
                        water[(x, y)] = max(water.get((x, y), 0.0), depth)
    for rv in rivers:
        pts = [(to_px(world_to_map(p[0], p[1])), p[2]) for p in rv["points"]]
        reach = rv["width"] * 0.5 * 2.25 / MPP
        xs = [p[0][0] for p in pts]
        ys = [p[0][1] for p in pts]
        for y in range(int(min(ys) - reach) - 1, int(max(ys) + reach) + 2):
            for x in range(int(min(xs) - reach) - 1, int(max(xs) + reach) + 2):
                best = None
                for (a, la), (b, lb) in zip(pts, pts[1:]):
                    d, t = seg_dist(x + 0.5, y + 0.5, a, b)
                    if best is None or d < best[0]:
                        best = (d, la + (lb - la) * t)
                if best and best[0] <= reach:
                    mp = ((x + 0.5) * MPP - ZONE / 2, ZONE / 2 - (y + 0.5) * MPP)
                    depth = best[1] - ground_at_map(mp)
                    if depth > 0:
                        water[(x, y)] = max(water.get((x, y), 0.0), depth)

    # ---- roads as a faint alpha layer (px) ---------------------------------
    road_alpha = {}
    road_px = []
    for rd in roads:
        pts = [to_px(p) for p in cut_corners(rd["points"], 2)]
        road_px.append(pts)
        half = max(0.9, rd["width"] / MPP * 0.5)
        for a, b in zip(pts, pts[1:]):
            for y in range(int(min(a[1], b[1]) - 3), int(max(a[1], b[1]) + 4)):
                for x in range(int(min(a[0], b[0]) - 3), int(max(a[0], b[0]) + 4)):
                    if 0 <= x < IMG and 0 <= y < IMG:
                        d, _ = seg_dist(x + 0.5, y + 0.5, a, b)
                        al = max(0.0, min(1.0, half + 0.6 - d))
                        if al > road_alpha.get((x, y), 0.0):
                            road_alpha[(x, y)] = al

    # ---- the town: its walls' square -----------------------------------------
    th = consts["TOWN_HALF"] / MPP
    tc = IMG / 2.0

    # ---- paint ------------------------------------------------------------
    rows = []
    scale = cell * FACET / MPP   # px per facet
    for y in range(IMG):
        out = bytearray(IMG * 3)
        fyf = (y + 0.5) / scale
        fy = min(nf - 1, int(fyf))
        ly_ = fyf - fy
        frow = facets[fy]
        irow = inside[y]
        for x in range(IMG):
            fxf = (x + 0.5) / scale
            fx = min(nf - 1, int(fxf))
            lx_ = fxf - fx
            if irow[x]:
                t = frow[fx][0] if lx_ + ly_ < 1.0 else frow[fx][1]
                shade, h, slope = t
                base = ramp(LOW, h)
                col = mix((0, 0, 0), base, 0.45 + 0.58 * shade)
                warm = max(0.0, shade - 1.10) * 2.4 * min(1.0, slope * 7.0 + h / 190.0)
                col = mix(col, DAWN, min(0.6, warm))
            else:
                # The mountains in coarser facets, darker and greyer, fading
                # into the page's background toward the image's border.
                cfy = min(nfc - 1, int((y + 0.5) / cscale))
                cfx = min(nfc - 1, int((x + 0.5) / cscale))
                cly = (y + 0.5) / cscale - cfy
                clx = (x + 0.5) / cscale - cfx
                t = coarse[cfy][cfx][0] if clx + cly < 1.0 else coarse[cfy][cfx][1]
                shade, h, slope = t
                base = ramp(HIGH, h)
                col = mix((0, 0, 0), base, 0.38 + 0.36 * shade)
                warm = max(0.0, shade - 1.15) * 0.8 * min(1.0, h / 300.0)
                col = mix(col, mix(DAWN, (150, 140, 135), 0.5), min(0.15, warm))
                edge = min(x, y, IMG - 1 - x, IMG - 1 - y)
                if edge < FADE:
                    col = mix(BG, col, (edge / FADE) ** 0.8)
            w = water.get((x, y))
            if w is not None:
                col = mix(WATER_SHALLOW, WATER_DEEP, min(1.0, w / 5.0))
                if any((x + dx, y + dy) not in water for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    col = mix(col, TEAL, 0.55)
            else:
                a = road_alpha.get((x, y))
                if a:
                    col = mix(col, (214, 200, 176), 0.42 * a)
                if abs(x + 0.5 - tc) <= th and abs(y + 0.5 - tc) <= th:
                    edge = abs(x + 0.5 - tc) > th - 1.2 or abs(y + 0.5 - tc) > th - 1.2
                    col = mix(col, DAWN if edge else (190, 170, 140), 0.55 if edge else 0.22)
            i = x * 3
            out[i] = max(0, min(255, int(col[0])))
            out[i + 1] = max(0, min(255, int(col[1])))
            out[i + 2] = max(0, min(255, int(col[2])))
        rows.append(out)

    os.makedirs(OUT_DIR, exist_ok=True)
    write_png(os.path.join(OUT_DIR, "relief.png"), IMG, IMG, rows)

    # ---- landmarks -------------------------------------------------------
    def r1(v):
        return round(v, 1)

    lm = [{"name": "Town", "kind": "town", "x": r1(tc), "y": r1(tc), "rank": 1}]
    minor = ("Sable's roost", "Rotfang the Feared", "The Crawler's burrow", "Greth's tent", "The Undying")
    for c in camps:
        name = re.split(r"\s+\u2014\s+", c.get("desc", ""))[0].strip()
        sp = c.get("spawns") or []
        if not name or not sp:
            continue
        mx = sum(s[0] for s in sp) / len(sp)
        mz = sum(s[2] for s in sp) / len(sp)
        x, y = to_px(world_to_map(mx, mz))
        lm.append({"name": name, "kind": "camp", "x": r1(x), "y": r1(y), "rank": 2 if name in minor else 1})
    for w in waters:
        x, y = to_px(world_to_map(*w["center"]))
        lm.append({"name": w["name"], "kind": "water", "x": r1(x), "y": r1(y), "rank": 1})
    for rv in rivers:
        p = rv["points"][len(rv["points"]) // 3]
        x, y = to_px(world_to_map(p[0], p[1]))
        lm.append({"name": rv["name"][0].upper() + rv["name"][1:], "kind": "water", "x": r1(x), "y": r1(y), "rank": 2})
    for name, key in (("North door", "NORTH_DOOR"), ("East door", "EAST_DOOR"), ("South door", "SOUTH_DOOR")):
        x, y = to_px(consts[key])
        lm.append({"name": name, "kind": "door", "x": r1(x), "y": r1(y), "rank": 1})
    x, y = to_px((consts["PASS_X"], (consts["PASS_SOUTH"] + consts["PASS_NORTH"]) / 2))
    lm.append({"name": "The pass", "kind": "pass", "x": r1(x), "y": r1(y), "rank": 1})
    for name, p, rank in (("Greywood ridge", (-650, 900), 1), ("The Greywood", (-600, 1300), 1),
                          ("Wraith Gate plateau", (1700, -200), 1), ("Watch Rock", (600, 330), 2),
                          ("The Long Scar", (870, 560), 2), ("The Anvil", (-830, -520), 2),
                          ("The Crow's Stack", (800, 1270), 2), ("The western hills", (-1500, 420), 2)):
        x, y = to_px(p)
        lm.append({"name": name, "kind": "peak", "x": r1(x), "y": r1(y), "rank": rank})

    # ---- the route: town square, north road, pass, north door ---------------
    north = next(r for r in roads if r["name"] == "the north road")
    pts = [(0.0, 0.0)] + north["points"]
    route = resample([to_px(p) for p in cut_corners(cut_corners(pts, 2), 2)], 4.0)
    length_px = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(route, route[1:]))

    out = {
        "size": [IMG, IMG],
        "metres_per_px": MPP,
        "north": "up",
        "door": "North door",
        "landmarks": lm,
        "roads": [[[r1(x), r1(y)] for x, y in pts] for pts in road_px],
        "route": [[r1(x), r1(y)] for x, y in route],
    }
    with open(os.path.join(OUT_DIR, "map.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, separators=(",", ":"))
    print("wrote %s (%d x %d, %.1f m/px), %d landmarks, %d roads, route %d points, %.0f px (%.0f m)"
          % (OUT_DIR, IMG, IMG, MPP, len(lm), len(road_px), len(route), length_px, length_px * MPP))


if __name__ == "__main__":
    main()
