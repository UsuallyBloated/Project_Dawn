extends SceneTree

# Town probe: builds scenes/world.tscn's scenery headless and holds Coldrun,
# the harbour town (docs/design/harbour_town_plan.md), to what it promises a
# player, with the obstacle file the build ships (data/zone_obstacles.bin, the
# same bytes the server compiles in):
#
#   PEOPLE    each of the town's people stands on free ground, on the terrace
#             they serve from, at the spot the town was built round
#             (tools/check_town_lockstep.gd holds the spot itself).
#   CAMERA    Coldrun's walk-in buildings hand their walls and roofs to the
#             camera's blockers (zone_camera_blockers.gd), whatever their size.
#   READ      the notice board and the signposts are there to click, each box
#             covers the whole of the sign drawn there, and each has its text
#             (data/dialogue_definitions.gd). Whether a text FITS the
#             dialogue window is tools/shot_dialogue.gd's to say: a headless
#             run has no real font to measure with.
#   TRADE     a talker who also sells (Elara, Brom) opens their OWN shop from
#             the dialogue, wherever the customer stands. The dialogue opens
#             from 6 m, across a counter.
#   PAINT     every surface of Coldrun's models wears its painted texture
#             (the material name the .glb carries picks it), or glows: a
#             model exported without its material names comes out grey.
#             The streets are the street shader (town_cobble.gdshader).
#   NIGHT     Coldrun's windows and lamps are lit by night and dark by day,
#             its fires burn through both, and the Old Watch's lanterns and
#             windows follow the same clock.
#
# That a body can WALK from the arrival point to each of the town's people and
# back, up and down the stairs between the terraces, is the server's test
# (`every_one_of_the_towns_people_is_walked_to_from_the_arrival_point_and_back`
# in world/obstacles_content.rs), on the same obstacle bytes.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/probe_town.gd
#
# Exit code 1 on any FAIL, 2 when the scene or the obstacle file cannot be
# loaded, 0 otherwise.

const WORLD_SCENE := "res://scenes/world.tscn"
const DIALOGUE_WINDOW := "res://scenes/dialogue_window.tscn"
# The piece of the town the signs are drawn in, and how far from a sign's
# foot its own shape can reach.
const SIGN_PIECE := "Signposts"
const SIGN_REACH := 2.5
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
# Coldrun's terraces (data/terrain_features.toml): the quay, the market, the
# upper town.
const TERRACES := [2.5, 8.0, 15.0]
# How many of Coldrun's solids the camera must stop at, at the least: the
# walls and roofs of the buildings a body walks into, the smithy and the inn
# (build_coldrun.py marks them; 60 on 2026-12-17).
const CAMERA_SOLIDS_AT_LEAST := 40
# The node each of the town's people is, by the name the manifest knows them by.
const PEOPLE_NODES := {
	"Thalia Mourne": "ThaliaTheBanker",
	"Sister Maelis": "SisterMaelis",
	"Hadrik": "Blacksmith",
	"Elara": "GeneralMerchant",
	"Brom": "Provisioner",
	"Aldric the Guard": "AldricTheGuard",
}

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	# Keep what the scenery draws, to hold each sign's click box to its shape.
	LowPoly.record_faces = true
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		printerr("Cannot load %s." % WORLD_SCENE)
		quit(2)
		return
	var world := packed.instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	await process_frame
	var obstacles := ZoneObstacles.shared()
	if obstacles == null:
		printerr("The obstacle file did not load.")
		quit(2)
		return

	_check_people(world, obstacles)
	_check_paint(world)
	_check_camera(world)
	_check_readables(world)
	var window := (load(DIALOGUE_WINDOW) as PackedScene).instantiate() as Control
	root.add_child(window)
	await process_frame
	_check_trade(world, window)
	_check_night(world)
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


# --- PAINT -----------------------------------------------------------------

func _check_paint(world: Node) -> void:
	var town := world.get_node_or_null("Town")
	if town == null:
		_check(false, "PAINT world.tscn has a Town node")
		return
	var surfaces := 0
	var cobbled := 0
	var bare: Array[String] = []
	for part in town.get_children():
		if not (part is MeshInstance3D and String(part.name).begins_with("Coldrun_")):
			continue
		var mi := part as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			surfaces += 1
			var any_mat := mi.get_surface_override_material(s)
			if any_mat is ShaderMaterial:
				# The street shader: its painted texture for a slab's edges.
				var sm := any_mat as ShaderMaterial
				if sm.shader == null or sm.get_shader_parameter("albedo_tex") == null:
					bare.append("%s surface %d" % [mi.name, s])
				else:
					cobbled += 1
				continue
			var mat := any_mat as StandardMaterial3D
			var glows := mat != null and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
			if mat == null or (mat.albedo_texture == null and not glows):
				bare.append("%s surface %d" % [mi.name, s])
	_check(surfaces > 0 and bare.is_empty(), "PAINT every one of Coldrun's %d surfaces wears its texture (bare: %s)" % [surfaces, ", ".join(bare.slice(0, 6)) if not bare.is_empty() else "none"])
	_check(cobbled > 0, "PAINT Coldrun's streets are laid by the street shader (%d surfaces), not the repeating texture" % cobbled)


