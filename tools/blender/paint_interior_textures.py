# Paints the textures of the town's insides in the same hand-painted style as
# its outsides (paint_town_textures.py, whose noise, wood and stone this uses):
# floorboards, limewash, flagstones, linen and woven blankets, a rug, a shelf
# of books, the painted doors, and two sheets the small things are cut from: a
# sheet of plain colours (`swatch`: pots, bread, candles, pewter) and a sheet
# of pictures (`prints`: ledgers, charts, a tapestry, a game board).
#
#   blender --background --factory-startup --python tools/blender/paint_interior_textures.py -- [--board <png>]
#
# Every run gives the same pixels. What tiles wraps both ways; `rug`, the doors,
# `swatch` and `prints` are pictures.

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_town_textures as p  # noqa: E402
from paint_town_textures import N, fbm, lit, mix, rgb, smoothstep  # noqa: E402

# The plain colours, eight rows of eight, by name: furniture_kit.py asks for
# them by name (SWATCH_NAMES), so the order here is the sheet's.
SWATCHES = [
    ("clay", (0.62, 0.36, 0.23)), ("clay_dark", (0.40, 0.24, 0.17)), ("glaze_blue", (0.24, 0.38, 0.47)),
    ("glaze_green", (0.29, 0.42, 0.28)), ("cream", (0.86, 0.80, 0.66)), ("pewter", (0.46, 0.47, 0.47)),
    ("brass", (0.72, 0.53, 0.22)), ("copper", (0.66, 0.36, 0.20)),
    ("bread", (0.72, 0.48, 0.24)), ("crust", (0.54, 0.32, 0.15)), ("cheese", (0.88, 0.70, 0.33)),
    ("apple", (0.66, 0.17, 0.12)), ("pear", (0.62, 0.60, 0.24)), ("onion", (0.68, 0.46, 0.28)),
    ("cabbage", (0.40, 0.52, 0.26)), ("fish", (0.52, 0.57, 0.58)),
    ("wax", (0.90, 0.84, 0.68)), ("paper", (0.85, 0.78, 0.62)), ("ink", (0.12, 0.12, 0.15)),
    ("leather", (0.38, 0.23, 0.13)), ("leather_red", (0.45, 0.16, 0.12)), ("leather_green", (0.20, 0.29, 0.20)),
    ("bone", (0.83, 0.77, 0.64)), ("horn", (0.34, 0.27, 0.20)),
    ("cloth_red", (0.55, 0.17, 0.14)), ("cloth_blue", (0.17, 0.32, 0.42)), ("cloth_green", (0.21, 0.36, 0.23)),
    ("cloth_ochre", (0.72, 0.53, 0.26)), ("cloth_grey", (0.45, 0.44, 0.42)), ("cloth_white", (0.84, 0.81, 0.74)),
    ("cloth_plum", (0.36, 0.19, 0.29)), ("cloth_brown", (0.36, 0.27, 0.19)),
    ("soot", (0.10, 0.09, 0.09)), ("ash", (0.38, 0.36, 0.34)), ("ember", (0.75, 0.24, 0.06)),
    ("coal", (0.13, 0.12, 0.13)), ("charred", (0.17, 0.13, 0.11)), ("log", (0.41, 0.30, 0.20)),
    ("log_end", (0.68, 0.53, 0.35)), ("bark", (0.28, 0.21, 0.15)),
    ("glass_green", (0.20, 0.34, 0.25)), ("glass_brown", (0.30, 0.19, 0.10)), ("glass_blue", (0.20, 0.33, 0.45)),
    ("wine", (0.33, 0.08, 0.12)), ("ale", (0.62, 0.37, 0.13)), ("water", (0.30, 0.40, 0.44)),
    ("salt", (0.88, 0.87, 0.83)), ("sand", (0.74, 0.65, 0.47)),
    ("rope", (0.62, 0.51, 0.34)), ("net", (0.42, 0.40, 0.33)), ("cork", (0.68, 0.53, 0.36)),
    ("tar", (0.11, 0.09, 0.08)), ("gold", (0.86, 0.65, 0.22)), ("silver", (0.70, 0.71, 0.70)),
    ("steel", (0.55, 0.57, 0.59)), ("rust", (0.45, 0.25, 0.14)),
    ("herb", (0.36, 0.44, 0.25)), ("herb_dry", (0.55, 0.51, 0.30)), ("lavender", (0.45, 0.38, 0.52)),
    ("rose", (0.70, 0.40, 0.38)), ("teal", (0.18, 0.46, 0.47)), ("stone", (0.56, 0.53, 0.47)),
    ("white", (0.92, 0.90, 0.85)), ("black", (0.07, 0.07, 0.07)),
]
# The pictures, four rows of four, by name.
PRINTS = ["ledger", "chart", "tapestry_ship", "board", "notice", "letter", "tapestry_deer", "dart",
          "accounts", "map", "tapestry_moon", "cards", "banner_compact", "banner_watch", "sampler", "clock"]


