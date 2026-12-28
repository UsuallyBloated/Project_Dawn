# What stands out of doors in Coldrun, on top of town_kit.py: the quay and the
# mole, the retaining walls and their stairs, paving, the market's cross and
# well, stalls, lamp posts, lanterns, signs, cargo, a ship on the stocks; and
# the lights, smoke and fires every building uses. The buildings themselves:
# house_kit.py (townhouses, cottages), hall_kit.py (the public ones),
# wall_kit.py (the town wall, its towers and gates, the keep, the light).
#
# Same rules as town_kit: Blender coordinates (x east, y north, z up), a
# piece built in its own frame with its front to -y, every piece a convex
# solid, trim built with `b.deco()` so only what stands in a body's way goes
# to the game's obstacle data, and no two visible faces in one plane.
#
# Lights: a piece that carries a lamp or a fire appends it to LIGHTS (world
# position, colour, energy, reach, flicker), and the build script writes them
# to the manifest the game reads.

import math

from mathutils import Matrix, Vector

import town_kit as k
from town_kit import Opening, frame, at

LIGHTS = []
SMOKE = []
LAMP_COLOR = (1.0, 0.72, 0.4)
FIRE_COLOR = (1.0, 0.55, 0.22)


def light(m, local, color, energy, reach, flicker=False, night=True):
    p = m @ Vector(local)
    LIGHTS.append({"pos": [p.x, p.y, p.z], "color": list(color), "energy": energy, "reach": reach,
                   "flicker": flicker, "night": night})


def smoke(m, local, size=1.4):
    p = m @ Vector(local)
    SMOKE.append({"pos": [p.x, p.y, p.z], "size": size})


def fire(b, m, local, r, h):
    """A fire's flames: two cones of the glowing fire material."""
    with b.deco():
        p = m @ Matrix.Translation(local)
        b.cylinder(p, r, 0.0, 0.0, h, 7, "glow_fire")
        b.cylinder(p @ Matrix.Rotation(0.5, 4, "Z"), r * 0.7, 0.0, 0.012, h * 1.3, 5, "glow_fire")


# --- Ground works -----------------------------------------------------------------

def retaining(b, m, length, z_low, z_high, depth, mat="rubble"):
    """A terrace's retaining wall and the fill behind it, along x (a side
    frame: its face at y = 0 looking -y, the fill behind it to y = depth),
    from the lower terrace at z_low up to z_high, with a coping course along
    its top edge that stands a few centimetres proud of the terrace."""
    if length < 0.05:
        return
    b.box(m, 0.0, length, 0.0, depth, z_low - 0.8, z_high, mat)
    with b.deco():
        b.box(m, -0.02, length + 0.02, -0.14, 0.42, z_high - 0.28, z_high + 0.05, "dressed")
        # A drain spout now and then, and the stain under it.
        n = int(length / 9.0)
        for i in range(n):
            x = (i + 0.5) * length / n
            b.box(m, x - 0.12, x + 0.12, -0.35, 0.05, z_high - 1.116, z_high - 0.916, "iron")


def parapet(b, m, length, z, h=0.95, gaps=()):
    """A low wall along x at the top of a terrace's edge (side frame, its
    outer face at y = 0 and its body behind), broken at the stairs."""
    x = 0.0
    for g0, g1 in sorted(gaps) + [(length, length)]:
        if g0 - x > 0.4:
            b.box(m, x, g0, 0.02, 0.5, z - 0.2, z + h, "ashlar_old", jitter=0.01)
            with b.deco():
                b.box(m, x - 0.04, g0 + 0.04, -0.04, 0.56, z + h, z + h + 0.12, "dressed")
        x = g1


def stair(b, m, width, z_low, z_high, run, mat="dressed"):
    """A flight of steps up local +y from z_low at y = 0 to z_high at y = run,
    `width` wide along x: no step rises more than 0.45 m (a body steps up
    0.5) and each is its own solid down into the ground under it."""
    rise = z_high - z_low
    steps = max(1, math.ceil(rise / 0.44))
    tread = run / steps
    for i in range(steps):
        top = z_low + rise * (i + 1) / steps
        b.box(m, 0.02, width - 0.02, i * tread, (i + 1) * tread, z_low - 0.8, top, mat)
    return steps


