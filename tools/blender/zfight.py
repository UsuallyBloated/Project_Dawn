# Flush faces in a Blender-built town: two faces of different pieces that lie
# in one plane, face the same way and overlap. They flicker in the game,
# because the depth buffer cannot say which is in front. The town is boxes,
# prisms and cylinders placed by numbers, so a flush face is one careless
# number away (a wall's end in the plane of the next wall's face, two beams
# meeting at a corner, a floor laid exactly on the ground).
#
# The rules are those of tools/check_zone_zfight.gd, which checks the
# procedural scenery the same way:
#
#   FLUSH   two faces of different pieces, facing the same way, within
#           PLANE_GAP of one plane, overlapping by MIN_OVERLAP or more,
#           somewhere no other piece covers (a point NUDGE off the faces is
#           in the open).
#   GROUND  a face that looks up and lies in the ground's surface.
#   STACKED a loose object (a crate, a barrel, a bollard: the Builder's
#           loose()) sunk more than STACK_DEPTH into any other solid, as when
#           a heap of cargo drops one crate inside another.
#
# The ground covers too: a point under it is out of sight.
# Faces that meet back to back (a box standing on a box) face opposite ways
# and are never compared. Every piece the Builder makes with hull() is convex,
# so "covered" is exact: the point is inside a piece when it is behind every
# one of its faces.
#
# The fix for a hit is in the script that placed the piece: stand one of the
# two proud or set it back by a few centimetres (low_poly.gd's header has the
# rule), or end one short of the other.

import math

from mathutils import Vector

# Two faces this close to one plane (metres) share it.
PLANE_GAP = 0.008
# ...when their normals agree this closely.
SAME_WAY = 0.9995
# An overlap smaller than this (square metres) is a seam, not a fight.
MIN_OVERLAP = 0.004
# How far off a face a point is taken, to ask whether a piece covers it.
NUDGE = 0.02
# How far a corner of an overlap is drawn towards its middle before it is
# asked whether a piece covers it there.
INSET = 0.15
# Normals and plane offsets are sorted into buckets this fine; a value within
# its slack of a bucket's edge goes into the bucket on both sides, so two
# faces that share a plane always share a bucket.
NORMAL_GRID = 40.0
NORMAL_SLACK = 0.002
OFFSET_CELL = 0.05
# The grid faces and pieces are indexed on (metres).
CELL = 4.0
# How far a loose object may sink into another solid before it is stacked
# inside it (a barrel's foot in the paving is fine).
STACK_DEPTH = 0.03


class Face:
    __slots__ = ("piece", "pts", "n", "d", "lo", "hi", "mat")

    def __init__(self, piece, pts, n, mat):
        self.piece = piece
        self.pts = pts
        self.n = n
        self.d = n.dot(pts[0])
        self.lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        self.hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        self.mat = mat


class Piece:
    """One convex solid (planes given) or one sheet (planes None)."""
    __slots__ = ("part", "index", "planes", "lo", "hi", "pts", "loose")

    def __init__(self, part, index, planes, pts, loose=None):
        self.part = part
        self.index = index
        self.planes = planes
        self.pts = pts
        self.loose = loose
        self.lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        self.hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))

    def holds(self, p):
        if self.planes is None:
            return False
        if not (self.lo.x <= p.x <= self.hi.x and self.lo.y <= p.y <= self.hi.y and self.lo.z <= p.z <= self.hi.z):
            return False
        for n, d in self.planes:
            if n.dot(p) - d > 1e-5:
                return False
        return True


def _keys(v, grid, slack):
    s = v * grid + 0.5
    k = math.floor(s)
    frac = s - k
    out = [k]
    if frac < slack * grid:
        out.append(k - 1)
    elif frac > 1.0 - slack * grid:
        out.append(k + 1)
    return out


def _cells(lo, hi, pad=0.0):
    for x in range(math.floor((lo.x - pad) / CELL), math.floor((hi.x + pad) / CELL) + 1):
        for y in range(math.floor((lo.y - pad) / CELL), math.floor((hi.y + pad) / CELL) + 1):
            for z in range(math.floor((lo.z - pad) / CELL), math.floor((hi.z + pad) / CELL) + 1):
                yield (x, y, z)


def _basis(n):
    t = Vector((1, 0, 0)) if abs(n.x) < 0.9 else Vector((0, 1, 0))
    t = (t - n * t.dot(n)).normalized()
    return t, n.cross(t)


def _area(poly):
    a = 0.0
    for i in range(len(poly)):
        x0, y0 = poly[i]
        x1, y1 = poly[(i + 1) % len(poly)]
        a += x0 * y1 - x1 * y0
    return a / 2.0


