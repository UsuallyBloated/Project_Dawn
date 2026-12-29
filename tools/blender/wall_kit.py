# Coldrun's walls: the town wall and its walk, the towers and gatehouses along
# it, the harbour light, the keep. All of it is walked. A stone stair goes up
# inside every tower and every gatehouse, through its rooms to the wall-walk
# and on to the top, and the walk runs on from one to the next.
#
# A round tower is a Ring (a wall of mitred blocks, cut for its doors and
# loops) with a round room at each of its doors' levels and a flight of steps
# growing out of the wall from room to room. `_plan` finds where each flight
# may begin, so that no flight, landing or door is in another's way: give a
# tower other doors and its stairs move by themselves. A gatehouse has square
# rooms with a round front in two towers, a stone newel stair behind them, and
# the way through between.
#
# Heights are over the ground a piece stands on. A wall's walk is WALK over
# its terrace, and a floor indoors UP over the walk or the ground at its door
# (the door's sill). What a body needs of a stair, a door and a floor is in
# stair_kit.py and town_kit.py; walk_check.py walks all of it.

import math
import random

from mathutils import Matrix, Vector

import furniture_kit as fk
import harbour_kit as h
import interior_kit as ik
import room_kit
import stair_kit as st
import town_kit as k
from interior_kit import LINING, SLAB, Room, Window, doors_between, let_in, openings
from town_kit import Opening, frame, side_frames

WALK = 8.0          # a wall's walk over its terrace
THICK = 2.2         # a wall
BREAST = 0.45       # its breastwork, on the field's side
REAR = 0.35         # its parapet, on the town's
MIDDLE = (THICK - REAR + BREAST) / 2    # from its outer face to the middle of the walk
BREAST_HIGH = 0.92
MERLON_HIGH = 1.92
SINK = 0.02         # a door's sill under the walk outside it: no two tops in one plane
UP = k.SILL - SINK  # a floor over the walk or the ground at its door
DOOR = 1.1
HEAD = 2.42         # a door's head over its sill
STONE = "ashlar_old"
IRON_RAIL = [(-0.022, -0.012), (0.022, -0.012), (0.026, 0.004), (0.014, 0.018), (-0.014, 0.018), (-0.026, 0.004)]
IRON_BAR = [(-0.009, -0.009), (0.009, -0.009), (0.009, 0.009), (-0.009, 0.009)]
TURN = 2 * math.pi
G_THICK = 0.55      # a gate tower's wall
G_HALF = 1.35       # from the middle of its rooms to their sides
G_WIDE = 2 * (G_HALF + G_THICK)


def _on(t, r, z=0.0):
    return Vector((r * math.cos(t), r * math.sin(t), z))


# --- A round wall ----------------------------------------------------------------------

class Ring:
    """A round tower's wall: `sides` flat faces about a middle, its outer
    corners `r` from it and its inner ones `thick` nearer, the middle of face 0
    looking the way `first` (degrees; the frame's x is 0). `faces` are those
    that are there (half of them for a round front)."""

    def __init__(self, m, r, thick, sides=12, first=0.0, faces=None, at=(0.0, 0.0)):
        self.m = m @ Matrix.Translation((at[0], at[1], 0.0))
        self.r, self.thick, self.sides = r, thick, sides
        self.half = math.pi / sides
        self.first = math.radians(first)
        self.faces = list(range(sides) if faces is None else faces)
        self.apothem = r * math.cos(self.half)
        self.wide = 2 * r * math.sin(self.half)     # a face, corner to corner
        self.deep = thick * math.cos(self.half)     # through it
        self.lean = thick * math.sin(self.half)     # how much further in its inner corners are

    def mid(self, i):
        return self.first + 2 * self.half * i

    def frame(self, i):
        """Face i's side frame: x along it, y out of it, its outside at y = 0."""
        a = self.mid(i)
        return self.m @ frame(_on(a - self.half, self.r), (-math.sin(a), math.cos(a), 0), (math.cos(a), math.sin(a), 0))

    def face_to(self, deg):
        """The face that looks that way."""
        i = round((math.radians(deg) - self.first) / (2 * self.half)) % self.sides
        off = (math.radians(deg) - self.mid(i) + math.pi) % TURN - math.pi
        assert abs(off) < 0.02 and i in self.faces, "no face looks %.0f degrees" % deg
        return i

    def block(self, b, i, z0, z1, mat, x0=None, x1=None, out=0.0):
        """A block of face i from corner to corner, or from or to the side of
        an opening in it, its foot `out` further out than its top."""
        fm, e, w = self.frame(i), self.lean, self.wide
        lo = (0.0, e) if x0 is None else (x0, x0)
        hi = (w, w - e) if x1 is None else (x1, x1)
        plan = [(lo[0], 0.0), (hi[0], 0.0), (hi[1], -self.deep), (lo[1], -self.deep)]
        dx, dy = out * math.sin(self.half), out * math.cos(self.half)
        low = [(plan[0][0] - dx, dy), (plan[1][0] + dx, dy), plan[2], plan[3]]
        b.hull([fm @ Vector((x, y, z1)) for x, y in plan] + [fm @ Vector((x, y, z0)) for x, y in low], mat)
        if b.opaque and b.insides:
            # Its second shadow, as in town_kit.py `wall`.
            within = [(a + (c - a) * part, -self.deep * part) for part in (0.15, 0.55) for a, c in (lo, hi)]
            b.shade([fm @ Vector((x, y, z)) for x, y in within for z in (z0, z1)], (0, 0))

    def wall(self, b, z0, z1, mat, cuts=None, foot=0.0, foot_top=0.0):
        """The wall from z0 to z1, cut round its openings `cuts` {face:
        [Opening]} (their sills and heads in the tower's own heights), its
        lowest part spread by `foot`, but where a way goes through it there."""
        with b.flags(opaque=True):
            for i in self.faces:
                ops = sorted((cuts or {}).get(i, ()), key=lambda o: o.sill)
                z = z0
                if foot and not any(o.sill < foot_top + 0.2 for o in ops):
                    self.block(b, i, z0, foot_top, mat, out=foot)
                    z = foot_top
                for o in ops:
                    if o.sill > z + 1e-3:
                        self.block(b, i, z, o.sill, mat)
                    self.block(b, i, o.sill, o.head, mat, x1=o.lo)
                    self.block(b, i, o.sill, o.head, mat, x0=o.hi)
                    k.dress_opening(b, self.frame(i), o, 0.0, self.deep, "dressed", "timber")
                    if o.kind == "arch":
                        self._loop_stones(b, i, o)
                    z = o.head
                if z1 > z + 1e-3:
                    self.block(b, i, z, z1, mat)

    def _loop_stones(self, b, i, o):
        """Dressed stones round an arrow loop, a cross slit cut in them."""
        fm = self.frame(i)
        with b.deco():
            for (x0, x1, z0, z1) in ((o.lo - 0.17, o.lo, o.sill, o.head), (o.hi, o.hi + 0.17, o.sill, o.head),
                                     (o.lo - 0.21, o.hi + 0.21, o.head, o.head + 0.16), (o.lo - 0.21, o.hi + 0.21, o.sill - 0.14, o.sill)):
                b.box(fm, x0, x1, 0.0, 0.05, z0, z1, "dressed")

    # --- Its inside ---------------------------------------------------------------

    def inner(self, off=LINING):
        """Its inner side `off` in from the stone: how far that is from the
        middle, and half as wide as a face of it is."""
        a = (self.r - self.thick) * math.cos(self.half) - off
        return a, a * math.tan(self.half)

    def reach(self, t, off=LINING):
        """How far from the middle that side is, the way `t` (radians)."""
        d = (t - self.first + self.half) % (2 * self.half) - self.half
        return self.inner(off)[0] / math.cos(d)

    def line(self, b, z0, z1, mat, cuts=None):
        """What is seen of the wall from inside, from z0 to z1, but for what
        is cut through it."""
        a, w = self.inner()
        y = a - self.apothem
        with b.deco():
            for i in self.faces:
                fm, x0, x1 = self.frame(i), self.wide / 2 - w, self.wide / 2 + w

                def sheet(xa, xb, za, zb):
                    if xb - xa > 1e-3 and zb - za > 1e-3:
                        b.face(fm, [(xa, y, za), (xb, y, za), (xb, y, zb), (xa, y, zb)], mat, (0, -1, 0))
                z = z0
                for o in sorted((o for o in (cuts or {}).get(i, ()) if o.head > z0 and o.sill < z1), key=lambda o: o.sill):
                    lo, hi = max(o.sill, z0), min(o.head, z1)
                    sheet(x0, x1, z, lo)
                    sheet(x0, o.lo, lo, hi)
                    sheet(o.hi, x1, lo, hi)
                    z = hi
                sheet(x0, x1, z, z1)

    def slices(self, hole=None):
        """The ground inside, cut from the middle at its corners and at the
        sides of `hole` (from, to; radians): [(from, to, in the hole)]."""
        corners = [self.mid(i) + s * self.half for i in self.faces for s in (-1, 1)]
        lo, hi = min(corners), max(corners)
        whole = hi - lo > TURN - 0.01
        cuts = set(round(c, 5) for c in corners)
        if hole:
            n = max(2, math.ceil((hole[1] - hole[0]) / math.radians(15)))
            for j in range(n + 1):
                a = hole[0] + (hole[1] - hole[0]) * j / n
                cuts.add(round(lo + (a - lo) % TURN, 5))
        cuts = sorted(cuts)
        out = []
        for a, c in zip(cuts, cuts[1:]):
            if c - a > 1e-3:
                out.append((a, c, bool(hole) and ((a + c) / 2 - hole[0]) % TURN < hole[1] - hole[0]))
        assert whole or not hole
        return out

    def level(self, b, z, mat, up=True, hole=None, well=0.0, off=LINING):
        """A floor's boards or a ceiling's: all of the inside but `hole`,
        where only the part within `well` of the middle is there."""
        with b.deco():
            for a, c, gone in self.slices(hole):
                ra, rc = (well, well) if gone else (self.reach(a, off), self.reach(c, off))
                if ra > 0.01:
                    b.face(self.m, [(0, 0, z), _on(a, ra, z), _on(c, rc, z)], mat, (0, 0, 1 if up else -1))

    def slab(self, b, z, thick, hole=None, well=0.0, far=None, standable=True):
        """The floor's solids, their tops at z, in under the wall."""
        far = far or (self.r - self.thick + 0.1)
        run = []
        with b.ghost(standable=standable, camera=True, opaque=True):
            for a, c, gone in self.slices(hole) + [(None, None, True)]:
                if run and (gone or c - run[0][0] > math.radians(62) or a - run[-1][1] > 1e-3):
                    ts = [run[0][0] - 0.012] + [r[1] for r in run[:-1]] + [run[-1][1] + 0.012]
                    b.hull([self.m @ p for q in (z - thick, z) for p in [Vector((0, 0, q))] + [_on(t, far, q) for t in ts]], "deck")
                    run = []
                if not gone:
                    run.append((a, c))
            if hole and well:
                b.cylinder(self.m, well, well, z - thick, z, 12, "deck")