def floor_oak(seed):
    """Floorboards, waxed and walked on: warm oak, each board its own shade,
    butted ends, a paler track where feet go."""
    col = p.boards(seed, (0.62, 0.43, 0.26), (0.36, 0.23, 0.13), 8, False, 0.08)
    rng = np.random.default_rng(seed + 5)
    worn = smoothstep(0.45, 0.8, fbm(rng, 3, 4))
    col = mix(col, col * 1.18 + 0.03, worn * 0.5)
    return col * (0.9 + 0.14 * fbm(rng, 30, 2)[..., None])


def oak(seed):
    """Planed oak, waxed: a joiner's wood, for stairs, tables and beds."""
    col = p.timber(seed, (0.56, 0.38, 0.22), (0.33, 0.20, 0.11))
    rng = np.random.default_rng(seed + 4)
    return col * (0.92 + 0.14 * fbm(rng, 5, 3)[..., None])


def limewash(seed):
    """Whitewash brushed over plaster many times: broad soft strokes, a little
    smoke in the hollows, no cracks to repeat."""
    rng = np.random.default_rng(seed)
    broad = fbm(rng, 3, 4)
    stroke = fbm(rng, 6, 4, stretch=(3, 1))
    cross = fbm(rng, 6, 4, stretch=(1, 3))
    h = 0.5 * stroke + 0.5 * cross
    col = rgb((0.86, 0.82, 0.72)) * (0.90 + 0.12 * broad[..., None])
    col = mix(col, rgb((0.93, 0.90, 0.82)), smoothstep(0.45, 0.7, h) * 0.7)
    col = mix(col, rgb((0.62, 0.56, 0.47)), smoothstep(0.62, 0.95, fbm(rng, 4, 5)) * 0.28)
    return col * lit(h * 5, 0.35)[..., None]


def linen(seed, base=(0.87, 0.83, 0.74)):
    """Cloth in soft folds, its weave just showing."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    fold = fbm(rng, 5, 3, stretch=(1, 2.4))
    weave = 0.5 + 0.25 * np.sin(xx * 2 * np.pi * 128 / N) + 0.25 * np.sin(yy * 2 * np.pi * 128 / N)
    col = rgb(base) * (0.80 + 0.30 * fold[..., None]) * (0.96 + 0.06 * weave[..., None])
    return col * lit(fold * 26, 0.5)[..., None]


def wool(seed, ground, stripe, thin):
    """A blanket from the loom: a ground colour with a broad stripe and thin
    ones either side, the weave's ribs across it."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    v = (yy / N * 2.0) % 1.0
    col = np.broadcast_to(rgb(ground), (N, N, 3)).copy()
    wob = (fbm(rng, 24, 2) - 0.5) * 0.012
    broad = smoothstep(0.012, 0.004, np.abs(v - 0.5 + wob) - 0.09)
    col = mix(col, rgb(stripe), broad)
    for at in (0.36, 0.40, 0.60, 0.64):
        col = mix(col, rgb(thin), smoothstep(0.008, 0.003, np.abs(v - at + wob) - 0.006))
    # Diamonds along the broad stripe.
    u = (xx / N * 8.0) % 1.0
    dia = np.abs(u - 0.5) + np.abs(v - 0.5) * 5.0
    col = mix(col, rgb(thin), smoothstep(0.30, 0.26, dia) * smoothstep(0.14, 0.18, dia))
    ribs = 0.5 + 0.5 * np.sin(yy * 2 * np.pi * 96 / N)
    fluff = fbm(rng, 60, 2)
    return col * (0.80 + 0.14 * ribs[..., None] + 0.16 * fluff[..., None])


