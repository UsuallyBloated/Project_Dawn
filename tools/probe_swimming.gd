extends SceneTree
# Headless probe for the body's half of swimming (docs/design/water_and_swimming.md,
# slice 1; scripts/player.gd). The server carries a body in swimming-depth
# water between the bed and the floating height (world/water.rs); the real
# player body must predict the same: wade the shallows on the bed, float where
# the water is deeper than its draft, at a swimmer's speed; dive where the
# camera looks and rise on the jump key, never under the bed and never above
# the floating height; be held in the water by a face; walk out up a bank; and
# sit afloat, holding its place and depth (2026-12-17).
#
# And the glide (scripts/swim_glide.gd): the body gathers way and drifts to a
# stop, keeps the way it ran in with, dives on the down key with the camera
# level, and sends Moves a server swimming each one for a tick ends up beside.
#
# The ground is a small lake of the probe's own, set where the zone's Scar Tarn
# is (the body reads the water from ZoneLayout.WATERS, so the probe's ground
# sits under that water's level). Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_swimming.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const TERRAIN_SCRIPT := "res://scripts/terrain_mesh.gd"
# The lake's profile west to east, one height per 2 m, the same along z: dry
# ground 2 m over the water, a bank, a bed 6 m under it, and a face at the
# east rising 12 m in one cell. Heights are relative to the water's level.
const PROFILE := [2.0, 2.0, 2.0, 2.0, 1.5, 0.5, -1.0, -3.0, -4.5, -6.0, -6.0,
	-6.0, -6.0, -6.0, -6.0, -6.0, -6.0, 6.0, 6.0, 6.0, 6.0]
const CELL := 2.0

var _fails: int = 0
var _level: float = 0.0
var _centre := Vector3.ZERO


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


# The probe's lake, centred on the zone's first water.
func _ground() -> Node3D:
	var water: Dictionary = ZoneLayout.WATERS[0]
	_level = water["level"]
	_centre = ZoneLayout.to_world(water["center"], 0.0)
	var t: Node3D = load(TERRAIN_SCRIPT).new()
	t.grid_size = PROFILE.size() - 1
	t.cell_size = CELL
	var h := PackedFloat32Array()
	for _z in PROFILE.size():
		for v in PROFILE:
			h.append(_level + float(v))
	t.heights = h
	root.add_child(t)
	t.global_position = _centre
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	return t


# The lake's own x (metres east of its middle) of a body.
func _x(body: Node3D) -> float:
	return body.global_position.x - _centre.x


func _body(local_x: float, ground_rel: float) -> CharacterBody3D:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player.global_position = Vector3(_centre.x + local_x, _level + ground_rel + 0.05, _centre.z)
	# Facing east: the body runs along its own -z.
	player.rotation.y = atan2(-1.0, 0.0)
	player._obstacles = ZoneObstacles.from_bytes(ZoneObstacles.encode_file(0, PackedFloat32Array()))
	return player


