# The insides of the town's buildings: rooms with their walls lined and their
# floors and ceilings laid, partitions with cased doorways, the holes the
# stairs come up through, and the furniture kit's pieces stood about by a
# seeded arranger that never blocks a way.
#
# An `Inside` belongs to one building. What is drawn of it is a mesh of its
# own (the game shows it only from near by, scripts/zone/zone_insides.gd); its
# furniture and stairs are placements of models drawn once each (`piece`), so
# fifty houses share the same few hundred. Its solids go with the building's.
#
# Coordinates are the building's own frame: x along its front, y back from the
# street, z up. A `Room` is the space between finished walls. Inside a room a
# wall is named by its side ("front" is the street's, y0; then "right", "back",
# "left") and a place along it is the building's own x or y.
#
# What a body needs (see walk_check.py): a way 1.1 m wide, 2 m of height, floors
# that overlap. The arranger keeps every doorway and stair of a room joined to
# every other by ground a body can walk; walk_check.py then walks the whole
# building from the street to every spot named with `Inside.spot`.

import math
import random
import zlib

from mathutils import Matrix, Vector

import furniture_kit as fk
import stair_kit as st
import town_kit as k
from town_kit import frame, side_frames

SIDES = ("front", "right", "back", "left")
# A lining stands this far off the wall behind it: its own face, on its own
# light layer.
LINING = 0.02
# A floor between two storeys, its boards on top.
SLAB = 0.22
# A partition's thickness, and a doorway through one.
PART = 0.12
WAY = 1.16
WAY_HEAD = 2.12
# How near a wall a body's middle comes (its radius and a hair).
BODY = 0.42

# How rooms are finished. "wall" is the plaster, "panel" the wainscot under it
# (or None), "wood" the skirtings and the cases of doors and windows, "beam"
# the joists, "stair" one of stair_kit.LOOKS.
LOOKS = {
    "lime": {"wall": "limewash", "panel": None, "wood": "timber", "beam": "timber", "stair": "limed", "curtain": "curtains_linen"},
    "ochre": {"wall": "plaster_ochre", "panel": None, "wood": "timber", "beam": "timber", "stair": "oak", "curtain": "curtains_red"},
    "rose": {"wall": "plaster_rose", "panel": None, "wood": "oak", "beam": "timber", "stair": "red", "curtain": "curtains_linen"},
    "compact": {"wall": "limewash", "panel": "paint_compact", "wood": "oak", "beam": "oak", "stair": "compact", "curtain": "curtains_blue"},
    "green": {"wall": "limewash", "panel": "paint_green", "wood": "timber", "beam": "timber", "stair": "green", "curtain": "curtains_red"},
    "oak": {"wall": "plaster_ochre", "panel": "oak", "wood": "timber", "beam": "oak", "stair": "oak", "curtain": "curtains_blue"},
    "plain": {"wall": "limewash", "panel": None, "wood": "timber_new", "beam": "timber_new", "stair": "plain", "curtain": "curtains_linen"},
    "boards": {"wall": "boards_grey", "panel": None, "wood": "timber_new", "beam": "timber", "stair": "plain", "curtain": "curtains_blue"},
}

# --- Models drawn once ------------------------------------------------------------------

# Every model asked for so far by its name, for the export: [Builder, lamp].
MODELS = {}
# The art agent's pieces (assets/models/pieces) that stand indoors: their sizes.
ASTRA = {
    "barrel_ale": (0.82, 0.82, 0.9), "barrel_water": (0.82, 0.82, 0.9), "barrel_grey": (0.82, 0.82, 0.9), "barrel_fish": (0.82, 0.82, 0.9),
    "crate_plain": (0.92, 0.92, 0.86), "crate_strapped": (0.92, 0.92, 0.86), "crate_compact": (0.92, 0.92, 0.86),
    "sack_grain": (0.54, 0.44, 0.71), "sack_open": (0.54, 0.44, 0.56), "basket_herring": (0.72, 0.54, 0.43), "basket_empty": (0.72, 0.54, 0.43),
    "coil_round": (0.7, 0.6, 0.08), "folded_canvas": (0.78, 0.58, 0.37), "lobster_pots": (1.52, 0.74, 0.9),
}
# How high a piece stands against a wall where that is more than its size says
# (a mirror over it): nothing so high goes under a window.
TALL = {"washstand": 1.75}
# The ground each piece wants free in front of it, to be used from.
REACH = {"wardrobe": 0.6, "dresser": 0.6, "cupboard": 0.5, "bookshelf": 0.55, "chest": 0.45, "trunk": 0.4, "counter": 0.0, "counter_long": 0.0, "desk": 0.65,
         "workbench": 0.6, "loom": 0.45, "oven": 0.8, "washstand": 0.5, "settle": 0.45, "rack_weapons": 0.5, "casks": 0.4, "bin": 0.35, "firewood": 0.2,
         "great_chair": 0.4}


def _seed(*words):
    return zlib.crc32(" ".join(str(w) for w in words).encode())


def piece(name):
    """A furniture piece's model, drawn the first time it is asked for."""
    key = "in_" + name
    if key not in MODELS:
        b = k.Builder(key, _seed(key))
        fk.build(b, name)
        fk.solids(b, name, Matrix.Identity(4))
        MODELS[key] = b
    return key


def size_of(name):
    return ASTRA[name] if name in ASTRA else fk.PIECES[name].size


def tall_of(name):
    if name in ASTRA:
        return ASTRA[name][2]
    p = fk.PIECES[name]
    return TALL.get(name, max([p.size[2]] + [b[5] for b in p.boxes]))


def stair_model(kind, height, look, under="closed", hand=1, **more):
    """A stair's model and what it takes of a house (stair_kit.Stair): `hand`
    1 has the wall on its left going up, -1 on its right."""
    key = "st_%s_%d_%s_%s%s%s" % (kind, round(height * 100), look, under, "" if hand > 0 else "_m",
                                  "".join("_%s%d" % (n, round(v * 100)) for n, v in sorted(more.items()) if v))
    if key not in MODELS:
        draw = st.DESIGNS[kind]
        m = Matrix.Identity(4)
        if hand < 0:
            # Its width first, to turn it over in its own place.
            m = st.mirrored(m, draw(k.Builder("measure", 1), m, height, st.LOOKS[look], under=under, **more).width)
        b = k.Builder(key, _seed(key))
        b.stair = draw(b, m, height, st.LOOKS[look], under=under, **more)
        if hand < 0:
            s = b.stair
            b.stair = st.Stair(s.width, s.length, (s.width - s.foot[0], s.foot[1]), (-s.foot_way[0], s.foot_way[1]),
                               (s.width - s.head[0], s.head[1]), (-s.head_way[0], s.head_way[1]), s.risers, s.height)
        MODELS[key] = b
    return key, MODELS[key].stair


# --- An inside --------------------------------------------------------------------------------