def rug(seed):
    """A knotted rug, one picture (a third longer than wide where it is
    laid): a dark border with a running diamond, a red field, a medallion."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    u, v = xx / N, yy / N
    edge = np.minimum(np.minimum(u, 1 - u) * 1.0, np.minimum(v, 1 - v) * 1.4)
    wob = (fbm(rng, 40, 2) - 0.5) * 0.008
    edge = edge + wob
    field, dark = rgb((0.47, 0.14, 0.12)), rgb((0.12, 0.17, 0.23))
    gold, cream = rgb((0.72, 0.52, 0.25)), rgb((0.80, 0.72, 0.56))
    col = np.broadcast_to(field, (N, N, 3)).copy()
    # The medallion: nested diamonds with stepped sides.
    d = np.abs(np.round((u - 0.5) * 64) / 64) * 1.25 + np.abs(np.round((v - 0.5) * 64) / 64) * 1.0
    for r, c in ((0.36, dark), (0.30, gold), (0.28, field), (0.18, cream), (0.16, dark), (0.07, gold)):
        col = mix(col, c, smoothstep(0.006, 0.0, d - r))
    # Small flowers in the field's corners.
    for cx, cy in ((0.24, 0.2), (0.76, 0.2), (0.24, 0.8), (0.76, 0.8)):
        r = np.abs(u - cx) + np.abs(v - cy)
        col = mix(col, gold, smoothstep(0.004, 0.0, np.abs(r - 0.05) - 0.008))
        col = mix(col, cream, smoothstep(0.004, 0.0, r - 0.02))
    # The border.
    band = smoothstep(0.004, 0.0, edge - 0.13)
    col = mix(col, dark, band)
    run = np.where(np.minimum(u, 1 - u) < np.minimum(v, 1 - v) * 1.4, v * 14, u * 10) % 1.0
    dia = np.abs(run - 0.5) + np.abs(edge - 0.08) * 12
    col = mix(col, gold, band * smoothstep(0.02, 0.0, dia - 0.36))
    col = mix(col, field, band * smoothstep(0.02, 0.0, dia - 0.18))
    for at in (0.13, 0.03):
        col = mix(col, cream, smoothstep(0.004, 0.0, np.abs(edge - at) - 0.005))
    knots = 0.5 + 0.25 * np.sin(yy * 2 * np.pi * 110 / N) + 0.25 * np.sin(xx * 2 * np.pi * 80 / N)
    worn = smoothstep(0.55, 0.85, fbm(rng, 4, 4))
    col = mix(col, rgb((0.55, 0.45, 0.36)), worn * 0.35)
    return col * (0.82 + 0.22 * knots[..., None])


def books(seed):
    """A shelf's worth of spines standing side by side (it repeats along the
    shelf; the picture's height is the shelf's)."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    col = np.broadcast_to(rgb((0.07, 0.05, 0.04)), (N, N, 3)).copy()
    bindings = [(0.42, 0.15, 0.11), (0.17, 0.25, 0.31), (0.22, 0.29, 0.19), (0.44, 0.31, 0.17), (0.30, 0.19, 0.12),
                (0.55, 0.45, 0.30), (0.26, 0.16, 0.24), (0.36, 0.24, 0.14)]
    gold = rgb((0.74, 0.57, 0.26))
    x = 0.0
    k = 0
    while x < N - 6:
        w = min(rng.uniform(18, 44), N - x)
        if N - x - w < 14:
            w = N - x
        top = rng.uniform(0.02, 0.24) * N
        c = rgb(bindings[int(rng.integers(len(bindings)))]) * rng.uniform(0.8, 1.2)
        inside = (xx >= x + 1) & (xx < x + w - 1) & (yy > top)
        t = (xx - x) / w
        round_ = 0.55 + 0.6 * np.sin(np.clip(t, 0, 1) * np.pi)
        shade = c * round_[..., None] * (0.9 + 0.2 * p.value_noise(rng, 32, 32)[..., None])
        for band in rng.uniform(0.15, 0.9, 3):
            y = top + band * (N - top)
            shade = np.where((np.abs(yy - y) < 4)[..., None], shade * 0.6 if k % 3 else gold * round_[..., None], shade)
        if w > 26:
            y0 = top + (N - top) * 0.28
            label = (np.abs(yy - y0) < 26) & (t > 0.2) & (t < 0.8)
            shade = np.where(label[..., None], gold * 0.75 * round_[..., None], shade)
        col = np.where(inside[..., None], shade, col)
        x += w
        k += 1
    return col