def _guard(b, m, pts, z, close=False):
    """An iron rail at a drop, along the points `pts` (x, y), standing on z."""
    pts = [Vector((x, y, z)) for x, y in pts]
    if close:
        pts.append(pts[0])
    b.sweep(m, [p + Vector((0, 0, st.RAIL)) for p in pts], IRON_RAIL, "iron", caps=not close)
    b.sweep(m, [p + Vector((0, 0, st.RAIL * 0.5)) for p in pts], IRON_BAR, "iron", caps=not close)
    with b.deco():
        for p, q in zip(pts, pts[1:]):
            n = max(1, math.ceil((q - p).length / 0.6))
            for i in range(n):
                c = p.lerp(q, i / n)
                b.cylinder(m, 0.016, 0.014, z - 0.01, z + st.RAIL, 5, "iron", cx=c.x, cy=c.y)
        if not close:
            b.cylinder(m, 0.016, 0.014, z - 0.01, z + st.RAIL, 5, "iron", cx=pts[-1].x, cy=pts[-1].y)
    with b.ghost():
        for p, q in zip(pts, pts[1:]):
            way = (q - p).normalized()
            side = Vector((-way.y, way.x, 0)) * 0.035
            b.hull([m @ (e + s + Vector((0, 0, u))) for e in (p - way * 0.02, q + way * 0.02) for s in (side, -side) for u in (0.0, st.RAIL + 0.02)], "iron")


# --- The stairs up a round tower ------------------------------------------------------------

def _treads(course, step):
    """A course's treads (stair_kit.tower_stair): [(from, to, height)], in
    degrees from its foot, and how far round it goes."""
    out, a, z = [], 0.0, 0.0
    for kind, amount in course:
        if kind == "up":
            n = st.risers(amount)
            for _ in range(n - 1):
                z += amount / n
                out.append((a, a + step, z))
                a += step
            z += amount / n
        else:
            out.append((a, a + amount, z))
            a += amount
    return out, a


class Flight:
    """A flight between two floors of a round tower: where it begins and which
    way it winds, the ground it takes where it is too low to walk under
    (`low`), the hole it needs in the floor it comes up through. `body` is how
    many degrees of the way round a body takes up."""

    def __init__(self, course, height, step, start, way, body):
        self.course, self.height, self.start, self.way = course, height, start, way
        treads, self.total = _treads(course, step)
        self.treads = [(self._span(a, c), z) for a, c, z in treads]
        self.low = self._span(0.0, max(c for a, c, z in treads if z < 2.46))
        self.gap = min(a for a, c, z in treads if z > height - 2.0 - DECK - 0.03)
        self.hole = self._span(self.gap - body, self.total)
        self.landing = self._span(self.total, self.total + 44.0)
        self.foot = self._span(-34.0, 0.0)

    def _span(self, a, c):
        return (self.start + a, self.start + c) if self.way > 0 else (self.start - c, self.start - a)

    def ground(self, deg):
        """The heights of its treads that lie the way `deg`."""
        return [z for (a, c), z in self.treads if _meet((a, c), (deg - 9, deg + 9))]


def _meet(p, q):
    """Whether two stretches of a round (degrees) overlap."""
    return any(p[0] < q[1] + t and q[0] + t < p[1] for t in range(-1440, 1441, 360))


def _door_span(deg):
    return (deg - 23.0, deg + 23.0)


def _plan(floors, stops, step, body):
    """The flights of a round tower with doors at `floors` [(height, [way of
    each door])]: nothing in the way of anything else. `stops` {floor: (height
    over it, way)} are doors a flight serves from a landing on its way.
    `step` is a tread's angle, `body` a body's."""

    def flights(n, way):
        height = floors[n + 1][0] - floors[n][0]
        if n not in stops:
            for start in range(0, 360, 5):
                yield Flight([("up", height)], height, step, float(start), way, body)
            return
        up, door = stops[n]
        first = (st.risers(up) - 1) * step
        for rest in (54, 64, 76, 90, 104, 120):
            for off in range(25, rest - 24, 4):
                yield Flight([("up", up), ("rest", float(rest)), ("up", height - up)], height, step, door - way * (off + first), way, body)

    def fits(n, below, f):
        """Whether flight f may leave floor n, `below` arriving there."""
        doors = [_door_span(d) for d in floors[n][1]]
        if f and any(_meet(f.low, d) for d in doors):
            return False
        if below:
            if any(_meet(below.hole, d) for d in doors):
                return False
            if f and (_meet(f.low, below.hole) or _meet(f.low, below.landing) or _meet(f.foot, below.hole)):
                return False
        return True

    def search(n, way, done):
        if n == len(floors) - 1:
            return done if fits(n, done[-1] if done else None, None) else None
        for f in flights(n, way):
            if fits(n, done[-1] if done else None, f):
                found = search(n + 1, way, done + [f])
                if found is not None:
                    return found
        return None

    for way in (1, -1):
        found = search(0, way, [])
        if found is not None:
            return found
    return None


# --- A round tower --------------------------------------------------------------------------

# A floor of a round room: a little deeper than a house's, so its ceiling lies
# clear under the last tread's stone.
DECK = 0.25

# What stands in a round room, by its kind, the first thing first.
ROUND_ROOMS = {
    "cellar": ("casks", "barrel_ale", "barrel_grey", "crate_plain", "sack_grain", "barrel_ale", "crate_strapped", "firewood"),
    "store": ("crate_strapped", "barrel_grey", "crate_plain", "sack_grain", "barrel_water", "folded_canvas", "sack_open", "crate_compact"),
    "guard": ("rack_weapons", "bench", "barrel_water", "chest", "stool", "crate_plain"),
    "beds": ("cot", "cot", "trunk", "cot", "table_side", "stool"),
    "watch": ("table_side", "stool", "chest", "firewood", "barrel_water", "coil_round"),
    "top": ("bench", "barrel_water", "crate_plain"),
}
# What hangs on its walls.
ROUND_WALLS = {"guard": ("picture_banner_watch", "picture_notice"), "beds": ("picture_dart", "picture_sampler"), "watch": ("picture_chart", "picture_clock"),
               "store": ("wall_shelf",)}


class RoundRoom:
    """A round tower's room, as the bench (shot_insides.py) asks after rooms."""

    def __init__(self, kind, r, z, top, taken):
        self.kind, self.z, self.top = kind, z, top
        self.x0 = self.y0 = -r
        self.x1 = self.y1 = r
        self.mid = (0.0, 0.0)
        # Where to stand for a look at it: at the wall, across from the stairs.
        clear = max(range(0, 360, 10), key=lambda d: min([abs((d - (a + c) / 2 + 180) % 360 - 180) - (c - a) / 2 for a, c in taken] + [999]))
        self.eye = _on(math.radians(clear), r - 0.5)