def paving(b, m, x0, x1, y0, y1, z, mat="cobble", lift=0.06):
    """A paved surface laid `lift` over level ground (one face, trim)."""
    with b.deco():
        b.quad([m @ Vector((x0, y0, z + lift)), m @ Vector((x1, y0, z + lift)), m @ Vector((x1, y1, z + lift)),
                m @ Vector((x0, y1, z + lift))], mat)


def quay(b, m, length, depth, z_top, bed, steps_at=()):
    """The quay: a stone wall into the basin along x (side frame, its face at
    y = 0 over the water, the quay behind it to y = depth), its coping, and
    flights of steps down the face to just over the water at each x in
    `steps_at` (a swimmer gets out by the beach: the steps are for boats)."""
    b.box(m, 0.0, length, 0.0, depth, bed - 0.5, z_top, "ashlar_old")
    with b.deco():
        b.box(m, -0.03, length + 0.03, -0.18, 0.55, z_top - 0.3, z_top + 0.06, "dressed")
        for i in range(int(length / 3.0)):
            x = 1.5 + i * 3.0
            b.box(m, x - 0.15, x + 0.15, -0.12, 0.05, bed + 0.5, z_top - 0.35, "timber")  # fenders
    for sx in steps_at:
        # Steps cut along the face, going down eastward: each its own block,
        # side by side (nested, their faces would share one plane).
        n = 6
        for i in range(n):
            top = z_top - (i + 1) * (z_top - 0.35) / n
            b.box(m, sx + i * 0.6, sx + 4.0 if i == n - 1 else sx + (i + 1) * 0.6, -1.4, 0.0, bed - 0.4, top,
                  "ashlar")


def mole(b, pts, width, z_top, bed, mat="rubble"):
    """A breakwater of big stones along a line of map points (world x, y),
    its top a level walk, each stretch mitred to the next so no two tops
    overlap; rough blocks heaped along its seaward (left) side as trim."""
    pts = [Vector((p[0], p[1], 0.0)) for p in pts]
    n = len(pts)

    def side(i):
        # The mitred offset at point i: the bisector of the two stretches.
        if i == 0:
            d = (pts[1] - pts[0]).normalized()
            return Vector((-d.y, d.x, 0.0)) * (width / 2)
        if i == n - 1:
            d = (pts[-1] - pts[-2]).normalized()
            return Vector((-d.y, d.x, 0.0)) * (width / 2)
        d0 = (pts[i] - pts[i - 1]).normalized()
        d1 = (pts[i + 1] - pts[i]).normalized()
        n0 = Vector((-d0.y, d0.x, 0.0))
        n1 = Vector((-d1.y, d1.x, 0.0))
        bis = (n0 + n1).normalized()
        return bis * (width / 2 / max(0.3, bis.dot(n0)))

    offs = [side(i) for i in range(n)]
    for i in range(n - 1):
        corners = []
        for j in (i, i + 1):
            for s in (-1, 1):
                q = pts[j] + offs[j] * s
                corners += [Vector((q.x, q.y, z_top)), Vector((q.x, q.y, bed - 0.6))]
        b.hull(corners, mat)
    with b.deco():
        rng = b.rng
        for i in range(n - 1):
            a, c = pts[i], pts[i + 1]
            seg = (c - a)
            steps = int(seg.length / 2.6)
            for t in range(steps):
                f = (t + rng.random() * 0.5) / max(1, steps)
                q = a + seg * f + offs[i] * (1.05 + rng.random() * 0.25)
                s = 1.0 + rng.random() * 0.9
                b.hull([Vector((q.x + rng.uniform(-s, s), q.y + rng.uniform(-s, s), z)) for z in
                        (bed, z_top - 0.4 + rng.random() * 0.5) for _ in range(4)], "ashlar_old", jitter=0.1)


# --- Market furniture -----------------------------------------------------------------