def _clip(subject, clip):
    """The part of convex `subject` inside convex counter-clockwise `clip`."""
    out = subject
    for i in range(len(clip)):
        if not out:
            break
        ax, ay = clip[i]
        bx, by = clip[(i + 1) % len(clip)]
        inp, out = out, []

        def side(p):
            return (bx - ax) * (p[1] - ay) - (by - ay) * (p[0] - ax)

        for j in range(len(inp)):
            p, q = inp[j], inp[(j + 1) % len(inp)]
            sp, sq = side(p), side(q)
            if sp >= 0:
                out.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def _overlap(pa, pb):
    if any(pa.lo[i] > pb.hi[i] or pb.lo[i] > pa.hi[i] for i in range(3)):
        return 0.0
    depth = math.inf
    for n, _d in pa.planes + pb.planes:
        a = [n.dot(p) for p in pa.pts]
        b = [n.dot(p) for p in pb.pts]
        depth = min(depth, min(max(a), max(b)) - max(min(a), min(b)))
        if depth <= 0.0:
            return 0.0
    return depth


def _ccw(poly):
    return poly if _area(poly) >= 0 else poly[::-1]


class Checker:
    def __init__(self, ground=None):
        self.faces = []
        self.pieces = []
        self.ground = ground
        self._piece_grid = {}

    def add(self, part, faces, convex, loose=None):
        """A piece: faces as [(points, normal, material)], convex when it is a
        closed hull (its faces' planes bound it), `loose` the id of the loose
        object it is part of."""
        pts = [p for f in faces for p in f[0]]
        planes = [(n, n.dot(fp[0])) for (fp, n, _m) in faces] if convex else None
        piece = Piece(part, len(self.pieces), planes, pts, loose)
        self.pieces.append(piece)
        if convex:
            for c in _cells(piece.lo, piece.hi):
                self._piece_grid.setdefault(c, []).append(piece)
        for fp, n, mat in faces:
            if len(fp) >= 3:
                self.faces.append(Face(piece, fp, n, mat))

    def cover(self, part, faces):
        """A solid that is not drawn as one but hides what is in it (a floor
        between two storeys, a partition: what is seen of them is the rooms'
        linings)."""
        piece = Piece(part, -1, [(n, n.dot(fp[0])) for (fp, n, _m) in faces], [p for f in faces for p in f[0]])
        for c in _cells(piece.lo, piece.hi):
            self._piece_grid.setdefault(c, []).append(piece)

    def add_inside(self, inside, models=None):
        """A building's rooms (interior_kit.py `Inside`): their linings, and
        with `models` (its MODELS) the furniture and stairs that stand in
        them."""
        for faces in inside.b.covers:
            self.cover("inside", faces)
        for faces, convex, maker, _ in inside.b.pieces:
            self.add("inside " + maker, faces, convex, None)
        for key, m in inside.pieces if models else ():
            if key in models:
                turn = m.to_3x3()
                for faces, convex, maker, _ in models[key].pieces:
                    self.add(key + " " + maker, [([m @ c for c in cs], (turn @ n).normalized(), mat) for cs, n, mat in faces], convex, None)

    def covered(self, p):
        if self.ground is not None and p.z < self.ground(p.x, p.y) - 0.005:
            return True
        cell = (math.floor(p.x / CELL), math.floor(p.y / CELL), math.floor(p.z / CELL))
        for piece in self._piece_grid.get(cell, ()):
            if piece.holds(p):
                return True
        return False

    def _open_samples(self, n, t, b, d, poly):
        """The points of an overlap (a 2D polygon in the plane) a piece does
        not cover, taken NUDGE off the plane."""
        cx = sum(p[0] for p in poly) / len(poly)
        cy = sum(p[1] for p in poly) / len(poly)
        samples = [(cx, cy)]
        for (x, y) in poly:
            dx, dy = cx - x, cy - y
            ln = math.hypot(dx, dy)
            step = min(INSET, ln * 0.45)
            samples.append((x + dx / ln * step, y + dy / ln * step) if ln > 1e-6 else (x, y))
        out = []
        for (x, y) in samples:
            p = n * (d + NUDGE) + t * x + b * y
            if not self.covered(p):
                out.append(p)
        return out

    def run(self):
        """Every hit: [(kind, point, area, face_a, face_b)]."""
        buckets = {}
        for i, f in enumerate(self.faces):
            ks = [(a, b2, c, e) for a in _keys(f.n.x, NORMAL_GRID, NORMAL_SLACK)
                  for b2 in _keys(f.n.y, NORMAL_GRID, NORMAL_SLACK)
                  for c in _keys(f.n.z, NORMAL_GRID, NORMAL_SLACK)
                  for e in _keys(f.d, 1.0 / OFFSET_CELL, PLANE_GAP)]
            for key in ks:
                for cell in _cells(f.lo, f.hi, PLANE_GAP):
                    buckets.setdefault(key + cell, []).append(i)
        seen = set()
        hits = []
        for members in buckets.values():
            if len(members) < 2:
                continue
            for ai in range(len(members)):
                fa = self.faces[members[ai]]
                for bi in range(ai + 1, len(members)):
                    ia, ib = members[ai], members[bi]
                    pair = (ia, ib) if ia < ib else (ib, ia)
                    if pair in seen:
                        continue
                    seen.add(pair)
                    fb = self.faces[members[bi]]
                    if fa.piece is fb.piece:
                        continue
                    hit = self._flush(fa, fb)
                    if hit is not None:
                        hits.append(hit)
        if self.ground is not None:
            for f in self.faces:
                hit = self._on_ground(f)
                if hit is not None:
                    hits.append(hit)
        return hits

    def stacked(self):
        """Every loose object sunk into another solid: [(point, depth, a, b)].
        Two convex pieces overlap by the least overlap of their shadows on
        the normals of both pieces' faces (a separating plane among those
        shows they do not touch)."""
        hits = []
        seen = set()
        for pa in self.pieces:
            if pa.loose is None or pa.planes is None:
                continue
            for cell in _cells(pa.lo, pa.hi):
                for pb in self._piece_grid.get(cell, ()):
                    if pb is pa or pb.index < 0 or pb.loose == pa.loose:
                        continue
                    key = (min(pa.index, pb.index), max(pa.index, pb.index))
                    if key in seen:
                        continue
                    seen.add(key)
                    depth = _overlap(pa, pb)
                    if depth > STACK_DEPTH:
                        c = sum(pa.pts, Vector()) / len(pa.pts)
                        hits.append((c, depth, pa, pb))
        return hits

    def _flush(self, fa, fb):
        if fa.n.dot(fb.n) < SAME_WAY:
            return None
        for i in range(3):
            if fa.lo[i] > fb.hi[i] + PLANE_GAP or fb.lo[i] > fa.hi[i] + PLANE_GAP:
                return None
        if max(abs(fa.n.dot(p) - fa.d) for p in fb.pts) > PLANE_GAP:
            return None
        t, b = _basis(fa.n)
        pa = _ccw([(p.dot(t), p.dot(b)) for p in fa.pts])
        pb = _ccw([(p.dot(t), p.dot(b)) for p in fb.pts])
        inter = _clip(pb, pa)
        if len(inter) < 3:
            return None
        area = abs(_area(inter))
        if area < MIN_OVERLAP:
            return None
        open_pts = self._open_samples(fa.n, t, b, fa.d, inter)
        if not open_pts:
            return None
        return ("FLUSH", open_pts[0] - fa.n * NUDGE, area, fa, fb)

    def _on_ground(self, f):
        if f.n.z < 0.999:
            return None
        for p in f.pts:
            if abs(p.z - self.ground(p.x, p.y)) > PLANE_GAP:
                return None
        c = sum(f.pts, Vector()) / len(f.pts)
        if self.covered(c + f.n * NUDGE):
            return None
        return ("GROUND", c, 0.0, f, None)


def _box(f):
    return "[%.2f..%.2f, %.2f..%.2f, %.2f..%.2f]" % (f.lo.x, f.hi.x, f.lo.y, f.hi.y, f.lo.z, f.hi.z)


def report(hits, limit=40, verbose=False):
    """Prints the hits, the first `limit` of them in full, and returns their
    count. `verbose` adds each face's extent."""
    for kind, p, area, fa, fb in hits[:limit]:
        if verbose:
            print("    faces %s and %s" % (_box(fa), _box(fb) if fb is not None else "-"))
        if fb is None:
            print("  %s %s piece %d (%s) at map (%.2f, %.2f, %.2f)" % (
                kind, fa.piece.part, fa.piece.index, fa.mat, p.x, p.y, p.z))
        else:
            print("  %s %s piece %d (%s) and %s piece %d (%s) at map (%.2f, %.2f, %.2f), %.3f m2, normal (%.2f, %.2f, %.2f)" % (
                kind, fa.piece.part, fa.piece.index, fa.mat, fb.piece.part, fb.piece.index, fb.mat,
                p.x, p.y, p.z, area, fa.n.x, fa.n.y, fa.n.z))
    if len(hits) > limit:
        print("  ... and %d more" % (len(hits) - limit))
    return len(hits)