func _run() -> void:
	var terrain := _ground()
	await _wait_physics(5)
	var draft: float = (load(PLAYER_SCENE).instantiate().get_script() as GDScript).get_script_constant_map()["FLOAT_DRAFT"]
	var share: float = UtilitySkillDefinitions.SWIM_SPEED_SHARE
	var floating := _level - draft

	var swimmer := _body(-18.0, 2.0)
	await _wait_physics(10)
	_check(not swimmer.is_swimming and absf(swimmer.global_position.y - (_level + 2.0)) < 0.1,
		"on dry ground the body stands and is not swimming (y %.2f)" % swimmer.global_position.y)

	# East down the bank. In the shallows it walks the bed.
	swimmer._autorun = true
	var run_speed := 0.0
	var waded := false
	var lowest_gap := INF
	var slowest_afloat := INF
	var fastest_afloat := 0.0
	for _i in 600:
		var before := swimmer.global_position.x
		var was_swimming: bool = swimmer.is_swimming
		await physics_frame
		if _x(swimmer) < -14.0:
			run_speed = maxf(run_speed, (swimmer.global_position.x - before) * 60.0)
		if _x(swimmer) > -9.0 and _x(swimmer) < -8.2 and not swimmer.is_swimming:
			waded = true
		if was_swimming and swimmer.is_swimming:
			slowest_afloat = minf(slowest_afloat, (swimmer.global_position.x - before) * 60.0)
			fastest_afloat = maxf(fastest_afloat, (swimmer.global_position.x - before) * 60.0)
		var ground: float = swimmer._ground_of(terrain, swimmer.global_position.x, swimmer.global_position.z)
		lowest_gap = minf(lowest_gap, swimmer.global_position.y - ground)
		if _x(swimmer) > -2.0:
			break
	_check(waded, "the shallows are waded on the bed, not swum")
	_check(swimmer.is_swimming and absf(swimmer.global_position.y - floating) < 0.06,
		"over the deep it floats at the floating height (y %.2f, floating %.2f, the bed 4.7 m below)" % [swimmer.global_position.y, floating])
	_check(lowest_gap > -0.06, "it was never under the ground on the way in (lowest %.3f m)" % lowest_gap)
	_check(slowest_afloat > run_speed * share * 0.9 and fastest_afloat < run_speed * share * 1.05,
		"running in, it goes on at a swimmer's speed: no stall at the waterline, and none of the run's speed kept (%.2f to %.2f m/s afloat)" % [slowest_afloat, fastest_afloat])
	var from_x := swimmer.global_position.x
	await _wait_physics(60)
	var swim_speed := swimmer.global_position.x - from_x
	_check(absf(swim_speed - run_speed * share) < 0.1,
		"a swimmer moves at %.0f%% of its run speed (%.2f m/s of %.2f)" % [share * 100.0, swim_speed, run_speed])

	# With all of the Swimming skill the same body swims at 70% of its run speed
	# (40% with none); the skill is the server's, mirrored here.
	# Measured once the turn has swung round and the glide has settled.
	var utility: Node = root.get_node("UtilitySkills")
	utility.apply_remote_score("swimming", UtilitySkillDefinitions.SWIM_SKILL_MAX)
	swimmer.rotation.y = atan2(1.0, 0.0)
	await _wait_physics(60)
	from_x = swimmer.global_position.x
	await _wait_physics(60)
	var skilled_speed := from_x - swimmer.global_position.x
	_check(absf(skilled_speed - run_speed * UtilitySkillDefinitions.SWIM_SPEED_SHARE_MASTER) < 0.1,
		"with all of the Swimming skill it moves at %.0f%% (%.2f m/s of %.2f)" % [
			UtilitySkillDefinitions.SWIM_SPEED_SHARE_MASTER * 100.0, skilled_speed, run_speed])
	utility.apply_remote_score("swimming", 0)
	swimmer.rotation.y = atan2(-1.0, 0.0)

	# It sits afloat (2026-12-17): seated with no keys held it holds its place
	# and its depth, and still swims; the first key stands it again.
	swimmer._autorun = false
	await _wait_physics(60)
	swimmer.sit()
	var seated_at := swimmer.global_position
	await _wait_physics(60)
	_check(swimmer.state == swimmer.PlayerState.SITTING and swimmer.is_swimming,
		"it sits afloat and is still swimming")
	_check(swimmer.global_position.distance_to(seated_at) < 0.02,
		"seated afloat it holds its place and depth (moved %.3f m)" % swimmer.global_position.distance_to(seated_at))
	swimmer._autorun = true
	await _wait_physics(2)
	_check(swimmer.state == swimmer.PlayerState.STANDING, "and swimming on stands it")

	# Looking down and swimming forward dives: to the bed and no further.
	swimmer._cam_pitch = -1.1
	swimmer._apply_camera_pivot()
	var deepest := INF
	for _i in 420:
		await physics_frame
		var ground: float = swimmer._ground_of(terrain, swimmer.global_position.x, swimmer.global_position.z)
		deepest = minf(deepest, swimmer.global_position.y - ground)
	_check(swimmer.global_position.y < floating - 2.0,
		"looking down and swimming forward dives (y %.2f)" % swimmer.global_position.y)
	_check(deepest > -0.06, "and never goes under the bed (lowest %.3f m over it)" % deepest)

	# The jump key rises: to the floating height and no further.
	swimmer._autorun = false
	swimmer._cam_pitch = 0.0
	swimmer._apply_camera_pivot()
	Input.action_press("jump")
	var highest := -INF
	for _i in 420:
		await physics_frame
		highest = maxf(highest, swimmer.global_position.y)
	Input.action_release("jump")
	_check(absf(swimmer.global_position.y - floating) < 0.06 and highest <= floating + 0.01,
		"the jump key rises to the floating height and no further (y %.2f, highest %.3f)" % [swimmer.global_position.y, highest])
	_check(swimmer.is_swimming, "still swimming at the surface")

	# The glide. From rest the body gathers way: its first frame is a small
	# part of a full-speed one, and half a second on it is all but there.
	await _wait_physics(120)
	var full_step := run_speed * share / 60.0
	swimmer._autorun = true
	var x_before := swimmer.global_position.x
	await physics_frame
	var first_step := swimmer.global_position.x - x_before
	await _wait_physics(29)
	x_before = swimmer.global_position.x
	await physics_frame
	var half_second_step := swimmer.global_position.x - x_before
	_check(first_step > 0.0 and first_step < full_step * 0.25 and half_second_step > full_step * 0.93,
		"from rest it gathers way: %.0f%% of a full-speed step on the first frame, %.0f%% half a second on" % [
			first_step / full_step * 100.0, half_second_step / full_step * 100.0])

	# Letting go, it drifts to a stop: speed / STOP_RATE metres on, then still.
	await _wait_physics(90)
	swimmer._autorun = false
	x_before = swimmer.global_position.x
	await _wait_physics(240)
	var drift := swimmer.global_position.x - x_before
	var drift_due := run_speed * share / SwimGlide.STOP_RATE
	x_before = swimmer.global_position.x
	await physics_frame
	_check(absf(drift - drift_due) < 0.06 and absf(swimmer.global_position.x - x_before) < 0.0001,
		"letting go, it drifts %.2f m to a stop (%.2f m due) and lies still" % [drift, drift_due])

	# The down key dives with the camera level, straight down; with the jump
	# key held as well the two cancel.
	x_before = swimmer.global_position.x
	Input.action_press("fly_down")
	await _wait_physics(60)
	Input.action_release("fly_down")
	var dived := floating - swimmer.global_position.y
	_check(dived > 1.0 and absf(swimmer.global_position.x - x_before) < 0.02,
		"the down key dives with the camera level (%.2f m in a second, %.3f m sideways)" % [
			dived, absf(swimmer.global_position.x - x_before)])
	await _wait_physics(180)
	var y_before := swimmer.global_position.y
	Input.action_press("fly_down")
	Input.action_press("jump")
	await _wait_physics(60)
	Input.action_release("fly_down")
	Input.action_release("jump")
	_check(absf(swimmer.global_position.y - y_before) < 0.01,
		"the down key and the jump key held together cancel (moved %.3f m)" % absf(swimmer.global_position.y - y_before))
	Input.action_press("jump")
	await _wait_physics(300)
	Input.action_release("jump")
	await _wait_physics(60)

	# What the server makes of it. Each Move carries where the ease takes the
	# body over the next tick, so a server that swims every direction for one
	# tick at the swimmer's speed stands where the body does at each tick's end
	# while the keys hold still, and no direction is longer than a swimmer's.
	# First the real body: every third physics frame is a server tick, and the
	# direction the body worked out on it is swum by a model server, through a
	# start, a stop, a dive on the down key and another stop.
	var tick := 0.05
	var model_at: Vector3 = swimmer.global_position
	var model_gap := 0.0
	var longest_move := 0.0
	for leg in [["forward", 10], ["", 20], ["down", 10], ["", 20]]:
		swimmer._autorun = leg[0] == "forward"
		if leg[0] == "down":
			Input.action_press("fly_down")
		else:
			Input.action_release("fly_down")
		for _t in int(leg[1]):
			# The signal comes before the frame's step, so the frame that works
			# out this tick's Move has run once the next one is announced.
			await physics_frame
			var move_dir: Vector3 = swimmer._move_dir
			longest_move = maxf(longest_move, move_dir.length())
			model_at += move_dir * run_speed * share * tick
			await _wait_physics(2)
			model_gap = maxf(model_gap, swimmer.global_position.distance_to(model_at))
	_check(model_gap < 0.02 and longest_move <= 1.000001 and longest_move > 0.9,
		"the body's own Moves: a server swimming each for a tick stays beside it (%.4f m apart at worst over 60 ticks; longest Move %.4f)" % [model_gap, longest_move])
	Input.action_press("jump")
	await _wait_physics(240)
	Input.action_release("jump")
	await _wait_physics(60)
	var keys: Array[Vector3] = []
	for _i in 20: keys.append(Vector3(1.0, 0.0, 0.0))
	for _i in 10: keys.append(Vector3(0.0, -1.0, 0.0))
	for _i in 14: keys.append(Vector3(-0.6, 0.0, 0.8))
	for _i in 40: keys.append(Vector3.ZERO)
	var speed := run_speed * share
	var vel := Vector3.ZERO
	var body_at := Vector3.ZERO
	var server_at := Vector3.ZERO
	var worst_gap := 0.0
	var longest_dir := 0.0
	for key in keys:
		var target := key * speed
		var dir := SwimGlide.plan(vel, target, speed, tick)
		longest_dir = maxf(longest_dir, dir.length())
		# The body takes the tick in three uneven frames.
		for part in [0.2, 0.5, 0.3]:
			var glided := SwimGlide.advance(vel, target, tick * float(part))
			body_at += glided[0]
			vel = glided[1]
		server_at += dir * speed * tick
		worst_gap = maxf(worst_gap, body_at.distance_to(server_at))
	_check(worst_gap < 0.02,
		"a server swimming each Move for a tick stays beside the body (%.4f m apart at worst over %d ticks)" % [worst_gap, keys.size()])
	_check(longest_dir <= 1.000001 and vel == Vector3.ZERO,
		"no Move is longer than a swimmer's (longest %.4f), and the glide ends at rest" % longest_dir)
	# A run carried into the water, or a speed that falls mid-stroke, is cut to
	# what a Move can carry.
	var cut := SwimGlide.carry_over(Vector3(5.0, 0.0, 0.0), speed)
	_check(absf(cut.length() - speed) < 0.0001
			and SwimGlide.plan(cut, Vector3(speed, 0.0, 0.0), speed, tick).length() <= 1.000001,
		"more way than a swimmer's speed is cut to it (5.00 m/s to %.2f)" % cut.length())

	# East into the face: held in the water at its foot.
	swimmer._autorun = true
	var furthest := -INF
	for _i in 900:
		await physics_frame
		furthest = maxf(furthest, _x(swimmer))
	# At its very foot the water is shallower than the draft, so the body may end
	# there wading rather than afloat; either way the face holds it and it never
	# climbs it.
	_check(furthest < 13.5 and swimmer.global_position.y <= floating + 0.1,
		"a face holds a swimmer at its foot (furthest %.2f m east, y %.2f over the floating height; the face rises from 12 m)" % [furthest, swimmer.global_position.y - floating])

	# Back west and out up the bank.
	swimmer.rotation.y = atan2(1.0, 0.0)
	for _i in 1500:
		await physics_frame
		if _x(swimmer) < -12.0:
			break
	var ground_out: float = swimmer._ground_of(terrain, swimmer.global_position.x, swimmer.global_position.z)
	_check(not swimmer.is_swimming and _x(swimmer) <= -12.0 and absf(swimmer.global_position.y - ground_out) < 0.15,
		"it walks out up the bank and stands on the ground again (%.2f m west of the middle, y %.2f over ground %.2f)" % [
			-_x(swimmer), swimmer.global_position.y, ground_out])
	swimmer._autorun = false

	quit(1 if _fails > 0 else 0)