class Drum:
    """A round tower: its wall, a room at each of `floors` [(level, kind,
    [way of each door])] (a level is what its doors open onto: the ground, a
    wall-walk), the stairs from one to the next and on to `top`. `stops` {floor:
    (level, way)} are doors on the way up from that floor; `field` the ways its
    loops look."""

    def __init__(self, part, m, name, floors, top, stops=None, field=(), r=3.6, thick=0.9, width=1.1, seed=0, lined=STONE, out=True):
        self.b, self.m, self.name, self.top = part, m, name, top
        self.ring = Ring(m, r, thick)
        self.inside = ik.Inside(part, m, name, "lime", seed)
        self.rng = random.Random(ik._seed(name, seed, "round"))
        self.kinds = [kind for _, kind, _ in floors]
        self.levels = [z for z, _, _ in floors]
        self.doors = [list(d) for _, _, d in floors]
        self.stops = stops or {}
        self.lined, self.width = lined, width
        self.edge = self.ring.inner()[0]            # what the stairs grow out of
        self.well = self.edge - width               # the open middle
        self.zs = [z + UP for z in self.levels]     # the rooms' floors
        goals = [(z, d) for z, d in zip(self.zs, self.doors)] + ([(top, [])] if top is not None else [])
        # The easiest steps there is a way round for. (A landing lies a shade
        # under the sill of its door.)
        body = math.degrees(math.asin((ik.BODY + 0.01) / (self.well + width / 2 - 0.06)))
        for self.going in (0.24, 0.225, 0.21):
            step = math.degrees(self.going / (self.well + width / 2))
            self.flights = _plan(goals, {n: (z + UP - 0.012 - self.zs[n], way) for n, (z, way) in self.stops.items()}, step, body)
            if self.flights is not None:
                break
        else:
            raise ValueError("no way up %s through the doors %s" % (name, goals))
        self.cuts = {}
        for n, z in enumerate(self.levels):
            for d in self.doors[n]:
                self._door(z, d, out and n > 0, goals[n + 1][0] - UP - z if n + 1 < len(goals) else 9.0)
        for n, (z, d) in self.stops.items():
            self._door(z, d, out)
        for d in field:
            self._loops(d)

    def _door(self, z, way, out, tall=9.0):
        """A door at level z, in a room so `tall`; a block before it where the
        ground is lower."""
        i = self.ring.face_to(way)
        wide = min(DOOR, self.ring.wide - 2 * self.ring.lean - 0.03)
        head = min(HEAD, tall - DECK - 0.02)
        self.cuts.setdefault(i, []).append(Opening(self.ring.wide / 2, wide, z - SINK, z - SINK + head, "door", style="door_green" if out else "door_plain", out=out))
        if z == self.levels[0] and z % 1.0 > 0.1 and z < 1.0:
            with self.b.flags(standable=True):
                self.b.box(self.ring.frame(i), self.ring.wide / 2 - 0.85, self.ring.wide / 2 + 0.85, -0.1, 0.62, -0.4, z * 0.62, "dressed")

    def _loops(self, way):
        """Arrow loops up one face: at a body's eyes in every room, and over
        the stairs where they pass."""
        # (None where the ground outside may be over it.)
        i = self.ring.face_to(way)
        at, eyes = self.ring.wide / 2, []
        tops = self.zs[1:] + [self.top if self.top is not None else self.zs[-1] + 9.0]
        for n, z in enumerate(self.zs):
            treads = [z + t for f in self.flights[n:n + 1] for t in f.ground(way)]
            for foot in [z] + treads:
                lo, hi = foot + 1.12, foot + 2.12
                if hi > tops[n] - DECK - 0.2:
                    continue
                if all(not lo - 0.3 < t < hi + 0.45 for t in treads) and all(abs(lo - e) > 2.4 for e in eyes):
                    eyes.append(lo)
        for lo in eyes:
            if all(o.head < lo - 0.3 or o.sill > lo + 1.4 for o in self.cuts.get(i, ())):
                self.cuts.setdefault(i, []).append(Opening(at, 0.2, lo, lo + 1.0, "arch"))

    def build(self, wall_top, foot=0.55):
        """The wall up to `wall_top` and everything in it."""
        with self.b.flags(camera=True):
            self.ring.wall(self.b, -1.0, wall_top, STONE, self.cuts, foot, 2.2)
        for n in range(len(self.zs)):
            self._room(n)
        for z, way in [(z, d) for z, ways in zip(self.levels, self.doors) for d in ways] + list(self.stops.values()):
            p = _on(math.radians(way), self.ring.r + 0.75)
            self.inside.spot("outside %.1f %d" % (z, way), p.x, p.y, z if z > self.levels[0] or z % 1.0 == 0.5 else math.floor(z))
        for n, f in enumerate(self.flights):
            st.tower_stair(self.inside.b, self.m @ Matrix.Translation((0, 0, self.zs[n])), self.edge, f.course, self.width, f.start, f.way, self.going,
                           r_wall=self.ring.r - self.ring.thick + 0.02)
            self._stair_lights(n, f)

    def hole(self, n):
        """The hole in floor n for the flight from below, in radians."""
        return tuple(math.radians(a) for a in self.flights[n - 1].hole) if n > 0 else None

    def _room(self, n):
        inside, b, z = self.inside, self.inside.b, self.zs[n]
        last = n == len(self.zs) - 1
        top = (self.top if last and self.top is not None else self.zs[n + 1] if not last else self.closed) - DECK
        inside.rooms.append(RoundRoom(self.kinds[n], self.edge, z, top, self._taken(n)))
        self.ring.line(b, z, top, self.lined, self.cuts)
        below = self.hole(n)
        self.ring.level(b, z, "flagstone" if n == 0 else "floor_oak", True, below, self.well)
        self.ring.slab(b, z, UP + 0.4 if n == 0 else DECK, below, self.well)
        above = self.hole(n + 1) if len(self.flights) > n else None
        self.ring.level(b, top, "floor_oak", False, above, self.well)
        self._joists(top, above)
        if above:
            self._trimmer(top, top + DECK, above)
        if below:
            self.rail(b, z, self.flights[n - 1])
        self._furnish(n, z, top)
        inside.spot("%s %d" % (self.kinds[n], n), 0.0, 0.0, z)

    def _joists(self, top, hole):
        turn = Matrix.Rotation((hole[0] + hole[1]) / 2 if hole else 0.4, 4, "Z")
        with self.inside.b.deco():
            for x in (-self.edge * 0.08, -self.edge * 0.42, -self.edge * 0.76) + (() if hole else (self.edge * 0.3, self.edge * 0.66)):
                y = math.sqrt(self.edge ** 2 - x ** 2) + 0.02
                self.inside.b.box(self.m @ turn, x - 0.08, x + 0.08, -y, y, top - 0.18, top + 0.012, "timber")

    def _trimmer(self, z0, z1, hole):
        """The edge of the floor round the stair's hole."""
        b = self.inside.b
        with b.deco():
            for a, c, gone in self.ring.slices(hole):
                if gone:
                    mid = _on((a + c) / 2, 1.0)
                    b.face(self.m, [_on(a, self.well, z0), _on(c, self.well, z0), _on(c, self.well, z1), _on(a, self.well, z1)], "timber", mid)
            for a, s in ((hole[0], 1), (hole[1], -1)):
                way = Vector((-math.sin(a), math.cos(a), 0)) * s
                r = self.ring.reach(a)
                b.face(self.m, [_on(a, self.well, z0), _on(a, r, z0), _on(a, r, z1), _on(a, self.well, z1)], "timber", way)

    def rail(self, b, z, f):
        """The rail in the room a flight comes up into: round the inner side
        of its hole and across its low end, open where one steps off."""
        lo, hi = f.hole
        head, tail = (hi, lo) if f.way > 0 else (lo, hi)
        n = max(3, math.ceil(abs(head - tail) / 16))
        pts = [_on(math.radians(head + (tail - head) * i / n - f.way * 1.6 * (i == n)), self.well - 0.07) for i in range(n + 1)]
        t = math.radians(tail - f.way * 1.6)
        _guard(b, self.m, [(p.x, p.y) for p in pts + [_on(t, self.ring.reach(t) - 0.03)]], z)

    # --- What stands in it ---------------------------------------------------------

    def _taken(self, n):
        """The stretches of floor n's round nothing may stand on (degrees)."""
        out = [_door_span(d) for d in self.doors[n]] if n < len(self.doors) else []
        if n > 0:
            f = self.flights[n - 1]
            out += [(f.hole[0] - 4, f.hole[1] + 4), f.landing]
        if n < len(self.flights):
            f = self.flights[n]
            out += [(f.low[0] - 3, f.low[1] + 3), f.foot]
        return out

    def _furnish(self, n, z, top):
        taken = self._taken(n)
        for name in ROUND_ROOMS[self.kinds[n]]:
            self._stand(name, z, taken)
        faces = [i for i in self.ring.faces if not any(_meet((math.degrees(self.ring.mid(i)) - 14, math.degrees(self.ring.mid(i)) + 14), q) for q in taken)
                 and all(o.head < z + 0.6 or o.sill > z + 2.3 for o in self.cuts.get(i, ()))]
        self.rng.shuffle(faces)
        for name, i in zip(ROUND_WALLS.get(self.kinds[n], ()), faces):
            at = _on(self.ring.mid(i), self.edge - 0.002)
            self.inside.put(name, at.x, at.y, z, math.degrees(self.ring.mid(i)) - 90.0)
        if top - z < 5.0:
            self.inside.put("lantern", 0.0, 0.0, top)
        else:
            self.inside.put("wheel_light", 0.0, 0.0, top)

    def _stand(self, name, z, taken):
        """Stands a piece against the round wall where there is room for it."""
        w, d, tall = ik.size_of(name)
        backed = name in fk.PIECES and fk.PIECES[name].stands == "wall"
        turns = [self.rng.uniform(0, 360) for _ in range(60)]
        for deg in turns:
            t, r = math.radians(deg), self.edge
            while r > d:
                # As far out as its two back corners go.
                off = math.atan2(w / 2, r)
                if math.hypot(w / 2, r) <= min(self.ring.reach(t - off), self.ring.reach(t + off)) - 0.03:
                    break
                r -= 0.02
            near = r - d
            if near < 0.85:
                continue
            wide = math.degrees(math.atan2(w / 2, max(near, 0.3))) + 1.5
            if any(_meet((deg - wide, deg + wide), q) for q in taken):
                continue
            taken.append((deg - wide, deg + wide))
            at = _on(t, r if backed else r - d / 2)
            loose = self.rng.uniform(-9, 9) if name in ik.ASTRA else 0.0
            self.inside.put(name, at.x, at.y, z, deg - 90.0 + loose)
            return True
        return False

    def _stair_lights(self, n, f):
        """A sconce on the wall every so often up a long flight."""
        if f.height < 5.0:
            return
        z0 = self.zs[n]
        for part in (0.3, 0.68):
            (a, c), z = f.treads[int(len(f.treads) * part)]
            deg = round((a + c) / 2 / 30.0) * 30.0
            i = self.ring.face_to(deg)
            if any(o.sill < z0 + z + 2.3 and o.head > z0 + z + 1.2 for o in self.cuts.get(i, ())):
                continue
            at = _on(math.radians(deg), self.edge)
            self.inside.put("sconce", at.x, at.y, z0 + z, deg - 90.0)


