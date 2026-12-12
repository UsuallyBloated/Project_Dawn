@tool
class_name LowPoly
extends RefCounted

# A builder for the zone's placeholder scenery: flat-shaded, vertex-coloured
# meshes made of a few plain solids (boxes, gabled roofs, tapered columns,
# lumpy spheres). The low-poly look with no art files: each solid is added
# through a Transform3D, so a wall, a tent or a tree is a dozen calls, and one
# builder commits to one mesh however many solids went in.
#
# Nothing built here is a physics body. What stops a player is the zone's
# obstacle data (scripts/zone/zone_obstacles.gd), which the server holds too,
# and it is made from what this builder records: every closed solid (a box, a
# gable, a column, a blob) notes the corners it was built from in `volumes()`,
# and tools/export_obstacles.gd turns each into a boundary that follows the
# solid's own shape. Loose triangles and sheets (a banner, a web, a tent's
# flap) are surfaces, not solids, and record nothing. Set `solid = false`
# round anything a player is meant to walk through: it is drawn and records
# nothing. Every solid in a body's way is stood on, at the top of its highest
# corner (the bake decides, zone_obstacle_bake.gd). Set `standable = true`
# round a piece built to be stood on (a dais, a step, a deck, a bridge and its
# piers; see docs/design/standing_on_scenery.md): its solids are floors even
# high in the air, a body walks under them where their underside clears its
# head, and the checks hold them to be reachable (tools/check_standables.gd).
# Only a piece whose top is flat and level should be marked so.
#
# Two more things a builder can be told. `blocks_camera` (off by default) marks
# the solids of a building a body walks into: its thin walls and its roof stop
# the chase camera whatever their size (zone_camera_blockers.gd), so the camera
# stays in the room with the player. And `record_faces` (static, off outside
# tools) keeps every primitive's triangles for tools/check_zone_zfight.gd,
# which looks for two faces drawn in one plane.
#
# Z-fighting: two faces in the same plane that overlap flicker, because the
# depth buffer cannot order them. Nothing here may be built flush with another
# face it can be seen beside: lift, sink or stand one proud by a few
# centimetres (a floor above the ground, a sign off its wall, a table top wider
# than its frame). The material is two-sided, so the rule holds for faces that
# look opposite ways too, unless a solid's own body hides the join.
#
# Usage: var b := LowPoly.new(); b.box(...); b.cone(...); var mesh := b.mesh()

const GLOW_SHADER := preload("res://assets/materials/glow.gdshader")

static var _solid_material: StandardMaterial3D
static var _glow_materials: Dictionary = {}

var _st := SurfaceTool.new()
var _count := 0
# Each solid's colour is nudged by up to this much, so a wall of boxes is not
# one flat tone. Seeded, so the scenery is the same on every client.
var _rng := RandomNumberGenerator.new()
var jitter := 0.06
# Whether the solids added from here on stand in a body's way (see the header).
var solid := true
# Whether they also stop the chase camera whatever their size (see the header).
var blocks_camera := false
# Whether their tops are floors a body stands on (see the header).
var standable := false
# Tools only: keep every primitive's triangles (see the header).
static var record_faces := false
# One entry per recorded solid: [its corners (PackedVector3Array), how much of
# its outline blocks a line of sight (1 for a box, less for a shape that
# tapers: a cone is half as wide on average as its foot), whether its top is a
# floor (`standable`)].
var _volumes: Array = []
# The corners of every solid added while `blocks_camera` was on.
var _camera_volumes: Array = []
# With `record_faces`: [triangle corners (PackedVector3Array), whether they
# close a solid (false for a loose sheet or triangle)] per primitive.
var _faces: Array = []
var _capture := PackedVector3Array()
var _capturing := false


func _init(seed_value: int = 1) -> void:
	_rng.seed = seed_value
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Smooth group -1: every triangle gets its own normal in generate_normals.
	_st.set_smooth_group(-1)


func is_empty() -> bool:
	return _count == 0


# The built mesh, with the shared opaque material (or a glowing one).
func mesh(glow_energy: float = 0.0) -> ArrayMesh:
	_st.generate_normals()
	var out := _st.commit()
	out.surface_set_material(0, glow_material(glow_energy) if glow_energy > 0.0 else solid_material())
	return out


