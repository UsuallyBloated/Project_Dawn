extends SceneTree
# Headless probe for the player's own body on a stair (scripts/player.gd
# `_deck_step`, `_watch_level`; scripts/step_ease.gd). The town's houses are
# climbed on flights of treads the server steps a body up and down one at a time
# (world/terrain.rs `footing`, world/fall.rs `max_drop`). The body here must do
# the same: up a flight at a run and down it again with its feet on a tread in
# every frame, down onto the ground at its foot with no fall, and off a floor's
# edge into one. What is drawn, the body and the camera, must ride the flight as
# a ramp: never a tread's jump in a frame, never far from the feet, and on them
# again once it stands. And a body the server has on another floor of a house
# comes to that floor within half a second. One that jumps on a flight between
# two walls comes down on a tread of it, whichever way it was going. Exits 1 on
# any miss. Run:
#   godot --headless --path . -s tools/probe_stairs.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const STAND := 7
# A house's flight (tools/blender/stair_kit.py): RISER at most and GOING.
const TREADS := 17
const RISE := 2.98 / 18.0
const GOING := 0.205
const LAP := 0.03
const FOOT := 4.0
const FLOOR_Y := 2.98
const EDGE := 14.0
# Half the width of a narrow flight, wall to wall (the town's are 0.9 m and up).
const HALF := 0.45

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _box(x0: float, x1: float, base: float, top: float) -> PackedFloat32Array:
	return ZoneObstacles.encode_prism(STAND, base, top, 1.0, PackedVector2Array([
		Vector2(x0, -3.0), Vector2(x1, -3.0), Vector2(x1, 3.0), Vector2(x0, 3.0)]))


# A flight up to the east and the floor it reaches, which ends at EDGE; between
# two walls HALF from its middle line, if it is a narrow one.
func _house(narrow := false) -> ZoneObstacles:
	var floats := PackedFloat32Array()
	for i in TREADS:
		floats.append_array(_box(FOOT + i * GOING, FOOT + (i + 1) * GOING + LAP, -1.0, (i + 1) * RISE))
	floats.append_array(_box(FOOT + TREADS * GOING, EDGE, FLOOR_Y - 0.22, FLOOR_Y))
	if not narrow:
		return ZoneObstacles.from_bytes(ZoneObstacles.encode_file(TREADS + 1, floats))
	for z in [-HALF - 0.3, HALF]:
		floats.append_array(ZoneObstacles.encode_prism(STAND, -1.0, FLOOR_Y + 3.0, 1.0, PackedVector2Array([
			Vector2(-1.0, z), Vector2(EDGE, z), Vector2(EDGE, z + 0.3), Vector2(-1.0, z + 0.3)])))
	return ZoneObstacles.from_bytes(ZoneObstacles.encode_file(TREADS + 3, floats))


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _body_at(at: Vector3, yaw: float, house: ZoneObstacles) -> CharacterBody3D:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player.global_position = at
	player.rotation.y = yaw
	player._obstacles = house
	return player


# What a run along the flight looked like, frame by frame.
class Run:
	var frames := 0
	var off_tread := 0.0      # the most the feet were over what is under them
	var in_air := 0           # frames with no footing
	var jump := 0.0           # the most the picture moved up or down in a frame
	var camera_jump := 0.0
	var apart := 0.0          # the most the picture was from the feet
	var ended := Vector3.ZERO


