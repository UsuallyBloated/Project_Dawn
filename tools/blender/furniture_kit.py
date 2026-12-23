# The furniture of the town's insides: tables, beds, hearths, shelves of
# goods, a loom, an altar, each one piece with a name, its size, how it
# stands, the plain boxes that stop a body, and the code that draws it.
#
# A piece is drawn once, into its own model (assets/models/pieces/in_<name>.glb,
# written by build_coldrun.py), and stood wherever a room wants it
# (interior_kit.py `Inside.put`), so a hundred chairs are one mesh and the
# art agent can give any of them a better one by its name.
#
# In its own frame a piece faces -y. One that stands against a wall has its
# back at y = 0 and its middle at x = 0; a free one has its middle at the
# origin; one hung on a wall has its back at y = 0 and hangs at the height it
# is drawn at; one hung from a ceiling hangs from z = 0. Its size is (width,
# depth, height).
#
# Everything is a body's to stand on, so a bench and a stool (under half a
# metre) are stepped onto and a table is jumped onto; what is too small to
# matter to a body (a mug, a candle) is trim and has no box.

import math
import random

from mathutils import Matrix, Vector

import town_kit as k

PIECES = {}


class Piece:
    def __init__(self, name, size, stands, boxes, draw, light=None):
        self.name, self.size, self.stands, self.boxes, self.draw, self.light = name, size, stands, boxes, draw, light


def piece(name, size, stands="wall", boxes=None, light=None):
    """Adds the decorated function to the kit. `stands`: "wall", "free",
    "hang", "ceiling" or "flat". `boxes`: what stops a body, [(x0, x1, y0, y1, z0, z1)];
    left out it is the whole piece; [] is nothing. `light`: where it burns,
    [(x, y, z), kind]."""
    w, d, h = size

    def add(fn):
        whole = [(-w / 2, w / 2, -d, 0.0, 0.0, h)] if stands == "wall" else [(-w / 2, w / 2, -d / 2, d / 2, 0.0, h)]
        PIECES[name] = Piece(name, size, stands, whole if boxes is None else boxes, fn, light)
        return fn
    return add


class Pen:
    """Draws in a piece's frame: trim only."""

    def __init__(self, b, m, seed=0):
        self.b, self.m = b, m
        self.rng = random.Random(seed)

    def box(self, x0, x1, y0, y1, z0, z1, mat, **kw):
        with self.b.deco():
            self.b.box(self.m, x0, x1, y0, y1, z0, z1, mat, **kw)

    def block(self, x, y, z, w, d, h, mat, turn=0.0, **kw):
        """A box by its middle and its foot, turned about the upright."""
        with self.b.deco():
            self.b.cbox(self.m @ k.at(x, y, 0.0, turn), 0, 0, z, w, d, h, mat, **kw)

    def turned(self, x, y, profile, mat, sides=8):
        self.b.lathe(self.m, profile, mat, sides, 0.2, cx=x, cy=y)

    def leg(self, x, y, z0, z1, r, mat):
        """A turned leg."""
        t = z1 - z0
        self.turned(x, y, [(z0, r * 0.7), (z0 + t * 0.12, r), (z0 + t * 0.2, r * 0.62), (z0 + t * 0.62, r * 0.98), (z0 + t * 0.78, r * 0.66), (z1, r)], mat, 6)

    def beam(self, a, c, w, d, mat):
        with self.b.deco():
            self.b.beam(self.m, a, c, w, d, mat)

    def hull(self, pts, mat, **kw):
        with self.b.deco():
            self.b.hull([self.m @ Vector(p) for p in pts], mat, **kw)

    def picture(self, corners, name):
        with self.b.deco():
            self.b.picture(self.m, corners, name)

    def flat(self, x0, x1, y0, y1, z, name):
        """A picture lying face up, its top to the back."""
        self.picture([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], name)

    def front(self, x0, x1, y, z0, z1, name):
        """A picture upright, facing -y."""
        self.picture([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], name)

    def slab(self, corners, name, thick, edge):
        """A thin thing with a picture for its front (an open book, a sheet of
        accounts, a hanging): the corners as for `picture`."""
        c = [Vector(q) for q in corners]
        n = (c[1] - c[0]).cross(c[3] - c[0]).normalized()
        world = self.m.to_3x3()
        for i in range(4):
            a, e = c[i], c[(i + 1) % 4]
            self.b._skin([self.m @ q for q in (a, e, e - n * thick, a - n * thick)], edge, world @ (e - a).cross(n))
        self.picture(corners, name)

    def sweep(self, path, profile, mat, **kw):
        self.b.sweep(self.m, path, profile, mat, **kw)

    # --- Small things ---------------------------------------------------------

    def mug(self, x, y, z, mat="swatch:pewter"):
        self.turned(x, y, [(z, 0.036), (z + 0.09, 0.032)], mat, 7)
        self.box(x + 0.03, x + 0.055, y - 0.006, y + 0.006, z + 0.02, z + 0.07, mat)

    def plate(self, x, y, z, mat="swatch:cream", r=0.11):
        self.turned(x, y, [(z, r * 0.55), (z + 0.012, r), (z + 0.016, r * 0.96)], mat, 9)

    def bowl(self, x, y, z, mat="swatch:clay", r=0.10):
        self.turned(x, y, [(z, r * 0.45), (z + r * 0.35, r * 0.86), (z + r * 0.75, r), (z + r * 0.72, r * 0.88)], mat, 8)

    def bottle(self, x, y, z, mat="swatch:glass_green", h=0.24):
        self.turned(x, y, [(z, h * 0.17), (z + h * 0.55, h * 0.17), (z + h * 0.72, h * 0.06), (z + h * 0.95, h * 0.06), (z + h, h * 0.075)], mat, 7)

    def jug(self, x, y, z, mat="swatch:glaze_blue", h=0.24):
        self.turned(x, y, [(z, h * 0.26), (z + h * 0.35, h * 0.38), (z + h * 0.72, h * 0.2), (z + h, h * 0.25)], mat, 8)
        self.box(x + h * 0.24, x + h * 0.42, y - 0.01, y + 0.01, z + h * 0.35, z + h * 0.8, mat)

    def pot(self, x, y, z, mat="swatch:clay", r=0.11):
        self.turned(x, y, [(z, r * 0.6), (z + r * 0.8, r), (z + r * 1.5, r * 0.75), (z + r * 1.7, r * 0.86)], mat, 8)

    def loaf(self, x, y, z, turn=0.0):
        self.hull([(x + math.cos(turn) * a - math.sin(turn) * c, y + math.sin(turn) * a + math.cos(turn) * c, z + h)
                   for (a, c, h) in ((-0.13, -0.05, 0), (0.13, -0.05, 0), (0.13, 0.05, 0), (-0.13, 0.05, 0), (-0.10, 0.0, 0.085),
                                     (0.10, 0.0, 0.085), (-0.1, -0.05, 0.05), (0.1, -0.05, 0.05), (-0.1, 0.05, 0.05), (0.1, 0.05, 0.05))], "swatch:bread")

    def candle(self, x, y, z, h=0.16, dish=True):
        if dish:
            self.turned(x, y, [(z, 0.05), (z + 0.012, 0.06), (z + 0.018, 0.02), (z + 0.05, 0.022)], "swatch:brass", 8)
            z += 0.045
        self.turned(x, y, [(z, 0.014), (z + h, 0.012)], "swatch:wax", 6)
        self.turned(x, y, [(z + h, 0.006), (z + h + 0.018, 0.012), (z + h + 0.05, 0.0)], "glow_fire", 5)

    def cushion(self, x, y, z, w, d, mat, h=0.09):
        self.hull([(x + sx * w / 2 * a, y + sy * d / 2 * a, z + q) for sx in (-1, 1) for sy in (-1, 1) for (a, q) in ((0.9, 0.0), (1.0, h * 0.5), (0.86, h))], mat)

    def books_row(self, x0, x1, y, z, h=0.27, d=0.2):
        """A row of books standing, their spines to the front."""
        self.box(x0, x1, y, y + d, z, z + h, "swatch:paper")
        u = self.rng.random()
        n = (x1 - x0) / 1.2
        pts = [self.m @ Vector(p) for p in ((x0, y - 0.012, z), (x1, y - 0.012, z), (x1, y - 0.012, z + h * 1.02), (x0, y - 0.012, z + h * 1.02))]
        uvs = [(u, 0), (u + n, 0), (u + n, 1), (u, 1)]
        if self.m.determinant() < 0:
            pts.reverse()
            uvs.reverse()
        with self.b.deco():
            self.b.quad(pts, "books", uvs)

    def panel_doors(self, x0, x1, y, z0, z1, n, mat, knob="swatch:brass"):
        """`n` framed doors side by side on a front at y, each a panel sunk in
        its frame."""
        w = (x1 - x0) / n
        for i in range(n):
            a, c = x0 + i * w + 0.008, x0 + (i + 1) * w - 0.008
            self.box(a + 0.02, c - 0.02, y - 0.012, y + 0.012, z0 + 0.028, z1 - 0.028, mat)
            f = min(0.055, (z1 - z0) * 0.27)
            for (xa, xb, za, zb) in ((a, a + f, z0 + 0.008, z1 - 0.008), (c - f, c, z0 + 0.008, z1 - 0.008),
                                     (a + f, c - f, z0 + 0.008, z0 + 0.008 + f), (a + f, c - f, z1 - 0.008 - f, z1 - 0.008)):
                self.box(xa, xb, y - 0.028, y, za, zb, mat)
            kx = c - f / 2 if i % 2 == 0 and n > 1 else a + f / 2
            self.b.lathe(self.m @ Matrix.Translation((kx, y - 0.027, (z0 + z1) / 2)) @ Matrix.Rotation(math.pi / 2, 4, "X"),
                         [(0.0, 0.008), (0.012, 0.007), (0.018, 0.016), (0.03, 0.0)], knob, 6)


