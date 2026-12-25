# Stairs for the town's insides, built the way a joiner or a mason builds them:
# strings with their treads housed in them, nosed treads, risers, newels,
# turned balusters under a moulded rail, winders round a post, half landings,
# a cupboard underneath; stone steps growing out of a tower's wall with one
# smooth soffit under them. One generator, several designs (DESIGNS below),
# each for any height; interior_kit.py picks the one a house has room for.
#
# What a body needs of them (server world/obstacles.rs, client
# zone_obstacles.gd): it steps up 0.5 m, is 0.4 m from its middle to its side,
# and any top more than a step above its feet is a wall to it. So a tread may
# rise RISER at most (three of them stay under a step) and the fourth tread up
# must be more than 0.4 m ahead of a body standing at the front of its own:
# three goings, and at a turn the same over the ground the body walks. Every
# design keeps both (GOING, and `_turn_is_wide`), so the steepest stair here is
# steep to look at and still walked straight up.
#
# A stair stands in its own frame: its foot at y = 0 going +y, x to the right
# of the way up, z from the floor it stands on. The wall is on the left (x = 0)
# and the open side on the right; `mirrored` turns a frame over for the other
# hand. What is drawn is trim; what stops a body is one plain box a tread, and
# one for every two treads of rail (Builder.ghost). Each tread's box runs LAP
# under the next one, and the last under the floor it reaches: two floors that
# only touch leave a hair between them for a body to fall into.

import math

from mathutils import Matrix, Vector

import town_kit as k

RISER = 0.166
GOING = 0.205
STEEP = 0.175       # the going of a stair with little room
RAIL = 0.92         # the rail's height over the nosings
THICK = 0.045       # a tread
STRING = 0.05       # a string's thickness
NOSE = 0.03
LAP = 0.03

# How a stair is finished: its materials and what its balusters are.
LOOKS = {
    "oak": {"string": "timber", "tread": "oak", "riser": "oak", "post": "timber", "bal": "timber", "rail": "timber",
            "panel": "timber", "kind": "turned"},
    "limed": {"string": "timber", "tread": "oak", "riser": "limewash", "post": "timber", "bal": "limewash",
              "rail": "timber", "panel": "limewash", "kind": "turned"},
    "compact": {"string": "paint_compact", "tread": "oak", "riser": "limewash", "post": "paint_compact",
                "bal": "paint_compact", "rail": "oak", "panel": "paint_compact", "kind": "splat"},
    "red": {"string": "paint_red", "tread": "oak", "riser": "oak", "post": "timber", "bal": "oak", "rail": "timber",
            "panel": "paint_red", "kind": "turned"},
    "green": {"string": "timber", "tread": "oak", "riser": "paint_green", "post": "timber", "bal": "oak",
              "rail": "timber", "panel": "paint_green", "kind": "splat"},
    "plain": {"string": "timber_new", "tread": "floor_oak", "riser": "timber_new", "post": "timber_new",
              "bal": "timber_new", "rail": "oak", "panel": "boards_grey", "kind": "square"},
}
RAIL_SECTION = [(-0.028, -0.025), (0.028, -0.025), (0.036, 0.0), (0.03, 0.022), (0.0, 0.034), (-0.03, 0.022),
                (-0.036, 0.0)]


class Stair:
    """What a stair takes of a house, in its own frame: the rectangle it
    stands in (the hole left for it in the floor above), where a body stands
    before its first step and after its last, and which way it goes there."""

    def __init__(self, width, length, foot, foot_way, head, head_way, risers, height):
        self.width, self.length = width, length
        self.foot, self.foot_way = foot, foot_way
        self.head, self.head_way = head, head_way
        self.risers, self.height = risers, height


def mirrored(m, width):
    """The frame for the other hand: the wall on the right."""
    return m @ Matrix.Translation((width, 0, 0)) @ Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))


def risers(height):
    return max(2, math.ceil(height / RISER - 1e-6))


def side_view(m):
    """A frame to draw a stair's side in: x along the way up, z up, and `out`
    to the left (prism's y runs from minus the right edge to minus the left)."""
    return m @ k.frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))


# --- The joiner's parts ---------------------------------------------------------------

def newel(b, m, x, y, z0, z1, look, size=0.1, drop=False):
    """A post: a square foot, a turned middle, a square head where the rails
    are framed in, a moulded cap and a ball. Hung over a stairwell it has a
    turned `drop` under it. It stops a body."""
    s = look["post"]
    tall = z1 - z0
    low, high = z0 + min(0.36, tall * 0.35), z1 - min(0.34, tall * 0.32)
    with b.deco():
        b.cbox(m, x, y, z0, size, size, low - z0, s)
        b.cbox(m, x, y, high, size, size, z1 - high, s)
        r = size * 0.5
        span = high - low
        b.lathe(m, [(low, r * 0.96), (low + 0.03, r * 0.6), (low + span * 0.3, r * 0.92), (low + span * 0.62, r * 0.62),
                    (high - 0.05, r * 0.6), (high - 0.03, r * 0.95), (high, r * 0.8)], s, 8, cx=x, cy=y)
        b.cbox(m, x, y, z1, size + 0.035, size + 0.035, 0.022, s)
        b.lathe(m, [(z1 + 0.022, 0.022), (z1 + 0.045, 0.024), (z1 + 0.065, 0.045), (z1 + 0.10, 0.05),
                    (z1 + 0.135, 0.032), (z1 + 0.147, 0.0)], s, 8, cx=x, cy=y)
        if drop:
            b.cbox(m, x, y, z0 - 0.02, size + 0.02, size + 0.02, 0.02, s)
            b.lathe(m, [(z0 - 0.15, 0.0), (z0 - 0.13, 0.022), (z0 - 0.09, 0.036), (z0 - 0.05, 0.02), (z0 - 0.02, 0.034)], s, 8,
                    cx=x, cy=y)
    with b.ghost():
        b.cbox(m, x, y, z0, size, size, tall, s)


