# Measures a posed character: how straight a leg is, where the knee sits, what touches the
# ground, whether an arm has sunk into the body. The clip builder uses these as its checks,
# so a retuned number that stretches a leg or lifts a planted foot fails the build instead
# of reaching the game.
#
# Everything is read from the pose as the scene's current frame has it; nothing is changed.

import math

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


class Measure:
    def __init__(self, rig):
        self.rig = rig
        body = rig.body
        names = {g.index: g.name for g in body.vertex_groups}
        # the bone each vertex follows most
        self.top = [names[max(v.groups, key=lambda g: g.weight).group] if v.groups else ""
                    for v in body.data.vertices]

    def _points(self):
        ev = self.rig.body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = ev.to_mesh()
        try:
            return ([ev.matrix_world @ v.co for v in mesh.vertices],
                    [tuple(p.vertices) for p in mesh.polygons])
        finally:
            ev.to_mesh_clear()

    def lowest(self, prefixes=None, side=None):
        """Lowest point of the body, or of the part that follows bones named `prefixes` on
        `side` ("L" or "R")."""
        points, _ = self._points()
        best = 9.0
        for i, p in enumerate(points):
            name = self.top[i]
            if prefixes is not None and not name.startswith(prefixes):
                continue
            if side is not None and (name.count(".") < 1 or name.split(".")[1][:1] != side):
                continue
            best = min(best, p.z)
        return best

    def leg(self, side, leg_len):
        """How a leg stands: straightness (hip to ankle over the leg's rest length; past 1.0
        it has been stretched), the knee's bend in degrees, how far the knee sits off the line
        from hip to ankle seen from the front (more than 0 is away from the centre line), and
        the thigh's and shin's angles ahead of straight down."""
        rig = self.rig
        hip, knee, ankle = (rig.world("DEF-thigh." + side), rig.world("DEF-shin." + side),
                            rig.world("DEF-foot." + side))
        along = (knee - hip).dot(ankle - hip) / (ankle - hip).length_squared
        off = knee - (hip + (ankle - hip) * along)
        outward = off.x if side == "L" else -off.x
        return {
            "straight": (hip - ankle).length / leg_len,
            "knee": 180.0 - math.degrees((hip - knee).angle(ankle - knee)),
            "knee_out": outward,
            "thigh": math.degrees(math.atan2(-(knee.y - hip.y), hip.z - knee.z)),
            "shin": math.degrees(math.atan2(-(ankle.y - knee.y), knee.z - ankle.z)),
            "ankle_ahead": -(ankle.y - hip.y),
            "ankle_z": ankle.z,
        }

    def pitch(self, bone):
        """Degrees a bone points below level, seen from the side."""
        pb = self.rig.bones[bone]
        v = self.rig.arm.matrix_world.to_3x3() @ (pb.tail - pb.head)
        return math.degrees(math.atan2(-v.z, -v.y))

    # ---- an arm inside the body ---------------------------------------------

    CORE = ("DEF-spine", "DEF-pelvis", "DEF-thigh", "DEF-breast", "DEF-shoulder")
    ARM = ("DEF-hand", "DEF-forearm")
    RAYS = [Vector(d).normalized() for d in (
        (1.0, 0.13, 0.07), (-1.0, 0.11, 0.05), (0.09, 1.0, 0.12),
        (0.07, -1.0, 0.10), (0.11, 0.06, 1.0), (0.08, 0.12, -1.0))]

    def _inside(self, tree, point):
        """Whether a point is inside the trunk: a ray that leaves a closed shape crosses its
        surface an odd number of times. The trunk has holes where the limbs were cut away,
        so six rays vote."""
        votes = 0
        for ray in self.RAYS:
            origin, crossings = point, 0
            while crossings < 32:
                hit = tree.ray_cast(origin, ray)[0]
                if hit is None:
                    break
                crossings += 1
                origin = hit + ray * 1e-5
            votes += crossings % 2
        return votes >= 5

    def arm_clip(self, side=None):
        """How deep the forearms and hands sink into the trunk, head and thighs:
        (metres, which arm part in which body part); of the arm on `side` ("L" or "R") only,
        where one is given."""
        points, polys = self._points()
        faces = [f for f in polys if all(self.top[i].startswith(self.CORE) for i in f)]
        tree = BVHTree.FromPolygons(points, faces)
        worst, where = 0.0, "-"
        for i, name in enumerate(self.top):
            if not name.startswith(self.ARM) or side is not None and name.split(".")[1][:1] != side:
                continue
            if not self._inside(tree, points[i]):
                continue
            hit, _, face, dist = tree.find_nearest(points[i])
            if hit is not None and dist > worst:
                worst, where = dist, name + " in " + self.top[faces[face][0]]
        return worst, where


    LOWER_LEG = ("DEF-shin", "DEF-foot", "DEF-toe")

    def leg_clip(self):
        """How deep one lower leg (shin, foot and toes) sinks into the other: (metres, which
        part in which). Sitting cross-legged, the shins cross and each foot lies under the other
        knee."""
        points, polys = self._points()
        worst, where = 0.0, "-"
        for side, other in (("L", "R"), ("R", "L")):
            mine = [n.startswith(self.LOWER_LEG) and n.split(".")[1][:1] == side if "." in n else False
                    for n in self.top]
            theirs = [n.startswith(self.LOWER_LEG) and n.split(".")[1][:1] == other if "." in n else False
                      for n in self.top]
            faces = [f for f in polys if all(theirs[i] for i in f)]
            tree = BVHTree.FromPolygons(points, faces)
            for i, name in enumerate(self.top):
                if not mine[i] or not self._inside(tree, points[i]):
                    continue
                hit, _, face, dist = tree.find_nearest(points[i])
                if hit is not None and dist > worst:
                    worst, where = dist, name + " in " + self.top[faces[face][0]]
        return worst, where


def half_frames(frames):
    """Every half frame of a clip `frames` long, as (frame, subframe, share of the clip)."""
    for k in range(2 * frames):
        yield k // 2, 0.5 * (k % 2), k / (2.0 * frames)