# --- Tables -----------------------------------------------------------------------------

def _trestle_table(p, w, d, h, top="oak", under="timber"):
    n = 4
    for i in range(n):
        y0 = -d / 2 + d * i / n
        p.box(-w / 2, w / 2, y0 + 0.003, y0 + d / n - 0.003, h - 0.045, h - 0.001 * (i % 2), top, grain=p.m.to_3x3() @ Vector((1, 0, 0)))
    for s in (-1, 1):
        p.box(s * w / 2 - 0.05 if s > 0 else -w / 2 - 0.012, w / 2 + 0.012 if s > 0 else -w / 2 + 0.05, -d / 2 - 0.012, d / 2 + 0.012, h - 0.062, h + 0.012, top,
              grain=p.m.to_3x3() @ Vector((0, 1, 0)))
        x = s * (w / 2 - 0.28)
        p.box(x - 0.035, x + 0.035, -d / 2 + 0.06, d / 2 - 0.06, h - 0.11, h - 0.045, under)
        p.box(x - 0.04, x + 0.04, -d / 2 + 0.05, d / 2 - 0.05, 0.0, 0.07, under)
        p.box(x - 0.022, x + 0.022, -d * 0.2, d * 0.2, 0.07, h - 0.11, under)
    p.box(-w / 2 + 0.2, w / 2 - 0.2, -0.022, 0.022, 0.26, 0.36, under)


@piece("table_long", (1.9, 0.8, 0.77), "free")
def _(p):
    _trestle_table(p, 1.9, 0.8, 0.76)
    p.plate(-0.55, -0.2, 0.766)
    p.plate(0.5, 0.18, 0.766)
    p.mug(-0.3, -0.18, 0.766)
    p.mug(0.28, 0.22, 0.766)
    p.jug(0.02, 0.05, 0.766)
    p.loaf(-0.42, 0.14, 0.766, 0.4)
    p.candle(0.62, -0.1, 0.766)


@piece("table_plain", (1.7, 0.78, 0.77), "free")
def _(p):
    _trestle_table(p, 1.7, 0.78, 0.76, "timber_new", "timber")
    p.bowl(-0.4, 0.08, 0.766, "swatch:glaze_green", 0.13)
    p.mug(0.2, -0.15, 0.766, "swatch:clay")
    p.block(0.5, 0.05, 0.766, 0.32, 0.2, 0.02, "timber", 14)
    p.loaf(0.5, 0.05, 0.786, 0.3)


@piece("table_games", (1.0, 1.0, 0.76), "free")
def _(p):
    p.turned(0, 0, [(0.71, 0.46), (0.72, 0.5), (0.745, 0.5), (0.76, 0.48)], "oak", 12)
    p.leg(0, 0, 0.1, 0.71, 0.07, "timber")
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.5
        p.beam((0.02 * math.cos(a), 0.02 * math.sin(a), 0.22), (0.36 * math.cos(a), 0.36 * math.sin(a), 0.03), 0.06, 0.06, "timber")
    c, s = math.cos(math.radians(12)) * 0.175, math.sin(math.radians(12)) * 0.175
    p.slab([(-c + s, -s - c, 0.7835), (c + s, s - c, 0.7835), (c - s, s + c, 0.7835), (-c - s, -s + c, 0.7835)], "prints:board", 0.0235, "timber")
    for i in range(7):
        a = p.rng.uniform(0, 6.28)
        r = p.rng.uniform(0.02, 0.15)
        p.turned(r * math.cos(a), r * math.sin(a), [(0.784, 0.014), (0.794, 0.014)], "swatch:bone" if i % 2 else "swatch:charred", 6)
    p.mug(0.32, 0.12, 0.76)
    p.mug(-0.3, -0.18, 0.76)


@piece("table_side", (0.55, 0.42, 0.7))
def _(p):
    p.box(-0.275, 0.275, -0.42, 0.0, 0.66, 0.69, "oak")
    p.box(-0.245, 0.245, -0.39, -0.03, 0.55, 0.66, "timber")
    p.panel_doors(-0.2, 0.2, -0.392, 0.56, 0.65, 1, "oak")
    for x in (-0.225, 0.225):
        for y in (-0.37, -0.05):
            p.leg(x, y, 0.0, 0.55, 0.026, "timber")
    p.candle(-0.12, -0.2, 0.69, 0.13)
    p.block(0.1, -0.2, 0.691, 0.17, 0.12, 0.035, "swatch:leather_red", 20)


@piece("desk", (1.35, 0.68, 0.79))
def _(p):
    p.box(-0.675, 0.675, -0.68, 0.0, 0.74, 0.785, "oak")
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.64, s * 0.27))
        p.box(x0, x1, -0.62, -0.02, 0.0, 0.74, "timber")
        p.panel_doors(x0 + 0.02, x1 - 0.02, -0.622, 0.46, 0.7, 1, "oak")
        p.panel_doors(x0 + 0.02, x1 - 0.02, -0.622, 0.08, 0.44, 1, "oak")
    p.box(-0.27, 0.27, -0.05, -0.03, 0.2, 0.74, "timber")
    p.block(0, -0.38, 0.785, 0.5, 0.37, 0.012, "swatch:leather")
    p.slab([(-0.225, -0.55, 0.812), (0.225, -0.55, 0.812), (0.225, -0.21, 0.83), (-0.225, -0.21, 0.83)], "prints:ledger", 0.03, "swatch:paper")
    p.turned(0.4, -0.3, [(0.785, 0.035), (0.83, 0.03), (0.835, 0.015)], "swatch:ink", 7)
    p.beam((0.4, -0.3, 0.83), (0.45, -0.24, 1.0), 0.02, 0.004, "swatch:cream")
    p.candle(-0.48, -0.2, 0.785)
    for i in range(3):
        p.block(0.42 + 0.02 * i, -0.12, 0.786 + 0.035 * i, 0.24 - 0.03 * i, 0.17, 0.034, ("swatch:leather_green", "swatch:leather", "swatch:leather_red")[i], 6 * i)


@piece("workbench", (1.9, 0.72, 0.88))
def _(p):
    p.box(-0.95, 0.95, -0.72, -0.02, 0.79, 0.87, "timber_new")
    for x in (-0.85, 0.85):
        for y in (-0.64, -0.1):
            p.box(x - 0.05, x + 0.05, y - 0.05, y + 0.05, 0.0, 0.79, "timber")
    p.box(-0.8, 0.8, -0.6, -0.12, 0.2, 0.235, "timber")
    p.box(-0.86, -0.55, -0.8, -0.725, 0.62, 0.86, "timber")     # the vice
    p.turned(-0.7, -0.76, [(0.66, 0.02), (0.68, 0.02)], "iron", 6)
    p.beam((-0.7, -0.9, 0.72), (-0.7, -0.72, 0.72), 0.03, 0.03, "iron")
    p.block(0.1, -0.35, 0.871, 0.5, 0.09, 0.05, "timber", 8)
    p.block(0.55, -0.3, 0.871, 0.24, 0.08, 0.07, "timber", -14)
    p.block(0.3, -0.55, 0.871, 0.28, 0.03, 0.015, "iron", 30)
    p.block(0.42, -0.5, 0.871, 0.1, 0.06, 0.05, "iron", 30)
    for i in range(4):
        p.block(-0.45 + i * 0.27, -0.36, 0.236, 0.2, 0.3, 0.16 + 0.05 * (i % 2), ("timber", "swatch:clay", "timber_new", "swatch:pewter")[i], 4 * i)


def _counter(p, w, mat, top="oak"):
    p.box(-w / 2, w / 2, -0.62, 0.0, 0.98, 1.03, top)
    p.box(-w / 2 + 0.03, w / 2 - 0.03, -0.57, -0.03, 0.09, 0.98, mat)
    p.box(-w / 2 + 0.05, w / 2 - 0.05, -0.55, -0.05, 0.0, 0.09, "timber")
    n = round(w / 0.55)
    for i in range(n):
        x0 = -w / 2 + 0.05 + (w - 0.1) * i / n
        x1 = -w / 2 + 0.05 + (w - 0.1) * (i + 1) / n
        for (a, c, z0, z1) in ((x0 + 0.01, x0 + 0.07, 0.12, 0.95), (x1 - 0.07, x1 - 0.01, 0.12, 0.95), (x0 + 0.07, x1 - 0.07, 0.12, 0.2), (x0 + 0.07, x1 - 0.07, 0.86, 0.95)):
            p.box(a, c, -0.59, -0.56, z0, z1, mat)


@piece("counter", (1.6, 0.62, 1.03))
def _(p):
    _counter(p, 1.6, "timber")
    p.block(-0.45, -0.3, 1.03, 0.3, 0.22, 0.012, "swatch:paper", 10)
    p.turned(0.35, -0.3, [(1.03, 0.08), (1.045, 0.08), (1.05, 0.015), (1.36, 0.012)], "swatch:brass", 8)   # scales
    p.box(0.13, 0.57, -0.306, -0.294, 1.35, 1.365, "swatch:brass")
    for x in (0.15, 0.55):
        p.turned(x, -0.3, [(1.13, 0.03), (1.15, 0.075), (1.153, 0.07)], "swatch:brass", 8)
        for q in (-0.05, 0.05):
            p.beam((x + q, -0.3, 1.15), (x, -0.3, 1.355), 0.004, 0.004, "swatch:brass")


@piece("counter_long", (2.4, 0.62, 1.03))
def _(p):
    _counter(p, 2.4, "paint_compact")
    p.slab([(-0.95, -0.52, 1.052), (-0.55, -0.52, 1.052), (-0.55, -0.2, 1.052), (-0.95, -0.2, 1.052)], "prints:accounts", 0.022, "swatch:paper")
    p.candle(-0.3, -0.18, 1.03)
    for i in range(5):
        p.turned(0.55 + 0.055 * i, -0.3 - 0.03 * (i % 2), [(1.03, 0.022), (1.03 + 0.012 * (5 - i), 0.022)], "swatch:gold" if i < 2 else "swatch:silver", 8)
    p.block(0.95, -0.3, 1.03, 0.26, 0.2, 0.13, "swatch:leather", -8)