def baluster(b, m, x, y, z0, z1, look):
    """One upright of a balustrade, by the look's kind: turned on a lathe, a
    flat board sawn to a waist, or a plain square."""
    mat, kind = look["bal"], look["kind"]
    tall = z1 - z0
    if kind == "turned":
        b.lathe(m, [(z0, 0.021), (z0 + tall * 0.13, 0.021), (z0 + tall * 0.16, 0.012), (z0 + tall * 0.36, 0.027),
                    (z0 + tall * 0.6, 0.014), (z0 + tall * 0.9, 0.013), (z1, 0.02)], mat, 5, 0.3, cx=x, cy=y)
        return
    with b.deco():
        if kind == "square":
            b.cbox(m, x, y, z0, 0.032, 0.032, tall, mat)
            return
        # Sawn: two boards' halves meeting at the waist, broad ends.
        f = side_view(m)
        w0, w1 = 0.052, 0.022
        mid = z0 + tall * 0.42
        for (za, wa, zb, wb) in ((z0, w0 * 0.7, z0 + tall * 0.2, w0), (z0 + tall * 0.2, w0, mid, w1),
                                 (mid, w1, z0 + tall * 0.72, w0 * 0.8), (z0 + tall * 0.72, w0 * 0.8, z1, w1)):
            b.prism(f, [(y - wa, za), (y + wa, za), (y + wb, zb), (y - wb, zb)], -x - 0.009, -x + 0.009, mat)


def rail(b, m, path, look):
    b.sweep(m, path, RAIL_SECTION, look["rail"])


def balustrade(b, m, pts, look, z=0.0, posts=(True, True), spacing=0.13):
    """A level balustrade on a floor along the local points `pts` (x, y): a
    post at each turn (and at each end where `posts` says), a sill, balusters
    and the rail. It stops a body."""
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        if (i > 0 or posts[0]) and (i < n - 1 or posts[1]):
            newel(b, m, x, y, z, z + RAIL + 0.1, look)
    for (ax, ay), (cx, cy) in zip(pts, pts[1:]):
        length = math.hypot(cx - ax, cy - ay)
        ux, uy = (cx - ax) / length, (cy - ay) / length
        with b.deco():
            b.sweep(m, [(ax, ay, z + 0.004), (cx, cy, z + 0.004)],
                    [(-0.04, 0.0), (0.04, 0.0), (0.04, 0.03), (0.025, 0.05), (-0.025, 0.05), (-0.04, 0.03)], look["string"])
        rail(b, m, [(ax, ay, z + RAIL), (cx, cy, z + RAIL)], look)
        count = max(1, round((length - 0.1) / spacing))
        turn = Matrix.Rotation(math.atan2(uy, ux) - math.pi / 2, 4, "Z")
        for i in range(1, count):
            t = length * i / count
            baluster(b, m @ Matrix.Translation((ax + ux * t, ay + uy * t, 0)) @ turn, 0.0, 0.0, z + 0.045, z + RAIL - 0.015, look)
        with b.ghost():
            side = Vector((-uy, ux, 0)) * 0.04
            a, c = Vector((ax, ay, z)), Vector((cx, cy, z))
            b.hull([m @ (p + s + Vector((0, 0, h))) for p in (a, c) for s in (side, -side) for h in (0.0, RAIL + 0.03)],
                   look["rail"])


# --- A straight run of treads -----------------------------------------------------------