def market_cross(b, m):
    """A stepped base and a shaft with a cross-head: the market's middle."""
    for i, (s, z0, z1) in enumerate(((4.2, -0.3, 0.3), (3.2, 0.3, 0.7), (2.2, 0.7, 1.1))):
        b.cbox(m, 0, 0, z0, s, s, z1 - z0, "dressed")
    b.cbox(m, 0, 0, 1.1, 0.7, 0.7, 0.4, "ashlar")
    b.cylinder(m, 0.22, 0.17, 1.5, 6.2, 8, "dressed")
    with b.deco():
        b.cbox(m, 0, 0, 6.0, 1.3, 0.3, 0.3, "dressed")
        b.cbox(m, 0, 0, 6.3, 0.3, 0.3, 0.9, "dressed")


def well(b, m):
    """A round well head with a little shingle roof on two posts and a winch."""
    b.cylinder(m, 1.3, 1.25, -0.2, 0.9, 12, "ashlar")
    with b.deco():
        b.cylinder(m, 1.38, 1.38, 0.9, 1.05, 12, "dressed")
        b.cylinder(m, 0.9, 0.9, 0.85, 0.92, 12, "iron")  # the dark water's lid
    for sx in (-1.15, 1.15):
        b.cbox(m, sx, 0, 0.9, 0.18, 0.18, 2.0, "timber")
    with b.deco():
        b.hull([m @ Vector((x, y, z)) for x in (-1.6, 1.6) for (y, z) in ((-1.1, 2.7), (1.1, 2.7), (0, 3.6))]
               + [m @ Vector((x, y, z - 0.12)) for x in (-1.6, 1.6) for (y, z) in ((-1.1, 2.7), (1.1, 2.7),
                                                                                     (0, 3.6))],
               "timber", roof="shingle")
        b.cylinder(m @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.13, 0.13, -1.1, 1.1, 8, "timber",
                   cx=-2.3, cy=0.0)
        b.box(m, -0.05, 0.05, -0.05, 0.05, 1.0, 2.3, "timber_new")  # the rope


def stall(b, m, w=4.0, d=2.4, cloth="paint_red"):
    """A market stall: a counter on trestles, four posts, a striped awning
    sloping to the front (-y). The seller stands behind it (+y)."""
    b.box(m, 0.1, w - 0.1, 0.0, 0.8, 0.0, 0.95, "timber_new")
    with b.deco():
        b.box(m, 0.0, w, -0.05, 0.85, 0.95, 1.02, "timber")
        for x in (0.1, w - 0.1):
            for y in (0.0, d):
                b.cbox(m, x, y, 0.0, 0.12, 0.12, 2.6 if y else 2.2, "timber")
        b.hull([m @ Vector((x, y, z)) for x in (-0.3, w + 0.3) for (y, z) in ((-0.6, 2.05), (d + 0.2, 2.7))]
               + [m @ Vector((x, y, z + 0.06)) for x in (-0.3, w + 0.3) for (y, z) in ((-0.6, 2.05),
                                                                                        (d + 0.2, 2.7))], cloth)
        # The goods on the counter, the tall ones at its ends.
        for i, (piece, s) in enumerate((("sack_grain", 0.8), ("basket_herring", 0.85), ("crate_plain", 0.45),
                                        ("basket_empty", 0.85), ("sack_open", 0.85))):
            if 0.5 + i * 0.75 < w - 0.3:
                b.models.append((piece, m @ Matrix.Translation((0.5 + i * 0.75, 0.4, 1.02)) @ Matrix.Scale(s, 4)))


def lamp_post(b, m, h=3.4, piece="lamp_post_iron"):
    """A lamp post with a lantern: lit from dusk."""
    with b.deco(), b.drawn_as(piece, k.scaled(m, h / 3.4, h / 3.4, h / 3.4)):
        b.cylinder(m, 0.16, 0.16, -0.1, 0.4, 6, "dressed")
        b.cylinder(m, 0.07, 0.05, 0.4, h - 0.05, 6, "iron")
        b.box(m, -0.05, 0.05, -0.05, 0.55, h - 0.1, h, "iron")
        lm = m @ Matrix.Translation((0, 0.5, h - 0.75))
        b.cylinder(lm, 0.18, 0.2, 0.0, 0.45, 6, "glass")
        b.cylinder(lm, 0.24, 0.0, 0.45, 0.7, 6, "iron")
    light(m, (0, 0.5, h - 0.5), LAMP_COLOR, 2.2, 14.0)


