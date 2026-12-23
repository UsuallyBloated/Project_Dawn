extends SceneTree
# Headless probe for the doors (scripts/zone/zone_doors.gd, door_leaf.gd,
# autoloads/targeting.gd `_use_door`; docs/design/interiors_and_doors.md).
# In a yard of its own, one wall with a single door and one with a pair:
#   * every declared door is hung on the obstacle door it stands in, and one
#     that stands in none is reported, not hung;
#   * the server's word stands them all on entering the world, and a door's
#     change swings its leaves over a moment, a pair apart;
#   * this client's body stops at the shut leaf and walks through the open one;
#   * a shut leaf stops the camera and an open one does not;
#   * a right click on a leaf asks the server for the other way it can stand,
#     says so itself when the door is too far off, and is on nothing with a
#     wall before it.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_doors.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const WALL := 7
const DOOR := 15

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _box(flags: int, x0: float, x1: float, z0: float, z1: float, base: float, top: float) -> PackedFloat32Array:
	return ZoneObstacles.encode_prism(flags, base, top, 1.0, PackedVector2Array([
		Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]))


# Two walls across the way east: at x 5 with a door 1.1 m wide about z 0, and
# at x 12 with a pair 2 m wide. Lintels over both, 2.3 m up.
func _yard() -> ZoneObstacles:
	var floats := PackedFloat32Array()
	var count := 0
	for wall in [[5.0, 0.55], [12.0, 1.0]]:
		var x: float = wall[0]
		var half: float = wall[1]
		for prism in [
				_box(WALL, x - 0.15, x + 0.15, -8.0, -half, 0.0, 3.0),
				_box(WALL, x - 0.15, x + 0.15, half, 8.0, 0.0, 3.0),
				_box(WALL, x - 0.15, x + 0.15, -half, half, 2.3, 3.0),
				_box(DOOR, x - 0.15, x + 0.15, -half, half, 0.0, 2.3)]:
			floats.append_array(prism)
			count += 1
	return ZoneObstacles.from_bytes(ZoneObstacles.encode_file(count, floats))


func _declared() -> Array:
	return [
		{"at": [5.0, 0.0, 0.0], "leaves": [
			{"model": "plank", "size": [1.1, 2.3, 0.07], "yaw": -PI * 0.5, "turn": 1.6, "hinge": [5.0, 0.0, -0.55]}]},
		{"at": [12.0, 0.0, 0.0], "leaves": [
			{"model": "plank", "size": [1.0, 2.3, 0.07], "yaw": -PI * 0.5, "turn": 1.6, "hinge": [12.0, 0.0, -1.0]},
			{"model": "plank", "size": [1.0, 2.3, 0.07], "yaw": PI * 0.5, "turn": -1.6, "hinge": [12.0, 0.0, 1.0]}]},
		{"at": [30.0, 0.0, 0.0], "leaves": []},
	]


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


# Runs east until x passes `until` or `frames` go by.
func _run_east(body: CharacterBody3D, until: float, frames: int) -> void:
	body._autorun = true
	for _i in frames:
		await physics_frame
		if body.global_position.x >= until:
			break
	body._autorun = false


# Whether the camera's own layer is met between two points.
func _camera_met(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, ZoneCameraBlockers.LAYER)
	return not root.world_3d.direct_space_state.intersect_ray(ray).is_empty()


