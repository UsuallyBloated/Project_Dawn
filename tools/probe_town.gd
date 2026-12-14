extends SceneTree

# Town probe: builds scenes/world.tscn's scenery headless and holds the town
# to what it promises a player, with the obstacle file the build ships
# (data/zone_obstacles.bin, the same bytes the server compiles in):
#
#   WALK      a body walking from the arrival point reaches every room of
#             every building it is meant to walk into, the spot beside each
#             of the town's people, and the road outside each gate. (A door
#             drawn too narrow, a counter across a doorway or a barrel in a
#             passage fails here.)
#   PEOPLE    each of the town's people has a node at ZoneTown.SERVICE_SPOTS,
#             on free ground, inside the server's service range of the
#             arrival point.
#   CAMERA    inside a walk-in building the camera's blockers include its
#             thin walls and its roof (zone_camera_blockers.gd); and the
#             player's own camera arm, swung all the way round every room at
#             every zoom, does not come to rest with a drawn wall or roof
#             between it and the player's head.
#   READ      the notice board and the four signposts are there to click,
#             each box covers the whole of the sign drawn there, and each has
#             its text (data/dialogue_definitions.gd). Whether a text FITS
#             the dialogue window is tools/shot_dialogue.gd's to say: a
#             headless run has no real font to measure with.
#   TRADE     a talker who also sells (Elara, Brom) opens their OWN shop from
#             the dialogue, wherever the customer stands. The dialogue opens
#             from 6 m, across a counter; the vendor used to be whichever one
#             the customer's body was within 2.5 m of, so from across the
#             counter "Show me what you have." did nothing.
#   NIGHT     the lamps are lit by night and dark by day; the fires burn
#             through both.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/probe_town.gd
#
# Exit code 1 on any FAIL, 2 when the scene or the obstacle file cannot be
# loaded, 0 otherwise.

# A body standing on the town's ground (flat at 0), as the obstacle rule
# takes it: feet and how far it steps up. Every solid in a body's way is a
# floor since 2026-12-11, met only where it meets the body.
const ON_THE_GROUND := Vector2(0.0, ZoneObstacles.STEP_UP)
const WORLD_SCENE := "res://scenes/world.tscn"
const DIALOGUE_WINDOW := "res://scenes/dialogue_window.tscn"
# The piece of the town the signs are drawn in, and how far from a sign's
# foot its own shape can reach.
const SIGN_PIECE := "Signposts"
const SIGN_REACH := 2.5
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
# The server's NPC_SERVICE_RANGE (world/npcs.rs): a new arrival reaches
# everyone from where they stand.
const SERVICE_RANGE := 15.0
# The walk is a flood over a grid this fine, out to this far from the middle.
const STEP := 0.4
const REACH := 64.0
# Where a body must be able to walk to (map points).
const PLACES := {
	"the bank's hall": Vector2(13.5, 10.5),
	"the bank's strongroom": Vector2(19.0, 10.0),
	"the smithy": Vector2(-7.0, 14.0),
	"the smithy's store": Vector2(-13.0, 13.6),
	"the shop": Vector2(13.4, -12.2),
	"the shop's store": Vector2(10.4, -17.2),
	"the shrine garden": Vector2(6.6, 10.4),
	"the inn's common room": Vector2(-10.6, -12.0),
	"the inn's first bedroom": Vector2(-16.8, -12.8),
	"the inn's second bedroom": Vector2(-16.8, -17.2),
	"the inn's third bedroom": Vector2(-16.8, -21.6),
	"the inn's kitchen": Vector2(-6.4, -20.4),
	"the inn's back passage": Vector2(-13.1, -21.0),
	"the paddock": Vector2(34.0, -40.0),
	"the road outside the east gate": Vector2(60.0, 0.0),
	"the road outside the west gate": Vector2(-60.0, 0.0),
	"the road outside the north gate": Vector2(0.0, 60.0),
	"the road outside the south gate": Vector2(0.0, -60.0),
}
# The rooms the camera is swung round in (keys of PLACES).
const ROOMS := [
	"the bank's hall", "the bank's strongroom", "the smithy", "the smithy's store",
	"the shop", "the shop's store", "the inn's common room", "the inn's first bedroom",
	"the inn's second bedroom", "the inn's third bedroom", "the inn's kitchen",
	"the inn's back passage",
]
# The player's camera rig. The arm's lengths (its presets and the most the
# wheel gives) and the ball it feels with are read off scripts/player.gd; the
# pivot's height over the feet is scenes/player.tscn's CameraPivot. The sweep
# turns it every CAMERA_YAW_STEP degrees at each tilt from CAMERA_PITCH_FROM
# to CAMERA_PITCH_TO (degrees; a negative tilt lifts the camera).
const PLAYER_SCRIPT := "res://scripts/player.gd"
const CAMERA_PIVOT_HEIGHT := 1.6
const CAMERA_PITCH_FROM := -85
const CAMERA_PITCH_TO := 10
const CAMERA_PITCH_STEP := 5
const CAMERA_YAW_STEP := 3
# How far short of the camera's rest the line of sight is taken, so a camera
# held against a wall's face does not read as behind it.
const CAMERA_SLACK := 0.06
# The share of rests that may be behind something: Godot's shape cast slips a
# thin wall at a rare angle whatever is done (its own camera shape at 7 rests
# in 10,000 here, a ball at none).
const CAMERA_SLIPS_ALLOWED := 0.0001
# The pieces of the town that are walk-in buildings' walls and roofs; how high
# a solid must stand to hide anyone (the shrine garden's walls do not) and how
# long it must run (a pillar does not).
const SHELL_PIECES := ["Services", "Inn"]
const SHELL_MIN_TOP := 2.0
const SHELL_MIN_RUN := 1.0
# The node each of the town's people is, by the name ZoneTown knows them by.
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

	_check_walk(obstacles)
	_check_people(world, obstacles)
	await _check_camera(world)
	_check_readables(world)
	var window := (load(DIALOGUE_WINDOW) as PackedScene).instantiate() as Control
	root.add_child(window)
	await process_frame
	_check_trade(world, window)
	_check_night(world)
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


