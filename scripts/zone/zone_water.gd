class_name ZoneWater
extends Node3D

# The zone's water: one surface per entry of ZoneLayout.WATERS (a lake the
# terrain author dug, data/terrain_features.toml [[lake]]), one per entry of
# ZoneLayout.RIVERS (a river, [[river]]) and, for each of ZoneLayout.SEAS, one
# over the bay and a plain flat horizon from the plate's edge out past the
# camera's far plane (docs/design/coast_and_ocean.md; its look is a later
# pass). A surface is laid over every grid
# cell near the water that has a corner below its level, so it follows the
# shore the ground makes (cliffs, the outline's lobes, a river's banks) with no
# outline of its own to keep in step; where a cell is only partly under, the
# rest of its square lies hidden under the ground. A lake is level. A river's
# surface slopes with it (each corner at the level of the line beside it) and
# carries the current at each corner, which the shader moves the ripples by;
# within a river's reach the river's surface is the only one (the lake's
# leaves those cells to it, as ZoneLayout.water_level_over does).
#
# Drawn only, and never a physics body (invariant L2). What the water does to
# a body is the server's (world/water.rs) and the player's own prediction of
# it (scripts/player.gd); this node also washes the screen when the camera is
# under a surface, hands the shader the sky it mirrors, and tells it how bright
# that is, for the surface seen from below (its underside is lit by nothing in
# the scene).

const SHADER := preload("res://assets/materials/water.gdshader")
# The game's clock (autoloads/time_of_day.gd), found by path so a tool that
# loads this script without the autoloads still compiles.
const CLOCK_PATH := ^"/root/TimeOfDay"

@export var terrain_path := NodePath("../TerrainMesh")
@export var environment_path := NodePath("../WorldEnvironment")

# What the water mirrors of the sky, by the sky shader's names for it
# (assets/materials/sky_gradient.gdshaderinc), and how often it is looked at again.
const SKY_PARTS: Array[StringName] = [&"zenith_color", &"mid_color", &"horizon_color", &"horizon_sunward_color",
	&"fog_color", &"glow_color", &"glow_strength", &"sun_dir"]
const SKY_SECS := 0.1

# The visual layer of every surface, its own: the shader works out for itself what
# falls on water from all round, so the even light that High lays on everything
# leaves this alone (zone_light.gd).
const LAYER := 1 << 12

# What the screen is washed with when the camera is under a surface, and how
# much: a little just under, more with depth.
const UNDER_COLOR := Color(0.06, 0.24, 0.28)
const UNDER_ALPHA := Vector2(0.38, 0.72)
const UNDER_FULL_AT := 6.0
# How bright the surface is from below in the dark of night, against 1 by day.
const UNDER_NIGHT_LIGHT := 0.12
# How far from the plate's middle a sea's horizon runs, metres: past the
# camera's far plane (7000 m, scenes/player.tscn) from anywhere on the plate.
const HORIZON_REACH := 10000.0
# What a sea's horizon adds to its name among the surfaces.
const HORIZON := " horizon"

# Foam where a river's water is broken: at the foot of a steep reach (a chute
# into a pool) and at the mouth where it runs into still water. Derived from
# ZoneLayout.RIVERS alone (no data of its own), as a few spots handed to the
# shader, which draws the falloff per pixel: the grid's 10 m cells are too
# coarse to carry a fade of 15 to 20 m on their corners without the cells'
# triangles showing. Every surface gets the same spots, so foam runs across
# the seam where a river's surface meets a lake's.
#
# A reach whose level falls faster than this is steep (a chute); the terrain
# author's RIVER_STEEP_GRADE (tools/author_terrain.gd), which digs its pool.
const FOAM_STEEP_GRADE := 0.1
# How far foam reaches from the foot of a chute, metres: down into the pool,
# and back up over the lip of the drop.
const FOAM_FOOT_DOWN := 28.0
const FOAM_FOOT_UP := 6.0
# How far it reaches from a river's mouth: out into the still water, and back
# up the river.
const FOAM_MOUTH_DOWN := 18.0
const FOAM_MOUTH_UP := 5.0
# The current at which foam is at its strongest; slower water foams less.
const FOAM_FULL_SPEED := 1.2
# The most spots the shader takes (water.gdshader's FOAM_SPOTS).
const FOAM_SPOTS := 16

