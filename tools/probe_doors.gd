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
#   * a right click on a leaf asks the server for the other way it can stand, or
#     says itself that the door is too far off;
#   * a door behind a wall is not there for a right click, and no door is for a
#     left one.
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


func _slab(size: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	return shape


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

	# The clicks, made through a camera as a player makes them. Net is not
	# connected here, so what the server is asked is read off `door_requested`.
	var said: Array = []
	combat_log.line_added.connect(func(line, _a = null, _b = null, _c = null): said.append(str(line)))
	var asked: Array = []
	targeting.door_requested.connect(func(door: int, open: bool): asked.append([door, open]))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.4, 0.0), Vector3(5.0, 1.2, 0.0))
	camera.make_current()
	targeting._camera = camera
	var on_shut := camera.unproject_position(Vector3(4.9, 1.2, 0.0))
	body.velocity = Vector3.ZERO
	body.global_position = Vector3(3.0, 0.02, 0.0)
	await _wait_physics(3)
	_check(targeting.interact_at(on_shut) and asked == [[0, true]] and said.is_empty(),
		"a right click on a shut door asks it open, past the player's own body (%s)" % [asked])
	net._on_door_state(0, true)
	await _wait_physics(40)
	var on_open := camera.unproject_position(single.global_transform * Vector3(0.6, 1.2, 0.0))
	_check(targeting.interact_at(on_open) and asked == [[0, true], [0, false]],
		"one on an open leaf, where it hangs, asks it shut (%s)" % [asked])
	_check(not targeting.interact_at(on_shut), "and where it stood shut there is nothing to click")
	net._on_door_state(0, false)
	await _wait_physics(40)
	asked.clear()
	body.global_position = Vector3(0.5, 0.02, 0.0)
	_check(targeting.interact_at(on_shut) and said.size() == 1 and "too far away" in said[0],
		"from too far off it says so (%s)" % [said])
	body.global_position = Vector3(5.0, 3.1, 0.5)
	_check(targeting.interact_at(on_shut) and said.size() == 2 and asked.is_empty(),
		"and from the floor above, and asks nothing")

	# From a seat or a deck a door is not worked: nothing is asked, and the line
	# is the server's own for anyone aboard (`handlers.rs::ABOARD_REFUSAL`).
	var vehicles: Node = root.get_node("RemoteVehicleManager")
	var me: int = net.get_player_id()
	body.global_position = Vector3(3.0, 0.02, 0.0)
	await _wait_physics(3)
	vehicles._set_aboard(me, 4_000_000_001, 1)
	_check(targeting.interact_at(on_shut) and asked.is_empty() and said.size() == 3
			and said[2] == root.get_node("Combat").ABOARD_LINE,
		"from aboard a vehicle a click on a door asks nothing and says why (%s)" % [said])
	vehicles._set_aboard(me, 0, 0)
	_check(targeting.interact_at(on_shut) and asked == [[0, true]] and said.size() == 3,
		"and on foot again it asks (%s)" % [asked])
	asked.clear()

	# Somebody seven metres off, behind the door: who a click is on.
	var combat: Node = root.get_node("Combat")
	var body_script = load("res://scripts/remote_entity.gd")
	var other := StaticBody3D.new()
	other.collision_layer = body_script.CLICK_LAYER
	other.add_to_group("dialogue_npcs")
	other.add_child(_slab(Vector3(1.0, 2.0, 1.0)))
	other.position = Vector3(10.0, 1.0, 0.0)
	root.add_child(other)
	body.global_position = Vector3(3.0, 0.02, 1.5)
	await _wait_physics(3)
	_check(targeting.interact_at(on_shut) and asked == [[0, true]] and combat.current_target == null,
		"a right click on a door in plain view is on the door, not on who stands behind it")
	var wall := StaticBody3D.new()
	wall.collision_layer = ZoneCameraBlockers.LAYER
	wall.add_child(_slab(Vector3(0.3, 4.0, 6.0)))
	wall.position = Vector3(2.5, 2.0, 0.0)
	root.add_child(wall)
	await _wait_physics(2)
	_check(targeting.interact_at(on_shut) and asked.size() == 1 and combat.current_target == other,
		"with a wall before it the door is not there for the click, which goes on past it")
	# A left click targets, and a door is no target: seen or hidden, the click is
	# on whatever lies past it.
	combat.set_target(null)
	targeting.click_target(on_shut)
	_check(combat.current_target == other and asked.size() == 1, "a left click goes past a hidden door")
	other.free()
	await _wait_physics(2)
	var marked := Node3D.new()
	root.add_child(marked)
	combat.set_target(marked)
	targeting.click_target(on_shut)
	_check(combat.current_target == null, "and with nobody past it lets the target go")
	wall.free()
	var inventory: Node = root.get_node("Inventory")
	var prompt = load("res://scenes/modal_prompt.tscn").instantiate()
	root.add_child(prompt)
	await _wait_physics(2)
	inventory.cursor_slot = {"item": load("res://data/loot/items/bread_loaf.tres"), "count": 1}
	targeting.click_target(on_shut)
	_check(prompt.is_asking() and asked.size() == 1, "with something in hand it asks to drop it, door or no door")
	prompt.withdraw()
	inventory.cursor_slot = null
	targeting._camera = null

	print("doors probe: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)
