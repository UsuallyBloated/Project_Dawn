@tool
class_name ZoneTown
extends ZoneDressing

# The zone's two settlements.
#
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
# The Old Watch at the crossroads, where the town stood until it moved down to
# the harbour (2026-12-17), is built here from the prop kit: the Coalition's
# old square tower, a palisade with a gap on each road, a waystation and its
# stable, the signposts; the farms and the windmill stand outside it.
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
# Parts drawn without shadows: what lies flat or is small.
const NO_SHADOW_PARTS := ["paving", "props"]

const TOWER_AT := Vector2(14, 16)
const TOWER_WIDTH := 9.0
const TOWER_HEIGHT := 24.0
const PALISADE_RADIUS := 34.0
const PALISADE_HEIGHT := 3.2
const PALISADE_STEP := 0.08
# The palisade's gap on each road, in metres either side of the road's line.
const PALISADE_GAP := 6.0
const LAMP_COLOR := Color(1.0, 0.78, 0.45)
const MILL_BLADE_SPEED := 0.4
# A fence is built in stretches this long, each standing on its own ground, so
# it follows a slope and is a fence all the way along.
const FENCE_STRETCH := 3.0
# The gateway left in each field's fence, on the side nearest the Old Watch.
const FIELD_GATEWAY := 4.0

static var _materials: Dictionary = {}
static var _manifest: Dictionary = {}

var _mill_blades: Node3D
var _glass: StandardMaterial3D
# Window panes of the Old Watch (lit at night).
var _panes: LowPoly


func _build() -> void:
	_panes = LowPoly.new(23)
	_build_coldrun()
	_build_old_watch()
	_build_signs()
	_build_farms()
	_build_mill()
	add_night_glow(_panes, "Windows", 0.1, 1.3, 700.0)


func _process(delta: float) -> void:
	super(delta)
	if _mill_blades != null:
		_mill_blades.rotate_object_local(Vector3(0, 0, 1), delta * MILL_BLADE_SPEED)


