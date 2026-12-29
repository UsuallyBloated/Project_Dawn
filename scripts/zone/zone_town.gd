@tool
class_name ZoneTown
extends ZoneDressing

# Coldrun, the harbour town under the Anvil on the Sundered Bay
# (docs/design/harbour_town_plan.md), is built in Blender by
# tools/blender/build_coldrun.py: textured models, one .glb per part of the
# town (its walls, its waterfront, its market...), each with the solids it is
# made of, and a manifest of its lamps, fires, smoke and the places its people
# stand. This script draws the models with the painted town textures
# (assets/textures/town), hands their solids to the zone's obstacle data
# (volumes(), as every piece of the zone's scenery does: the server stops a
# body at them), and lights the windows and lamps at night.
#
# The NPCs are nodes in world.tscn at the server's positions (npcs.toml), where
# the manifest's "service" says they stand (tools/check_town_lockstep.gd).
# The notice board and the signposts are drawn here and made readable by
# zone_readables.gd, both from ZoneLayout.READABLES.

const MANIFEST_PATH := "res://assets/models/town/coldrun.json"
# The Abstention, the merchant ship moored at the middle pier: one more part and
# its stern lanterns, written by tools/blender/place_abstention.py from the art
# agent's model.
const SHIP_PATH := "res://assets/models/town/ship.json"
const MODEL_DIR := "res://assets/models/town"
const TEXTURE_DIR := "res://assets/textures/town"
# The streets: stones laid in world space so the pattern never repeats (the
# painted cobble texture stays on the edges of a paved slab).
const COBBLE_SHADER := "res://assets/materials/town_cobble.gdshader"
# The glass of a window with a room behind it (the plain "glass" is on windows
# with nothing behind them, and on lamps).
const PANE := "pane"
const PANE_SHADER := "res://assets/materials/town_pane.gdshader"
# What the street shader lays: the streets' cobbles, and the quay's broad
# flagstones (each the size of a stone in metres, how far its corners wander,
# how high it stands, the picture on a slab's edges).
const PAVING := {
	"cobble": {"stone_size": 0.21, "jitter": 0.66, "dome_height": 0.018, "joint_width": 0.022, "picture": "cobble"},
	"flags": {"stone_size": 0.85, "jitter": 0.42, "dome_height": 0.012, "joint_width": 0.03, "picture": "dressed"},
}
# How brightly the windows glow (the glass's emission) by day and by night.
const GLASS_DAY := 0.0
const GLASS_NIGHT := 2.4
const FIRE_COLOR := Color(1.0, 0.55, 0.2)
# A light that reaches further than this is a beacon, meant to be seen from the
# sea, and not a lamp whose light the walls keep (lamp_walls.gd).
const BEACON_REACH := 20.0
# Parts drawn without shadows: what lies flat or is small.
const NO_SHADOW_PARTS := ["paving", "props"]

static var _materials: Dictionary = {}
static var _manifest: Dictionary = {}

var _glass: StandardMaterial3D


func _build() -> void:
	_build_coldrun()
	_build_signs()


func _apply_night(night: float) -> void:
	super(night)
	if _glass != null:
		_glass.emission_energy_multiplier = lerpf(GLASS_DAY, GLASS_NIGHT, night)
	(material_for(PANE) as ShaderMaterial).set_shader_parameter("glow", lerpf(GLASS_DAY, GLASS_NIGHT, night))


# --- Coldrun ------------------------------------------------------------------

# The manifest build_coldrun.py writes: the parts, the lights, the smoke, where
# the town's people stand; the ship's part and lights are added to it. Read once.
static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		var ship: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHIP_PATH))
		if data is Dictionary:
			_manifest = data
			if ship is Dictionary:
				(_manifest["parts"] as Array).append_array(ship["parts"])
				(_manifest["lights"] as Array).append_array(ship["lights"])
			else:
				push_error("ZoneTown: cannot read %s" % SHIP_PATH)
		else:
			push_error("ZoneTown: cannot read %s" % MANIFEST_PATH)
	return _manifest


func _build_coldrun() -> void:
	var m := manifest()
	for p in m.get("parts", []):
		var part_name: String = p["name"]
		_add_solids("%s/%s.solids.json" % [MODEL_DIR, part_name])
		# A part of nothing but pieces with models of their own draws no mesh.
		if int(p["triangles"]) == 0:
			continue
		var mesh := _load_mesh("%s/%s.glb" % [MODEL_DIR, part_name])
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Coldrun_" + part_name
		mi.mesh = mesh
		for s in mesh.get_surface_count():
			var surface_mat := mesh.surface_get_material(s)
			mi.set_surface_override_material(s, material_for(surface_mat.resource_name if surface_mat != null else ""))
		mi.visibility_range_end = float(p.get("range", 1200.0))
		if NO_SHADOW_PARTS.has(part_name):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# The small pieces with models of their own: [piece, three axes and a place].
	for p in m.get("pieces", []):
		var t: Array = p[1]
		_models.append([p[0], Transform3D(Vector3(t[0], t[1], t[2]), Vector3(t[3], t[4], t[5]),
			Vector3(t[6], t[7], t[8]), Vector3(t[9], t[10], t[11]))])
	for l in m.get("lights", []):
		var c: Array = l["color"]
		var pos := _vec3(l["pos"])
		var color := Color(c[0], c[1], c[2])
		var light: OmniLight3D
		if l.get("night", true):
			light = add_night_light(pos, color, float(l["energy"]), float(l["reach"]), l.get("flicker", false))
		else:
			light = add_light(pos, color, float(l["energy"]), float(l["reach"]), l.get("flicker", false))
		if light.omni_range <= BEACON_REACH:
			LampWalls.add(light, false)
	for s in m.get("smoke", []):
		add_smoke(_vec3(s["pos"]), float(s.get("size", 1.6)))
	if _glass == null:
		_glass = material_for("glass") as StandardMaterial3D