# --- Seats -------------------------------------------------------------------------------

@piece("bench", (1.5, 0.32, 0.45), "free")
def _(p):
    p.box(-0.75, 0.75, -0.16, 0.16, 0.405, 0.45, "oak")
    for s in (-1, 1):
        x = s * 0.55
        p.hull([(x + q, y, z) for q in (-0.022, 0.022) for (y, z) in ((-0.15, 0.0), (0.15, 0.0), (0.12, 0.405), (-0.12, 0.405))], "timber")
    p.box(-0.53, 0.53, -0.018, 0.018, 0.28, 0.36, "timber")


@piece("stool", (0.36, 0.36, 0.46), "free")
def _(p):
    p.turned(0, 0, [(0.42, 0.165), (0.43, 0.18), (0.455, 0.18), (0.462, 0.16)], "oak", 9)
    for i in range(3):
        a = i * 2 * math.pi / 3
        p.beam((0.09 * math.cos(a), 0.09 * math.sin(a), 0.43), (0.155 * math.cos(a), 0.155 * math.sin(a), 0.0), 0.032, 0.032, "timber")


@piece("chair", (0.46, 0.48, 1.0), "free", [(-0.23, 0.23, -0.24, 0.24, 0.0, 0.46), (-0.23, 0.23, 0.19, 0.24, 0.46, 1.0)])
def _(p):
    p.box(-0.23, 0.23, -0.24, 0.2, 0.43, 0.46, "hemp")
    p.box(-0.235, 0.235, -0.245, 0.205, 0.40, 0.43, "timber")
    for x in (-0.2, 0.2):
        p.box(x - 0.02, x + 0.02, -0.22, -0.18, 0.0, 0.40, "timber")
        p.hull([(x + q, y, z) for q in (-0.02, 0.02) for (y, z) in ((0.17, 0.0), (0.21, 0.0), (0.21, 0.45), (0.25, 1.0), (0.215, 1.0), (0.17, 0.45))], "timber")
        p.box(x - 0.012, x + 0.012, -0.18, 0.17, 0.16, 0.19, "timber")
    for z in (0.58, 0.72, 0.87):
        t = (z - 0.45) / 0.55 * 0.04
        p.hull([(x, y + t, z + q) for x in (-0.182, 0.182) for y in (0.185, 0.2) for q in (0.0, 0.075)], "oak")


@piece("armchair", (0.74, 0.76, 1.05), "free", [(-0.37, 0.37, -0.36, 0.38, 0.0, 0.47), (-0.37, 0.37, 0.2, 0.38, 0.47, 1.05)])
def _(p):
    cloth = "swatch:leather_red"
    p.box(-0.33, 0.33, -0.34, 0.26, 0.14, 0.34, "swatch:leather")
    p.cushion(0, -0.05, 0.34, 0.5, 0.58, cloth, 0.14)
    p.hull([(x, y, z) for x in (-0.31, 0.31) for (y, z) in ((0.2, 0.3), (0.33, 0.3), (0.38, 1.0), (0.3, 1.05), (0.24, 1.0), (0.17, 0.5))], cloth)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.25, s * 0.37))
        p.hull([(x, y, z) for x in (x0, x1) for (y, z) in ((-0.33, 0.16), (0.3, 0.16), (0.3, 0.68), (-0.24, 0.62), (-0.33, 0.55))], cloth)
        for y in (-0.29, 0.27):
            p.leg(s * 0.3, y, 0.0, 0.16, 0.035, "timber")


@piece("settle", (1.5, 0.5, 1.3), "wall", [(-0.75, 0.75, -0.5, 0.0, 0.0, 0.46), (-0.75, 0.75, -0.07, 0.0, 0.46, 1.3)])
def _(p):
    p.box(-0.72, 0.72, -0.48, -0.03, 0.42, 0.46, "oak")
    p.box(-0.7, 0.7, -0.46, -0.05, 0.05, 0.42, "timber")
    p.panel_doors(-0.68, 0.68, -0.462, 0.07, 0.41, 3, "timber")
    p.box(-0.71, 0.71, -0.055, -0.02, 0.46, 1.27, "timber")
    for i in range(3):
        x0 = -0.68 + i * 0.455
        p.box(x0 + 0.02, x0 + 0.43, -0.068, -0.05, 0.58, 1.2, "oak")
    p.box(-0.76, 0.76, -0.09, 0.0, 1.27, 1.31, "oak")
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.755, s * 0.71))
        p.hull([(x, y, z) for x in (x0, x1) for (y, z) in ((-0.5, 0.0), (-0.004, 0.0), (-0.004, 1.265), (-0.2, 1.265), (-0.34, 0.78), (-0.5, 0.7))], "timber")
    p.cushion(-0.4, -0.27, 0.46, 0.42, 0.34, "wool_red", 0.08)
    p.cushion(0.42, -0.27, 0.46, 0.42, 0.34, "wool_blue", 0.08)


# --- Beds ---------------------------------------------------------------------------------

def _bed(p, w, long, wool, wood="timber", head=1.02, foot=0.72):
    """A bed with its head to the wall: posts, boards, a mattress on it, two
    or one pillows, a blanket turned down over the sheet."""
    for s in (-1, 1):
        x = s * (w / 2 - 0.04)
        p.box(x - 0.04, x + 0.04, -0.09, -0.01, 0.0, head + 0.06, wood)
        p.turned(x, -0.05, [(head + 0.06, 0.03), (head + 0.09, 0.045), (head + 0.13, 0.03), (head + 0.15, 0.0)], wood, 7)
        p.box(x - 0.04, x + 0.04, -long, -long + 0.08, 0.0, foot, wood)
        p.turned(x, -long + 0.04, [(foot, 0.03), (foot + 0.03, 0.045), (foot + 0.07, 0.03), (foot + 0.09, 0.0)], wood, 7)
        a, c = sorted((s * (w / 2 - 0.02), s * (w / 2 - 0.05)))
        p.box(a, c, -long + 0.08, -0.09, 0.22, 0.4, wood)
    p.box(-w / 2 + 0.08, w / 2 - 0.08, -0.065, -0.03, 0.3, head, wood)
    p.hull([(x, y, z) for y in (-0.07, -0.025) for (x, z) in ((-w / 2 + 0.08, head), (w / 2 - 0.08, head), (w * 0.22, head + 0.13), (-w * 0.22, head + 0.13))], wood)
    p.box(-w / 2 + 0.08, w / 2 - 0.08, -long + 0.025, -long + 0.06, 0.24, foot - 0.06, wood)
    p.hull([(sx * (w / 2 - 0.05) * a, y, z) for sx in (-1, 1) for (y, a, z) in ((-0.1, 1.0, 0.36), (-long + 0.09, 1.0, 0.36), (-0.1, 0.97, 0.56), (-long + 0.09, 0.97, 0.56))],
           "linen")
    n = 2 if w > 1.2 else 1
    for i in range(n):
        x = 0.0 if n == 1 else (-1) ** i * w * 0.23
        p.cushion(x, -0.32, 0.56, w * (0.4 if n == 2 else 0.68), 0.36, "linen", 0.13)
    # The blanket, over the sides, and the sheet turned back over its top.
    p.hull([(sx * (w / 2 - 0.008), y, z) for sx in (-1, 1) for y in (-0.72, -long + 0.073) for z in (0.3, 0.55)]
           + [(sx * (w / 2 - 0.06), y, 0.6) for sx in (-1, 1) for y in (-0.72, -long + 0.11)], wool)
    p.hull([(sx * (w / 2 + 0.006), y, z) for sx in (-1, 1) for y in (-0.6, -0.82) for z in (0.4, 0.56)]
           + [(sx * (w / 2 - 0.045), y, 0.62) for sx in (-1, 1) for y in (-0.6, -0.82)], "linen")


for _name, _wool in (("red", "wool_red"), ("blue", "wool_blue"), ("ochre", "wool_ochre")):
    def _single(p, wool=_wool):
        _bed(p, 0.98, 2.0, wool)

    def _double(p, wool=_wool):
        _bed(p, 1.5, 2.05, wool, "oak", 1.12, 0.78)
    piece("bed_" + _name, (0.98, 2.0, 0.6), "wall", [(-0.49, 0.49, -2.0, 0.0, 0.0, 0.6), (-0.49, 0.49, -0.09, 0.0, 0.6, 1.1)])(_single)
    piece("bed_double_" + _name, (1.5, 2.05, 0.6), "wall", [(-0.75, 0.75, -2.05, 0.0, 0.0, 0.6), (-0.75, 0.75, -0.09, 0.0, 0.6, 1.2)])(_double)


@piece("bed_poster", (1.66, 2.12, 0.62), "wall",
       [(-0.83, 0.83, -2.12, 0.0, 0.0, 0.62), (-0.83, 0.83, -0.1, 0.0, 0.62, 1.3), (-0.83, -0.74, -2.12, -2.03, 0.62, 2.1), (0.74, 0.83, -2.12, -2.03, 0.62, 2.1)])