func _run() -> void:
	var net: Node = root.get_node("Net")
	var targeting: Node = root.get_node("Targeting")
	var combat_log: Node = root.get_node("CombatLog")
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)

	var yard := _yard()
	_check(yard.door_count() == 2, "the yard has two doors (%d)" % yard.door_count())
	# The server spoke before the zone was built: the pair stands open.
	net._on_door_states(PackedInt32Array([1]))
	var doors: Node3D = load("res://scripts/zone/zone_doors.gd").new()
	root.add_child(doors)
	# The zone's own doors, if the town has any, are not this probe's.
	for leaf in doors.get_children():
		leaf.free()
	doors._leaves.clear()
	doors._obstacles = yard
	var lost: Array = doors.hang(_declared(), yard, {})
	_check(lost.size() == 1 and doors.leaves_of(0).size() == 1 and doors.leaves_of(1).size() == 2,
		"each door is hung on its own leaf in the obstacles, and the one with none is reported")
	doors._on_door_states()
	await _wait_physics(2)
	var single = doors.leaves_of(0)[0]
	var pair: Array = doors.leaves_of(1)
	_check(not single.is_open and pair[0].is_open and pair[1].is_open and yard.is_open(1) and not yard.is_open(0),
		"on entering the world each door stands as the server says")
	_check(pair[0].openness() == 1.0 and single.openness() == 0.0, "with no swing seen")
	var tips: Array = pair.map(func(l): return l.global_transform * Vector3(1.0, 0.0, 0.0))
	_check(tips[0].distance_to(Vector3(13.0, 0.0, -1.0)) < 0.1 and tips[1].distance_to(Vector3(13.0, 0.0, 1.0)) < 0.1,
		"a pair's leaves stand apart, both on one side (%s, %s)" % tips)

	# The camera and the shut leaf.
	_check(_camera_met(Vector3(3.0, 1.5, 0.0), Vector3(7.0, 1.5, 0.0)), "a shut door stops the camera")
	_check(not _camera_met(Vector3(10.0, 1.5, 0.0), Vector3(14.0, 1.5, 0.0)), "an open one lets it through")

	# A body at the shut door, and through it once the server opens it.
	var body: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(body)
	body.global_position = Vector3(2.0, 0.05, 0.0)
	body.rotation.y = -PI * 0.5
	body._obstacles = yard
	await _wait_physics(10)
	await _run_east(body, 6.0, 90)
	_check(absf(body.global_position.x - (4.85 - ZoneObstacles.BODY_RADIUS)) < 0.02,
		"a shut door stops the body at its face (x %.3f)" % body.global_position.x)
	net._on_door_state(0, true)
	_check(yard.is_open(0), "the server's word opens it")
	await _wait_physics(8)
	_check(single.openness() > 0.02 and single.openness() < 0.98, "the leaf is seen swinging (%.2f)" % single.openness())
	await _wait_physics(40)
	_check(single.openness() == 1.0, "and comes to rest open")
	await _run_east(body, 7.0, 90)
	_check(body.global_position.x >= 7.0 and absf(body.global_position.z) < 0.05,
		"the body walks straight through the open door (x %.2f, z %.3f)" % [body.global_position.x, body.global_position.z])
	net._on_door_state(0, false)
	await _wait_physics(40)
	_check(single.openness() == 0.0 and not yard.is_open(0), "the server's word shuts it again")
	_check(_camera_met(Vector3(3.0, 1.5, 0.0), Vector3(7.0, 1.5, 0.0)), "and the camera stops at it once more")

	# The click. Net is not connected here, so nothing is sent; what is held is
	# which clicks are answered and with what.
	var space := root.world_3d.direct_space_state
	var said: Array = []
	combat_log.line_added.connect(func(line, _a = null, _b = null, _c = null): said.append(str(line)))
	var eye := Vector3(1.0, 1.8, 0.0)
	var on_leaf := Vector3(4.9, 1.2, 0.2)
	_check(targeting._use_door(single, Vector3(3.0, 0.0, 0.0), space, eye, on_leaf) and said.is_empty(),
		"a click on the leaf from beside it is taken")
	_check(targeting._use_door(single, Vector3(-3.0, 0.0, 0.0), space, eye, on_leaf)
			and said.size() == 1 and "too far away" in said[0],
		"from too far off it says so (%s)" % [said])
	_check(targeting._use_door(single, Vector3(5.0, 3.1, 0.5), space, eye, on_leaf) and said.size() == 2,
		"and from the floor above")
	var wall := StaticBody3D.new()
	wall.collision_layer = ZoneCameraBlockers.LAYER
	var wall_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.3, 4.0, 6.0)
	wall_shape.shape = slab
	wall.add_child(wall_shape)
	wall.position = Vector3(2.5, 2.0, 0.0)
	root.add_child(wall)
	await _wait_physics(2)
	_check(not targeting._use_door(single, Vector3(3.0, 0.0, 0.0), space, eye, on_leaf) and said.size() == 2,
		"with a wall before it the click is on nothing")

	# A real click, through the camera, with the player's own body in the way.
	wall.queue_free()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.4, 0.0), Vector3(5.0, 1.2, 0.0))
	camera.make_current()
	body.global_position = Vector3(3.0, 0.02, 0.0)
	body.velocity = Vector3.ZERO
	await _wait_physics(3)
	var was = targeting._camera
	targeting._camera = camera
	said.clear()
	var hit: bool = targeting.interact_at(camera.unproject_position(Vector3(4.9, 1.2, 0.0)))
	_check(hit and said.is_empty(), "a right click on the door is taken past the player's own body")
	body.global_position = Vector3(0.5, 0.02, 0.0)
	await _wait_physics(3)
	hit = targeting.interact_at(camera.unproject_position(Vector3(4.9, 1.2, 0.0)))
	_check(hit and said.size() == 1, "and answered from too far off (%s)" % [said])
	targeting._camera = was

	print("doors probe: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)