# --- WALK ------------------------------------------------------------------

func _check_walk(obstacles: ZoneObstacles) -> void:
	# A flood from the arrival point over the points a body can stand on. Two
	# free points STEP apart have no solid between them: a solid is grown by
	# the body's radius, so the thinnest wall bars a band wider than a step.
	var half := int(REACH / STEP)
	var reached: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	reached[Vector2i.ZERO] = true
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + d
			if absi(next.x) > half or absi(next.y) > half or reached.has(next):
				continue
			# The obstacle rule works in the world's x and z, for a body on the
			# town's flat ground (a roof over a room is walked under).
			if not obstacles.is_free_at(ZoneLayout.to_world_xz(Vector2(next) * STEP), ZoneObstacles.BODY_RADIUS, ON_THE_GROUND):
				continue
			reached[next] = true
			queue.append(next)
	_check(reached.size() > 1000, "WALK a body can leave the arrival point (%d points reached)" % reached.size())
	var places := PLACES.duplicate()
	for person in ZoneTown.SERVICE_SPOTS:
		places["beside %s" % person] = ZoneTown.SERVICE_SPOTS[person]
	for place in places:
		var at: Vector2 = places[place]
		var cell := Vector2i(int(round(at.x / STEP)), int(round(at.y / STEP)))
		var found := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if reached.has(cell + Vector2i(dx, dz)):
					found = true
		_check(found, "WALK a body walks from the square to %s (%.1f, %.1f)" % [place, at.x, at.y])


# --- PEOPLE ----------------------------------------------------------------

func _check_people(world: Node, obstacles: ZoneObstacles) -> void:
	for person in ZoneTown.SERVICE_SPOTS:
		var spot: Vector2 = ZoneTown.SERVICE_SPOTS[person]
		var node := world.get_node_or_null(PEOPLE_NODES[person]) as Node3D
		if node == null:
			_check(false, "PEOPLE %s has a node in the scene" % person)
			continue
		var at := ZoneLayout.to_map(node.global_position)
		_check(at.distance_to(spot) < 0.05, "PEOPLE %s stands where the town is dressed for them (%.2f, %.2f)" % [person, at.x, at.y])
		_check(obstacles.is_free_at(ZoneLayout.to_world_xz(spot), ZoneObstacles.BODY_RADIUS, ON_THE_GROUND), "PEOPLE %s stands on free ground" % person)
		_check(spot.length() <= SERVICE_RANGE - 1.0, "PEOPLE %s is %.1f m from the arrival point (the server serves to %d m)" % [person, spot.length(), int(SERVICE_RANGE)])


# --- CAMERA ----------------------------------------------------------------

