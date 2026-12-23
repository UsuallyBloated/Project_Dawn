# Builds pieces of the town's insides on their own, checks them and takes their
# pictures, for looking at the stairs and the furniture before a town is built
# round them.
#
#   blender --background --factory-startup --python tools/blender/shot_insides.py -- stairs <out_dir> [names] [--no-render]
#   blender --background --factory-startup --python tools/blender/shot_insides.py -- furniture <out_dir> [names]
#   blender --background --factory-startup --python tools/blender/shot_insides.py -- house <out_dir> <building,building> [--from-inside [--rooms=loft,dorm]]
#
# "house" builds a whole building of HOUSES: its storeys cut open and seen from
# above, its front, and with --from-inside what a body sees in each room.
#
# Every stair is walked, up and down again, by walk_check.py; one that cannot
# be climbed is printed as FAIL and the run exits 1. A stair or a piece of
# furniture with two faces in one plane fails too (zfight.py), and so does a
# piece drawn outside the size it says it has.

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furniture_kit as fk  # noqa: E402
import hall_kit  # noqa: E402
import house_kit as hk  # noqa: E402
import interior_kit as ik  # noqa: E402
import render_harbour_samples as rs  # noqa: E402
import stair_kit as st  # noqa: E402
import town_kit as k  # noqa: E402
import walk_check  # noqa: E402
import zfight  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RENDER = "--no-render" not in ARGS
FROM_INSIDE = "--from-inside" in ARGS
ROOMS = next((a.split("=")[1].split(",") for a in ARGS if a.startswith("--rooms=")), None)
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


# --- Whole buildings ----------------------------------------------------------------

def _town(seed, **more):
    return lambda b: hk.townhouse(b, Matrix.Identity(4), "house_%d" % seed, seed=seed, **more)


HOUSES = {
    "home_a": _town(1, w=5.7),
    "home_b": _town(2, w=6.1, floors=4, ground="ashlar", upper="plaster_ochre", roof="tile_red", left=True),
    "home_c": _town(3, w=5.3, d=8.5, ground="plaster_rose", back_from=0.0, back_door=True),
    "home_d": _town(4, w=6.7, d=9.0, floors=4, ground="ashlar_old", upper="plaster_rose", right=True, back_from=0.0),
    "shop_a": _town(5, w=6.4, ground="ashlar", upper="plaster_ochre", shop="general"),
    "shop_b": _town(6, w=6.1, shop="draper", floors=4),
    "cottage": lambda b: hk.fisher_cottage(b, k.at(0, 0, 0), "cottage", 6.0, 4.8, 2.4, 0.0, -2.0, seed=3),
}
# Where the walk to it begins, for one that does not stand on the street.
START = {"cottage": (0.6, -1.2, 2.4)}
for _name in ("counting_house", "smithy", "inn", "chapel", "watch_house", "fish_hall", "sawmill", "yard_shed"):
    HOUSES[_name] = lambda b, _n=_name: getattr(hall_kit, _n)(b, Matrix.Identity(4), _n)


def whole(b):
    """Everything of a building in one mesh, with its insides and what stands
    in them (the art agent's pieces as plain boxes)."""
    all_ = k.Builder("whole", 1)
    all_.bm.free()
    all_.bm = b.bm.copy()
    all_.mats = list(b.mats)

    def add(o, m=None):
        me = bpy.data.meshes.new("tmp")
        o.bm.to_mesh(me)
        if m is not None:
            me.transform(m)
            if m.determinant() < 0:
                me.flip_normals()
        shift = [all_._mat_index(n) for n in o.mats]
        start = len(all_.bm.faces)
        all_.bm.from_mesh(me)
        all_.bm.faces.ensure_lookup_table()
        for i in range(start, len(all_.bm.faces)):
            f = all_.bm.faces[i]
            f.material_index = shift[f.material_index]
        bpy.data.meshes.remove(me)

    doors = {}
    for i in b.insides:
        add(i.b)
        for key, m in i.pieces:
            if key in ik.MODELS:
                add(ik.MODELS[key], m)
            else:
                w, d, h = ik.ASTRA[key]
                box = k.Builder("box", 1)
                box.box(m, -w / 2, w / 2, -d / 2, d / 2, 0, h, "timber_new" if "crate" in key else "oak" if "barrel" in key else "hemp")
                add(box)
    for d in b.doors + [d for i in b.insides for d in i.b.doors]:
        for leaf in d["leaves"]:
            style, w, h = k.LEAVES[leaf["model"]]
            if leaf["model"] not in doors:
                doors[leaf["model"]] = k.Builder(leaf["model"], 1)
                k.door_leaf(doors[leaf["model"]], style, w, h)
            add(doors[leaf["model"]], Matrix.Translation(leaf["hinge"]) @ Matrix.Rotation(leaf["yaw"] + leaf["turn"], 4, "Z"))
    return all_


