# The rest of Coldrun's building kit, on top of town_kit.py: the pieces the
# harbour town needs that the samples did not (the forge, the inn, the chapel,
# the Watch house, the fish hall, the keep, the harbour light, the mole, the
# retaining walls and their stairs, the market's cross and well, stalls, lamp
# posts, a ship on the stocks, the sawmill).
#
# Same rules as town_kit: Blender coordinates (x east, y north, z up), a
# building built in its own frame with its front to -y, every piece a convex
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
            b.box(m, x - 0.12, x + 0.12, -0.35, 0.05, z_high - 1.1, z_high - 0.9, "iron")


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


def light_tower(b, m, r=2.4, height=8.5):
    """The harbour light on the mole's head: a round stone tower, a gallery,
    an iron lantern with the fire in it."""
    b.cylinder(m, r + 0.5, r, -0.5, 1.6, 12, "ashlar_old")
    b.cylinder(m, r, r - 0.25, 1.6, height, 12, "ashlar")
    with b.deco():
        b.cylinder(m, r + 0.35, r + 0.35, height, height + 0.3, 12, "dressed")
        for i in range(10):
            a = 2 * math.pi * i / 10
            b.cylinder(m @ Matrix.Translation((math.cos(a) * (r + 0.15), math.sin(a) * (r + 0.15), 0)), 0.05,
                       0.05, height + 0.3, height + 1.25, 4, "iron")
        b.cylinder(m, r + 0.2, r + 0.2, height + 1.2, height + 1.3, 12, "iron")
        dm = m @ Matrix.Translation((0, -r + 0.02, 0)) @ Matrix.Rotation(0, 4, "Z")
        b.quad([dm @ Vector((-0.5, -0.05, 1.6)), dm @ Vector((0.5, -0.05, 1.6)), dm @ Vector((0.5, -0.05, 3.6)),
                dm @ Vector((-0.5, -0.05, 3.6))], "door", uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
        # The lantern: iron posts and a cone roof over the fire.
        for i in range(6):
            a = 2 * math.pi * i / 6
            b.cylinder(m @ Matrix.Translation((math.cos(a) * 1.1, math.sin(a) * 1.1, 0)), 0.07, 0.07, height + 0.3,
                       height + 2.6, 4, "iron")
        b.cylinder(m, 1.5, 0.0, height + 2.6, height + 4.0, 6, "iron")
        b.cylinder(m, 0.06, 0.06, height + 3.8, height + 5.0, 4, "iron")
    fire(b, m, (0, 0, height + 0.35), 0.8, 1.7)
    light(m, (0, 0, height + 1.5), FIRE_COLOR, 6.0, 40.0, flicker=True, night=False)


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

def smithy(b, m, w=16.0, d=11.0):
    """Hadrik's forge and the chandlery: a stone ground floor open to the
    quay through two wide arches (the forge is walked into), the hearth and
    its hood against the back wall with a tall chimney through the roof, an
    anvil, and a timber floor above under a slate roof. The chandlery is the
    lean-to on the east side: rope, chain, barrels."""
    thick = 0.55
    with b.flags(camera=True):
        k.storey(b, m, 0, 0, w, d, 0.0, 4.2, thick, "ashlar_old",
                 [[Opening(w * 0.28, 4.4, 0.0, 3.5, "arch", arch=True),
                   Opening(w * 0.72, 4.4, 0.0, 3.5, "arch", arch=True)],
                  [Opening(d * 0.5, 0.9, 1.3, 2.6)], [Opening(w * 0.75, 1.0, 1.4, 2.6)], []],
                 "timber", frame_mat="dressed")
        b.box(m, thick, w - thick, thick, d - thick, 3.9, 4.2, "deck")  # the ceiling
    # The hearth and its hood, against the back wall, west end.
    hx, hy = w * 0.27, d - thick - 1.3
    b.cbox(m, hx, hy, 0.0, 2.6, 2.4, 0.9, "ashlar")
    with b.deco():
        b.hull([m @ Vector((x, y, z)) for (x, y, z) in
                ((hx - 1.4, hy - 1.3, 2.2), (hx + 1.4, hy - 1.3, 2.2), (hx - 1.4, hy + 1.2, 2.2),
                 (hx + 1.4, hy + 1.2, 2.2), (hx - 0.6, hy + 0.3, 3.9), (hx + 0.6, hy + 0.3, 3.9),
                 (hx - 0.6, hy + 1.2, 3.9), (hx + 0.6, hy + 1.2, 3.9))], "ashlar_old")
    fire(b, m, (hx, hy - 0.2, 0.9), 0.55, 0.7)
    light(m, (hx, hy - 0.6, 1.6), FIRE_COLOR, 2.5, 9.0, flicker=True, night=False)
    # The anvil on its stump, a quench trough, a bench.
    b.cylinder(m @ Matrix.Translation((w * 0.45, d * 0.45, 0)), 0.36, 0.34, 0.0, 0.6, 7, "timber")
    with b.deco():
        b.cbox(m, w * 0.45, d * 0.45, 0.6, 0.85, 0.3, 0.28, "iron")
    b.box(m, w * 0.55, w * 0.55 + 1.6, d - thick - 0.8, d - thick - 0.05, 0.0, 0.75, "timber")
    # The upper floor, jettied a little to the quay.
    z0, z1 = 4.25, 7.0
    k.jetty_beam(b, m @ frame((-0.15, 0, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0, 0.4)
    wins = [Opening(w * f, 1.1, 0.7, 2.2, shutters="paint_red") for f in (0.18, 0.42, 0.66, 0.86)]
    side = [Opening(d * 0.5, 0.9, 0.8, 2.1)]
    k.storey(b, m, 0, -0.4, w, d, z0, z1, 0.35, "plaster", [wins, side, [], side], "timber")
    for kk, (fm, length) in enumerate(k.side_frames(0, -0.4, w, d)):
        ops = wins if kk == 0 else (side if kk in (1, 3) else [])
        k.half_timber(b, m @ fm, length - 0.35, z0, z1, ops, "timber")
    ridge = k.gable_roof(b, m, 0, w, -0.4, d, z1, 44, "slate", "timber", overhang=0.5, gable_over=0.4)
    k.gable_end(b, m, 0, w, -0.4, d, z1, 44, "plaster", 0.35, overhang=0.5)
    # The forge chimney, broad, up through the roof.
    b.cbox(m, hx, hy + 0.5, 3.9, 1.3, 1.1, ridge + 2.0 - 3.9, "ashlar_old", jitter=0.02)
    with b.deco():
        b.cbox(m, hx, hy + 0.5, ridge + 2.0, 1.5, 1.3, 0.25, "dressed")
    smoke(m, (hx, hy + 0.5, ridge + 2.4), 1.8)
    # The chandlery lean-to on the east.
    b.box(m, w + 0.05, w + 4.2, 1.0, d - 0.5, 0.0, 2.6, "boards_tarred")
    with b.deco():
        b.hull([m @ Vector((x, y, z)) for (x, z) in ((w - 0.1, 4.0), (w + 4.6, 2.5)) for y in (0.6, d - 0.1)]
               + [m @ Vector((x, y, z + 0.15)) for (x, z) in ((w - 0.1, 4.0), (w + 4.6, 2.5))
                  for y in (0.6, d - 0.1)], "timber", roof="shingle")
        for i in range(3):
            # Coils of rope, three or four deep.
            lying = [m @ at(w + 1.0 + i * 1.1, 0.4, 0.075 * j, 40 * j + 25 * i) @ Matrix.Scale(1.3 - 0.06 * j, 4)
                     for j in range(3 + i % 2)]
            b.models += [("coil_round", c) for c in lying[1:]]
            with b.drawn_as("coil_round", lying[0]):
                b.cylinder(m @ Matrix.Translation((w + 1.0 + i * 1.1, 0.4, 0)), 0.45, 0.45, 0.0, 0.35, 9,
                           "timber_new")
    k.barrel(b, m @ at(w + 4.3, 0.2, 0))  # clear of the last coil (w + 3.65)
    sign(b, m @ frame((w * 0.5, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, 1.0, 0.7, "paint_red")
    wall_lantern(b, m @ frame((w * 0.5 + 1.6, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, "wall_lantern_ship")
    return ridge


def fish_hall(b, m, w=18.0, d=10.0):
    """The fish hall: an open timber hall on stone pier bases, a long tiled
    roof with a louvre, gutting tables and barrels under it."""
    xs = [w * i / 4 for i in range(5)]
    ys = [0.0, d]
    for x in xs:
        for y in ys:
            b.cbox(m, x, y, 0.0, 0.8, 0.8, 0.8, "ashlar")
            b.cbox(m, x, y, 0.8, 0.38, 0.38, 3.4, "timber")
    with b.deco():
        for y in ys:
            b.beam(m, (-0.2, y, 4.2), (w + 0.2, y, 4.2), 0.32, 0.36)
        for x in xs:
            b.beam(m, (x, -0.2, 4.2), (x, d + 0.2, 4.2), 0.3, 0.34)
            b.beam(m, (x, 0.4, 3.0), (x, 2.0, 4.1), 0.2, 0.2)
            b.beam(m, (x, d - 0.4, 3.0), (x, d - 2.0, 4.1), 0.2, 0.2)
    ridge = k.gable_roof(b, m, -0.4, w + 0.4, -0.4, d + 0.4, 4.4, 38, "tile_red", "timber", overhang=0.9,
                         gable_over=0.7)
    # The louvre on the ridge.
    lm = m @ Matrix.Translation((w / 2, d / 2, 0))
    with b.deco():
        b.cbox(lm, 0, 0, ridge - 0.5, 2.4, 1.6, 1.4, "boards_grey")
        k.gable_roof(b, lm, -1.6, 1.6, -1.1, 1.1, ridge + 0.85, 40, "tile_red", "timber", overhang=0.3,
                     gable_over=0.2, thick=0.14, ridge_cap=False)
    for i in range(3):
        b.box(m, w * (0.15 + 0.3 * i), w * (0.15 + 0.3 * i) + 3.0, d * 0.35, d * 0.35 + 1.0, 0.0, 0.9,
              "timber_new")
    rng = b.rng
    for i in range(6):
        k.barrel(b, m @ at(1.2 + i * 2.6, d - 1.0, 0), 0.95, "barrel_fish")
    return ridge


def inn(b, m, w=15.0, d=12.0, name_mat="paint_green", wing=True):
    """The inn on the market: three storeys, stone below and jettied timber
    above, its long front to the market (-y), the door open into the common
    room (walked into: a hearth, the bar, tables), a wing behind with the
    kitchen chimney, a hanging sign."""
    thick = 0.5
    door = Opening(w * 0.5, 1.6, 0.0, 2.6, "door", closed=False)
    front = [Opening(w * 0.16, 1.4, 0.9, 2.4, shutters=name_mat), Opening(w * 0.32, 1.4, 0.9, 2.4), door,
             Opening(w * 0.68, 1.4, 0.9, 2.4), Opening(w * 0.84, 1.4, 0.9, 2.4, shutters=name_mat)]
    with b.flags(camera=True):
        k.storey(b, m, 0, 0, w, d, 0.0, 3.6, thick, "ashlar",
                 [front, [Opening(d * 0.4, 1.0, 1.0, 2.4)],
                  [Opening(w * 0.3, 1.1, 0.0, 2.3, "door"), Opening(w * 0.7, 1.0, 1.0, 2.4)],
                  [Opening(d * 0.6, 1.0, 1.0, 2.4)]],
                 "timber", plinth=None, frame_mat="dressed")
        b.box(m, thick, w - thick, thick, d - thick, 3.3, 3.6, "deck")
    # The common room: the hearth on the west wall, the bar, three tables.
    b.box(m, thick, thick + 0.9, d * 0.35, d * 0.65, 0.0, 1.0, "ashlar")
    with b.deco():
        b.hull([m @ Vector((x, y, z)) for (x, z) in ((thick, 1.0), (thick + 1.2, 1.0), (thick, 3.3),
                                                    (thick + 0.6, 3.3)) for y in (d * 0.33, d * 0.67)], "ashlar_old")
    fire(b, m, (thick + 0.5, d * 0.5, 1.0), 0.4, 0.6)
    light(m, (thick + 1.0, d * 0.5, 1.6), FIRE_COLOR, 2.0, 9.0, flicker=True, night=False)
    b.box(m, w - thick - 4.5, w - thick - 0.6, d - thick - 2.0, d - thick - 1.4, 0.0, 1.05, "timber")
    with b.deco():
        b.box(m, w - thick - 4.6, w - thick - 0.5, d - thick - 2.05, d - thick - 1.35, 1.05, 1.12, "timber_new")
    for i, (tx, ty) in enumerate(((w * 0.3, d * 0.42), (w * 0.52, d * 0.62), (w * 0.3, d * 0.75))):
        b.cbox(m, tx, ty, 0.0, 1.6, 0.9, 0.78, "timber_new")
        with b.deco():
            for s in (-0.85, 0.85):
                b.cbox(m, tx, ty + s, 0.0, 1.5, 0.32, 0.45, "timber")
    for i in range(3):
        k.barrel(b, m @ at(w - thick - 0.9 - i * 0.9, d - thick - 0.6, 0), piece="barrel_ale")
    # Two jettied floors above.
    off = 0.0
    z = 3.65
    for f in range(2):
        z0, z1 = z, z + 2.8
        prev, off = off, off + 0.5
        k.jetty_beam(b, m @ frame((-0.15, -prev, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0, 0.5)
        wins = [Opening(w * (0.12 + 0.19 * i), 1.1, 0.8, 2.2, shutters=name_mat if i % 2 == 0 else None)
                for i in range(5)]
        side = [Opening(d * 0.35, 0.9, 0.8, 2.1), Opening(d * 0.7, 0.9, 0.8, 2.1)]
        k.storey(b, m, 0, -off, w, d, z0, z1, 0.35, "plaster" if f == 0 else "plaster_ochre",
                 [wins, side, wins[1::2], side], "timber")
        for kk, (fm, length) in enumerate(k.side_frames(0, -off, w, d)):
            ops = wins if kk == 0 else (side if kk in (1, 3) else wins[1::2])
            k.half_timber(b, m @ fm, length - 0.35, z0, z1, ops, "timber", studs=1.15)
        z = z1
    ridge = k.gable_roof(b, m, 0, w, -off, d, z, 50, "slate_green", "timber", overhang=0.5, gable_over=0.45)
    k.gable_end(b, m, 0, w, -off, d, z, 50, "plaster_ochre", 0.35, overhang=0.5)
    for x in (w * 0.25, w * 0.75):
        k.dormer(b, m, x, -off, z, 1.6, 1.8, 2.4, "slate_green")
    k.chimney(b, m, thick + 0.45, d * 0.5, z - 1.0, ridge + 1.2, w=1.1)
    smoke(m, (thick + 0.45, d * 0.5, ridge + 1.8))
    # The wing behind: the kitchen.
    if not wing:
        sign(b, m @ frame((w * 0.5 - 1.6, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, 1.3, 0.9, "paint_compact")
        wall_lantern(b, m @ frame((w * 0.5 + 1.4, 0, 0), (1, 0, 0), (0, -1, 0)), 2.6)
        return ridge
    wm = m @ Matrix.Translation((w * 0.15, d, 0))
    k.storey(b, wm, 0, 0, w * 0.5, 6.0, 0.0, 3.4, 0.45, "plaster",
             [[], [Opening(3.0, 0.9, 1.0, 2.2)], [Opening(w * 0.25, 1.0, 0.0, 2.2, "door")], []], "timber")
    k.gable_roof(b, wm @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0)), 0, 6.0, -w * 0.5, 0, 3.4, 42, "tile_red",
                 "timber", overhang=0.35, gable_over=0.0)
    k.gable_end(b, wm @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0)), 0.45, 6.0, -w * 0.5, 0, 3.4, 42, "plaster",
                0.45, overhang=0.35)
    k.chimney(b, wm, w * 0.42, 4.6, 2.5, 6.6, w=0.8)
    # The sign: a ship and a lantern (the Compact's colour).
    sign(b, m @ frame((w * 0.5 - 1.6, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, 1.3, 0.9, "paint_compact")
    wall_lantern(b, m @ frame((w * 0.5 + 1.4, 0, 0), (1, 0, 0), (0, -1, 0)), 2.6)
    return ridge


def chapel(b, m, w=9.0, d=17.0):
    """Sister Maelis' chapel: lime-washed stone (plaster over rubble), a
    steep slate roof, buttresses down the sides, a bell-cote on the front
    gable with its bell, a round window over the arched door (shut: the
    service is in the yard), a lantern by the door."""
    thick = 0.7
    k.storey(b, m, 0, 0, w, d, 0.0, 6.0, thick, "plaster",
             [[Opening(w * 0.5, 1.8, 0.0, 3.2, "door", arch=True)],
              [Opening(d * f, 1.0, 2.0, 4.8, arch=True) for f in (0.25, 0.5, 0.75)],
              [Opening(w * 0.5, 1.6, 2.4, 5.0, arch=True)],
              [Opening(d * f, 1.0, 2.0, 4.8, arch=True) for f in (0.25, 0.5, 0.75)]],
             "timber", plinth=0.7, frame_mat="dressed")
    for y in (d * 0.12, d * 0.375, d * 0.625, d * 0.88):
        for x, sx in ((0.0, -1), (w, 1)):
            b.hull([m @ Vector((x + sx * dx, y + dy, z)) for (dx, z) in ((-0.1, 0.0), (1.0, 0.0), (-0.1, 4.6),
                                                                          (0.3, 4.6)) for dy in (-0.4, 0.4)],
                   "ashlar_old")
    ridge = k.gable_roof(b, m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0)), 0, d, -w, 0, 6.0, 55, "slate",
                         "timber", overhang=0.4, gable_over=0.3)
    k.gable_end(b, m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0)), 0, d, -w, 0, 6.0, 55, "plaster", thick,
                overhang=0.4)
    # The round window in the front gable.
    gm = m @ Matrix.Translation((w / 2, -0.03, 8.0)) @ Matrix.Rotation(math.radians(90), 4, "X")
    with b.deco():
        b.cylinder(gm, 1.05, 1.05, -0.06, 0.08, 14, "dressed")
        b.cylinder(gm, 0.82, 0.82, 0.04, 0.1, 14, "glass")
    # The bell-cote over the front gable.
    bm = m @ Matrix.Translation((w / 2, 0.5, 0))
    b.cbox(bm, 0, -0.02, ridge - 1.4, 2.4, 1.0, 1.6, "ashlar")  # 2 cm proud of the gable's face
    b.cbox(bm, -0.95, 0, ridge + 0.2, 0.5, 1.0, 2.0, "ashlar")
    b.cbox(bm, 0.95, 0, ridge + 0.2, 0.5, 1.0, 2.0, "ashlar")
    with b.deco():
        b.hull([bm @ Vector((x, y, z)) for x in (-1.5, 1.5) for (y, z) in ((-0.75, ridge + 2.2),
                                                                             (0.75, ridge + 2.2), (0, ridge + 3.3))],
               "dressed", roof="slate")
        b.cylinder(bm, 0.42, 0.18, ridge + 0.7, ridge + 1.6, 8, "iron")
        b.cylinder(bm, 0.05, 0.05, ridge + 3.2, ridge + 4.6, 4, "iron")
        b.box(bm, -0.4, 0.4, -0.04, 0.04, ridge + 4.0, ridge + 4.12, "iron")
    wall_lantern(b, m @ frame((w * 0.5 + 1.8, 0, 0), (1, 0, 0), (0, -1, 0)), 2.4)
    return ridge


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


def watch_house(b, m, w=10.0, d=8.0):
    """The Watch house by the Charter Gate: two storeys of old stone, a
    stair up the outside to the upper door, the Greyveil banner, a rack of
    spears, a lantern."""
    thick = 0.6
    k.storey(b, m, 0, 0, w, d, 0.0, 3.6, thick, "ashlar_old",
             [[Opening(w * 0.3, 1.2, 0.0, 2.5, "door"), Opening(w * 0.72, 0.9, 1.2, 2.5, shutters="paint_green")],
              [Opening(d * 0.5, 0.6, 1.4, 2.6)], [Opening(w * 0.5, 0.6, 1.4, 2.6)], [Opening(d * 0.5, 0.6, 1.4,
                                                                                            2.6)]],
             "timber", frame_mat="dressed")
    k.storey(b, m, 0, 0, w, d, 3.6, 6.6, thick, "ashlar_old",
             [[Opening(w * 0.3, 0.9, 0.9, 2.3, shutters="paint_green"), Opening(w * 0.72, 0.9, 0.9, 2.3,
                                                                                shutters="paint_green")],
              [Opening(d * 0.5, 1.0, 0.0, 2.4, "door")], [], []], "timber", frame_mat="dressed")
    ridge = k.gable_roof(b, m, 0, w, 0, d, 6.6, 42, "slate", "timber", overhang=0.45, gable_over=0.35)
    k.gable_end(b, m, 0, w, 0, d, 6.6, 42, "ashlar_old", thick, overhang=0.45)
    k.chimney(b, m, w * 0.8, d * 0.6, 5.0, ridge + 1.0)
    # The outside stair up the east end to a landing at the upper door.
    for i in range(8):
        top = (i + 1) * 3.6 / 8
        y1 = d * 0.5 + 0.6 + (8 - i) * 0.5
        b.box(m, w + 0.05, w + 1.35, y1 - 0.5, y1, -0.4, top, "ashlar")
    b.box(m, w + 0.05, w + 1.35, d * 0.5 - 0.7, d * 0.5 + 0.6, -0.4, 3.6, "ashlar")
    banner_pole(b, m @ Matrix.Translation((-0.6, -0.8, 0)), 7.0, "banner_watch")
    with b.deco():
        for i in range(5):
            b.cylinder(m @ Matrix.Translation((w * 0.55 + i * 0.3, -0.35, 0)), 0.03, 0.03, 0.0, 2.6, 4, "timber")
        b.box(m, w * 0.5, w * 0.55 + 1.5, -0.42, -0.3, 1.6, 1.7, "timber")
    wall_lantern(b, m @ frame((w * 0.5, 0, 0), (1, 0, 0), (0, -1, 0)), 2.7)
    return ridge


def keep(b, m, s=14.0, h=19.0):
    """The Coalition keep on the Anvil: a square tower of old stone, round
    turrets at its corners, a battered foot, a parapet, and the beacon's
    iron basket on its roof (lit always: the Watch keeps it)."""
    half = s / 2
    b.hull([m @ Vector((x * (half + 1.2), y * (half + 1.2), -3.0)) for x in (-1, 1) for y in (-1, 1)]
           + [m @ Vector((x * half, y * half, 3.0)) for x in (-1, 1) for y in (-1, 1)], "ashlar_old")
    b.cbox(m, 0, 0, 3.0, s, s, h - 3.0, "ashlar_old", jitter=0.04)
    with b.deco():
        b.cbox(m, 0, 0, h - 0.4, s + 0.3, s + 0.3, 0.45, "dressed")
    for i in range(6):
        x = -half + 1.2 + i * (s - 2.4) / 5
        for y in (-half + 0.3, half - 0.3):
            b.cbox(m, x, y, h, 1.2, 0.6, 1.15, "ashlar_old", jitter=0.03)
            b.cbox(m, y, x, h, 0.6, 1.2, 1.15, "ashlar_old", jitter=0.03)
    for cx in (-half, half):
        for cy in (-half, half):
            k.round_tower(b, m @ Matrix.Translation((cx, cy, 0)), 2.4, h + 2.0, roof_h=5.0, sides=10, batter=0.4)
    # Windows: narrow, high, a few lit.
    with b.deco():
        for face, (fx, fy, ax, ay) in enumerate(((0, -1, 1, 0), (1, 0, 0, 1), (0, 1, -1, 0), (-1, 0, 0, -1))):
            for (u, z) in ((-2.5, 7.0), (2.5, 7.0), (0.0, 12.0), (-2.5, 15.5), (2.5, 15.5)):
                c = Vector((fx * (half + 0.03), fy * (half + 0.03), z))
                t = Vector((ax, ay, 0))
                b.quad([m @ (c + t * (u - 0.35)), m @ (c + t * (u + 0.35)), m @ (c + t * (u + 0.35) +
                        Vector((0, 0, 1.7))), m @ (c + t * (u - 0.35) + Vector((0, 0, 1.7)))], "glass")
        # The door up a short stair on the south face (shut).
        dm = m @ frame((-1.0, -half - 0.03, 0), (1, 0, 0), (0, -1, 0))
        b.quad([dm @ Vector((0, 0, 3.0)), dm @ Vector((2.0, 0, 3.0)), dm @ Vector((2.0, 0, 6.0)),
                dm @ Vector((0, 0, 6.0))], "door", uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    # Each step its own block, side by side (nested, their faces would share
    # planes).
    for i in range(7):
        top = (i + 1) * 3.0 / 7
        b.box(m, -1.6, 1.6, -half - 4.0 + i * 0.55, -half - 0.05 if i == 6 else -half - 4.0 + (i + 1) * 0.55,
              -0.6, top, "ashlar")
    # The beacon basket on the roof.
    with b.deco():
        b.cylinder(m, 1.5, 1.9, h + 0.2, h + 1.4, 8, "iron")
        for i in range(4):
            a = 2 * math.pi * i / 4 + 0.4
            b.cylinder(m @ Matrix.Translation((math.cos(a) * 1.2, math.sin(a) * 1.2, 0)), 0.1, 0.1, h,
                       h + 0.4, 4, "iron")
    fire(b, m, (0, 0, h + 1.3), 1.5, 3.8)
    light(m, (0, 0, h + 3.0), FIRE_COLOR, 9.0, 60.0, flicker=True, night=False)
    smoke(m, (0, 0, h + 5.0), 2.6)
    banner_pole(b, m @ Matrix.Translation((half - 1.5, -half + 1.5, h)), 5.0)


def ship_on_stocks(b, m, length=22.0, beam=6.0):
    """A hull on the stocks: its keel on blocks, its ribs standing open to
    the sky, the lower strakes planked, props under its sides, a staging
    of planks along it. Its bow points along +y."""
    with b.flags(solid=True):
        for i in range(6):
            y = -length / 2 + 1.5 + i * (length - 3) / 5
            b.cbox(m, 0, y, 0.0, 1.4, 0.9, 1.0, "timber_new")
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
                b.beam(m, (sx * (beam / 2 + 2.4), y, 0.0), (sx * beam / 2 * 0.8, y, 3.4), 0.2, 0.2)
        b.box(m, -beam / 2 - 2.4, -beam / 2 - 1.6, -length / 2, length / 2, 2.6, 2.75, "deck")


def sawmill(b, m, w=12.0, d=8.0, wheel_r=3.2):
    """The sawmill on the river: a timber mill on a stone footing, its
    undershot wheel turning in the race on its south side (-y), stacked
    boards and logs about it."""
    b.box(m, -0.3, w + 0.3, -0.3, d + 0.3, -1.5, 1.2, "ashlar_old")
    k.storey(b, m, 0, 0, w, d, 1.2, 4.6, 0.2, "boards_grey",
             [[Opening(w * 0.7, 1.0, 1.0, 2.0)], [Opening(d * 0.5, 2.6, 0.0, 2.8, "door")],
              [Opening(w * 0.4, 1.0, 1.0, 2.0)], [Opening(d * 0.5, 1.0, 1.0, 2.0)]], "timber")
    ridge = k.gable_roof(b, m, 0, w, 0, d, 4.6, 40, "shingle", "timber", overhang=0.5, gable_over=0.4)
    k.gable_end(b, m, 0, w, 0, d, 4.6, 40, "boards_grey", 0.2, overhang=0.5)
    # The wheel, on its axle out from the south wall.
    wm = m @ Matrix.Translation((w * 0.45, -1.6, 1.6)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    with b.deco():
        seg = 16
        for side in (-0.7, 0.7):
            for i in range(seg):
                a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
                p0 = (math.cos(a0) * wheel_r, math.sin(a0) * wheel_r, side)
                p1 = (math.cos(a1) * wheel_r, math.sin(a1) * wheel_r, side)
                b.beam(wm, p0, p1, 0.16, 0.2)
                if i % 4 == 0:
                    b.beam(wm, (0, 0, side), p0, 0.12, 0.14)
        for i in range(seg):
            a = 2 * math.pi * (i + 0.5) / seg
            p = (math.cos(a) * (wheel_r - 0.2), math.sin(a) * (wheel_r - 0.2))
            b.hull([wm @ Vector((p[0] + math.cos(a) * dr, p[1] + math.sin(a) * dr, z)) for dr in (-0.4, 0.4)
                    for z in (-0.72, 0.72)] + [wm @ Vector((p[0] + math.cos(a) * dr - math.sin(a) * 0.06,
                                                            p[1] + math.sin(a) * dr + math.cos(a) * 0.06, z))
                                               for dr in (-0.4, 0.4) for z in (-0.72, 0.72)], "timber")
        b.cylinder(wm, 0.25, 0.25, -1.0, 1.6, 8, "iron")
    # Logs and boards.
    rng = b.rng
    for i in range(7):
        y = d + 2.0 + (i % 3) * 0.7
        z = (i // 3) * 0.6
        b.cylinder(m @ Matrix.Translation((0, y, 0.35 + z)) @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.34,
                   0.3, -1.0, 7.5 + rng.random(), 8, "timber", cx=0.0)
    for i in range(4):
        b.box(m, w + 1.0, w + 4.5, 1.0 + i * 0.05, 3.2, i * 0.25, i * 0.25 + 0.22, "timber_new")
    return ridge
