@tool
class_name ZoneDressing
extends Node3D

# The shared half of the zone's set pieces (zone_town.gd, zone_landmarks.gd):
# where the ground is, how a built LowPoly mesh becomes a node, and the three
# things that are not meshes: a fire's light, its flicker and a column of
# smoke. Everything a subclass builds stands on the TerrainMesh's ground and
# is drawn only: no node here is a physics body. What stops a player is the
# zone's obstacle data (zone_obstacles.gd), exported from the solids every
# piece added through `add_piece` recorded (`volumes()`); a glow (fire, magic
# light) is added through `add_glow` and stands in nobody's way.
#
# Night: a lamp or a window is added through `add_night_glow` and
# `add_night_light`, and follows the game's clock (TimeOfDay.night_factor, the
# server's hour): dark by day, lit from dusk to dawn.

const SMOKE_COLOR := Color(0.62, 0.60, 0.57, 0.30)
# Nothing lights a puff, so the dark has to be laid on it.
const SMOKE_NIGHT := Color(0.10, 0.11, 0.14, 0.8)
# Lights are dropped past this distance, fading over the stretch before it.
const LIGHT_FADE_BEGIN := 140.0
const LIGHT_FADE_LENGTH := 50.0
# The clock is read by path (see _ready's note on autoloads). How far the
# night must move before the lamps are touched again.
const CLOCK_PATH := "/root/TimeOfDay"
const NIGHT_STEP := 0.01
# In the editor, where no clock runs, the lamps are shown lit.
const EDITOR_NIGHT := 1.0

@export var terrain_path := NodePath("../TerrainMesh")

# Where the pieces' own map points lie on the map: the whole map, unless a
# ready-made asset is built about its own middle (zone_assets.gd), and the
# turn of that frame (radians, counterclockwise on the map).
var frame := Transform2D.IDENTITY
var frame_turn := 0.0

var _terrain: TerrainMesh
# [light, base energy, phase] for every flickering light.
var _flames: Array = []
var _smoke_mesh: QuadMesh
var _flame_material: ShaderMaterial = null
var _clock := 0.0
# The solids of every piece added so far (LowPoly.volumes), in this node's space.
var _volumes: Array = []
# The solids that stop the camera whatever their size (LowPoly.camera_volumes).
var _camera_volumes: Array = []
# Tools only (LowPoly.record_faces): [piece name, a primitive's triangles,
# whether they close a solid] for every primitive drawn.
var _faces: Array = []
# [piece, transform] for every model standing in for a built piece
# (LowPoly.stand_in), drawn together once everything is built.
var _models: Array = []
# [material, energy by day, energy by night] for every lamp and window mesh,
# and [light, energy by night] for every lamp's light.
var _night_glows: Array = []
var _night_lights: Array = []
var _night := -1.0


func _ready() -> void:
	# In the editor the pieces are built to be looked at, and hold still.
	if Engine.is_editor_hint():
		set_process(false)
	if _terrain == null:
		_terrain = get_node_or_null(terrain_path) as TerrainMesh
	if _terrain == null:
		push_warning("%s: no TerrainMesh at %s; nothing built." % [name, terrain_path])
		return
	var started := Time.get_ticks_msec()
	_build()
	PieceModels.draw(self, _models)
	_apply_night(EDITOR_NIGHT if Engine.is_editor_hint() else _night_now())
	# The log autoload is looked up, never named: this script is also compiled
	# by tools that run before the autoloads exist, and in the editor, where
	# they never do.
	var debug_log := get_node_or_null("/root/DebugLog")
	if debug_log != null:
		if not has_meta("quiet"):
			debug_log.info("%s: %d pieces, %d ms" % [name, get_child_count(), Time.get_ticks_msec() - started])


# Every node of a built zone that holds set pieces: the town, the landmarks and
# each ready-made asset (the "Assets" node's children, PlacedAsset).
static func all_in(world: Node) -> Array[ZoneDressing]:
	var found: Array[ZoneDressing] = []
	for named in ["Town", "Landmarks"]:
		var node := world.get_node_or_null(named) as ZoneDressing
		if node != null:
			found.append(node)
	var assets := world.get_node_or_null("Assets")
	if assets != null:
		for placed in assets.get_children():
			if placed is PlacedAsset and placed.built != null:
				found.append(placed.built)
	return found


# What the tools call this node (a ready-made asset by its own name).
func said_name() -> String:
	return String(name)


