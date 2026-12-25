# Paints the harbour town's textures: seamless tiles in a hand-painted style,
# computed with numpy (stone blocks with their light and shadow painted in,
# plaster, timber, slate, shingle, boards, cobbles, leaded glass), so the look
# lives as code in git and every run gives the same pixels.
#
#   blender --background --factory-startup --python tools/blender/paint_town_textures.py -- [out_dir] [--board <png>]
#
# out_dir defaults to assets/textures/town. Each texture is a PNG that tiles
# both ways (every noise and every block layout wraps at the edges), except
# the door, which is one picture. --board also writes a swatch board of them
# all, for looking. Runs in Blender only for its numpy; nothing here uses bpy.

import os
import struct
import sys
import zlib

import numpy as np

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_OUT = os.path.join(REPO, "assets", "textures", "town")
N = 512

# Where the light comes from on a wall, in the picture (x right, y down): from
# above and a little to the left, so a stone's top edge is lit.
LIGHT = np.array([0.45, 0.89])


# --- Noise -----------------------------------------------------------------------

def value_noise(rng, cells_x, cells_y, size=N):
    """Smooth noise in 0..1 that wraps at the picture's edges: a grid of random
    values, interpolated with a smoothstep."""
    grid = rng.random((cells_y, cells_x))
    y = np.arange(size) * cells_y / size
    x = np.arange(size) * cells_x / size
    y0 = np.floor(y).astype(int)
    x0 = np.floor(x).astype(int)
    fy = y - y0
    fx = x - x0
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    y1 = (y0 + 1) % cells_y
    x1 = (x0 + 1) % cells_x
    y0 %= cells_y
    x0 %= cells_x
    a = grid[np.ix_(y0, x0)]
    b = grid[np.ix_(y0, x1)]
    c = grid[np.ix_(y1, x0)]
    d = grid[np.ix_(y1, x1)]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(rng, cells, octaves=4, stretch=(1, 1)):
    """Octaves of value noise, 0..1. `stretch` makes grain: (8, 1) is eight
    times as many cells across as down, so it streaks down the picture."""
    total = np.zeros((N, N))
    amp, norm = 1.0, 0.0
    c = cells
    for _ in range(octaves):
        total += amp * value_noise(rng, max(1, int(c * stretch[0])), max(1, int(c * stretch[1])))
        norm += amp
        amp *= 0.5
        c *= 2
    return total / norm