# A MeshInstance3D holding the built mesh, seen out to `range_end` metres
# (0 for always).
func instance(node_name: String, range_end: float = 0.0, glow_energy: float = 0.0, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh(glow_energy)
	mi.visibility_range_end = range_end
	if not shadows or glow_energy > 0.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func solid_material() -> StandardMaterial3D:
	if _solid_material == null:
		_solid_material = StandardMaterial3D.new()
		_solid_material.vertex_color_use_as_albedo = true
		# The colours in the scripts are the colours on screen (sRGB), not
		# linear light: without this every solid comes out pale.
		_solid_material.vertex_color_is_srgb = true
		_solid_material.roughness = 0.92
		_solid_material.metallic_specular = 0.15
		# Two-sided: a tent flap or a banner is one sheet, and no solid here
		# depends on which way its triangles were wound.
		_solid_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _solid_material


# An unlit material whose vertex colours are multiplied past white, so the
# world's glow picks them up: fire, the Wraith Gate's light, a lit window.
static func glow_material(energy: float) -> ShaderMaterial:
	var key := snappedf(energy, 0.1)
	if not _glow_materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = GLOW_SHADER
		m.set_shader_parameter("energy", key)
		_glow_materials[key] = m
	return _glow_materials[key]


func _shade(color: Color) -> Color:
	if jitter <= 0.0:
		return color
	var k := 1.0 + _rng.randf_range(-jitter, jitter)
	return Color(clampf(color.r * k, 0.0, 1.0), clampf(color.g * k, 0.0, 1.0), clampf(color.b * k, 0.0, 1.0), color.a)


# The solids recorded so far (see `_volumes`), in the builder's own space.
func volumes() -> Array:
	return _volumes


# The solids that stop the camera whatever their size (see `blocks_camera`).
func camera_volumes() -> Array:
	return _camera_volumes


# Every primitive's triangles, when `record_faces` is on (see `_faces`).
func faces() -> Array:
	return _faces


func _begin_volume() -> void:
	_capturing = true
	_capture = PackedVector3Array()


func _end_volume(sight_scale: float) -> void:
	if _capture.size() >= 3:
		if solid:
			_volumes.append([_capture, sight_scale, standable])
		if blocks_camera:
			_camera_volumes.append(_capture)
		if record_faces:
			_faces.append([_capture, true])
	_capturing = false


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	if _capturing:
		_capture.append(a)
		_capture.append(b)
		_capture.append(c)
	elif record_faces:
		_faces.append([PackedVector3Array([a, b, c]), false])
	_st.set_color(color)
	_st.add_vertex(a)
	_st.set_color(color)
	_st.add_vertex(b)
	_st.set_color(color)
	_st.add_vertex(c)
	_count += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	tri(a, c, d, color)


# A solid drawn face by face (`outward_tri`, `outward_quad`) between these two:
# every triangle between them is one solid, as a box's are.
func solid_begin() -> void:
	_begin_volume()


func solid_end(sight_scale: float = 1.0) -> void:
	_end_volume(sight_scale)


# A triangle facing away from `inside`, a point inside the solid, whichever
# order its corners come in. A front face here is one whose (b - a) x (c - a)
# points into the solid (as `box` draws them).
func outward_tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	if (b - a).cross(c - a).dot(inside - a) < 0.0:
		tri(a, c, b, color)
	else:
		tri(a, b, c, color)


func outward_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, color: Color) -> void:
	outward_tri(a, b, c, inside, color)
	outward_tri(a, c, d, inside, color)


# A box standing on its transform's origin: `size.x` by `size.z` on the
# ground, `size.y` tall. `top` colours its lid (a wall's walk, a table's top).
func box(xf: Transform3D, size: Vector3, color: Color, top: Variant = null) -> void:
	_begin_volume()
	var c := _shade(color)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var p: Array[Vector3] = []
	for y in [0.0, size.y]:
		for corner in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			p.append(xf * Vector3(corner.x, y, corner.y))
	for i in 4:
		var j := (i + 1) % 4
		# Each side a touch darker or lighter than its neighbour.
		quad(p[i], p[j], p[j + 4], p[i + 4], c.darkened(0.05 * (i % 2)))
	quad(p[4], p[5], p[6], p[7], _shade(top) if top != null else c.lightened(0.06))
	quad(p[3], p[2], p[1], p[0], c.darkened(0.2))
	_end_volume(1.0)


