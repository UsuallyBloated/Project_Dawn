# Builds pieces of the town's insides on their own, checks them and takes their
# pictures, for looking at the stairs and the furniture before a town is built
# round them.
#
#   blender --background --factory-startup --python tools/blender/shot_insides.py -- stairs <out_dir> [names] [--no-render]
#   blender --background --factory-startup --python tools/blender/shot_insides.py -- furniture <out_dir> [names]
#
# Every stair is walked, up and down again, by walk_check.py; one that cannot
# be climbed is printed as FAIL and the run exits 1. A stair or a piece of
# furniture with two faces in one plane fails too (zfight.py), and so does a
# piece drawn outside the size it says it has.

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furniture_kit as fk  # noqa: E402
import render_harbour_samples as rs  # noqa: E402
import stair_kit as st  # noqa: E402
import town_kit as k  # noqa: E402
import walk_check  # noqa: E402
import zfight  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RENDER = "--no-render" not in ARGS
ARGS = [a for a in ARGS if not a.startswith("--")]

H0, H1 = 3.04, 2.8
STAIRS = {
    "straight": lambda b, m: st.straight(b, m, H0, st.LOOKS["limed"]),
    "straight_open": lambda b, m: st.straight(b, m, H1, st.LOOKS["oak"], under="open"),
    "dog_leg": lambda b, m: st.dog_leg(b, m, H0, st.LOOKS["compact"]),
    "dog_leg_open": lambda b, m: st.dog_leg(b, m, H1, st.LOOKS["limed"], under="open"),
    "quarter_turn": lambda b, m: st.quarter_turn(b, m, H0, st.LOOKS["green"]),
    "quarter_turn_open": lambda b, m: st.quarter_turn(b, m, H1, st.LOOKS["red"], under="open"),
    "newel_spiral": lambda b, m: spiral(b, m, False),
    "stone_spiral": lambda b, m: spiral(b, m, True),
    "tower_stair": lambda b, m: tower(b, m),
    "loft": lambda b, m: st.loft(b, m, H1, st.LOOKS["plain"]),
    "stone_flight": lambda b, m: st.stone_flight(b, m, H0, right=True),
}
WIDE = 5.2


def spiral(b, m, stone):
    """A storey of a spiral, its landing looking to -y."""
    r = 1.3
    start = -90.0 - 28.0
    st.newel_spiral(b, m @ Matrix.Translation((r, r, 0)), st.full_turn([H0]), st.LOOKS["oak"], radius=1.2, start=start, stone=stone)
    s = st.Stair(2 * r, 2 * r, (r, -0.6), (0, 1), (r, -0.6), (0, -1), st.risers(H0), H0)
    s.spiral = True
    return s


def tower(b, m):
    """The first turn of a stair round the inside of a tower's wall."""
    r = 2.4
    at = m @ Matrix.Translation((r, r, 0))
    marks = st.tower_stair(b, at, r, [("up", H0), ("rest", 50.0)], start=-90.0)
    (a0, _), (a1, _), (a2, _) = marks
    n = 24
    for i in range(n):
        t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        b.hull([at @ Vector((q * math.cos(t), q * math.sin(t), z)) for q in (r, r + 0.4) for t in (t0, t1) for z in (-0.2, 3.6 if 6 <= i <= 17 else 0.3)],
               "ashlar_old")
    walk = r - 0.55
    s = st.Stair(2 * r, 2 * r, (r + walk * math.cos(math.radians(a0 - 14)), r + walk * math.sin(math.radians(a0 - 14))), (1, 0),
                 (r + walk * math.cos(math.radians((a1 + a2) / 2)), r + walk * math.sin(math.radians((a1 + a2) / 2))), (0, 1), st.risers(H0), H0)
    s.tower = True
    return s


def figure(b, m):
    """Somebody a metre eighty tall, for the size of things."""
    with b.deco():
        b.lathe(m, [(0.0, 0.12), (0.75, 0.17), (1.0, 0.15), (1.4, 0.21), (1.5, 0.08), (1.56, 0.10), (1.7, 0.115), (1.8, 0.0)], "swatch:cloth_plum", 10)


