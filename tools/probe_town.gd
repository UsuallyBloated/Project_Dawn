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
#             thin walls and its roof (zone_camera_blockers.gd).
#   READ      the notice board and the four signposts are there to click, and
#             each has its text (data/dialogue_definitions.gd).
#   NIGHT     the lamps are lit by night and dark by day; the fires burn
#             through both.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/probe_town.gd
#
# Exit code 1 on any FAIL, 2 when the scene or the obstacle file cannot be
# loaded, 0 otherwise.

const WORLD_SCENE := "res://scenes/world.tscn"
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
			# The obstacle rule works in the world's x and z.
			if not obstacles.is_free(ZoneLayout.to_world_xz(Vector2(next) * STEP), ZoneObstacles.BODY_RADIUS):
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
		_check(obstacles.is_free(ZoneLayout.to_world_xz(spot), ZoneObstacles.BODY_RADIUS), "PEOPLE %s stands on free ground" % person)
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
	var eye := ZoneLayout.to_world(Vector2(-10.6, -12.0), 1.6)
	var up := _ray(space, eye, eye + Vector3.UP * 12.0)
	_check(not up.is_empty() and up["position"].y > 4.0 and up["position"].y < 8.5, "CAMERA the inn's roof stops the camera above the common room (%s)" % ("at %.1f m up" % up["position"].y if not up.is_empty() else "nothing hit"))
	var north := _ray(space, eye, ZoneLayout.to_world(Vector2(-10.6, -6.0), 1.6))
	var wall_z := -10.0
	_check(not north.is_empty() and absf(ZoneLayout.to_map(north["position"]).y - wall_z) < 0.1, "CAMERA the inn's front wall stops the camera at its inside face (%s)" % ("at z %.2f" % ZoneLayout.to_map(north["position"]).y if not north.is_empty() else "nothing hit"))
	# Out in the square nothing is overhead.
	var open := ZoneLayout.to_world(Vector2(0, 0), 1.6)
	_check(_ray(space, open, open + Vector3.UP * 30.0).is_empty(), "CAMERA nothing is over the square")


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