def wall_lantern(b, m, z, piece="wall_lantern_iron"):
    """A lantern on a bracket off a wall's face (a side frame: the wall's
    face at y = 0, out is +y)."""
    with b.deco(), b.drawn_as(piece, m @ Matrix.Translation((0, 0, z))):
        b.box(m, -0.04, 0.04, 0.0, 0.6, z + 0.55, z + 0.62, "iron")
        lm = m @ Matrix.Translation((0, 0.55, z))
        b.cylinder(lm, 0.15, 0.17, 0.0, 0.4, 6, "glass")
        b.cylinder(lm, 0.21, 0.0, 0.4, 0.62, 6, "iron")
    light(m, (0, 0.55, z + 0.25), LAMP_COLOR, 1.6, 11.0)


def banner_pole(b, m, h=6.5, piece="banner_compact"):
    cloth = "paint_green"
    with b.deco(), b.drawn_as(piece, k.scaled(m, h / 7.0, h / 7.0, h / 7.0)):
        b.cylinder(m, 0.09, 0.07, 0.0, h, 6, "timber")
        b.box(m, 0.05, 1.3, -0.03, 0.03, h - 2.6, h - 0.2, cloth)


def sign(b, m, z, w=1.2, h=0.8, mat="paint_red"):
    """A hanging sign on an iron bracket off a wall (a side frame: the
    wall's face at y = 0, out is +y)."""
    with b.deco():
        b.box(m, -0.04, 0.04, 0.0, 1.3, z + h + 0.1, z + h + 0.18, "iron")
        b.box(m, -0.04, 0.04, 1.2 - w / 2, 1.2 + w / 2, z, z + h, mat)


def cargo(b, m, rng, n=6, spread=2.0):
    """A heap of crates and barrels (solid: stood on). Each stands on the
    ground clear of the others (its footprint a circle round it, kept 4 cm
    from the next), or a crate sits square on a crate already placed: never
    one inside another. Up to `n` of them; a spot that will not come clear
    in a few tries is given up."""
    placed = []  # [x, y, radius, kind, scale, height of its top, stacked on]
    for i in range(n):
        crate = rng.random() < 0.5
        s = rng.uniform(0.85, 1.1) if crate else rng.uniform(0.9, 1.05)
        yaw = rng.uniform(-20, 20)
        bases = [p for p in placed if p[3] == "crate" and p[6] is None and p[4] >= s]
        if crate and bases and rng.random() < 0.3:
            base = rng.choice(bases)
            base[6] = "stacked"
            k.crate(b, m @ at(base[0], base[1], base[5], yaw), s * 0.8)
            continue
        r = (0.68 if crate else 0.41) * s
        for _try in range(12):
            x, y = rng.uniform(-spread, spread), rng.uniform(-spread * 0.6, spread * 0.6)
            if all(math.hypot(x - p[0], y - p[1]) >= r + p[2] + 0.04 for p in placed):
                break
        else:
            continue
        if crate:
            k.crate(b, m @ at(x, y, 0, yaw), s)
            placed.append([x, y, r, "crate", s, 0.86 * s, None])
        else:
            k.barrel(b, m @ at(x, y, 0), s)
            placed.append([x, y, r, "barrel", s, 0.9 * s, None])


def net_frame(b, m, w=4.0):
    """Nets drying on a frame of poles: trim."""
    with b.deco(), b.drawn_as("net_frame", k.scaled(m @ Matrix.Translation((w / 2, 0, 0)), w / 4.0, 1.0, 1.0)):
        for x in (0.0, w):
            b.cylinder(m @ Matrix.Translation((x, 0, 0)), 0.07, 0.06, 0.0, 2.3, 5, "timber")
        b.box(m, 0.0, w, -0.04, 0.04, 2.15, 2.25, "timber")
        b.hull([m @ Vector((x, y, z)) for x in (0.1, w - 0.1) for (y, z) in ((0.0, 2.15), (0.25, 0.7),
                                                                              (0.27, 0.7))], "boards_grey")


# --- Buildings -------------------------------------------------------------------------