def flagstone(seed):
    """An indoor floor of big worn slabs."""
    col = p.stone_courses(seed, (0.55, 0.52, 0.46), (0.30, 0.28, 0.25), 4, (2, 4), spread=0.12, bevel=5.0, gap=2.5)
    rng = np.random.default_rng(seed + 9)
    worn = smoothstep(0.4, 0.8, fbm(rng, 4, 4))
    return mix(col, rgb((0.62, 0.59, 0.52)) * (0.85 + 0.2 * fbm(rng, 20, 3)[..., None]), worn * 0.45)


def firebrick(seed):
    """The back of a hearth: brick gone black."""
    col = p.stone_courses(seed, (0.30, 0.22, 0.18), (0.14, 0.12, 0.11), 9, (4, 6), spread=0.2, bevel=4.0, gap=2.0)
    rng = np.random.default_rng(seed + 3)
    soot = smoothstep(0.25, 0.75, fbm(rng, 4, 4))
    return mix(col, rgb((0.05, 0.045, 0.045)), soot * 0.8)


def straw(seed):
    """Strewn straw: short strokes lying every way."""
    rng = np.random.default_rng(seed)
    col = rgb((0.42, 0.33, 0.17)) * (0.6 + 0.6 * fbm(rng, 12, 3)[..., None])
    yy, xx = np.mgrid[0:N, 0:N]
    for i in range(260):
        cx, cy, a = rng.random() * N, rng.random() * N, rng.random() * np.pi
        ln, wd = rng.uniform(26, 70), rng.uniform(1.6, 3.0)
        dx = (xx - cx + N / 2) % N - N / 2
        dy = (yy - cy + N / 2) % N - N / 2
        along = dx * np.cos(a) + dy * np.sin(a)
        off = np.abs(-dx * np.sin(a) + dy * np.cos(a))
        m = smoothstep(wd + 1, wd - 0.6, off) * smoothstep(ln / 2, ln / 2 - 2, np.abs(along))
        c = rgb((0.80, 0.66, 0.36)) * rng.uniform(0.7, 1.15)
        col = mix(col, c, m)
    return col


