extends SceneTree
# Headless probe for the body's half of swimming (docs/design/water_and_swimming.md,
# slice 1; scripts/player.gd). The server carries a body in swimming-depth
# water between the bed and the floating height (world/water.rs); the real
# player body must predict the same: wade the shallows on the bed, float where
# the water is deeper than its draft, at a swimmer's speed; dive where the
# camera looks and rise on the jump key, never under the bed and never above
# the floating height; be held in the water by a face; walk out up a bank; and
# refuse to sit while afloat.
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
	for _i in 600:
		var before := swimmer.global_position.x
		await physics_frame
		if _x(swimmer) < -14.0:
			run_speed = maxf(run_speed, (swimmer.global_position.x - before) * 60.0)
		if _x(swimmer) > -9.0 and _x(swimmer) < -8.2 and not swimmer.is_swimming:
			waded = true
		var ground: float = swimmer._ground_of(terrain, swimmer.global_position.x, swimmer.global_position.z)
		lowest_gap = minf(lowest_gap, swimmer.global_position.y - ground)
		if _x(swimmer) > -2.0:
			break
	_check(waded, "the shallows are waded on the bed, not swum")
	_check(swimmer.is_swimming and absf(swimmer.global_position.y - floating) < 0.06,
		"over the deep it floats at the floating height (y %.2f, floating %.2f, the bed 4.7 m below)" % [swimmer.global_position.y, floating])
	_check(lowest_gap > -0.06, "it was never under the ground on the way in (lowest %.3f m)" % lowest_gap)
	var from_x := swimmer.global_position.x
	await _wait_physics(60)
	var swim_speed := swimmer.global_position.x - from_x
	_check(absf(swim_speed - run_speed * share) < 0.1,
		"a swimmer moves at %.0f%% of its run speed (%.2f m/s of %.2f)" % [share * 100.0, swim_speed, run_speed])

	# With all of the Swimming skill the same body swims twice as fast (70% of
	# its run speed against 35%); the skill is the server's, mirrored here.
	var utility: Node = root.get_node("UtilitySkills")
	utility.apply_remote_score("swimming", UtilitySkillDefinitions.SWIM_SKILL_MAX)
	swimmer.rotation.y = atan2(1.0, 0.0)
	from_x = swimmer.global_position.x
	await _wait_physics(60)
	var skilled_speed := from_x - swimmer.global_position.x
	_check(absf(skilled_speed - run_speed * UtilitySkillDefinitions.SWIM_SPEED_SHARE_MASTER) < 0.1,
		"with all of the Swimming skill it moves at %.0f%% (%.2f m/s of %.2f)" % [
			UtilitySkillDefinitions.SWIM_SPEED_SHARE_MASTER * 100.0, skilled_speed, run_speed])
	utility.apply_remote_score("swimming", 0)
	swimmer.rotation.y = atan2(-1.0, 0.0)

	# Sitting is refused afloat.
	swimmer.sit()
	_check(swimmer.state == swimmer.PlayerState.STANDING, "it cannot sit while swimming")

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

	# East into the face: held in the water at its foot.
	swimmer._autorun = true
	var furthest := -INF
	for _i in 900:
		await physics_frame
		furthest = maxf(furthest, _x(swimmer))
	_check(furthest < 13.5 and swimmer.is_swimming and swimmer.global_position.y <= floating + 0.01,
		"a face holds a swimmer in the water (furthest %.2f m east; the face rises from 12 m)" % furthest)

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