# --- PEOPLE ----------------------------------------------------------------

func _check_people(world: Node, obstacles: ZoneObstacles) -> void:
	var service: Dictionary = ZoneTown.manifest().get("service", {})
	_check(service.size() == PEOPLE_NODES.size(), "PEOPLE the manifest stands all %d of the town's people (%d)" % [PEOPLE_NODES.size(), service.size()])
	for person in PEOPLE_NODES:
		var node := world.get_node_or_null(PEOPLE_NODES[person]) as Node3D
		if node == null:
			_check(false, "PEOPLE %s has a node in the scene" % person)
			continue
		var at := node.global_position
		_check(TERRACES.has(snappedf(at.y, 0.01)), "PEOPLE %s stands on one of Coldrun's terraces (%.2f m up)" % [person, at.y])
		_check(obstacles.is_free_at(Vector2(at.x, at.z), ZoneObstacles.BODY_RADIUS, Vector2(at.y, ZoneObstacles.STEP_UP)), "PEOPLE %s stands on free ground" % person)
		_check(ZoneLayout.in_coldrun(ZoneLayout.to_map(at)), "PEOPLE %s stands in Coldrun" % person)


# --- CAMERA ----------------------------------------------------------------

func _check_camera(world: Node) -> void:
	var town := world.get_node_or_null("Town") as ZoneDressing
	if town == null:
		_check(false, "CAMERA world.tscn has a Town node")
		return
	var marked := 0
	for corners in town.camera_volumes():
		if ZoneLayout.in_coldrun(ZoneLayout.to_map(corners[0])):
			marked += 1
	_check(marked >= CAMERA_SOLIDS_AT_LEAST, "CAMERA Coldrun's buildings mark their walls and roofs for the camera (%d solids)" % marked)
	var before := 0
	var obstacles := ZoneObstacles.shared()
	for i in obstacles.size():
		if (obstacles.flags_of(i) & ZoneObstacles.FLAG_WALK) and obstacles.top_of(i) - obstacles.base_of(i) >= ZoneCameraBlockers.MIN_HEIGHT and ZoneObstacleBake.area(obstacles.corners_of(i)) >= ZoneCameraBlockers.MIN_AREA:
			before += 1
	var count := ZoneCameraBlockers.ensure(world)
	_check(count >= before + marked / 2, "CAMERA the walls and roofs join the camera's blockers (%d shapes, %d of them big solids)" % [count, before])


# --- READ ------------------------------------------------------------------