def flight(b, m, width, z0, rise, going, treads, look, under="closed", floor=None, rail_from=0.0, rail_to=None,
           last_riser=True, string_from=-0.045, slim=0.0):
    """`treads` treads up from z0, the first riser at y = 0: wall string,
    treads, risers, the open side's string with its cap, balusters and rail.
    `under`: "closed" (solid down to `floor`: a cupboard is under it), or
    "open" (a soffit under it, for a stair over another). Balusters and rail
    run from y = rail_from to rail_to; rail_to = 0 leaves them out. `slim`
    takes so much off either side of the open side's string (two flights
    whose strings lie in one line). Returns the open side's line (x) and the run."""
    s = rise / going
    run = treads * going
    inner = 0.04 + width          # the inside face of the outer string
    line = inner + STRING / 2     # the balustrade's line
    f = side_view(m)
    floor = z0 if floor is None else floor
    stands = under == "closed" and abs(floor - z0) < 1e-6

    def nosing(y):
        return z0 + rise + y * s

    with b.deco():
        across = m.to_3x3() @ Vector((1, 0, 0))
        for i in range(treads):
            y0, y1, top = i * going, (i + 1) * going, z0 + (i + 1) * rise
            # The tread, its nose rounded over, housed in both strings.
            b.prism(f, [(y0 - NOSE + 0.008, top - THICK), (y0 - NOSE, top - THICK * 0.55), (y0 - NOSE + 0.006, top - 0.008),
                        (y0 - NOSE + 0.02, top), (y1 + 0.004, top), (y1 + 0.004, top - THICK)],
                    -(inner + 0.012 + slim), -0.025, look["tread"], grain=across)
            # (The first over the edge of the floor it stands at, which a well
            # may end at: not a hair behind it, or the light under comes up.)
            b.box(m, 0.03, inner + 0.008 + slim, y0 + (0.004 if i else -0.003), y0 + 0.02, top - rise - 0.012, top - THICK + 0.004, look["riser"],
                  grain=across)
        if last_riser:
            top = z0 + (treads + 1) * rise
            b.box(m, 0.03, inner + 0.008, run - 0.012, run + 0.018, top - rise - 0.012, top - 0.03, look["riser"], grain=across)

        def board(x0, x1, over, below, mat, y_from, y_to):
            """A string: a board along the slope, cut plumb at its ends and
            level where it meets the floor it stands on."""
            pts = [(y_from, nosing(y_from) + over), (y_to, nosing(y_to) + over), (y_to, nosing(y_to) - below)]
            if stands:
                pts += [(min((below - rise) / s, y_to), z0 + 0.001), (y_from, z0 + 0.001)]
            else:
                pts.append((y_from, nosing(y_from) - below))
            b.prism(f, pts, -x1, -x0, mat)

        board(0.006, 0.048, 0.07, 0.24, look["string"], string_from, run + 0.02)
        board(inner + slim, inner + STRING - slim, 0.05, 0.27, look["string"], string_from, run)
        # The open string's cap, which the balusters stand on, and a bead
        # along its foot.
        b.sweep(m, [(line, string_from + 0.015, nosing(string_from + 0.015) + 0.048), (line, run, nosing(run) + 0.048)],
                [(-0.036, 0.0), (0.036, 0.0), (0.036, 0.016), (0.024, 0.03), (-0.024, 0.03), (-0.036, 0.016)],
                look["string"])
        meet = max(0.0, (0.235 - rise) / s) if stands else 0.0
        b.sweep(m, [(inner + STRING, meet, nosing(meet) - 0.235), (inner + STRING, run - 0.01, nosing(run - 0.01) - 0.235)],
                [(-0.004, -0.014), (0.012, -0.010), (0.016, 0.0), (0.012, 0.010), (-0.004, 0.014)], look["post"])
    a, c = rail_from, run if rail_to is None else rail_to
    if c - a > 0.12:
        rail(b, m, [(line, a, nosing(a) + RAIL), (line, c, nosing(c) + RAIL)], look)
        count = max(1, round((c - a) / 0.12))
        for i in range(count):
            y = a + (c - a) * (i + 0.5) / count
            if 0.1 < y < run - 0.13:      # clear of the newels at its ends
                baluster(b, m, line, y, nosing(y) + 0.062, nosing(y) + RAIL - 0.012, look)
    # What stops a body.
    for i in range(treads):
        top = z0 + (i + 1) * rise
        with b.ghost(standable=True):
            b.box(m, 0.0, line, i * going, (i + 1) * going + LAP, floor if under == "closed" else top - 0.2, top, look["tread"])
    for i in range(0, treads, 2):
        j = min(treads, i + 2)
        with b.ghost():
            b.box(m, line - 0.035, line + 0.035, i * going, j * going, z0 + i * rise if under == "closed" else
                  z0 + (i + 1) * rise - 0.2, z0 + j * rise + RAIL, look["rail"])
    if under == "open":
        # The soffit: one board along the slope under the treads.
        with b.deco():
            pts = []
            for y, drop in ((0.02, 0.0), (run + 0.015, 0.0)):
                for t in (0.252, 0.226):
                    pts.append((y, nosing(y) - t))
            b.prism(f, pts, -(inner + 0.01 + slim), -0.02, "limewash")
    return line, run