# A gabled roof on its transform's origin: `size.x` wide, `size.z` long, its
# ridge along z and `size.y` above the eaves.
func gable(xf: Transform3D, size: Vector3, color: Color, end_color: Variant = null) -> void:
	_begin_volume()
	var c := _shade(color)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var a := xf * Vector3(-hx, 0, -hz)
	var b := xf * Vector3(hx, 0, -hz)
	var cc := xf * Vector3(hx, 0, hz)
	var d := xf * Vector3(-hx, 0, hz)
	var r0 := xf * Vector3(0, size.y, -hz)
	var r1 := xf * Vector3(0, size.y, hz)
	quad(a, r0, r1, d, c)
	quad(b, cc, r1, r0, c.darkened(0.1))
	var ends: Color = _shade(end_color) if end_color != null else c.darkened(0.15)
	tri(a, b, r0, ends)
	tri(cc, d, r1, ends)
	_end_volume(1.0)


# A column of `sides` sides standing on its transform's origin, `bottom` wide
# at its foot and `top` wide at its head (radii; 0 at the head makes a cone).
func column(xf: Transform3D, bottom: float, top: float, height: float, sides: int, color: Color, cap: Variant = null) -> void:
	_begin_volume()
	var c := _shade(color)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := xf * Vector3(cos(a0) * bottom, 0, sin(a0) * bottom)
		var b1 := xf * Vector3(cos(a1) * bottom, 0, sin(a1) * bottom)
		var face := c.darkened(0.12 * absf(sin(a0 * 0.5 + 0.4)))
		if top <= 0.0:
			tri(b0, b1, xf * Vector3(0, height, 0), face)
		else:
			var t0 := xf * Vector3(cos(a0) * top, height, sin(a0) * top)
			var t1 := xf * Vector3(cos(a1) * top, height, sin(a1) * top)
			quad(b0, b1, t1, t0, face)
			tri(t0, t1, xf * Vector3(0, height, 0), _shade(cap) if cap != null else c.lightened(0.05))
	# A column that tapers is, on average, as wide as the mean of its two ends.
	var widest := maxf(bottom, top)
	_end_volume((bottom + maxf(top, 0.0)) / (2.0 * widest) if widest > 0.0 else 1.0)


func cone(xf: Transform3D, radius: float, height: float, sides: int, color: Color) -> void:
	column(xf, radius, 0.0, height, sides, color)


# A lumpy ball centred on its transform's origin: an icosahedron stretched to
# `radius` on each axis, every corner pushed in or out by up to `lump` of it.
# A boulder, a bush, a tree's crown.
func blob(xf: Transform3D, radius: Vector3, lump: float, color: Color, shade_by_height: float = 0.18) -> void:
	_begin_volume()
	var c := _shade(color)
	var t := (1.0 + sqrt(5.0)) * 0.5
	var raw: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var pts: Array[Vector3] = []
	for v in raw:
		var n := v.normalized() * (1.0 + _rng.randf_range(-lump, lump))
		pts.append(xf * Vector3(n.x * radius.x, n.y * radius.y, n.z * radius.z))
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var up := xf.basis.y.normalized()
	for f in faces:
		var a := pts[f[0]]
		var b := pts[f[1]]
		var cc := pts[f[2]]
		# Faces that look up are lighter, faces that look down darker.
		var facing := (b - a).cross(cc - a).normalized().dot(up)
		tri(a, b, cc, c.lightened(shade_by_height * absf(facing)) if facing < 0.0 else c.darkened(shade_by_height * facing))
	# A ball is widest at its middle; over its height it averages about this.
	_end_volume(0.8)


# A flat sheet between four corners (a banner, a tent flap, a web).
func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	quad(a, b, c, d, _shade(color))


# --- Transforms ----------------------------------------------------------

# A transform at `pos`, turned `yaw` radians about up.
static func at(pos: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


# A transform at `pos` whose up leans `tilt` radians towards the heading `yaw`.
static func leaning(pos: Vector3, yaw: float, tilt: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt), pos)