func _apply_night(night: float) -> void:
	super(night)
	if _glass != null:
		_glass.emission_energy_multiplier = lerpf(GLASS_DAY, GLASS_NIGHT, night)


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
			mi.set_surface_override_material(s, _material_for(surface_mat.resource_name if surface_mat != null else ""))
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
		if l.get("night", true):
			add_night_light(pos, color, float(l["energy"]), float(l["reach"]), l.get("flicker", false))
		else:
			add_light(pos, color, float(l["energy"]), float(l["reach"]), l.get("flicker", false))
	for s in m.get("smoke", []):
		add_smoke(_vec3(s["pos"]), float(s.get("size", 1.6)))
	if _glass == null:
		_glass = _material_for("glass") as StandardMaterial3D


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
# building a body walks into (the camera stops at them whatever their size).
func _add_solids(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		push_error("ZoneTown: cannot read %s" % path)
		return
	for solid in data["solids"]:
		var corners := PackedVector3Array()
		for c in solid["corners"]:
			corners.append(Vector3(c[0], c[1], c[2]))
		_volumes.append([corners, 1.0, bool(solid["standable"])])
		if solid["camera"]:
			_camera_volumes.append(corners)


# One material per texture of the town's kit, shared by every part, so the
# whole town is drawn in a few dozen batches. The glass glows at night (its
# lit panes are the texture's mask); fire is unlit and brighter than white;
# the cobbles and flagstones are the street shader (PAVING).
static func _material_for(texture_name: String) -> Material:
	if _materials.has(texture_name):
		return _materials[texture_name]
	if texture_name == "glass":
		return PieceModels.glass()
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


# --- The Old Watch ---------------------------------------------------------------

# The crossroads: the Coalition's old square tower and its banner, a palisade
# round the yard with a gap where each road runs through it, the waystation
# and its stable, a well, lamps.
func _build_old_watch() -> void:
	var b := LowPoly.new(11)
	ZoneProps.tower(b, stand(TOWER_AT), TOWER_WIDTH, TOWER_HEIGHT, 7.5)
	ZoneProps.banner(b, stand(TOWER_AT, 0.5, TOWER_HEIGHT + 7.2), 5.5, 6.5, 2.6, ZoneProps.BANNER_GREEN)
	# The palisade: a ring of timber in straight stretches, broken on the four
	# roads (each runs along an axis through the middle).
	var stretches := 28
	for i in stretches:
		var a0 := TAU * i / stretches
		var a1 := TAU * (i + 1) / stretches
		var p0 := Vector2(cos(a0), sin(a0)) * PALISADE_RADIUS
		var p1 := Vector2(cos(a1), sin(a1)) * PALISADE_RADIUS
		var mid := (p0 + p1) * 0.5
		if minf(absf(mid.x), absf(mid.y)) < PALISADE_GAP + 2.0:
			continue
		# Every other stretch a hand taller, so two stretches meeting at a
		# corner never lay their tops in one plane (z-fighting).
		ZoneProps.wall(b, on_ground(p0), on_ground(p1), PALISADE_HEIGHT + PALISADE_STEP * (i % 2), 0.5, ZoneProps.TIMBER)
	add_piece(b, "OldWatch")

	var yard := LowPoly.new(12)
	ZoneProps.house(yard, stand(Vector2(-17, 15), PI), 12.0, 8.0, 4.0, 3.2, 1, ZoneProps.ROOF_THATCH, _panes)
	ZoneProps.shed(yard, stand(Vector2(16, -17)), 10.0, 6.0, 2.8, 2.0, ZoneProps.ROOF_THATCH)
	ZoneProps.trough(yard, stand(Vector2(9.5, -20.5), PI * 0.5))
	for at in [Vector2(19.0, -11.6), Vector2(20.7, -12.0), Vector2(19.8, -10.2)]:
		ZoneProps.hay_bale(yard, stand(at, at.x))
	ZoneProps.cart(yard, stand(Vector2(-12, -14), 0.5))
	ZoneProps.well(yard, stand(Vector2(-6.2, -5.8), 0.4))
	ZoneProps.woodpile(yard, stand(Vector2(-24.5, 12.5), 0.3))
	for at in [Vector2(-20, 9.0), Vector2(-18.6, 8.8)]:
		ZoneProps.barrel(yard, stand(at))
	add_piece(yard, "OldWatchYard", 700.0)

	var lamps := LowPoly.new(13)
	for at in [Vector2(9, 9), Vector2(-9, -9)]:
		var lantern := ZoneProps.lamp_post(lamps, stand(at, at.angle()))
		add_night_light(lantern, LAMP_COLOR, 1.7, 11.0)
	add_piece(lamps, "OldWatchLamps", 420.0)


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


# --- Outside the Old Watch ---------------------------------------------------

func _build_farms() -> void:
	var b := LowPoly.new(41)
	for field in ZoneLayout.FIELDS:
		var r: Rect2 = (field["rect"] as Rect2).grow(2.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		# The side whose middle is nearest the Old Watch gets the gateway.
		var gate_side := 0
		for i in 4:
			var mid: Vector2 = (corners[i] + corners[(i + 1) % 4]) * 0.5
			var best: Vector2 = (corners[gate_side] + corners[(gate_side + 1) % 4]) * 0.5
			if mid.length_squared() < best.length_squared():
				gate_side = i
		for i in 4:
			_fence_run(b, corners[i], corners[(i + 1) % 4], FIELD_GATEWAY if i == gate_side else 0.0, true)
		# A stook of sheaves at one corner.
		b.cone(stand(r.position + Vector2(5, 5)), 1.6, 2.6, 6, ZoneProps.ROOF_THATCH)
		b.cone(stand(r.end - Vector2(6, 4)), 1.3, 2.2, 6, ZoneProps.ROOF_THATCH)
	# A scarecrow in the first strip.
	var crow := stand((ZoneLayout.FIELDS[0]["rect"] as Rect2).get_center(), 0.6)
	b.box(crow, Vector3(0.12, 2.2, 0.12), ZoneProps.TIMBER)
	b.box(crow.translated_local(Vector3(0, 1.5, 0)), Vector3(1.8, 0.1, 0.1), ZoneProps.TIMBER)
	b.blob(crow.translated_local(Vector3(0, 2.35, 0)), Vector3(0.28, 0.3, 0.28), 0.15, ZoneProps.CANVAS)
	b.sheet(crow * Vector3(-0.8, 1.55, 0.02), crow * Vector3(0.8, 1.55, 0.02), crow * Vector3(0.5, 0.7, 0.05), crow * Vector3(-0.5, 0.7, 0.05), ZoneProps.HIDE_DARK)
	add_piece(b, "Farms", 700.0)

	var barn := LowPoly.new(42)
	ZoneProps.house(barn, stand(Vector2(-205, -82), -PI * 0.5), 14.0, 9.0, 5.0, 4.4, 1, ZoneProps.ROOF_THATCH)
	ZoneProps.shed(barn, stand(Vector2(-192, -100)), 7.0, 5.0, 2.6, 1.8, ZoneProps.ROOF_THATCH)
	add_piece(barn, "Barn", 2500.0)


# A fence from `a` to `c` (map points) in stretches that each stand on their
# own ground, with a gap `gateway` metres wide in its middle (0 for none).
func _fence_run(b: LowPoly, a: Vector2, c: Vector2, gateway: float, joined: bool = false) -> void:
	var length := a.distance_to(c)
	var stretches := maxi(1, int(round(length / FENCE_STRETCH)))
	# A stretch that follows another shares its first post with it; `joined`
	# says another run ends where this one starts (a side of a fence built
	# all the way round).
	var follows := joined
	for k in stretches:
		var from := float(k) / stretches
		var to := float(k + 1) / stretches
		if gateway > 0.0 and (to * length) > (length - gateway) * 0.5 and (from * length) < (length + gateway) * 0.5:
			follows = false
			continue
		ZoneProps.fence(b, on_ground(a.lerp(c, from)), on_ground(a.lerp(c, to)), not follows)
		follows = true


func _build_mill() -> void:
	var at := ZoneLayout.MILL
	var b := LowPoly.new(51)
	var base := stand(at)
	b.column(base, 3.6, 2.5, 11.0, 8, ZoneProps.PLASTER.darkened(0.05))
	b.column(base, 3.9, 3.7, 1.6, 8, ZoneProps.STONE_DARK)
	b.cone(base.translated_local(Vector3(0, 11.0, 0)), 3.1, 3.4, 8, ZoneProps.ROOF_THATCH.darkened(0.15))
	b.box(base.translated_local(Vector3(0, 0, 3.55)), Vector3(1.3, 2.2, 0.2), ZoneProps.TIMBER)
	add_piece(b, "Mill", 3000.0)

	# The sails: four latticed arms round a hub, facing the road to the west.
	var sails := LowPoly.new(52)
	sails.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.5)), 0.35, 0.3, 1.4, 6, ZoneProps.TIMBER)
	for i in 4:
		var arm := Transform3D(Basis(Vector3(0, 0, 1), i * PI * 0.5), Vector3.ZERO)
		sails.box(arm * LowPoly.at(Vector3(0, 0.3, 0.4)), Vector3(0.22, 8.2, 0.16), ZoneProps.TIMBER)
		sails.sheet(arm * Vector3(0.15, 1.6, 0.42), arm * Vector3(1.9, 1.6, 0.42), arm * Vector3(1.9, 8.2, 0.42), arm * Vector3(0.15, 8.2, 0.42), ZoneProps.CANVAS)
	_mill_blades = sails.instance("MillSails", 3000.0)
	_mill_blades.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), on_ground(at, 10.6) + Vector3(-3.4, 0, 0))
	add_child(_mill_blades)