func _check_readables(world: Node) -> void:
	var holder := world.get_node_or_null("Readables")
	if holder == null:
		_check(false, "READ world.tscn has a Readables node")
		return
	_check(holder.get_child_count() == ZoneLayout.READABLES.size(), "READ one sign for each of the %d things to read (%d built)" % [ZoneLayout.READABLES.size(), holder.get_child_count()])
	for entry in ZoneLayout.READABLES:
		var sign_name: String = entry["name"]
		var sign_node: ReadableSign = null
		for child in holder.get_children():
			if child is ReadableSign and (child as ReadableSign).npc_name == sign_name:
				sign_node = child
		if sign_node == null:
			_check(false, "READ %s is there to click" % sign_name)
			continue
		var at := ZoneLayout.to_map(sign_node.global_position)
		var shape := (sign_node.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		_check(at.distance_to(entry["at"]) < 0.05 and shape != null and shape.size == entry["size"], "READ %s is where it is drawn, with a box to click" % sign_name)
		var tree: Dictionary = DialogueDefinitions.ALL.get(sign_name, {})
		var text: String = (tree.get("root", {}) as Dictionary).get("text", "")
		_check(text.length() > 40, "READ %s has its text (%d characters)" % [sign_name, text.length()])
		_check(not sign_node.is_in_group("dialogue_npcs") and sign_node.is_in_group("readables"), "READ %s is read, not targeted" % sign_name)
		_check_sign_box(world, sign_node, entry)


# Every corner of the sign drawn at a readable's place is inside the box a
# click lands on: a board that sticks out of its box cannot be clicked there.
func _check_sign_box(world: Node, sign_node: ReadableSign, entry: Dictionary) -> void:
	var town := world.get_node_or_null("Town") as ZoneDressing
	var sign_name: String = entry["name"]
	var size: Vector3 = entry["size"]
	var into_box := sign_node.global_transform.affine_inverse() * town.global_transform
	var drawn := 0
	var outside := 0
	for f in town.faces():
		if f[0] != SIGN_PIECE:
			continue
		for corner in (f[1] as PackedVector3Array):
			var q: Vector3 = into_box * corner
			if Vector2(q.x, q.z).length() > SIGN_REACH:
				continue
			drawn += 1
			if absf(q.x) > size.x * 0.5 + 0.02 or absf(q.z) > size.z * 0.5 + 0.02 or q.y > size.y + 0.02:
				outside += 1
	_check(drawn > 0 and outside == 0, "READ a click anywhere on %s lands on its box (%d of %d drawn corners outside it)" % [sign_name, outside, drawn])


# --- TRADE -----------------------------------------------------------------

func _check_trade(world: Node, window: Control) -> void:
	var vendors := root.get_node_or_null("VendorManager")
	var talk := root.get_node_or_null("DialogueManager")
	if vendors == null or talk == null:
		_check(false, "TRADE the vendor and dialogue managers are loaded")
		return
	var opened: Array = []
	vendors.connect("vendor_opened", func(vendor_name: String, _vendor_type: String) -> void: opened.append(vendor_name))
	var sellers: Array = []
	for person in PEOPLE_NODES:
		var node := world.get_node_or_null(PEOPLE_NODES[person])
		if node != null and node.is_in_group("dialogue_npcs") and str(node.get("vendor_name")) != "":
			sellers.append([person, node])
	_check(sellers.size() == 2, "TRADE two of the town's talkers also sell (%d found)" % sellers.size())
	for i in sellers.size():
		var person: String = sellers[i][0]
		var node: Node = sellers[i][1]
		var other: Node = sellers[(i + 1) % sellers.size()][1]
		var offer := _vendor_response(str(node.get("npc_name")))
		if offer.is_empty():
			_check(false, "TRADE %s offers their wares in the dialogue" % person)
			continue
		# Across the counter: inside nobody's proximity bubble.
		vendors.set("nearby_vendor", null)
		opened.clear()
		talk.call("open_for", node)
		window.call("_on_response", offer)
		_check(opened.size() == 1 and opened[0] == node.get("vendor_name"), "TRADE %s's shop opens from across the counter, outside the proximity bubble (%s)" % [person, "opened" if opened.size() == 1 else "nothing opened"])
		# Talking to one seller with the body beside the other.
		vendors.set("nearby_vendor", other)
		opened.clear()
		talk.call("open_for", node)
		window.call("_on_response", offer)
		_check(opened.size() == 1 and opened[0] == node.get("vendor_name"), "TRADE %s's dialogue opens %s's own shop, not the one the customer stands nearest" % [person, person])
	vendors.set("nearby_vendor", null)
	window.visible = false


# The response in a talker's opening lines that opens their shop.
func _vendor_response(npc_name: String) -> Dictionary:
	var tree: Dictionary = DialogueDefinitions.ALL.get(npc_name, {})
	for resp in (tree.get("root", {}) as Dictionary).get("responses", []):
		if (resp as Dictionary).get("action", "") == "open_vendor":
			return resp
	return {}


# --- NIGHT -----------------------------------------------------------------

func _check_night(world: Node) -> void:
	var town := world.get_node_or_null("Town") as ZoneTown
	if town == null:
		_check(false, "NIGHT world.tscn has a Town node")
		return
	var lanterns := town.get_node_or_null("Lanterns") as MeshInstance3D
	var windows := town.get_node_or_null("Windows") as MeshInstance3D
	if lanterns == null or windows == null:
		_check(false, "NIGHT the Old Watch built its lanterns and windows")
		return
	var glass := ZoneTown._material_for("glass") as StandardMaterial3D
	town._apply_night(1.0)
	var lit_night := _lit(town)
	var glass_night := glass.emission_energy_multiplier
	var lantern_night: float = (lanterns.material_override as ShaderMaterial).get_shader_parameter("energy")
	var window_night: float = (windows.material_override as ShaderMaterial).get_shader_parameter("energy")
	town._apply_night(0.0)
	var lit_day := _lit(town)
	var glass_day := glass.emission_energy_multiplier
	var lantern_day: float = (lanterns.material_override as ShaderMaterial).get_shader_parameter("energy")
	var window_day: float = (windows.material_override as ShaderMaterial).get_shader_parameter("energy")
	_check(lit_night - lit_day >= 8, "NIGHT the lamps' lights are lit at night and out by day (%d lights at night, %d by day)" % [lit_night, lit_day])
	_check(lit_day >= 3, "NIGHT the fires burn by day (%d lights)" % lit_day)
	_check(glass_night > 1.0 and glass_day < 0.3, "NIGHT Coldrun's windows are lit at night (%.1f) and dark glass by day (%.1f)" % [glass_night, glass_day])
	_check(lantern_night > 2.0 and lantern_day < 0.5, "NIGHT the Old Watch's lanterns glow at night (%.1f) and are dull by day (%.1f)" % [lantern_night, lantern_day])
	_check(window_night > 1.0 and window_day < 0.3, "NIGHT the Old Watch's windows are lit at night (%.1f) and dark by day (%.1f)" % [window_night, window_day])


func _lit(town: Node) -> int:
	var count := 0
	for child in town.get_children():
		if child is OmniLight3D and (child as OmniLight3D).visible and (child as OmniLight3D).light_energy > 0.01:
			count += 1
	return count