def room_round(b, m, s, height):
    """The floor under a stair, the walls it stands against, and the floor
    above with the hole left for it."""
    y0 = 0.0
    w, back = s.width, s.length
    b.box(m, -0.3, WIDE - 0.5, -2.2, back + 1.6, -0.25, 0.0, "floor_oak")
    b.drawn = False       # the floor above is only stood on: it would hide the stair's head
    _above(b, m, s, height, y0, w, back)
    b.drawn = True
    _walls(b, m, s, height, w, back)


def _above(b, m, s, height, y0, w, back):
    if hasattr(s, "tower"):
        return
    spiral_ = hasattr(s, "spiral")
    for (xa, xb, ya, yb) in ((-0.3, WIDE - 0.6, -2.2, y0), (w + 0.004, WIDE - 0.6, y0, back), (-0.3, WIDE - 0.6, back + 0.004, back + 1.6)):
        if spiral_ and ya < 0:
            # The floor comes in to the landing's edge.
            b.hull([m @ Vector((x, y, z)) for (x, y) in ((-0.3, -2.2), (WIDE - 0.6, -2.2), (WIDE - 0.6, -0.4), (w * 0.5 + 0.52, 0.17), (w * 0.5 - 0.52, 0.17), (-0.3, -0.02))
                    for z in (height - 0.22, height)], "floor_oak")
            continue
        b.box(m, xa + (0.012 if xa > 0 else 0.0), xb, ya, yb, height - 0.22, height, "floor_oak")


def _walls(b, m, s, height, w, back):
    if hasattr(s, "tower") or hasattr(s, "spiral"):
        return
    # The walls it stands against: the left one, and the back's where a
    # landing or winders are.
    b.box(m, -0.4, 0.0, -2.1, back + (0.0 if s.head_way == (0, 1) else 0.2), -0.2, height - 0.23, "limewash")
    if s.head_way != (0, 1):
        b.box(m, 0.0, w, back, back + 0.2, -0.2, height - 0.23, "limewash")
    if s.head_way == (0, -1):
        b.box(m, w, w + 0.02, back - 2.0, back, -0.2, height - 0.23, "limewash")


def shown(name):
    b = k.Builder("stair_" + name, 7)
    m = Matrix.Identity(4)
    s = STAIRS[name](b, m)
    room_round(b, m, s, s.height)
    return b, m, s


def check(name, b, s):
    solids = walk_check.Solids(b.solids, ground=-5.0)
    bounds = (-0.2, -2.0, WIDE - 0.8, s.length + 1.4)
    up = solids.flood((*s.foot, 0.0), bounds)
    head = walk_check.reached(up, *s.head, s.height)
    down = solids.flood((*s.head, s.height), bounds)
    foot = walk_check.reached(down, *s.foot, 0.0)
    ok = head and foot
    if not ok:
        print("  the way up ends %.2f m up, the way down %.2f m up" % (max((h for _, _, h in up), default=-999) / 100.0,
                                                                       min((h for _, _, h in down), default=99900) / 100.0))
    print("%s %-18s %4d triangles %3d solids, %d risers of %.3f m, %.2f x %.2f m, up %s down %s" % (
        "ok  " if ok else "FAIL", name, b.triangles, len(b.solids), s.risers, s.height / s.risers, s.width, s.length, head, foot))
    return not flush(name, b) and ok


def flush(name, b):
    """Prints and counts the faces of what a Builder drew that lie in one
    plane with another's."""
    checker = zfight.Checker()
    for faces, convex, maker, loose in b.pieces:
        checker.add("%s %s" % (name, maker), faces, convex, None)
    hits = checker.run()
    if hits:
        print("  %s: %d flush faces" % (name, len(hits)))
        zfight.report(hits, 12, False)
    return len(hits)