# Runs the way it faces until `done` says so or `limit` frames go by.
func _run_until(body: CharacterBody3D, house: ZoneObstacles, limit: int, done: Callable) -> Run:
	var run := Run.new()
	var visual: Node3D = body.get_node("Visual")
	var pivot: Node3D = body.get_node("CameraPivot")
	var base: float = visual.position.y - body._step_lag
	var drawn := visual.global_position.y
	var looked := pivot.global_position.y
	body._autorun = true
	for _i in limit:
		await physics_frame
		run.frames += 1
		var p := body.global_position
		var under := house.stand_top(Vector2(p.x, p.z), p.y + 0.01)
		var footing := maxf(0.0, 0.0 if is_nan(under) else under)
		run.off_tread = maxf(run.off_tread, p.y - footing)
		if not (body._on_deck or body._settling or body.is_on_floor()):
			run.in_air += 1
		run.jump = maxf(run.jump, absf(visual.global_position.y - drawn))
		run.camera_jump = maxf(run.camera_jump, absf(pivot.global_position.y - looked))
		run.apart = maxf(run.apart, absf(visual.global_position.y - p.y - base))
		drawn = visual.global_position.y
		looked = pivot.global_position.y
		if done.call(p):
			break
	body._autorun = false
	run.ended = body.global_position
	return run


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var house := _house()
	await _wait_physics(5)
	# A run up a ramp of the stair's own slope moves the picture this much a frame.
	var ramp := 5.0 * StepEase.SLOPE / Engine.physics_ticks_per_second + 0.002

	# Up at a run.
	var body := _body_at(Vector3(2.0, 0.05, 0.0), -PI * 0.5, house)
	await _wait_physics(20)
	var up: Run = await _run_until(body, house, 240, func(p: Vector3) -> bool: return p.x >= 8.0)
	_check(absf(up.ended.y - FLOOR_Y) < 0.01 and up.ended.x >= 8.0, "a body runs up a flight to the floor over it (x %.2f, y %.2f, %d frames)" % [up.ended.x, up.ended.y, up.frames])
	_check(up.in_air == 0 and up.off_tread < 0.021, "with its feet on a tread in every frame (%d frames without, %.3f m over)" % [up.in_air, up.off_tread])
	_check(up.jump <= ramp and up.camera_jump <= ramp, "drawn going up a ramp, not jumping treads (%.3f m a frame, the camera %.3f, a tread %.3f)" % [up.jump, up.camera_jump, RISE])
	_check(up.apart <= RISE + 0.03, "and never far from its feet (%.3f m)" % up.apart)
	await _wait_physics(30)
	_check(is_zero_approx(body._step_lag), "standing, it is drawn on its feet again")
	body.queue_free()
	await _wait_physics(2)

	# Down again.
	var back := _body_at(Vector3(9.0, FLOOR_Y, 0.0), PI * 0.5, house)
	back._on_deck = true
	await _wait_physics(10)
	_check(absf(back.global_position.y - FLOOR_Y) < 0.01, "a body stands on the floor above (y %.2f)" % back.global_position.y)
	var down: Run = await _run_until(back, house, 240, func(p: Vector3) -> bool: return p.x <= 3.0)
	_check(absf(down.ended.y) < 0.03 and down.ended.x <= 3.0, "and runs down the flight to the ground (x %.2f, y %.2f, %d frames)" % [down.ended.x, down.ended.y, down.frames])
	_check(down.in_air == 0 and down.off_tread < 0.021, "keeping its feet on the treads (%d frames without, %.3f m over)" % [down.in_air, down.off_tread])
	_check(down.jump <= ramp and down.camera_jump <= ramp, "drawn going down a ramp (%.3f m a frame, the camera %.3f)" % [down.jump, down.camera_jump])
	await _wait_physics(10)
	_check(back.is_on_floor() and not back._on_deck and not back._settling, "and its collider has the ground at the foot of it")
	back.queue_free()
	await _wait_physics(2)

	# Off the floor's edge: too far down to step, so it falls.
	var faller := _body_at(Vector3(12.0, FLOOR_Y, 0.0), -PI * 0.5, house)
	faller._on_deck = true
	await _wait_physics(5)
	var off: Run = await _run_until(faller, house, 240, func(p: Vector3) -> bool: return p.x > EDGE and p.y < 0.05)
	_check(off.in_air > 20, "off the floor's edge it falls, and is not set down (%d frames in the air)" % off.in_air)
	faller.queue_free()
	await _wait_physics(2)

	# The server has it on the ground under the floor it stands on here.
	var lost := _body_at(Vector3(10.0, FLOOR_Y, 0.0), 0.0, house)
	lost._on_deck = true
	await _wait_physics(10)
	var id: int = root.get_node("Net").get_player_id()
	lost._received_first_pos = true
	lost._server_pos_target = lost.global_position
	var seq := 100
	for i in 4:
		lost._on_world_position(id, Vector3(10.0, 0.0, 0.0), Vector3.ZERO, 0.0, seq + i)
		await _wait_physics(3)
	_check(absf(lost.global_position.y - FLOOR_Y) < 0.01, "a moment's difference moves nobody to another floor (y %.2f)" % lost.global_position.y)
	for i in 4:
		lost._on_world_position(id, Vector3(10.0, 0.0, 0.0), Vector3.ZERO, 0.0, seq + 10 + i)
		await _wait_physics(3)
	_check(absf(lost.global_position.y) < 0.05, "one that lasts puts it on the server's floor (y %.2f)" % lost.global_position.y)
	for i in 8:
		lost._on_world_position(id, Vector3(10.0, FLOOR_Y, 0.0), Vector3.ZERO, 0.0, seq + 20 + i)
		await _wait_physics(3)
	_check(absf(lost.global_position.y - FLOOR_Y) < 0.01 and lost._on_deck, "and up to it, standing on its boards (y %.2f)" % lost.global_position.y)
	# A jump on the server is no other floor.
	for i in 12:
		lost._on_world_position(id, Vector3(10.0, FLOOR_Y + 0.9 + 0.1 * (i % 3), 0.0), Vector3.ZERO, 0.0, seq + 40 + i)
		await _wait_physics(3)
	_check(absf(lost.global_position.y - FLOOR_Y) < 0.01, "a height that is on its way up or down is left alone (y %.2f)" % lost.global_position.y)

	lost.queue_free()
	await _wait_physics(2)

	# Jumps on a flight between two walls, eight ways from three treads. The
	# treads beside a body are walls to it once its feet are more than a step
	# under them; it must come down on one and never through a wall.
	var narrow := _house(true)
	var bad: Array[String] = []
	var most := 0.0
	for tread in [3, 8, 13]:
		for way in 8:
			var at := Vector3(FOOT + (tread + 0.5) * GOING, (tread + 1) * RISE, 0.0)
			var jumper := _body_at(at, TAU * way / 8.0, narrow)
			jumper._on_deck = true
			await _wait_physics(3)
			jumper._autorun = true
			Input.action_press("jump")
			await physics_frame
			Input.action_release("jump")
			var last := jumper.global_position
			var landed := false
			for i in 120:
				await physics_frame
				most = maxf(most, Vector2(jumper.global_position.x - last.x, jumper.global_position.z - last.z).length())
				last = jumper.global_position
				landed = i > 6 and (jumper._on_deck or jumper.is_on_floor())
				if landed or absf(last.z) > HALF - ZoneObstacles.BODY_RADIUS + 0.01:
					break
			jumper._autorun = false
			if not landed or absf(last.z) > HALF - ZoneObstacles.BODY_RADIUS + 0.01:
				bad.append("tread %d way %d to %s" % [tread, way, last])
			jumper.queue_free()
			await _wait_physics(2)
	_check(bad.is_empty(), "a jump on a flight between two walls comes down on it, eight ways from three treads (%s)" % ", ".join(bad))
	_check(most < 0.3, "and no frame of it carries the body further than a run and a push (%.3f m)" % most)

	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