def check_house(name, b):
    """Walks a building from the street to every spot in it, and looks for
    flush faces through all of it."""
    good = True
    solids = [s for s in b.solids] + [s for i in b.insides for s in i.b.solids]
    walk = walk_check.Solids(solids, ground=0.0)
    pts = [c for s in solids for c in s.corners]
    bounds = (min(c.x for c in pts) - 1.5, min(c.y for c in pts) - 2.0, max(c.x for c in pts) + 1.5, max(c.y for c in pts) + 1.5)
    seen = walk.flood(START.get(name, (bounds[0] + 0.5, bounds[1] + 0.5, 0.0)), bounds, drop=0.6, limit=2000000)
    spots = [s for i in b.insides for s in i.spots]
    for what, p in spots:
        if not walk_check.reached(seen, p.x, p.y, p.z):
            print("  FAIL %s: nobody comes to %s at (%.2f, %.2f, %.2f)" % (name, what, p.x, p.y, p.z))
            good = False
    checker = zfight.Checker()
    for faces, convex, maker, _ in b.pieces:
        checker.add("outside " + maker, faces, convex, None)
    for i in b.insides:
        for faces in i.b.covers:
            checker.cover("inside", faces)
        for faces, convex, maker, _ in i.b.pieces:
            checker.add("inside " + maker, faces, convex, None)
        for key, m in i.pieces:
            if key in ik.MODELS:
                turn = m.to_3x3()
                for faces, convex, maker, _ in ik.MODELS[key].pieces:
                    checker.add(key + " " + maker, [([m @ c for c in cs], (turn @ n).normalized(), mat) for cs, n, mat in faces], convex, None)
    hits = checker.run()
    if hits:
        print("  %s: %d flush faces" % (name, len(hits)))
        zfight.report(hits, 14, False)
        good = False
    inside = sum(i.b.triangles for i in b.insides)
    stood = sum(ik.MODELS[key].triangles for i in b.insides for key, _ in i.pieces if key in ik.MODELS)
    print("%s %-10s outside %5d triangles, shell %5d, stood %3d pieces of %6d; %3d solids, %d doors, %d lamps, %d spots, walked %d" % (
        "ok  " if good else "FAIL", name, b.triangles, inside, sum(len(i.pieces) for i in b.insides), stood, len(solids),
        len(b.doors) + sum(len(i.b.doors) for i in b.insides), sum(len(i.lamps) for i in b.insides), len(spots), len(seen)))
    return good