# The surface of each water, by name, for the tools.
var surfaces: Dictionary = {}
var _terrain: TerrainMesh
var _wash: ColorRect
# What every surface is drawn in.
var _material: ShaderMaterial
var _sky_wait := 0.0


func _ready() -> void:
	build()
	# The wash is drawn under every other canvas layer (the HUD stays clear)
	# and over the world.
	var layer := CanvasLayer.new()
	layer.name = "UnderwaterWash"
	layer.layer = -1
	_wash = ColorRect.new()
	_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash.visible = false
	layer.add_child(_wash)
	add_child(layer)


# How far the camera is under a water's surface, in metres; 0 above it or
# away from any water.
func camera_depth(at: Vector3) -> float:
	if _terrain == null:
		return 0.0
	var ground := _terrain.height_at(at.x - _terrain.global_position.x, at.z - _terrain.global_position.z) \
			+ _terrain.global_position.y
	var level := ZoneLayout.water_level_over(ZoneLayout.to_map_xz(Vector2(at.x, at.z)), ground)
	return maxf(level - at.y, 0.0) if level > -INF else 0.0


func _process(delta: float) -> void:
	_sky_wait -= delta
	if _sky_wait <= 0.0:
		_sky_wait = SKY_SECS
		mirror_sky()
	var camera := get_viewport().get_camera_3d()
	var depth := camera_depth(camera.global_position) if camera != null else 0.0
	_wash.visible = depth > 0.0
	if _wash.visible:
		var t := clampf(depth / UNDER_FULL_AT, 0.0, 1.0)
		_wash.color = Color(UNDER_COLOR, lerpf(UNDER_ALPHA.x, UNDER_ALPHA.y, t))
		# Only a camera under a surface sees its underside, so the sky's
		# brightness is read only then.
		_material.set_shader_parameter(&"under_light", under_light_now())


# Hands the water the sky as it is painted now, and the light in the shade.
func mirror_sky() -> void:
	var holder := get_node_or_null(environment_path) as WorldEnvironment
	if holder == null or holder.environment.sky == null:
		return
	var painted := holder.environment.sky.sky_material as ShaderMaterial
	for part in SKY_PARTS:
		var now: Variant = painted.get_shader_parameter(part)
		if now != null:
			_material.set_shader_parameter(part, now)
	# (All of it: at High the scene's own is turned down, and by how much the
	# background's energy says, TimeOfDay.asked_share.)
	var shade := holder.environment.ambient_light_color.srgb_to_linear() * holder.environment.ambient_light_energy / holder.environment.background_energy_multiplier
	_material.set_shader_parameter(&"shade_light", Vector3(shade.r, shade.g, shade.b))


# How bright the sky over the water is for the surface seen from below: 1 by
# day, UNDER_NIGHT_LIGHT in the dark, between through dusk and dawn. 1 where no
# clock runs (a tool).
func under_light_now() -> float:
	var clock := get_node_or_null(CLOCK_PATH)
	if clock == null or not clock.has_method("night_factor"):
		return 1.0
	return lerpf(1.0, UNDER_NIGHT_LIGHT, clampf(clock.night_factor(), 0.0, 1.0))


func build() -> void:
	for child in surfaces.values():
		remove_child(child)
		child.free()
	surfaces.clear()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_set_foam(_material)
	mirror_sky()
	var terrain := get_node_or_null(terrain_path) as TerrainMesh
	_terrain = terrain
	if terrain == null:
		push_warning("ZoneWater: no TerrainMesh at %s; no water drawn." % terrain_path)
		return
	for water in ZoneLayout.WATERS:
		_add_surface(water["name"], _surface(terrain, water))
	for river in ZoneLayout.RIVERS:
		_add_surface(river["name"], _river_surface(terrain, river))
	for sea in ZoneLayout.SEAS:
		_add_surface(sea["name"], _sea_surface(terrain, sea))
		_add_surface(sea["name"] + HORIZON, _horizon_surface(terrain, sea))