def _(p):
    _bed(p, 1.6, 2.06, "wool_red", "oak", 1.25, 0.72)
    for sx in (-1, 1):
        for y in (-0.05, -2.07):
            p.turned(sx * 0.78, y, [(0.0, 0.045), (0.3, 0.05), (0.7, 0.05), (0.78, 0.03), (0.95, 0.045), (1.5, 0.028), (1.9, 0.026), (1.98, 0.04), (2.06, 0.04)], "timber", 8)
        # The curtains, tied back to the posts at the head.
        p.hull([(sx * x, y, z) for (x, y, z) in ((0.82, -0.12, 0.45), (0.74, -0.12, 0.45), (0.82, -0.42, 0.45), (0.74, -0.38, 0.45), (0.82, -0.12, 1.1), (0.74, -0.12, 1.1),
                                                 (0.82, -0.24, 1.1), (0.75, -0.24, 1.1))], "swatch:cloth_plum")
        p.hull([(sx * x, y, z) for (x, y, z) in ((0.82, -0.12, 1.1), (0.75, -0.12, 1.1), (0.82, -0.24, 1.1), (0.75, -0.24, 1.1), (0.82, -0.08, 2.04), (0.75, -0.08, 2.04),
                                                 (0.82, -0.75, 2.04), (0.75, -0.75, 2.04))], "swatch:cloth_plum")
    p.box(-0.85, 0.85, -2.14, 0.0, 2.05, 2.1, "timber")
    for (x0, x1, y0, y1) in ((-0.86, 0.86, -2.155, -2.12), (-0.86, -0.825, -2.12, -0.0), (0.825, 0.86, -2.12, -0.0)):
        p.box(x0, x1, y0, y1, 1.88, 2.07, "swatch:cloth_plum")


@piece("cot", (0.82, 1.92, 0.42), "wall")
def _(p):
    for s in (-1, 1):
        p.box(s * 0.385 - 0.02, s * 0.385 + 0.02, -1.9, -0.02, 0.2, 0.3, "timber")
        for y in (-0.1, -1.82):
            p.box(s * 0.385 - 0.035, s * 0.385 + 0.035, y - 0.035, y + 0.035, 0.0, 0.34, "timber")
    for y in (-0.05, -1.87):
        p.box(-0.35, 0.35, y - 0.02, y + 0.02, 0.21, 0.29, "timber")
    p.hull([(sx * 0.36 * a, y, z) for sx in (-1, 1) for (y, a, z) in ((-0.07, 1.0, 0.24), (-1.86, 1.0, 0.24), (-0.1, 0.94, 0.40), (-1.83, 0.94, 0.40))], "hemp")
    p.cushion(0, -0.28, 0.40, 0.5, 0.3, "linen", 0.09)
    p.hull([(sx * 0.375, y, z) for sx in (-1, 1) for y in (-0.75, -1.84) for z in (0.27, 0.39)] + [(sx * 0.33, y, 0.43) for sx in (-1, 1) for y in (-0.75, -1.84)], "swatch:cloth_brown")


@piece("cradle", (0.52, 0.86, 0.62), "free")
def _(p):
    p.hull([(sx * x, sy * y, z) for sx in (-1, 1) for sy in (-1, 1) for (x, y, z) in ((0.16, 0.36, 0.14), (0.24, 0.42, 0.42))], "oak")
    p.hull([(sx * 0.21, sy * 0.38, z) for sx in (-1, 1) for sy in (-1, 1) for z in (0.40, 0.44)], "linen")
    p.hull([(sx * 0.225, y, z) for sx in (-1, 1) for y in (0.1, -0.4) for z in (0.41, 0.47)], "wool_ochre")
    p.hull([(sx * x, y, z) for sx in (-1, 1) for y in (0.38, 0.425) for (x, z) in ((0.24, 0.40), (0.24, 0.55), (0.12, 0.64))], "timber")
    for y in (-0.32, 0.32):
        p.hull([(x, y + q, z) for q in (-0.02, 0.02) for (x, z) in ((-0.26, 0.07), (-0.14, 0.012), (0.14, 0.012), (0.26, 0.07), (0.18, 0.16), (-0.18, 0.16))], "timber")


# --- What holds things -----------------------------------------------------------------------

@piece("chest", (0.96, 0.52, 0.58))
def _(p):
    p.box(-0.47, 0.47, -0.51, -0.02, 0.04, 0.36, "oak")
    p.box(-0.48, 0.48, -0.52, -0.01, 0.0, 0.05, "timber")
    for i in range(4):
        a0, a1 = math.pi * i / 4, math.pi * (i + 1) / 4
        p.hull([(x, -0.265 - 0.25 * math.cos(a), 0.36 + 0.2 * math.sin(a) * s) for x in (-0.475, 0.475) for a in (a0, a1) for s in (0.0, 1.0)], "oak")
    for x in (-0.3, 0.3):
        p.box(x - 0.03, x + 0.03, -0.522, -0.01, 0.05, 0.365, "iron")
        for i in range(4):
            a0, a1 = math.pi * i / 4, math.pi * (i + 1) / 4
            p.hull([(x + q, -0.265 - r * math.cos(a), 0.36 + (r - 0.05) * math.sin(a)) for q in (-0.03, 0.03) for a in (a0, a1) for r in (0.245, 0.262)], "iron")
    p.box(-0.06, 0.06, -0.535, -0.505, 0.27, 0.42, "iron")


@piece("trunk", (0.8, 0.46, 0.46))
def _(p):
    p.box(-0.39, 0.39, -0.45, -0.01, 0.02, 0.3, "swatch:leather")
    p.box(-0.4, 0.4, -0.46, 0.0, 0.3, 0.45, "swatch:leather")
    for x in (-0.39, -0.13, 0.13, 0.39):
        p.box(x - 0.022, x + 0.022, -0.473, -0.03, 0.0, 0.463, "timber")
    p.box(-0.05, 0.05, -0.478, -0.455, 0.24, 0.35, "swatch:brass")


@piece("wardrobe", (1.18, 0.56, 2.05))
def _(p):
    p.box(-0.55, 0.55, -0.52, -0.02, 0.1, 1.94, "timber")
    p.box(-0.58, 0.58, -0.55, -0.01, 0.0, 0.11, "timber")
    p.panel_doors(-0.52, 0.52, -0.522, 0.42, 1.88, 2, "oak")
    p.panel_doors(-0.52, 0.52, -0.522, 0.14, 0.4, 2, "oak")
    p.sweep([(-0.56, -0.012, 1.94), (-0.56, -0.53, 1.94), (0.56, -0.53, 1.94), (0.56, -0.012, 1.94)], [(-0.05, 0.0), (0.0, 0.0), (0.035, 0.06), (0.035, 0.09), (-0.05, 0.09)], "timber")
    p.box(-0.54, 0.54, -0.51, -0.02, 1.94, 2.0, "timber")
    p.block(0.2, -0.26, 2.001, 0.42, 0.3, 0.2, "swatch:leather", 9)


@piece("dresser", (1.42, 0.48, 2.0), "wall", [(-0.71, 0.71, -0.48, 0.0, 0.0, 0.9), (-0.71, 0.71, -0.26, 0.0, 0.9, 2.0)])
def _(p):
    p.box(-0.69, 0.69, -0.46, -0.01, 0.06, 0.86, "timber")
    p.box(-0.71, 0.71, -0.48, 0.0, 0.86, 0.9, "oak")
    p.box(-0.67, 0.67, -0.43, -0.03, 0.0, 0.06, "timber")
    p.panel_doors(-0.66, 0.66, -0.462, 0.09, 0.62, 3, "oak")
    p.panel_doors(-0.66, 0.66, -0.462, 0.64, 0.84, 3, "oak")
    p.box(-0.69, 0.69, -0.035, -0.01, 0.9, 1.95, "timber")
    for s in (-1, 1):
        a, c = sorted((s * 0.69, s * 0.655))
        p.box(a, c, -0.25, -0.036, 0.9, 1.95, "timber")
    p.box(-0.72, 0.72, -0.27, 0.0, 1.95, 2.0, "oak")
    for j, z in enumerate((1.24, 1.6)):
        p.box(-0.655, 0.655, -0.22, -0.036, z, z + 0.022, "oak")
        for i in range(5):
            x = -0.53 + i * 0.265
            # Plates leaning on the back.
            q = Matrix.Translation((x, -0.085, z + 0.14)) @ Matrix.Rotation(math.radians(76), 4, "X")
            p.b.lathe(p.m @ q, [(0.0, 0.06), (0.012, 0.112), (0.018, 0.105)], ("swatch:cream", "swatch:glaze_blue", "swatch:pewter")[(i + j) % 3], 10)
    for i in range(5):
        p.mug(-0.5 + i * 0.25, -0.14, 0.9, ("swatch:clay", "swatch:pewter")[i % 2])
    p.jug(0.56, -0.33, 0.9, "swatch:glaze_green")
    p.bowl(-0.45, -0.34, 0.9, "swatch:clay", 0.13)


@piece("cupboard", (0.92, 0.46, 1.12))
def _(p):
    p.box(-0.44, 0.44, -0.44, -0.01, 0.07, 1.08, "timber")
    p.box(-0.46, 0.46, -0.46, 0.0, 1.08, 1.12, "oak")
    p.panel_doors(-0.41, 0.41, -0.442, 0.1, 1.05, 2, "oak")
    for x in (-0.4, 0.4):
        for y in (-0.4, -0.05):
            p.box(x - 0.03, x + 0.03, y - 0.03, y + 0.03, 0.0, 0.07, "timber")
    p.jug(-0.22, -0.22, 1.12)
    p.bowl(0.18, -0.24, 1.12, "swatch:copper", 0.12)


def _case(p, w, d, h, shelves, wood="timber"):
    """An open case of shelves. Returns the height of each shelf's top and
    the room above it."""
    p.box(-w / 2 + 0.03, w / 2 - 0.03, -0.03, -0.015, 0.04, h - 0.04, wood)
    for s in (-1, 1):
        a, c = sorted((s * w / 2, s * (w / 2 - 0.035)))
        p.box(a, c, -d, -0.004, 0.0, h - 0.03, wood)
    p.box(-w / 2 - 0.02, w / 2 + 0.02, -d - 0.02, 0.0, h - 0.03, h + 0.01, wood)
    out = []
    gap = (h - 0.09) / shelves
    for i in range(shelves):
        z = 0.06 + gap * i
        p.box(-w / 2 + 0.035, w / 2 - 0.035, -d + 0.012, -0.03, z - 0.025, z, "oak")
        out.append((z, gap - 0.03))
    return out