def shoot_house(name, b, out):
    scene = bpy.context.scene
    all_ = whole(b)
    levels = sorted({round(r.z, 3) for i in b.insides for r in i.rooms})
    lamps = [l for i in b.insides for l in i.lamps]
    rooms = [r for i in b.insides for r in i.rooms]
    x0, x1 = min(r.x0 for r in rooms), max(r.x1 for r in rooms)
    y0, y1 = min(r.y0 for r in rooms), max(r.y1 for r in rooms)

    def clear():
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)

    def show(lo=None, hi=None):
        part = k.Builder("cut", 1)
        part.bm.free()
        part.bm = all_.bm.copy()
        part.mats = all_.mats
        for z, up in ((hi, True), (lo, False)):
            if z is not None:
                bmesh.ops.bisect_plane(part.bm, geom=part.bm.verts[:] + part.bm.edges[:] + part.bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1),
                                       clear_outer=up, clear_inner=not up)
        part.object()

    def light(z_from, z_to, power=1.0, near=None):
        for o in [o for o in bpy.data.objects if o.name.startswith("in_")]:
            bpy.data.objects.remove(o, do_unlink=True)
        for i, l in enumerate(lamps):
            if z_from <= l["pos"].z <= z_to and (near is None or (l["pos"] - near).length < 7.5):
                rs.point_light("in_%d" % i, l["pos"] - Vector((0, 0, 0.1)), (1.0, 0.72, 0.45), (95 if l["kind"] == "fire" else 60) * power, 0.12)

    mid = Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    for n, z in enumerate(levels):
        clear()
        show(z - 0.05, z + 2.05)
        light(z, z + 3.2)
        rs.point_light("over", mid + Vector((1.5, -1.5, z + 7.0)), (1.0, 0.95, 0.88), 900, 1.0)
        cam = rs.camera(name, tuple(mid + Vector((0.0, -3.6, z + 13.2))), mid + Vector((0, 0.15, z)), 42)
        rs.shoot(cam, os.path.join(out, "%s_%d.png" % (name, n)))
    clear()
    show()
    ground = k.Builder("ground", 1)
    ground.box(Matrix.Identity(4), -12, 18, -14, 20, -0.5, 0.0, "dressed")
    ground.object()
    light(-1, 30, 1.2)
    cam = rs.camera(name, (mid.x + 5.2, -10.5, 4.6), Vector((mid.x, 1.0, 5.2)), 30)
    rs.shoot(cam, os.path.join(out, "%s_front.png" % name))
    if FROM_INSIDE:
        # A look, not a portrait: only the lamps about the room are lit, which
        # is most of the time a picture takes.
        scene.eevee.use_raytracing = False
        scene.eevee.taa_render_samples = 16
        scene.render.resolution_x, scene.render.resolution_y = 720, 800
        for n, r in enumerate(rooms):
            if r.kind == "alcove" or (ROOMS and r.kind not in ROOMS):
                continue
            light(r.z, r.z + 3.4, 1.2, Vector((*r.mid, r.z + 1.5)))
            best = None
            for cx in (r.x0 + 0.45, r.x1 - 0.45, r.mid[0]):
                for cy in (r.y0 + 0.45, r.y1 - 0.45, r.mid[1]):
                    if (cx, cy) == tuple(r.mid) or r.over(cx, cy) < 2.1:
                        continue
                    gap = min([math.hypot(max(s.rect[0] - cx, 0, cx - s.rect[2]), max(s.rect[1] - cy, 0, cy - s.rect[3])) for s in r.stood if s.top > 1.4] + [3.0])
                    if best is None or gap > best[0]:
                        best = (gap, cx, cy)
            cam = rs.camera(name, (best[1], best[2], r.z + 1.95), Vector((r.mid[0] * 1.6 - best[1] * 0.6, r.mid[1] * 1.6 - best[2] * 0.6, r.z + 0.75)), 17)
            rs.shoot(cam, os.path.join(out, "%s_in_%02d_%s.png" % (name, n, r.kind)))
    clear()


def lights(at, reach):
    for i, (dx, dy, dz, e) in enumerate(((4.4, -3.8, 3.2, 620), (0.6, -4.0, 5.4, 420), (4.6, 2.0, 5.6, 380), (3.6, -2.0, 1.2, 130))):
        rs.point_light("lamp_%s_%d" % (at, i), (at + dx * reach, dy, dz), (1.0, 0.86, 0.68), e, 0.5)


def main():
    what, out = ARGS[0], ARGS[1]
    names = ARGS[2].split(",") if len(ARGS) > 2 else (list(STAIRS) if what == "stairs" else list(HOUSES) if what == "house" else fk.names())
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
    if what == "house":
        for name in names:
            b = k.Builder(name, 11)
            HOUSES[name](b)
            good = check_house(name, b) and good
            if RENDER:
                bpy.context.scene.render.resolution_x = 900
                bpy.context.scene.render.resolution_y = 1000
                shoot_house(name, b, out)
        if not good:
            sys.exit(1)
        return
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
