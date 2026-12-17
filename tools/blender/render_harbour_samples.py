# Builds the harbour town's sample buildings with town_kit.py into a small
# scene of the harbour under the Anvil (a slice of the quay, the street above
# it, a pier, the stilts at the river mouth, a stretch of wall with the Charter
# Gate, and the keep on its rock), and renders it.
#
#   blender --background --factory-startup --python tools/blender/render_harbour_samples.py -- <out_dir> [shots] [--blend <file>] [--test]
#
# shots: a comma list of hero, street, quay, stilts, gate, night (all by
# default). --blend saves the scene to look round in Blender (script output:
# never edit it by hand). --test builds one townhouse only, for the kit.

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town_kit as k  # noqa: E402
from town_kit import Builder, Opening, at, frame  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg_value(flag):
    if flag in ARGS:
        i = ARGS.index(flag)
        v = ARGS[i + 1]
        del ARGS[i:i + 2]
        return v
    return None


BLEND = arg_value("--blend")
TEST = "--test" in ARGS
if TEST:
    ARGS.remove("--test")
OUT = ARGS[0] if ARGS else os.path.join(k.REPO, "..", "harbour_town_renders")
SHOTS = ARGS[1].split(",") if len(ARGS) > 1 else ["hero", "street", "quay", "stilts", "gate", "night"]


# --- The scene ----------------------------------------------------------------------

def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)