static func _vec3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _load_mesh(glb: String) -> Mesh:
	var packed := load(glb) as PackedScene
	if packed == null:
		push_error("ZoneTown: cannot load %s" % glb)
		return null
	var root := packed.instantiate()
	var found: Mesh = null
	var stack: Array[Node] = [root]
	while not stack.is_empty() and found == null:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			found = (n as MeshInstance3D).mesh
		stack.append_array(n.get_children())
	root.free()
	return found


# A part's solids: each is one convex piece of a wall, a roof, a step or a
# deck, in world space; "standable" marks the decks and steps built to be
# stood on (the bake's built floors), "camera" the walls and roofs of a
# building a body walks into (the camera stops at them whatever their size),
# "opaque" what hides what is behind it however thin it is (a partition, a
# floor), "door" a door's shut leaf (zone_doors.gd).
func _add_solids(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		push_error("ZoneTown: cannot read %s" % path)
		return
	for solid in data["solids"]:
		var corners := PackedVector3Array()
		for c in solid["corners"]:
			corners.append(Vector3(c[0], c[1], c[2]))
		var forced := 0
		if solid.get("opaque", false):
			forced |= ZoneObstacles.FLAG_SIGHT
		if solid.get("door", false):
			forced |= ZoneObstacles.FLAG_DOOR
		_volumes.append([corners, 1.0, bool(solid["standable"]), forced])
		if solid["camera"]:
			_camera_volumes.append(corners)


# One material per texture of the town's kit, shared by every part, so the
# whole town is drawn in a few dozen batches. The glass glows at night (its
# lit panes are the texture's mask) and a window's pane is seen through from
# near by; fire is unlit and brighter than white; the cobbles and flagstones
# are the street shader (PAVING).
static func material_for(texture_name: String) -> Material:
	if _materials.has(texture_name):
		return _materials[texture_name]
	if texture_name == "glass":
		return PieceModels.glass()
	if texture_name == PANE:
		var pm := ShaderMaterial.new()
		pm.shader = load(PANE_SHADER)
		pm.render_priority = 1
		pm.set_shader_parameter("painted_tex", load("%s/glass.png" % TEXTURE_DIR))
		pm.set_shader_parameter("panes_tex", load("%s/glass_emit.png" % TEXTURE_DIR))
		_materials[texture_name] = pm
		return pm
	if PAVING.has(texture_name):
		var laid: Dictionary = PAVING[texture_name]
		var sm := ShaderMaterial.new()
		sm.shader = load(COBBLE_SHADER)
		sm.set_shader_parameter("albedo_tex", load("%s/%s.png" % [TEXTURE_DIR, laid["picture"]]))
		for knob in ["stone_size", "jitter", "dome_height", "joint_width"]:
			sm.set_shader_parameter(knob, laid[knob])
		_materials[texture_name] = sm
		return sm
	var m := StandardMaterial3D.new()
	if texture_name.begins_with("glow"):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = FIRE_COLOR * 2.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var tex_path := "%s/%s.png" % [TEXTURE_DIR, texture_name]
		if ResourceLoader.exists(tex_path):
			m.albedo_texture = load(tex_path)
		else:
			m.albedo_color = Color(0.6, 0.55, 0.5)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.9
		m.metallic_specular = 0.25
		if texture_name == "iron":
			m.metallic = 0.45
			m.roughness = 0.55
	_materials[texture_name] = m
	return m


# --- The signs ------------------------------------------------------------------

# The signposts and the notice board stand where ZoneLayout.READABLES says
# (zone_readables.gd makes the same places readable). Each sign's long board
# (its own +x) points along its road, towards the entry's "toward"; the model's
# own turn puts the picture that belongs to the road there.
func _build_signs() -> void:
	var signs := LowPoly.new(14)
	for entry in ZoneLayout.READABLES:
		var at: Vector2 = entry["at"]
		if at == ZoneLayout.NOTICE_BOARD:
			ZoneProps.notice_board(signs, stand(at, entry["yaw"]))
		else:
			var toward: Vector2 = entry["toward"]
			ZoneProps.signpost(signs, stand(at, PI - (toward - at).angle()), entry["model"], entry["turn"])
	add_piece(signs, "Signposts", 400.0)