# Every corner of every water's surface on the plate, in world metres: where the
# water is and how high it stands, for the mist that lies on it (zone_mist.gd).
func corners() -> PackedVector3Array:
	var out := PackedVector3Array()
	for water_name: String in surfaces:
		if water_name.ends_with(HORIZON):
			continue
		var mesh := (surfaces[water_name] as MeshInstance3D).mesh
		out.append_array(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	return out


func _add_surface(water_name: String, mesh: ArrayMesh) -> void:
	if mesh == null:
		push_warning("ZoneWater: %s has no ground below its level; nothing drawn." % water_name)
		return
	var instance := MeshInstance3D.new()
	instance.name = water_name.replace(" ", "")
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# No light is thrown back by it, at the graphics quality where any is
	# (zone_light.gd): it does its own mirroring.
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	instance.layers = LAYER
	instance.material_override = _material
	add_child(instance)
	surfaces[water_name] = instance


# Every spot of foam in the zone, from ZoneLayout.RIVERS: one at the foot of
# each run of steep reaches (rapids foam where they land, not all the way down)
# and one at each river's mouth. Each is a dictionary: `at`
# (world x/z), `dir` (the way the water runs there, a world x/z unit vector),
# `down` and `up` (how far it reaches downstream and upstream, metres) and
# `strength` (0 to 1, by the current there).
static func foam_spots() -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for river in ZoneLayout.RIVERS:
		var points: Array = river["points"]
		for i in range(points.size() - 1):
			if not _steep(points, i) or (i + 1 < points.size() - 1 and _steep(points, i + 1)):
				continue
			spots.append(_foam_spot(points[i], points[i + 1], FOAM_FOOT_DOWN, FOAM_FOOT_UP))
		if points.size() >= 2:
			spots.append(_foam_spot(points[points.size() - 2], points[points.size() - 1],
				FOAM_MOUTH_DOWN, FOAM_MOUTH_UP))
	return spots


# Whether the reach from a river's point i to the next falls more steeply than
# FOAM_STEEP_GRADE.
static func _steep(points: Array, i: int) -> bool:
	var a: Dictionary = points[i]
	var b: Dictionary = points[i + 1]
	var run := (b["at"] as Vector2).distance_to(a["at"])
	return run > 0.0 and (float(a["level"]) - float(b["level"])) / run > FOAM_STEEP_GRADE


# A spot at the lower point `b` of the reach from `a`, facing down it.
static func _foam_spot(a: Dictionary, b: Dictionary, down: float, up: float) -> Dictionary:
	var at := ZoneLayout.to_world_xz(b["at"])
	return {
		"at": at,
		"dir": (at - ZoneLayout.to_world_xz(a["at"])).normalized(),
		"down": down,
		"up": up,
		"strength": clampf(float(b["speed"]) / FOAM_FULL_SPEED, 0.0, 1.0),
	}


# How much foam the shader draws at a world x/z point, 0 to 1, before its
# pattern breaks it up: the strongest spot's, each fading smoothly from its
# centre to its reach (`down` on its downstream side, `up` behind it). The
# shader's foam_weight(), written out again for the tools.
static func foam_weight(p: Vector2) -> float:
	var best := 0.0
	for spot in foam_spots():
		var d: Vector2 = p - (spot["at"] as Vector2)
		var reach: float = spot["down"] if d.dot(spot["dir"]) >= 0.0 else spot["up"]
		var t := clampf(d.length() / reach, 0.0, 1.0)
		best = maxf(best, float(spot["strength"]) * (1.0 - t * t * (3.0 - 2.0 * t)))
	return best


# Hands the foam spots to a surface's material (water.gdshader's foam_spot and
# foam_shape, and their count).
static func _set_foam(material: ShaderMaterial) -> void:
	var spots := foam_spots()
	if spots.size() > FOAM_SPOTS:
		push_warning("ZoneWater: %d foam spots, the shader takes %d." % [spots.size(), FOAM_SPOTS])
		spots.resize(FOAM_SPOTS)
	var where := PackedVector4Array()
	var shape := PackedVector4Array()
	where.resize(FOAM_SPOTS)
	shape.resize(FOAM_SPOTS)
	for k in spots.size():
		var spot: Dictionary = spots[k]
		var at: Vector2 = spot["at"]
		var dir: Vector2 = spot["dir"]
		where[k] = Vector4(at.x, at.y, dir.x, dir.y)
		shape[k] = Vector4(spot["down"], spot["up"], spot["strength"], 0.0)
	material.set_shader_parameter(&"foam_spot", where)
	material.set_shader_parameter(&"foam_shape", shape)
	material.set_shader_parameter(&"foam_count", spots.size())


# One flat mesh at the water's level: the square of every terrain cell within
# reach of the water's centre that has a corner under the level. World space
# (this node sits at the origin, as the terrain does).
func _surface(terrain: TerrainMesh, water: Dictionary) -> ArrayMesh:
	var level: float = water["level"]
	var centre := ZoneLayout.to_world_xz(water["center"])
	var reach: float = float(water["radius"]) * ZoneLayout.WATER_REACH
	var cell := terrain.cell_size
	var gs := terrain.grid_size
	var half := gs * cell * 0.5
	var origin := terrain.global_position
	var row := gs + 1
	var x0 := clampi(int(floor((centre.x - reach - origin.x + half) / cell)), 0, gs - 1)
	var x1 := clampi(int(floor((centre.x + reach - origin.x + half) / cell)), 0, gs - 1)
	var z0 := clampi(int(floor((centre.y - reach - origin.z + half) / cell)), 0, gs - 1)
	var z1 := clampi(int(floor((centre.y + reach - origin.z + half) / cell)), 0, gs - 1)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := origin.x - half + cx * cell
			var wz := origin.z - half + cz * cell
			if Vector2(wx + cell * 0.5, wz + cell * 0.5).distance_to(centre) > reach:
				continue
			# A river's channel is the river's to draw.
			if ZoneLayout.in_river_reach(ZoneLayout.to_map_xz(Vector2(wx + cell * 0.5, wz + cell * 0.5))):
				continue
			var i := cz * row + cx
			var lowest := minf(minf(terrain.heights[i], terrain.heights[i + 1]),
				minf(terrain.heights[i + row], terrain.heights[i + row + 1]))
			if lowest >= level:
				continue
			var a := Vector3(wx, level, wz)
			var b := Vector3(wx + cell, level, wz)
			var c := Vector3(wx, level, wz + cell)
			var d := Vector3(wx + cell, level, wz + cell)
			# Front faces up (clockwise seen from above, Godot's front).
			for v in [a, b, c, b, d, c]:
				verts.append(v)
				uvs.append(Vector2(v.x, v.z))
	if verts.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# A sea's surface over the plate: the square of every terrain cell whose centre
# is inside the sea's outline and that has a corner below its level, as a
# lake's (_surface), but for the outline in place of a circle. World space.
func _sea_surface(terrain: TerrainMesh, sea: Dictionary) -> ArrayMesh:
	var level: float = sea["level"]
	var cell := terrain.cell_size
	var gs := terrain.grid_size
	var half := gs * cell * 0.5
	var origin := terrain.global_position
	var row := gs + 1
	# The outline's box in world x/z, clipped to the plate.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p: Vector2 in sea["outline"]:
		var w := ZoneLayout.to_world_xz(p)
		lo = lo.min(w)
		hi = hi.max(w)
	var x0 := clampi(int(floor((lo.x - origin.x + half) / cell)), 0, gs - 1)
	var x1 := clampi(int(floor((hi.x - origin.x + half) / cell)), 0, gs - 1)
	var z0 := clampi(int(floor((lo.y - origin.z + half) / cell)), 0, gs - 1)
	var z1 := clampi(int(floor((hi.y - origin.z + half) / cell)), 0, gs - 1)
	var verts := PackedVector3Array()
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := origin.x - half + cx * cell
			var wz := origin.z - half + cz * cell
			var centre := ZoneLayout.to_map_xz(Vector2(wx + cell * 0.5, wz + cell * 0.5))
			if not ZoneLayout.in_polygon(sea["outline"], centre) or ZoneLayout.in_river_reach(centre):
				continue
			var i := cz * row + cx
			var lowest := minf(minf(terrain.heights[i], terrain.heights[i + 1]),
				minf(terrain.heights[i + row], terrain.heights[i + row + 1]))
			if lowest >= level:
				continue
			_quad(verts, Vector3(wx, level, wz), Vector3(wx + cell, level, wz + cell))
	return _flat_mesh(verts)


# A sea's horizon: flat at its level from the plate's edge out to HORIZON_REACH,
# beside every stretch of the edge the sea reaches (found by walking each edge
# a cell inside it), and across a corner a north or south stretch reaches.
# Plain: the deep colour of the water shader, nothing under it.
func _horizon_surface(terrain: TerrainMesh, sea: Dictionary) -> ArrayMesh:
	var level: float = sea["level"]
	var cell := terrain.cell_size
	var half := terrain.grid_size * cell * 0.5
	var o := Vector2(terrain.global_position.x, terrain.global_position.z)
	var far := HORIZON_REACH
	var verts := PackedVector3Array()
	# Each edge: its middle, the way along it and the way out (world x/z).
	for e in [[Vector2(0, half), Vector2(1, 0), Vector2(0, 1)], [Vector2(0, -half), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(half, 0), Vector2(0, 1), Vector2(1, 0)], [Vector2(-half, 0), Vector2(0, 1), Vector2(-1, 0)]]:
		var mid: Vector2 = o + e[0]
		var along: Vector2 = e[1]
		var out: Vector2 = e[2]
		var run_from := NAN
		var t := -half
		while t < half - 0.001:
			# The cell's middle along the edge, half a cell inside it.
			var probe := mid + along * (t + cell * 0.5) - out * cell * 0.5
			var wet := ZoneLayout.in_polygon(sea["outline"], ZoneLayout.to_map_xz(probe))
			if wet and is_nan(run_from):
				run_from = t
			var last := t + cell >= half - 0.001
			if not is_nan(run_from) and (not wet or last):
				var run_to := t + cell if wet else t
				# A run along a north or south edge that reaches a corner goes on
				# out to the horizon there, covering the corner's square; an east
				# or west edge's run stops at the corner, so the two never lie
				# over each other (no two faces in one plane: the z-fighting rule).
				var runs_past := along.x != 0.0
				var from_t := -far if runs_past and run_from <= -half + 0.001 else run_from
				var to_t := far if runs_past and run_to >= half - 0.001 else run_to
				var p0 := mid + along * from_t
				var p1 := mid + along * to_t
				_quad_any(verts, p0, p1, p1 + out * (far - half), p0 + out * (far - half), level)
				run_from = NAN
			t += cell
	return _flat_mesh(verts)


# Two triangles over the axis-aligned square from `a` to `b` (world, a lower
# in x and z), front faces up.
static func _quad(verts: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var p00 := Vector3(a.x, a.y, a.z)
	var p10 := Vector3(b.x, a.y, a.z)
	var p01 := Vector3(a.x, a.y, b.z)
	var p11 := Vector3(b.x, a.y, b.z)
	for v in [p00, p10, p01, p10, p11, p01]:
		verts.append(v)


# Two triangles over the quad p0 p1 p2 p3 (world x/z, in order round it) at
# height y, wound so the front faces up whichever way round they come.
static func _quad_any(verts: PackedVector3Array, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, y: float) -> void:
	var corners := [p0, p1, p2, p3]
	var area := 0.0
	for i in 4:
		var u: Vector2 = corners[i]
		var w: Vector2 = corners[(i + 1) % 4]
		area += u.x * w.y - w.x * u.y
	if area < 0.0:
		corners.reverse()
	# Godot's front is clockwise seen from above (from +y looking down, x right
	# and z down the screen, a positive x/z area is clockwise).
	for i in [0, 1, 2, 0, 2, 3]:
		var c: Vector2 = corners[i]
		verts.append(Vector3(c.x, y, c.y))


# A flat mesh (normals up, UVs the world x/z) from triangles, or null for none.
static func _flat_mesh(verts: PackedVector3Array) -> ArrayMesh:
	if verts.is_empty():
		return null
	var uvs := PackedVector2Array()
	for v in verts:
		uvs.append(Vector2(v.x, v.z))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# A river's surface: the square of every terrain cell whose centre is within the
# river's reach and that has a corner under the river's level there. Each
# corner stands at the level of the line beside it (so the surface slopes down
# the river) and carries, in UV2, the current there as a world x/z vector in
# metres a second (the shader moves the ripples by it). World space.
func _river_surface(terrain: TerrainMesh, river: Dictionary) -> ArrayMesh:
	var cell := terrain.cell_size
	var gs := terrain.grid_size
	var half := gs * cell * 0.5
	var origin := terrain.global_position
	var row := gs + 1
	# The cells round the line: its points' box, grown by the reach.
	var reach := float(river["width"]) * 0.5 * ZoneLayout.RIVER_REACH
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for point in river["points"]:
		var w := ZoneLayout.to_world_xz(point["at"])
		lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.y))
		hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.y))
	var x0 := clampi(int(floor((lo.x - reach - origin.x + half) / cell)), 0, gs - 1)
	var x1 := clampi(int(floor((hi.x + reach - origin.x + half) / cell)), 0, gs - 1)
	var z0 := clampi(int(floor((lo.y - reach - origin.z + half) / cell)), 0, gs - 1)
	var z1 := clampi(int(floor((hi.y + reach - origin.z + half) / cell)), 0, gs - 1)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var flows := PackedVector2Array()
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var wx := origin.x - half + cx * cell
			var wz := origin.z - half + cz * cell
			if ZoneLayout.river_at(river, ZoneLayout.to_map_xz(Vector2(wx + cell * 0.5, wz + cell * 0.5))).is_empty():
				continue
			var i := cz * row + cx
			var corners := [
				Vector3(wx, terrain.heights[i], wz),
				Vector3(wx + cell, terrain.heights[i + 1], wz),
				Vector3(wx, terrain.heights[i + row], wz + cell),
				Vector3(wx + cell, terrain.heights[i + row + 1], wz + cell),
			]
			var wet := false
			var at_corner: Array[Dictionary] = []
			for c: Vector3 in corners:
				var at := _river_at_any_distance(river, ZoneLayout.to_map_xz(Vector2(c.x, c.z)))
				at_corner.append(at)
				if c.y + origin.y < float(at["level"]):
					wet = true
			if not wet:
				continue
			var surface: Array[Vector3] = []
			var flow: Array[Vector2] = []
			for k in 4:
				var c: Vector3 = corners[k]
				var at: Dictionary = at_corner[k]
				surface.append(Vector3(c.x, float(at["level"]), c.z))
				var push := float(at["speed"]) * maxf(0.0, 1.0 - pow(float(at["off"]) / float(at["half"]), 2.0))
				var along_map: Vector2 = at["along"]
				flow.append(Vector2(along_map.x, -along_map.y) * push)
			# Front faces up (clockwise seen from above, Godot's front), as the
			# lake's: a, b, c then b, d, c.
			for k in [0, 1, 2, 1, 3, 2]:
				verts.append(surface[k])
				uvs.append(Vector2(surface[k].x, surface[k].z))
				flows.append(flow[k])
	if verts.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = flows
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ZoneLayout.river_at without the reach: a corner of a cell at the edge of the
# reach still needs the level and the current of the line beside it.
static func _river_at_any_distance(river: Dictionary, p: Vector2) -> Dictionary:
	var wide := river.duplicate()
	wide["width"] = 1.0e6
	var at := ZoneLayout.river_at(wide, p)
	at["half"] = float(river["width"]) * 0.5
	return at
