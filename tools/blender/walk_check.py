# Walks a body through what the kit has built, by the game's own rule for one
# (server world/obstacles.rs, client scripts/zone/zone_obstacles.gd): a solid
# is a wall when its top is more than a step above the feet and its underside
# lower than the head, and a wall keeps the body's middle BODY_RADIUS from its
# outline; any other top within a step is a floor. Every door stands open.
#
# This is the builder's own check, on a grid, so a stair or a room nobody can
# get through fails in seconds and before anything is exported. The proof is
# the server's (obstacles_content.rs), on the exported file and with the real
# movement step.

import math

RADIUS = 0.4
HEIGHT = 2.0
STEP = 0.5
SLACK = 0.012       # a body kept this much further off than it must be
CELL = 1.0          # the solids' grid
GRID = 0.05         # the walk's


def _hull(points):
    pts = sorted(set((round(x, 4), round(y, 4)) for x, y in points))
    if len(pts) < 3:
        return pts

    def half(seq):
        out = []
        for p in seq:
            while len(out) >= 2 and (out[-1][0] - out[-2][0]) * (p[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0]) <= 1e-9:
                out.pop()
            out.append(p)
        return out

    lower, upper = half(pts), half(reversed(pts))
    return lower[:-1] + upper[:-1]


class Solids:
    """The solids of one or more Builders as the obstacle bake makes them."""

    def __init__(self, solids, ground=0.0):
        self.ground = ground
        self.prisms = []
        self.cells = {}
        for s in solids:
            if s.door:
                continue
            outline = _hull([(c.x, c.y) for c in s.corners])
            if len(outline) < 3:
                continue
            base, top = min(c.z for c in s.corners), max(c.z for c in s.corners)
            xs, ys = [p[0] for p in outline], [p[1] for p in outline]
            i = len(self.prisms)
            self.prisms.append((outline, base, top, min(xs), min(ys), max(xs), max(ys)))
            r = RADIUS + SLACK
            for cx in range(math.floor((min(xs) - r) / CELL), math.floor((max(xs) + r) / CELL) + 1):
                for cy in range(math.floor((min(ys) - r) / CELL), math.floor((max(ys) + r) / CELL) + 1):
                    self.cells.setdefault((cx, cy), []).append(i)

    def near(self, x, y):
        return self.cells.get((math.floor(x / CELL), math.floor(y / CELL)), ())

    @staticmethod
    def _inside(p, x, y):
        outline, _, _, x0, y0, x1, y1 = p
        if not (x0 <= x <= x1 and y0 <= y <= y1):
            return False
        for i in range(len(outline)):
            (ax, ay), (bx, by) = outline[i - 1], outline[i]
            if (bx - ax) * (y - ay) - (by - ay) * (x - ax) < 0:
                return False
        return True

    @staticmethod
    def _gap(p, x, y):
        """From the point to the outline, 0 inside it."""
        if Solids._inside(p, x, y):
            return 0.0
        best = math.inf
        outline = p[0]
        for i in range(len(outline)):
            (ax, ay), (bx, by) = outline[i - 1], outline[i]
            dx, dy = bx - ax, by - ay
            t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            best = min(best, math.hypot(x - ax - t * dx, y - ay - t * dy))
        return best

    def floor(self, x, y, feet):
        """What a body at (x, y), its feet at `feet`, stands on."""
        best = self.ground if self.ground <= feet + STEP else -math.inf
        for i in self.near(x, y):
            p = self.prisms[i]
            if best < p[2] <= feet + STEP + 1e-6 and self._inside(p, x, y):
                best = p[2]
        return best

    def free(self, x, y, feet):
        """Whether a body stands clear of every wall there."""
        for i in self.near(x, y):
            p = self.prisms[i]
            if p[1] < feet + HEIGHT and p[2] > feet + STEP + 1e-6 and self._gap(p, x, y) < RADIUS + SLACK:
                return False
        return True

    def flood(self, start, bounds, drop=0.6, limit=400000):
        """Every (x, y, feet) a body walks to from `start` inside the box
        `bounds` (x0, y0, x1, y1), on a grid: {(i, j, height in cm)}."""
        x0, y0, x1, y1 = bounds
        sx, sy, sz = start
        i, j = round(sx / GRID), round(sy / GRID)
        feet = self.floor(i * GRID, j * GRID, sz + 0.05)
        seen = set()
        if not self.free(i * GRID, j * GRID, feet):
            return seen
        first = (i, j, round(feet * 100))
        seen.add(first)
        stack = [(i, j, feet)]
        while stack and len(seen) < limit:
            i, j, feet = stack.pop()
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a, c = i + di, j + dj
                x, y = a * GRID, c * GRID
                if not (x0 <= x <= x1 and y0 <= y <= y1):
                    continue
                z = self.floor(x, y, feet)
                if z < feet - drop:
                    continue
                key = (a, c, round(z * 100))
                # A step is judged from the floor it leaves, as the movement
                # step judges it (on the way down a stair the head is still
                # up), and the body stands clear where it ends.
                if key in seen or not self.free(x, y, feet) or (z != feet and not self.free(x, y, z)):
                    continue
                seen.add(key)
                stack.append((a, c, z))
        return seen


def reached(seen, x, y, z, within=0.25, up=0.3):
    """Whether a flood came to (x, y, z), or as near as `within`."""
    r = math.ceil(within / GRID)
    i, j = round(x / GRID), round(y / GRID)
    lo, hi = round((z - up) * 100), round((z + up) * 100)
    for (a, c, h) in seen:
        if lo <= h <= hi and abs(a - i) <= r and abs(c - j) <= r:
            return True
    return False
