# Coldrun's walls: the town wall and its towers and gates, the keep on the
# rock, the harbour light.

import math

from mathutils import Matrix, Vector

import harbour_kit as h
import town_kit as k
from town_kit import Opening, frame


def round_tower(b, m, r, height, roof_h=0.0, mat="ashlar_old", sides=14, batter=0.6, merlons=True):
    """A round tower: a battered foot, a string course, a parapet of merlons,
    and a conical roof (roof_h > 0) or an open top."""
    b.cylinder(m, r + batter, r, -1.0, 2.2, sides, mat)
    b.cylinder(m, r, r, 2.2, height, sides, mat)
    with b.deco():
        b.cylinder(m, r + 0.22, r + 0.22, height, height + 0.35, sides, "dressed")
    if merlons:
        n = sides
        for i in range(n):
            if i % 2:
                continue
            a = 2 * math.pi * (i + 0.5) / n
            mm = m @ Matrix.Translation((math.cos(a) * (r + 0.05), math.sin(a) * (r + 0.05), 0)) @ \
                Matrix.Rotation(a, 4, "Z")
            b.cbox(mm, 0, 0, height + 0.35, 0.5, 2 * math.pi * r / n * 0.9, 1.05, mat, jitter=0.02)
    if roof_h > 0:
        b.cylinder(m, r - 0.3, r - 0.3, height + 0.35, height + 0.8, sides, mat)
        b.cylinder(m, r + 0.25, 0.0, height + 0.8, height + 0.8 + roof_h, sides, "slate")
        with b.deco():
            b.cylinder(m, 0.05, 0.05, height + 0.8 + roof_h - 0.2, height + 0.8 + roof_h + 1.4, 4, "iron")
    # Arrow slits.
    with b.deco():
        for i in range(4):
            a = 2 * math.pi * (i + 0.3) / 4
            sm = m @ Matrix.Translation((math.cos(a) * (r + 0.01), math.sin(a) * (r + 0.01), 0)) @ \
                Matrix.Rotation(a, 4, "Z")
            b.cbox(sm, 0, 0, height * 0.55, 0.1, 0.22, 1.4, "iron")


def curtain_wall(b, m, length, height, thick=2.2, mat="ashlar_old", hoarding=None):
    """A stretch of town wall along x (a side frame: the outer face at
    y = 0, out is +y, the wall behind it at -y): a battered foot, a walk behind a
    parapet of merlons, and optionally a timber hoarding over the field side
    from x = hoarding[0] to hoarding[1]."""
    b.hull([m @ Vector((x, y, z)) for x in (0, length) for (y, z) in
            ((0.9, -1.0), (0.0, 2.6), (-thick, 2.6), (-thick, -1.0))], mat)
    b.box(m, 0, length, -thick, 0.0, 2.6, height, mat)
    with b.deco():
        b.box(m, 0, length, 0.0, 0.12, height - 0.35, height - 0.012, "dressed")
    n = max(2, int(length / 2.4))
    for i in range(n):
        x = (i + 0.5) * length / n
        b.box(m, x - 0.7, x + 0.7, -0.55, 0.0, height, height + 1.15, mat, jitter=0.03)
    # The rear parapet, low.
    b.box(m, 0, length, -thick, -thick + 0.35, height, height + 0.488, mat)
    if hoarding:
        with b.deco():
            _hoarding(b, m, height, hoarding)


def _hoarding(b, m, height, hoarding):
    if True:
        h0, h1 = hoarding
        z = height + 0.1
        for x in [h0 + (h1 - h0) * i / 6 for i in range(7)]:
            b.beam(m, (x, -0.3, z - 1.5), (x, 1.3, z - 0.05), 0.2, 0.2)
        b.box(m, h0, h1, 0.0, 1.5, z - 0.05, z + 0.08, "deck")
        b.box(m, h0, h1, 1.25, 1.45, z + 0.08, z + 1.9, "boards_grey")
        b.hull([m @ Vector((x, y, zz)) for x in (h0 - 0.2, h1 + 0.2) for (y, zz) in
                ((1.7, z + 1.8), (1.7, z + 1.95), (-0.7, z + 2.9), (-0.7, z + 3.05))], "timber", roof="shingle")
        for x in [h0 + 0.8 + (h1 - h0 - 1.6) * i / 3 for i in range(4)]:
            b.box(m, x - 0.25, x + 0.25, 1.2, 1.5, z + 0.7, z + 1.4, "iron")