@piece("bookshelf", (1.12, 0.34, 2.05))
def _(p):
    for i, (z, room) in enumerate(_case(p, 1.12, 0.34, 2.05, 6)):
        if i == 2:
            p.books_row(-0.5, 0.12, -0.27, z, min(0.27, room))
            p.jug(0.3, -0.18, z, "swatch:brass", 0.2)
        else:
            cut = p.rng.uniform(0.2, 0.5)
            p.books_row(-0.51, cut, -0.27, z, min(0.27, room) * p.rng.uniform(0.86, 1.0))
            for j in range(2):
                p.block(cut + 0.02 + (0.5 - cut) / 2, -0.17, z + 0.035 * j, min(0.2, 0.48 - cut) if cut < 0.4 else 0.06, 0.16, 0.034, "swatch:leather", 4 * j)


def _goods(name):
    """A shop's shelves, by what is sold off them."""
    def draw(p):
        rows = _case(p, 1.3, 0.38, 2.05, 5)
        # The widest thing each kind of shelf holds: nothing is set down
        # where it would reach through the case's side.
        widest = {"bottles": 0.18, "cloth": 0.15, "bread": 0.16, "pots": 0.25, "candles": 0.2, "tackle": 0.25}[name]
        for i, (z, room) in enumerate(rows):
            x = -0.58
            while x < 0.6 - (0.36 if name == "bread" and i == 0 else widest):
                if name == "bottles":
                    mat = p.rng.choice(["swatch:glass_green", "swatch:glass_brown", "swatch:glass_blue", "swatch:wine", "swatch:clay"])
                    h = min(room, p.rng.uniform(0.16, 0.3))
                    if p.rng.random() < 0.7:
                        p.bottle(x + 0.05, p.rng.uniform(-0.28, -0.16), z, mat, h)
                        x += 0.11
                    else:
                        p.pot(x + 0.09, -0.2, z, p.rng.choice(["swatch:cream", "swatch:clay", "swatch:glaze_blue"]), 0.085)
                        x += 0.19
                elif name == "cloth":
                    mat = p.rng.choice(["wool_red", "wool_blue", "wool_ochre", "linen", "swatch:cloth_green", "swatch:cloth_plum", "swatch:cloth_grey"])
                    r = p.rng.uniform(0.055, 0.075)
                    for j in range(2):
                        q = Matrix.Translation((x + r, -0.355, z + r + j * r * 1.72 + 0.002)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
                        p.b.lathe(p.m @ q, [(0.0, r * 0.4), (0.004, r), (0.31, r)], mat, 7)
                    x += r * 2 + 0.012
                elif name == "bread":
                    if i == 0:
                        p.block(x + 0.18, -0.2, z, 0.34, 0.3, 0.26, "hemp")
                        x += 0.38
                    else:
                        p.loaf(x + 0.1, -0.2, z, 1.35 + p.rng.uniform(-0.15, 0.15))
                        x += 0.135
                elif name == "pots":
                    r = p.rng.uniform(0.07, 0.12)
                    kind = p.rng.random()
                    mat = p.rng.choice(["swatch:clay", "swatch:clay_dark", "swatch:glaze_blue", "swatch:glaze_green", "swatch:cream"])
                    if kind < 0.45:
                        p.pot(x + r, -0.2, z, mat, r)
                    elif kind < 0.75:
                        for j in range(3):
                            p.bowl(x + r, -0.2, z + j * 0.035, mat, r)
                    else:
                        p.jug(x + r, -0.2, z, mat, min(room, r * 2.6))
                    x += r * 2 + 0.03
                elif name == "candles":
                    if p.rng.random() < 0.65:
                        for j in range(6):
                            p.turned(x + 0.03 + (j % 3) * 0.045, -0.15 - (j // 3) * 0.06, [(z, 0.016), (z + min(room, 0.24), 0.013)], "swatch:wax", 5)
                        x += 0.18
                    else:
                        p.block(x + 0.1, -0.2, z, 0.18, 0.24, 0.14, "timber_new")
                        x += 0.22
                else:   # tools and tackle
                    kind = p.rng.random()
                    if kind < 0.4:
                        for j in range(3):
                            p.turned(x + 0.12, -0.2, [(z + j * 0.045, 0.10), (z + j * 0.045 + 0.022, 0.115), (z + j * 0.045 + 0.044, 0.10)], "swatch:rope", 9)
                        x += 0.26
                    elif kind < 0.7:
                        p.block(x + 0.12, -0.2, z, 0.22, 0.28, 0.16, "timber_new")
                        x += 0.26
                    else:
                        p.turned(x + 0.08, -0.2, [(z, 0.07), (z + 0.2, 0.075), (z + 0.2, 0.06)], "swatch:pewter", 8)
                        x += 0.18
    return draw


for _name in ("bottles", "cloth", "bread", "pots", "candles", "tackle"):
    piece("shelves_" + _name, (1.34, 0.4, 2.06))(_goods(_name))


@piece("wall_shelf", (1.1, 0.24, 0.5), "hang", [])
def _(p):
    p.box(-0.55, 0.55, -0.24, 0.0, 1.5, 1.53, "oak")
    for x in (-0.42, 0.42):
        p.hull([(x + q, y, z) for q in (-0.018, 0.018) for (y, z) in ((0.0, 1.28), (-0.03, 1.28), (0.0, 1.5), (-0.2, 1.5))], "timber")
    p.pot(-0.4, -0.12, 1.53, "swatch:clay", 0.08)
    p.jug(-0.15, -0.12, 1.53, "swatch:cream", 0.2)
    p.bottle(0.05, -0.12, 1.53)
    p.bottle(0.14, -0.1, 1.53, "swatch:glass_brown", 0.2)
    p.bowl(0.36, -0.12, 1.53, "swatch:glaze_blue", 0.09)
    for i in range(3):
        p.mug(-0.25 + i * 0.22, -0.2, 1.38, "swatch:pewter")


@piece("casks", (1.7, 0.86, 0.98))
def _(p):
    for y in (-0.7, -0.16):
        p.box(-0.83, 0.83, y - 0.06, y + 0.06, 0.0, 0.2, "timber")
    for x in (-0.42, 0.42):
        q = p.m @ Matrix.Translation((x, -0.84, 0.56)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
        p.b.lathe(q, [(0.0, 0.31), (0.004, 0.33), (0.2, 0.385), (0.41, 0.4), (0.62, 0.385), (0.82, 0.33)], "oak", 12)
        for z in (0.05, 0.2, 0.6, 0.76):
            r = 0.335 + 0.055 * math.sin(math.pi * z / 0.82) + 0.012
            p.b.lathe(q, [(z, r), (z + 0.045, r)], "iron", 12)
        p.beam((x, -0.95, 0.36), (x, -0.83, 0.36), 0.035, 0.035, "swatch:brass")
        p.box(x - 0.05, x + 0.05, -0.93, -0.905, 0.375, 0.42, "swatch:brass")


@piece("washstand", (0.62, 0.44, 0.84))
def _(p):
    p.box(-0.31, 0.31, -0.44, 0.0, 0.76, 0.79, "oak")
    p.box(-0.29, 0.29, -0.42, -0.02, 0.66, 0.76, "timber")
    for x in (-0.27, 0.27):
        for y in (-0.4, -0.04):
            p.leg(x, y, 0.0, 0.66, 0.024, "timber")
    p.box(-0.27, 0.27, -0.4, -0.04, 0.2, 0.225, "oak")
    p.bowl(-0.06, -0.24, 0.79, "swatch:cream", 0.15)
    p.jug(0.2, -0.16, 0.79, "swatch:cream", 0.26)
    p.block(0.0, -0.22, 0.226, 0.3, 0.24, 0.1, "linen", 5)
    p.box(-0.2, 0.2, -0.03, -0.008, 1.2, 1.72, "timber")
    p.box(-0.165, 0.165, -0.042, -0.03, 1.235, 1.685, "swatch:silver")


@piece("rack_weapons", (1.6, 0.34, 1.75), "wall", [(-0.8, 0.8, -0.34, 0.0, 0.0, 0.5), (-0.8, 0.8, -0.2, 0.0, 0.5, 1.75)])
def _(p):
    p.box(-0.8, 0.8, -0.32, -0.02, 0.0, 0.1, "timber")
    for x in (-0.76, 0.76):
        p.box(x - 0.04, x + 0.04, -0.1, -0.02, 0.1, 1.5, "timber")
    for z in (0.62, 1.3):
        p.box(-0.72, 0.72, -0.12, -0.03, z, z + 0.08, "timber")
    for i in range(5):
        x = -0.6 + i * 0.13
        p.beam((x, -0.24, 0.1), (x, -0.14, 2.1), 0.03, 0.03, "oak")
        p.hull([(x + q, -0.137 + r, z) for (q, r, z) in ((-0.032, 0, 2.12), (0.032, 0, 2.12), (0, 0.012, 2.12), (0, -0.012, 2.12), (0, 0, 2.36), (-0.012, 0, 2.06), (0.012, 0, 2.06))], "swatch:steel")
    for i in range(3):
        x = 0.14 + i * 0.12
        p.hull([(x + q, -0.15 + r, z) for q in (-0.022, 0.022) for r in (-0.005, 0.005) for z in (0.3, 1.0)] + [(x, -0.15, 0.2)], "swatch:steel")
        p.box(x - 0.07, x + 0.07, -0.165, -0.135, 1.0, 1.03, "swatch:brass")
        p.box(x - 0.014, x + 0.014, -0.162, -0.138, 1.03, 1.17, "swatch:leather")
    q = p.m @ Matrix.Translation((0.58, -0.17, 0.86)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    p.b.lathe(q, [(0.0, 0.25), (0.02, 0.24), (0.05, 0.09), (0.09, 0.05), (0.1, 0.0)], "paint_green", 12)


# --- Fire ---------------------------------------------------------------------------------------

def _hearth(height, wide=1.9):
    """A chimney breast to the ceiling: a firebox in it with a fire on the
    dogs, a stone kerb, a mantel with things on it, a pot on its crane."""
    def draw(p):
        w, d = wide, 0.66
        for s in (-1, 1):
            a, c = sorted((s * w / 2, s * 0.55))
            p.box(a, c, -d, 0.0, 0.0, 1.32, "ashlar")
        p.box(-w / 2 + 0.012, w / 2 - 0.012, -d + 0.012, 0.0, 1.32, height - 0.002, "limewash")
        p.box(-0.55, 0.55, -0.12, -0.01, 0.0, 1.32, "firebrick")
        p.hull([(sx * 0.55, y, z) for sx in (-1, 1) for (y, z) in ((-d + 0.03, 1.08), (-d + 0.03, 1.32), (-0.12, 1.32), (-0.12, 1.26))], "firebrick")
        # The lintel, a baulk of oak, and the mantel over it.
        p.box(-0.78, 0.78, -d - 0.03, -d + 0.1, 1.04, 1.26, "timber")
        p.box(-w / 2 - 0.06, w / 2 + 0.06, -d - 0.14, -d + 0.05, 1.33, 1.39, "oak")
        for x in (-0.7, 0.7):
            p.hull([(x + q, y, z) for q in (-0.045, 0.045) for (y, z) in ((-d - 0.0, 1.1), (-d - 0.12, 1.33), (-d - 0.0, 1.33))], "timber")
        p.box(-w / 2 - 0.05, w / 2 + 0.05, -d - 0.34, -d + 0.02, -0.02, 0.055, "flagstone")
        # The fire.
        for x in (-0.24, 0.24):
            p.box(x - 0.015, x + 0.015, -0.52, -0.16, 0.12, 0.15, "iron")
            p.box(x - 0.015, x + 0.015, -0.53, -0.5, 0.0, 0.3, "iron")
        for i, (x, y, z, t) in enumerate(((0.0, -0.36, 0.2, 4), (0.02, -0.24, 0.21, -7), (-0.02, -0.3, 0.29, 14))):
            q = p.m @ k.at(x, y, z, t) @ Matrix.Rotation(math.pi / 2, 4, "Y")
            p.b.lathe(q, [(-0.33, 0.05), (0.33, 0.045)], "swatch:charred" if i < 2 else "swatch:log", 7)
        p.block(0, -0.3, 0.0, 0.7, 0.36, 0.05, "swatch:ash")
        for (x, r, h) in ((-0.1, 0.11, 0.34), (0.09, 0.13, 0.46), (0.0, 0.09, 0.28)):
            p.turned(x, -0.3 + 0.03 * (x > 0), [(0.16, r * 0.7), (0.24, r), (0.16 + h * 0.6, r * 0.55), (0.16 + h, 0.0)], "glow_fire", 6)
        # A pot on a crane.
        p.beam((-0.5, -0.2, 0.95), (0.1, -0.4, 0.95), 0.025, 0.025, "iron")
        p.beam((0.08, -0.39, 0.95), (0.08, -0.39, 0.74), 0.012, 0.012, "iron")
        p.turned(0.08, -0.39, [(0.52, 0.06), (0.56, 0.12), (0.66, 0.13), (0.74, 0.10), (0.75, 0.115)], "iron", 9)
        # On the mantel.
        z = 1.39
        p.candle(-0.72, -d - 0.05, z, 0.14)
        p.candle(0.72, -d - 0.05, z, 0.11)
        p.jug(-0.3, -d - 0.045, z, "swatch:glaze_blue", 0.2)
        p.plate(0.25, -d - 0.05, z, "swatch:pewter", 0.07)
        p.block(0.45, -d - 0.045, z, 0.16, 0.08, 0.12, "swatch:leather_green")
    return draw


def hearth(height):
    """The name of the hearth that reaches a ceiling this high."""
    name = "hearth_%d" % round(height * 100)
    if name not in PIECES:
        piece(name, (1.9, 1.0, height), "wall", [(-0.95, 0.95, -0.66, 0.0, 0.0, 1.34), (-0.94, 0.94, -0.65, 0.0, 1.34, height)],
              light=((0.0, -0.55, 0.75), "fire"))(_hearth(height))
    return name


for _h in (2.58, 2.74):
    hearth(_h)


@piece("stove", (0.62, 0.62, 1.0), "free", light=((0.0, -0.4, 0.5), "fire"))
def _(p):
    p.turned(0, 0, [(0.12, 0.24), (0.16, 0.28), (0.72, 0.26), (0.78, 0.29), (0.82, 0.29), (0.86, 0.2)], "iron", 10)
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.5
        p.beam((0.2 * math.cos(a), 0.2 * math.sin(a), 0.14), (0.27 * math.cos(a), 0.27 * math.sin(a), 0.0), 0.05, 0.05, "iron")
    p.box(-0.1, 0.1, -0.29, -0.24, 0.3, 0.5, "glow_fire")
    for x in (-0.06, 0.0, 0.06):
        p.box(x - 0.012, x + 0.012, -0.305, -0.28, 0.28, 0.52, "iron")
    p.turned(0, 0.1, [(0.84, 0.075), (2.6, 0.075)], "iron", 8)
    p.turned(0.05, -0.1, [(0.86, 0.08), (0.88, 0.1), (0.98, 0.09), (1.0, 0.03)], "swatch:copper", 8)


@piece("oven", (2.0, 1.3, 1.5), "wall", light=((0.0, -1.35, 0.9), "fire"))
def _(p):
    p.box(-1.0, 1.0, -1.3, 0.0, 0.0, 0.72, "ashlar")
    for i in range(4):
        a0, a1 = math.pi * i / 4, math.pi * (i + 1) / 4
        p.hull([(-0.96 * math.cos(a) * s, y, 0.72 + 0.72 * math.sin(a) * s) for a in (a0, a1) for s in (0.0, 1.0) for y in (-1.22, -0.02)], "limewash")
    p.hull([(x, -1.29 + q, z) for q in (0.0, 0.1) for (x, z) in ((-0.36, 0.72), (0.36, 0.72), (0.36, 0.96), (0.2, 1.14), (-0.2, 1.14), (-0.36, 0.96))], "ashlar")
    p.box(-0.24, 0.24, -1.3, -1.25, 0.735, 1.0, "swatch:soot")
    p.box(-0.18, 0.18, -1.315, -1.27, 0.745, 0.82, "glow_fire")
    p.box(-1.03, 1.03, -1.36, -1.2, 0.66, 0.735, "flagstone")
    p.loaf(-0.62, -1.27, 0.735, 0.1)
    p.beam((0.75, -1.4, 0.0), (0.88, -1.26, 1.75), 0.035, 0.035, "oak")
    p.box(0.74, 1.0, -1.275, -1.255, 1.7, 2.02, "oak")


@piece("firewood", (0.9, 0.42, 0.6))
def _(p):
    for r in range(4):
        for i in range(6 - r % 2):
            x = -0.36 + 0.145 * i + (0.07 if r % 2 else 0.0)
            q = p.m @ Matrix.Translation((x, -0.4 + p.rng.uniform(-0.01, 0.02), 0.075 + r * 0.128)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
            p.b.lathe(q, [(0.0, 0.0), (0.001, 0.06)], "swatch:log_end", 7)
            p.b.lathe(q, [(0.001, 0.06), (0.012, 0.066), (0.37, 0.07)], "swatch:log", 7)


# --- Cloth and pictures -------------------------------------------------------------------------

for _name, _w, _d in (("rug_large", 1.7, 2.5), ("rug_small", 1.0, 1.5)):
    def _rug(p, w=_w, d=_d):
        p.box(-w / 2, w / 2, -d / 2, d / 2, 0.0, 0.012, "swatch:cloth_brown")
        p.flat(-w / 2 + 0.004, w / 2 - 0.004, -d / 2 + 0.004, d / 2 - 0.004, 0.0215, "rug")
    piece(_name, (_w, _d, 0.022), "flat", [])(_rug)

for _name in ("ship", "deer", "moon"):
    def _hanging(p, pic="prints:tapestry_" + _name):
        p.beam((-0.62, -0.05, 2.28), (0.62, -0.05, 2.28), 0.055, 0.055, "timber")
        p.slab([(-0.55, -0.062, 1.0), (0.55, -0.062, 1.0), (0.55, -0.062, 2.27), (-0.55, -0.062, 2.27)], pic, 0.022, "swatch:cloth_brown")
        for i in range(9):
            p.box(-0.53 + i * 0.13, -0.49 + i * 0.13, -0.058, -0.044, 0.93, 1.0, "swatch:cloth_ochre")
    piece("tapestry_" + _name, (1.24, 0.08, 2.3), "hang", [])(_hanging)

for _name in ("chart", "map", "sampler", "clock", "dart", "notice", "banner_compact", "banner_watch"):
    def _frame(p, name=_name):
        w, h, z = (0.5, 0.5, 1.4) if name in ("clock", "dart", "sampler") else (0.8, 0.62, 1.35) if name in ("chart", "map") else (0.34, 0.42, 1.4) \
            if name == "notice" else (0.8, 1.2, 1.1)
        wood = "timber" if "banner" not in name else "swatch:cloth_brown"
        p.box(-w / 2 - 0.035, w / 2 + 0.035, -0.03, -0.004, z - 0.035, z + h + 0.035, wood)
        p.front(-w / 2, w / 2, -0.0395, z, z + h, "prints:" + name)
    piece("picture_" + _name, (0.9, 0.05, 2.0), "hang", [])(_frame)

for _name, _cloth in (("red", "wool_red"), ("blue", "wool_blue"), ("linen", "linen")):
    def _curtains(p, cloth=_cloth):
        p.beam((-0.85, -0.07, 0.12), (0.85, -0.07, 0.12), 0.03, 0.03, "iron")
        for s in (-1, 1):
            for i in range(4):
                x = s * (0.56 + i * 0.075)
                y = -0.075 + (0.02 if i % 2 else -0.018)
                p.hull([(x - 0.045, y, 0.1), (x + 0.045, y, 0.1), (x - 0.045, y - 0.03, 0.1), (x + 0.045, y - 0.03, 0.1), (x - 0.045 + s * 0.02, y, -1.46),
                        (x + 0.045 + s * 0.02, y, -1.46), (x - 0.045 + s * 0.02, y - 0.03, -1.46), (x + 0.045 + s * 0.02, y - 0.03, -1.46)], cloth)
    piece("curtains_" + _name, (1.75, 0.12, 0.2), "hang", [])(_curtains)


# --- Lights ------------------------------------------------------------------------------------------

@piece("lantern", (0.3, 0.3, 0.56), "ceiling", [], light=((0.0, 0.0, -0.5), "lamp"))
def _(p):
    # Short, so that it hangs over a head and not in it.
    p.beam((0, 0, -0.1), (0, 0, 0.0), 0.012, 0.012, "iron")
    p.turned(0, 0, [(-0.21, 0.1), (-0.17, 0.02), (-0.1, 0.018)], "iron", 6)
    p.turned(0, 0, [(-0.56, 0.09), (-0.53, 0.11), (-0.52, 0.09)], "iron", 6)
    for i in range(6):
        a = i * math.pi / 3 + 0.2
        p.beam((0.088 * math.cos(a), 0.088 * math.sin(a), -0.54), (0.088 * math.cos(a), 0.088 * math.sin(a), -0.19), 0.01, 0.01, "iron")
    p.turned(0, 0, [(-0.525, 0.03), (-0.39, 0.028)], "swatch:wax", 6)
    p.turned(0, 0, [(-0.39, 0.012), (-0.355, 0.022), (-0.28, 0.0)], "glow_fire", 5)


@piece("wheel_light", (1.2, 1.2, 1.0), "ceiling", [], light=((0.0, 0.0, -0.85), "hall"))
def _(p):
    n = 12
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p.beam((0.55 * math.cos(a0), 0.55 * math.sin(a0), -0.95), (0.55 * math.cos(a1), 0.55 * math.sin(a1), -0.95), 0.05, 0.07, "timber")
        if i % 2 == 0:
            p.candle(0.55 * math.cos(a0), 0.55 * math.sin(a0), -0.915, 0.09, dish=False)
    for i in range(3):
        a = i * math.pi / 3
        p.beam((-0.53 * math.cos(a), -0.53 * math.sin(a), -0.95), (0.53 * math.cos(a), 0.53 * math.sin(a), -0.95), 0.03, 0.04, "timber")
    for i in range(4):
        a = i * math.pi / 2 + 0.26
        p.beam((0.52 * math.cos(a), 0.52 * math.sin(a), -0.93), (0, 0, -0.25), 0.01, 0.01, "iron")
    p.beam((0, 0, -0.26), (0, 0, 0.0), 0.02, 0.02, "iron")


@piece("sconce", (0.2, 0.22, 0.4), "hang", [], light=((0.0, -0.22, 1.95), "lamp"))
def _(p):
    p.box(-0.05, 0.05, -0.015, 0.0, 1.6, 1.86, "iron")
    p.beam((0, -0.01, 1.68), (0, -0.15, 1.72), 0.02, 0.02, "iron")
    p.candle(0, -0.15, 1.71, 0.12)


@piece("candle_stand", (0.36, 0.36, 1.5), "free", [(-0.1, 0.1, -0.1, 0.1, 0.0, 1.5)], light=((0.0, 0.0, 1.75), "lamp"))
def _(p):
    p.turned(0, 0, [(0.05, 0.03), (0.4, 0.02), (0.75, 0.034), (0.8, 0.02), (1.42, 0.018), (1.46, 0.09), (1.48, 0.09)], "iron", 7)
    for i in range(3):
        a = i * 2 * math.pi / 3
        p.beam((0, 0, 0.12), (0.17 * math.cos(a), 0.17 * math.sin(a), 0.0), 0.02, 0.02, "iron")
    p.candle(0, 0, 1.48, 0.2, dish=False)


# --- Work -----------------------------------------------------------------------------------------------

@piece("loom", (1.55, 1.25, 1.75), "wall")
def _(p):
    for x in (-0.72, 0.72):
        for y in (-1.18, -0.08):
            p.box(x - 0.045, x + 0.045, y - 0.045, y + 0.045, 0.0, 1.72 if y > -0.5 else 1.05, "timber")
        p.box(x - 0.035, x + 0.035, -1.14, -0.12, 0.8, 0.9, "timber")
        p.beam((x, -1.18, 1.02), (x, -0.08, 1.66), 0.05, 0.07, "timber")
    p.box(-0.68, 0.68, -0.12, -0.05, 1.6, 1.7, "timber")
    p.box(-0.68, 0.68, -0.5, -0.44, 1.32, 1.4, "timber")
    for (y, z) in ((-1.14, 0.86), (-0.14, 0.9)):
        q = p.m @ Matrix.Translation((-0.68, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
        p.b.lathe(q, [(0.0, 0.05), (1.36, 0.05)], "oak", 8)
    p.hull([(x, y, z) for x in (-0.55, 0.55) for (y, z) in ((-1.14, 0.905), (-0.72, 0.915), (-1.14, 0.917), (-0.72, 0.927))], "wool_blue")
    p.hull([(x, y, z) for x in (-0.53, 0.53) for (y, z) in ((-0.72, 0.917), (-0.14, 0.945), (-0.72, 0.923), (-0.14, 0.951))], "linen")
    for y in (-0.62, -0.5):
        p.box(-0.58, 0.58, y - 0.012, y + 0.012, 0.74, 1.12, "swatch:cloth_grey")
        p.beam((-0.4, y, 1.12), (-0.4, -0.47, 1.34), 0.008, 0.008, "swatch:rope")
        p.beam((0.4, y, 1.12), (0.4, -0.47, 1.34), 0.008, 0.008, "swatch:rope")
    p.box(-0.62, 0.62, -0.78, -0.73, 0.84, 1.08, "oak")
    for x in (-0.15, 0.15):
        p.box(x - 0.05, x + 0.05, -1.05, -0.4, 0.05, 0.08, "oak")


@piece("spinning_wheel", (0.55, 0.95, 1.0), "free", [(-0.25, 0.25, -0.45, 0.45, 0.0, 0.45)])
def _(p):
    p.hull([(sx * 0.1, y, z) for sx in (-1, 1) for (y, z) in ((-0.42, 0.42), (0.42, 0.5), (-0.42, 0.47), (0.42, 0.55))], "oak")
    for (x, y, z) in ((-0.2, -0.4, 0.44), (0.2, -0.4, 0.44), (0.0, 0.38, 0.5)):
        p.beam((x * 0.4, y, z), (x, y, 0.0), 0.04, 0.04, "timber")
    n = 12
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p.beam((0, 0.18 + 0.33 * math.cos(a0), 0.82 + 0.33 * math.sin(a0)), (0, 0.18 + 0.33 * math.cos(a1), 0.82 + 0.33 * math.sin(a1)), 0.03, 0.04, "timber")
        if i % 2 == 0:
            p.beam((0, 0.18, 0.82), (0, 0.18 + 0.32 * math.cos(a0), 0.82 + 0.32 * math.sin(a0)), 0.014, 0.014, "oak")
    for x in (-0.06, 0.06):
        p.beam((x, 0.18, 0.5), (x, 0.18, 0.86), 0.03, 0.03, "timber")
    p.beam((0.0, -0.32, 0.46), (0.0, -0.36, 1.05), 0.025, 0.025, "timber")
    p.turned(0.0, -0.36, [(0.9, 0.02), (0.98, 0.07), (1.12, 0.05), (1.2, 0.0)], "swatch:cloth_white", 7)


@piece("table_fish", (1.9, 0.85, 0.9), "free")
def _(p):
    _trestle_table(p, 1.9, 0.85, 0.89, "timber_new", "timber")
    for i in range(9):
        x, y, t = -0.8 + (i % 5) * 0.2, -0.22 + (i // 5) * 0.26, p.rng.uniform(-0.3, 0.3) + 1.57
        c, s = math.cos(t), math.sin(t)
        p.hull([(x + c * a - s * q, y + s * a + c * q, 0.897 + z) for (a, q, z) in ((-0.15, 0, 0.02), (0.0, -0.035, 0.02), (0.0, 0.035, 0.02), (0.0, 0, 0.05), (0.0, 0, 0.0), (0.12, 0, 0.02),
                                                                                   (0.18, -0.04, 0.02), (0.18, 0.04, 0.02))], "swatch:fish")
    p.block(0.55, 0.0, 0.897, 0.4, 0.5, 0.03, "timber", 5)
    p.hull([(0.5 + q, 0.1 + r, 0.93 + z) for q in (0.0, 0.26) for r in (0.0, 0.035) for z in (0.0, 0.006)], "swatch:steel")
    p.block(0.44, 0.115, 0.928, 0.13, 0.03, 0.02, "swatch:leather")


@piece("sawbench", (3.2, 1.1, 0.95), "free")
def _(p):
    p.box(-1.6, 1.6, -0.55, 0.55, 0.78, 0.86, "timber")
    for x in (-1.45, 0.0, 1.45):
        for y in (-0.45, 0.45):
            p.box(x - 0.07, x + 0.07, y - 0.07, y + 0.07, 0.0, 0.78, "timber")
    q = p.m @ Matrix.Translation((-1.5, 0.0, 1.06)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    p.b.lathe(q, [(0.0, 0.2), (1.5, 0.21)], "swatch:log", 10)
    p.b.lathe(q, [(1.5, 0.205), (1.505, 0.0)], "swatch:log_end", 10)
    for i in range(3):
        p.box(0.25, 1.55, -0.3 + i * 0.012, 0.0 + i * 0.012, 0.861 + i * 0.045, 0.9 + i * 0.045, "timber_new")
    p.box(0.02, 0.05, -0.32, 0.32, 0.6, 1.5, "swatch:steel")
    for y in (-0.36, 0.36):
        p.box(-0.02, 0.09, y - 0.04, y + 0.04, 0.5, 1.75, "timber")
    p.box(-0.035, 0.105, -0.42, 0.42, 1.68, 1.78, "timber")


@piece("bin", (0.62, 0.52, 0.72))
def _(p):
    p.hull([(sx * x, y, z) for sx in (-1, 1) for (x, y, z) in ((0.27, -0.46, 0.0), (0.27, -0.03, 0.0), (0.3, -0.5, 0.62), (0.3, -0.01, 0.62))], "timber_new")
    p.hull([(sx * 0.31, y, z) for sx in (-1, 1) for (y, z) in ((-0.52, 0.62), (0.0, 0.7), (-0.52, 0.65), (0.0, 0.73))], "oak")


@piece("herbs", (1.2, 0.2, 0.5), "ceiling", [])
def _(p):
    p.beam((-0.6, 0, -0.06), (0.6, 0, -0.06), 0.03, 0.03, "timber")
    for i in range(7):
        x = -0.5 + i * 0.165
        mat = p.rng.choice(["swatch:herb", "swatch:herb_dry", "swatch:lavender", "swatch:onion", "swatch:leather_red"])
        z = -0.1
        if mat == "swatch:onion":
            for j in range(3):
                p.turned(x + 0.02 * (j % 2), 0.02, [(z - 0.12 - 0.075 * j, 0.0), (z - 0.09 - 0.075 * j, 0.04), (z - 0.05 - 0.075 * j, 0.03), (z - 0.03 - 0.075 * j, 0.0)], mat, 6)
        else:
            p.turned(x, 0.0, [(z - 0.34, 0.03), (z - 0.26, 0.075), (z - 0.08, 0.02), (z, 0.012)], mat, 7)


@piece("anvil_tools", (1.2, 0.12, 1.0), "hang", [])
def _(p):
    p.box(-0.6, 0.6, -0.04, 0.0, 1.62, 1.72, "timber")
    for i in range(6):
        x = -0.5 + i * 0.2
        p.beam((x, -0.055, 1.66), (x, -0.055, 1.2 + 0.05 * (i % 3)), 0.022, 0.022, "iron" if i % 2 else "oak")
        p.box(x - 0.05, x + 0.05, -0.085, -0.03, 1.12 + 0.05 * (i % 3), 1.2 + 0.05 * (i % 3), "iron")


# --- The chapel --------------------------------------------------------------------------------------------

@piece("pew", (2.3, 0.52, 0.95), "free", [(-1.15, 1.15, -0.26, 0.2, 0.0, 0.45), (-1.15, 1.15, 0.16, 0.26, 0.0, 0.95)])
def _(p):
    p.box(-1.12, 1.12, -0.22, 0.17, 0.41, 0.45, "oak")
    p.hull([(x, y, z) for x in (-1.12, 1.12) for (y, z) in ((0.165, 0.3), (0.2, 0.3), (0.255, 0.92), (0.22, 0.92))], "oak")
    p.box(-1.14, 1.14, 0.19, 0.28, 0.915, 0.95, "timber")
    for s in (-1, 1):
        a, c = sorted((s * 1.155, s * 1.105))
        p.hull([(x, y, z) for x in (a, c) for (y, z) in ((-0.26, 0.0), (0.26, 0.0), (0.285, 0.9), (0.2, 1.02), (0.05, 0.7), (-0.26, 0.6))], "timber")


@piece("altar", (2.2, 0.85, 1.0), "free", light=((0.0, -0.1, 1.5), "lamp"))
def _(p):
    p.box(-0.98, 0.98, -0.33, 0.33, 0.12, 0.9, "limewash")
    p.box(-1.06, 1.06, -0.41, 0.41, -0.01, 0.12, "dressed")
    p.box(-1.1, 1.1, -0.425, 0.425, 0.9, 1.0, "dressed")
    for sx in (-1, -0.34, 0.34, 1):
        for sy in (-1, 1):
            p.box(sx * 0.93 - 0.075, sx * 0.93 + 0.075, sy * 0.32 - 0.05, sy * 0.32 + 0.05, 0.12, 0.9, "dressed")
    p.box(-0.32, 0.32, -0.44, 0.44, 1.0, 1.008, "swatch:cloth_blue")
    p.box(-0.32, 0.32, -0.446, -0.428, 0.42, 1.0, "swatch:cloth_blue")
    # Vethis's moon: a silver ring, not quite closed.
    n = 20
    for i in range(n - 3):
        a0, a1 = math.radians(120 + 360 * i / n), math.radians(120 + 360 * (i + 1) / n)
        t = 0.028 + 0.03 * math.sin(math.pi * i / (n - 4))
        p.beam((0.26 * math.cos(a0), 0.08, 1.4 + 0.26 * math.sin(a0)), (0.26 * math.cos(a1), 0.08, 1.4 + 0.26 * math.sin(a1)), t, 0.03, "swatch:silver")
    p.turned(0, 0.08, [(1.0, 0.1), (1.03, 0.09), (1.06, 0.025), (1.16, 0.022)], "swatch:silver", 8)
    for x, h in ((-0.85, 0.3), (-0.7, 0.2), (-0.58, 0.13), (0.58, 0.13), (0.7, 0.2), (0.85, 0.3)):
        p.candle(x, 0.05, 1.0, h, dish=abs(x) > 0.8)


@piece("lectern", (0.6, 0.55, 1.25), "free", [(-0.22, 0.22, -0.22, 0.22, 0.0, 1.25)])
def _(p):
    p.turned(0, 0, [(0.0, 0.22), (0.06, 0.22), (0.1, 0.06), (0.5, 0.045), (0.6, 0.075), (0.7, 0.045), (1.02, 0.05)], "timber", 8)
    p.hull([(x, y, z) for x in (-0.28, 0.28) for (y, z) in ((-0.24, 1.0), (0.22, 1.22), (-0.24, 1.035), (0.22, 1.255))], "oak")
    p.picture([(-0.24, -0.2, 1.063), (0.24, -0.2, 1.063), (0.24, 0.18, 1.245), (-0.24, 0.18, 1.245)], "prints:letter")


@piece("font", (0.9, 0.9, 1.0), "free")
def _(p):
    p.turned(0, 0, [(0.0, 0.42), (0.08, 0.42), (0.12, 0.22), (0.62, 0.18), (0.72, 0.3), (0.86, 0.43), (1.0, 0.45), (1.0, 0.37), (0.93, 0.35)], "dressed", 8)
    p.turned(0, 0, [(0.93, 0.36), (0.931, 0.0)], "swatch:water", 8)


# --- The great rooms --------------------------------------------------------------------------------------------

@piece("table_high", (3.6, 1.0, 0.8), "free")
def _(p):
    _trestle_table(p, 3.6, 1.0, 0.79, "oak", "timber")
    p.box(-0.4, 0.4, -0.505, 0.505, 0.797, 0.806, "swatch:cloth_green")
    for i in range(6):
        x = -1.5 + i * 0.6
        p.plate(x, -0.28 if i % 2 else 0.28, 0.797, "swatch:pewter", 0.13)
        p.mug(x + 0.22, -0.25 if i % 2 else 0.25, 0.797)
    p.candle(-0.9, 0.0, 0.797, 0.2)
    p.candle(0.95, 0.0, 0.797, 0.2)
    p.loaf(-1.2, 0.02, 0.797, 0.3)
    p.bowl(0.6, 0.05, 0.797, "swatch:copper", 0.16)


@piece("great_chair", (0.8, 0.72, 1.7), "wall", [(-0.4, 0.4, -0.72, 0.0, 0.0, 0.48), (-0.4, 0.4, -0.14, 0.0, 0.48, 1.7)])
def _(p):
    p.box(-0.36, 0.36, -0.68, -0.05, 0.12, 0.44, "timber")
    p.cushion(0, -0.4, 0.44, 0.62, 0.54, "swatch:cloth_green", 0.08)
    p.box(-0.37, 0.37, -0.12, -0.02, 0.3, 1.5, "timber")
    p.box(-0.28, 0.28, -0.135, -0.115, 0.56, 1.42, "swatch:cloth_green")
    p.hull([(x, y, z) for y in (-0.13, -0.02) for (x, z) in ((-0.39, 1.5), (0.39, 1.5), (0.0, 1.78))], "timber")
    for s in (-1, 1):
        a, c = sorted((s * 0.41, s * 0.34))
        p.box(a, c, -0.71, -0.02, 0.62, 0.69, "oak")
        for y in (-0.67, -0.07):
            p.box(a + 0.005, c - 0.005, y - 0.035, y + 0.035, 0.0, 0.62, "timber")


def names():
    return sorted(PIECES)


def build(b, name, m=None):
    """Draws a piece into a Builder (its model's, or a sample's)."""
    p = Pen(b, m if m is not None else Matrix.Identity(4), name)
    PIECES[name].draw(p)


def solids(b, name, m):
    """The boxes that stop a body where a piece stands."""
    with b.ghost():
        for (x0, x1, y0, y1, z0, z1) in PIECES[name].boxes:
            b.box(m, x0, x1, y0, y1, z0, z1, "oak")