class Inside:
    """The inside of the building that stands at `m` in the part `part`."""

    def __init__(self, part, m, name, look="lime", seed=1):
        self.m, self.name = m, name
        self.look = LOOKS[look]
        self.b = k.Builder(name, _seed(name, seed))
        self.rng = random.Random(_seed(name, seed, "rooms"))
        self.pieces = []    # [model, placement]
        self.lamps = []     # {"pos", "kind"}
        self.spots = []     # [what it is, the point]: a body must come to each
        self.rooms = []
        self.keeper = None  # where the one who serves here stands
        part.insides.append(self)

    # --- What stands in it --------------------------------------------------------

    def place(self, key, m):
        """Stands a model at the placement `m` (the world's), its solids with it."""
        self.pieces.append((key, m))
        for s in MODELS[key].solids if key in MODELS else ():
            self.b.solids.append(s._replace(corners=[m @ c for c in s.corners]))

    def put(self, name, x, y, z, yaw=0.0, wide=1.0):
        """Stands a piece of furniture (or one of the art agent's) in the
        building's frame, `wide` times its width."""
        m = self.m @ k.at(x, y, z, yaw)
        if wide != 1.0:
            m = m @ Matrix.Diagonal((wide, 1.0, 1.0, 1.0))
        if name in ASTRA:
            self.pieces.append((name, m))
            w, d, h = ASTRA[name]
            if h > 0.15:
                with self.b.ghost():
                    self.b.box(m, -w / 2 + 0.02, w / 2 - 0.02, -d / 2 + 0.02, d / 2 - 0.02, 0.0, h, "timber")
            return
        self.place(piece(name), m)
        light = fk.PIECES[name].light
        if light:
            self.lamp(light[1], *(self.m.inverted() @ (m @ Vector(light[0]))))

    def lamp(self, kind, x, y, z):
        self.lamps.append({"pos": self.m @ Vector((x, y, z)), "kind": kind})

    def spot(self, what, x, y, z):
        self.spots.append((what, self.m @ Vector((x, y, z))))

    def stair(self, kind, height, x, y, z, yaw=0.0, under="closed", hand=1, look=None, **more):
        """Stands a stair with its frame's origin at (x, y), and returns what
        it takes of the house in the building's frame."""
        key, s = stair_model(kind, height, look or self.look["stair"], under, hand, **more)
        self.place(key, self.m @ k.at(x, y, z, yaw))
        return Flight(s, x, y, yaw)

    # --- Its carcase ------------------------------------------------------------------

    def slab(self, x0, y0, x1, y1, z, hole=None, thick=SLAB, floor=True):
        """A floor's solid, its top at z, open at `hole` (x0, y0, x1, y1). Not
        `floor`: a ceiling with only the roof over it, that no stair goes up
        to."""
        parts = [(x0, y0, x1, y1)]
        if hole:
            hx0, hy0, hx1, hy1 = hole
            lap = 0.06
            parts = [(x0, y0, x1, hy0), (x0, hy1, x1, y1), (x0, hy0 - lap, hx0, hy1 + lap), (hx1, hy0 - lap, x1, hy1 + lap)]
        with self.b.ghost(standable=floor, camera=thick < 0.3, opaque=True):
            for (a, c, e, f) in parts:
                if e - a > 0.02 and f - c > 0.02:
                    self.b.box(self.m, a, e, c, f, z - thick, z, "floor_oak")

    def partition(self, way, at, lo, hi, z, top, gaps=(), head=WAY_HEAD, thick=PART, door=None, under=None):
        """A wall inside: along x at y = `at` (`way` "x"), or along y at x =
        `at`, from lo to hi, its middle on `at`. `gaps` are the middles of its
        doorways, or (middle, width[, door]); `door` hangs doors in them, in
        that picture. `under` is the room beside it when that is open to a roof
        whose slopes the wall runs up against. What is seen of it is the rooms'
        own linings; the cases of its doorways are drawn here. Returns the
        doorways as (lo, hi)."""
        b = self.b
        fm = self.m @ (frame((lo, at - thick / 2, 0), (1, 0, 0), (0, -1, 0)) if way == "x" else frame((at + thick / 2, lo, 0), (0, 1, 0), (1, 0, 0)))
        ways, hung = [], {}
        for g in gaps:
            mid, wide, style = (tuple(g) + (door,))[:3] if isinstance(g, tuple) else (g, WAY, door)
            ways.append((mid - lo - wide / 2, mid - lo + wide / 2))
            hung[ways[-1]] = style
        ways.sort()

        def block(xa, xb, low):
            if under is None:
                b.box(fm, xa, xb, -thick, 0.0, low, top + 0.06, "limewash")
                return
            # In steps that keep under the slopes, or it would stand out of
            # the roof.
            n = max(1, math.ceil((xb - xa) / 0.7))
            for i in range(n):
                u, v = xa + (xb - xa) * i / n, xa + (xb - xa) * (i + 1) / n
                high = min(under.over(*((lo + u, at) if way == "x" else (at, lo + u))), under.over(*((lo + v, at) if way == "x" else (at, lo + v))))
                if z + high > low + 0.05:
                    b.box(fm, u, v, -thick, 0.0, low, z + high, "limewash")

        with b.ghost(camera=True, opaque=True):
            x = -0.03
            for (a, c) in ways + [(hi - lo + 0.03, None)]:
                if a - x > 0.01:
                    block(x, a, z - 0.05)
                if c is not None:
                    block(a, c, z + head)
                    x = c
        wood = self.look["wood"]
        for (a, c) in ways:
            with b.deco():
                for (xa, xb) in ((a, a + 0.03), (c - 0.03, c)):
                    b.box(fm, xa, xb, -thick - 0.012, 0.012, z - 0.01, z + head - 0.03, wood, hide="z0 z1")
                b.box(fm, a, c, -thick - 0.012, 0.012, z + head - 0.03, z + head, wood)
                b.box(fm, a, c, -thick, 0.0, z - 0.02, z + 0.006, "oak", hide="z0 x0 x1")
            if hung[(a, c)]:
                k.hang_door(b, fm, a + 0.03, c - 0.03, z + 0.006, z + head - 0.03, thick, hung[(a, c)], hand=-1 if self.rng.random() < 0.5 else 1,
                            out=self.rng.random() < 0.5, trim=wood)
        return [(a + lo, c + lo) for (a, c) in ways]

    def well(self, hole, z_low, z_high, open_sides=SIDES):
        """The edge of the floor round a stair's hole, from the ceiling under
        it to the boards over it."""
        x0, y0, x1, y1 = hole
        b, wood = self.b, self.look["wood"]
        for side, corners, inward in (("front", ((x0, y0), (x1, y0)), (0, 1, 0)), ("right", ((x1, y0), (x1, y1)), (-1, 0, 0)),
                                      ("back", ((x0, y1), (x1, y1)), (0, -1, 0)), ("left", ((x0, y0), (x0, y1)), (1, 0, 0))):
            (ax, ay), (cx, cy) = corners
            # (Right at the hole's edge, against a wall too: the rooms' linings
            # over and under it are in the same plane or a little behind.)
            b.face(self.m, [Vector((ax, ay, z_low)), Vector((cx, cy, z_low)), Vector((cx, cy, z_high)), Vector((ax, ay, z_high))],
                   wood if side in open_sides else self.look["wall"], inward)

    def balustrade(self, pts, z, look=None, posts=(True, True)):
        st.balustrade(self.b, self.m, pts, st.LOOKS[look or self.look["stair"]], z, posts)


class Flight:
    """A stair where it stands: its hole, where a body stands at its foot and
    its head, all in the building's frame."""

    def __init__(self, s, x, y, yaw):
        self.s = s
        self.at = m = k.at(x, y, 0, yaw)

        def to(p):
            q = m @ Vector((p[0], p[1], 0))
            return (q.x, q.y)

        a, c = to((0, 0)), to((s.width, s.length))
        self.hole = (min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1]))
        self.foot, self.head = to(s.foot), to(s.head)
        turn = m.to_3x3()
        self.foot_way, self.head_way = (turn @ Vector((*w, 0)) for w in (s.foot_way, s.head_way))


def doors_between(inside, way, at, lo, hi, z, top, gaps, near, far, **more):
    """A partition with doorways, cut into the rooms on either side of it:
    `near` those before it (toward -y or -x), `far` those behind."""
    sides = ("back", "front") if way == "x" else ("right", "left")
    for (a, c) in inside.partition(way, at, lo, hi, z, top, gaps, **more):
        for rooms, side in ((near, sides[0]), (far, sides[1])):
            for r in rooms:
                u0, u1 = r.span(side)
                if u0 - 0.01 <= a and c <= u1 + 0.01:
                    r.gap(side, a, c, clear=1.2 if more.get("door") else 0.95)