func _check_camera(world: Node) -> void:
	var before := 0
	var obstacles := ZoneObstacles.shared()
	for i in obstacles.size():
		if (obstacles.flags_of(i) & ZoneObstacles.FLAG_WALK) and obstacles.top_of(i) - obstacles.base_of(i) >= ZoneCameraBlockers.MIN_HEIGHT and ZoneObstacleBake.area(obstacles.corners_of(i)) >= ZoneCameraBlockers.MIN_AREA:
			before += 1
	var count := ZoneCameraBlockers.ensure(world)
	_check(count > before + 40, "CAMERA the walk-in buildings add their walls and roofs to the camera's blockers (%d shapes, %d of them big solids)" % [count, before])
	# The shapes exist in the physics space a frame after they are added.
	await physics_frame
	await physics_frame
	var space := (world as Node3D).get_world_3d().direct_space_state
	# From the middle of the inn's common room: straight up is the roof, and
	# north is the front wall (0.4 m thick, far too thin to be a big solid).
	var eye := ZoneLayout.to_world(Vector2(-10.6, -12.0), ZoneLayout.TOWN_LEVEL + 1.6)
	var up := _ray(space, eye, eye + Vector3.UP * 12.0)
	_check(not up.is_empty() and up["position"].y - ZoneLayout.TOWN_LEVEL > 4.0 and up["position"].y - ZoneLayout.TOWN_LEVEL < 8.5, "CAMERA the inn's roof stops the camera above the common room (%s)" % ("at %.1f m up" % (up["position"].y - ZoneLayout.TOWN_LEVEL) if not up.is_empty() else "nothing hit"))
	var north := _ray(space, eye, ZoneLayout.to_world(Vector2(-10.6, -6.0), ZoneLayout.TOWN_LEVEL + 1.6))
	var wall_z := -10.0
	_check(not north.is_empty() and absf(ZoneLayout.to_map(north["position"]).y - wall_z) < 0.1, "CAMERA the inn's front wall stops the camera at its inside face (%s)" % ("at z %.2f" % ZoneLayout.to_map(north["position"]).y if not north.is_empty() else "nothing hit"))
	# Out in the square nothing is overhead.
	var open := ZoneLayout.to_world(Vector2(0, 0), ZoneLayout.TOWN_LEVEL + 1.6)
	_check(_ray(space, open, open + Vector3.UP * 30.0).is_empty(), "CAMERA nothing is over the square")
	await _check_camera_sweep(world)


# The player's camera arm, as SpringArm3D casts it (the ball player.gd gives
# it, or the camera's own shape if it gives none; the same layers), for every
# turn, tilt and zoom in every room. Where each comes to rest is held against
# what is DRAWN there, not against the blockers that stopped it: a wall or a
# roof with no blocker behind it lets the camera through, and the player is
# then looking at the outside of a building with their character hidden in it.
func _check_camera_sweep(world: Node) -> void:
	var town := world.get_node_or_null("Town") as ZoneDressing
	var shell: Array = []
	var xf := town.global_transform
	for f in town.faces():
		if not SHELL_PIECES.has(f[0]):
			continue
		var tris: PackedVector3Array = xf * (f[1] as PackedVector3Array)
		var lo := tris[0]
		var hi := tris[0]
		for v in tris:
			lo = lo.min(v)
			hi = hi.max(v)
		# A pillar is passed as a tree's trunk is; a garden wall hides nobody.
		if hi.y >= SHELL_MIN_TOP and (hi.x - lo.x >= SHELL_MIN_RUN or hi.z - lo.z >= SHELL_MIN_RUN):
			shell.append([lo, hi, tris])

	# The rig, read off the player's own script.
	var rig: Dictionary = (load(PLAYER_SCRIPT) as Script).get_script_constant_map()
	var radius: float = rig.get("CAMERA_ARM_RADIUS", 0.0)
	var lengths: Array = []
	for length in (rig.get("VIEW_PRESETS", []) as Array) + [rig.get("ZOOM_MAX", 10.0)]:
		if float(length) > 0.0 and not lengths.has(float(length)):
			lengths.append(float(length))
	var ball: SphereShape3D = null
	var lens: Camera3D = null
	if radius > 0.0:
		ball = SphereShape3D.new()
		ball.radius = radius
	else:
		lens = Camera3D.new()
		root.add_child(lens)

	var space := (world as Node3D).get_world_3d().direct_space_state
	var rests := 0
	var behind := 0
	for room in ROOMS:
		var pivot := ZoneLayout.to_world(PLACES[room], CAMERA_PIVOT_HEIGHT)
		for length in lengths:
			for pitch in range(CAMERA_PITCH_FROM, CAMERA_PITCH_TO + 1, CAMERA_PITCH_STEP):
				for yaw in range(0, 360, CAMERA_YAW_STEP):
					var arm := Transform3D(Basis.from_euler(Vector3(deg_to_rad(float(pitch)), deg_to_rad(float(yaw)), 0.0)), pivot)
					var query := PhysicsShapeQueryParameters3D.new()
					if ball != null:
						query.shape = ball
					else:
						lens.global_transform = arm
						query.shape_rid = lens.get_pyramid_shape_rid()
					query.transform = arm
					query.motion = arm.basis.z * float(length)
					query.collision_mask = 1 | ZoneCameraBlockers.LAYER
					var reach: float = space.cast_motion(query)[0] * float(length)
					rests += 1
					var to: Vector3 = pivot + arm.basis.z * maxf(reach - CAMERA_SLACK, 0.0)
					if _crosses(shell, pivot, to):
						behind += 1
						if behind <= 5:
							var rest := ZoneLayout.to_map(to)
							print("        behind a wall or roof: from %s, turned %d, tilted %d, zoom %.0f, resting %.1f m out at map (%.2f, %.2f), %.2f m up" % [
								room, yaw, pitch, float(length), reach, rest.x, rest.y, to.y])
	if lens != null:
		lens.queue_free()
	var allowed := int(rests * CAMERA_SLIPS_ALLOWED)
	_check(shell.size() > 60 and not lengths.is_empty() and behind <= allowed, "CAMERA swung round all %d rooms at every zoom (%s), the camera comes to rest behind a wall or a roof in %d of %d rests (%d allowed: the engine's cast can slip a thin wall at a rare angle; a wall with no blocker would be hundreds)" % [
		ROOMS.size(), ("a %.2f m ball on the arm" % radius) if ball != null else "the camera's own shape on the arm", behind, rests, allowed])