def yard_wall(b, pts, h=1.1, gap=None):
    """A low stone wall along a line of world points (x, y, z_ground)."""
    for i in range(len(pts) - 1):
        a, c = Vector(pts[i]), Vector(pts[i + 1])
        d = c - a
        n = Vector((-d.y, d.x, 0)).normalized() * 0.28
        b.hull([a + n, a - n, c + n, c - n] + [p + Vector((0, 0, h)) for p in (a + n, a - n, c + n, c - n)]
               + [p - Vector((0, 0, 0.4)) for p in (a + n, a - n, c + n, c - n)], "rubble", jitter=0.02)


def gravestone(b, m, s=1.0):
    with b.flags(solid=True):
        b.hull([m @ Vector((x, y, z)) for x in (-0.35 * s, 0.35 * s) for y in (-0.08, 0.08) for z in (-0.2, 0.9 * s)]
               + [m @ Vector((0, y, 1.1 * s)) for y in (-0.08, 0.08)], "ashlar_old", jitter=0.03)


def ship_on_stocks(b, m, length=22.0, beam=6.0, bed=lambda x, y: 0.0):
    """A hull on the stocks: its keel on blocks, its ribs standing open to
    the sky, the lower strakes planked, props under its sides, a staging
    of planks along it. Its bow points along +y. `bed` is how high the ground
    is at a point of its frame: the blocks and the props go down to it."""
    with b.flags(solid=True):
        for i in range(6):
            y = -length / 2 + 1.5 + i * (length - 3) / 5
            foot = min(0.0, bed(0.0, y) - 0.15)
            b.cbox(m, 0, y, foot, 1.4, 0.9, 1.0 - foot, "timber_new")
    with b.deco():
        b.box(m, -0.25, 0.25, -length / 2, length / 2, 1.0, 1.5, "timber")
        b.beam(m, (0, length / 2 - 0.4, 1.3), (0, length / 2 + 2.2, 6.0), 0.4, 0.4)
        b.beam(m, (0, -length / 2 + 0.3, 1.3), (0, -length / 2 - 0.4, 5.5), 0.4, 0.4)
        n = 13
        for i in range(n):
            t = i / (n - 1)
            y = -length / 2 + 1.0 + t * (length - 2.6)
            wid = beam / 2 * (0.35 + 0.65 * math.sin(math.pi * (0.12 + 0.8 * t)))
            top = 5.2 + 0.6 * abs(t - 0.5)
            for sx in (-1, 1):
                prev = Vector((0, y, 1.4))
                for j in range(1, 6):
                    u = j / 5
                    p = Vector((sx * wid * math.sin(u * math.pi / 2), y, 1.4 + (top - 1.4) * (1 - math.cos(
                        u * math.pi / 2)) * 0.25 + (top - 1.4) * u * 0.75))
                    # Alternate segments a shade thinner (and the two sides'
                    # first ones, which meet at the keel), so no two meeting
                    # at a joint share the planes of their sides.
                    thin = (j + (sx > 0)) % 2 == 0
                    b.beam(m, prev, p, 0.14 if thin else 0.16, 0.18 if thin else 0.2)
                    prev = p
        # The lower strakes, planked on both sides.
        for sx in (-1, 1):
            for row in range(3):
                z = 1.8 + row * 0.55
                f = (z - 1.4) / 4.0
                b.beam(m, (sx * beam / 2 * (0.35 + 0.5 * f), -length / 2 + 2.0, z),
                       (sx * beam / 2 * (0.6 + 0.4 * f), length / 2 - 2.5, z), 0.06, 0.5, "boards_grey")
            for i in range(4):
                y = -length / 2 + 3 + i * (length - 6) / 3
                out, lean = beam / 2 + 2.4, (2.4 + beam * 0.1) / 3.4
                foot = min(0.0, bed(sx * out, y) - 0.15)
                b.beam(m, (sx * (out - foot * lean), y, foot), (sx * beam / 2 * 0.8, y, 3.4), 0.2, 0.2)
        b.box(m, -beam / 2 - 2.4, -beam / 2 - 1.6, -length / 2, length / 2, 2.6, 2.75, "deck")

