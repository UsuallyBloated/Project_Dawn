@tool
class_name PieceModels

# The art agent's small pieces (crates, barrels, lamps, boats, signs, bags), as
# the game draws them: assets/models/pieces/<name>.glb, put there by
# tools/install_pieces.py, each wearing one of the few pictures in
# assets/textures/pieces (its material's name says which). Glass is the town's
# own, one shared material, so every pane in the zone lights together at dusk.
#
# Drawn only. What stops a body where a piece stands is the plain solid its
# builder recorded there (LowPoly.stand_in, town_kit.py drawn_as).

const MODEL_DIR := "res://assets/models/pieces"
const PICTURE_DIR := "res://assets/textures/pieces"
const GLASS_DIR := "res://assets/textures/town"
const GLASS := "glass_emit"
# The stone the zone's boulders and crags are painted with.
const ROCK := "rock"
# A material so named wears its set's picture cut out by its alpha.
const WEB := "_web"
const ROCK_DIR := "res://assets/textures/scenery"
# Pictures whose models carry their own shade and moss in their vertex colours.
const SHADED := [ROCK, "dens", "mound", "copse", "copse_web"]
# Pieces close together are drawn in one go: one batch per model and square of
# this side (metres).
const BATCH := 60.0
# How far a piece is drawn (metres): by the start of its name, or RANGE.
const RANGE := 220.0
const RANGES := {
	"lamp_post": 420.0, "banner": 900.0, "wall_banner": 500.0, "rowboat": 600.0, "boat_upturned": 700.0,
	"notice_board": 400.0, "signpost": 400.0, "bone_": 700.0, "skull_beast": 300.0, "headstone": 500.0,
	"grave_earth": 300.0, "grave_wall": 700.0, "lych_gate": 900.0, "milestone": 500.0, "boat_ribs": 500.0,
	"tent_": 2600.0, "greth_tent": 2600.0, "totem_": 900.0, "stake_": 1600.0, "lookout": 2600.0, "war_banner": 2600.0,
	"fire_": 500.0,
	"watch_tower": 2600.0, "pale_": 1600.0, "lean_to_": 1600.0, "canvas_tent_": 1600.0, "black_flag": 2600.0, "scatter_": 90.0,
	"mound_heart": 2600.0, "swelling_": 900.0, "plague_": 900.0, "dead_tree_sick": 1600.0, "seep_": 260.0, "burrow": 1100.0,
	"web_": 500.0, "cocoon_": 600.0, "egg_sacs_": 400.0,
	"rat_warrens": 900.0, "wolf_rocks": 1600.0, "bat_cave": 2600.0, "sable_crag": 3200.0, "rotfang_": 2200.0,
	 "wagon_wreck": 700.0, "litter_": 90.0,
}
# A piece with a plain "far" mesh beside its "near" one changes to it here.
const FAR_FROM := 110.0
const FAR_FADE := 10.0

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


# A piece's mesh with its materials on it, or null (said once, in the log).
static func mesh(piece: String) -> Mesh:
	return _levels(piece).get("near", null)


# The plain mesh a piece is drawn as from FAR_FROM on, or null: it has none.
static func far_mesh(piece: String) -> Mesh:
	return _levels(piece).get("far", null)


static func _levels(piece: String) -> Dictionary:
	if _meshes.has(piece):
		return _meshes[piece]
	var found := {}
	var packed := load("%s/%s.glb" % [MODEL_DIR, piece]) as PackedScene
	if packed != null:
		var root := packed.instantiate()
		for n in root.find_children("*", "MeshInstance3D", true, false):
			found["far" if n.name == "far" else "near"] = (n as MeshInstance3D).mesh
		root.free()
	if not found.has("near"):
		push_error("PieceModels: no piece called %s" % piece)
	for m: Mesh in found.values():
		for s in m.get_surface_count():
			var worn := m.surface_get_material(s)
			m.surface_set_material(s, material(worn.resource_name if worn != null else ""))
	_meshes[piece] = found
	return found


# One piece on its own (a bag on the ground), or null.
static func instance(piece: String) -> MeshInstance3D:
	var m := mesh(piece)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi


static func material(picture: String) -> StandardMaterial3D:
	if picture == GLASS:
		return glass()
	if not _materials.has(picture):
		var m := StandardMaterial3D.new()
		if picture == ROCK:
			m.albedo_texture = load("%s/rock_color.png" % ROCK_DIR)
			# The models' shade is laid over it, so it starts a little lighter.
			m.albedo_color = Color(1.25, 1.25, 1.25)
			m.normal_enabled = true
			m.normal_texture = load("%s/rock_normal.png" % ROCK_DIR)
		else:
			m.albedo_texture = load("%s/%s.png" % [PICTURE_DIR, picture.trim_suffix(WEB)])
		if picture.ends_with(WEB):
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
		m.vertex_color_use_as_albedo = picture in SHADED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.91
		m.metallic_specular = 0.25
		_materials[picture] = m
	return _materials[picture]


# Leaded glass, dark by day. Whoever keeps the clock sets its emission
# (ZoneTown._apply_night).
static func glass() -> StandardMaterial3D:
	if not _materials.has(GLASS):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("%s/glass.png" % GLASS_DIR)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.25
		m.metallic_specular = 0.6
		m.emission_enabled = true
		m.emission = Color(1.0, 0.62, 0.28)
		m.emission_texture = load("%s/glass_emit.png" % GLASS_DIR)
		# The picture says which panes are lit: the colour is laid through it, not
		# added to it, or the leads glow too and the window burns plain white.
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = 0.0
		_materials[GLASS] = m
	return _materials[GLASS]


static func range_of(piece: String) -> float:
	for start: String in RANGES:
		if piece.begins_with(start):
			return RANGES[start]
	return RANGE


# Draws every [piece, transform] of `placed` under `parent`.
static func draw(parent: Node3D, placed: Array) -> void:
	var batches := {}
	for p in placed:
		var at: Vector3 = (p[1] as Transform3D).origin
		var key := [p[0], floori(at.x / BATCH), floori(at.z / BATCH)]
		if not batches.has(key):
			batches[key] = []
		batches[key].append(p[1])
	for key: Array in batches:
		var m := mesh(key[0])
		if m == null:
			continue
		# Round their middle, which is where the drawing distance is taken from.
		var all: Array = batches[key]
		var middle := Vector3.ZERO
		for xf: Transform3D in all:
			middle += xf.origin / all.size()
		var far := far_mesh(key[0])
		var node := _batch(m, all, middle)
		node.name = "Pieces_%s_%d_%d" % key
		node.visibility_range_end = range_of(key[0]) if far == null else FAR_FROM
		parent.add_child(node)
		if far != null:
			node.visibility_range_end_margin = FAR_FADE
			var beyond := _batch(far, all, middle)
			beyond.name = "Far_%s_%d_%d" % key
			beyond.visibility_range_begin = FAR_FROM
			beyond.visibility_range_begin_margin = FAR_FADE
			beyond.visibility_range_end = range_of(key[0])
			parent.add_child(beyond)


static func _batch(m: Mesh, all: Array, middle: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, (all[i] as Transform3D).translated(-middle))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = middle
	return node