def _merlons(b, ring, z0, z1, mat, wide=0.58, but=()):
    """A merlon on the middle of every face of a round breastwork `but` for
    these, each under its own coping."""
    for i in ring.faces:
        if i in but:
            continue
        fm, w = ring.frame(i), ring.wide
        lo, hi = w * (0.5 - wide / 2), w * (0.5 + wide / 2)
        b.box(fm, lo, hi, -ring.deep, 0.0, z0, z1, mat)
        with b.deco():
            b.box(fm, lo - 0.04, hi + 0.04, -ring.deep - 0.05, 0.05, z1, z1 + 0.08, "dressed")


def _cone(b, m, r, z, high, mat, sides=12, thick=0.16, spike=1.5):
    """A round tower's roof: a slope to each side, open underneath, an iron
    spike and a ball on it."""
    half = math.pi / sides
    with b.flags(camera=True, opaque=True):
        for i in range(sides):
            a, c = _on(2 * half * i - half, r, z), _on(2 * half * i + half, r, z)
            tip = Vector((0, 0, z + high))
            b.hull([m @ (p + Vector((0, 0, q))) for p in (a, c, tip) for q in (0.0, thick)], "timber", roof=mat)
    with b.deco():
        top = z + high + thick
        b.cylinder(m, 0.16, 0.05, top - 0.35, top + 0.12, 8, "iron")
        b.cylinder(m, 0.035, 0.025, top, top + spike, 5, "iron")
        b.lathe(m, [(top + 0.45, 0.0), (top + 0.5, 0.09), (top + 0.58, 0.12), (top + 0.66, 0.09), (top + 0.71, 0.0)], "iron", 8)


def _corbels(b, ring, out, z0, z1, each=2):
    """Stones carrying what stands `out` over a round wall."""
    with b.deco():
        for i in ring.faces:
            fm = ring.frame(i)
            for j in range(each):
                x = ring.wide * (j + 0.5) / each
                b.prism(fm @ Matrix.Rotation(math.radians(90), 4, "Z"), [(-0.02, z0), (0.05, z0), (out, z1 - 0.16), (out, z1), (-0.02, z1)], -x - 0.13, -x + 0.13,
                        "dressed")


def drum_tower(part, m, name, floors, top, stops=None, field=(), roof=6.2, roof_mat="slate", seed=0):
    """A tower of the town wall: a battered foot, a room at each level its
    doors are at, a fighting top carried out on corbels, a steep round roof on
    posts over it."""
    t = Drum(part, m, name, floors, top, stops, field, seed=seed)
    b = part
    under = top - 0.42
    t.build(under)
    # The top: a breastwork standing out on corbels, its floor of flags.
    out = 0.34
    crown = Ring(m, t.ring.r + out, 0.44)
    _corbels(b, t.ring, out + 0.02, under - 0.62, under + 0.006)
    with b.flags(opaque=True):
        crown.wall(b, under, top + BREAST_HIGH, STONE)
    with b.deco():
        band = Ring(m, crown.r + 0.05, 0.1)
        for i in band.faces:
            band.block(b, i, top - 0.12, top + 0.03, "dressed")
    _merlons(b, crown, top + BREAST_HIGH, top + MERLON_HIGH, STONE)
    hole = t.hole(len(t.zs))
    crown.level(b, top, "flagstone", True, hole, t.well, 0.0)
    crown.slab(t.inside.b, top, 0.3, hole, t.well, crown.r - 0.1)
    # (The wall's own top, under the flags, is not seen from the stairs.)
    t.rail(t.inside.b, top, t.flights[-1])
    taken = t._taken(len(t.zs))
    edge, t.edge = t.edge, crown.inner(0.0)[0]
    whole, t.ring = t.ring, crown
    for piece in ROUND_ROOMS["top"]:
        t._stand(piece, top, taken)
    t.edge, t.ring = edge, whole
    t.inside.spot("top", 0.0, 0.0, top)
    # The roof, on posts that stand on the breastwork between the merlons.
    eave = top + 2.95
    r = crown.r - 0.22
    for i in range(6):
        p = _on(crown.half + 4 * crown.half * i, r)
        b.cbox(m, p.x, p.y, top + BREAST_HIGH - 0.02, 0.2, 0.2, eave - top - BREAST_HIGH, "timber")
    with b.deco():
        plate = Ring(m, r + 0.12, 0.24)
        for i in plate.faces:
            plate.block(b, i, eave - 0.2, eave + 0.02, "timber")
        for i in range(6):
            a = crown.half + 4 * crown.half * i
            p = _on(a, r)
            for s in (-1, 1):
                q = _on(a + s * 0.26, r * math.cos(crown.half) / math.cos(crown.half - 0.26))
                b.hull([m @ (e + Vector((dx, dy, dz))) for e in (Vector((p.x, p.y, eave - 0.95)), Vector((q.x, q.y, eave - 0.22)))
                        for dx in (-0.06, 0.06) for dy in (-0.06, 0.06) for dz in (-0.05, 0.05)], "timber")
    over = 0.62
    slope = roof / (r + over)
    _cone(b, m, r + over, eave - over * slope + 0.25, roof, roof_mat)
    return t.inside


class Tower:
    """A tower of the town wall: its rooms [(level, kind, what opens there)],
    the top, doors on its stairs' landings {floor below: (level, what)}, and
    how high the bank it stands in is behind it. A level is over its foot;
    what opens is "town", or the walk of the wall on its "south", "north",
    "along" (the north wall's, at a corner) or "back" (that wall's other way)."""

    def __init__(self, floors, top, stops=None, roof=6.2, roof_mat="slate", bank=0.0):
        self.floors, self.top, self.stops, self.roof, self.roof_mat, self.bank = floors, top, stops or {}, roof, roof_mat, bank


# (Those on the banks have their feet in the slope, so their lowest rooms are
# at the level of the terrace behind them. The ground outside the north wall
# climbs away from it: the rooms there are a step up.)
TOWERS = {
    "sea": Tower([(0.0, "guard", ["town"]), (8.0, "beds", ["north"])], 11.1, roof=6.8, roof_mat="slate_green"),
    "bank1": Tower([(5.5, "store", ["town"]), (8.0, "guard", ["south"]), (13.5, "beds", ["north"])], 16.6, bank=5.5),
    "bank2": Tower([(7.0, "guard", ["town"]), (15.0, "beds", ["north"])], 18.1, {0: (8.0, "south")}, bank=7.0),
    "corner": Tower([(0.3, "store", ["town"]), (8.0, "guard", ["south", "along"])], 11.1, roof=6.8),
    "axis": Tower([(0.3, "guard", ["town"]), (8.0, "beds", ["along", "back"])], 12.0, roof=6.8),
}
GATE_END = G_WIDE - 0.3     # a wall's body runs on to so far from the side of a gate's way
GATE_STOP = 0.24            # (its parapets stop short of that)
TOWER_END = 2.95    # a wall's body runs on to so far from a tower's middle
TOWER_STOP = 0.46   # and its parapets stop so far short of that


def _way_of(kind, what, side):
    """Which way (degrees, 0 east) a door of a tower on the town's west (side
    -1) or east (1) wall looks."""
    if what == "town":
        if kind == "axis":
            return 270.0
        if kind == "corner":        # between its two walls
            return 330.0 if side < 0 else 210.0
        return 0.0 if side < 0 else 180.0
    return {"south": 270.0, "north": 90.0, "along": 0.0 if side < 0 else 180.0, "back": 180.0 if side < 0 else 0.0}[what]


def town_tower(part, m, name, kind, side, seed=0):
    """One of TOWERS at the frame m (x east, y north), on the west (side -1)
    or the east wall."""
    t = TOWERS[kind]
    floors = [(z, room, [_way_of(kind, w, side) for w in opens]) for z, room, opens in t.floors]
    stops = {n: (z, _way_of(kind, w, side)) for n, (z, w) in t.stops.items()}
    out = 180.0 if side < 0 else 0.0
    field = {"sea": [out, out - 30 * side, 270.0], "corner": [out, out + 30 * side, 90.0], "axis": [90.0, 60.0, 120.0]}.get(kind, [out, out + 30, out - 30])
    return drum_tower(part, m, name, floors, t.top, stops, field, t.roof, t.roof_mat, seed)


def walls_of(kind, side):
    """The stretches of wall that meet a tower: [(the way they go, their
    walk's level, the level they stand on)], over its foot."""
    t = TOWERS[kind]
    out = []
    for z, w in [(z, w) for z, _, opens in t.floors for w in opens] + list(t.stops.values()):
        if w != "town":
            out.append((_way_of(kind, w, side), z, z - WALK))
    return out