def plain_material(name, color, rough=0.9, bump=None, noise_scale=None, color2=None):
    """A material for the scene alone (the ground, the sea): not part of the
    town's kit."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    if color2 is not None:
        tex = nt.nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = noise_scale or 0.2
        tex.inputs["Detail"].default_value = 6
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*color, 1)
        ramp.color_ramp.elements[1].color = (*color2, 1)
        nt.links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
    return m


def rock_material():
    """The Anvil's bare rock: warm grey in strata, darker in the cracks."""
    m = bpy.data.materials.new("rock")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.95
    coord = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.bands_direction = "Z"
    wave.inputs["Scale"].default_value = 0.08
    wave.inputs["Distortion"].default_value = 9
    wave.inputs["Detail"].default_value = 4
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.4
    nt.links.new(coord.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    mix = nt.nodes.new("ShaderNodeMath")
    mix.operation = "MULTIPLY"
    nt.links.new(wave.outputs["Fac"], mix.inputs[0])
    nt.links.new(noise.outputs["Fac"], mix.inputs[1])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.16, 0.15, 0.14, 1)
    ramp.color_ramp.elements[1].position = 0.45
    ramp.color_ramp.elements[1].color = (0.42, 0.38, 0.32, 1)
    nt.links.new(mix.outputs[0], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def sea():
    me = bpy.data.meshes.new("sea")
    s = 900
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s * 0.2, 0), (-s, s * 0.2, 0)], [], [(0, 1, 2, 3)])
    ob = bpy.data.objects.new("sea", me)
    bpy.context.scene.collection.objects.link(ob)
    m = bpy.data.materials.new("sea")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.03, 0.10, 0.12, 1)
    bsdf.inputs["Roughness"].default_value = 0.16
    bsdf.inputs["Specular IOR Level"].default_value = 0.6
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 0.6
    wave.inputs["Distortion"].default_value = 6
    wave.inputs["Detail"].default_value = 4
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.5
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    add = nt.nodes.new("ShaderNodeMath")
    nt.links.new(wave.outputs["Fac"], add.inputs[0])
    nt.links.new(noise.outputs["Fac"], add.inputs[1])
    nt.links.new(add.outputs[0], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    me.materials.append(m)
    return ob


def ground_mesh(name, fn, x0, x1, y0, y1, step, mat, steep_mat=None):
    """A height field z = fn(x, y) over a rectangle; faces steeper than about
    45 degrees take `steep_mat` (bare rock) when given."""
    nx = int((x1 - x0) / step) + 1
    ny = int((y1 - y0) / step) + 1
    verts = [(x0 + i * step, y0 + j * step, fn(x0 + i * step, y0 + j * step)) for j in range(ny) for i in range(nx)]
    faces = [(j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i)
             for j in range(ny - 1) for i in range(nx - 1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    if steep_mat is not None:
        me.materials.append(steep_mat)
        for p in me.polygons:
            p.material_index = 1 if p.normal.z < 0.72 else 0
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def world(night=False):
    w = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    # The sky by the view direction's height.
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    # The view direction's height runs -1 (down) to 1 (up); the horizon is 0.
    els = ramp.color_ramp.elements
    if night:
        els[0].position, els[0].color = 0.0, (0.10, 0.07, 0.10, 1)
        els[1].position, els[1].color = 0.5, (0.004, 0.007, 0.025, 1)
        e = els.new(0.08)
        e.color = (0.03, 0.04, 0.09, 1)
        bg.inputs["Strength"].default_value = 0.8
    else:
        els[0].position, els[0].color = 0.0, (1.0, 0.70, 0.42, 1)
        els[1].position, els[1].color = 0.55, (0.20, 0.36, 0.66, 1)
        e = els.new(0.06)
        e.color = (0.98, 0.80, 0.62, 1)
        e = els.new(0.2)
        e.color = (0.55, 0.62, 0.74, 1)
        bg.inputs["Strength"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])


def sun(night=False):
    for ob in list(bpy.data.objects):
        if ob.type == "LIGHT" and ob.name.startswith("sun"):
            bpy.data.objects.remove(ob, do_unlink=True)
    ld = bpy.data.lights.new("sun", "SUN")
    ld.energy = 0.25 if night else 4.2
    ld.color = (0.55, 0.65, 1.0) if night else (1.0, 0.8, 0.6)
    ld.angle = math.radians(2.0)
    ob = bpy.data.objects.new("sun", ld)
    bpy.context.scene.collection.objects.link(ob)
    # From the south-west, low: the fronts (facing -y) in warm light.
    ob.rotation_euler = (math.radians(68 if not night else 50), 0, math.radians(-38 if not night else 150))
    return ob


def point_light(name, pos, color, energy, radius=0.3):
    ld = bpy.data.lights.new(name, "POINT")
    ld.color = color
    ld.energy = energy
    ld.shadow_soft_size = radius
    ob = bpy.data.objects.new(name, ld)
    ob.location = pos
    bpy.context.scene.collection.objects.link(ob)
    return ob


def render_setup():
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1080
    sc.render.film_transparent = False
    ee = sc.eevee
    for attr, val in (("use_raytracing", True), ("taa_render_samples", 64), ("use_shadows", True),
                      ("shadow_ray_count", 2), ("shadow_step_count", 8), ("use_gtao", True),
                      ("fast_gi_method", "GLOBAL_ILLUMINATION")):
        if hasattr(ee, attr):
            try:
                setattr(ee, attr, val)
            except Exception:
                pass
    sc.view_settings.view_transform = "AgX"
    for look in ("AgX - Punchy", "AgX - Medium High Contrast", "Punchy"):
        try:
            sc.view_settings.look = look
            break
        except TypeError:
            continue


def camera(name, pos, target, lens=32):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_end = 3000
    ob = bpy.data.objects.new(name, cd)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = pos
    d = Vector(target) - Vector(pos)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return ob


def shoot(cam, path):
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered " + path)


# --- The harbour -------------------------------------------------------------------

QUAY_Z = 2.5
STREET_Z = 5.5
UPPER_Z = 11.0


def plant_trees(height, rng):
    """The game's own tree models (assets/models/scenery) on the hillside,
    drawn by their vertex colour, clear of the town and the Anvil's top."""
    vc = bpy.data.materials.new("scenery_vertex_colour")
    vc.use_nodes = True
    nt = vc.node_tree
    attr = nt.nodes.new("ShaderNodeVertexColor")
    nt.links.new(attr.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
    protos = []
    for kind, n in (("pine", 3), ("broadleaf", 3), ("bush", 2)):
        for i in range(1, n + 1):
            path = os.path.join(k.REPO, "assets", "models", "scenery", kind, "%s_%d.glb" % (kind, i))
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=path)
            for ob in set(bpy.data.objects) - before:
                if ob.type == "MESH":
                    if ob.data.color_attributes:
                        attr.layer_name = ob.data.color_attributes[0].name
                    ob.data.materials.clear()
                    ob.data.materials.append(vc)
                    ob.hide_render = True
                    ob.location = (0, 0, -500)
                    protos.append((kind, ob))
    count = 0
    tries = 0
    while count < 170 and tries < 3000:
        tries += 1
        x, y = rng.uniform(-250, 250), rng.uniform(40, 320)
        if -55 < x < 80 and y < 70:
            continue
        if math.hypot(x + 10, y - 190) < 66:
            continue
        kind, proto = rng.choice(protos)
        ob = proto.copy()
        bpy.context.scene.collection.objects.link(ob)
        ob.hide_render = False
        s = rng.uniform(0.8, 1.4)
        ob.scale = (s, s, s)
        ob.location = (x, y, height(x, y) - 0.2)
        ob.rotation_euler = (0, 0, rng.uniform(0, 6.28))
        count += 1


def build_test():
    b = Builder("townhouse_test", 3)
    k.townhouse(b, at(0, 0, 0), 6.5, 9, 3, 0.5, "ashlar", "plaster", "slate", seed=4)
    b.object()
    ground_mesh("ground", lambda x, y: 0.0, -30, 30, -30, 30, 5, plain_material("grass", (0.3, 0.36, 0.16)))


def build():
    rng = random.Random(7)
    grass = plain_material("grass", (0.20, 0.30, 0.11), color2=(0.42, 0.42, 0.2), noise_scale=0.06)
    rock = rock_material()
    bed = plain_material("bed", (0.17, 0.2, 0.16))
    sea()

    # The ground: the sea bed, the beach west of the quay, the hillside that
    # climbs to the Anvil, and the Anvil.
    def hill(x, y):
        z = -4.0 if y < -2 else 0.0
        if y > -2:
            z = max(0.0, (y - 0) * 0.2)
        # The Anvil: a mesa with sheer sides, its top at 64 m, its face
        # broken by buttresses of rock.
        d = math.hypot(x + 10, y - 190)
        wob = 4 * math.sin(math.atan2(y - 190, x + 10) * 7) + 2 * math.sin(math.atan2(y - 190, x + 10) * 17)
        r = 50 + wob
        if d < r + 14:
            t = max(0.0, min(1.0, (r + 14 - d) / 14))
            z = max(z, z + (64 - z) * (t ** 0.5 if d > r else 1.0) - (0 if d <= r else 6 * (1 - t)))
        return z + 0.8 * math.sin(x * 0.07) * math.sin(y * 0.05)

    global hill_height
    hill_height = hill
    ground_mesh("hillside", hill, -260, 260, -2, 330, 3, grass, rock)
    ground_mesh("seabed", lambda x, y: -4.2 - 0.02 * max(0, -y), -900, 900, -900, -1, 30, bed)

    plant_trees(hill, rng)

    # The quay: a stone wall into the water, cobbles on top, from x -45 to 40.
    q = Builder("quay", 11)
    qf = frame((-45, 0, 0), (1, 0, 0), (0, -1, 0))
    q.box(qf, 0, 85, -16, 0.0, -4.5, QUAY_Z, "ashlar_old")
    q.box(at(0, 0), -45, 40, 0.0, 16, QUAY_Z - 0.05, QUAY_Z + 0.01, "cobble")
    q.box(qf, 0, 85, -0.5, 0.18, QUAY_Z - 0.25, QUAY_Z + 0.08, "dressed")  # the coping
    # Steps down to the water.
    for i in range(9):
        z = QUAY_Z - i * 0.32
        q.box(at(0, 0), -36 + i * 0.0, -33, -0.6 - i * 0.35, 0.0, -2.0, z, "ashlar")
    for x in range(-40, 38, 7):
        k.bollard(q, at(x + 0.5, 1.2, QUAY_Z))
    # The retaining wall up to the harbour street, and the stair through it.
    rf = frame((-45, 16, 0), (1, 0, 0), (0, -1, 0))
    q.box(rf, 0, 28, -6, 0.0, QUAY_Z - 0.1, STREET_Z, "rubble")
    q.box(rf, 33, 101, -6, 0.0, QUAY_Z - 0.1, STREET_Z, "rubble")
    for i in range(10):
        z = QUAY_Z + (i + 1) * (STREET_Z - QUAY_Z) / 10
        q.box(at(0, 0), -17, -12, 16 - 0.5 + i * 0.6, 22, QUAY_Z - 0.1, z, "ashlar")
    q.box(rf, 0, 28, -0.4, 0.15, STREET_Z - 0.05, STREET_Z + 0.9, "dressed")
    q.box(rf, 33, 101, -0.4, 0.15, STREET_Z - 0.05, STREET_Z + 0.9, "dressed")
    q.box(at(0, 0), -45, 56, 16, 36, STREET_Z - 0.4, STREET_Z + 0.005, "cobble")
    # The terrace above the street.
    uf = frame((-45, 36, 0), (1, 0, 0), (0, -1, 0))
    q.box(uf, 0, 101, -22, 0.0, STREET_Z - 0.2, UPPER_Z, "rubble")
    q.box(at(0, 0), -45, 56, 36, 62, UPPER_Z - 0.3, UPPER_Z + 0.005, "cobble")
    q.object()

    # The counting-house on the quay, facing the sea.
    b = Builder("counting_house", 21)
    k.counting_house(b, at(-22, 4.5, QUAY_Z), 18, 10)
    b.object()
    # The fish hall: an open timber hall on stone piers.
    b = Builder("fish_hall", 22)
    hm = at(2, 4.5, QUAY_Z)
    for x in (0, 4, 8, 12):
        for y in (0, 7):
            b.cbox(hm, x, y, 0, 0.7, 0.7, 0.8, "ashlar")
            b.cbox(hm, x, y, 0.8, 0.36, 0.36, 3.2, "timber")
    k.gable_roof(b, hm, -0.4, 12.4, -0.4, 7.4, 4.0, 40, "tile_red", "timber", overhang=0.8, gable_over=0.8)
    for x in (0, 12):
        b.beam(hm, (x, -0.1, 3.95), (x, 7.1, 3.95), 0.3, 0.3)
    for y in (0, 7):
        b.beam(hm, (-0.2, y, 3.95), (12.2, y, 3.95), 0.3, 0.3)
    for i in range(5):
        k.crate(b, at(3 + i * 1.1, 2 + (i % 2) * 1.2, QUAY_Z))
        k.barrel(b, at(6 + i * 0.9, 5.2, QUAY_Z))
    b.object()

    # The street: tall jettied houses facing the sea, their gables to it.
    lots = [(-44, 6.5, 9, 3, "ashlar", "plaster", "slate", True), (-37, 6.0, 9, 3, "plaster_ochre", "plaster",
            "slate_green", False), (-30.5, 7.0, 10, 4, "ashlar", "plaster_rose", "slate", True),
            (-23, 6.2, 9, 3, "plaster", "plaster", "tile_red", False), (-10, 6.8, 9, 3, "ashlar",
            "plaster_ochre", "slate", True), (-2.8, 6.0, 9, 3, "plaster_rose", "plaster", "shingle", False),
            (3.6, 7.2, 10, 4, "ashlar", "plaster", "slate_green", True), (11.2, 6.3, 9, 3, "plaster_ochre",
            "plaster_rose", "tile_red", False), (18, 6.6, 9, 3, "ashlar", "plaster", "slate", True)]
    for i, (x, w, d, floors, g, u, r, shop) in enumerate(lots):
        b = Builder("townhouse_%d" % i, 40 + i)
        y = 24.5 + rng.uniform(-0.3, 0.4)
        k.townhouse(b, at(x, y, STREET_Z, rng.uniform(-1.5, 1.5)), w, d, floors, 0.45, g, u, r, shop=shop,
                    seed=100 + i)
        b.object()

    # A pier off the quay, the crane at its root, boats along it.
    b = Builder("pier", 31)
    k.pier(b, at(26, 0.0), 30, 4.2, QUAY_Z - 0.2)
    k.treadwheel_crane(b, at(26, 6.0, QUAY_Z))
    for i in range(4):
        k.barrel(b, at(24.6 + (i % 2) * 0.9, -6 - i * 1.0, QUAY_Z - 0.2))
    for i in range(3):
        k.crate(b, at(27.2, -14 - i * 1.0, QUAY_Z - 0.2), 0.9)
    b.object()
    b = Builder("boats", 32)
    for (x, y, yaw) in ((21.5, -10, 2), (21.3, -19, -3), (31, -15, 4), (-8, -6, 80), (-30, -5, 95)):
        k.rowboat(b, at(x, y, 0.0, yaw), 5.2, 1.6, -0.15)
    b.object()

    # The stilts: fisher cottages on piles off the quay's east end.
    for i, (x, y, yaw) in enumerate(((50, -6, -8), (61, -11, 6), (72, -4, -14))):
        b = Builder("stilt_%d" % i, 50 + i)
        k.fisher_cottage(b, at(x, y, 0.0, yaw), 6.2 + i * 0.4, 4.8, 2.4, 0.0, -2.6)
        b.object()
    b = Builder("plank_walk", 55)
    for (a, c) in (((41, 2), (49, -3)), ((55.5, -6.5), (60, -8)), ((66.5, -8.5), (71, -6))):
        av, cv = Vector((*a, 2.3)), Vector((*c, 2.3))
        mm = Matrix.Identity(4)
        b.beam(mm, av, cv, 1.4, 0.12, "deck")
        n = int((cv - av).length / 2.2) + 1
        for j in range(n + 1):
            p = av + (cv - av) * (j / n)
            for s in (-0.6, 0.6):
                side = (cv - av).normalized().cross(Vector((0, 0, 1))) * s
                b.cylinder(Matrix.Translation(p + side), 0.12, 0.11, -2.6, 2.25, 6, "timber")
    b.object()

    # The town's east wall, standing on each terrace in turn: a stretch on
    # the street with a timber hoarding, a round tower where the terraces
    # step, and the Charter Gate on the upper terrace with the wall going on
    # north of it. The field side is east (+x).
    b = Builder("wall", 61)
    out = (1, 0, 0)
    k.curtain_wall(b, frame((58, 16, STREET_Z), (0, 1, 0), out), 18.5, 9.0, hoarding=(3, 15))
    k.round_tower(b, at(57.5, 37, STREET_Z), 3.8, 15, roof_h=7.0)
    k.curtain_wall(b, frame((58, 40.5, UPPER_Z), (0, 1, 0), out), 2.8, 8.5)
    k.gatehouse(b, at(56.2, 47.5, UPPER_Z, 90))
    k.curtain_wall(b, frame((58, 52.4, UPPER_Z), (0, 1, 0), out), 16, 8.5)
    k.round_tower(b, at(57.5, 69, UPPER_Z), 3.2, 12)
    # The road out of the gate.
    far = hill_height(90, 47.5)
    b.hull([Vector((x, y, z)) for (x, zt) in ((58, UPPER_Z), (90, far)) for y in (44.5, 50.5)
            for z in (zt + 0.01, zt - 1.5)], "cobble")
    b.object()

    # The keep on the Anvil, the beacon on its roof.
    b = Builder("keep", 71)
    km = at(-10, 190, 64)
    b.cbox(km, 0, 0, -3, 14, 14, 21, "ashlar_old", jitter=0.05)
    for cx in (-7, 7):
        for cy in (-7, 7):
            k.round_tower(b, km @ Matrix.Translation((cx, cy, 0)), 2.4, 22, roof_h=5.0, sides=10, batter=0.4)
    for i in range(6):
        x = -6 + i * 2.4
        b.cbox(km, x, -7.2, 18, 1.2, 0.6, 1.1, "ashlar_old", jitter=0.03)
        b.cbox(km, x, 7.2, 18, 1.2, 0.6, 1.1, "ashlar_old", jitter=0.03)
    for (x, z) in ((-3, 6), (3, 6), (0, 11), (-3, 14), (3, 14)):
        b.quad([km @ Vector((x - 0.4, -7.03, z)), km @ Vector((x + 0.4, -7.03, z)),
                km @ Vector((x + 0.4, -7.03, z + 1.6)), km @ Vector((x - 0.4, -7.03, z + 1.6))], "glass")
    b.cylinder(km @ Matrix.Translation((0, 0, 0)), 1.4, 1.8, 18, 19.4, 8, "iron")
    b.object()
    fire = Builder("beacon_fire", 72)
    fire.mats.append("glow_fire")
    k.glow_material("fire", (1.0, 0.5, 0.15), 30.0)
    fire.cylinder(km, 1.6, 0.0, 19.3, 24.0, 7, "glow_fire")
    fire.cylinder(km @ Matrix.Rotation(0.4, 4, "Z"), 1.1, 0.0, 19.3, 25.5, 5, "glow_fire")
    fire.object()
    point_light("beacon", km @ Vector((0, 0, 21.5)), (1.0, 0.55, 0.2), 9000, 1.0)
    return km


def lights_for_night():
    for i, x in enumerate(range(-42, 20, 9)):
        point_light("street_%d" % i, (x, 15.2, STREET_Z + 3.0), (1.0, 0.62, 0.3), 260, 0.2)
    for i, (x, y) in enumerate(((50, -9), (61, -14), (72, -7))):
        point_light("stilt_%d" % i, (x, y, 4.0), (1.0, 0.6, 0.3), 180, 0.2)


def main():
    clear()
    render_setup()
    world()
    sun()
    os.makedirs(OUT, exist_ok=True)
    if TEST:
        build_test()
        for name, pos, tgt in (("test_front", (8, -16, 6), (3, 4, 6)), ("test_back", (-8, 24, 9), (3, 4, 6))):
            shoot(camera(name, pos, tgt, 30), os.path.join(OUT, name + ".png"))
        return
    build()
    cams = {
        "hero": camera("hero", (70, -70, 13), (0, 30, 13), 24),
        "street": camera("street", (-4.5, 15.3, STREET_Z + 1.7), (-40, 21, STREET_Z + 6.5), 20),
        "quay": camera("quay", (-8, -9, 4.5), (-22, 8, 6.0), 24),
        "stilts": camera("stilts", (40, -28, 4.2), (63, -6, 3.5), 26),
        "gate": camera("gate", (84, 38, UPPER_Z + 1.8), (57, 47.5, UPPER_Z + 6), 26),
    }
    for name in SHOTS:
        if name == "night":
            continue
        shoot(cams[name], os.path.join(OUT, "harbour_%s.png" % name))
    if "night" in SHOTS:
        world(True)
        sun(True)
        bpy.context.scene.view_settings.exposure = 1.3
        k.set_window_glow(6.0)
        lights_for_night()
        shoot(cams["hero"], os.path.join(OUT, "harbour_night.png"))
    if BLEND:
        bpy.ops.wm.save_as_mainfile(filepath=BLEND)


if __name__ == "__main__":
    main()