def furniture(name):
    """A piece on its own: drawn, checked, and what was drawn."""
    b = k.Builder("in_" + name, 7)
    fk.build(b, name)
    p = fk.PIECES[name]
    pts = [v.co for v in b.bm.verts]
    lo = Vector((min(c.x for c in pts), min(c.y for c in pts), min(c.z for c in pts)))
    hi = Vector((max(c.x for c in pts), max(c.y for c in pts), max(c.z for c in pts)))
    w, d, _ = p.size
    y0, y1 = (-d, 0.0) if p.stands in ("wall", "hang") else (-d / 2, d / 2)
    over = max(-w / 2 - lo.x, hi.x - w / 2, y0 - lo.y, hi.y - y1)
    ok = over < 0.2 and (p.stands in ("hang", "ceiling") or lo.z > -0.031)
    ok = not flush(name, b) and ok
    print("%s %-18s %4d triangles, drawn %.2f..%.2f x %.2f..%.2f x %.2f..%.2f, says %s %s" % (
        "ok  " if ok else "FAIL", name, b.triangles, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z, p.size, p.stands))
    return ok, b, lo, hi


def shoot_furniture(name, b, lo, hi, out):
    """Its picture, on a floor and against a wall if it stands at one."""
    p = fk.PIECES[name]
    m = Matrix.Identity(4)
    room = k.Builder("room", 3)
    drop = lo.z - 0.5 if hi.z < 0.6 and p.stands in ("hang", "ceiling") else 0.0
    room.box(m, -4, 4, -5, 0.3 if p.stands in ("wall", "hang") else 4, drop - 0.3, drop - 0.022, "floor_oak")
    if p.stands in ("wall", "hang"):
        room.box(m, -4, 4, 0.004, 0.2, drop - 0.3, drop + 3.2, "limewash")
    b.object()
    room.object()
    mid = (lo + hi) / 2
    size = (hi - lo).length
    for i, (dx, dy, dz, e) in enumerate(((1.5, -2.0, 2.2, 160), (-2.0, -1.6, 1.4, 90))):
        rs.point_light("lamp_%d" % i, mid + Vector((dx, dy, dz)), (1.0, 0.9, 0.78), e, 0.4)
    away = Vector((0.55, -1.0, 0.55)).normalized() * (size * 1.55 + 0.35)
    cam = rs.camera(name, tuple(mid + away), mid, 45)
    rs.shoot(cam, os.path.join(out, "in_%s.png" % name))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def lights(at, reach):
    for i, (dx, dy, dz, e) in enumerate(((4.4, -3.8, 3.2, 620), (0.6, -4.0, 5.4, 420), (4.6, 2.0, 5.6, 380), (3.6, -2.0, 1.2, 130))):
        rs.point_light("lamp_%s_%d" % (at, i), (at + dx * reach, dy, dz), (1.0, 0.86, 0.68), e, 0.5)


def main():
    what, out = ARGS[0], ARGS[1]
    names = ARGS[2].split(",") if len(ARGS) > 2 else (list(STAIRS) if what == "stairs" else fk.names())
    if len(names) == 1 and "/" in names[0]:      # "2/3": the second third of them
        part, of = (int(n) for n in names[0].split("/"))
        names = (list(STAIRS) if what == "stairs" else fk.names())[part - 1::of]
    os.makedirs(out, exist_ok=True)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    k.glow_material("fire", (1.0, 0.5, 0.15), 30.0)
    good = True
    if RENDER:
        rs.render_setup()
        bpy.context.scene.render.resolution_x = 1000
        bpy.context.scene.render.resolution_y = 900
        bpy.context.scene.eevee.taa_render_samples = 32
        rs.world()
        bpy.context.scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    if what == "furniture":
        if RENDER:
            bpy.context.scene.render.resolution_x = 520
            bpy.context.scene.render.resolution_y = 460
        for name in names:
            ok, b, lo, hi = furniture(name)
            good = ok and good
            if RENDER:
                shoot_furniture(name, b, lo, hi, out)
        if not good:
            sys.exit(1)
        return
    for name in names:
        b, m, s = shown(name)
        good = check(name, b, s) and good
        if not RENDER:
            continue
        figure(b, k.at(s.foot[0] + (1.25 if s.width < 3 else 0.6), s.foot[1] - 0.3, 0.0))
        ob = b.object()
        lights(0.0, 1.0)
        mid = Vector((s.width * 0.55, s.length * 0.4, 1.75))
        cam = rs.camera(name, (3.9 + s.width * 0.5, -3.9, 2.9), mid, 29)
        rs.shoot(cam, os.path.join(out, "%s.png" % name))
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        del ob
    if not good:
        sys.exit(1)


main()