# --- The wall between them ------------------------------------------------------------------

def _walked_stone(n):
    return "flagstone" if n.z > 0.9 else STONE


def curtain(b, m, length, height=WALK, stops=(0.5, 0.5), hoarding=None):
    """A stretch of town wall along x (a side frame: the outer face at y = 0,
    out is +y): a battered foot, the walk between a breastwork with merlons on
    the field's side and a parapet on the town's, both ending `stops` short of
    the wall's ends; from x = hoarding[0] to [1] a timber gallery out over the
    field in the breastwork's place."""
    lo, hi = stops[0], length - stops[1]
    with b.flags(camera=True):
        b.hull([m @ Vector((x, y, z)) for x in (0, length) for (y, z) in ((0.9, -1.2), (0.0, 2.6), (-THICK, 2.6), (-THICK, -1.2))], STONE)
        b.box(m, 0, length, -THICK, 0.0, 2.6, height, _walked_stone)
    with b.deco():
        b.box(m, 0, length, 0.0, 0.12, height - 0.35, height - 0.03, "dressed")
    runs = [(lo, hi)] if not hoarding else [(lo, hoarding[0]), (hoarding[1], hi)]
    for a, c in runs:
        if c - a < 0.1:
            continue
        b.box(m, a, c, -BREAST, 0.0, height, height + BREAST_HIGH, STONE)
        n = max(1, int((c - a) / 2.35))
        for i in range(n):
            x = a + (i + 0.5) * (c - a) / n
            wide = min(0.68, (c - a) / n / 2 - 0.12)
            if wide < 0.3:
                continue
            b.box(m, x - wide, x + wide, -BREAST + 0.012, -0.012, height + BREAST_HIGH, height + MERLON_HIGH, STONE)
            with b.deco():
                b.box(m, x - wide - 0.05, x + wide + 0.05, -BREAST - 0.05, 0.05, height + MERLON_HIGH, height + MERLON_HIGH + 0.09, "dressed")
                if i % 2 == 0 and wide > 0.6:
                    b.box(m, x - 0.05, x + 0.05, -0.03, 0.006, height + 1.1, height + 1.65, "iron")
    b.box(m, lo, hi, -THICK + 0.012, -THICK + REAR, height, height + BREAST_HIGH - 0.04, STONE)
    with b.deco():
        b.box(m, lo, hi, -THICK - 0.04, -THICK + REAR + 0.04, height + BREAST_HIGH - 0.04, height + BREAST_HIGH + 0.04, "dressed")
    if hoarding:
        _hoarding(b, m, height, *hoarding)


def wall_between(b, a, c, z, out, hoarding=None):
    """The curtain from a to c, each the middle (x, y) of what stands there
    and what that is: "tower", or a gate by the width of its way. They stand on
    the walk's middle line, level z, the field to the side `out`."""
    out = Vector(out)
    p, q = Vector((a[0], a[1], z)), Vector((c[0], c[1], z))
    along = (q - p).normalized()
    ends, stops = zip(*((TOWER_END, TOWER_STOP) if e[2] == "tower" else (e[2] / 2 + GATE_END, GATE_STOP) for e in (a, c)))
    p, q = p + along * ends[0] + out * MIDDLE, q - along * ends[1] + out * MIDDLE
    curtain(b, frame(p, along, out), (q - p).length, WALK, stops, hoarding)


def _hoarding(b, m, z, x0, x1):
    """A gallery of boards hung out over the wall's face, roofed over with
    the walk behind it: one leans out here and drops things."""
    deep, tall = 1.3, 2.35
    n = max(2, round((x1 - x0) / 2.1))
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    with b.flags(standable=True):
        b.box(m, x0, x1, -BREAST - 0.05, deep, z - 0.1, z + 0.035, "deck", grain=m.to_3x3() @ Vector((1, 0, 0)))
    with b.deco():
        for x in xs:
            x = min(max(x, x0 + 0.12), x1 - 0.12)
            b.beam(m, (x, -0.1, z - 1.7), (x, deep - 0.1, z - 0.2), 0.14, 0.2)
            b.box(m, x - 0.09, x + 0.09, -0.4, deep + 0.05, z - 0.3, z - 0.1, "timber")
    slits = [Opening((xs[i] + xs[i + 1]) / 2 - x0, 0.32, 1.02, 1.62, "arch") for i in range(n)]
    k.wall(b, m @ frame((x0, deep, z + 0.035), (1, 0, 0), (0, 1, 0)), x1 - x0, 0.0, tall - 0.15, 0.09, "boards_grey", slits)
    for x, way in ((x0, -1), (x1, 1)):
        k.wall(b, m @ frame((x, 0.02, z + 0.035), (0, 1, 0), (way, 0, 0)), deep - 0.12, 0.0, tall - 0.12, 0.08, "boards_grey")
    for x in xs:
        x = min(max(x, x0 + 0.1), x1 - 0.1)
        b.cbox(m, x, -BREAST / 2, z + 0.03, 0.17, 0.17, tall + 0.42, "timber")
    with b.deco():
        b.box(m, x0 - 0.1, x1 + 0.1, -BREAST / 2 - 0.1, -BREAST / 2 + 0.1, z + tall + 0.4, z + tall + 0.58, "timber")
    with b.flags(opaque=True):
        b.hull([m @ Vector((x, y, q)) for x in (x0 - 0.3, x1 + 0.3) for (y, q) in
                ((deep + 0.42, z + tall - 0.2), (deep + 0.42, z + tall - 0.08), (-1.3, z + tall + 0.98), (-1.3, z + tall + 1.1))], "timber", roof="shingle")


# --- The gatehouses -------------------------------------------------------------------------

G_ROOM = 2.70       # the partition before its stair
G_SHAFT = G_ROOM + ik.PART / 2 + G_HALF     # the middle of its stair
G_FACE = -0.02      # its face, a hair before the wall's
G_BACK = G_SHAFT + G_HALF + G_THICK
G_EAVE = 11.0


def spiral_shaft(inside, x, y, zs, top, face, cuts=None, mat=STONE, half=G_HALF):
    """A stone newel stair in a square shaft, its corners filled to eight
    sides, from the floor zs[0] to the last of `zs` with a landing at each
    that looks the way `face` (degrees), toward the doorway there; `cuts` are
    the loops and windows in its other sides {way: [Opening of (width, sill,
    head)]}. `top` is its ceiling."""
    m, b = inside.m @ Matrix.Translation((x, y, 0)), inside.b
    ring = Ring(m, half / math.cos(math.pi / 8), 0.0, 8)
    leg = half * (1 - math.tan(math.pi / 8))
    with b.ghost(camera=True, opaque=True):
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.hull([m @ Vector((sx * u, sy * v, z)) for (u, v) in ((half + 0.05, half + 0.05), (half + 0.05, half - leg - 0.05), (half - leg - 0.05, half + 0.05))
                        for z in (zs[0] - 0.3, top + 0.05)], mat)
    holes = {ring.face_to(way): [Opening(ring.wide / 2, w, lo, hi, "arch") for (w, lo, hi) in ops] for way, ops in (cuts or {}).items()}
    holes[ring.face_to(face)] = [Opening(ring.wide / 2, G_WAY, z, z + ik.WAY_HEAD, "arch") for z in zs]
    ring.line(b, zs[0], top, mat, holes)
    ring.level(b, zs[0], "flagstone")
    ring.level(b, top, "floor_oak", False)
    at = m @ Matrix.Translation((0, 0, zs[0]))
    course = st.full_turn([c - a for a, c in zip(zs, zs[1:])])
    st.newel_spiral(b, at, course, st.LOOKS["oak"], radius=half + 0.05, start=face - 28.0, stone=True)
    # The last landing's far side is over the flight below.
    t = math.radians(face + 29.5)
    _guard(b, m, [tuple(_on(t, r).xy) for r in (0.2, half - 0.05)], zs[-1])
    # A light by every landing, on the wall across from it.
    for a, c in zip(zs, zs[1:]):
        t = math.radians(face + 135.0)
        p = _on(t, ring.inner()[0])
        inside.put("sconce", x + p.x, y + p.y, (a + c) / 2 - 0.75, face + 45.0)
    return ring


G_WAY = 1.06        # the doorway to it