def spandrel(b, m, x, z0, rise, going, treads, look, floor=0.0, door=True, side=1, begin=0.02):
    """The panelling under a flight's open side, from the floor to its string:
    boards between stiles, a skirting, and a low cupboard door where it is
    high enough. `x` is its face; `side` which way it looks (+1: +x);
    `begin` where along the flight it starts."""
    s = rise / going
    run = treads * going
    f = side_view(m)

    def under(y):
        return z0 + rise + y * s - 0.262

    y0 = max(begin, (floor + 0.04 - (z0 + rise - 0.262)) / s)
    run -= 0.008
    if run - y0 < 0.3:
        return

    def sheet(ya, yb, za, back, front, mat, trim=0.0):
        """A piece of the panelling from height za up to the string, between
        ya and yb, its front `front` proud of the face."""
        lo, hi = sorted((x + side * back, x + side * front))
        pts = [(ya, za), (yb, za), (yb, max(za, under(yb) - trim)), (ya, max(za, under(ya) - trim))]
        b.prism(f, pts, -hi, -lo, mat)

    with b.deco():
        sheet(y0 + 0.012, run - 0.012, floor - 0.02, -0.024, -0.012, look["panel"])
        bays = max(1, round((run - y0) / 0.62))
        edges = [y0 + (run - y0) * i / bays for i in range(bays + 1)]
        for e in edges:
            ya, yb = max(y0, e - 0.04), min(run, e + 0.04)
            if under(ya) > floor + 0.2:
                sheet(ya, yb, floor + 0.1, -0.014, 0.0, look["string"])
        b.sweep(m, [(x - side * 0.012, y0, floor), (x - side * 0.012, run, floor)] if side > 0 else
                [(x - side * 0.012, run, floor), (x - side * 0.012, y0, floor)],
                [(0.0, 0.0), (0.016, 0.0), (0.016, 0.09), (0.008, 0.105), (0.0, 0.105)], look["string"])
        # The cupboard: a door in the highest bay that has room for one.
        tall = [i for i in range(bays) if under(edges[i] + 0.05) > floor + 1.05]
        if door and tall:
            i = tall[len(tall) // 2]
            ya, yb = edges[i] + 0.055, edges[i + 1] - 0.055
            top = min(floor + 1.75, under(ya) - 0.06)
            lo, hi = sorted((x + side * -0.013, x + side * 0.004))
            b.box(m, lo, hi, ya, yb, floor + 0.13, top, look["string"])
            for za in (floor + 0.26, top - 0.16):
                lo2, hi2 = sorted((x + side * 0.004, x + side * 0.012))
                b.box(m, lo2, hi2, ya + 0.01, yb - 0.08, za, za + 0.045, "iron")
            b.lathe(m @ Matrix.Translation((x, yb - 0.05, (floor + 0.13 + top) / 2)) @ Matrix.Rotation(side * math.pi / 2, 4, "Y"),
                    [(0.0, 0.01), (0.03, 0.008), (0.035, 0.02), (0.05, 0.018), (0.056, 0.0)], "swatch:brass", 6)


def _foot_step(b, m, width, rise, going, look):
    """The bottom step's rounded end, standing out past the string round the
    foot of the newel (a curtail step)."""
    line = 0.04 + width + STRING / 2
    with b.deco():
        for z0, z1, r, mat in ((0.0, rise - THICK + 0.003, 0.125, look["riser"]), (rise - THICK, rise - 0.0008, 0.155, look["tread"])):
            pts = []
            for i in range(9):
                a = -math.pi / 2 + math.pi * i / 8
                pts.append((line - 0.0125 + r * math.cos(a), going * 0.5 - 0.02 + (going * 0.5 + (0.02 if r > 0.13 else 0.0)) * math.sin(a)))
            b.hull([m @ Vector((x, y, z)) for (x, y) in pts for z in (z0, z1)], mat, grain=m.to_3x3() @ Vector((1, 0, 0)))
    with b.ghost(standable=True):
        b.box(m, line, line + 0.12, 0.0, going, 0.0, rise, look["tread"])


# --- The designs --------------------------------------------------------------------------

def straight(b, m, height, look, width=1.0, under="closed", going=None, curtail=True):
    """One flight along a wall, a newel at each end."""
    n = risers(height)
    going = going or GOING
    rise = height / n
    line, run = flight(b, m, width, 0.0, rise, going, n - 1, look, under, rail_from=0.06)
    s = rise / going
    if under == "closed":
        if curtail:
            _foot_step(b, m, width, rise, going, look)
        spandrel(b, m, line + STRING / 2, 0.0, rise, going, n - 1, look)
        newel(b, m, line, 0.02 + going * 0.35 if curtail else -0.01, rise if curtail else 0.0, rise + 0.02 * s + RAIL + 0.12, look)
    else:
        newel(b, m, line, -0.01, -0.3, rise + RAIL + 0.12, look, drop=True)
    newel(b, m, line, run + 0.045, height - 0.42, height + RAIL + 0.1, look, drop=True)
    return Stair(line + 0.06, run, (0.02 + width / 2, -0.45), (0, 1), (0.02 + width / 2, run + 0.45), (0, 1), n, height)


def dog_leg(b, m, height, look, width=1.0, under="closed", going=None, more=0):
    """Two flights of the same length side by side, a half landing between,
    both strings framed into one newel: up along the left wall, across, and
    back up along the right, to stop level with where it began. With another
    over it (`more`) it leaves the post at its head to that one's foot."""
    n = risers(height)
    n += n % 2
    going = going or GOING
    rise = height / n
    treads = n // 2 - 1
    run = treads * going
    s = rise / going
    line = 0.04 + width + STRING / 2
    total = 2 * line
    deep = width + 0.06
    mid = height / 2
    back = m @ Matrix.Translation((total, run, 0)) @ Matrix.Rotation(math.pi, 4, "Z")
    closed = under == "closed"
    # The lower flight. Over an open well its balustrade climbs until it dies
    # into the upper flight's string; over a cupboard its side is panelled up
    # to that string and the rail is carried on brackets.
    end = 0.0
    if not closed:
        while end < run and rise + end * s + RAIL + 0.03 < mid + rise + (run - end) * s - 0.27:
            end += 0.01
    flight(b, m, width, 0.0, rise, going, treads, look, under, rail_to=end)
    newel(b, m, line, -0.01, 0.0 if closed else -0.3, rise + RAIL + 0.12, look, drop=not closed)
    # (Under another stair its balustrade dies the same way into that one's
    # string.)
    last = run - max(0.0, (RAIL + 0.3 - rise) / (2 * s)) if more else None
    flight(b, back, width, mid, rise, going, treads, look, under, floor=0.0, string_from=0.04, slim=0.012, rail_to=last)
    # The landing: boards with a nosing over the last riser, a skirting round.
    across = m.to_3x3() @ Vector((1, 0, 0))
    with b.deco():
        b.box(m, 0.02, line, run - NOSE, run + deep - 0.01, mid - THICK, mid, "floor_oak", grain=across)
        b.box(m, line, total - 0.02, run + 0.001, run + deep - 0.01, mid - THICK, mid, "floor_oak", grain=across)
        if not closed:
            b.box(m, 0.02, total - 0.02, run + 0.02, run + deep - 0.015, mid - 0.2, mid - 0.17, "limewash")
            b.box(m, 0.02, total - 0.02, run + 0.002, run + 0.03, mid - 0.24, mid - THICK + 0.003, look["string"])
        b.sweep(m, [(0.006, run + 0.02, mid), (0.006, run + deep - 0.006, mid), (total - 0.006, run + deep - 0.006, mid),
                    (total - 0.006, run + 0.02, mid)], [(0.0, 0.0), (0.016, 0.0), (0.016, 0.10), (0.008, 0.115), (0.0, 0.115)],
                look["string"])
    with b.ghost(standable=True):
        b.box(m, 0.0, total, run, run + deep, 0.0 if closed else mid - 0.2, mid, "floor_oak")
    newel(b, m, line, run - 0.02, mid - 0.45, mid + rise + RAIL + 0.14, look, 0.12, drop=not closed)
    if not more:
        newel(b, m, line, -0.038, height - 0.42, height + RAIL + 0.1, look, drop=True)
    if closed:
        with b.deco():
            f = side_view(m)
            # The panelled side between the flights, and its rail.
            b.prism(f, [(0.02, 0.0), (run, 0.0), (run, mid - 0.12), (0.02, height - 0.12 - 0.02 * s)], -(line + 0.034), -(line + 0.005), look["panel"])
            bays = max(2, round(run / 0.5))
            for i in range(1, bays):
                y = run * i / bays
                foot, top = rise + y * s + 0.05, mid + rise + (run - y) * s - 0.26
                if top - foot > 0.2:
                    b.box(m, line - 0.004, line + 0.0035, y - 0.04, y + 0.04, foot - 0.08, top + 0.06, look["string"])
            hold = [(line - 0.075, y, rise + y * s + RAIL) for y in (0.10, run * 0.5, run - 0.16)]
            for (x, y, z) in hold:
                b.box(m, x - 0.008, line + 0.012, y - 0.012, y + 0.012, z - 0.06, z - 0.02, "iron")
        rail(b, m, [(line - 0.075, 0.02, rise + 0.02 * s + RAIL), (line - 0.075, run - 0.08, rise + (run - 0.08) * s + RAIL)], look)
        _cupboard_front(b, m @ k.frame((line + 0.052, -0.014, 0), (1, 0, 0), (0, -1, 0)), line - 0.057, height - 0.218, look)
    foot, head = (0.02 + width / 2, -0.45), (total - 0.02 - width / 2, -0.45)
    return Stair(total, run + deep, foot, (0, 1), head, (0, -1), n, height)


def _cupboard_front(b, f, width, top, look):
    """The end of the space under a stair (a side frame): a framed front with
    a plank door in it, shut for good."""
    with b.deco():
        b.box(f, 0.01, width - 0.01, -0.03, -0.012, 0.0, top - 0.01, look["panel"])
        for x in (0.0, width - 0.075):
            b.box(f, x, x + 0.075, -0.02, 0.0, 0.0, top, look["string"])
        for z in (2.03, top - 0.1):
            b.box(f, 0.075, width - 0.075, -0.02, -0.002, z, z + 0.1, look["string"])
        b.picture(f, [(0.085, -0.008, 0.02), (width - 0.085, -0.008, 0.02), (width - 0.085, -0.008, 2.02), (0.085, -0.008, 2.02)],
                  "door_plain")


def quarter_turn(b, m, height, look, width=1.0, under="closed", going=None, before=None):
    """Up along the left wall, three winders round a newel in the corner, and
    on along the back wall."""
    n = risers(height)
    going = going or GOING
    rise = height / n
    line = 0.04 + width + STRING / 2
    treads = n - 1
    first = max(2, min(before if before is not None else (treads - 3) // 3, treads - 5))
    second = treads - 3 - first
    run1 = first * going
    s = rise / going
    flight(b, m, width, 0.0, rise, going, first, look, under, rail_from=0.0, last_riser=False)
    closed = under == "closed"
    newel(b, m, line, -0.01, 0.0 if closed else -0.3, rise + RAIL + 0.12, look, drop=not closed)
    # The winders: each a kite from the newel out to the walls.
    t30 = math.tan(math.radians(30))
    kites = [[(line, run1), (0, run1), (0, run1 + line * t30)],
             [(line, run1), (0, run1 + line * t30), (0, run1 + line), (line * (1 - t30), run1 + line)],
             [(line, run1), (line * (1 - t30), run1 + line), (line, run1 + line)]]
    f = side_view(m)
    for i, kite in enumerate(kites):
        top = (first + 1 + i) * rise
        a, c = Vector((*kite[0], 0)), Vector((*kite[1], 0))
        way = (c - a).normalized()
        front = Vector((-way.y, way.x, 0))
        inside = sum((Vector((*p, 0)) for p in kite), Vector()) / len(kite)
        if front.dot(inside - a) > 0:
            front = -front
        with b.deco():
            pts = [Vector((*p, 0)) for p in kite]
            nosed = pts + [pts[0] + front * NOSE, pts[1] + front * NOSE]
            grain = m.to_3x3() @ way
            b.hull([m @ (p + Vector((0, 0, z))) for p in nosed for z in (top - THICK, top - 0.0004 * (i + 1))], look["tread"], grain=grain)
            r0, r1 = pts[0] - front * 0.004, pts[1] - front * 0.004
            b.hull([m @ (p - front * t + Vector((0, 0, z))) for p in (r0, r1) for t in (0.0, 0.032)
                    for z in (top - rise - 0.012, top - THICK + 0.004)], look["riser"], grain=grain)
        with b.ghost(standable=True):
            end = pts[-1] - pts[0]
            lap = Vector((end.y, -end.x, 0)).normalized() * LAP
            outline = pts + [pts[0] + lap, pts[-1] + lap]
            b.hull([m @ (p + Vector((0, 0, z))) for p in outline for z in (0.0 if under == "closed" else top - 0.2, top)], look["tread"])
    z_in, z_out = first * rise, (first + 3) * rise
    with b.deco():
        # The wall strings round the corner, and the soffit when it is seen.
        b.prism(f, [(run1 + 0.02, z_in + rise + 0.07 + 0.02 * s), (run1 + line - 0.004, z_in + 2 * rise + 0.22), (run1 + line - 0.004, z_in),
                    (run1 + 0.02, z_in - 0.08)], -0.036, -0.006, look["string"])
        fb = m @ k.frame((0, run1 + line, 0), (1, 0, 0), (0, 1, 0))
        end = line - 0.045
        b.prism(fb, [(0.036, z_in + 2 * rise + 0.22), (end, z_out + rise + 0.07 - 0.045 * s), (end, z_out - 0.24), (0.036, z_in)], -0.036, -0.006,
                look["string"])
        if under != "closed":
            b.hull([m @ Vector((x, y, z)) for (x, y, za) in ((0.01, run1 + 0.02, z_in - 0.06), (line, run1 + 0.02, z_in + rise - 0.06), (0.01, run1 + line - 0.01, z_in + rise),
                                                            (line, run1 + line - 0.01, z_out - 0.06)) for z in (za - 0.1, za - 0.07)], "limewash")
    turned = m @ Matrix.Translation((line, run1 + line, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
    flight(b, turned, width, z_out, rise, going, second, look, under, floor=0.0)
    # The tall newel both rails are framed into, and the one at the head.
    newel(b, m, line, run1, 0.0 if closed else z_in - 0.45, z_out + rise + RAIL + 0.14, look, 0.12, drop=not closed)
    newel(b, turned, line, second * going + 0.045, height - 0.42, height + RAIL + 0.1, look, drop=True)
    if closed:
        spandrel(b, m, line + STRING / 2, 0.0, rise, going, first, look, door=False)
        spandrel(b, turned, line + STRING / 2, z_out, rise, going, second, look, floor=0.0, begin=0.075)
    run2 = second * going
    out = Stair(line + run2, run1 + line, (0.02 + width / 2, -0.45), (0, 1), (line + run2 + 0.45, run1 + line - 0.02 - width / 2), (1, 0), n,
                height)
    return out


def _arc(cx, cy, r, a):
    return Vector((cx + r * math.cos(a), cy + r * math.sin(a), 0.0))


# A wound tread's solid, thinner than what is drawn: a body on its way down
# has the turn above ahead of its head, which is judged from the tread it is
# still on, so every centimetre here is one less over its head. (At 0.2 a
# body coming down the gatehouses' stairs snagged on the landing above.)
WOUND = 0.08


def newel_spiral(b, m, course, look, radius=1.2, start=0.0, way=1, stone=False, base=0.0):
    """A stair winding round a post, free of the walls. `course` is what it
    does on its way up: ("up", metres) and ("rest", degrees), a landing at a
    floor, whose outer side is open: a body comes and goes there, straight out
    from the post. A full turn from one rest to the next leaves every landing
    over the last (`full_turn` gives such a course). In timber it has a string
    winding round it that carries balusters and a rail; in stone a round
    pillar, one smooth soffit and a rope to hold. The post stands at the
    frame's origin; angles in degrees, `way` +1 climbs anticlockwise. Returns
    [(kind, angle from, angle to, height)] for every part."""
    core = 0.14 if stone else 0.07
    walk = (core + radius) / 2
    line = radius - 0.005
    out, a, z = [], math.radians(start), base
    tread_mat = "dressed" if stone else look["tread"]

    def step(a0, a1, top, rise, solid_rail):
        mid = (a0 + a1) / 2
        edge = [_arc(0, 0, core * 0.5, a0), _arc(0, 0, radius, a0), _arc(0, 0, radius / math.cos((a1 - a0) / 2), mid), _arc(0, 0, radius, a1),
                _arc(0, 0, core * 0.5, a1)]
        front = Vector((math.sin(a0), -math.cos(a0), 0)) * way
        nosed = edge + ([edge[0] + front * NOSE, edge[1] + front * NOSE] if rise > 0 else [])
        grain = m.to_3x3() @ Vector((math.cos(mid), math.sin(mid), 0))

        def at(p, h):
            return m @ (p + Vector((0, 0, h)))

        with b.deco():
            if stone:
                b.hull([at(p, h) for p in nosed for h in (top - 0.055, top)], tread_mat)
                # The underside falls toward the step's front, so all of them
                # together make one winding soffit.
                low = [(edge[0], rise), (edge[1], rise), (edge[2], rise / 2), (edge[3], 0.0), (edge[4], 0.0)]
                b.hull([at(p, top - 0.055) for p in edge] + [at(p, top - 0.12 - d) for p, d in low], "ashlar")
            else:
                b.hull([at(p, h) for p in nosed for h in (top - THICK, top)], tread_mat, grain=grain)
                if rise > 0:
                    b.hull([at(p - front * t, h) for p in (edge[0], edge[1]) for t in (0.004, 0.02)
                            for h in (top - rise - 0.012, top - THICK + 0.004)], look["riser"], grain=grain)
        with b.ghost(standable=True):
            on = a1 + LAP / walk * way
            lapped = edge + [_arc(0, 0, core * 0.5, on), _arc(0, 0, radius, on)]
            b.hull([at(p, h) for p in lapped for h in (top - WOUND, top)], tread_mat)
        if solid_rail:
            with b.ghost():
                pts = [_arc(0, 0, r, x) for r in (line - 0.03, line + 0.03) for x in (a0, a1)]
                b.hull([at(p, h) for p in pts for h in (top - 0.2, top + RAIL)], look["rail"])

    for kind, amount, angle in course:
        a_from, z_from = a, z
        if kind == "rest":
            turn = math.radians(angle) * way
            parts = max(1, math.ceil(angle / 27.0))
            if amount is None:
                # A shade under the floor it opens to, whose edge laps it.
                for i in range(parts):
                    step(a + turn * i / parts, a + turn * (i + 1) / parts, z - 0.012, 0.0, False)
            a += turn
            out.append(("rest", math.degrees(a_from), math.degrees(a), z))
            continue
        n = risers(amount)
        rise = amount / n
        da = math.radians(angle) / (n - 1) * way
        for i in range(n - 1):
            step(a + da * i, a + da * (i + 1), z + (i + 1) * rise, rise, not stone)
        if not stone:
            half = [i * 0.5 for i in range(0, 2 * (n - 1) + 1)]
            path = [_arc(0, 0, line, a + da * t) + Vector((0, 0, z + rise + t * rise)) for t in half]
            b.sweep(m, path, [(-0.02, -0.26), (0.02, -0.26), (0.02, 0.045), (-0.02, 0.045)], look["string"])
            b.sweep(m, [p + Vector((0, 0, RAIL)) for p in path], RAIL_SECTION, look["rail"])
            for i in range(1, 2 * (n - 1)):
                t = i * 0.5
                p = _arc(0, 0, line, a + da * t)
                h = z + rise + t * rise
                baluster(b, m @ Matrix.Translation(p) @ Matrix.Rotation(a + da * t, 4, "Z"), 0.0, 0.0, h + 0.04, h + RAIL - 0.015, look)
            for t, low in ((0.0, z if z_from == base else z - 0.3), (n - 1, z + amount - 0.4)):
                p = _arc(0, 0, line, a + da * t)
                newel(b, m @ Matrix.Translation(p) @ Matrix.Rotation(a + da * t, 4, "Z"), 0.0, 0.0, low, z + rise + t * rise + RAIL + 0.1, look, 0.085,
                      drop=low > base)
        else:
            path = [_arc(0, 0, core + 0.035, a + da * t) + Vector((0, 0, z + rise + t * rise + RAIL)) for t in range(n)]
            b.sweep(m, path, [(0.016 * math.cos(q), 0.016 * math.sin(q)) for q in (math.radians(60 * j) for j in range(6))], "swatch:rope",
                    plumb=False)
        a += da * (n - 1)
        z += amount
        out.append(("up", math.degrees(a_from), math.degrees(a), z))
    top = z + RAIL + 0.1
    if stone:
        with b.deco():
            b.cylinder(m, core, core, base, top, 10, "ashlar")
            b.cylinder(m, core + 0.05, core + 0.03, top, top + 0.09, 10, "dressed")
        with b.ghost():
            b.cylinder(m, core + 0.06, core + 0.06, base, top, 6, "ashlar")
    else:
        newel(b, m, 0.0, 0.0, base, top, look, core * 2)
    return out


def full_turn(heights, rest=56.0):
    """A course that is back over itself at every floor: the ground's open
    side, then a full turn to each height, or two to a high one. The ground's
    rest is only an angle (there is a floor there)."""
    course = [("rest", 0.0, rest)]
    for h in heights:
        course += [("up", h, 360.0 * max(1, round(h / 2.9)) - rest), ("rest", None, rest)]
    return course


def loft(b, m, height, look, width=0.95, going=None):
    """A steep open stair to a loft: two heavy strings, treads housed between
    them and nothing behind them, a rope to hold on either side."""
    n = risers(height)
    going = going or STEEP
    rise = height / n
    run = (n - 1) * going
    s = rise / going
    f = side_view(m)
    inner = 0.06 + width
    with b.deco():
        for x0 in (0.0, inner):
            top0, top1 = rise - 0.05 * s + 0.08, rise + run * s + 0.08
            b.prism(f, [(-0.05, 0.001), (-0.05, top0), (run + 0.03, top1 + 0.03 * s), (run + 0.03, top1 - 0.26), ((0.18 - rise + 0.08) / s + 0.05, 0.001)],
                    -(x0 + 0.06), -x0, look["string"])
        for i in range(n - 1):
            top = (i + 1) * rise
            b.box(m, 0.05, inner + 0.01, i * going - 0.02, (i + 1) * going + (0.02 if i < n - 2 else -0.005), top - 0.05, top, look["tread"],
                  grain=m.to_3x3() @ Vector((1, 0, 0)))
        for x in (0.03, inner + 0.03):
            for y in (0.05, run / 2, run - 0.05):
                z = rise + y * s
                b.cylinder(m, 0.022, 0.018, z, z + RAIL, 6, "iron", cx=x, cy=y)
    for x in (0.03, inner + 0.03):
        path = []
        for i in range(9):
            y = 0.05 + (run - 0.1) * i / 8
            sag = 0.05 * (1 - abs((i % 4) / 2 - 1)) if i % 4 else 0.0
            path.append((x, y, rise + y * s + RAIL - 0.02 - sag))
        b.sweep(m, path, [(0.016 * math.cos(a), 0.016 * math.sin(a)) for a in (math.radians(60 * j) for j in range(6))], "swatch:rope",
                plumb=False)
    for i in range(n - 1):
        top = (i + 1) * rise
        with b.ghost(standable=True):
            b.box(m, 0.0, inner + 0.06, i * going, (i + 1) * going + LAP, top - 0.2, top, look["tread"])
    for x in (0.0, inner):
        for i in range(0, n - 1, 2):
            j = min(n - 1, i + 2)
            with b.ghost():
                b.box(m, x + 0.0, x + 0.06, i * going, j * going, (i + 1) * rise - 0.2, j * rise + RAIL, look["rail"])
    return Stair(inner + 0.06, run, (0.06 + width / 2, -0.45), (0, 1), (0.06 + width / 2, run + 0.45), (0, 1), n, height)


def tower_stair(b, m, r_out, course, width=1.1, start=0.0, way=1, going=0.24, bed="ashlar", r_wall=None):
    """Stone steps growing out of a round tower's wall about an open middle,
    an iron rail on their inner side. `course` is what it does on its way up:
    ("up", metres) and ("rest", degrees), a landing level round so much of the
    wall. Angles in degrees; `way` +1 climbs anticlockwise. Returns the angle
    and height at the end of every part: [(angle, height)]."""
    r_in = r_out - width
    walk = r_in + width * 0.5
    a, z = math.radians(start), 0.0
    marks = [(math.degrees(a), z)]
    tail = r_wall if r_wall is not None else r_out + 0.06
    line = r_in + 0.05
    posts, path = [], []

    def step(a0, a1, top, lower):
        """One stone from a0 to a1, its soffit `lower` further down at its
        front than at its back."""
        mid = (a0 + a1) / 2
        grow = 1.0 / math.cos((a1 - a0) / 2)
        edge = [_arc(0, 0, r_in, a0), _arc(0, 0, tail, a0), _arc(0, 0, tail * grow, mid), _arc(0, 0, tail, a1), _arc(0, 0, r_in, a1)]
        front = Vector((math.sin(a0), -math.cos(a0), 0)) * way
        lip0, lip1 = _arc(0, 0, -0.03, a0), _arc(0, 0, -0.03, a1)
        with b.deco():
            nose = front * (NOSE if lower > 0 else 0.0)
            nosed = [edge[0] + nose + lip0, edge[1] + nose, edge[1], edge[2], edge[3], edge[4] + lip1]
            b.hull([m @ (p + Vector((0, 0, q))) for p in nosed for q in (top - 0.055, top)], "dressed")
            under = [(edge[0], lower), (edge[1], lower), (edge[2], lower / 2), (edge[3], 0.0), (edge[4], 0.0)]
            b.hull([m @ (p + Vector((0, 0, top - 0.055))) for p, _ in under] + [m @ (p + Vector((0, 0, top - 0.17 - d))) for p, d in under], bed)
        with b.ghost(standable=True):
            on = a1 + LAP / walk * way
            lapped = edge + [_arc(0, 0, r_in, on), _arc(0, 0, tail, on)]
            b.hull([m @ (p + Vector((0, 0, q))) for p in lapped for q in (top - 0.2, top)], bed)
        with b.ghost():
            pts = [_arc(0, 0, r, x) for r in (line - 0.035, line + 0.035) for x in (a0, a1)]
            b.hull([m @ (p + Vector((0, 0, q))) for p in pts for q in (top - 0.2, top + RAIL)], "iron")

    for kind, amount in course:
        if kind == "up":
            n = risers(amount)
            rise = amount / n
            da = going / walk * way
            for i in range(n - 1):
                z += rise
                step(a, a + da, z, rise)
                path.append(_arc(0, 0, line, a + da / 2) + Vector((0, 0, z + RAIL)))
                if i % 2 == 0:
                    posts.append((a + da / 2, z))
                a += da
            z += rise
        else:
            turn = math.radians(amount) * way
            parts = max(1, math.ceil(abs(amount) / 24.0))
            for i in range(parts):
                step(a, a + turn / parts, z, 0.0)
                path.append(_arc(0, 0, line, a + turn / parts / 2) + Vector((0, 0, z + RAIL)))
                posts.append((a + turn / parts / 2, z))
                a += turn / parts
        marks.append((math.degrees(a), z))
    with b.deco():
        for ang_, top in posts:
            b.cylinder(m @ Matrix.Translation(_arc(0, 0, line, ang_)), 0.016, 0.014, top - 0.01, top + RAIL, 5, "iron")
    if len(path) > 1:
        section = [(-0.022, -0.012), (0.022, -0.012), (0.026, 0.004), (0.014, 0.018), (-0.014, 0.018), (-0.026, 0.004)]
        b.sweep(m, path, section, "iron")
        b.sweep(m, [p - Vector((0, 0, RAIL * 0.5)) for p in path], [(-0.009, -0.009), (0.009, -0.009), (0.009, 0.009), (-0.009, 0.009)], "iron")
    return marks


def stone_flight(b, m, height, width=1.2, going=0.24, left=False, right=False, mat="ashlar", under="closed", floor=None):
    """Stone steps with a rolled nosing, solid beneath: up the outside of a
    building or in the thickness of a wall. `left` and `right` put a parapet
    with a coping on that side."""
    n = risers(height)
    rise = height / n
    run = (n - 1) * going
    floor = -0.3 if floor is None else floor
    s = rise / going
    f = side_view(m)
    for i in range(n - 1):
        top, y0, y1 = (i + 1) * rise, i * going, (i + 1) * going
        with b.deco():
            b.prism(f, [(y0 - 0.03, top - 0.05), (y0 - 0.036, top - 0.025), (y0 - 0.022, top), (y1 + 0.002, top), (y1 + 0.002, top - 0.05)],
                    -(width + 0.02), 0.02, "dressed")
        with b.ghost(standable=True):
            b.box(m, 0.0, width, y0, y1 + LAP, floor if under == "closed" else top - 0.2, top, mat)
    with b.deco():
        # The body of the flight: one block under the steps, cut to them.
        for i in range(n - 1):
            top = (i + 1) * rise
            low = floor if under == "closed" else max(floor, top - rise - 0.18)
            b.box(m, 0.004, width - 0.004, i * going, (i + 1) * going, low, top - 0.045, mat)
    for on, x0, x1 in ((left, -0.28, -0.0), (right, width, width + 0.28)):
        if not on:
            continue
        for i in range(0, n - 1, 3):
            j = min(n - 1, i + 3)
            with b.ghost():
                b.box(m, x0, x1, i * going, j * going, floor, j * rise + 0.95, mat)
        with b.deco():
            b.prism(f, [(-0.02, floor), (run, floor), (run, rise + run * s + 0.85), (-0.02, rise + 0.85)], -x1, -x0, mat)
            b.sweep(m, [((x0 + x1) / 2, -0.08, rise - 0.08 * s + 0.85), ((x0 + x1) / 2, run, rise + run * s + 0.85)],
                    [(-0.18, 0.0), (0.18, 0.0), (0.18, 0.07), (0.06, 0.12), (-0.06, 0.12), (-0.18, 0.07)], "dressed")
    return Stair(width, run, (width / 2, -0.5), (0, 1), (width / 2, run + 0.5), (0, 1), n, height)


DESIGNS = {"straight": straight, "dog_leg": dog_leg, "quarter_turn": quarter_turn, "loft": loft}
