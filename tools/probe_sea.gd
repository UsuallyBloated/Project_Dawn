extends SceneTree
# Headless probe for the Sundered Bay on the client (docs/design/coast_and_ocean.md,
# slice 1): the real world scene loads with the sea drawn over the bay and a
# horizon out past the camera's far plane; a body on the beach stands and does
# not swim; a body run from the beach out to sea wades, then floats at the
# floating height and never goes under the ground; a body left in the bay stays
# afloat; the screen washes under the surface; the open sea is where the data
# says. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_sea.gd

const WORLD_SCENE := "res://scenes/world.tscn"
const SEA := "the Sundered Bay"
# Map points: on the dry beach, out in the bay, and in the open sea.
const BEACH := Vector2(-1000, -700)
const BAY := Vector2(-1100, -1000)
const OPEN := Vector2(-1300, -1800)
# The far plane the horizon must pass (scenes/player.tscn), metres.
const FAR_PLANE := 7000.0

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _wait_physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _ground(terrain: Node, p: Vector2) -> float:
	var w := ZoneLayout.to_world_xz(p)
	return terrain.height_at(w.x, w.y)


func _run() -> void:
	var world: Node = (load(WORLD_SCENE) as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var terrain := world.get_node("TerrainMesh")
	var water := world.get_node("Water") as ZoneWater
	var player := world.get_node("Players/1") as CharacterBody3D
	var sea: Dictionary = ZoneLayout.sea_named(SEA)
	_check(not sea.is_empty(), "%s is in ZoneLayout.SEAS" % SEA)
	var level: float = sea.get("level", 0.0)
	var draft: float = ZoneLayout.FLOAT_DRAFT

	# Drawn: the bay's surface, and the horizon out past the far plane.
	_check(water.surfaces.has(SEA), "the bay's surface is drawn")
	_check(water.surfaces.has(SEA + " horizon"), "its horizon is drawn")
	if water.surfaces.has(SEA + " horizon"):
		var box: AABB = (water.surfaces[SEA + " horizon"] as MeshInstance3D).get_aabb()
		_check(box.end.z >= FAR_PLANE and box.position.x <= -FAR_PLANE and is_equal_approx(box.position.y, level),
			"the horizon lies at the sea's level out past the far plane (%s)" % box)

	# Where the water is.
	_check(_ground(terrain, BEACH) > level, "the beach at map %s is dry (ground %.2f)" % [BEACH, _ground(terrain, BEACH)])
	var bay_ground := _ground(terrain, BAY)
	_check(bay_ground < level - draft - 1.0 and bay_ground > -20.5,
		"the bay at map %s is swum, no deeper than 20 m (ground %.2f)" % [BAY, bay_ground])
	_check(not ZoneLayout.in_open_sea(BAY) and ZoneLayout.in_open_sea(OPEN), "the open sea is the far water, not the bay")
	_check(_ground(terrain, OPEN) < level - 20.0, "the open sea is deeper (ground %.2f)" % _ground(terrain, OPEN))
	var under := ZoneLayout.to_world(BAY, level - 3.0)
	_check(is_equal_approx(water.camera_depth(under), 3.0), "3 m under the bay the camera is 3 m deep (%.2f)" % water.camera_depth(under))

	# A body on the beach stands.
	var beach := ZoneLayout.to_world(BEACH, _ground(terrain, BEACH) + 0.5)
	player.velocity = Vector3.ZERO
	player.global_position = beach
	await _wait_physics(60)
	_check(player.is_on_floor() and not player.is_swimming, "a body on the beach stands, not swimming (y %.2f)" % player.global_position.y)

	# Run south (map -z, world +z) into the sea: it wades, then floats, never
	# under the ground, never above the floating height while swimming.
	# The body runs along its own -z, so facing world +z is a half turn.
	player.rotation.y = PI
	player._autorun = true
	var swam := false
	var under_ground := false
	var too_high := false
	# The shore shelves about 85 m out to swimming depth; up to 30 s of running,
	# and 3 s of swimming once afloat.
	var swum_frames := 0
	for i in 1800:
		await physics_frame
		var p := player.global_position
		var g: float = terrain.height_at(p.x, p.z)
		if p.y < g - 0.05:
			under_ground = true
		if player.is_swimming:
			swam = true
			swum_frames += 1
			if p.y > level - draft + 0.05:
				too_high = true
			if swum_frames >= 180:
				break
	player._autorun = false
	_check(swam, "a body run from the beach out to sea comes to swim (reached map %s)" % ZoneLayout.to_map_xz(Vector2(player.global_position.x, player.global_position.z)))
	_check(not under_ground, "it never went under the ground")
	_check(not too_high, "it never rode above the floating height while swimming")

	# A body left in the bay stays afloat.
	player.velocity = Vector3.ZERO
	player.global_position = ZoneLayout.to_world(BAY, level - draft)
	await _wait_physics(120)
	_check(player.is_swimming and absf(player.global_position.y - (level - draft)) < 0.3,
		"a body left in the bay floats at the floating height (y %.2f)" % player.global_position.y)

	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
