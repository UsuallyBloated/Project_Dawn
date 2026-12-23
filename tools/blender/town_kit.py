# The harbour town's building kit: Python that builds buildings out of solid
# pieces in Blender (walls cut round their windows and doors, timber frames,
# jettied upper floors, roofs, arches, towers, piers), every face given UVs at
# its real size so the painted textures (paint_town_textures.py) tile at the
# same scale on every building.
#
# Runs inside Blender (bpy, bmesh). Coordinates are Blender's: x east, y north,
# z up, metres. A building is built in its own frame (its front faces -y) and
# placed by the caller.
#
# A solid is a convex hull of its corners, so any piece can lean, taper or be
# nudged out of true and stays closed. Each face's texture is projected along
# the face (across it horizontally, up it vertically; up the slope on a roof),
# or along a piece's grain (a beam's length), at the material's tile size.
#
# Z-fighting: pieces that sit on a face stand proud of it by a few centimetres
# or are sunk into it; no two visible faces are built in one plane.

import collections
import contextlib
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_interior_textures import PRINTS, SWATCHES  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEXTURES = os.path.join(REPO, "assets", "textures", "town")

# Metres of world covered by one repeat of each texture.
# A material drawn with another's picture: the quay's flagstones are the street
# shader's, its stones larger (scripts/zone/zone_town.gd).
# A window's pane is the lamps' leaded glass, seen through from near by.
SAME_PICTURE = {"flags": "dressed", "pane": "glass"}
TILE = {
    "ashlar": 2.6, "ashlar_old": 2.6, "rubble": 2.8, "cobble": 2.2,
    "plaster": 3.2, "plaster_ochre": 3.2, "plaster_rose": 3.2,
    "timber": 1.6, "timber_new": 1.6, "boards_tarred": 2.2, "boards_grey": 2.2, "deck": 2.4,
    "slate": 2.2, "slate_green": 2.2, "shingle": 1.9, "tile_red": 2.4,
    "glass": 0.7, "pane": 0.7, "iron": 1.0, "paint_compact": 1.4, "paint_red": 1.4, "paint_green": 1.4, "door": 1.0,
    "dressed": 1.8,
    # Indoors (paint_interior_textures.py).
    "floor_oak": 1.7, "oak": 1.5, "limewash": 3.0, "flagstone": 2.4, "firebrick": 1.1, "linen": 1.2, "straw": 1.1,
    "wool_red": 1.0, "wool_blue": 1.0, "wool_ochre": 1.0, "rug": 1.0, "books": 1.2,
}
# Wood and metal look the same from any side: their grain follows the piece.
GRAINED = {"timber", "timber_new", "iron", "oak"}
# The two sheets small things are cut from. A material written "swatch:clay"
# or "prints:chart" is that square of the sheet: the picture's own name before
# the colon, and only that square's part of it on the face.
SHEETS = {"swatch": [n for n, _ in SWATCHES], "prints": PRINTS}
SHEET_SIDE = {"swatch": 8, "prints": 4}

_materials = {}


def material(name):
    """The Blender material for a texture name, made once: the painted
    picture, matte, repeating. Glass also glows by its mask (strength set by
    set_window_glow)."""
    if name in _materials:
        return _materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEXTURES, SAME_PICTURE.get(name, name) + ".png"), check_existing=True)
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    bsdf.inputs["Specular IOR Level"].default_value = 0.25
    if name == "pane":
        # Clear but for its leads, as the game draws it from near by.
        mask = nt.nodes.new("ShaderNodeTexImage")
        mask.image = bpy.data.images.load(os.path.join(TEXTURES, "glass_emit.png"), check_existing=True)
        mask.image.colorspace_settings.name = "Non-Color"
        clear = nt.nodes.new("ShaderNodeMath")
        clear.operation = "MULTIPLY_ADD"
        clear.inputs[1].default_value = -0.85
        clear.inputs[2].default_value = 1.0
        nt.links.new(mask.outputs["Color"], clear.inputs[0])
        nt.links.new(clear.outputs[0], bsdf.inputs["Alpha"])
        m.surface_render_method = "BLENDED"
    if name == "glass":
        bsdf.inputs["Roughness"].default_value = 0.25
        bsdf.inputs["Specular IOR Level"].default_value = 0.6
        mask = nt.nodes.new("ShaderNodeTexImage")
        mask.image = bpy.data.images.load(os.path.join(TEXTURES, "glass_emit.png"), check_existing=True)
        mask.image.colorspace_settings.name = "Non-Color"
        mult = nt.nodes.new("ShaderNodeMix")
        mult.data_type = "RGBA"
        mult.blend_type = "MULTIPLY"
        mult.inputs["Factor"].default_value = 1.0
        mult.inputs[7].default_value = (1.0, 0.62, 0.28, 1)
        nt.links.new(mask.outputs["Color"], mult.inputs[6])
        nt.links.new(mult.outputs[2], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.0
    if name == "iron":
        bsdf.inputs["Metallic"].default_value = 0.6
        bsdf.inputs["Roughness"].default_value = 0.55
    _materials[name] = m
    return m


def set_window_glow(strength):
    material("glass").node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = strength


def glow_material(name, color, strength):
    """An unlit glowing material: fire, a lantern's flame."""
    key = "glow_" + name
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    _materials[key] = m
    return m


def frame(origin, x_axis, y_axis):
    """A transform from a local frame (x along, y out, z up) to the world."""
    x = Vector(x_axis).normalized()
    y = Vector(y_axis).normalized()
    z = x.cross(y)
    if z.z < 0:
        z = -z
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(origin)
    return m


def at(x, y, z=0.0, yaw_deg=0.0):
    """A placement: a point and a turn about the vertical, in degrees."""
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(yaw_deg), 4, "Z")


# The Builder's own primitives: _maker() looks past them for the kit function
# (and its line) that asked for a piece, so a flush-face hit names its source.
_PRIMITIVES = {"hull", "quad", "face", "picture", "box", "cbox", "beam", "prism", "cylinder", "_maker"}


def _maker():
    f = sys._getframe(1)
    while f is not None and f.f_code.co_name in _PRIMITIVES:
        f = f.f_back
    if f is None:
        return "?"
    return "%s:%d" % (f.f_code.co_name, f.f_lineno)


# One solid of the game's obstacle data: its corners in the world, whether it is
# a deck or a step built to be stood on, whether the chase camera stops at it
# whatever its size, whether it is a door's shut leaf, and whether it hides what
# is behind it however thin it is (a wall of boards, a floor).
Solid = collections.namedtuple("Solid", "corners standable camera door opaque")


