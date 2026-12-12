extends SceneTree
# Headless probe for the camera's arm in GM flight (scripts/player.gd). Flight
# moves the body every rendered frame, and the physics space learns a body's
# new place only at its next step, so the body's own capsule trails it by a
# step of travel. The arm's cast used to meet that capsule from about 42 m/s
# up and pull the camera in to the head on a third of the frames or more: the
# jitter and the flickering model a GM saw at 50 m/s and above (2026-12-01).
# The arm now excludes the body it rides.
#
# The probe flies a GM's body level, 200 m over an empty floor with nothing
# else in the space, at each flight speed and two camera pitches, and reads the
# camera's distance from its pivot on every rendered frame: it must be the
# arm's full length on every one. Then the other half: a wall behind a
# standing body still pulls the camera in, so the arm has not gone blind.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_flight_camera_arm.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
# The camera counts as pulled in when it is this much short of the arm.
const SHORT_BY := 0.05
const RUN_UP_SECS := 1.0
const MEASURED_SECS := 1.0

var _fails: int = 0
# Frame time as the nodes are given it, summed (flight moves on frame deltas).
var _clock: float = 0.0

func _process(delta: float) -> bool:
	_clock += delta
	return false

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var net = root.get_node("/root/Net")
	net._player_id = 7
	net._move_sequence = 0
	net._state = net.State.CONNECTED_APP

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)

	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player._on_world_position(7, Vector3.ZERO, Vector3.ZERO, 0.0, 0)
	net.set_is_gm(true)
	var arm: float = player.spring_arm.spring_length

	for pitch_deg in [0.0, -20.0]:
		for run in [[25.0, false], [50.0, false], [100.0, false], [100.0, true]]:
			var r := await _fly(player, run[0], run[1], deg_to_rad(pitch_deg))
			_check(r[0] > 0 and r[1] == 0,
				"%3.0f m/s%s, camera pitch %3.0f: the camera keeps its %.1f m on all %d frames (pulled in on %d, nearest %.2f m)" % [
					run[0], " with the boost" if run[1] else "", pitch_deg, arm, r[0], r[1], r[2]])

	# The arm still feels what is really there: a wall close behind a standing
	# body pulls the camera in.
	# (A Teleport is how the server puts a body somewhere: it ends the flight
	# and aims the walking reconciler at the new place too.)
	net._on_teleport(Vector3(0.0, 0.0, 500.0))
	for i in 4:
		await physics_frame
	player._cam_pitch = 0.0
	player._cam_yaw = 0.0
	player._apply_camera_pivot()
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 6.0, 0.5)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	root.add_child(wall)
	# The camera rides 3 m behind the body, along +Z; the wall stands halfway.
	wall.global_position = player.global_position + Vector3(0.0, 1.5, 1.5)
	for i in 4:
		await physics_frame
	await process_frame
	var behind: float = player.camera.global_position.distance_to(player.spring_arm.global_position)
	_check(behind < arm - 1.0,
		"a wall 1.5 m behind a standing body still pulls the camera in (%.2f m of %.1f)" % [behind, arm])

	quit(1 if _fails > 0 else 0)

# Fly level; returns [frames measured, frames with the camera pulled in, the nearest it came].
func _fly(player: CharacterBody3D, speed: float, boost: bool, pitch: float) -> Array:
	player.stop_flight()
	player.global_position = Vector3.ZERO
	player._cam_pitch = pitch
	player._cam_yaw = 0.0
	player._apply_camera_pivot()
	player.start_flight(speed)
	player.global_position = Vector3(0.0, 200.0, 0.0)
	await physics_frame
	await physics_frame
	await process_frame
	Input.action_press("move_forward")
	if boost:
		Input.action_press("fly_boost")
	var from := _clock
	while _clock - from < RUN_UP_SECS:
		await process_frame
	var frames := 0
	var short := 0
	var nearest := 1e9
	from = _clock
	while _clock - from < MEASURED_SECS:
		await process_frame
		var d: float = player.camera.global_position.distance_to(player.spring_arm.global_position)
		frames += 1
		if d < player.spring_arm.spring_length - SHORT_BY:
			short += 1
		nearest = minf(nearest, d)
	Input.action_release("move_forward")
	Input.action_release("fly_boost")
	player.stop_flight()
	return [frames, short, nearest]