def rail_round(room, flight, walls=()):
    """The balustrade in the room a stack of dog-leg stairs ends in, round the
    hole in its floor and open where the last flight comes up. `walls`: which
    of its sides stand at a wall, "left", "back" or "right" of the way in, by
    how far off it stands ({"left": 0.15}, or a tuple of names: against it)."""
    walls = walls if isinstance(walls, dict) else dict.fromkeys(walls, 0.0)
    room.stair_down(flight)
    x0, y0, x1, y1 = flight.hole
    room.stood.append(Stood("rail", 0, 0, 0, None, (x0 - 0.1, y0 - 0.1, x1 + 0.1, y1 + 0.1), 0.0))
    w, long, e = flight.s.width, flight.s.length, 0.038
    loop = [("front", (w / 2, -e), (-e, -e)), ("left", (-e, -e), (-e, long + e)), ("back", (-e, long + e), (w + e, long + e)),
            ("right", (w + e, long + e), (w + e, -e))]
    lines = []
    for side, a, c in loop:
        if side in walls:
            continue
        if lines and lines[-1][-1] == a:
            lines[-1].append(c)
        else:
            lines.append([a, c])
    for pts in lines:
        # An end at a wall runs on to it.
        ends = []
        for p, q in ((pts[0], pts[1]), (pts[-1], pts[-2])):
            v = (Vector(p) - Vector(q)).normalized()
            free = p in ((w / 2, -e), (w + e, -e))
            wall = "back" if v.y > 0.5 else "left" if v.x < -0.5 else "right"
            ends.append(p if free else tuple(Vector(p) + v * (walls.get(wall, 0.0) + 0.002 - e)))
        pts = [ends[0]] + pts[1:-1] + [ends[1]]
        world = [flight.at @ Vector((x, y, 0)) for (x, y) in pts]
        room.inside.balustrade([(p.x, p.y) for p in world], room.z, posts=(False, pts[-1] == (w + e, -e)))


# --- Windows and doors through an outer wall ------------------------------------------------

class Window:
    """A window (or a door) of a storey's outer wall in the building's own
    numbers: which side it is in and where along it (x or y)."""

    def __init__(self, side, u, width, sill, head, kind="window", **more):
        self.side, self.u, self.width, self.sill, self.head, self.kind, self.more = side, u, width, sill, head, kind, more


def openings(rect, windows):
    """The four lists storey() takes, front first, from a storey's Windows."""
    x0, y0, x1, y1 = rect
    out = [[], [], [], []]
    for w in windows:
        i = SIDES.index(w.side)
        along = (w.u - x0, w.u - y0, x1 - w.u, y1 - w.u)[i]
        out[i].append(k.Opening(along, w.width, w.sill, w.head, w.kind, **w.more))
    return out


def let_in(rooms, windows, z0, thick=0.35):
    """Cuts each window and door of an outer wall into the room behind it."""
    for w in windows:
        for r in rooms:
            lo, hi = r.span(w.side)
            on = {"front": min(q.y0 for q in rooms) == r.y0, "back": max(q.y1 for q in rooms) == r.y1,
                  "left": min(q.x0 for q in rooms) == r.x0, "right": max(q.x1 for q in rooms) == r.x1}[w.side]
            if not on or not lo <= w.u <= hi:
                continue
            a, c = w.u - w.width / 2, w.u + w.width / 2
            if w.kind == "window":
                r.gap(w.side, a, c, z0 + w.sill - r.z, z0 + w.head - r.z, "window", thick + LINING - k.recess(thick), w.more.get("arch", False))
            else:
                r.gap(w.side, a, c, 0.0, z0 + w.head - r.z, "door", 0.0, False, clear=1.15)
            break


# --- Rooms --------------------------------------------------------------------------------------

class Gap:
    """A window or a way in a room's wall: from lo to hi along it, from `sill`
    to `head` over the room's floor. `deep` is how far its reveal goes back
    from the lining to the pane."""

    def __init__(self, lo, hi, sill, head, kind="way", deep=0.0, arch=False):
        self.lo, self.hi, self.sill, self.head = lo, hi, sill, head
        self.kind, self.deep, self.arch = kind, deep, arch


class Stood:
    """A piece of furniture where the arranger stood it."""

    def __init__(self, name, x, y, yaw, side, rect, top):
        self.name, self.x, self.y, self.yaw, self.side, self.rect, self.top = name, x, y, yaw, side, rect, top


def _apart(r, q, gap=0.0):
    return r[2] <= q[0] + 1e-6 - gap or q[2] <= r[0] + 1e-6 - gap or r[3] <= q[1] + 1e-6 - gap or q[3] <= r[1] + 1e-6 - gap


