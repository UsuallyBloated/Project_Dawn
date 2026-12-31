class_name SceneryModels
extends RefCounted

# The scenery models made in Blender (tools/blender/, exported by
# export_scenery.py): one mesh and one list of solids per variant of a kind,
# in assets/models/scenery/<model>/<model>_<n>.glb and .solids.json. ZoneFlora
# draws the meshes; the obstacle bake reads the solids. Each is loaded once and
# kept.
#
# Two makes of model. A painted one (Astra's, tools/install_scenery_models.py)
# holds a mesh per level of detail, named near, mid and far, and each surface
# is dressed here by its material's name: bark, leaves, far, rock or bones. One of the
# older make holds a single mesh and is drawn with LowPoly's shared material
# (set on the drawing node), its vertex colours being its colours.

const ROOT := "res://assets/models/scenery"

# How every painted model takes part in the light thrown back at the High graphics
# quality (scripts/zone/zone_light.gd): it is lit by it and throws none. Each level
# of detail is drawn over its own stretch of distance from the camera
# (scenery.gdshaderinc), and the pass that works out what throws light has its
# camera at the zone's middle, so only what stood near there was in it.
const LEFT_OUT := GeometryInstance3D.GI_MODE_DYNAMIC

const PICTURES := "res://assets/textures/scenery"
const FOLIAGE := preload("res://assets/materials/foliage.gdshader")
const BARK := preload("res://assets/materials/bark.gdshader")
const ROCK := preload("res://assets/materials/rock.gdshader")
const BONE := preload("res://assets/materials/bone.gdshader")

# The picture each part of a model wears, and foliage.gdshader's knobs for its
# leaves: how far they move in a gust (metres), how bright they are drawn.
const SHEETS := {
	"pine": {"bark": "pine_bark", "leaves": "pine_leaves", "far": "trees_far", "wind": {"lean": 0.16, "flutter": 0.035}},
	"broadleaf": {"bark": "broadleaf_bark", "leaves": "broadleaf_leaves", "far": "trees_far", "wind": {"lean": 0.22, "flutter": 0.06}},
	"dark_tree": {"bark": "dark_tree_bark", "leaves": "dark_tree_leaves", "far": "old_trees_far", "wind": {"lean": 0.14, "flutter": 0.04}},
	"dead_tree": {"bark": "dead_tree_bark", "leaves": "dark_tree_leaves", "far": "old_trees_far", "wind": {"lean": 0.1, "flutter": 0.02}},
	"boulder": {"rock": "rock_color"},
	"crag": {"rock": "rock_color"},
	"bones": {"bones": "bones"},
	"skeleton": {"bones": "bones"},
	"bush": {"leaves": "undergrowth", "wind": {"lean": 0.08, "flutter": 0.03}},
	"scrub": {"leaves": "undergrowth", "wind": {"lean": 0.04, "flutter": 0.015}},
	"fern": {"leaves": "undergrowth", "wind": {"lean": 0.08, "flutter": 0.03}},
	"mushrooms": {"leaves": "undergrowth", "wind": {"lean": 0.0, "flutter": 0.0}},
	"grass": {"leaves": "undergrowth", "wind": {"lean": 0.14, "flutter": 0.03, "brightness": 1.2, "foot": 0.22}},
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}
static var _volumes: Dictionary = {}
static var _bounds: Dictionary = {}


static func path(model: String, variant: int, extension: String) -> String:
	return "%s/%s/%s_%d%s" % [ROOT, model, model, variant, extension]


# The variant's mesh at a level of detail, or null when its .glb is missing
# (with an error) or has no such level. A model of the older make answers with
# its one mesh whatever the level asked for, and `painted` says which it is.
static func mesh(model: String, variant: int, level := "near") -> Mesh:
	return _levels(model, variant).get(level if painted(model, variant) else "", null)


# Whether a variant is of the painted make: its surfaces carry their own
# materials and its vertex colours are not its colours.
static func painted(model: String, variant: int) -> bool:
	return _levels(model, variant).has("near")


static func has_level(model: String, variant: int, level: String) -> bool:
	return _levels(model, variant).has(level)


# The variant's meshes by level ("" for the one mesh of an older model).
static func _levels(model: String, variant: int) -> Dictionary:
	var key := "%s_%d" % [model, variant]
	if not _meshes.has(key):
		_meshes[key] = _load_levels(path(model, variant, ".glb"))
	return _meshes[key]


