extends SceneTree
# Headless probe for the client's half of rivers (docs/design/rivers_and_currents.md;
# data/zone_layout.gd RIVERS, scripts/player.gd). The server carries a swimmer
# down a river by its current (world/water.rs, tick/movement.rs); the client
# must answer the same questions from the same data and the body must predict
# the same drift:
#   - the level along the line, and within a river's reach the river decides
#     (out in the bay, where it ends, its level is the sea's);
#   - the current: the speed mid-stream down the line, less towards the banks,
#     nothing at a bank, on dry ground or in still water past the river's reach;
#   - a body afloat mid-river with no input drifts down it at the current's
#     speed, and sends Moves with no stroke in them (the server adds the
#     current itself);
#   - a body wading in the river is not carried.
#
# The ground is a trench of the probe's own, set under the middle of the zone's
# first river (the body reads the water from ZoneLayout.RIVERS, so the probe's
# ground lies under that river's level). Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_river.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const TERRAIN_SCRIPT := "res://scripts/terrain_mesh.gd"
const CELL := 2.0
const CELLS := 20
# Across the channel, by the signed distance from the line: the bed in the
# middle, a shelf of wading water on one side, deeper water out to the bank,
# then dry ground. Heights are relative to the river's level there.
const BED := -3.0
const SHELF := -0.8
const DRY := 1.0
# The reach of the Coldrun the probe stands on, by its first point: straight for
# 60 m either way, above the ford by the Sounding, so the banks are square to it.
const STRETCH := 50

var _fails: int = 0
var _river: Dictionary
var _mid_map := Vector2.ZERO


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


# The signed distance of a map point from the river's line near the probe:
# positive to the left looking downstream.
func _side(p: Vector2) -> float:
	var at := ZoneLayout.river_at(_river, p)
	if at.is_empty():
		return INF
	var along: Vector2 = at["along"]
	var to := p - _mid_map
	return float(at["off"]) * (1.0 if along.cross(to) >= 0.0 else -1.0)


func _relative(signed_off: float) -> float:
	var off := absf(signed_off)
	if off <= 4.0:
		return BED
	if signed_off >= 5.0 and signed_off <= 8.5:
		return SHELF
	if off <= 9.5:
		return -2.0
	return DRY


# The trench, a 40 m square of 2 m cells centred on the middle of STRETCH.
func _ground() -> Node3D:
	var t: Node3D = load(TERRAIN_SCRIPT).new()
	t.grid_size = CELLS
	t.cell_size = CELL
	var centre := ZoneLayout.to_world_xz(_mid_map)
	var half := CELLS * CELL * 0.5
	var h := PackedFloat32Array()
	for iz in CELLS + 1:
		for ix in CELLS + 1:
			var p := ZoneLayout.to_map_xz(Vector2(centre.x - half + ix * CELL, centre.y - half + iz * CELL))
			var at := ZoneLayout.river_at(_river, p)
			h.append(float(at["level"]) + _relative(_side(p)) if not at.is_empty() else 40.0)
	t.heights = h
	root.add_child(t)
	t.global_position = Vector3(centre.x, 0.0, centre.y)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	return t


