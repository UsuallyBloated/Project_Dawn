# Finds what pokes into a room from outside it: a corbel or a string course
# that comes through the wall, a neighbour's beam, a buttress. Every face drawn
# outdoors is cut to the space of each room it comes near, a little in from the
# room's linings; what is left of it, and is not hidden in something solid of
# the room's own (a chimney in its breast), would be seen in the room.
# build_coldrun.py --rooms runs it with the walk and the flush faces.

import math

from mathutils import Vector

# This far in from the linings (an outer door's threshold ends in their plane).
IN = 0.004
# Less of a face than this (square metres) is a sliver no one sees.
LEAST = 0.0004


def space(room):
    """The planes a room's space lies within, in its building's frame:
    [(normal, how far along it)]."""
    planes = [(Vector((0, 0, -1)), -(room.z + IN)), (Vector((0, 0, 1)), room.top - IN)]
    if not hasattr(room, "roof"):
        # A round one, by its twelve sides.
        r = room.x1 * math.cos(math.pi / 12) - IN
        return planes + [(Vector((math.cos(a), math.sin(a), 0)), r) for a in (2 * math.pi * i / 12 for i in range(12))]
    planes += [(Vector((-1, 0, 0)), -(room.x0 + IN)), (Vector((1, 0, 0)), room.x1 - IN),
               (Vector((0, -1, 0)), -(room.y0 + IN)), (Vector((0, 1, 0)), room.y1 - IN)]
    if room.roof:
        # Under both slopes: z - foot <= tan * how far in from the low wall.
        ridge, foot, tan = room.roof
        for way, wall in (((1, 0), room.x0), ((-1, 0), room.x1)) if ridge == "y" else (((0, 1), room.y0), ((0, -1), room.y1)):
            n = Vector((-way[0] * tan, -way[1] * tan, 1))
            planes.append((n.normalized(), (foot - tan * (way[0] * wall if ridge == "y" else way[1] * wall)) / n.length - IN))
        planes[1] = (Vector((0, 0, 1)), room.peak)
    return planes


def cut(points, planes):
    """The part of a flat polygon within `planes`."""
    for n, d in planes:
        out = []
        for i, q in enumerate(points):
            p = points[i - 1]
            a, c = n.dot(p) - d, n.dot(q) - d
            if (a > 0) != (c > 0):
                out.append(p + (q - p) * (a / (a - c)))
            if c <= 0:
                out.append(q)
        points = out
        if len(points) < 3:
            return []
    return points


def area(points):
    s = Vector((0, 0, 0))
    for i in range(1, len(points) - 1):
        s += (points[i] - points[0]).cross(points[i + 1] - points[0])
    return s.length / 2


def hulls(inside):
    """The closed solids drawn in a building's rooms, in the world's frame:
    [(low corner, high corner, planes)]."""
    out = []
    for faces, convex, *_ in inside.b.pieces:
        if convex:
            pts = [c for corners, *_ in faces for c in corners]
            lo, hi = (Vector([f(p[a] for p in pts) for a in range(3)]) for f in (min, max))
            if sorted(hi - lo)[1] > 0.3:
                out.append((lo, hi, [(n, n.dot(corners[0])) for corners, n, *_ in faces]))
    return out


def seen(points, solids):
    """The parts of a flat polygon outside every one of `solids`."""
    left = [points]
    lo, hi = (Vector([f(p[a] for p in points) for a in range(3)]) for f in (min, max))
    for low, high, planes in solids:
        if any(hi[a] < low[a] or lo[a] > high[a] for a in range(3)):
            continue
        out = []
        for part in left:
            for n, d in planes:
                past = cut(part, [(-n, -d)])
                if past:
                    out.append(past)
                part = cut(part, [(n, d)])
                if not part:
                    break
        left = out
    return left


def pokes(inside, pieces):
    """What of `pieces` [(what, faces)], in the world's frame, is seen in the
    rooms of `inside`: [(room, what, where, how much)]."""
    back = inside.m.inverted()
    rooms = [(r, space(r)) for r in inside.rooms]
    solids = hulls(inside)
    found = {}
    for what, faces in pieces:
        for corners, *_ in faces:
            pts = [back @ c for c in corners]
            lo, hi = (Vector([f(p[a] for p in pts) for a in range(3)]) for f in (min, max))
            for r, planes in rooms:
                top = r.peak if getattr(r, "roof", None) else r.top
                if lo.x > r.x1 or hi.x < r.x0 or lo.y > r.y1 or hi.y < r.y0 or lo.z > top or hi.z < r.z:
                    continue
                left = cut(pts, planes)
                if not left or area(left) <= LEAST:
                    continue
                for part in seen([inside.m @ p for p in left], solids):
                    much = area(part)
                    key = (r.kind, round(r.z, 2), what)
                    if much > LEAST and (key not in found or found[key][1] < much):
                        found[key] = (sum(part, Vector((0, 0, 0))) / len(part), much)
    return [(kind, what, mid, much) for (kind, _, what), (mid, much) in sorted(found.items(), key=lambda kv: -kv[1][1])]
