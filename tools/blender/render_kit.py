# What the town's pictures in Blender are taken with: a sky by day and by night, a
# sun, lamps, a camera, plain materials for the ground, the rock and the sea, and
# the render's settings. render_coldrun.py (the whole town) and shot_insides.py (a
# room, a stair, a piece of furniture) use it; nothing here goes into the game.

import math

import bpy
from mathutils import Vector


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