static func _load_levels(glb: String) -> Dictionary:
	var packed := load(glb) as PackedScene
	if packed == null:
		push_error("SceneryModels: cannot load %s" % glb)
		return {}
	var root := packed.instantiate()
	var found := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var level := String(n.name)
			if level in ["near", "mid", "far"]:
				found[level] = (n as MeshInstance3D).mesh
			elif not found.has(""):
				found[""] = (n as MeshInstance3D).mesh
		stack.append_array(n.get_children())
	root.free()
	if found.is_empty():
		push_error("SceneryModels: %s holds no mesh" % glb)
	return found


# A painted variant's level ready to draw over a stretch of distance (metres
# from the camera): its mesh with every surface dressed. Kept, so every square
# of the zone shares it. `shadow` is the stretch over which it throws one.
static func dressed(model: String, variant: int, level: String, from: float, to: float, shadow: Vector2) -> Mesh:
	var key := "%s_%d:%s:%d:%d" % [model, variant, level, int(from), int(to)]
	if not _meshes.has(key):
		var bare := mesh(model, variant, level)
		var out := bare.duplicate() as ArrayMesh
		for s in out.get_surface_count():
			var bare_material := bare.surface_get_material(s)
			var part := bare_material.resource_name if bare_material != null else ""
			out.surface_set_material(s, _material(model, part, from, to, shadow))
		_meshes[key] = out
	return _meshes[key]


# The material a model's part wears. Which sheet a model's leaves are on, and
# how it moves in the wind, are SHEETS'.
static func _material(model: String, part: String, from: float, to: float, shadow: Vector2) -> ShaderMaterial:
	var sheet: Dictionary = SHEETS.get(model, {})
	var picture: String = sheet.get(part, "")
	var key := "%s:%s:%d:%d" % [picture, part, int(from), int(to)]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	match part:
		"bark":
			m.shader = BARK
		"rock":
			m.shader = ROCK
		"bones":
			m.shader = BONE
		_:
			m.shader = FOLIAGE
	if picture == "":
		push_error("SceneryModels: %s has a part called '%s' with no picture" % [model, part])
	else:
		m.set_shader_parameter("picture", load("%s/%s.png" % [PICTURES, picture]))
		var bumps := "%s/%s_normal.png" % [PICTURES, picture.trim_suffix("_color")]
		if part in ["bark", "rock"] and ResourceLoader.exists(bumps):
			m.set_shader_parameter("bumps", load(bumps))
	for knob in sheet.get("wind", {}):
		if part in ["leaves", "far"]:
			m.set_shader_parameter(knob, sheet["wind"][knob])
	m.set_shader_parameter("lod_from", from)
	m.set_shader_parameter("lod_to", to)
	m.set_shader_parameter("shadow_from", shadow.x)
	m.set_shader_parameter("shadow_to", shadow.y)
	_materials[key] = m
	return m


# The variant's solids as LowPoly.volumes() gives them: one entry per piece,
# [its corners (PackedVector3Array, in the model's own space), its sight scale].
static func volumes(model: String, variant: int) -> Array:
	var key := "%s_%d" % [model, variant]
	if not _volumes.has(key):
		_volumes[key] = _load_volumes(path(model, variant, ".solids.json"))
	return _volumes[key]


static func _load_volumes(file: String) -> Array:
	var text := FileAccess.get_file_as_string(file)
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary) or not (data as Dictionary).has("solids"):
		push_error("SceneryModels: cannot read %s" % file)
		return []
	var out: Array = []
	for solid in data["solids"]:
		var corners := PackedVector3Array()
		for c in solid["corners"]:
			corners.append(Vector3(c[0], c[1], c[2]))
		out.append([corners, float(solid["sight_scale"])])
	return out


# How far the variant's solids reach from its own middle along the ground, in
# metres at scale 1 (the larger of its two half widths): the circle nothing
# else is planted in, and that the terrain author keeps off roads and camps.
static func footprint_radius(model: String, variant: int) -> float:
	var reach := 0.0
	for volume in volumes(model, variant):
		for c in volume[0]:
			reach = maxf(reach, maxf(absf(c.x), absf(c.z)))
	return reach


# The box round the variant's mesh at and above `from_height` (metres, in the
# model's own space): a tree's crown, for the far stand-in drawn in its place.
# The whole mesh when nothing reaches that high.
static func bounds_above(model: String, variant: int, from_height: float) -> AABB:
	var key := "%s_%d_%s" % [model, variant, from_height]
	if not _bounds.has(key):
		var m := mesh(model, variant)
		var box := AABB()
		var started := false
		if m != null:
			for s in m.get_surface_count():
				for v in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if v.y < from_height:
						continue
					if started:
						box = box.expand(v)
					else:
						box = AABB(v, Vector3.ZERO)
						started = true
		_bounds[key] = box if started else (m.get_aabb() if m != null else AABB())
	return _bounds[key]