def painted_door(seed, paint):
    """The town's plank door (its straps, rivets and ring) under a coat of paint."""
    base = p.door(27)
    lum = base.mean(-1, keepdims=True)
    metal = (np.abs(base[..., 0] - base[..., 2]) < 0.035)[..., None]
    rng = np.random.default_rng(seed)
    wear = smoothstep(0.62, 0.78, fbm(rng, 9, 5))
    coat = rgb(paint) * (0.45 + 2.2 * lum) * (0.88 + 0.2 * fbm(rng, 5, 3)[..., None])
    return np.where(metal, base, mix(coat, base, wear * 0.85))


def inner_door(seed):
    """A plain ledged door for a room: four boards, a latch, no straps."""
    col = p.boards(seed, (0.56, 0.41, 0.26), (0.32, 0.21, 0.13), 4, True, 0.05)
    yy, xx = np.mgrid[0:N, 0:N]
    for y in (0.14, 0.86):
        rail = smoothstep(N * 0.055, N * 0.050, np.abs(yy - N * y))
        grain = p.wood_grain(np.random.default_rng(seed + 2), (0.50, 0.35, 0.22), (0.30, 0.19, 0.11), knots=2)
        shade = 1.0 - 0.45 * smoothstep(N * 0.044, N * 0.055, np.abs(yy - N * y))
        col = mix(col, grain * shade[..., None], rail)
    latch = (np.abs(yy - N * 0.52) < 7) & (xx > N * 0.74) & (xx < N * 0.95)
    plate = (np.abs(yy - N * 0.52) < 24) & (np.abs(xx - N * 0.86) < 12)
    col = np.where((latch | plate)[..., None], rgb((0.16, 0.15, 0.15)), col)
    edge = smoothstep(9, 3, np.minimum(np.minimum(xx, N - xx), np.minimum(yy, N - yy)))
    return mix(col, col * 0.45, edge)


def swatch(seed):
    """The plain colours: 64 squares, each mottled a little and darker at its
    edge, so a pot or a loaf cut from one has some paint in it."""
    rng = np.random.default_rng(seed)
    size = N // 8
    out = np.zeros((N, N, 3))
    mottle = fbm(rng, 16, 4)
    for i, (_, c) in enumerate(SWATCHES):
        r, k = divmod(i, 8)
        out[r * size:(r + 1) * size, k * size:(k + 1) * size] = rgb(c)
    return out * (0.82 + 0.32 * mottle[..., None])