def _gate_tower(b, inside, side, xa, kinds, upper, roof, mate, seed):
    """One of a gatehouse's two towers, on the side `side` (-1 or 1) of the
    way through, whose edge is xa from its middle: three rooms of stone with a
    round front, a timbered one over them at the walk's level with doors to
    the wall, to what is over the arch (`mate`: "open" or a room) and to the
    round front's top, the stair behind them all."""
    m = inside.m
    x0, x1 = sorted((side * xa, side * (xa + G_WIDE)))
    cx = (x0 + x1) / 2
    near, far = ("left", "right") if side > 0 else ("right", "left")     # toward the way through, toward the wall
    rect = (x0, G_FACE, x1, G_BACK)
    front = Ring(m, G_WIDE / 2, G_THICK, 12, 195.0, range(6), (cx, G_FACE))
    zs = [UP + WALK * n / 3 for n in range(4)]
    base = [-SINK + WALK * n / 3 for n in range(4)]
    rooms, slits = [], {270.0 - 180.0: []}
    loops = {}
    for n in range(3):
        z0, z1, f, top = base[n], base[n + 1], zs[n], zs[n + 1] - SLAB
        wins = [Window("back", cx, 0.2, 1.35, 2.35, "arch")]
        slits[90.0].append((0.2, z0 + 1.35, z0 + 2.35))
        if n == 0:
            wins.append(Window(near, 1.96, G_WAY, 0.0, 2.32, "door", style="door_green", hand=-1 if side > 0 else 1))
        if n == 2:
            wins.append(Window(far, G_SHAFT, 0.2, 1.35, 2.35, "arch"))
            slits[0.0 if side > 0 else 180.0] = [(0.2, z0 + 1.35, z0 + 2.35)]
        ops = openings(rect, wins)
        with b.flags(camera=True):
            for i, (fm, length) in enumerate(side_frames(*rect)):
                if i == 0:
                    continue
                run = length - (0.0 if i == 3 else G_THICK)
                k.wall(b, m @ fm, run, z0, z1, G_THICK, STONE, ops[i], "timber", None, "dressed", meets=(0.0, length - run))
                if n == 0:
                    b.box(m @ fm, 0.0, run, -G_THICK, 0.0, -1.0, z0, STONE)
            for way in ((225.0, 315.0) if n != 1 else (255.0, 285.0)):
                loops.setdefault(front.face_to(way), []).append(Opening(front.wide / 2, 0.18, f + 1.1, f + 2.0, "arch"))
        r = Room(inside, kinds[n], x0 + G_THICK + LINING, G_FACE, x1 - G_THICK - LINING, G_ROOM - ik.PART / 2, f, top,
                 {"wall": STONE, "panel": None} if n == 0 else None, "flagstone" if n == 0 else "floor_oak")
        r.sides = ("right", "back", "left")
        rooms.append(r)
        doors_between(inside, "x", G_ROOM, x0 + G_THICK, x1 - G_THICK, f, top, [(cx, G_WAY)], [r], [])
        let_in([r], [w for w in wins if w.side == near], z0, G_THICK)
        front.line(inside.b, f, top, r.look["wall"], loops)
        front.level(inside.b, f, r.floor)
        front.level(inside.b, top, "floor_oak", False)
        front.slab(inside.b, f, SLAB if n else UP + 0.4)
        if n:
            inside.slab(x0 + 0.3, G_FACE - 0.04, x1 - 0.3, G_ROOM + 0.2, f)
        else:
            inside.slab(x0 + 0.3, G_FACE - 0.04, x1 - 0.3, G_BACK - 0.3, f, thick=UP + 0.4)
        _threshold(inside, cx, f, n == 0)
    with b.flags(camera=True):
        front.wall(b, -1.0, base[3], STONE, loops, 0.4, 1.9)

    # Over the walk: plaster and timber, a steep hipped roof.
    z0, f, top = base[3], zs[3], G_EAVE - 0.3
    wins = [Window(far, MIDDLE, G_WAY, 0.0, HEAD, "door", style="door_green", out=True), Window(near, MIDDLE, G_WAY, 0.0, HEAD, "door", style="door_green", out=mate == "open", inner=mate == "room"),
            Window("front", cx, 1.0, 0.0, HEAD, "door", style="door_plain", out=False), Window("back", cx, 0.8, 1.05, 2.2, shutters="paint_green"),
            Window(far, G_SHAFT, 0.8, 1.05, 2.2)]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        for i, (fm, length) in enumerate(side_frames(*rect)):
            k.wall(b, m @ fm, length - G_THICK, z0, G_EAVE, G_THICK, upper, ops[i], "timber", meets=(0.0, G_THICK))
            if mate == "open" or (i != 3 if side > 0 else i != 1):
                k.half_timber(b, m @ fm, length - G_THICK, z0, G_EAVE, ops[i], "timber", studs=1.0)
        along = m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))
        ridge = k.gable_roof(b, along, G_FACE, G_BACK, -x1, -x0, G_EAVE, 56, roof, "timber", overhang=0.32, gable_over=0.32, hip=True)
    r = Room(inside, "passage", x0 + G_THICK + LINING, G_FACE + G_THICK + LINING, x1 - G_THICK - LINING, G_ROOM - ik.PART / 2, f, top)
    doors_between(inside, "x", G_ROOM, x0 + G_THICK, x1 - G_THICK, f, top, [(cx, G_WAY)], [r], [])
    let_in([r], [w for w in wins if w.kind == "door"], z0, G_THICK)
    rooms.append(r)
    inside.slab(x0 + 0.3, G_FACE + 0.3, x1 - 0.3, G_ROOM + 0.2, f)
    _threshold(inside, cx, f)
    inside.slab(x0 + 0.1, G_FACE + 0.1, x1 - 0.1, G_BACK - 0.1, G_EAVE - 0.16, thick=0.12, floor=False)
    slits[90.0].append((0.8, z0 + 1.05, z0 + 2.2))
    slits[0.0 if side > 0 else 180.0].append((0.8, z0 + 1.05, z0 + 2.2))
    spiral_shaft(inside, cx, G_SHAFT, zs, top, -90.0, slits)
    room_kit.furnish(rooms)

    # The round front's top: a half moon to look out over the field from, a
    # little wider than the tower but where a room lies beside it.
    crown = Ring(m, G_WIDE / 2 + (0.0 if mate == "room" else 0.1), 0.42, 12, 195.0, range(6), (cx, G_FACE))
    with b.flags(opaque=True):
        crown.wall(b, base[3], WALK + BREAST_HIGH, STONE)
    # (None beside a room over the arch, whose wall stands there.)
    _merlons(b, crown, WALK + BREAST_HIGH, WALK + MERLON_HIGH, STONE, 0.62, () if mate != "room" else (0,) if side > 0 else (5,))
    crown.level(b, WALK, "flagstone", off=0.0)
    crown.slab(inside.b, WALK, 0.3, far=crown.r - 0.1)
    with b.deco():
        band = Ring(m, crown.r + 0.05, 0.1, 12, 195.0, range(6), (cx, G_FACE))
        for i in band.faces:
            band.block(b, i, base[3] - 0.24, base[3] - 0.06, "dressed")
    inside.spot("half moon %+d" % side, cx, G_FACE - 0.7, WALK)
    inside.spot("walk %+d" % side, side * (xa + G_WIDE + 1.3), MIDDLE, WALK)
    return ridge


def _threshold(inside, cx, z, foot=False):
    """The floor through the doorway to the stair's landing, or to its foot."""
    b, y0, y1 = inside.b, G_ROOM + ik.PART / 2, G_SHAFT - G_HALF + (LINING if foot else 0.16)
    with b.deco():
        b.face(inside.m, [(cx - 0.55, y0, z), (cx + 0.55, y0, z), (cx + 0.55, y1, z), (cx - 0.55, y1, z)], "flagstone", (0, 0, 1))


def gatehouse(part, m, name, opening=3.6, clear=3.8, chamber=False, kinds=(("guardroom", "store", "barracks"), ("store", "armoury", "barracks")),
              upper="plaster_ochre", roof="slate", banner=True, seed=0):
    """A gate of the town: two towers with round fronts, their upper storeys
    of plaster and timber under steep hipped roofs, and between them the
    arched way through with its portcullis hanging in a slot, its leaves
    thrown open on the town's side. Over the arch lies the walk, or (the
    Charter Gate) the winch's own `chamber`. The frame's x runs along the
    wall, y into the town, its origin on the wall's outer face in the middle
    of the way through."""
    b, half = part, opening / 2
    inside = ik.Inside(part, m, name, "lime", seed)
    for side, rooms in ((-1, kinds[0]), (1, kinds[1])):
        _gate_tower(b, inside, side, half, rooms, upper, roof, "room" if chamber else "open", seed)
    # The way through: the arch before the portcullis and the vault behind it.
    y0, slot, back = 0.12, (1.0, 1.32), G_BACK - 0.1
    crown = clear + half
    under = WALK - 0.36
    with b.flags(camera=True):
        for fm, thick in ((frame((-half, y0, 0), (1, 0, 0), (0, -1, 0)), slot[0] - y0), (frame((half, back, 0), (-1, 0, 0), (0, 1, 0)), back - slot[1])):
            k.wall(b, m @ fm, opening, 0.0, under, thick, STONE, [Opening(half, opening, 0.0, crown, "arch", arch=True)], frame_mat="dressed")
    front = -0.95
    with b.flags(standable=True, camera=True):
        b.box(m, -half - 0.05, half + 0.05, front + (0.04 if chamber else 0.0), back + (0.0 if chamber else 0.05), under, WALK, _walked_stone)
    with b.deco():
        _portcullis(b, m @ Matrix.Translation((0, (slot[0] + slot[1]) / 2, 0)), half, clear, crown, under)
        n = max(3, round(opening / 0.85))
        for i in range(n):
            x = -half + opening * (i + 0.5) / n
            b.prism(m @ frame((x, 0, 0), (0, -1, 0), (1, 0, 0)), [(-y0 - 0.02, under - 1.0), (0.1, under - 0.86), (-front - 0.06, under - 0.26), (-front - 0.06, under), (-y0 - 0.02, under)],
                    -0.15, 0.15, "dressed")
        # Its leaves, folded back against the towers.
        high, wide = clear + half * 0.2, half - 0.06
        for s in (-1, 1):
            x0, x1 = sorted((s * (half + 0.05), s * (half + 0.05 + wide)))
            y = G_BACK + 0.1
            b.box(m, x0, x1, y, y + 0.13, 0.08, high, "oak")
            for z in (0.5, high * 0.5, high - 0.5):
                b.box(m, x0 + 0.012, x1 - 0.012, y + 0.13, y + 0.165, z - 0.07, z + 0.07, "iron")
            for i in range(4):
                b.cylinder(m, 0.05, 0.03, high * 0.25, high * 0.25 + 0.05, 6, "iron", cx=x0 + (x1 - x0) * (i + 0.5) / 4, cy=y + 0.15)
    if chamber:
        _winch_room(b, inside, half, front, back, upper, roof)
    else:
        with b.flags(opaque=True):
            b.box(m, -half + 0.012, half - 0.012, front, front + 0.4, WALK, WALK + BREAST_HIGH, STONE)
            b.box(m, -half + 0.012, half - 0.012, back - 0.33, back + 0.012, WALK, WALK + BREAST_HIGH - 0.04, STONE)
        n = max(2, round(opening / 1.75))
        for i in range(n):
            x = -half + opening * (i + 0.5) / n
            b.box(m, x - 0.5, x + 0.5, front + 0.012, front + 0.388, WALK + BREAST_HIGH, WALK + MERLON_HIGH, STONE)
            with b.deco():
                b.box(m, x - 0.55, x + 0.55, front - 0.05, front + 0.45, WALK + MERLON_HIGH, WALK + MERLON_HIGH + 0.09, "dressed")
        inside.spot("over the arch", 0.0, 2.6, WALK)
    if banner:
        size = 1.35
        b.models.append(("wall_banner", k.scaled(m @ frame((0, front - 0.02, under + 0.3 - 2.11 * size), (1, 0, 0), (0, -1, 0)), size, size, size)))
    return inside