class Builder:
    """Accumulates solids into one mesh. `m` is the transform every piece is
    built through; `rng` makes the hand-made wobble, the same every run."""

    def __init__(self, name, seed=1):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []
        self.rng = random.Random(seed)
        self.uv_shift = (self.rng.random() * 7.0, self.rng.random() * 7.0)
        self.triangles = 0
        # The solids the game's obstacle data is made from (Solid), one for
        # every hull built while `solid` is on. Trim, glass, frames and the
        # like are built with it off (`deco`): they lie on or in a solid and
        # stop nothing of their own. The flags under it are what the solids
        # being built are marked with.
        self.solids = []
        # Every piece's faces, [(points, normal, material)], and whether it
        # is a closed convex hull, for the flush-face check (zfight.py).
        self.pieces = []
        # The faces of the solids that are not drawn but hide what is in them:
        # floors, partitions (`ghost` with `opaque`).
        self.covers = []
        self.solid = True
        self.standable = False
        self.camera = False
        self.opaque = False
        # The loose object (a crate, a barrel) the pieces being built make up,
        # or None: the stacked-object check (zfight.py) keeps each one out of
        # every other solid.
        self.loose_id = None
        self._loose_count = 0
        # Off inside `drawn_as`; and what is drawn instead: [piece, placement].
        self.drawn = True
        self.models = []
        # Off inside `ghost`: the flush-face check leaves those pieces out.
        self.checked = True
        # On while the solids being built are a door's shut leaf.
        self.door_leaf = False
        # The doors hung so far (`hang_door`) and the insides built
        # (interior_kit.py `Inside`), for the export.
        self.doors = []
        self.insides = []

    @contextlib.contextmanager
    def flags(self, solid=None, standable=None, camera=None, opaque=None):
        """Builds the pieces inside the `with` with these flags, then puts
        the old ones back."""
        old = (self.solid, self.standable, self.camera, self.opaque)
        if solid is not None:
            self.solid = solid
        if standable is not None:
            self.standable = standable
        if camera is not None:
            self.camera = camera
        if opaque is not None:
            self.opaque = opaque
        try:
            yield self
        finally:
            self.solid, self.standable, self.camera, self.opaque = old

    @contextlib.contextmanager
    def loose(self):
        """The pieces inside the `with` make one loose object."""
        old = self.loose_id
        self._loose_count += 1
        self.loose_id = self._loose_count
        try:
            yield self
        finally:
            self.loose_id = old

    @contextlib.contextmanager
    def drawn_as(self, piece, m):
        """The pieces inside the `with` stop a body and are checked as ever
        but are not drawn: the game draws the art agent's model `piece`
        (scripts/piece_models.gd) standing at `m` in their place."""
        self.models.append((piece, m.copy()))
        old, self.drawn = self.drawn, False
        try:
            yield self
        finally:
            self.drawn = old

    def deco(self):
        """Pieces that stop nothing: `with b.deco(): ...`."""
        return self.flags(solid=False)

    @contextlib.contextmanager
    def ghost(self, standable=False, camera=False, door=False, opaque=False):
        """Solids alone: the pieces inside the `with` stop a body and are
        neither drawn nor checked for flush faces. For what is drawn in more
        detail than a body needs to be stopped by (a stair's treads, a chair,
        a papered wall), and for a door's shut leaf, which the game draws
        (`door`)."""
        old = (self.solid, self.standable, self.camera, self.opaque, self.drawn, self.checked, self.door_leaf)
        self.solid, self.standable, self.camera, self.opaque = True, standable, camera, opaque
        self.drawn, self.checked, self.door_leaf = False, False, door
        try:
            yield self
        finally:
            (self.solid, self.standable, self.camera, self.opaque, self.drawn, self.checked, self.door_leaf) = old

    def _mat_index(self, name):
        name = name.split(":")[0]
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    # --- Low level ------------------------------------------------------------

    def hull(self, points, mat, grain=None, roof=None, jitter=0.0, shift=None):
        """A convex solid round `points` (world space). `mat` is a texture
        name, or a function of the face's normal giving one. `grain` is a
        world direction the texture's length follows. `roof` gives sloping
        faces that material and the rest `mat`."""
        pts = [Vector(p) for p in points]
        if jitter:
            pts = [p + Vector((self.rng.uniform(-jitter, jitter), self.rng.uniform(-jitter, jitter),
                               self.rng.uniform(-jitter, jitter))) for p in pts]
        tmp = bmesh.new()
        verts = [tmp.verts.new(p) for p in pts]
        res = bmesh.ops.convex_hull(tmp, input=verts, use_existing_faces=False)
        for v in res["geom_interior"] + res["geom_unused"]:
            if isinstance(v, bmesh.types.BMVert) and v.is_valid and not v.link_faces:
                tmp.verts.remove(v)
        bmesh.ops.dissolve_limit(tmp, angle_limit=math.radians(0.5), verts=tmp.verts[:], edges=tmp.edges[:])
        tmp.normal_update()
        if self.solid and tmp.verts:
            self.solids.append(Solid([v.co.copy() for v in tmp.verts], self.standable, self.camera, self.door_leaf, self.opaque))
        center = sum((v.co for v in tmp.verts), Vector()) / max(1, len(tmp.verts))
        sx, sy = shift if shift is not None else (self.rng.random() * 9.0, self.rng.random() * 9.0)
        if grain is None and (mat in GRAINED if isinstance(mat, str) else False):
            # A beam's grain runs along its longest extent.
            lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
            hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
            ext = hi - lo
            axis = max(range(3), key=lambda i: ext[i])
            grain = Vector([1.0 if i == axis else 0.0 for i in range(3)])
        faces = []
        for f in tmp.faces:
            n = f.normal.copy()
            if (f.calc_center_median() - center).dot(n) < 0:
                n = -n
                f.normal_flip()
            name = mat(n) if callable(mat) else mat
            if roof is not None and n.z > 0.25:
                name = roof
            faces.append(([v.co.copy() for v in f.verts], n.normalized(), name))
            if not self.drawn:
                continue
            newf = self.bm.faces.new([self.bm.verts.new(v.co) for v in f.verts])
            newf.material_index = self._mat_index(name)
            newf.normal_update()
            self._project(newf, name, grain, sx, sy)
            self.triangles += len(f.verts) - 2
        if self.checked:
            self.pieces.append((faces, len(faces) >= 4, _maker(), self.loose_id))
        elif self.opaque and self.solid and not self.door_leaf and len(faces) >= 4:
            self.covers.append(faces)
        tmp.free()

    def _project(self, face, name, grain, sx, sy):
        if ":" in name:
            self._cut_from_sheet(face, name)
            return
        n = face.normal
        t = None
        if grain is not None:
            g = Vector(grain)
            t = g - n * g.dot(n)
            if t.length < 1e-3:
                t = None
        if t is None:
            t = Vector((1, 0, 0)) if abs(n.z) > 0.92 else Vector((0, 0, 1)).cross(n)
        t.normalize()
        bt = n.cross(t)
        size = TILE.get(name, 2.0)
        if name not in GRAINED:
            sx, sy = self.uv_shift
        for loop in face.loops:
            p = loop.vert.co
            loop[self.uv].uv = (p.dot(t) / size + sx, p.dot(bt) / size + sy)

    def _cut_from_sheet(self, face, name):
        """Lays one square of a sheet on a face: the square's middle, moved
        about a little with the face's place so two sides of a pot differ."""
        sheet, _, square = name.partition(":")
        side = SHEET_SIDE[sheet]
        row, col = divmod(SHEETS[sheet].index(square), side)
        n = face.normal
        t = Vector((1, 0, 0)) if abs(n.z) > 0.92 else Vector((0, 0, 1)).cross(n).normalized()
        bt = n.cross(t)
        for loop in face.loops:
            p = loop.vert.co
            # Folded into 0..1, so no face ever reaches the next square.
            u, v = (abs(((c * 1.7) % 2.0) - 1.0) for c in (p.dot(t), p.dot(bt)))
            loop[self.uv].uv = ((col + 0.12 + 0.76 * u) / side, 1.0 - (row + 0.12 + 0.76 * v) / side)

    def picture(self, m, corners, name):
        """One face wearing a whole picture: a sheet's square ("prints:chart")
        or a texture of its own ("rug"). The local corners go round from the
        picture's bottom left, anticlockwise seen from its front (in a frame
        turned over the picture is turned over with it)."""
        if ":" in name:
            sheet, _, square = name.partition(":")
            side = SHEET_SIDE[sheet]
            row, col = divmod(SHEETS[sheet].index(square), side)
            u0, u1 = (col + 0.02) / side, (col + 0.98) / side
            v0, v1 = 1.0 - (row + 0.98) / side, 1.0 - (row + 0.02) / side
        else:
            u0, u1, v0, v1 = 0.0, 1.0, 0.0, 1.0
        pts = [m @ Vector(c) for c in corners]
        uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        if m.determinant() < 0:
            pts.reverse()
            uvs.reverse()
        self.quad(pts, name, uvs=uvs)

    def _skin(self, corners, mat, outward, grain=None, shift=(0.0, 0.0)):
        """One face of a piece made of more than hulls, turned to look
        `outward`."""
        pts = [Vector(c) for c in corners]
        n = Vector((0.0, 0.0, 0.0))
        for i in range(len(pts)):
            n += (pts[i] - pts[0]).cross(pts[(i + 1) % len(pts)] - pts[0])
        if n.length < 1e-9:
            return
        if n.dot(outward) < 0:
            pts.reverse()
        if not self.drawn:
            return
        f = self.bm.faces.new([self.bm.verts.new(p) for p in pts])
        f.material_index = self._mat_index(mat)
        f.normal_update()
        self._project(f, mat, grain, *shift)
        self.triangles += len(pts) - 2

    def face(self, m, corners, mat, outward):
        """One face of the local `corners`, turned to look the local way
        `outward`: a wall's lining, a ceiling."""
        pts = [m @ Vector(c) for c in corners]
        n = Vector((0.0, 0.0, 0.0))
        for i in range(1, len(pts) - 1):
            n += (pts[i] - pts[0]).cross(pts[i + 1] - pts[0])
        if n.dot(m.to_3x3() @ Vector(outward)) < 0:
            pts.reverse()
        self.quad(pts, mat)

    def lathe(self, m, profile, mat, sides=6, phase=0.0, cx=0.0, cy=0.0):
        """A turned piece: `profile` [(height, radius)] from the bottom up,
        spun round the local z at (cx, cy). Its ends are closed where the
        radius there is not nothing. Trim: it is no solid."""
        shift = (self.rng.random() * 9.0, self.rng.random() * 9.0)
        rings = []
        for z, r in profile:
            rings.append([m @ Vector((cx + r * math.cos(phase + 2 * math.pi * i / sides),
                                      cy + r * math.sin(phase + 2 * math.pi * i / sides), z)) for i in range(sides)])
        up = (m.to_3x3() @ Vector((0, 0, 1))).normalized()
        for k in range(len(rings) - 1):
            middle = m @ Vector((cx, cy, (profile[k][0] + profile[k + 1][0]) / 2))
            for i in range(sides):
                j = (i + 1) % sides
                pts = [rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]]
                if profile[k][1] < 1e-4:
                    pts = pts[1:]
                elif profile[k + 1][1] < 1e-4:
                    pts = pts[:3]
                c = sum(pts, Vector()) / len(pts)
                self._skin(pts, mat, c - middle, up if mat in GRAINED else None, shift)
        for ring, (_, r), way in ((rings[0], profile[0], -up), (rings[-1], profile[-1], up)):
            if r > 0.02:
                self._skin(ring, mat, way, None, shift)

    def sweep(self, m, path, profile, mat, caps=True, plumb=True):
        """A moulding: the convex `profile` [(out, up)] carried along the local
        points `path`, mitred where it turns. `out` is to the right of the way
        it goes, level; `up` is plumb (a handrail's and a string's section is
        cut upright), or square to the path when `plumb` is off (a rope).
        Trim: it is no solid."""
        shift = (self.rng.random() * 9.0, self.rng.random() * 9.0)
        pts = [Vector(p) for p in path]
        n = len(pts)
        ways = [(pts[i + 1] - pts[i]).normalized() for i in range(n - 1)]
        rings = []
        for i, p in enumerate(pts):
            before, after = ways[max(0, i - 1)], ways[min(n - 2, i)]
            sides = []
            for way in (before, after):
                flat = Vector((way.x, way.y, 0.0))
                if flat.length < 1e-6:
                    flat = Vector((0, 1, 0))
                flat.normalize()
                sides.append(Vector((flat.y, -flat.x, 0.0)))
            side = (sides[0] + sides[1])
            side = side.normalized() if side.length > 1e-6 else sides[0]
            stretch = 1.0 / max(0.45, side.dot(sides[0]))
            along = (before + after).normalized() if (before + after).length > 1e-6 else before
            up = Vector((0, 0, 1)) if plumb else side.cross(along).normalized()
            rings.append([m @ (p + side * (o * stretch) + up * u) for (o, u) in profile])
        world = m.to_3x3()
        for i in range(n - 1):
            middle = (sum(rings[i], Vector()) + sum(rings[i + 1], Vector())) / (2 * len(profile))
            grain = (world @ ways[i]).normalized()
            for j in range(len(profile)):
                k = (j + 1) % len(profile)
                quad = [rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]]
                c = sum(quad, Vector()) / 4
                # Square to the path from its middle, which lies on the skin's side.
                off = c - middle
                off -= grain * off.dot(grain)
                self._skin(quad, mat, off, grain, shift)
        if caps:
            self._skin(rings[0], mat, -(world @ ways[0]), None, shift)
            self._skin(rings[-1], mat, world @ ways[-1], None, shift)

    def quad(self, corners, mat, uvs=None):
        """One face (a decal: a door, a pane), its UVs given or projected."""
        if not self.drawn:
            return
        f = self.bm.faces.new([self.bm.verts.new(Vector(c)) for c in corners])
        f.material_index = self._mat_index(mat)
        f.normal_update()
        if self.checked:
            self.pieces.append(([([Vector(c) for c in corners], f.normal.copy().normalized(), mat)], False, _maker(),
                                self.loose_id))
        if uvs:
            for loop, uv in zip(f.loops, uvs):
                loop[self.uv].uv = uv
        else:
            self._project(f, mat, None, 0, 0)
        self.triangles += len(corners) - 2

    # --- Solids in a local frame -----------------------------------------------------

    def box(self, m, x0, x1, y0, y1, z0, z1, mat, **kw):
        pts = [m @ Vector((x, y, z)) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        self.hull(pts, mat, **kw)

    def cbox(self, m, cx, cy, cz, sx, sy, sz, mat, **kw):
        """A box by its middle (x, y) and its foot (z)."""
        self.box(m, cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, cz, cz + sz, mat, **kw)

    def beam(self, m, a, b, w, d, mat="timber"):
        """A beam between two local points, `w` wide and `d` deep, its sides
        square to the local y (out) axis."""
        a, b = Vector(a), Vector(b)
        along = (b - a).normalized()
        out = Vector((0, 1, 0))
        side = along.cross(out)
        if side.length < 1e-4:
            side = along.cross(Vector((1, 0, 0)))
        side.normalize()
        up = side.cross(along).normalized()
        pts = []
        for p in (a, b):
            for s in (-w / 2, w / 2):
                for t in (-d / 2, d / 2):
                    pts.append(m @ (p + side * s + up * t))
        g = (m.to_3x3() @ along)
        self.hull(pts, mat, grain=g)

    def prism(self, m, poly_xz, y0, y1, mat, **kw):
        """A convex shape drawn in the local x-z plane, through y0..y1."""
        pts = [m @ Vector((x, y, z)) for (x, z) in poly_xz for y in (y0, y1)]
        self.hull(pts, mat, **kw)

    def cylinder(self, m, r0, r1, z0, z1, sides, mat, roof=None, cx=0.0, cy=0.0, phase=0.0):
        pts = []
        for i in range(sides):
            a = phase + 2 * math.pi * i / sides
            pts.append(m @ Vector((cx + r0 * math.cos(a), cy + r0 * math.sin(a), z0)))
            pts.append(m @ Vector((cx + r1 * math.cos(a), cy + r1 * math.sin(a), z1)))
        if r1 < 1e-3:
            pts = pts[::2] + [m @ Vector((cx, cy, z1))]
        self.hull(pts, mat, roof=roof)

    # --- Out ---------------------------------------------------------------------

    def object(self, collection=None):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for name in self.mats:
            me.materials.append(material(name) if not name.startswith("glow") else _materials[name])
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        return ob


# --- Walls with openings ------------------------------------------------------------

class Opening:
    """A way through a wall: its middle along the wall, its width, its sill and
    head over the wall's foot. A "window" has a pane that is seen through and
    stops a body (`blind`: painted glass with nothing behind it); a "door" has
    leaves hung in it (hang_door) in the picture `style`, one or two of them,
    swinging in, or out where `out` says so, hinged on the wall's low side
    (`hand` -1) or its high side; an "arch" is open."""

    def __init__(self, at, width, sill, head, kind="window", shutters=None, arch=False, blind=False, style="door_plain", leaves=None, hand=-1,
                 out=False):
        self.at, self.width, self.sill, self.head = at, width, sill, head
        self.kind, self.shutters, self.arch, self.blind = kind, shutters, arch, blind
        self.style, self.leaves, self.hand, self.out = style, leaves, hand, out

    @property
    def lo(self):
        return self.at - self.width / 2

    @property
    def hi(self):
        return self.at + self.width / 2

    def outline(self, z0=0.0, steps=7):
        """The opening's edge in the wall's x-z plane, from the foot of its low
        side over its head to the foot of its high side."""
        top = z0 + self.head
        if not self.arch:
            return [(self.lo, z0 + self.sill), (self.lo, top), (self.hi, top), (self.hi, z0 + self.sill)]
        r = self.width / 2
        arc = [(self.at - r * math.cos(math.pi * i / steps), top - r + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
        return [(self.lo, z0 + self.sill)] + arc + [(self.hi, z0 + self.sill)]


# How deep in its wall a window's pane stands, from the outer face.
RECESS = 0.14
# A door's leaf: how thick, how far short of its opening, how far it swings,
# and how high its foot stands over the street (the floor inside: a step up).
LEAF = 0.07
LEAF_GAP = 0.012
SWING = math.radians(96.0)
SILL = 0.16
# A wall no deeper than this is filled by the shut leaf's solid; in a deeper
# one the solid is LEAF_SOLID deep at the leaf's side of it.
LEAF_FILLS = 0.4
LEAF_SOLID = 0.3
# Every leaf hung so far, for the export to draw once each: its model's name to
# (picture, width, height).
LEAVES = {}


def hang_door(b, m, lo, hi, z0, z1, thick, style="door_plain", leaves=None, hand=-1, out=False):
    """A door in the opening lo..hi of a wall (a side frame: its outer face at
    y = 0, the wall behind it to -thick), its foot at z0 and its head at z1:
    the solid a shut one is, and for the game (scripts/zone/zone_doors.gd) the
    leaves it draws and swings. One leaf hinged on the low side (`hand` -1) or
    the high one, or two that meet."""
    wide = hi - lo
    leaves = leaves or (2 if wide > 1.5 else 1)
    deep = thick if thick <= LEAF_FILLS else LEAF_SOLID
    back, front = (-thick, -thick + deep) if not out else (-deep, 0.0)
    with b.ghost(door=True, camera=False, opaque=True):
        # A little into its jambs, its sill and its lintel.
        b.box(m, lo - 0.02, hi + 0.02, back, front, z0 - 0.05, z1, "timber")
    y = -thick + LEAF / 2 + 0.02 if not out else -LEAF / 2 - 0.02
    if thick < 0.2:
        y = -thick / 2
    w = (wide - LEAF_GAP * (leaves + 1)) / leaves
    h = z1 - z0 - LEAF_GAP * 1.5
    name = "%s_%d_%d" % (style, round(w * 100), round(h * 100))
    LEAVES[name] = (style, w, h)
    turn_to = m.to_3x3() @ Vector((0, 1 if out else -1, 0))
    hung = []
    for i in range(leaves):
        low_side = hand < 0 if leaves == 1 else i == 0
        way = m.to_3x3() @ Vector((1 if low_side else -1, 0, 0))
        hung.append({"model": name, "size": (w, h, LEAF), "yaw": math.atan2(way.y, way.x),
                     "turn": math.copysign(SWING, way.cross(turn_to).z),
                     "hinge": m @ Vector((lo + LEAF_GAP if low_side else hi - LEAF_GAP, y, z0 + LEAF_GAP / 2))})
    b.doors.append({"at": m @ Vector(((lo + hi) / 2, (back + front) / 2, z0 - 0.05)), "leaves": hung})


def door_leaf(b, style, w, h):
    """A door's leaf as its model is drawn: from its hinge at the origin along
    +x, upright, the planks on both faces, two strap hinges and a ring."""
    m = Matrix.Identity(4)
    t = LEAF / 2
    with b.deco():
        for s in (-1, 1):
            corners = [(0, s * t, 0), (w, s * t, 0), (w, s * t, h), (0, s * t, h)]
            b.picture(m, corners if s < 0 else [corners[1], corners[0], corners[3], corners[2]], style)
        for corners, way in (([(0, -t, 0), (0, t, 0), (0, t, h), (0, -t, h)], (-1, 0, 0)), ([(w, -t, 0), (w, t, 0), (w, t, h), (w, -t, h)], (1, 0, 0)),
                             ([(0, -t, h), (w, -t, h), (w, t, h), (0, t, h)], (0, 0, 1)), ([(0, -t, 0), (w, -t, 0), (w, t, 0), (0, t, 0)], (0, 0, -1))):
            b.face(m, corners, "timber", way)
        for s in (-1, 1):
            lo, hi = sorted((s * t, s * (t + 0.012)))
            for z in (h * 0.16, h * 0.82):
                b.box(m, 0.0, w * 0.62, lo, hi, z - 0.03, z + 0.03, "iron")
                b.prism(m @ frame((0, 0, 0), (1, 0, 0), (0, -s, 0)), [(w * 0.62, z - 0.045), (w * 0.62, z + 0.045), (w * 0.72, z)], -hi if s > 0 else lo,
                        -lo if s > 0 else hi, "iron")
            # The ring it is pulled by.
            q = m @ Matrix.Translation((w - 0.11, s * (t + 0.012), h * 0.47))
            b.box(q, -0.03, 0.03, *sorted((0.0, -s * 0.012)), -0.05, 0.05, "iron")
            ring = [(0.045 * math.sin(a), s * 0.018, -0.03 - 0.045 + 0.045 * math.cos(a)) for a in (2 * math.pi * i / 8 for i in range(9))]
            b.sweep(q, ring, [(-0.006, -0.006), (0.006, -0.006), (0.006, 0.006), (-0.006, 0.006)], "iron", caps=False, plumb=False)


def wall(b, m, length, z0, z1, thick, mat, openings=(), trim="timber", plinth=None, frame_mat=None):
    """A straight wall in a side frame (x along 0..length, y out: the outer
    face at y = 0, the wall behind it; z up), cut round its openings. Frames,
    sills, glass, shutters and doors are added to each opening."""
    with b.flags(opaque=True):
        _wall(b, m, length, z0, z1, thick, mat, openings, trim, plinth, frame_mat)


def _wall(b, m, length, z0, z1, thick, mat, openings, trim, plinth, frame_mat):
    ops = sorted(openings, key=lambda o: o.at)
    x = 0.0
    fm = frame_mat or trim
    for o in ops:
        a, c = o.at - o.width / 2, o.at + o.width / 2
        if a > x + 1e-3:
            b.box(m, x, a, -thick, 0, z0, z1, mat)
        if o.sill > 1e-3:
            b.box(m, a, c, -thick, 0, z0, z0 + o.sill, mat)
        top = z0 + o.head
        if o.arch:
            # A round head: voussoirs round the opening and the spandrels filled.
            r = o.width / 2
            spring = top - r
            steps = 7
            arc = [(o.at - r * math.cos(math.pi * i / steps), spring + r * math.sin(math.pi * i / steps))
                   for i in range(steps + 1)]
            mid = steps // 2
            for i in range(steps):
                corner = (a, z1) if i <= mid - 1 + (steps % 2) else (c, z1)
                b.prism(m, [corner, arc[i], arc[i + 1]], -thick, 0, mat)
            # The piece over the crown, between the two fans.
            b.prism(m, [(a, z1), arc[mid + (steps % 2)], (c, z1)], -thick, 0, mat)
            # Voussoirs in a contrasting stone, the keystone deeper, each a
            # little proud of the wall and a hair apart from the next.
            for i in range(steps):
                (ax, az), (bx, bz) = arc[i], arc[i + 1]
                mx, mz = (ax + bx) / 2 - o.at, (az + bz) / 2 - spring
                ln = math.hypot(mx, mz)
                depth = 0.6 if i == steps // 2 else 0.42
                # Each stone's sides run out from the arch's middle.
                (ux, uz), (vx, vz) = (ax - o.at, az - spring), (bx - o.at, bz - spring)
                ua, va = math.hypot(ux, uz), math.hypot(vx, vz)
                with b.deco():
                    b.prism(m, [(ax, az), (bx, bz), (bx + vx / va * depth, bz + vz / va * depth),
                                (ax + ux / ua * depth, az + uz / ua * depth)], 0.0, 0.09, "dressed")
        elif top < z1 - 1e-3:
            b.box(m, a, c, -thick, 0, top, z1, mat)
        x = c
        _dress_opening(b, m, o, z0, thick, fm, trim)
    if x < length - 1e-3:
        b.box(m, x, length, -thick, 0, z0, z1, mat)
    if plinth:
        x = 0.0
        for o in ops + [None]:
            # At a door the plinth stops short of the door's surround.
            end = (o.at - o.width / 2 - 0.13) if (o is not None and o.kind == "door") else (length if o is None else None)
            if end is None:
                continue
            if end > x + 0.05:
                with b.deco():
                    b.box(m, x, end, 0.0, 0.07, z0 - 0.2, z0 + plinth,
                          "ashlar_old" if mat != "ashlar_old" else "ashlar")
            if o is not None:
                x = o.at + o.width / 2 + 0.13


def _dress_opening(b, m, o, z0, thick, fm, trim):
    real = b.solid  # a dormer's front is trim: there is no room behind it
    with b.deco():
        _dress_opening_pieces(b, m, o, z0, fm, trim, real)
    if not real:
        return
    if o.kind == "door":
        # Under a round head the leaves stop at the springing, and a fixed
        # board fills the arch over them.
        foot, top = z0 + o.sill + SILL, z0 + o.head - (o.width / 2 if o.arch else 0.0)
        hang_door(b, m, o.lo, o.hi, foot, top, thick, o.style, o.leaves, o.hand, o.out)
        with b.deco():
            # The threshold, from face to face of the wall.
            b.box(m, o.lo, o.hi, -thick - 0.02, 0.03, foot - 0.12, foot - 0.002, "oak")
        with b.ghost(standable=True):
            b.box(m, o.lo - 0.02, o.hi + 0.02, -thick - 0.3, 0.03, z0 + o.sill - 0.3, foot, "oak")
        if o.arch:
            back = -thick + 0.02
            with b.flags(opaque=True):
                b.prism(m, [p for p in o.outline(z0)[1:-1]], back, back + LEAF, "timber")
    elif o.kind == "window" and not o.blind:
        with b.ghost():
            edge = o.outline(z0)
            b.prism(m, edge, -RECESS - 0.01, -RECESS + 0.01, "timber")


def _dress_opening_pieces(b, m, o, z0, fm, trim, real):
    a, c = o.lo, o.hi
    zs, zh = z0 + o.sill, z0 + o.head
    if o.kind == "door":
        b.box(m, a - 0.25, c + 0.25, 0.035, 0.6, zs - 0.3, zs + 0.09, "dressed")  # the step
    elif o.kind == "arch":
        pass  # an open arch: nothing in it
    else:
        b.face(m, [(x, -RECESS, z) for (x, z) in o.outline(z0)], "pane" if real and not o.blind else "glass", (0, 1, 0))
        # Mullions between its lights, and a transom across a tall one.
        lights = max(1, round(o.width / 0.62))
        for i in range(1, lights):
            x = a + o.width * i / lights
            b.box(m, x - 0.035, x + 0.035, -RECESS - 0.05, -RECESS + 0.05, zs, zh - (0.02 if not o.arch else o.width * 0.12), trim)
        if zh - zs > 1.45 and not o.arch:
            b.box(m, a, c, -RECESS - 0.035, -RECESS + 0.035, zs + (zh - zs) * 0.66 - 0.03, zs + (zh - zs) * 0.66 + 0.03, trim)
        b.box(m, a - 0.08, c + 0.08, 0.0, 0.14, zs - 0.1, zs, fm)  # the sill
    # The surround stands on the wall's face, not sunk into it: sunk, its
    # faces would share the planes of the wall's cut round the opening.
    if o.kind != "arch" and not o.arch:
        b.box(m, a - 0.12, a, 0.0, 0.06, zs, zh, fm)
        b.box(m, c, c + 0.12, 0.0, 0.06, zs, zh, fm)
        b.box(m, a - 0.16, c + 0.16, 0.0, 0.09, zh, zh + 0.16, fm)  # the lintel
    if o.shutters and o.kind == "window":
        half = o.width / 2
        for side, hinge in ((-1, a - 0.12), (1, c + 0.12)):
            # A shutter swung open against the wall beside the window, a little
            # off it so it never lies in the wall's face.
            far = hinge + side * half * 0.97
            b.box(m, min(hinge, far), max(hinge, far), 0.07, 0.12, zs, zh, o.shutters)


def side_frames(x0, y0, x1, y1):
    """The four side frames of a rectangle in a building's frame, front (-y)
    first, going round anticlockwise seen from above; each side's x runs its
    length and its y points out of the rectangle."""
    return [
        (frame((x0, y0, 0), (1, 0, 0), (0, -1, 0)), x1 - x0),
        (frame((x1, y0, 0), (0, 1, 0), (1, 0, 0)), y1 - y0),
        (frame((x1, y1, 0), (-1, 0, 0), (0, 1, 0)), x1 - x0),
        (frame((x0, y1, 0), (0, -1, 0), (-1, 0, 0)), y1 - y0),
    ]


def storey(b, m, x0, y0, x1, y1, z0, z1, thick, mat, openings, trim="timber", plinth=None, frame_mat=None):
    """Four walls round a rectangle (in the building frame m). Each wall stops
    `thick` short of its end so the next one owns the corner. `openings` is a
    list of four lists, front first."""
    for k, (fm, length) in enumerate(side_frames(x0, y0, x1, y1)):
        wall(b, m @ fm, length - thick, z0, z1, thick, mat, openings[k] if openings else (), trim, plinth, frame_mat)


def half_timber(b, m, length, z0, z1, openings, mat="timber", braces=True, studs=1.3):
    """A timber frame on a plaster wall (a side frame): sole and head plates,
    a mid rail, studs, and braces in the end panels, each standing 4 cm proud
    and sunk 6 cm into the wall. Studs keep clear of the openings. Trim: it
    stops nothing."""
    with b.deco():
        _half_timber(b, m, length, z0, z1, openings, mat, braces, studs)


def _half_timber(b, m, length, z0, z1, openings, mat, braces, studs):
    w, out, back = 0.2, 0.045, -0.06
    openings = sorted(openings, key=lambda o: o.at)
    # The plates stop a centimetre inside the wall's top and foot, whose
    # faces would otherwise share their planes (zfight.py).
    inset = 0.012
    b.box(m, -0.02, length + 0.02, back, out, z0 + inset, z0 + w, mat)
    b.box(m, -0.02, length + 0.02, back, out, z1 - w, z1 - inset, mat)
    mid = z0 + (z1 - z0) * 0.42
    count = max(2, int(length / studs))
    xs = [length * i / count for i in range(count + 1)]
    spans = [(o.at - o.width / 2 - 0.14, o.at + o.width / 2 + 0.14, o) for o in openings]

    def clear(x):
        return all(not (lo - 0.1 < x < hi + 0.1) for lo, hi, _ in spans)

    for x in xs:
        if clear(x) or x < 0.01 or x > length - 0.01:
            # The end studs stop a centimetre short of the wall's ends.
            xx = min(max(x, w / 2 + 0.01), length - w / 2 - 0.01)
            b.box(m, xx - w / 2, xx + w / 2, back, out + 0.005, z0 + w, z1 - w, mat)
    # The mid rail, broken at the openings, runs between the end studs (its
    # end in a stud's side would share that face's plane).
    cuts = [w]
    for lo, hi, o in spans:
        if o.sill + z0 < mid < o.head + z0:
            cuts += [lo, hi]
    cuts.append(length - w)
    for i in range(0, len(cuts), 2):
        if cuts[i + 1] - cuts[i] > 0.15:
            b.box(m, cuts[i], cuts[i + 1], back, out - 0.005, mid, mid + w * 0.8, mat)
    if braces and length > 2.5:
        for x_a, x_b in ((xs[0] + w, xs[1]), (xs[-1] - w, xs[-2])):
            if clear(x_b) and clear((x_a + x_b) / 2):
                b.beam(m, (x_a, out / 2, z0 + w), (x_b, out / 2, mid), w * 0.9, out - back - 0.01, mat)


def jetty_beam(b, m, length, z, depth_out, mat="timber"):
    """The bressumer a jettied floor stands on, with joist ends under it and
    a carved bracket at each end (a side frame). Trim."""
    with b.deco():
        _jetty_beam(b, m, length, z, depth_out, mat)


def _jetty_beam(b, m, length, z, depth_out, mat):
    # Its top stops 2.4 cm under the wall above: at z it would share the
    # plane of the top of the wall below, higher that of the floor, and a
    # centimetre down that of the frame's head plate.
    b.box(m, -0.3, length + 0.3, -0.15, depth_out + 0.075, z - 0.28, z - 0.024, mat)
    n = max(2, int(length / 0.55))
    for i in range(n + 1):
        x = length * i / n
        # The joist ends stand clear of whatever frame is on the wall below
        # (its studs stand 5 cm proud): a joist's side would otherwise now
        # and then lie in a stud's.
        b.box(m, x - 0.08, x + 0.08, 0.06, depth_out, z - 0.46, z - 0.28, mat)
    for x in (0.12, length - 0.12):
        b.beam(m, (x, 0.02, z - 1.25), (x, depth_out - 0.05, z - 0.3), 0.18, 0.18, mat)


# --- Roofs ---------------------------------------------------------------------------

def gable_roof(b, m, x0, x1, y0, y1, eave, pitch, mat, trim="timber", overhang=0.45, gable_over=0.35,
               thick=0.22, ridge_cap=True, hip=False, over_room=None):
    """A roof over the rectangle (building frame), its ridge along x: two
    slabs (four for a hip) leaving the attic hollow, so the gable ends are
    the walls' own (gable_end). The slabs' underside meets the wall's outer
    face just below the eave, so no gap shows under the eaves. Slopes take
    `mat`, the edges and the soffit `trim`. `over_room` is the thickness of
    the walls of a room open to the roof: each slope is then three solids, one
    over the walls and two over the room, so that what a body has over its
    head is the roof there and not the height of the eaves. Returns the
    ridge's height."""
    tan = math.tan(math.radians(pitch))
    cy = (y0 + y1) / 2
    half = (y1 - y0) / 2 + overhang
    ea = eave - 0.05 - overhang * tan  # the eave edge's underside
    rise = half * tan
    ridge_z = ea + thick + rise
    xa, xb = x0 - gable_over, x1 + gable_over
    inset = half if hip else 0.0
    yf, yb = y0 - overhang, y1 + overhang
    down = Vector((0, 0, -thick))

    def slab(top):
        top = [m @ Vector(p) for p in top]
        with b.flags(solid=b.solid and over_room is None, opaque=True):
            b.hull(top + [p + (m.to_3x3() @ down) for p in top], trim, roof=mat, jitter=0.012)

    if over_room is not None and b.solid:
        for s, edge in ((1, yf), (-1, yb)):
            cuts = [0.0, overhang + over_room, (overhang + over_room + half) / 2, half]
            for lo, hi in zip(cuts, cuts[1:]):
                with b.ghost(camera=True, opaque=True):
                    b.hull([m @ Vector((x, edge + s * v, ea + v * tan + t)) for x in (xa, xb) for v in (lo, hi) for t in (0.0, thick)], trim)

    et = ea + thick
    slab([(xa, yf, et), (xb, yf, et), (xb - inset, cy, ridge_z), (xa + inset, cy, ridge_z)])
    slab([(xa, yb, et), (xb, yb, et), (xb - inset, cy, ridge_z), (xa + inset, cy, ridge_z)])
    if hip:
        slab([(xa, yf, et), (xa, yb, et), (xa + inset, cy, ridge_z)])
        slab([(xb, yf, et), (xb, yb, et), (xb - inset, cy, ridge_z)])
    if ridge_cap and xb - inset - (xa + inset) > 0.3:
        with b.deco():
            b.beam(m, (xa + inset - 0.05, cy, ridge_z + 0.02), (xb - inset + 0.05, cy, ridge_z + 0.02), 0.26, 0.2,
                   "dressed" if mat.startswith("slate") else "timber")
    return ridge_z


def roof_underside(y, y0, y1, eave, pitch, overhang=0.45):
    """The height of a gable_roof's underside over the line y (building
    frame), for walls that close under it."""
    tan = math.tan(math.radians(pitch))
    ea = eave - 0.05 - overhang * tan
    cy = (y0 + y1) / 2
    return ea + (min(y, 2 * cy - y) - (y0 - overhang)) * tan


def gable_end(b, m, x0, x1, y0, y1, eave, pitch, mat, thick, overhang=0.45):
    """The wall that closes a gable roof's two ends, reaching 5 cm up into
    the slabs so no light shows between."""
    cy = (y0 + y1) / 2
    for x in (x0, x1 - thick):
        pts = []
        for xx in (x, x + thick):
            # From the eave exactly: overlapping the wall below, its face
            # would share that wall's plane in a flickering strip.
            pts += [m @ Vector((xx, y0, eave)), m @ Vector((xx, y1, eave)),
                    m @ Vector((xx, cy, roof_underside(cy, y0, y1, eave, pitch, overhang) + 0.05))]
        b.hull(pts, mat)


def gable_wall(b, m, width, eave, pitch, mat, thick, openings=(), trim="timber", frame_mat=None):
    """One gable of a roof over a room, in a side frame (the outer face at
    y = 0): the wall from the eave up into the slabs, cut round its windows,
    whose sills and heads are measured from the eave."""
    tan = math.tan(math.radians(pitch))

    def top(x):
        return eave + min(x, width - x) * tan

    with b.flags(opaque=True):
        x = 0.0
        for o in sorted(openings, key=lambda o: o.at) + [None]:
            end = width if o is None else o.lo
            _under_slope(b, m, x, end, eave, top, width, thick, mat)
            if o is None:
                break
            if o.sill > 1e-3:
                b.box(m, o.lo, o.hi, -thick, 0.0, eave, eave + o.sill, mat)
            _under_slope(b, m, o.lo, o.hi, eave + o.head, top, width, thick, mat)
            _dress_opening(b, m, o, eave, thick, frame_mat or trim, trim)
            x = o.hi


def _under_slope(b, m, x0, x1, z0, top, width, thick, mat):
    """The wall between x0 and x1 from z0 up to a gable's slopes."""
    pts = [(x0, z0), (x1, z0), (x1, top(x1)), (x0, top(x0))]
    if x0 < width / 2 < x1:
        pts.append((width / 2, top(width / 2)))
    pts = [p for i, p in enumerate(pts) if p not in pts[:i]]
    if len(pts) > 2:
        b.prism(m, pts, -thick, 0.0, mat)


def chimney(b, m, x, y, z0, z1, w=0.9, mat="ashlar"):
    b.cbox(m, x, y, z0, w, w, z1 - z0, mat, jitter=0.01)
    with b.deco():
        b.cbox(m, x, y, z1, w + 0.18, w + 0.18, 0.2, "dressed")
        b.cylinder(m @ Matrix.Translation((x + w * 0.15, y, 0)), 0.14, 0.12, z1 + 0.2, z1 + 0.62, 6, "tile_red")


def dormer(b, m, x, y_face, z, w, h, depth, roof, wall_mat="plaster", trim="timber"):
    """A dormer window standing out of a roof whose front slope falls toward
    -y: a front wall with its window, two cheeks behind it, a small gable
    roof running back into the main one. It stands on the roof's own solid,
    so it stops nothing of its own."""
    with b.deco():
        _dormer(b, m, x, y_face, z, w, h, depth, roof, wall_mat, trim)


def _dormer(b, m, x, y_face, z, w, h, depth, roof, wall_mat, trim):
    dm = m @ Matrix.Translation((x - w / 2, y_face, 0))
    wall(b, dm @ frame((0, 0, 0), (1, 0, 0), (0, -1, 0)), w, z, z + h, 0.12, wall_mat,
         [Opening(w / 2, w * 0.5, 0.3, h - 0.25)], trim)
    for cx in (0.0, w - 0.12):
        b.box(dm, cx, cx + 0.12, 0.12, depth, z - 1.5, z + h, wall_mat)
    rm = dm @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))
    gable_roof(b, rm, 0.0, depth, -w, 0.0, z + h, 50, roof, trim, overhang=0.15, gable_over=0.18, thick=0.12,
               ridge_cap=False)
    gable_end(b, rm, 0.0, depth, -w, 0.0, z + h, 50, wall_mat, 0.12, overhang=0.15)


# --- Buildings -----------------------------------------------------------------------

def townhouse(b, m, w=6.0, d=9.0, floors=3, jetty=0.5, ground="plaster", upper="plaster", roof="slate",
              trim="timber", shop=False, seed=0, crooked=0.02):
    """A tall narrow house, its gable to the street (front, -y): a stone or
    plaster ground floor, each floor above jettied out over the street, a
    timber frame on the plaster, a steep roof, a chimney and a dormer."""
    rng = random.Random(seed)
    lean = Matrix.Rotation(rng.uniform(-crooked, crooked), 4, "Y")
    m = m @ lean
    zh = [0.0, 3.1] + [3.1 + 2.8 * i for i in range(1, floors)]
    thick = 0.35
    x0, x1, y0, y1 = 0.0, w, 0.0, d
    # The ground floor.
    door_x = w * (0.3 if shop else 0.25)
    front = [Opening(door_x, 1.1, 0.0, 2.3, "door")]
    if shop:
        front.append(Opening(w * 0.68, w * 0.42, 0.6, 2.4, shutters="paint_compact"))
    else:
        front.append(Opening(w * 0.7, 1.0, 0.9, 2.2))
    ground_mat = ground
    storey(b, m, x0, y0, x1, y1, 0.0, zh[1], thick, ground_mat,
           [front, [Opening(d * 0.5, 0.8, 1.0, 2.2)], [], [Opening(d * 0.6, 0.8, 1.0, 2.2)]],
           trim, plinth=0.5 if ground_mat.startswith("plaster") else None)
    # Floors above, each jettied out over the one below at the front.
    off = 0.0
    for f in range(1, floors):
        z0 = zh[f]
        z1 = z0 + 2.8 if f < floors - 1 else z0 + 2.6
        off_prev, off = off, off + jetty
        fy0 = y0 - off
        jetty_beam(b, m @ frame((x0 - 0.15, y0 - off_prev, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0, jetty)
        wins = [Opening(w * 0.3, 1.0, 0.8, 2.1, shutters="paint_compact" if rng.random() < 0.4 else None),
                Opening(w * 0.72, 1.0, 0.8, 2.1)] if w > 5 else [Opening(w * 0.5, 1.1, 0.8, 2.1)]
        sides = [Opening(d * 0.4, 0.8, 0.9, 2.1)]
        storey(b, m, x0, fy0, x1, y1, z0, z1, thick, upper, [wins, sides, [Opening(w * 0.5, 0.9, 0.9, 2.1)], sides],
               trim)
        if upper.startswith("plaster"):
            for k, (fm, length) in enumerate(side_frames(x0, fy0, x1, y1)):
                ops = wins if k == 0 else (sides if k in (1, 3) else [Opening(w * 0.5, 0.9, 0.9, 2.1)])
                half_timber(b, m @ fm, length - thick, z0, z1, ops, trim)
    top = z1
    fy0 = y0 - off
    # The roof's ridge runs back from the street: build it in a frame turned
    # so its x runs along the house's depth.
    rm = m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))
    pitch = 52 + rng.uniform(-3, 4)
    ridge = gable_roof(b, rm, fy0, y1, -w, 0, top, pitch, roof, trim, overhang=0.35, gable_over=0.45)
    gable_end(b, rm, fy0, y1, -w, 0, top, pitch, upper, thick, overhang=0.35)
    # A small window high in the front gable.
    gm = m @ frame((0, fy0, 0), (1, 0, 0), (0, -1, 0))
    b.quad([gm @ Vector((w / 2 - 0.35, 0.03, top + 0.9)), gm @ Vector((w / 2 + 0.35, 0.03, top + 0.9)),
            gm @ Vector((w / 2 + 0.35, 0.03, top + 1.7)), gm @ Vector((w / 2 - 0.35, 0.03, top + 1.7))], "glass")
    for z0g, z1g in ((top + 0.75, top + 0.9), (top + 1.7, top + 1.85)):
        b.box(gm, w / 2 - 0.47, w / 2 + 0.47, -0.06, 0.09, z0g, z1g, trim)
    for xg in (w / 2 - 0.47, w / 2 + 0.35):
        b.box(gm, xg, xg + 0.12, -0.06, 0.09, top + 0.9, top + 1.7, trim)
    chimney(b, m, w * (0.8 if rng.random() < 0.5 else 0.2), y1 - 1.6, top - 1.0, ridge + 1.3)
    return ridge


def counting_house(b, m, w=18.0, d=10.0):
    """The Dockmasters' Compact's counting-house on the quay: an arcade of
    dressed stone at the ground, a jettied timber floor over it, an attic
    under a hipped slate roof, a lantern on the ridge and the Compact's seal
    over the middle arch."""
    thick = 0.5
    arches = 5
    span = w / arches
    front = [Opening(span * (i + 0.5), span * 0.62, 0.0, 3.6, "arch", arch=True) for i in range(arches)]
    storey(b, m, 0, 0, w, d, 0.0, 4.4, thick, "ashlar",
           [front, [Opening(d * 0.5, 1.2, 0.0, 2.6, "door")], [Opening(w * 0.3, 1.0, 1.2, 2.8),
            Opening(w * 0.7, 1.0, 1.2, 2.8)], [Opening(d * 0.5, 1.0, 1.2, 2.8)]], "timber", frame_mat="dressed")
    # The arcade's back wall, set behind the arches, with doors and windows.
    back = frame((0.5, 2.6, 0), (1, 0, 0), (0, -1, 0))
    wall(b, m @ back, w - 1.0, 0.0, 4.4, 0.3, "plaster_ochre",
         [Opening((w - 1.0) * (i + 0.5) / arches, 1.1, 0.0 if i % 2 == 0 else 1.0, 2.5,
                  "door" if i % 2 == 0 else "window") for i in range(arches)], "timber")
    b.box(m, 0.1, w - 0.1, 0.1, 2.6, 4.0, 4.388, "deck")  # the arcade's ceiling, just under the wall's top
    with b.deco():
        # The string course, and pilasters between the arches.
        b.box(m, -0.12, w + 0.12, -0.12, 0.1, 4.25, 4.55, "dressed")
        for i in range(arches + 1):
            x = min(max(span * i, 0.3), w - 0.3)
            b.box(m, x - 0.3, x + 0.3, -0.08, 0.0, 0.0, 4.25, "ashlar")  # on the front's face (out is -y)
        # The Compact's banner on the pilasters either side of the middle arches.
        for i in (1, arches - 1):
            b.models.append(("wall_banner", m @ frame((span * i, -0.08, 1.95), (1, 0, 0), (0, -1, 0))))
    # The upper floor, jettied 0.6 m over the quay.
    z0, z1 = 4.55, 7.6
    jetty_beam(b, m @ frame((-0.15, 0, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0 + 0.02, 0.6)
    wins = [Opening(span * (i + 0.5), 1.2, 0.7, 2.4, shutters="paint_compact") for i in range(arches)
            if i != arches // 2]
    sides = [Opening(d * 0.33, 1.0, 0.8, 2.4), Opening(d * 0.7, 1.0, 0.8, 2.4)]
    storey(b, m, 0, -0.6, w, d, z0, z1, 0.35, "plaster", [wins, sides, wins[1::2], sides], "timber")
    for k, (fm, length) in enumerate(side_frames(0, -0.6, w, d)):
        ops = wins if k == 0 else (sides if k in (1, 3) else wins[1::2])
        half_timber(b, m @ fm, length - 0.35, z0, z1, ops, "timber", studs=1.1)
    # The roof, hipped, with two dormers to the quay and a lantern.
    ridge = gable_roof(b, m, 0, w, -0.6, d, z1, 46, "slate", "timber", overhang=0.6, gable_over=0.6, hip=True)
    for x in (w * 0.3, w * 0.7):
        dormer(b, m, x, -0.6, z1, 1.7, 1.9, 2.6, "slate")
    lm = m @ Matrix.Translation((w / 2, (d - 0.6) / 2, 0))
    with b.deco():
        _counting_house_crown(b, m, lm, w, z0, ridge)
    for x in (2.0, w - 2.0):
        chimney(b, m, x, d - 1.3, z1 - 0.5, ridge + 0.8)
    return ridge


def _counting_house_crown(b, m, lm, w, z0, ridge):
    """The lantern, the vane and the seal: trim."""
    b.cylinder(lm, 1.0, 1.0, ridge - 0.6, ridge + 1.6, 8, "paint_compact", phase=math.pi / 8)
    b.cylinder(lm, 1.35, 0.0, ridge + 1.6, ridge + 3.4, 8, "slate", phase=math.pi / 8)
    b.cylinder(lm, 0.05, 0.05, ridge + 3.2, ridge + 4.6, 4, "iron")
    # The weather vane: the Compact's ship.
    b.box(lm, -0.6, 0.6, -0.02, 0.02, ridge + 4.1, ridge + 4.35, "iron")
    b.prism(lm @ frame((0, 0, 0), (1, 0, 0), (0, -1, 0)), [(-0.1, ridge + 4.35), (0.1, ridge + 4.35),
            (0.0, ridge + 4.9)], -0.02, 0.02, "iron")
    # The seal over the middle arch: a painted roundel in a stone ring.
    # (On the upper floor's middle bay, where a window would be.)
    seal = m @ Matrix.Translation((w / 2, -0.6, z0 + 1.55)) @ Matrix.Rotation(math.radians(90), 4, "X")
    b.cylinder(seal, 0.78, 0.78, -0.08, 0.08, 16, "dressed")
    b.cylinder(seal, 0.62, 0.62, 0.0, 0.14, 16, "paint_compact")
    for i in range(7):
        # The seven docks: seven iron studs round the roundel.
        a = 2 * math.pi * i / 7 + math.pi / 2
        b.cylinder(seal @ Matrix.Translation((math.cos(a) * 0.45, math.sin(a) * 0.45, 0)), 0.07, 0.07, 0.1,
                   0.18, 6, "iron")


def fisher_cottage(b, m, w=6.5, d=5.0, deck_z=2.2, water=0.0, bed=-2.5):
    """A fisher's cottage on piles over the river mouth: tarred boards, a
    shingle roof with a lean-to on one side, a deck round it, a ladder to the
    water, a net hung out to dry."""
    # The piles and the deck.
    px = [-1.2, w * 0.33, w * 0.66, w + 1.2]
    py = [-2.0, d * 0.5, d + 0.6]
    with b.deco():
        for x in px:
            for y in py:
                b.cylinder(m @ Matrix.Translation((x, y, 0)), 0.17, 0.15, bed, deck_z - 0.25, 6, "timber",
                           phase=x * 3.1)
        b.box(m, -1.5, w + 1.5, -2.3, d + 0.9, deck_z - 0.25, deck_z - 0.08, "timber")
    with b.flags(standable=True):
        b.box(m, -1.5, w + 1.5, -2.3, d + 0.9, deck_z - 0.08, deck_z, "deck")
    # The rail at the deck's front, and the ladder down to the water.
    fr = frame((-1.45, -2.25, 0), (1, 0, 0), (0, -1, 0))
    for x in [0.0, 2.0, 4.2, 6.4, w + 2.9]:
        b.box(m @ fr, x, x + 0.1, -0.1, 0.0, deck_z, deck_z + 0.97, "timber")
    # The rail stands a centimetre proud of the posts, its top over theirs.
    b.box(m @ fr, -0.012, w + 3.012, -0.12, 0.012, deck_z + 0.9, deck_z + 1.0, "timber")
    lx = w * 0.55
    with b.deco():
        for s in (0, 0.55):
            b.beam(m, (lx + s, -2.45, water - 0.5), (lx + s, -2.32, deck_z + 0.9), 0.08, 0.08)
        for k in range(7):
            z = water + 0.1 + k * (deck_z - water) / 6.5
            b.box(m, lx, lx + 0.55, -2.44, -2.38, z, z + 0.05, "timber")
    # The cottage.
    z0, z1 = deck_z, deck_z + 2.6
    storey(b, m, 0, 0, w, d, z0, z1, 0.15, "boards_tarred",
           [[Opening(w * 0.3, 0.95, 0.0, 2.1, "door"), Opening(w * 0.72, 0.9, 0.9, 1.9, shutters="paint_red")],
            [Opening(d * 0.5, 0.7, 1.0, 1.8)], [], [Opening(d * 0.5, 0.7, 1.0, 1.8)]], "timber")
    ridge = gable_roof(b, m, 0, w, 0, d, z1, 42, "shingle", "timber", overhang=0.4, gable_over=0.3)
    gable_end(b, m, 0, w, 0, d, z1, 42, "boards_tarred", 0.15, overhang=0.4)
    # A lean-to store on the east side.
    b.box(m, w, w + 1.8, 0.6, d - 0.4, z0, z0 + 2.0, "boards_grey")
    b.hull([m @ Vector((w - 0.1, y, z)) for y in (0.3, d - 0.1) for z in (z0 + 2.4, z0 + 2.55)]
           + [m @ Vector((w + 2.1, y, z)) for y in (0.3, d - 0.1) for z in (z0 + 1.75, z0 + 1.9)], "timber",
           roof="shingle")
    with b.deco():
        # The stove pipe.
        b.cylinder(m @ Matrix.Translation((w * 0.75, d * 0.7, 0)), 0.16, 0.16, ridge - 1.2, ridge + 0.9, 6,
                   "iron")
        # A net drying on two poles.
        for x in (-1.2, 1.4):
            b.cylinder(m @ Matrix.Translation((x, -1.9, 0)), 0.06, 0.05, deck_z, deck_z + 2.4, 5, "timber")
    return ridge


def round_tower(b, m, r, height, roof_h=0.0, mat="ashlar_old", sides=14, batter=0.6, merlons=True):
    """A round tower: a battered foot, a string course, a parapet of merlons,
    and a conical roof (roof_h > 0) or an open top."""
    b.cylinder(m, r + batter, r, -1.0, 2.2, sides, mat)
    b.cylinder(m, r, r, 2.2, height, sides, mat)
    with b.deco():
        b.cylinder(m, r + 0.22, r + 0.22, height, height + 0.35, sides, "dressed")
    if merlons:
        n = sides
        for i in range(n):
            if i % 2:
                continue
            a = 2 * math.pi * (i + 0.5) / n
            mm = m @ Matrix.Translation((math.cos(a) * (r + 0.05), math.sin(a) * (r + 0.05), 0)) @ \
                Matrix.Rotation(a, 4, "Z")
            b.cbox(mm, 0, 0, height + 0.35, 0.5, 2 * math.pi * r / n * 0.9, 1.05, mat, jitter=0.02)
    if roof_h > 0:
        b.cylinder(m, r - 0.3, r - 0.3, height + 0.35, height + 0.8, sides, mat)
        b.cylinder(m, r + 0.25, 0.0, height + 0.8, height + 0.8 + roof_h, sides, "slate")
        with b.deco():
            b.cylinder(m, 0.05, 0.05, height + 0.8 + roof_h - 0.2, height + 0.8 + roof_h + 1.4, 4, "iron")
    # Arrow slits.
    with b.deco():
        for k in range(4):
            a = 2 * math.pi * (k + 0.3) / 4
            sm = m @ Matrix.Translation((math.cos(a) * (r + 0.01), math.sin(a) * (r + 0.01), 0)) @ \
                Matrix.Rotation(a, 4, "Z")
            b.cbox(sm, 0, 0, height * 0.55, 0.1, 0.22, 1.4, "iron")


def curtain_wall(b, m, length, height, thick=2.2, mat="ashlar_old", hoarding=None):
    """A stretch of town wall along x (a side frame: the outer face at
    y = 0, out is +y, the wall behind it at -y): a battered foot, a walk behind a
    parapet of merlons, and optionally a timber hoarding over the field side
    from x = hoarding[0] to hoarding[1]."""
    b.hull([m @ Vector((x, y, z)) for x in (0, length) for (y, z) in
            ((0.9, -1.0), (0.0, 2.6), (-thick, 2.6), (-thick, -1.0))], mat)
    b.box(m, 0, length, -thick, 0.0, 2.6, height, mat)
    with b.deco():
        b.box(m, 0, length, 0.0, 0.12, height - 0.35, height - 0.012, "dressed")
    n = max(2, int(length / 2.4))
    for i in range(n):
        x = (i + 0.5) * length / n
        b.box(m, x - 0.7, x + 0.7, -0.55, 0.0, height, height + 1.15, mat, jitter=0.03)
    # The rear parapet, low.
    b.box(m, 0, length, -thick, -thick + 0.35, height, height + 0.488, mat)
    if hoarding:
        with b.deco():
            _hoarding(b, m, height, hoarding)


def _hoarding(b, m, height, hoarding):
    if True:
        h0, h1 = hoarding
        z = height + 0.1
        for x in [h0 + (h1 - h0) * i / 6 for i in range(7)]:
            b.beam(m, (x, -0.3, z - 1.5), (x, 1.3, z - 0.05), 0.2, 0.2)
        b.box(m, h0, h1, 0.0, 1.5, z - 0.05, z + 0.08, "deck")
        b.box(m, h0, h1, 1.25, 1.45, z + 0.08, z + 1.9, "boards_grey")
        b.hull([m @ Vector((x, y, zz)) for x in (h0 - 0.2, h1 + 0.2) for (y, zz) in
                ((1.7, z + 1.8), (1.7, z + 1.95), (-0.7, z + 2.9), (-0.7, z + 3.05))], "timber", roof="shingle")
        for x in [h0 + 0.8 + (h1 - h0 - 1.6) * i / 3 for i in range(4)]:
            b.box(m, x - 0.25, x + 0.25, 1.2, 1.5, z + 0.7, z + 1.4, "iron")


def gatehouse(b, m, opening=4.2, clear=4.6, depth=7.0, height=10.5):
    """The Charter Gate: two round-fronted towers flanking an arched way
    through, a portcullis half raised, machicolations under the parapet over
    the arch, the Greyveil banner. The way through runs along local y."""
    tw = 3.4
    for sx in (-1, 1):
        cx = sx * (opening / 2 + tw / 2)
        b.box(m, cx - tw / 2, cx + tw / 2, -depth / 2 + 1.2, depth / 2, -1.0, height, "ashlar_old")
        round_tower(b, m @ Matrix.Translation((cx, -depth / 2 + 1.2, 0)), tw / 2 + 0.2, height + 1.2,
                    sides=12, batter=0.5)
    # The arch: the wall over the way, its round head built of voussoirs.
    am = m @ frame((-opening / 2, -depth / 2 + 1.2, 0), (1, 0, 0), (0, -1, 0))
    wall(b, am, opening, 0.0, height, depth - 1.2, "ashlar_old",
         [Opening(opening / 2, opening, 0.0, clear + opening / 2, "arch", arch=True)], frame_mat="dressed")
    # The portcullis, half raised into the arch.
    pm = m @ Matrix.Translation((0, -depth / 2 + 0.3, 0))
    with b.deco():
        _gate_trim(b, m, pm, opening, clear, depth, height)


def _gate_trim(b, m, pm, opening, clear, depth, height):
    for i in range(7):
        x = -opening / 2 + 0.3 + i * (opening - 0.6) / 6
        b.box(pm, x - 0.06, x + 0.06, -0.06, 0.06, clear * 0.62, clear + opening / 2 - 0.2, "iron")
    for k in range(5):
        z = clear * 0.62 + 0.15 + k * 0.6
        b.box(pm, -opening / 2 + 0.2, opening / 2 - 0.2, -0.08, 0.08, z, z + 0.1, "iron")
    # Machicolations: corbels carrying the parapet out over the arch.
    fm = m @ frame((-opening / 2 - 0.3, -depth / 2 + 1.2, 0), (1, 0, 0), (0, -1, 0))
    for i in range(6):
        x = 0.25 + i * (opening + 0.1) / 5
        b.box(fm, x - 0.18, x + 0.18, 0.0, 0.75, height - 1.4, height - 0.3, "dressed")
    b.box(fm, -0.1, opening + 0.7, 0.0, 0.85, height - 0.3, height + 0.3, "dressed")
    for i in range(4):
        x = 0.35 + i * opening / 3
        with b.flags(solid=True):
            b.box(fm, x - 0.45, x + 0.45, 0.3, 0.85, height + 0.3, height + 1.3, "ashlar_old", jitter=0.02)
    # The banner from the parapet.
    bm = m @ Matrix.Translation((0, -depth / 2 + 0.2, 0))
    b.box(bm, -0.9, 0.9, -0.08, 0.06, height - 3.2, height - 0.3, "paint_green")


def pier(b, m, length, width=4.0, deck_z=2.3, bed=-3.5, spacing=3.0):
    """A timber pier along -y from the quay's face: piles in pairs, cross
    beams, a plank deck, bollards along its sides."""
    n = int(length / spacing)
    for i in range(n + 1):
        y = -i * spacing
        with b.deco():
            for x in (-width / 2 + 0.25, width / 2 - 0.25):
                # The pile ends inside the beam, its top not in the beam's.
                b.cylinder(m @ Matrix.Translation((x, y, 0)), 0.2, 0.18, bed, deck_z - 0.22, 7, "timber", phase=y)
            b.box(m, -width / 2 - 0.2, width / 2 + 0.2, y - 0.15, y + 0.15, deck_z - 0.45, deck_z - 0.2,
                  "timber")
        if i % 2 == 0 and i > 0:
            for x in (-width / 2 + 0.15, width / 2 - 0.15):
                b.cylinder(m @ Matrix.Translation((x, y, 0)), 0.22, 0.2, deck_z, deck_z + 0.7, 8, "timber")
    with b.flags(standable=True):
        b.box(m, -width / 2, width / 2, -length, 0.3, deck_z - 0.2, deck_z, "deck")


def treadwheel_crane(b, m, wheel_r=2.4):
    """A treadwheel crane on the quay's edge: a wheel men walk in, an
    A-frame carrying it, the jib reaching out over the water with its rope
    and hook. Its jib points along -y. Only its two sills stop a body."""
    with b.deco():
        _crane(b, m, wheel_r)
    for sx in (-1.1, 1.1):
        b.box(m, sx - 0.2, sx + 0.2, -2.3, 2.9, 0.0, 0.35, "timber")


def _crane(b, m, wheel_r):
    for sx in (-1.1, 1.1):
        b.beam(m, (sx, 2.6, 0.0), (sx, 0.0, 5.4), 0.32, 0.32)
        # A shade narrower, so the two legs' sides never share a plane where
        # they meet.
        b.beam(m, (sx, -2.0, 0.0), (sx, 0.0, 5.4), 0.29, 0.29)
    b.beam(m, (-1.3, 0.0, 5.4), (1.3, 0.0, 5.4), 0.3, 0.3)
    # The wheel: two rings of segments and the treads between.
    seg = 14
    for side in (-0.8, 0.8):
        for i in range(seg):
            a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
            p0 = (side, math.cos(a0) * wheel_r, 2.9 + math.sin(a0) * wheel_r)
            p1 = (side, math.cos(a1) * wheel_r, 2.9 + math.sin(a1) * wheel_r)
            b.beam(m, p0, p1, 0.14, 0.18)
            if i % 2 == 0:
                b.beam(m, (side, 0, 2.9), p0, 0.1, 0.12)
    for i in range(seg):
        a = 2 * math.pi * (i + 0.5) / seg
        # On the ring segments' centre line, so a tread's faces keep 1.25 cm
        # from theirs where a segment lies level.
        tr = wheel_r * math.cos(math.pi / seg)
        y, z = math.cos(a) * tr, 2.9 + math.sin(a) * tr
        b.beam(m, (-0.85, y, z), (0.85, y, z), 0.115, 0.115)
    b.cylinder(m @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.2, 0.2, -1.4, 1.4, 8, "iron",
               cx=-2.9, cy=0.0)
    # The jib.
    b.beam(m, (0.0, 0.4, 5.0), (0.0, -6.5, 9.8), 0.36, 0.36)
    b.beam(m, (0.0, 2.6, 0.2), (0.0, -1.0, 7.6), 0.24, 0.24)
    b.cylinder(m, 0.035, 0.035, 3.2, 9.7, 4, "timber_new", cx=0.0, cy=-6.4)
    b.box(m, -0.15, 0.15, -6.6, -6.2, 2.9, 3.3, "iron")


def one_of(names, m):
    """One of `names`, the same one at the same spot on every build."""
    t = m.translation
    return random.Random("%.1f %.1f" % (t.x, t.y)).choice(names)


def scaled(m, x, y, z):
    return m @ Matrix.Diagonal((x, y, z, 1.0))


def bollard(b, m):
    # The model is 0.8 m tall and slim: squat enough that a body stands on it.
    piece = one_of(["bollard_oak", "bollard_stone", "bollard_oak_hawser", "bollard_stone_hawser"], m)
    with b.loose(), b.drawn_as(piece, scaled(m, 1.15, 1.15, 0.86)):
        b.cylinder(m, 0.24, 0.22, 0.0, 0.55, 8, "iron")
        b.cylinder(m, 0.3, 0.3, 0.55, 0.68, 8, "iron")


def barrel(b, m, s=1.0, piece=None):
    piece = piece or one_of(["barrel_water", "barrel_grey", "barrel_ale"], m)
    with b.loose(), b.drawn_as(piece, scaled(m, s, s, s)):
        b.cylinder(m, 0.34 * s, 0.4 * s, 0.0, 0.45 * s, 8, "timber")
        b.cylinder(m, 0.4 * s, 0.34 * s, 0.45 * s, 0.9 * s, 8, "timber")
        for z in (0.12, 0.78):
            b.cylinder(m, 0.38 * s + 0.01, 0.38 * s + 0.01, z * s, (z + 0.05) * s, 8, "iron")


def crate(b, m, s=1.0, piece=None):
    piece = piece or one_of(["crate_plain", "crate_strapped", "crate_compact"], m)
    with b.loose(), b.drawn_as(piece, scaled(m, s, s, s)):
        b.cbox(m, 0, 0, 0, 0.9 * s, 0.9 * s, 0.8 * s, "timber_new", jitter=0.01)
        b.cbox(m, 0, 0, 0.8 * s, 0.95 * s, 0.95 * s, 0.06 * s, "timber")


def rowboat(b, m, length=5.0, beam=1.5, z=0.0):
    """A small clinker boat afloat: a hull as two halves, thwarts across it.
    Scenery a swimmer passes through."""
    piece = one_of(["rowboat_moored_blue", "rowboat_moored_black"], m)
    with b.deco(), b.drawn_as(piece, scaled(m, beam / 1.7, length / 5.4, 1.0)):
        _rowboat(b, m, length, beam, z)


def _rowboat(b, m, length, beam, z):
    pts = []
    for t, wid, keel in ((0.0, 0.05, 0.75), (0.15, 0.55, 0.25), (0.5, 1.0, 0.0), (0.85, 0.6, 0.2), (1.0, 0.15, 0.65)):
        y = -length / 2 + t * length
        for sx in (-1, 1):
            pts.append(m @ Vector((sx * wid * beam / 2, y, z + 0.6 + keel * 0.25)))
            pts.append(m @ Vector((sx * wid * beam / 2 * 0.55, y, z - 0.25 + keel * 0.5)))
    b.hull(pts, "boards_grey")
    for y in (-0.6, 0.6):
        b.box(m, -beam / 2 + 0.05, beam / 2 - 0.05, y - 0.13, y + 0.13, z + 0.45, z + 0.65, "timber")