def _page(size, seed, lines=9, columns=1):
    """A written page: paper, ruled lines of a clerk's hand."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size]
    col = rgb((0.84, 0.77, 0.61)) * (0.9 + 0.14 * p.value_noise(rng, 6, 6, size)[..., None])
    for i in range(lines):
        y = size * (0.14 + 0.76 * i / lines)
        for c in range(columns):
            x0, x1 = (0.10 + c * 0.84 / columns) * size, (0.10 + (c + rng.uniform(0.55, 0.92)) * 0.84 / columns) * size
            squiggle = np.sin(xx * rng.uniform(0.8, 1.6) + rng.random() * 9) * 1.4
            ink = (np.abs(yy - y - squiggle) < 1.1) & (xx > x0) & (xx < x1) & (np.sin(xx * 0.31 + i * 2) > -0.8)
            col = np.where(ink[..., None], rgb((0.20, 0.15, 0.13)), col)
    return col


def prints(seed):
    """The pictures: sixteen of them, 128 pixels a side."""
    size = N // 4
    rng = np.random.default_rng(seed)
    out = np.zeros((N, N, 3))
    yy, xx = np.mgrid[0:size, 0:size]
    u, v = xx / size, yy / size

    def put(name, img):
        r, k = divmod(PRINTS.index(name), 4)
        out[r * size:(r + 1) * size, k * size:(k + 1) * size] = img

    def cloth(ground):
        weave = 0.88 + 0.08 * np.sin(yy * 1.9) + 0.06 * np.sin(xx * 1.7)
        return np.broadcast_to(rgb(ground), (size, size, 3)) * weave[..., None]

    def bordered(img, c, wide=0.07):
        e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
        img = np.where(((e > wide * 0.35) & (e < wide))[..., None], rgb(c), img)
        return img

    # A ledger lying open: two pages and the gutter between.
    pages = _page(size, seed + 1, 10, 2)
    gutter = smoothstep(0.05, 0.0, np.abs(u - 0.5))
    pages = mix(pages, pages * 0.55, gutter)
    put("ledger", np.where((np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) < 0.03)[..., None],
                           rgb((0.32, 0.17, 0.11)), pages))
    put("accounts", _page(size, seed + 2, 13, 3))
    put("letter", _page(size, seed + 3, 7, 1))
    note = _page(size, seed + 4, 5, 1)
    head = (np.abs(v - 0.13) < 0.045) & (np.abs(u - 0.5) < 0.3)
    put("notice", np.where(head[..., None], rgb((0.45, 0.10, 0.08)), note))
    # A chart of the bay and a map of the valley.
    for name, s, sea in (("chart", 5, True), ("map", 6, False)):
        r2 = np.random.default_rng(seed + s)
        land = p.value_noise(r2, 4, 4, size) * 0.7 + p.value_noise(r2, 9, 9, size) * 0.3 + (v - 0.5) * (0.9 if sea else 0.0)
        paper = rgb((0.83, 0.74, 0.55)) * (0.9 + 0.12 * p.value_noise(r2, 7, 7, size)[..., None])
        water = rgb((0.55, 0.64, 0.60)) * (0.92 + 0.1 * p.value_noise(r2, 5, 5, size)[..., None])
        img = np.where((land < (0.5 if sea else 0.36))[..., None], water, paper)
        coast = np.abs(land - (0.5 if sea else 0.36)) < 0.012
        img = np.where(coast[..., None], rgb((0.25, 0.17, 0.12)), img)
        route = np.abs(v - 0.35 - 0.12 * np.sin(u * 7)) < 0.008
        img = np.where((route & (np.sin(xx * 0.6) > 0))[..., None], rgb((0.55, 0.12, 0.08)), img)
        rose = np.hypot(u - 0.82, v - 0.2)
        img = np.where((np.abs(rose - 0.08) < 0.008)[..., None] | ((np.abs(u - 0.82) < 0.006) & (rose < 0.11))[..., None],
                       rgb((0.25, 0.17, 0.12)), img)
        put(name, bordered(img, (0.42, 0.28, 0.16), 0.05))
    # Three hangings: a ship under sail, a deer, the moon over the hills.
    ship = cloth((0.16, 0.30, 0.38))
    ship = np.where((v > 0.68 + 0.02 * np.sin(u * 40))[..., None], cloth((0.10, 0.20, 0.27)), ship)
    hull = (v > 0.58) & (v < 0.70) & (np.abs(u - 0.5) < 0.30 - (v - 0.58) * 0.9)
    ship = np.where(hull[..., None], cloth((0.45, 0.27, 0.14)), ship)
    for cx, w, t, bot in ((0.38, 0.11, 0.26, 0.55), (0.60, 0.13, 0.18, 0.55)):
        sail = (v > t) & (v < bot) & (np.abs(u - cx) < w * (0.75 + 0.25 * np.sin((v - t) / (bot - t) * np.pi)))
        ship = np.where(sail[..., None], cloth((0.82, 0.75, 0.58)), ship)
    put("tapestry_ship", bordered(ship, (0.72, 0.53, 0.25)))
    deer = cloth((0.20, 0.31, 0.21))
    body = (np.hypot((u - 0.48) / 0.20, (v - 0.52) / 0.10) < 1) | ((np.abs(u - 0.64 - (0.5 - v) * 0.3) < 0.035) & (v > 0.28) & (v < 0.5)) \
        | (np.hypot((u - 0.73) / 0.07, (v - 0.29) / 0.045) < 1)
    for lx in (0.33, 0.40, 0.56, 0.62):
        body |= (np.abs(u - lx) < 0.014) & (v > 0.55) & (v < 0.80)
    horn = ((np.abs(u - 0.70 - (0.24 - v) * 0.4) < 0.010) | (np.abs(u - 0.70 + (0.24 - v) * 0.5) < 0.010)) & (v > 0.10) & (v < 0.25)
    deer = np.where(body[..., None], cloth((0.68, 0.49, 0.29)), deer)
    deer = np.where(horn[..., None], cloth((0.85, 0.78, 0.62)), deer)
    for _ in range(26):
        fx, fy = rng.uniform(0.1, 0.9), rng.choice([rng.uniform(0.82, 0.92), rng.uniform(0.09, 0.2)])
        deer = np.where((np.hypot(u - fx, v - fy) < 0.014)[..., None], rgb((0.78, 0.30, 0.22)), deer)
    put("tapestry_deer", bordered(deer, (0.70, 0.50, 0.24)))
    moon = cloth((0.10, 0.12, 0.22))
    moon = np.where((np.hypot(u - 0.5, v - 0.34) < 0.17)[..., None], cloth((0.86, 0.82, 0.68)), moon)
    moon = np.where((np.hypot(u - 0.57, v - 0.31) < 0.14)[..., None], cloth((0.10, 0.12, 0.22)), moon)
    for h0, c in ((0.62, (0.16, 0.24, 0.30)), (0.72, (0.12, 0.19, 0.20)), (0.82, (0.08, 0.13, 0.13))):
        moon = np.where((v > h0 + 0.05 * np.sin(u * 9 + h0 * 20))[..., None], cloth(c), moon)
    for _ in range(30):
        sx, sy = rng.uniform(0.1, 0.9), rng.uniform(0.09, 0.55)
        moon = np.where((np.hypot(u - sx, v - sy) < 0.007)[..., None], rgb((0.85, 0.82, 0.7)), moon)
    put("tapestry_moon", bordered(moon, (0.55, 0.58, 0.62)))
    # A draughts board, a throwing target, cards, a stitched sampler, the time.
    sq = (np.floor(u * 8) + np.floor(v * 8)) % 2
    put("board", bordered(np.where(sq[..., None] > 0, rgb((0.72, 0.54, 0.32)), rgb((0.25, 0.16, 0.10))), (0.33, 0.21, 0.12), 0.03))
    r = np.hypot(u - 0.5, v - 0.5)
    ang = np.floor((np.arctan2(v - 0.5, u - 0.5) / (2 * np.pi) + 0.5) * 12) % 2
    dart = np.where(ang[..., None] > 0, rgb((0.78, 0.66, 0.45)), rgb((0.20, 0.16, 0.13)))
    dart = np.where((np.abs(r - 0.30) < 0.025)[..., None], rgb((0.52, 0.14, 0.11)), dart)
    dart = np.where((r < 0.06)[..., None], rgb((0.52, 0.14, 0.11)), dart)
    put("dart", np.where((r > 0.48)[..., None], rgb((0.28, 0.19, 0.12)), dart))
    cards = np.broadcast_to(rgb((0.30, 0.20, 0.13)), (size, size, 3)).copy()
    for i, (cx, cy) in enumerate(((0.2, 0.3), (0.5, 0.26), (0.8, 0.33), (0.35, 0.72), (0.68, 0.74))):
        card = (np.abs(u - cx) < 0.11) & (np.abs(v - cy) < 0.17)
        cards = np.where(card[..., None], rgb((0.86, 0.81, 0.68)), cards)
        pip = np.abs(u - cx) * 1.3 + np.abs(v - cy) < 0.055
        cards = np.where(pip[..., None], rgb((0.55, 0.12, 0.10) if i % 2 else (0.13, 0.12, 0.14)), cards)
    put("cards", cards)
    samp = cloth((0.83, 0.77, 0.64))
    for row in range(5):
        for c in range(9):
            if rng.random() < 0.7:
                m = (np.abs(u - 0.14 - c * 0.09) + np.abs(v - 0.2 - row * 0.13) < 0.03)
                samp = np.where(m[..., None], rgb([(0.55, 0.16, 0.13), (0.17, 0.33, 0.42), (0.24, 0.37, 0.22)][(row + c) % 3]), samp)
    put("sampler", bordered(samp, (0.55, 0.16, 0.13), 0.06))
    clock = np.broadcast_to(rgb((0.30, 0.20, 0.12)), (size, size, 3)).copy()
    clock = np.where((r < 0.44)[..., None], rgb((0.85, 0.79, 0.63)), clock)
    for i in range(12):
        a = i * np.pi / 6
        clock = np.where((np.hypot(u - 0.5 - 0.36 * np.cos(a), v - 0.5 - 0.36 * np.sin(a)) < 0.022)[..., None], rgb((0.15, 0.12, 0.10)), clock)
    for a, ln in ((-1.2, 0.30), (0.5, 0.20)):
        along = (u - 0.5) * np.cos(a) + (v - 0.5) * np.sin(a)
        off = np.abs(-(u - 0.5) * np.sin(a) + (v - 0.5) * np.cos(a))
        clock = np.where(((off < 0.012) & (along > -0.04) & (along < ln))[..., None], rgb((0.12, 0.10, 0.09)), clock)
    put("clock", clock)
    for name, ground, mark in (("banner_compact", (0.13, 0.33, 0.42), (0.80, 0.74, 0.58)), ("banner_watch", (0.17, 0.35, 0.20), (0.78, 0.70, 0.45))):
        img = cloth(ground)
        ring = np.abs(r - 0.24) < 0.022
        ring |= (np.abs(u - 0.5) < 0.02) & (r < 0.24)
        if name == "banner_compact":
            for i in range(7):
                a = i * 2 * np.pi / 7 - np.pi / 2
                ring |= np.hypot(u - 0.5 - 0.33 * np.cos(a), v - 0.5 - 0.33 * np.sin(a)) < 0.022
        else:
            ring |= (np.abs(v - 0.5) < 0.02) & (r < 0.24)
        put(name, bordered(np.where(ring[..., None], cloth(mark), img), mark, 0.05))
    return out


def textures():
    return [
        ("floor_oak", floor_oak(51)),
        ("oak", oak(68)),
        ("limewash", limewash(52)),
        ("flagstone", flagstone(53)),
        ("firebrick", firebrick(54)),
        ("linen", linen(55)),
        ("wool_red", wool(56, (0.50, 0.17, 0.14), (0.20, 0.17, 0.17), (0.78, 0.65, 0.42))),
        ("wool_blue", wool(57, (0.20, 0.32, 0.40), (0.72, 0.66, 0.54), (0.50, 0.18, 0.14))),
        ("wool_ochre", wool(58, (0.68, 0.51, 0.27), (0.35, 0.22, 0.14), (0.84, 0.77, 0.60))),
        ("rug", rug(59)),
        ("books", books(60)),
        ("straw", straw(61)),
        ("door_red", painted_door(62, (0.52, 0.17, 0.13))),
        ("door_green", painted_door(63, (0.17, 0.34, 0.21))),
        ("door_compact", painted_door(64, (0.14, 0.33, 0.42))),
        ("door_plain", inner_door(65)),
        ("swatch", swatch(66)),
        ("prints", prints(67)),
    ]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    items = textures()
    for name, img in items:
        p.write_png(os.path.join(p.DEFAULT_OUT, name + ".png"), img)
    print("painted %d indoor textures into %s" % (len(items), p.DEFAULT_OUT))
    if "--board" in args:
        p.board(items, args[args.index("--board") + 1])


if __name__ == "__main__":
    main()