# Whether the line from `from` to `to` passes through any of the solids
# (each [lowest corner, highest corner, triangles]).
func _crosses(solids: Array, from: Vector3, to: Vector3) -> bool:
	var lo := from.min(to)
	var hi := from.max(to)
	for solid in solids:
		var s_lo: Vector3 = solid[0]
		var s_hi: Vector3 = solid[1]
		if hi.x < s_lo.x or hi.y < s_lo.y or hi.z < s_lo.z or lo.x > s_hi.x or lo.y > s_hi.y or lo.z > s_hi.z:
			continue
		var tris: PackedVector3Array = solid[2]
		for i in range(0, tris.size(), 3):
			if Geometry3D.segment_intersects_triangle(from, to, tris[i], tris[i + 1], tris[i + 2]) != null:
				return true
	return false


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.collision_mask = ZoneCameraBlockers.LAYER
	return space.intersect_ray(params)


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
		_check(false, "NIGHT the town built its lanterns and windows")
		return
	town._apply_night(1.0)
	var lit_night := _lit(town)
	var lantern_night: float = (lanterns.material_override as ShaderMaterial).get_shader_parameter("energy")
	var window_night: float = (windows.material_override as ShaderMaterial).get_shader_parameter("energy")
	town._apply_night(0.0)
	var lit_day := _lit(town)
	var lantern_day: float = (lanterns.material_override as ShaderMaterial).get_shader_parameter("energy")
	var window_day: float = (windows.material_override as ShaderMaterial).get_shader_parameter("energy")
	_check(lit_night - lit_day >= 8, "NIGHT the lamp posts' lights are lit at night and out by day (%d lights at night, %d by day)" % [lit_night, lit_day])
	_check(lit_day >= 5, "NIGHT the fires and the indoor lamps burn by day (%d lights)" % lit_day)
	_check(lantern_night > 2.0 and lantern_day < 0.5, "NIGHT a lantern glows at night (%.1f) and is dull by day (%.1f)" % [lantern_night, lantern_day])
	_check(window_night > 1.0 and window_day < 0.3, "NIGHT a window is lit at night (%.1f) and dark glass by day (%.1f)" % [window_night, window_day])
	town._apply_night(0.5)
	var half: float = (lanterns.material_override as ShaderMaterial).get_shader_parameter("energy")
	_check(half > lantern_day and half < lantern_night, "NIGHT dusk is between the two (%.1f)" % half)


func _lit(town: Node) -> int:
	var count := 0
	for child in town.get_children():
		if child is OmniLight3D and (child as OmniLight3D).visible and (child as OmniLight3D).light_energy > 0.01:
			count += 1
	return count
