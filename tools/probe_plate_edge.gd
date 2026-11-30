extends SceneTree
# Headless probe for the body's half of the plate's edge. The server holds a
# body that stands on the plate (the terrain mesh's extent) to it: a step or a
# fall that would carry it past the mesh ends at the mesh's edge
# (world/terrain.rs `hold_to_plate`). The real player body, on a small raised
# ground with the floor past it, must do the same: run at the edge and stand
# there on the mesh, slide along it at an angle, and come down on it from the
# air. A body that begins off the plate is left alone (the edge holds from the
# inside only). Before the hold, only a flier was kept on the plate: on foot
# the body ran off the mesh and dropped to the floor (on the zone's own ground,
# from the edge mountains' whole height: a GM's did, 2026-11-30).
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_plate_edge.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const TERRAIN_SCRIPT := "res://scripts/terrain_mesh.gd"
# The ground: 4 x 4 cells of 5 m at the origin, so the plate runs from -10 to
# 10 both ways, flat at SHELF over a floor at 0.
const EDGE := 10.0
const SHELF := 6.0
const STAND_TOLERANCE := 0.1

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _ground() -> void:
	var t: Node3D = load(TERRAIN_SCRIPT).new()
	t.grid_size = 4
	t.cell_size = 5.0
	var h := PackedFloat32Array()
	h.resize(25)
	h.fill(SHELF)
	t.heights = h
	root.add_child(t)
	# The scene's Floor: an endless plane at 0 under everything.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)


# A body at `at`, heading along (heading.x, heading.y) in x and z, with nothing
# standing on the ground (the zone's own obstacle data has the town here).
func _body(at: Vector3, heading: Vector2) -> CharacterBody3D:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player.global_position = at
	# The body runs along its own -z.
	player.rotation.y = atan2(-heading.x, -heading.y)
	player._obstacles = ZoneObstacles.from_bytes(ZoneObstacles.encode_file(0, PackedFloat32Array()))
	return player


func _run() -> void:
	_ground()
	await _wait_physics(5)

	# 1. On foot: three seconds east from 2 m inside the edge.
	var runner := _body(Vector3(EDGE - 2.0, SHELF + 0.05, 0.0), Vector2(1.0, 0.0))
	await _wait_physics(10)
	_check(absf(runner.global_position.y - SHELF) < STAND_TOLERANCE,
		"the body stands on the raised ground (y %.2f)" % runner.global_position.y)
	runner._autorun = true
	var furthest := -INF
	var lowest := INF
	for _i in 180:
		await physics_frame
		furthest = maxf(furthest, runner.global_position.x)
		lowest = minf(lowest, runner.global_position.y)
	var rest := runner.global_position
	_check(furthest <= EDGE + 0.001,
		"the body never passes the plate's edge (furthest x %.3f, the edge is at %.1f)" % [furthest, EDGE])
	_check(absf(rest.x - EDGE) < 0.01,
		"it stops at the edge (x %.3f)" % rest.x)
	_check(lowest > SHELF - STAND_TOLERANCE and absf(rest.y - SHELF) < STAND_TOLERANCE,
		"and stands there on the mesh, never dropping toward the floor (lowest y %.2f)" % lowest)

	# 2. At an angle the part of the run along the edge is still taken.
	var north_east := Vector2(1.0, 1.0).normalized()
	runner.rotation.y = atan2(-north_east.x, -north_east.y)
	await _wait_physics(60)
	_check(runner.global_position.z > 2.0 and absf(runner.global_position.x - EDGE) < 0.01,
		"turned half along the edge it slides along it (x %.3f, z %.2f)" % [runner.global_position.x, runner.global_position.z])
	_check(absf(runner.global_position.y - SHELF) < STAND_TOLERANCE,
		"still on the mesh (y %.2f)" % runner.global_position.y)
	runner._autorun = false
	runner.queue_free()

	# 3. In the air: dropped from 14 m up, half a metre inside the edge, still
	# running east. It comes down at the edge, on the mesh.
	var faller := _body(Vector3(EDGE - 0.5, SHELF + 14.0, -4.0), Vector2(1.0, 0.0))
	faller._autorun = true
	furthest = -INF
	for _i in 180:
		await physics_frame
		furthest = maxf(furthest, faller.global_position.x)
	_check(furthest <= EDGE + 0.001,
		"a falling body never passes the edge either (furthest x %.3f)" % furthest)
	_check(absf(faller.global_position.y - SHELF) < STAND_TOLERANCE and faller.is_on_floor(),
		"it lands on the mesh at the edge (y %.2f)" % faller.global_position.y)
	faller._autorun = false
	faller.queue_free()

	# 4. The edge holds from the inside only: a body on the floor past the mesh
	# runs on outward as it always did, and is never moved onto the plate.
	var outsider := _body(Vector3(EDGE + 4.0, 0.05, 4.0), Vector2(1.0, 0.0))
	await _wait_physics(10)
	outsider._autorun = true
	await _wait_physics(60)
	_check(outsider.global_position.x > EDGE + 8.0 and absf(outsider.global_position.y) < STAND_TOLERANCE,
		"a body off the plate walks as it always did (x %.2f)" % outsider.global_position.x)
	outsider._autorun = false
	outsider.queue_free()

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