class Room:
    """The space between finished walls, x0..x1 by y0..y1, its floor at z and
    its ceiling at top (`rafters`: open to the roof, see garret)."""

    def __init__(self, inside, kind, x0, y0, x1, y1, z, top, look=None, floor="floor_oak"):
        self.inside, self.kind = inside, kind
        self.x0, self.y0, self.x1, self.y1, self.z, self.top = x0, y0, x1, y1, z, top
        self.look = dict(inside.look, **(look or {}))
        self.floor = floor
        self.off = 0.05 if self.look["panel"] else 0.03     # how far off a wall its furniture stands
        self.gaps = {s: [] for s in SIDES}
        self.holes = []      # in its floor
        self.wells = []      # in its ceiling
        self.keep = []       # ground nothing may stand on
        self.stood = []
        self.reach = []      # [ground kept free, the piece it is kept for]
        self.hung = {s: [] for s in SIDES}
        self.posts = []      # points that must stay joined
        self.roof = None     # open_to_roof
        self.sides = SIDES   # those with a wall; past the others it runs on into the next room
        self.low = 0.0       # how far in from its low walls a roof is over a body's head
        self.alcoves = []    # [(low x, high x, ceiling)] into dormers, in the front slope
        self.rng = random.Random(_seed(inside.name, kind, round(x0, 1), round(y0, 1), round(z, 1)))
        inside.rooms.append(self)

    # --- Its shape -----------------------------------------------------------------

    @property
    def wide(self):
        return self.x1 - self.x0

    @property
    def deep(self):
        return self.y1 - self.y0

    @property
    def mid(self):
        return ((self.x0 + self.x1) / 2, (self.y0 + self.y1) / 2)

    def span(self, side):
        """A side from its low end to its high end, in the building's x or y."""
        return (self.x0, self.x1) if side in ("front", "back") else (self.y0, self.y1)

    def spot_at(self, side, u, out):
        """The point `out` from a side's face, at u along it."""
        return {"front": (u, self.y0 + out), "back": (u, self.y1 - out), "left": (self.x0 + out, u), "right": (self.x1 - out, u)}[side]

    YAW = {"front": 180.0, "right": -90.0, "back": 0.0, "left": 90.0}

    def gap(self, side, lo, hi, sill=0.0, head=WAY_HEAD, kind="way", deep=0.0, arch=False, clear=0.95):
        """A doorway or a window in a side. A way keeps the ground before it
        free, `clear` deep, and is one of the points that stay joined."""
        g = Gap(lo, hi, sill, head, kind, deep, arch)
        self.gaps[side].append(g)
        if kind != "window":
            a, c = self.spot_at(side, lo - 0.05, 0.0), self.spot_at(side, hi + 0.05, clear)
            self.keep.append((min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1])))
            self.posts.append(self.spot_at(side, (lo + hi) / 2, 0.5))
        return g

    def open_to(self, other, side):
        """Runs on into the room beside it with no wall between: the shorter
        of the two sides is no wall, the other is cut as wide as that."""
        back = {"front": "back", "back": "front", "left": "right", "right": "left"}[side]
        for r, s, q in ((self, side, other), (other, back, self)):
            lo, hi = r.span(s)
            a, c = q.span(s)
            if hi - lo <= c - a + 1e-6:
                r.sides = tuple(x for x in r.sides if x != s)
            r.gap(s, max(lo, a), min(hi, c), 0.0, r.top - r.z, "alcove")

    def swing(self, side, hinge, wide, way):
        """Keeps the ground a door's leaf sweeps free: hinged at `hinge` along
        the side, its shut leaf running `way` (+1 or -1) from there."""
        a, c = self.spot_at(side, hinge - 0.08 * way, 0.0), self.spot_at(side, hinge + wide * way, wide)
        self.keep.append((min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1])))

    def stair_up(self, flight):
        """A flight from this room up through its ceiling: it stands on the
        floor, and the ground before its foot stays free."""
        self.stood.append(Stood("stair", 0, 0, 0, None, flight.hole, 3.0))
        self.wells.append(flight.hole)
        self.landing(flight.foot)

    def stair_down(self, flight):
        """The head of a flight from below, through this room's floor."""
        self.holes.append(flight.hole)
        self.landing(flight.head)

    def landing(self, p):
        """Where a body steps on or off a stair in this room."""
        self.posts.append(p)
        self.keep.append((p[0] - 0.5, p[1] - 0.5, p[0] + 0.5, p[1] + 0.5))

    def breast(self, side, u, wide=1.04, deep=0.84):
        """A chimney on its way up through the room against a side, from the
        floor to the roof over it."""
        a, c = self.spot_at(side, u - wide / 2, -0.01), self.spot_at(side, u + wide / 2, deep)
        rect = (min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1]))
        self.inside.b.hull([self.inside.m @ Vector((x, y, z)) for x in (rect[0], rect[2]) for y in (rect[1], rect[3])
                            for z in (self.z - 0.01, self.z + self.over(x, y) + 0.08)], "limewash")
        self.stood.append(Stood("stack", 0, 0, 0, side, rect, 4.0))

    # --- Its walls, floor and ceiling ---------------------------------------------------

    def finish(self, joists=True, skirt=True, sides=None, ceiling=True, wainscot=0.78):
        """Draws the room: linings, wainscot, skirting, the cases of its
        doorways and windows, the floor, and the ceiling with its joists, or
        the roof's boards and rafters."""
        b, m, look = self.inside.b, self.inside.m, self.look
        frames = dict(zip(SIDES, side_frames(self.x0, self.y0, self.x1, self.y1)))
        with b.deco():
            for side in sides or self.sides:
                fm, length = frames[side]
                self._line(m @ fm, length, self._local(side), skirt, wainscot if look["panel"] else 0.0, side)
            for r in _less(self.box, self.holes):
                b.face(m, [(r[0], r[1], self.z), (r[2], r[1], self.z), (r[2], r[3], self.z), (r[0], r[3], self.z)], self.floor, (0, 0, 1))
            if self.roof:
                self._under_roof()
            elif ceiling:
                for r in _less(self.box, self.wells):
                    # (The sliver between a stair's hole and the wall beside it
                    # is painted as the wall: it would be a pale line down the
                    # stairwell.)
                    sliver = min(r[2] - r[0], r[3] - r[1]) < 0.06
                    b.face(m, [(r[0], r[1], self.top), (r[2], r[1], self.top), (r[2], r[3], self.top), (r[0], r[3], self.top)],
                           look["wall"] if sliver else self._boards(), (0, 0, -1))
                if joists:
                    self._joists()

    def open_to_roof(self, ridge, foot, tan):
        """Leaves the room open to the roof: its ridge along "x" or "y" over
        the room's middle, its underside `foot` high at the walls it falls to
        and rising `tan` a metre from them."""
        self.roof = (ridge, foot, tan)
        half = (self.wide if ridge == "y" else self.deep) / 2
        self.peak = foot + half * tan
        self.top = max(foot + half * tan * 0.42, self.z + 2.75)     # the collars, which lamps hang from
        self.low = max(0.0, (self.z + 2.04 - foot) / tan)

    def over(self, x, y):
        """How high the ceiling or the roof is over the floor there."""
        if not self.roof:
            return self.top - self.z
        ridge, foot, tan = self.roof
        u = min(x - self.x0, self.x1 - x) if ridge == "y" else min(y - self.y0, self.y1 - y)
        return foot + max(0.0, u) * tan - self.z

    def _walkable(self, x, y):
        """Whether a body's middle keeps off the walls there, and off the low
        part of a roof."""
        dx, dy = min(x - self.x0, self.x1 - x), min(y - self.y0, self.y1 - y)
        if self.low:
            if self.roof[0] == "y":
                dx -= self.low
            else:
                dy -= self.low
        return min(dx, dy) >= BODY - 0.05

    def alcove(self, mid, w, front, eave):
        """Opens the room into a dormer of town_kit's in its front slope: its
        middle, its outer width, the outer face of its window's wall, the eave
        it stands at."""
        lo, hi, y0 = mid - w / 2 + 0.12 + LINING, mid + w / 2 - 0.12 - LINING, front + 0.12 + LINING
        head = eave + k.DORMER_HEAD
        _, foot, tan = self.roof
        self.alcoves.append((lo, hi, head))
        self.gaps["front"].append(Gap(lo, hi, 0.0, foot - self.z, "alcove"))
        a = Room(self.inside, "alcove", lo, y0, hi, self.y0, self.z, head, self.look, self.floor)
        a.gap("front", mid - 0.49, mid + 0.49, eave + 0.72 - self.z, eave + 1.82 - self.z, "window", 0.12 + LINING - k.recess(0.12))
        a.finish(joists=False, sides=("front",), wainscot=0.0)
        b, m, back = self.inside.b, self.inside.m, self.y0 + (head - foot) / tan
        for x, way in ((lo, 1), (hi, -1)):
            b.face(m, [(x, y0, self.z), (x, self.y0, self.z), (x, self.y0, foot), (x, back, head), (x, y0, head)], self.look["wall"], (way, 0, 0))
        b.face(m, [(lo, self.y0, head), (hi, self.y0, head), (hi, back, head), (lo, back, head)], self._boards(), (0, 0, -1))
        return a

    def _boards(self):
        return "limewash" if self.look["wall"] != "boards_grey" else "boards_grey"

    def _roofline(self, side, length):
        """How high a wall's lining goes, along it, and where that turns."""
        if not self.roof:
            return (lambda x: self.top), []
        ridge, foot, tan = self.roof
        if (side in ("front", "back")) != (ridge == "y"):
            return (lambda x: foot), []
        return (lambda x: foot + min(x, length - x) * tan), [length / 2]

    def _under_roof(self):
        """The roof from inside: boards between the rafters, a ridge beam,
        collars from slope to slope."""
        b, m, look = self.inside.b, self.inside.m, self.look
        ridge, foot, tan = self.roof
        along_y = ridge == "y"
        (u0, u1), (v0, v1) = ((self.x0, self.x1), (self.y0, self.y1)) if along_y else ((self.y0, self.y1), (self.x0, self.x1))
        mid = (u0 + u1) / 2

        def p(u, v, z):
            return (u, v, z) if along_y else (v, u, z)

        boards = self._boards()
        for u in (u0, u1):
            way = p(mid - u, 0, -1.0 / tan * abs(mid - u))
            v = v0
            for (lo, hi, head) in sorted(self.alcoves if u == u0 else ()) + [(v1, None, None)]:
                b.face(m, [p(u, v, foot), p(u, lo, foot), p(mid, lo, self.peak), p(mid, v, self.peak)], boards, way)
                if hi is not None:
                    a = u + (head - foot) / tan
                    b.face(m, [p(a, lo, head), p(a, hi, head), p(mid, hi, self.peak), p(mid, lo, self.peak)], boards, way)
                    v = hi
        n = max(2, round((v1 - v0) / 0.95))
        # Square to the slope, half a rafter's depth under the boards.
        lean = math.atan(tan)
        off = Vector(p(math.sin(lean), 0, 0)), math.cos(lean)
        stacks = [e for s in self.stood if s.name == "stack" for e in ((s.rect[1], s.rect[3]) if along_y else (s.rect[0], s.rect[2]))]
        for i in range(n):
            v = v0 + (v1 - v0) * (i + 0.5) / n
            # (No side of a rafter or a collar in the plane of a chimney's.)
            while any(abs(v + side - e) < 0.016 for e in stacks for side in (-0.0425, 0.0425, 0.025, 0.155)):
                v += 0.02
            for u, s in ((u0, 1), (u1, -1)):
                a, c = Vector(p(u, v, foot)), Vector(p(mid, v, self.peak))
                for (lo, hi, head) in self.alcoves if u == u0 else ():
                    if lo - 0.06 < v < hi + 0.06:       # stopped at the dormer's head
                        a = Vector(p(u + (head - foot) / tan, v, head))
                shift = off[0] * (s * 0.045) - Vector((0, 0, off[1] * 0.045))
                b.beam(m, a + shift, c + shift, 0.085, 0.11, look["beam"], ends=False) if along_y else _beam_x(b, m, a + shift, c + shift, 0.085, 0.11, look["beam"])
            if i % 2 == 1 or n < 4:
                reach = (self.top - foot) / tan
                a, c = p(u0 + reach - 0.05, v + 0.09, self.top), p(u1 - reach + 0.05, v + 0.09, self.top)
                b.beam(m, a, c, 0.13, 0.08, look["beam"]) if along_y else _beam_x(b, m, a, c, 0.13, 0.08, look["beam"])
        box = (mid - 0.07, mid + 0.07, v0 - 0.008, v1 + 0.008) if along_y else (v0 - 0.008, v1 + 0.008, mid - 0.07, mid + 0.07)
        # (Drawn whole: it is what hides where the rafters cross.)
        b.box(m, *box, self.peak - 0.24, self.peak - 0.02, look["beam"])

    @property
    def box(self):
        return (self.x0, self.y0, self.x1, self.y1)

    def _local(self, side):
        """A side's gaps along its own frame (side_frames goes round the room
        anticlockwise)."""
        out = []
        for g in sorted(self.gaps[side], key=lambda g: g.lo):
            if side == "front":
                lo, hi = g.lo - self.x0, g.hi - self.x0
            elif side == "right":
                lo, hi = g.lo - self.y0, g.hi - self.y0
            elif side == "back":
                lo, hi = self.x1 - g.hi, self.x1 - g.lo
            else:
                lo, hi = self.y1 - g.hi, self.y1 - g.lo
            out.append((lo, hi, g))
        return sorted(out, key=lambda e: e[0])

    def _line(self, fm, length, gaps, skirt, panel, side):
        b, look, z = self.inside.b, self.look, self.z
        line, turns = self._roofline(side, length)
        # The lining, in upright strips from edge to edge of whatever is cut
        # out of it, each from the floor to the roof but for its openings.
        arcs = {}
        cuts = {0.0, length, *turns}
        for (lo, hi, g) in gaps:
            cuts |= {lo, hi}
            if g.arch:
                arcs[g] = k.Opening((lo + hi) / 2, hi - lo, g.sill, g.head, arch=True).outline(z)[1:-1]
                cuts |= {ax for ax, _ in arcs[g]}

        def head(g, x):
            if not g.arch:
                return z + g.head
            for (ax, az), (cx, cz) in zip(arcs[g], arcs[g][1:]):
                if ax - 1e-6 <= x <= cx + 1e-6:
                    return az + (cz - az) * (x - ax) / max(1e-6, cx - ax)
            return z + g.head - g.lo

        def sheet(xa, xb, a0, b0, a1, b1):
            if max(a1 - a0, b1 - b0) > 1e-3:
                b.face(fm, [(xa, 0, a0), (xb, 0, b0), (xb, 0, max(b0, b1)), (xa, 0, max(a0, a1))], look["wall"], (0, -1, 0))

        cuts = sorted(cuts)
        for xa, xb in zip(cuts, cuts[1:]):
            if xb - xa < 1e-3:
                continue
            a, c = z, z
            for (lo, hi, g) in sorted((e for e in gaps if e[0] - 1e-6 <= (xa + xb) / 2 <= e[1] + 1e-6), key=lambda e: e[2].sill):
                sheet(xa, xb, a, c, z + g.sill, z + g.sill)
                a, c = head(g, xa), head(g, xb)
            sheet(xa, xb, a, c, line(xa), line(xb))
        for (lo, hi, g) in gaps:
            if g.kind != "alcove":
                self._case(fm, lo, hi, g)
        # The skirting runs on under the windows, and the wainscot too where
        # they are high enough.
        for reach, draw in ((0.05, "skirting"), (panel + 0.03, "wainscot")):
            if not (skirt if draw == "skirting" else panel):
                continue
            x = 0.0
            # (Short of an opening by the width of its case; of one with none by
            # a hair, or its end would lie in the wall that turns away there.)
            for (lo, hi, case) in [(lo, hi, 0.012 if g.kind == "alcove" else 0.09) for (lo, hi, g) in gaps if g.sill < reach] + [(length, None, 0.0)]:
                end = lo - case
                if draw == "wainscot" and end - x > 0.1:
                    self._panel(fm, x, end, z, z + panel, look["panel"], look["wood"])
                elif draw == "skirting" and end - x > 0.05:
                    b.sweep(fm, [(x, 0.0, z), (end, 0.0, z)], [(0.0, 0.0), (0.018, 0.0), (0.018, 0.1), (0.009, 0.125), (0.0, 0.125)], look["wood"])
                if hi is not None:
                    x = hi + case
        # Where the wall turns away into a room beside it with no wall between,
        # a post at the corner, which both their wainscots end in.
        for (lo, hi, g) in gaps:
            if panel and g.kind == "alcove" and not g.arch:
                for x, out in ((lo, 0.07), (hi, -0.07)):
                    if 0.05 < x < length - 0.05:
                        b.box(fm, min(x + out, x - out / 5), max(x + out, x - out / 5), -0.058, 0.012, z, z + panel + 0.024, look["wood"], hide="z0")

    def _case(self, fm, lo, hi, g):
        """The boards round an opening, and those that line its reveal."""
        b, z, wood = self.inside.b, self.z, self.look["wood"]
        zs, zh = z + g.sill, z + g.head
        w, out = 0.085, -0.024
        if g.arch:
            # Its reveal alone, following the arch.
            # (A hair inside the wall's own cut, whose planes it would share.)
            pts = k.Opening((lo + hi) / 2, hi - lo - 0.026, g.sill + 0.013, g.head - 0.013, arch=True).outline(z)
            mid = Vector(((lo + hi) / 2, 0, (zs + zh) / 2))
            for (ax, az), (cx, cz) in zip(pts, pts[1:] + pts[:1]):
                c = Vector(((ax + cx) / 2, 0, (az + cz) / 2))
                b.face(fm, [(ax, 0, az), (cx, 0, cz), (cx, g.deep, cz), (ax, g.deep, az)], self.look["wall"], mid - c)
            return
        foot = zs if g.kind == "window" else z
        # (Every board's back is sunk in the wall, its edge a centimetre over
        # the opening's.)
        for (xa, xb) in ((lo - w, lo + 0.0095), (hi - 0.0095, hi + w)):
            b.box(fm, xa, xb, out, 0.03, foot, zh, wood, hide="y1 z0 z1")
        b.box(fm, lo - w - 0.02, hi + w + 0.02, out - 0.012, 0.03, zh - 0.0095, zh + w + 0.02, wood, hide="y1")
        if g.kind != "window":
            return
        # (The reveal's boards stop short of the pane, or their ends would lie
        # in it.)
        deep = g.deep - 0.012
        b.box(fm, lo - w - 0.03, hi + w + 0.03, -0.12, 0.012, zs - 0.035, zs + 0.0135, wood, hide="y1")     # the sill board
        b.box(fm, lo + 0.0005, hi - 0.0005, 0.012, deep, zs - 0.035, zs + 0.0135, wood, hide="x0 x1 y0 y1 z0")
        if not self.look["panel"]:
            b.box(fm, lo - w, hi + w, out, 0.03, zs - 0.11, zs - 0.035, wood, hide="y1 z1")
        for (xa, xb, seen) in ((lo - 0.002, lo + 0.014, "x0"), (hi - 0.014, hi + 0.002, "x1")):
            b.box(fm, xa, xb, 0.029, deep, zs + 0.0135, zh - 0.014, wood, hide="y0 y1 z0 z1 " + seen)
        b.box(fm, lo - 0.002, hi + 0.002, 0.029, deep, zh - 0.014, zh + 0.002, wood, hide="x0 x1 y0 y1 z1")

    def _panel(self, fm, x0, x1, z0, z1, mat, wood):
        """A wainscot of sunk panels between stiles, a rail along its top."""
        b = self.inside.b
        if x1 - x0 < 0.1:
            return
        n = max(1, round((x1 - x0) / 0.55))
        b.face(fm, [(x0, -0.012, z0), (x1, -0.012, z0), (x1, -0.012, z1), (x0, -0.012, z1)], mat, (0, -1, 0))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            b.box(fm, max(x0, x - 0.04), min(x1, x + 0.04), -0.026, 0.03, z0 + 0.05, z1 - 0.04, mat, hide="y1 z0 z1")
        b.box(fm, x0, x1, -0.036, 0.018, z1 - 0.1, z1 - 0.012, mat, hide="y1 z1 x0 x1")
        b.sweep(fm, [(x0, 0.0, z1), (x1, 0.0, z1)], [(0.0, -0.03), (0.034, -0.03), (0.046, -0.008), (0.046, 0.012), (0.0, 0.012)], wood)

    def _joists(self):
        """Beams across the shorter way, clear of the stairs."""
        b, m, mat, top = self.inside.b, self.inside.m, self.look["beam"], self.top
        along = self.wide >= self.deep     # they run along y, side by side in x
        u0, u1 = (self.x0, self.x1) if along else (self.y0, self.y1)
        n = max(1, round((u1 - u0) / 0.85))
        for i in range(n):
            u = u0 + (u1 - u0) * (i + 0.5) / n
            ends = [(self.y0, self.y1) if along else (self.x0, self.x1)]
            for (hx0, hy0, hx1, hy1) in self.wells:
                (a, c, e, f) = (hx0, hx1, hy0, hy1) if along else (hy0, hy1, hx0, hx1)
                if a - 0.09 < u < c + 0.09:
                    ends = [p for (lo, hi) in ends for p in ((lo, min(hi, e)), (max(lo, f), hi)) if p[1] - p[0] > 0.1]
            for (lo, hi) in ends:
                box = (u - 0.055, u + 0.055, lo - 0.008, hi + 0.008) if along else (lo - 0.008, hi + 0.008, u - 0.055, u + 0.055)
                b.box(m, *box, top - 0.13, top + 0.01, mat, hide="z1 y0 y1" if along else "z1 x0 x1")

    # --- Standing things in it --------------------------------------------------------------

    def _drapes(self):
        """Where curtains hang at the windows, and how low they come."""
        for side in SIDES:
            for g in self.gaps[side]:
                if g.kind == "window" and not g.arch and g.hi - g.lo < 2.0:
                    a, c = self.spot_at(side, g.lo - 0.33, 0.0), self.spot_at(side, g.hi + 0.33, 0.145)
                    yield (min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1])), g.head - 1.48

    def free(self, rect, top, reach=None, on_keep=False):
        """Whether a thing of this height may stand on `rect`."""
        if rect[0] < self.x0 - 0.004 or rect[1] < self.y0 - 0.004 or rect[2] > self.x1 + 0.004 or rect[3] > self.y1 + 0.004:
            return False
        if any(not _apart(rect, h) for h in self.holes):
            return False
        if self.roof and min(self.over(x, y) for x in (rect[0], rect[2]) for y in (rect[1], rect[3])) < top + 0.08:
            return False
        if not on_keep and any(not _apart(rect, q) for q in self.keep):
            return False
        if any(not _apart(rect, s.rect) for s in self.stood) or any(not _apart(rect, q) for q, _ in self.reach):
            return False
        if any(top > low and not _apart(rect, q) for (q, low) in self._drapes()):
            return False
        return reach is None or all(_apart(reach, s.rect) for s in self.stood)

    def joined(self, rect=None, top=1.0):
        """Whether a body still walks between all of the room's doorways and
        stairs with a thing on `rect` too, and from them to most of the free
        ground there is."""
        seen, ok, _ = self._walked(rect, top)
        return seen is not None and len(seen) >= 0.75 * sum(ok)

    def _walked(self, rect=None, top=1.0):
        """The cells of the room's ground a body comes to from its doorways and
        stairs with a thing on `rect` too, all those that are free, and the
        cells to a side. No cells when one doorway is cut off from another."""
        blocks = [s.rect for s in self.stood if s.top > 0.5] + list(self.holes)
        if rect is not None and top > 0.5:
            blocks.append(rect)
        step = 0.1
        nx, ny = int(self.wide / step) + 1, int(self.deep / step) + 1
        ok = bytearray(nx * ny)
        for j in range(ny):
            y = self.y0 + j * step
            for i in range(nx):
                x = self.x0 + i * step
                if not self._walkable(x, y) and not self._in_way(x, y):
                    continue
                for r in blocks:
                    dx, dy = max(r[0] - x, 0.0, x - r[2]), max(r[1] - y, 0.0, y - r[3])
                    if dx * dx + dy * dy < BODY * BODY:
                        break
                else:
                    ok[j * nx + i] = 1

        def cell(p):
            i, j = round((p[0] - self.x0) / step), round((p[1] - self.y0) / step)
            best = None
            for dj in range(-3, 4):
                for di in range(-3, 4):
                    a, c = i + di, j + dj
                    if 0 <= a < nx and 0 <= c < ny and ok[c * nx + a] and (best is None or di * di + dj * dj < best[0]):
                        best = (di * di + dj * dj, c * nx + a)
            return best[1] if best else None

        cells = [cell(p) for p in self.posts]
        if not cells:
            return {i for i in range(nx * ny) if ok[i]}, ok, nx
        if None in cells:
            return None, ok, nx
        seen, stack = {cells[0]}, [cells[0]]
        while stack:
            c = stack.pop()
            i = c % nx
            for n in ((c - 1) if i > 0 else -1, (c + 1) if i < nx - 1 else -1, c - nx, c + nx):
                if 0 <= n < nx * ny and ok[n] and n not in seen:
                    seen.add(n)
                    stack.append(n)
        return (seen if all(c in seen for c in cells) else None), ok, nx

    def _in_way(self, x, y):
        """Whether a point near a wall is in front of a doorway in it."""
        for side in SIDES:
            for g in self.gaps[side]:
                if g.sill > 0.05:
                    continue
                u, near = (x, min(y - self.y0, self.y1 - y)) if side in ("front", "back") else (y, min(x - self.x0, self.x1 - x))
                at_it = {"front": y - self.y0, "back": self.y1 - y, "left": x - self.x0, "right": self.x1 - x}[side]
                if at_it < BODY and at_it <= near + 1e-6 and g.lo + BODY - 0.05 <= u <= g.hi - BODY + 0.05:
                    return True
        return False

    def stand(self, name, x, y, yaw, side=None, rect=None, reach=None, wide=1.0):
        w, d, _ = size_of(name)
        s = Stood(name, x, y, yaw, side, rect or self._ground(name, x, y, yaw), tall_of(name))
        self.stood.append(s)
        if reach:
            self.reach.append((reach, s))
        self.inside.put(name, x, y, self.z, yaw, wide)
        return s

    def _ground(self, name, x, y, yaw):
        """The rectangle a piece stands on (square to the room)."""
        w, d, _ = size_of(name)
        wall = name not in ASTRA and fk.PIECES[name].stands in ("wall", "hang")
        lo, hi = (-d, 0.0) if wall else (-d / 2, d / 2)
        m = Matrix.Rotation(math.radians(yaw), 3, "Z")
        pts = [m @ Vector((px, py, 0)) for px in (-w / 2, w / 2) for py in (lo, hi)]
        return (x + min(p.x for p in pts), y + min(p.y for p in pts), x + max(p.x for p in pts), y + max(p.y for p in pts))

    def wall(self, name, corner=0.0, window=0.0, near=None, facing=None, sides=SIDES, loose=0.0, far=None):
        """Stands a piece with its back to a wall, where it likes best:
        `corner` draws it into one, `window` under one, `near` a point towards
        it, `far` away from one, `facing` before the point it looks at. None
        when it fits nowhere."""
        w, d, _ = size_of(name)
        tall = tall_of(name)
        want = REACH.get(name, 0.0)
        # A free piece (a barrel) has its middle, not its back, at its place.
        back = 0.0 if name not in ASTRA and fk.PIECES[name].stands == "wall" else d / 2
        best = []
        for side in sides:
            lo, hi = self.span(side)
            u0, u1 = lo + w / 2 + self.off + 0.012, hi - w / 2 - self.off - 0.012
            if u1 < u0:
                continue
            n = max(1, int((u1 - u0) / 0.12))
            for i in range(n + 1):
                u = u0 + (u1 - u0) * i / n
                bad = curtain = False
                under = 0.0
                for g in self.gaps[side]:
                    # (A window's curtains hang a little beyond it.)
                    by = 0.36 if g.kind == "window" else 0.1
                    if g.hi + by > u - w / 2 and g.lo - by < u + w / 2:
                        if g.kind != "window" or tall > g.sill - 0.045:
                            bad = True
                            break
                        curtain = True
                        under = max(under, 1.0 - abs((g.lo + g.hi) / 2 - u))
                if bad:
                    continue
                # (Under a window it leaves room for the curtain behind it.)
                gap = max(self.off, 0.15 if curtain else 0.0)
                x, y = self.spot_at(side, u, gap + back)
                rect = self._ground(name, x, y, self.YAW[side])
                reach = None
                if want:
                    a, c = self.spot_at(side, u - w * 0.4, gap + d), self.spot_at(side, u + w * 0.4, gap + d + want)
                    reach = (min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1]))
                if not self.free(rect, tall, reach):
                    continue
                score = self.rng.random() * 0.3
                score += corner * max(0.0, 1.0 - min(u - u0, u1 - u) / 0.6)
                score += window * under
                mx, my = (rect[0] + rect[2]) / 2, (rect[1] + rect[3]) / 2
                if near:
                    score -= 0.6 * math.hypot(mx - near[0], my - near[1])
                if far:
                    score += 0.4 * math.hypot(mx - far[0], my - far[1])
                if facing:
                    fx, fy = self.spot_at(side, u, d + 1.0)
                    score -= 0.5 * math.hypot(fx - facing[0], fy - facing[1])
                best.append((score, side, u, x, y, rect, reach))
        best.sort(key=lambda e: -e[0])
        for (_, side, u, x, y, rect, reach) in best[:40]:
            if self.joined(rect, tall):
                return self.stand(name, x, y, self.YAW[side] + self.rng.uniform(-loose, loose), side, rect, reach)
        return None

    def middle(self, name, seats=None, count=0, near=None, turn=None):
        """Stands a piece out in the room, clear of the walls, with `count`
        seats drawn up to its long sides. None when it does not fit."""
        w, d, _ = size_of(name)
        tall = tall_of(name)
        sw, sd, _ = size_of(seats) if seats else (0, 0, 0)
        best = []
        for yaw in ((0.0, 90.0) if turn is None else (turn,)):
            hw, hd = (w / 2, d / 2) if yaw == 0.0 else (d / 2, w / 2)
            room = sd + 0.1 if seats else 0.0
            ew, ed = (hw, hd + room) if yaw == 0.0 else (hw + room, hd)
            x = self.x0 + ew + 0.05
            while x <= self.x1 - ew - 0.05:
                y = self.y0 + ed + 0.05
                while y <= self.y1 - ed - 0.05:
                    rect, whole = (x - hw, y - hd, x + hw, y + hd), (x - ew, y - ed, x + ew, y + ed)
                    if self.free(whole, tall):
                        # The most room all round it.
                        space = min([x - ew - self.x0, self.x1 - x - ew, y - ed - self.y0, self.y1 - y - ed, 1.0]
                                    + [max(s.rect[0] - whole[2], whole[0] - s.rect[2], s.rect[1] - whole[3], whole[1] - s.rect[3]) for s in self.stood])
                        score = space + self.rng.random() * 0.1
                        if near:
                            score -= 0.5 * math.hypot(x - near[0], y - near[1])
                        best.append((score, x, y, yaw, rect))
                    y += 0.15
                x += 0.15
        best.sort(key=lambda e: -e[0])
        for (_, x, y, yaw, rect) in best[:40]:
            if not self.joined(rect, tall):
                continue
            s = self.stand(name, x, y, yaw, None, rect)
            for i in range(count if seats else 0):
                self.draw_up(s, seats, i, count)
            return s
        return None

    def draw_up(self, table, seat, i, count):
        """One of `count` seats at a table: turn about on its two long sides,
        its front to the table."""
        w, d, _ = size_of(table.name)
        sw, sd, _ = size_of(seat)
        on = (count + 1) // 2 if i % 2 == 0 else count // 2
        j = i // 2
        u = (j + 0.5) / on * w - w / 2
        out = d / 2 + sd / 2 + (0.02 if sw > 1.0 else self.rng.uniform(0.0, 0.08))
        s = 1 if i % 2 == 0 else -1
        m = Matrix.Rotation(math.radians(table.yaw), 3, "Z")
        p = m @ Vector((u, s * out, 0))
        # A chair faces -y: on the table's back side (+y) it looks at the table.
        yaw = table.yaw + (0.0 if s > 0 else 180.0) + (self.rng.uniform(-9, 9) if sw < 1.0 else 0.0)
        x, y = table.x + p.x, table.y + p.y
        rect = self._ground(seat, x, y, table.yaw)
        if self.free(rect, tall_of(seat)) and self.joined(rect, tall_of(seat)):
            self.stand(seat, x, y, yaw, None, rect)

    def beside(self, other, name, end=None, gap=0.06):
        """Stands a wall piece next to another on the same wall, at its near
        end or its far one."""
        w, d, _ = size_of(name)
        tall = tall_of(name)
        lo, hi = (other.rect[0], other.rect[2]) if other.side in ("front", "back") else (other.rect[1], other.rect[3])
        ends = [end] if end else self.rng.sample([-1, 1], 2)
        for e in ends:
            u = lo - gap - w / 2 if e < 0 else hi + gap + w / 2
            if any(g.hi + 0.1 > u - w / 2 and g.lo - 0.1 < u + w / 2 and (g.kind != "window" or tall > g.sill + 0.2) for g in self.gaps[other.side]):
                continue
            x, y = self.spot_at(other.side, u, self.off)
            rect = self._ground(name, x, y, self.YAW[other.side])
            if self.free(rect, tall) and self.joined(rect, tall):
                return self.stand(name, x, y, self.YAW[other.side], other.side, rect)
        return None

    def before(self, other, name, gap=0.12, slip=0.0):
        """Stands a free piece in front of a wall piece, facing it (a chair at
        a desk). It may stand on the ground kept for that piece."""
        w, d, _ = size_of(name)
        mid = (other.rect[0] + other.rect[2]) / 2 if other.side in ("front", "back") else (other.rect[1] + other.rect[3]) / 2
        x, y = self.spot_at(other.side, mid + slip, self.off + size_of(other.name)[1] + gap + d / 2 - 0.1)
        rect = self._ground(name, x, y, self.YAW[other.side])
        mine = [r for r in self.reach if r[1] is other]
        for r in mine:
            self.reach.remove(r)
        ok = self.free(rect, tall_of(name)) and self.joined(rect, tall_of(name))
        self.reach += mine
        if ok:
            return self.stand(name, x, y, self.YAW[other.side] + 180.0 + self.rng.uniform(-8, 8), None, rect)
        return None

    # --- What takes no ground ------------------------------------------------------------------

    def rug(self, name, x=None, y=None, yaw=None):
        """Lays a rug, in the middle of the room unless told where."""
        w, d, _ = size_of(name)
        x, y = (self.mid[0] if x is None else x), (self.mid[1] if y is None else y)
        if yaw is None:
            yaw = 90.0 if (self.wide > self.deep) == (d > w) else 0.0
        hw, hd = (w / 2, d / 2) if yaw % 180 == 0 else (d / 2, w / 2)
        x = min(max(x, self.x0 + hw + 0.1), self.x1 - hw - 0.1)
        y = min(max(y, self.y0 + hd + 0.1), self.y1 - hd - 0.1)
        rect = (x - hw, y - hd, x + hw, y + hd)
        if 2 * hw > self.wide - 0.2 or 2 * hd > self.deep - 0.2 or any(not _apart(rect, h) for h in self.holes):
            return False
        self.inside.put(name, x, y, self.z, yaw)
        return True

    def hang(self, name, near=None, sides=SIDES, over=None):
        """Hangs a piece on a wall, over the low furniture and clear of the
        tall."""
        w = size_of(name)[0]
        low = {"wall_shelf": 1.2, "sconce": 1.5}.get(name, 0.95 if name.startswith("tapestry") or name.startswith("picture_banner") else 1.3)
        best = []
        for side in sides:
            lo, hi = self.span(side)
            n = max(1, int((hi - lo - w) / 0.15))
            if hi - lo < w + 0.2:
                continue
            for i in range(n + 1):
                u = lo + w / 2 + 0.08 + (hi - lo - w - 0.16) * i / n
                a, c = u - w / 2 - 0.05, u + w / 2 + 0.05
                if any(g.hi + 0.12 > a and g.lo - 0.12 < c for g in self.gaps[side]) or any(p[1] > a and p[0] < c for p in self.hung[side]):
                    continue
                if self.roof and min(self.over(*self.spot_at(side, q, 0.0)) for q in (a, c)) < 2.4:
                    continue
                deep = [self.spot_at(side, a, 0.0), self.spot_at(side, c, 0.35)]
                rect = (min(p[0] for p in deep), min(p[1] for p in deep), max(p[0] for p in deep), max(p[1] for p in deep))
                if any(s.top > low and not _apart(rect, s.rect) for s in self.stood) or any(not _apart(rect, h) for h in self.holes):
                    continue
                score = self.rng.random() * 0.8 + min(u - lo, hi - u) * 0.3
                if near:
                    px, py = self.spot_at(side, u, 0.0)
                    score -= math.hypot(px - near[0], py - near[1])
                best.append((score, side, u, a, c))
        if not best:
            return None
        _, side, u, a, c = max(best)
        self.hung[side].append((a, c))
        x, y = self.spot_at(side, u, 0.002)
        self.inside.put(name, x, y, self.z, self.YAW[side])
        return side, u

    def curtains(self, name=None):
        """Curtains at every window."""
        for side in SIDES:
            for g in self.gaps[side]:
                if g.kind == "window" and not g.arch and g.hi - g.lo < 2.0:
                    x, y = self.spot_at(side, (g.lo + g.hi) / 2, 0.028)
                    self.inside.put(name or self.look["curtain"], x, y, self.z + g.head, self.YAW[side], (g.hi - g.lo + 0.62) / 1.7)

    def light(self, name="lantern", x=None, y=None):
        """Hangs a light from the ceiling (on a cord from a collar, under a
        roof), in the middle unless told where."""
        x, y = (self.mid[0] if x is None else x), (self.mid[1] if y is None else y)
        for (hx0, hy0, hx1, hy1) in self.wells:
            if hx0 - 0.3 < x < hx1 + 0.3 and hy0 - 0.3 < y < hy1 + 0.3:
                # Not down the stairs: off to the wider side of them.
                x = (self.x0 + hx0) / 2 if hx0 - self.x0 > self.x1 - hx1 else (self.x1 + hx1) / 2
        z = self.top
        great = name == "wheel_light"
        if great and z - self.z < 3.3:
            name, great = "lantern", False
        if self.roof and z - self.z > 3.0:
            z = min(z, self.z + (4.3 if great else 2.85))
            with self.inside.b.deco():
                self.inside.b.cbox(self.inside.m, x, y, z, 0.012, 0.012, self.top - z, "iron")
        self.inside.put(name, x, y, z, self.rng.uniform(0, 90))

    def pick(self, *names):
        return self.rng.choice(names)

    def some(self, chance):
        return self.rng.random() < chance

    def spot(self, what=None):
        """Names a point a body must come to: the free ground nearest the
        room's middle that its doorways are joined to."""
        best = None
        seen, _, nx = self._walked()
        for i in range(1, int(self.wide / 0.2)):
            for j in range(1, int(self.deep / 0.2)):
                x, y = self.x0 + i * 0.2, self.y0 + j * 0.2
                if seen is not None and 2 * j * nx + 2 * i not in seen:
                    continue
                if min(x - self.x0, self.x1 - x, y - self.y0, self.y1 - y) < 0.5 or not self._walkable(x, y):
                    continue
                blocks = [s.rect for s in self.stood] + list(self.holes)
                gap = min([math.hypot(max(r[0] - x, 0.0, x - r[2]), max(r[1] - y, 0.0, y - r[3])) for r in blocks] + [9.0])
                if gap < 0.46:
                    continue
                d = math.hypot(x - self.mid[0], y - self.mid[1])
                if best is None or d < best[0]:
                    best = (d, x, y)
        x, y = (best[1], best[2]) if best else self.posts[0]
        self.inside.spot(what or self.kind, x, y, self.z)


def _beam_x(b, m, a, c, w, d, mat):
    """A beam that lies in a plane across x (town_kit's own keeps its sides
    square to y)."""
    turn = Matrix.Rotation(math.pi / 2, 4, "Z")
    b.beam(m @ turn.inverted(), turn @ Vector(a), turn @ Vector(c), w, d, mat, ends=False)


def _less(rect, holes):
    """A rectangle with holes cut out of it, as rectangles."""
    out = [rect]
    for (hx0, hy0, hx1, hy1) in holes:
        rest = []
        for (x0, y0, x1, y1) in out:
            a, c, e, f = max(x0, hx0), max(y0, hy0), min(x1, hx1), min(y1, hy1)
            if e <= a or f <= c:
                rest.append((x0, y0, x1, y1))
                continue
            for r in ((x0, y0, x1, c), (x0, f, x1, y1), (x0, c, a, f), (e, c, x1, f)):
                if r[2] - r[0] > 1e-3 and r[3] - r[1] > 1e-3:
                    rest.append(r)
        out = rest
    return out