# The subclass builds its pieces here.
func _build() -> void:
	pass


# Every solid this node's pieces are made of, for tools/export_obstacles.gd.
func volumes() -> Array:
	return _volumes


# The solids the camera stops at whatever their size (zone_camera_blockers.gd).
func camera_volumes() -> Array:
	return _camera_volumes


# Every model standing in for a built piece: [piece, transform].
func models() -> Array:
	return _models


# Every primitive drawn, for tools/check_zone_zfight.gd (see `_faces`).
func faces() -> Array:
	return _faces


func _process(delta: float) -> void:
	var night := _night_now()
	if absf(night - _night) >= NIGHT_STEP:
		_apply_night(night)
	if _flames.is_empty():
		return
	_clock += delta
	for f in _flames:
		var light: OmniLight3D = f[0]
		var phase: float = f[2]
		light.light_energy = float(f[1]) * (0.82 + 0.18 * sin(_clock * 9.0 + phase) * sin(_clock * 5.3 + phase * 2.1))


# --- The ground ----------------------------------------------------------

# The subclasses place everything by map point and map facing
# (data/zone_layout.gd); these three are where a map point becomes a world one.

# The ground's height at a map point.
func ground(p: Vector2) -> float:
	var q := ZoneLayout.to_world_xz(frame * p)
	return _terrain.height_at(q.x, q.y)


# A map point standing on the ground, `lift` metres up (a world position).
func on_ground(p: Vector2, lift: float = 0.0) -> Vector3:
	return ZoneLayout.to_world(frame * p, ground(p) + lift)


# A transform on the ground at a map point, its front (-z) turned `yaw`
# radians on the map (see ZoneLayout.yaw_to_world).
func stand(p: Vector2, yaw: float = 0.0, lift: float = 0.0) -> Transform3D:
	return LowPoly.at(on_ground(p, lift), ZoneLayout.yaw_to_world(yaw) + frame_turn)


# The turn that lays a thing `radius` metres across along the ground at a map
# point. For what is drawn only: a solid stands upright on both sides.
func lie(p: Vector2, radius: float) -> Basis:
	var up := (on_ground(p + Vector2(radius, 0)) - on_ground(p - Vector2(radius, 0))).cross(
		on_ground(p + Vector2(0, radius)) - on_ground(p - Vector2(0, radius))).normalized()
	return Basis(Quaternion(Vector3.UP, up if up.y > 0.0 else -up))


# --- Nodes ---------------------------------------------------------------

# Adds a builder's mesh as a child, seen out to `range_end` metres (0: always).
func add_piece(b: LowPoly, piece_name: String, range_end: float = 0.0) -> MeshInstance3D:
	_volumes.append_array(b.volumes())
	_camera_volumes.append_array(b.camera_volumes())
	_models.append_array(b.models())
	# Nothing but models standing in: nothing of its own to draw.
	if b.is_empty():
		return null
	var mi := b.instance(piece_name, range_end)
	add_child(mi)
	_keep_faces(b, piece_name)
	return mi


# Adds a builder's mesh as a glowing child (fire, magic, a lit window).
func add_glow(b: LowPoly, piece_name: String, energy: float, range_end: float = 0.0) -> MeshInstance3D:
	if b.is_empty():
		return null
	var mi := b.instance(piece_name, range_end, energy)
	add_child(mi)
	_keep_faces(b, piece_name)
	return mi


func _keep_faces(b: LowPoly, piece_name: String) -> void:
	for f in b.faces():
		_faces.append([piece_name, f[0], f[1]])


# --- Night ---------------------------------------------------------------

# How far into the night the game's clock is: 0 by day, 1 in the dark, between
# through dusk and dawn. 0 where no clock runs (a tool).
func _night_now() -> float:
	var clock := get_node_or_null(CLOCK_PATH)
	if clock == null or not clock.has_method("night_factor"):
		return 0.0
	return clampf(clock.night_factor(), 0.0, 1.0)


func _apply_night(night: float) -> void:
	_night = night
	for g in _night_glows:
		(g[0] as ShaderMaterial).set_shader_parameter("energy", lerpf(g[1], g[2], night))
	for l in _night_lights:
		var light: OmniLight3D = l[0]
		light.visible = night > 0.02
		# A flickering lamp's base energy is what the flicker reads.
		l[2][1] = float(l[1]) * night
		light.light_energy = l[2][1]
	if _smoke_mesh != null:
		(_smoke_mesh.material as StandardMaterial3D).albedo_color = Color.WHITE.lerp(SMOKE_NIGHT, night)


