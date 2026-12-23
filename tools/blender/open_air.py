# Finds what in the town's rooms is seen from the open air: through an arch with
# no door in it, over a tower's breastwork, under a roof on posts. The game stops
# drawing a room some fifty metres off, where its windows have turned to painted
# glass and its doors are a hand high (scripts/zone/zone_insides.gd). What stands
# in the open has nothing before it, and is drawn from as far off as the street.
#
# build_coldrun.py runs it over the finished town, every door of it shut.

import math

from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Seen from this far off, a thing is seen from beyond where its room is drawn
# (short of zone_insides.gd PIECE_RANGE, so nothing is missed by a metre).
FAR = 44.0
# The ways looked: round the compass, and from below to well above (a tower's
# head is looked down on from the keep's).
WAYS = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
        for e in (math.radians(d) for d in (-18, -9, -4, 0, 4, 9, 18, 32))
        for a in (2 * math.pi * i / 24 for i in range(24))]
# An eye is at least this high over the ground, metres.
EYE = 0.8
# A leaf hangs this short of its frame at most, metres.
CRACK = 0.02
# Faces smaller than this (square metres) do not decide for a building's walls.
LEAST = 0.25


class Sky:
    """Everything drawn in the town but its furniture, and what lies open."""

    def __init__(self, parts, ground):
        self.ground = ground
        corners, faces = [], []

        def add(points):
            faces.append(range(len(corners), len(corners) + len(points)))
            corners.extend(points)

        for b in parts:
            for made in [b] + [i.b for i in b.insides]:
                for f in made.bm.faces:
                    add([v.co.copy() for v in f.verts])
            for d in b.doors + [d for i in b.insides for d in i.b.doors]:
                for leaf in d["leaves"]:
                    way, up = Vector((math.cos(leaf["yaw"]), math.sin(leaf["yaw"]), 0)), Vector((0, 0, 1))
                    foot, (wide, tall, _) = Vector(leaf["hinge"]), leaf["size"]
                    # (The cracks round a leaf are no way to see a room.)
                    add([foot + way * x + up * z for x, z in ((-CRACK, -CRACK), (wide + CRACK, -CRACK), (wide + CRACK, tall + CRACK), (-CRACK, tall + CRACK))])
        self.tree = BVHTree.FromPolygons(corners, faces)

    def sees(self, p, normal=None):
        """Whether an eye far off sees the point `p` (from the side `normal`)."""
        for way in WAYS:
            if normal is not None and way.dot(normal) < 0.08:
                continue
            eye = p + way * FAR
            if eye.z > self.ground(eye.x, eye.y) + EYE and self.tree.ray_cast(p, way, FAR)[0] is None:
                return True
        return False


def middles(b):
    """The middle and the top of a model, in its own frame."""
    lo, hi = (Vector([f(v.co[a] for v in b.bm.verts) for a in range(3)]) for f in (min, max))
    mid = (lo + hi) / 2
    return [mid, Vector((mid.x, mid.y, hi.z - 0.01))]


def look(sky, inside, middle_of):
    """What of a building's inside lies open: its rooms (whether any wall or
    floor of them does), and which of the pieces in it, by number.
    `middle_of(key)` gives the points a model is looked for by."""
    rooms = any(f.calc_area() >= LEAST and sky.sees(f.calc_center_median() + f.normal * 0.02, f.normal) for f in inside.b.bm.faces)
    pieces = {n for n, (key, m) in enumerate(inside.pieces) if any(sky.sees(m @ p) for p in middle_of(key))}
    return rooms, pieces