def _portcullis(b, m, half, clear, crown, top):
    """The grid, two thirds up: a body goes under its teeth."""
    foot = max(3.0, clear * 0.66)
    n = max(5, round(half * 2 / 0.55))
    for i in range(n):
        x = -half + 0.2 + i * (2 * half - 0.4) / (n - 1)
        b.box(m, x - 0.055, x + 0.055, -0.055, 0.055, foot, top - 0.03, "timber")
        b.hull([m @ Vector((x + dx, dy, foot)) for dx in (-0.055, 0.055) for dy in (-0.055, 0.055)] + [m @ Vector((x, 0, foot - 0.2))], "iron")
    for j in range(int((top - foot) / 0.62)):
        z = foot + 0.16 + j * 0.62
        b.box(m, -half + 0.06, half - 0.06, -0.085, 0.085, z, z + 0.1, "iron")


def _winch_room(b, inside, half, front, back, upper, roof):
    """The Charter Gate's chamber over the arch: windows down the road and
    into the town, the windlass that lifts the portcullis, a long roof."""
    m = inside.m
    # (Its ceiling just under the eaves of the towers' roofs.)
    z0, f, top, eave, thick, by = WALK - SINK, WALK + UP, 10.44, 11.5, 0.3, LINING + 0.03
    rect = (-half, front, half, back + 0.03)
    wins = [Window("front", x * half, 0.8, 1.0, 2.15, shutters="paint_green") for x in (-0.55, 0.55)] + [Window("back", x * half, 0.8, 1.0, 2.15) for x in (-0.5, 0.5)]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        for i, (fm, length) in enumerate(side_frames(*rect)):
            if i in (0, 2):
                k.wall(b, m @ fm, length, z0, eave, thick, upper, ops[i], "timber", meets=(thick, thick))
                k.half_timber(b, m @ fm, length, z0, eave, ops[i], "timber", studs=1.0)
        # Its sides where it stands out past the towers, whose own walls close
        # the rest of them.
        out = 0.14
        for fm in (frame((half + out, front, 0), (0, 1, 0), (1, 0, 0)), frame((-half - out, G_FACE, 0), (0, -1, 0), (-1, 0, 0))):
            k.wall(b, m @ fm, G_FACE - front, z0, eave, out, upper, (), "timber", meets=(0.0, 0.0))
            k.half_timber(b, m @ fm, G_FACE - front, z0, eave, (), "timber", studs=1.0)
        ridge = k.gable_roof(b, m, *(rect[0], rect[2], rect[1], rect[3]), eave, 50, roof, "timber", overhang=0.4, gable_over=0.16)
        k.gable_end(b, m, rect[0] - 0.02, rect[2] + 0.02, rect[1], rect[3], eave, 50, upper, 0.3, overhang=0.4)
    r = Room(inside, "winch", -half + by, front + thick + LINING, half - by, back + 0.03 - thick - LINING, f, top)
    let_in([r], wins, z0, thick)
    for side in ("left", "right"):
        r.gap(side, MIDDLE - G_WAY / 2, MIDDLE + G_WAY / 2, 0.0, z0 + HEAD - f, "alcove", clear=1.1)     # (cased from the towers' side)
    inside.slab(-half - 0.1, front + 0.1, half + 0.1, back - 0.1, f, thick=0.4)
    inside.slab(-half - 0.1, front + 0.1, half + 0.1, back - 0.1, top + 0.16, thick=0.12, floor=False)
    _windlass(inside, 0.0, 2.55, f, half)
    r.stood.append(ik.Stood("windlass", 0, 0, 0, None, (-1.25, 2.1, 1.25, 3.05), 1.3))
    for name in ("chest", "bench", "rack_weapons", "barrel_water", "coil_round", "table_side"):
        r.wall(name, corner=0.4, window=0.6 if name == "bench" else 0.0)
    r.light("lantern", -half * 0.5, 1.4)
    r.light("lantern", half * 0.5, 4.0)
    r.finish()
    r.spot("winch room")
    return ridge