# Adds a builder's mesh as a lamp or a window: it glows `night_energy` in the
# dark and `day_energy` by day (a little, so a window reads as dark glass and
# not as a hole), following the clock.
func add_night_glow(b: LowPoly, piece_name: String, day_energy: float, night_energy: float, range_end: float = 0.0) -> MeshInstance3D:
	if b.is_empty():
		return null
	var mi := b.instance(piece_name, range_end, night_energy)
	# Its own material: the shared glow materials are one per energy.
	var mat := ShaderMaterial.new()
	mat.shader = LowPoly.GLOW_SHADER
	mat.set_shader_parameter("energy", night_energy)
	mi.material_override = mat
	add_child(mi)
	_keep_faces(b, piece_name)
	_night_glows.append([mat, day_energy, night_energy])
	return mi


# A lamp's light: `add_light`, lit only at night.
func add_night_light(pos: Vector3, color: Color, energy: float, reach: float, flicker: bool = false) -> OmniLight3D:
	var light := add_light(pos, color, energy, reach, flicker)
	# The flicker's own entry (so the night can dim what it flickers round), or
	# a stand-in of the same shape for a steady lamp.
	var flame: Array = _flames[_flames.size() - 1] if flicker else [light, energy, 0.0]
	_night_lights.append([light, energy, flame])
	return light


# A light with no shadow, dropped at a distance; `flicker` makes it a fire's.
func add_light(pos: Vector3, color: Color, energy: float, reach: float, flicker: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	# A lamp in the street does not light the rooms behind the wall.
	light.light_cull_mask = 0xFFFFFFFF & ~ZoneInsides.LAYER
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH
	light.light_volumetric_fog_energy = ZoneMist.LAMP_SHARE
	light.add_to_group(ZoneMist.LAMPS)
	add_child(light)
	if flicker:
		_flames.append([light, energy, pos.x * 0.37 + pos.z * 0.11])
	return light


# Flames standing on a fire's logs, `height` metres tall, seen out to
# `range_end` (assets/materials/flame.gdshader).
func add_flame(pos: Vector3, height: float, range_end: float) -> void:
	if _flame_material == null:
		_flame_material = ShaderMaterial.new()
		_flame_material.shader = load("res://assets/materials/flame.gdshader")
	var mesh := QuadMesh.new()
	mesh.material = _flame_material
	mesh.size = Vector2(height * 0.95, height)
	mesh.center_offset = Vector3(0, height * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.name = "Flame"
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The card turns in the shader: its box has to hold every way it faces.
	mi.custom_aabb = AABB(Vector3(-height, 0, -height), Vector3(height * 2.0, height, height * 2.0))
	mi.visibility_range_end = range_end
	add_child(mi)


# A slow column of smoke rising from `pos`, its puffs `size` metres across.
func add_smoke(pos: Vector3, size: float = 1.6) -> void:
	if _smoke_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(1, 1, 1, 1)
		# A soft round puff: white in the middle, clear at the rim.
		var puff := Gradient.new()
		puff.set_color(0, Color(1, 1, 1, 1))
		puff.set_color(1, Color(1, 1, 1, 0))
		var puff_texture := GradientTexture2D.new()
		puff_texture.gradient = puff
		puff_texture.fill = GradientTexture2D.FILL_RADIAL
		puff_texture.fill_from = Vector2(0.5, 0.5)
		puff_texture.fill_to = Vector2(0.5, 0.0)
		puff_texture.width = 64
		puff_texture.height = 64
		mat.albedo_texture = puff_texture
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color(SMOKE_COLOR.r, SMOKE_COLOR.g, SMOKE_COLOR.b, 0.0))
	fade.add_point(0.15, SMOKE_COLOR)
	fade.set_color(fade.get_point_count() - 1, Color(SMOKE_COLOR.r, SMOKE_COLOR.g, SMOKE_COLOR.b, 0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var p := CPUParticles3D.new()
	p.position = pos
	p.mesh = _smoke_mesh
	p.amount = 12
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.direction = Vector3(0.25, 1.0, 0.1)
	p.spread = 7.0
	p.gravity = Vector3(0.12, 0.05, 0.0)
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.5
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.3
	p.scale_amount_curve = grow
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 900.0
	add_child(p)