func _body(at: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player.global_position = at
	player._obstacles = ZoneObstacles.from_bytes(ZoneObstacles.encode_file(0, PackedFloat32Array()))
	return player


func _run() -> void:
	_check(not ZoneLayout.RIVERS.is_empty(), "the zone has a river")
	if ZoneLayout.RIVERS.is_empty():
		quit(1)
		return
	_river = ZoneLayout.RIVERS[0]
	var points: Array = _river["points"]
	var a: Dictionary = points[STRETCH]
	var b: Dictionary = points[STRETCH + 1]
	_mid_map = (a["at"] as Vector2).lerp(b["at"], 0.5)
	var mid_level := lerpf(float(a["level"]), float(b["level"]), 0.5)
	var mid_speed := lerpf(float(a["speed"]), float(b["speed"]), 0.5)
	var along := ((b["at"] as Vector2) - (a["at"] as Vector2)).normalized()
	var half := float(_river["width"]) * 0.5

	# The level and the current, from the data.
	_check(is_equal_approx(ZoneLayout.water_level_over(_mid_map, 0.0), mid_level),
		"the level halfway along a stretch is halfway between its points' (%.2f)" % mid_level)
	var flow := ZoneLayout.current_over(_mid_map, 0.0)
	_check(flow.distance_to(along * mid_speed) < 1e-4,
		"mid-stream the current runs down the line at its speed (%.3f m/s)" % flow.length())
	var side := Vector2(-along.y, along.x)
	var three_quarters := ZoneLayout.current_over(_mid_map + side * half * 0.75, 0.0)
	_check(absf(three_quarters.length() - mid_speed * (1.0 - 0.75 * 0.75)) < 1e-4,
		"three quarters of the way to the bank, 1 - 0.75^2 of it")
	_check(ZoneLayout.current_over(_mid_map + side * half, 0.0) == Vector2.ZERO,
		"at the bank, no current")
	_check(ZoneLayout.current_over(_mid_map, mid_level + 1.0) == Vector2.ZERO,
		"on dry ground, no current")
	_check(ZoneLayout.in_river_reach(_mid_map + side * half * (ZoneLayout.RIVER_REACH - 0.1))
			and not ZoneLayout.in_river_reach(_mid_map + side * half * (ZoneLayout.RIVER_REACH + 0.1)),
		"the river's reach ends %.2f half widths from its line" % ZoneLayout.RIVER_REACH)
	# Out in the bay it ends at the sea's level, over ground under the sea.
	var mouth: Dictionary = points[points.size() - 1]
	var sea := ZoneLayout.sea_at(mouth["at"])
	_check(not sea.is_empty() and is_equal_approx(float(mouth["level"]), float(sea.get("level", INF))),
		"its mouth is in the sea, at the sea's level (%.1f)" % float(mouth["level"]))
	_check(is_equal_approx(ZoneLayout.water_level_over(mouth["at"], -5.0), float(mouth["level"])),
		"and that is the water's level there")

	# The body.
	var terrain := _ground()
	await _wait_physics(5)
	var draft: float = (load(PLAYER_SCENE).instantiate().get_script() as GDScript).get_script_constant_map()["FLOAT_DRAFT"]
	var centre := ZoneLayout.to_world_xz(_mid_map)
	var swimmer := _body(Vector3(centre.x, mid_level - draft, centre.y))
	await _wait_physics(2)
	_check(swimmer.is_swimming, "a body at the floating height mid-river is swimming")
	var start := swimmer.global_position
	var frames := 60
	var most_stroke := 0.0
	for _i in frames:
		await physics_frame
		most_stroke = maxf(most_stroke, (swimmer._move_dir as Vector3).length())
	var moved := swimmer.global_position - start
	var expected := Vector3(along.x, 0.0, -along.y) * mid_speed * frames / 60.0
	_check(Vector2(moved.x, moved.z).distance_to(Vector2(expected.x, expected.z)) < 0.05,
		"with no input it drifts down the river at the current (%.2f m of %.2f in a second)" % [
			Vector2(moved.x, moved.z).length(), Vector2(expected.x, expected.z).length()])
	_check(most_stroke == 0.0, "and the Moves it sends carry no stroke (the server adds the current)")
	_check(absf(swimmer.global_position.y - start.y) < 0.05, "and it stays at the floating height")

	# A wader on the shelf: not carried.
	var shelf_map := _mid_map + side * 6.5
	var shelf_world := ZoneLayout.to_world_xz(shelf_map)
	var shelf_ground: float = swimmer._ground_of(terrain, shelf_world.x, shelf_world.y)
	_check(ZoneLayout.water_level_over(shelf_map, shelf_ground) > -INF
			and ZoneLayout.float_height_over(shelf_map, shelf_ground) == -INF,
		"the shelf is wading water in the river (ground %.2f)" % shelf_ground)
	var wader := _body(Vector3(shelf_world.x, shelf_ground + 0.05, shelf_world.y))
	await _wait_physics(15)
	var wader_start := wader.global_position
	await _wait_physics(60)
	var wader_moved := Vector2(wader.global_position.x - wader_start.x, wader.global_position.z - wader_start.z)
	_check(not wader.is_swimming and wader_moved.length() < 0.01,
		"a wader in the river is not carried (moved %.3f m)" % wader_moved.length())

	print("%d check(s) failed." % _fails if _fails > 0 else "All checks passed.")
	quit(1 if _fails > 0 else 0)