def _windlass(inside, x, y, z, half):
    """A timber drum on two trestles, spokes to walk it round by, its ropes
    down through the floor to the portcullis."""
    b, m = inside.b, inside.m @ Matrix.Translation((x, y, z))
    turn = m @ Matrix.Translation((0, 0, 0.82)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    with b.deco():
        for s in (-1, 1):
            for e in (-1, 1):
                b.beam(m, (s * 0.95, e * 0.36, 0.0), (s * 0.95, e * 0.05, 0.98), 0.13, 0.11, "timber")
            b.box(m, s * 0.95 - 0.085, s * 0.95 + 0.085, -0.44, 0.44, 0.0, 0.1, "timber")
        b.cylinder(turn, 0.17, 0.17, -0.94, 0.94, 10, "oak")
        for s in (-0.62, 0.62):
            b.cylinder(turn, 0.215, 0.215, s - 0.17, s + 0.17, 10, "swatch:rope")
        for s in (-1.12, 1.12):
            b.cylinder(turn, 0.07, 0.07, min(s, s * 0.8), max(s, s * 0.8), 8, "iron")
            for a in range(3):
                t = math.pi * a / 3
                b.beam(m, (s, 0.48 * math.cos(t), 0.82 + 0.48 * math.sin(t)), (s, -0.48 * math.cos(t), 0.82 - 0.48 * math.sin(t)), 0.05, 0.05, "timber")
    for s in (-0.62, 0.62):
        b.sweep(m, [(s, -0.2, 0.9), (s, -1.36, 0.02)], [(0.02 * math.cos(t), 0.02 * math.sin(t)) for t in (TURN * j / 6 for j in range(6))], "swatch:rope", plumb=False)
        with b.deco():
            b.box(m, s - 0.12, s + 0.12, -1.5, -1.24, -0.01, 0.022, "iron")
    with b.ghost():
        b.box(m, -1.18, 1.18, -0.44, 0.44, 0.0, 1.3, "timber")


# --- The harbour light ------------------------------------------------------------------------

def light_tower(part, m, name, door=180.0, field=(0.0, 90.0, 270.0), height=8.4, seed=0):
    """The harbour light on the mole's head: a stair round the inside of a
    stone drum to the keeper's room, a gallery round that, and over it the
    iron lantern with the fire in it."""
    b = part
    gallery = 300.0
    t = Drum(part, m, name, [(0.0, "store", [door]), (height, "watch", [gallery])], None, None, field, r=2.6, thick=0.5, width=1.1, seed=seed, lined="limewash")
    t.closed = height + 2.95
    t.build(t.closed, 0.45)
    # The gallery, on corbels.
    walk = Ring(m, 3.95, 1.45)
    _corbels(b, t.ring, 1.0, height - 0.95, height - 0.19, 1)
    with b.flags(standable=True):
        for i in walk.faces:
            walk.block(b, i, height - 0.2, height, "dressed")
    _guard(b, m, [tuple(_on(walk.half * (2 * i + 1), 3.81).xy) for i in range(12)], height, close=True)
    for name_, deg in (("gallery out", gallery), ("gallery sea", 90.0), ("gallery town", 210.0)):
        p = _on(math.radians(deg), 3.12)
        t.inside.spot(name_, p.x, p.y, height)
    # The lantern on the drum's leads.
    z = t.closed
    with b.deco():
        b.cylinder(m, 2.8, 2.8, z, z + 0.24, 12, "dressed", phase=math.pi / 12)
        b.cylinder(m, 1.5, 1.35, z + 0.24, z + 0.62, 8, "iron")
        for i in range(8):
            p = _on(TURN * (i + 0.5) / 8, 1.72)
            b.cylinder(m, 0.06, 0.06, z + 0.2, z + 3.0, 5, "iron", cx=p.x, cy=p.y)
        for q in (z + 1.15, z + 2.1):
            for i in range(8):
                a, c = _on(TURN * (i + 0.5) / 8, 1.72, q), _on(TURN * (i + 1.5) / 8, 1.72, q)
                b.beam(m, a, c, 0.04, 0.05, "iron")
    with b.deco():
        _cone(b, m, 2.35, z + 2.95, 1.7, "iron", 8, 0.1, 1.2)
    h.fire(b, m, (0, 0, z + 0.6), 0.8, 1.7)
    h.light(m, (0, 0, z + 1.8), h.FIRE_COLOR, 6.0, 40.0, flicker=True, night=False)
    return t.inside


# --- The keep -----------------------------------------------------------------------------------

def keep(part, m, name, s=14.0, tall=19.95, ground=lambda x, y: 0.0, seed=0):
    """The Coalition keep over the town: a square tower of old stone on a
    battered foot, round turrets at its corners, the hall over its entry, the
    Watch's beds and arms over that, the lord's rooms at the top, a stone
    stair up through them to the roof and the beacon's basket (lit always: the
    Watch keeps it). `ground` is how high the hill is at a point of its frame."""
    b, half, t = part, s / 2, 1.2
    inside = ik.Inside(part, m, name, "lime", seed)
    # (So high that a body goes under the stair's second turn on its first.)
    levels = [3.0, 8.65, 14.3]
    rect = (-half, -half, half, half)
    b.hull([m @ Vector((x * (half + 1.2), y * (half + 1.2), -3.0)) for x in (-1, 1) for y in (-1, 1)]
           + [m @ Vector((x * half, y * half, levels[0] - SINK)) for x in (-1, 1) for y in (-1, 1)], STONE)
    # A storey: the great room across the front, and behind it the stair's
    # shaft at one end and a small room beside it.
    q = half - t - LINING
    cut = q - 2 * G_HALF - ik.PART / 2 - 2 * LINING      # the partition before the shaft
    sx, sy = half - t - G_HALF, half - t - G_HALF        # the shaft's middle
    side = sx - G_HALF - ik.PART / 2
    zs = [z + UP for z in levels] + [tall]
    plans = [("great_hall", "larder"), ("barracks", "armoury"), ("chamber", "study")]
    rooms, slits = [], {90.0: [], 0.0: []}
    for n, z in enumerate(levels):
        z0, z1 = z - SINK, (levels[n + 1] if n < 2 else tall) - SINK
        f, top = zs[n], zs[n + 1] - (SLAB if n < 2 else 0.4)
        lo, hi = (1.5, 3.4) if n == 0 else (1.05, 2.7)
        wins = [Window("front", x, 0.9, lo, hi, arch=True) for x in ((-3.6, 3.6) if n == 0 else (-3.6, 0.0, 3.6))]
        wins += [Window("left", y, 0.9, lo, hi, arch=True) for y in (-3.4, 0.6)] + [Window("right", y, 0.9, lo, hi, arch=True) for y in (-3.4, 0.6)]
        wins += [Window("back", -2.6, 0.8, lo, hi, arch=True), Window("back", sx, 0.24, 1.4, 2.6, "arch")]
        slits[90.0].append((0.24, z0 + 1.4, z0 + 2.6))
        if n == 0:
            wins.append(Window("front", 0.0, 1.9, 0.0, 3.45, "door", arch=True, style="door_green"))
        ops = openings(rect, wins)
        with b.flags(camera=True):
            k.storey(b, m, *rect, z0, z1, t, STONE, ops, "timber", None, "dressed")
        big = Room(inside, plans[n][0], -q, -q, q, cut, f, top, None, "flagstone" if n == 0 else "floor_oak")
        small = Room(inside, plans[n][1], -q, cut + ik.PART, side - ik.PART / 2 - LINING, q, f, top)
        doors_between(inside, "x", cut + ik.PART / 2, -half + t, half - t, f, top, [(-3.0, 1.14, "door_plain"), (sx, G_WAY)], [big], [small])
        inside.partition("y", side, cut + ik.PART, half - t, f, top)
        let_in([big, small], wins, z0, t)
        if n == 0:
            inside.slab(-half + 0.4, -half + 0.4, half - 0.4, half - 0.4, f, thick=0.5)
        else:
            for r in ((-half + 0.4, -half + 0.4, half - 0.4, cut + ik.PART + 0.18), (-half + 0.4, cut, side + 0.03, half - 0.4)):
                inside.slab(*r, f)
        with inside.b.deco():
            y0, y1 = cut + ik.PART, sy - G_HALF + (0.16 if n else LINING)
            inside.b.face(m, [(sx - 0.55, y0, f), (sx + 0.55, y0, f), (sx + 0.55, y1, f), (sx - 0.55, y1, f)], "flagstone", (0, 0, 1))
        name_ = fk.hearth(round(top - f, 2))
        x, y = big.spot_at("left", -1.4, -0.004)
        big.stand(name_, x, y, big.YAW["left"], "left")
        rooms += [big, small]
    room_kit.furnish(rooms)
    # The stair, and its cap on the roof with a door to the leads.
    spiral_shaft(inside, sx, sy, zs[:3] + [tall + UP], tall + 2.75, -90.0, slits)
    cap = (sx - G_HALF - 0.3, sy - G_HALF - 0.3, half - 0.5, half - 0.5)
    ops = openings(cap, [Window("front", sx, G_WAY, 0.0, 2.3, "door", style="door_plain", out=True)])
    with b.flags(camera=True):
        for i, (fm, length) in enumerate(side_frames(*cap)):
            k.wall(b, m @ fm, length - 0.3, tall - SINK, tall + 2.8, 0.3, "ashlar", ops[i], "timber", None, "dressed", meets=(0.0, 0.3))
        k.gable_roof(b, m, cap[0], cap[2], cap[1], cap[3], tall + 2.8, 40, "slate", "timber", overhang=0.25, gable_over=0.25, hip=True)
    # The leads, open round the cap, and the breastwork.
    edge = half - 0.05
    for (xa, ya, xb, yb) in ((-edge, -edge, edge, cap[1] + 0.1), (-edge, cap[1] + 0.1, cap[0] + 0.1, edge)):
        with b.deco():
            b.box(m, xa, xb, ya, yb, tall - 0.38, tall, _walked_stone, hide="x1 y1")
        with b.ghost(standable=True, camera=True, opaque=True):
            b.box(m, xa, xb, ya - 0.1, yb, tall - 0.4, tall, "deck")
        b.shade([m @ Vector((x, y, z)) for x in (xa, xb) for y in (ya, yb) for z in (tall - 0.12, tall - 0.04)])
    for i, (fm, length) in enumerate(side_frames(*rect)):
        # (A string course under the breastwork, its ends in the turrets.)
        with b.deco():
            b.box(m @ fm, 0.5, length - 0.5, -0.04, 0.15, tall - 0.62, tall - 0.17, "dressed")
        b.box(m @ fm, 0.0, length - 0.6, -0.6, 0.0, tall, tall + 0.9, STONE)
        for j in range(5):
            x = 2.6 + j * (length - 5.2) / 4
            b.box(m @ fm, x - 0.6, x + 0.6, -0.588, -0.012, tall + 0.9, tall + 1.9, STONE)
    for cx in (-half, half):
        for cy in (-half, half):
            # (A little out from the corner, or their backs would stand in the
            # corners of the rooms.)
            _turret(b, m @ Matrix.Translation((cx * 1.03, cy * 1.03, 0)), 2.0, tall + 2.6)
    # Up to the door.
    head, going = -half - 1.35, 0.27
    low = min(ground(x, head) for x in (-1.5, 1.5))
    for _ in range(8):      # further out the hill is lower still
        run = (st.risers(levels[0] - low) - 1) * going
        low = min(ground(x, head - run - 0.3) for x in (-1.5, 0.0, 1.5))
    deep = low - 1.2
    st.stone_flight(b, m @ Matrix.Translation((-1.5, head - (st.risers(levels[0] - low) - 1) * going, low)), levels[0] - low, 3.0, going, left=True, right=True,
                    mat="ashlar", floor=deep - low)
    b.box(m, -1.8, 1.8, head, -half + 0.05, deep - 0.1, levels[0], "ashlar")
    inside.spot("roof", 0.0, -3.0, tall)
    # The beacon's basket.
    with b.deco():
        b.cylinder(m, 1.5, 1.9, tall + 0.25, tall + 1.4, 8, "iron")
        for i in range(4):
            p = _on(TURN * i / 4 + 0.4, 1.2)
            b.cylinder(m, 0.1, 0.1, tall, tall + 0.4, 4, "iron", cx=p.x, cy=p.y)
    with b.ghost():
        b.cylinder(m, 1.7, 1.7, tall, tall + 1.4, 8, "iron")
    h.fire(b, m, (0, 0, tall + 1.3), 1.5, 3.8)
    h.light(m, (0, 0, tall + 3.0), h.FIRE_COLOR, 9.0, 60.0, flicker=True, night=False)
    h.smoke(m, (0, 0, tall + 5.0), 2.6)
    h.banner_pole(b, m @ Matrix.Translation((-half + 2.6, -half + 1.6, tall)), 5.0)
    return inside


def _turret(b, m, r, top):
    """A round turret of solid stone at a corner, under a cone."""
    with b.flags(camera=True):
        b.cylinder(m, r + 0.4, r, -3.4, 2.2, 10, STONE)
        b.cylinder(m, r, r, 2.2, top, 10, STONE)
    with b.deco():
        b.cylinder(m, r + 0.2, r + 0.2, top, top + 0.32, 10, "dressed")
        b.cylinder(m, r + 0.32, 0.0, top + 0.32, top + 4.9, 10, "slate")
        b.cylinder(m, 0.035, 0.025, top + 4.6, top + 6.0, 5, "iron")