def voronoi(rng, cells, jitter=0.85):
    """Distances to the nearest and the second nearest of a jittered grid of
    points, and the nearest point's index, all wrapping. In pixels."""
    pts = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells)), -1) + 0.5
           + (rng.random((cells, cells, 2)) - 0.5) * jitter) * (N / cells)
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    cy = (yy * cells / N).astype(int)
    cx = (xx * cells / N).astype(int)
    d1 = np.full((N, N), 1e9)
    d2 = np.full((N, N), 1e9)
    idx = np.zeros((N, N), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ny = (cy + oy) % cells
            nx = (cx + ox) % cells
            p = pts[ny, nx]
            px = p[..., 0] + np.where(cx + ox < 0, -N, np.where(cx + ox >= cells, N, 0))
            py = p[..., 1] + np.where(cy + oy < 0, -N, np.where(cy + oy >= cells, N, 0))
            d = np.hypot(xx - px, yy - py)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            idx = np.where(closer, ny * cells + nx, idx)
            d1 = np.where(closer, d, d1)
    return d1, d2, idx


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def gradient(h):
    """The height field's slope, wrapping (x right, y down)."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    return gx, gy


def lit(h, strength):
    """Painted light from the height field: an edge facing the light is
    brighter, one facing away darker."""
    gx, gy = gradient(h)
    return 1.0 + strength * (gx * LIGHT[0] + gy * LIGHT[1])


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a + (b - a) * t


def rgb(c):
    return np.array(c, float)[None, None, :]


def jitter_color(rng, base, spread, count):
    """`count` colours around `base`: each channel moved together (value) and
    a little apart (hue), for stones, slates and boards."""
    base = np.array(base, float)
    v = 1 + (rng.random(count) - 0.5) * 2 * spread
    hue = (rng.random((count, 3)) - 0.5) * spread * 0.16
    return np.clip(base[None, :] * v[:, None] + hue, 0, 1)


# --- Blocks laid in courses ----------------------------------------------------------

def courses(rng, rows, per_row, stagger, gap):
    """Blocks laid in rows that wrap: each row is cut into blocks of random
    widths, every other row shifted. Returns each pixel's block id, how far it
    is from its block's edge (pixels), and its row."""
    heights = rng.random(rows) * 0.4 + 0.8
    edges_y = np.concatenate([[0], np.cumsum(heights / heights.sum() * N)]).astype(int)
    block = np.zeros((N, N), int)
    edge = np.zeros((N, N))
    row_of = np.zeros((N, N), int)
    xx = np.arange(N)
    next_id = 0
    for r in range(rows):
        y0, y1 = edges_y[r], edges_y[r + 1]
        k = rng.integers(per_row[0], per_row[1] + 1)
        widths = rng.random(k) * 0.7 + 0.65
        cuts = np.concatenate([[0], np.cumsum(widths / widths.sum() * N)])
        shift = (rng.random() * N if stagger is None else (stagger * N if r % 2 else 0)) % N
        local = (xx - shift) % N
        bid = np.searchsorted(cuts, local, side="right") - 1
        dx = np.minimum(local - cuts[bid], cuts[bid + 1] - local)
        yy = np.arange(y0, y1)
        dy = np.minimum(yy - y0, y1 - 1 - yy)
        block[y0:y1] = (bid + next_id)[None, :]
        edge[y0:y1] = np.minimum(dx[None, :], dy[:, None])
        row_of[y0:y1] = r
        next_id += k
    return block, edge, row_of, next_id


def stone_courses(seed, base, mortar, rows, per_row, spread=0.13, bevel=7.0, gap=2.5, lichen=0.0):
    rng = np.random.default_rng(seed)
    block, edge, _, count = courses(rng, rows, per_row, None, gap)
    colors = jitter_color(rng, base, spread, count)
    col = colors[block]
    grain = fbm(rng, 6, 5)
    speck = fbm(rng, 48, 2)
    col = col * (0.82 + 0.3 * grain[..., None]) * (0.92 + 0.12 * speck[..., None])
    # A chipped edge: the mortar line wanders.
    wobble = (fbm(rng, 20, 3) - 0.5) * 5
    e = edge + wobble
    h = smoothstep(gap, gap + bevel, e) * (0.85 + 0.15 * grain)
    shade = lit(h * 10, 0.55)
    ao = 0.62 + 0.38 * smoothstep(gap - 1, gap + bevel * 1.6, e)
    col = col * shade[..., None] * ao[..., None]
    col = mix(rgb(mortar) * (0.85 + 0.2 * grain[..., None]), col, smoothstep(gap - 0.5, gap + 0.8, e))
    if lichen > 0:
        patch = smoothstep(0.62, 0.78, fbm(rng, 5, 4)) * lichen
        col = mix(col, rgb((0.47, 0.52, 0.32)) * (0.8 + 0.4 * speck[..., None]), patch * smoothstep(gap, gap + 2, e))
    return col


def rubble(seed, base, mortar, cells, spread=0.16, lichen=0.25):
    rng = np.random.default_rng(seed)
    d1, d2, idx = voronoi(rng, cells, 0.9)
    colors = jitter_color(rng, base, spread, cells * cells)
    grain = fbm(rng, 6, 5)
    speck = fbm(rng, 48, 2)
    edge = (d2 - d1) * 0.5 + (fbm(rng, 24, 3) - 0.5) * 4
    h = smoothstep(1.5, 12, edge) * (0.7 + 0.3 * smoothstep(0, 1, 1 - d1 / (N / cells)))
    col = colors[idx] * (0.8 + 0.3 * grain[..., None]) * (0.9 + 0.15 * speck[..., None])
    col = col * lit(h * 12, 0.5)[..., None] * (0.6 + 0.4 * smoothstep(1, 16, edge))[..., None]
    col = mix(rgb(mortar) * (0.8 + 0.25 * grain[..., None]), col, smoothstep(1.0, 2.5, edge))
    patch = smoothstep(0.6, 0.8, fbm(rng, 4, 4)) * lichen
    col = mix(col, rgb((0.45, 0.50, 0.30)) * (0.75 + 0.5 * speck[..., None]), patch * smoothstep(2, 6, edge))
    return col


def dressed(seed, base):
    """Dressed stone with no joints in it: the arch stones, sills, lintels,
    copings and string courses, each piece its own stone, so the picture is
    only the stone's face: fine grain, a few pits, faint tool marks."""
    rng = np.random.default_rng(seed)
    broad = fbm(rng, 3, 4)
    grain = fbm(rng, 30, 3)
    pits = smoothstep(0.82, 0.9, fbm(rng, 40, 2))
    tool = 0.5 + 0.5 * np.sin(np.arange(N)[None, :] * 2 * np.pi * 24 / N + fbm(rng, 6, 3) * 4)
    col = rgb(base) * (0.88 + 0.18 * broad[..., None]) * (0.93 + 0.1 * grain[..., None])
    col = col * (0.97 + 0.04 * tool[..., None]) * (1 - 0.25 * pits[..., None])
    lichen = smoothstep(0.72, 0.85, fbm(rng, 5, 4)) * 0.4
    return mix(col, rgb((0.5, 0.53, 0.36)), lichen)


def cobbles(seed):
    rng = np.random.default_rng(seed)
    d1, d2, idx = voronoi(rng, 11, 0.75)
    colors = jitter_color(rng, (0.53, 0.51, 0.47), 0.14, 121)
    grain = fbm(rng, 8, 4)
    edge = (d2 - d1) * 0.5
    dome = 1 - smoothstep(0, N / 11 * 0.7, d1)
    h = smoothstep(2, 14, edge) * (0.6 + 0.4 * dome)
    col = colors[idx] * (0.85 + 0.25 * grain[..., None])
    col = col * lit(h * 14, 0.5)[..., None] * (0.55 + 0.45 * smoothstep(2, 14, edge))[..., None]
    return mix(rgb((0.25, 0.22, 0.18)), col, smoothstep(1.5, 3.5, edge))


# --- Plaster, timber, boards ------------------------------------------------------------

def plaster(seed, base):
    rng = np.random.default_rng(seed)
    broad = fbm(rng, 3, 4)
    fine = fbm(rng, 40, 3)
    stain = smoothstep(0.55, 0.85, fbm(rng, 5, 5))
    col = rgb(base) * (0.9 + 0.16 * broad[..., None]) * (0.95 + 0.08 * fine[..., None])
    col = mix(col, rgb(base) * np.array([0.82, 0.8, 0.74]), stain * 0.6)
    # A few fine cracks: thin dark lines where a ridged noise peaks.
    ridge = 1 - np.abs(fbm(rng, 7, 4) * 2 - 1)
    crack = smoothstep(0.965, 0.99, ridge) * smoothstep(0.6, 0.75, fbm(rng, 4, 2))
    col = col * (1 - 0.35 * crack[..., None])
    # Patches where the wash has flaked to the stone beneath.
    flake = smoothstep(0.80, 0.815, fbm(rng, 6, 5))
    under = stone_courses(seed + 7, (0.6, 0.55, 0.47), (0.5, 0.47, 0.42), 10, (4, 7), bevel=3, gap=1.5)
    col = mix(col, under, flake * 0.9)
    edge_shade = lit(flake * 6, 0.6)
    return col * edge_shade[..., None]


def wood_grain(rng, base, dark, streak_cells=(3, 40), knots=4):
    """Grain running across the picture (along x): stretched noise, rings
    made by banding it, and a few knots."""
    g = fbm(rng, 4, 4, stretch=(streak_cells[0] / 4, streak_cells[1] / 4))
    rings = 0.5 + 0.5 * np.sin(g * 34)
    col = mix(rgb(dark), rgb(base), (0.55 + 0.45 * rings) * (0.6 + 0.4 * g))
    yy, xx = np.mgrid[0:N, 0:N]
    for _ in range(knots):
        kx, ky = rng.random(2) * N
        dx = (xx - kx + N / 2) % N - N / 2
        dy = (yy - ky + N / 2) % N - N / 2
        r = np.hypot(dx * 0.6, dy * 1.6)
        col = mix(col, rgb(dark) * 0.7, smoothstep(9, 3, r) * 0.9)
    return col


def timber(seed, base, dark, weather=0.0):
    rng = np.random.default_rng(seed)
    col = wood_grain(rng, base, dark)
    if weather:
        silver = fbm(rng, 6, 4, stretch=(0.5, 4))
        col = mix(col, rgb((0.55, 0.54, 0.5)) * (0.8 + 0.3 * silver[..., None]), smoothstep(0.35, 0.8, silver) * weather)
    return col


def boards(seed, base, dark, count, vertical, weather, tar=0.0):
    """Planks side by side, each its own shade, a dark gap between, nail heads
    at the ends. Vertical boards run up the picture (cladding); horizontal
    ones across it (a deck)."""
    rng = np.random.default_rng(seed)
    grain = wood_grain(np.random.default_rng(seed + 1), base, dark, streak_cells=(2, 60), knots=6)
    if vertical:
        grain = grain.transpose(1, 0, 2)
    colors = jitter_color(rng, (1, 1, 1), 0.14, count)
    pos = np.arange(N)
    widths = rng.random(count) * 0.4 + 0.8
    cuts = np.concatenate([[0], np.cumsum(widths / widths.sum() * N)])
    board = np.searchsorted(cuts, pos, side="right") - 1
    d = np.minimum(pos - cuts[board], cuts[board + 1] - pos)
    if vertical:
        b2 = np.broadcast_to(board[None, :], (N, N))
        d2 = np.broadcast_to(d[None, :], (N, N))
    else:
        b2 = np.broadcast_to(board[:, None], (N, N))
        d2 = np.broadcast_to(d[:, None], (N, N))
    col = grain * colors[b2]
    h = smoothstep(1, 6, d2)
    col = col * lit(h * 8, 0.5)[..., None] * (0.55 + 0.45 * smoothstep(0.5, 5, d2))[..., None]
    if weather:
        silver = fbm(rng, 5, 4, stretch=(4, 0.5) if vertical else (0.5, 4))
        col = mix(col, rgb((0.58, 0.57, 0.53)) * (0.75 + 0.35 * silver[..., None]), smoothstep(0.3, 0.8, silver) * weather)
    if tar:
        sheen = fbm(rng, 10, 3)
        col = mix(col, rgb((0.09, 0.08, 0.07)) * (0.8 + 0.6 * sheen[..., None]), tar * (0.75 + 0.25 * sheen[..., None]))
    # Butt joints: each board is cut once across, at its own place.
    joint = rng.random(count) * N
    along = np.arange(N)
    if vertical:
        dj = np.abs(((along[:, None] - joint[b2]) + N / 2) % N - N / 2)
    else:
        dj = np.abs(((along[None, :] - joint[b2]) + N / 2) % N - N / 2)
    col = col * (0.5 + 0.5 * smoothstep(0.5, 2.5, dj))[..., None]
    nail = smoothstep(3.5, 1.5, np.hypot(np.minimum(dj, 99) - 8, d2 - (cuts[b2 + 1] - cuts[b2]) / 2))
    col = mix(col, rgb((0.15, 0.13, 0.12)), nail * 0.8)
    return np.broadcast_to(col, (N, N, 3)).copy()


# --- Roofs ---------------------------------------------------------------------------

def roof_tiles(seed, base, spread, rows, per_row, lap, rough, silver=0.0):
    """Slates or shingles: rows up the picture (y up the slope runs to the
    top), each tile's lower edge laps over the row below with a shadow under
    it. The picture's top is the ridge side."""
    rng = np.random.default_rng(seed)
    block, edge, row_of, count = courses(rng, rows, per_row, 0.5, 1.0)
    colors = jitter_color(rng, base, spread, count)
    grain = fbm(rng, 6, 4, stretch=(1, 3) if rough else (1, 1))
    col = colors[block] * (0.85 + 0.25 * grain[..., None])
    # Distance up from each tile's bottom edge (a row's last pixel line).
    row_h = N / rows
    yy = np.mgrid[0:N, 0:N][0]
    from_bottom = (row_h - 1 - (yy - row_of * row_h)) % row_h
    shadow = 0.45 + 0.55 * smoothstep(0, lap, from_bottom)
    tip = smoothstep(2.5, 0.5, from_bottom) * 0.25
    col = col * shadow[..., None] * (1 + tip[..., None])
    gap = smoothstep(0.5, 2.0, edge)
    col = col * (0.4 + 0.6 * gap[..., None])
    if silver:
        s = fbm(rng, 5, 4)
        col = mix(col, rgb((0.62, 0.61, 0.58)) * (0.8 + 0.3 * grain[..., None]), smoothstep(0.35, 0.85, s) * silver)
    moss = smoothstep(0.7, 0.85, fbm(rng, 5, 4)) * smoothstep(row_h * 0.5, 0, from_bottom)
    col = mix(col, rgb((0.36, 0.42, 0.22)), moss * 0.7)
    return col


# --- Glass, the door, metal ----------------------------------------------------------

def leaded_glass(seed):
    """Diamond panes in lead: four diamonds across the tile. Returns the
    colour by day and the mask of what glows at night."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    period = N / 4
    a = ((xx + yy) % period) / period
    b = ((xx - yy) % period) / period
    lead_d = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)) * period
    lead = smoothstep(7, 4, lead_d)
    pane = ((np.floor((xx + yy) / period) * 7 + np.floor((xx - yy) / period) * 13) % 17).astype(int)
    tints = jitter_color(rng, (0.22, 0.30, 0.34), 0.25, 17)
    sheen = smoothstep(0.4, 1.0, value_noise(rng, 2, 2)) * 0.5
    col = tints[pane] * (0.8 + 0.4 * fbm(rng, 6, 3)[..., None]) + sheen[..., None] * 0.18
    col = mix(col, rgb((0.11, 0.11, 0.12)), lead)
    glow = (1 - lead) * (0.8 + 0.2 * fbm(rng, 4, 3))
    return col, glow


def door(seed):
    """A plank door with two iron straps and a ring, the picture the whole
    door (bottom of the picture at the threshold)."""
    col = boards(seed, (0.40, 0.27, 0.16), (0.2, 0.13, 0.08), 5, True, 0.25)
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    for y in (N * 0.22, N * 0.74):
        strap = smoothstep(16, 13, np.abs(yy - y)) * smoothstep(N * 0.96, N * 0.93, xx)
        col = mix(col, rgb((0.16, 0.15, 0.15)) * (0.8 + 0.4 * smoothstep(13, 6, np.abs(yy - y - 4)))[..., None], strap)
        for x in np.linspace(N * 0.1, N * 0.86, 7):
            rivet = smoothstep(5, 2, np.hypot(xx - x, yy - y))
            col = mix(col, rgb((0.42, 0.40, 0.38)), rivet)
    ring = np.abs(np.hypot(xx - N * 0.82, yy - N * 0.5) - 26)
    col = mix(col, rgb((0.18, 0.17, 0.16)), smoothstep(5, 2, ring))
    frame = smoothstep(10, 4, np.minimum(np.minimum(xx, N - xx), np.minimum(yy, N - yy)))
    return mix(col, col * 0.45, frame)


def iron(seed):
    rng = np.random.default_rng(seed)
    col = rgb((0.17, 0.16, 0.16)) * (0.75 + 0.5 * fbm(rng, 10, 4)[..., None])
    rust = smoothstep(0.6, 0.85, fbm(rng, 6, 4))
    return np.broadcast_to(mix(col, rgb((0.42, 0.23, 0.12)), rust * 0.7), (N, N, 3)).copy()


def painted(seed, paint):
    """Boards painted a colour, the paint worn through to the wood in places."""
    wood = boards(seed, (0.55, 0.42, 0.28), (0.3, 0.2, 0.12), 4, True, 0.3)
    rng = np.random.default_rng(seed + 3)
    wear = smoothstep(0.66, 0.8, fbm(rng, 8, 5))
    paint_col = rgb(paint) * (0.85 + 0.25 * fbm(rng, 5, 3)[..., None]) * (wood.mean(-1, keepdims=True) * 0.7 + 0.65)
    return mix(paint_col, wood, wear)


# --- Out ----------------------------------------------------------------------------

def write_png(path, img):
    img = np.clip(img, 0, 1)
    h, w, ch = img.shape
    data = (img * 255 + 0.5).astype(np.uint8)
    raw = b"".join(b"\x00" + data[y].tobytes() for y in range(h))
    color_type = 2 if ch == 3 else 0
    def chunk(tag, body):
        c = struct.pack(">I", len(body)) + tag + body
        return c + struct.pack(">I", zlib.crc32(tag + body) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def textures():
    """Every texture: name, picture. A name ending in _emit is a mask."""
    glass, glow = leaded_glass(41)
    return [
        ("ashlar", stone_courses(11, (0.66, 0.60, 0.50), (0.42, 0.39, 0.35), 5, (2, 4), lichen=0.15)),
        ("ashlar_old", stone_courses(12, (0.58, 0.55, 0.49), (0.38, 0.36, 0.33), 6, (2, 4), spread=0.18, lichen=0.45)),
        ("rubble", rubble(13, (0.57, 0.53, 0.46), (0.40, 0.37, 0.33), 6)),
        ("cobble", cobbles(14)),
        ("dressed", dressed(31, (0.74, 0.69, 0.58))),
        ("plaster", plaster(15, (0.90, 0.86, 0.76))),
        ("plaster_ochre", plaster(16, (0.86, 0.71, 0.47))),
        ("plaster_rose", plaster(17, (0.86, 0.70, 0.62))),
        ("timber", timber(18, (0.33, 0.23, 0.15), (0.17, 0.11, 0.07), weather=0.25)),
        ("timber_new", timber(19, (0.78, 0.58, 0.36), (0.55, 0.36, 0.18))),
        ("boards_tarred", boards(20, (0.30, 0.24, 0.18), (0.14, 0.10, 0.07), 9, True, 0.25, tar=0.7)),
        ("boards_grey", boards(21, (0.50, 0.42, 0.33), (0.27, 0.21, 0.15), 8, True, 0.75)),
        ("deck", boards(22, (0.55, 0.45, 0.34), (0.3, 0.23, 0.16), 7, False, 0.6)),
        ("slate", roof_tiles(23, (0.30, 0.32, 0.35), 0.14, 9, (6, 8), 5.0, False)),
        ("slate_green", roof_tiles(24, (0.31, 0.36, 0.33), 0.15, 9, (6, 8), 5.0, False)),
        ("shingle", roof_tiles(25, (0.50, 0.41, 0.31), 0.18, 11, (8, 12), 4.0, True, silver=0.3)),
        ("tile_red", roof_tiles(26, (0.62, 0.32, 0.22), 0.14, 10, (9, 11), 6.0, False)),
        ("glass", glass),
        ("glass_emit", np.broadcast_to(glow[..., None], (N, N, 3)).copy()),
        ("door", door(27)),
        ("iron", iron(28)),
        ("paint_compact", painted(29, (0.13, 0.34, 0.43))),
        ("paint_red", painted(30, (0.56, 0.17, 0.13))),
        ("paint_green", painted(32, (0.17, 0.36, 0.20))),
    ]


def board(items, path, cols=6, cell=256):
    rows = (len(items) + cols - 1) // cols
    out = np.full((rows * (cell + 8) + 8, cols * (cell + 8) + 8, 3), 0.93)
    for k, (_, img) in enumerate(items):
        r, c = divmod(k, cols)
        small = img[::N // cell, ::N // cell][:cell, :cell]
        y, x = 8 + r * (cell + 8), 8 + c * (cell + 8)
        out[y:y + cell, x:x + cell] = small
    write_png(path, out)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    board_path = None
    if "--board" in args:
        board_path = args[args.index("--board") + 1]
        args = [a for a in args if a not in ("--board", board_path)]
    out = args[0] if args else DEFAULT_OUT
    os.makedirs(out, exist_ok=True)
    items = textures()
    for name, img in items:
        write_png(os.path.join(out, name + ".png"), img)
    print("painted %d textures into %s" % (len(items), out))
    if board_path:
        board(items, board_path)
        print("board: " + board_path)


if __name__ == "__main__":
    main()