def gatehouse(b, m, opening=4.2, clear=4.6, depth=7.0, height=10.5):
    """The Charter Gate: two round-fronted towers flanking an arched way
    through, a portcullis half raised, machicolations under the parapet over
    the arch, the Greyveil banner. The way through runs along local y."""
    tw = 3.4
    for sx in (-1, 1):
        cx = sx * (opening / 2 + tw / 2)
        b.box(m, cx - tw / 2, cx + tw / 2, -depth / 2 + 1.2, depth / 2, -1.0, height, "ashlar_old")
        round_tower(b, m @ Matrix.Translation((cx, -depth / 2 + 1.2, 0)), tw / 2 + 0.2, height + 1.2,
                    sides=12, batter=0.5)
    # The arch: the wall over the way, its round head built of voussoirs.
    am = m @ frame((-opening / 2, -depth / 2 + 1.2, 0), (1, 0, 0), (0, -1, 0))
    k.wall(b, am, opening, 0.0, height, depth - 1.2, "ashlar_old",
         [Opening(opening / 2, opening, 0.0, clear + opening / 2, "arch", arch=True)], frame_mat="dressed")
    # The portcullis, half raised into the arch.
    pm = m @ Matrix.Translation((0, -depth / 2 + 0.3, 0))
    with b.deco():
        _gate_trim(b, m, pm, opening, clear, depth, height)


def _gate_trim(b, m, pm, opening, clear, depth, height):
    for i in range(7):
        x = -opening / 2 + 0.3 + i * (opening - 0.6) / 6
        b.box(pm, x - 0.06, x + 0.06, -0.06, 0.06, clear * 0.62, clear + opening / 2 - 0.2, "iron")
    for j in range(5):
        z = clear * 0.62 + 0.15 + j * 0.6
        b.box(pm, -opening / 2 + 0.2, opening / 2 - 0.2, -0.08, 0.08, z, z + 0.1, "iron")
    # Machicolations: corbels carrying the parapet out over the arch.
    fm = m @ frame((-opening / 2 - 0.3, -depth / 2 + 1.2, 0), (1, 0, 0), (0, -1, 0))
    for i in range(6):
        x = 0.25 + i * (opening + 0.1) / 5
        b.box(fm, x - 0.18, x + 0.18, 0.0, 0.75, height - 1.4, height - 0.3, "dressed")
    b.box(fm, -0.1, opening + 0.7, 0.0, 0.85, height - 0.3, height + 0.3, "dressed")
    for i in range(4):
        x = 0.35 + i * opening / 3
        with b.flags(solid=True):
            b.box(fm, x - 0.45, x + 0.45, 0.3, 0.85, height + 0.3, height + 1.3, "ashlar_old", jitter=0.02)
    # The banner from the parapet.
    bm = m @ Matrix.Translation((0, -depth / 2 + 0.2, 0))
    b.box(bm, -0.9, 0.9, -0.08, 0.06, height - 3.2, height - 0.3, "paint_green")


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
    h.fire(b, m, (0, 0, height + 0.35), 0.8, 1.7)
    h.light(m, (0, 0, height + 1.5), h.FIRE_COLOR, 6.0, 40.0, flicker=True, night=False)


def keep(b, m, s=14.0, tall=19.0):
    """The Coalition keep on the Anvil: a square tower of old stone, round
    turrets at its corners, a battered foot, a parapet, and the beacon's
    iron basket on its roof (lit always: the Watch keeps it)."""
    half = s / 2
    b.hull([m @ Vector((x * (half + 1.2), y * (half + 1.2), -3.0)) for x in (-1, 1) for y in (-1, 1)]
           + [m @ Vector((x * half, y * half, 3.0)) for x in (-1, 1) for y in (-1, 1)], "ashlar_old")
    b.cbox(m, 0, 0, 3.0, s, s, tall - 3.0, "ashlar_old", jitter=0.04)
    with b.deco():
        b.cbox(m, 0, 0, tall - 0.4, s + 0.3, s + 0.3, 0.45, "dressed")
    for i in range(6):
        x = -half + 1.2 + i * (s - 2.4) / 5
        for y in (-half + 0.3, half - 0.3):
            b.cbox(m, x, y, tall, 1.2, 0.6, 1.15, "ashlar_old", jitter=0.03)
            b.cbox(m, y, x, tall, 0.6, 1.2, 1.15, "ashlar_old", jitter=0.03)
    for cx in (-half, half):
        for cy in (-half, half):
            round_tower(b, m @ Matrix.Translation((cx, cy, 0)), 2.4, tall + 2.0, roof_h=5.0, sides=10, batter=0.4)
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
        b.cylinder(m, 1.5, 1.9, tall + 0.2, tall + 1.4, 8, "iron")
        for i in range(4):
            a = 2 * math.pi * i / 4 + 0.4
            b.cylinder(m @ Matrix.Translation((math.cos(a) * 1.2, math.sin(a) * 1.2, 0)), 0.1, 0.1, tall,
                       tall + 0.4, 4, "iron")
    h.fire(b, m, (0, 0, tall + 1.3), 1.5, 3.8)
    h.light(m, (0, 0, tall + 3.0), h.FIRE_COLOR, 9.0, 60.0, flicker=True, night=False)
    h.smoke(m, (0, 0, tall + 5.0), 2.6)
    h.banner_pole(b, m @ Matrix.Translation((half - 1.5, -half + 1.5, tall)), 5.0)
