extends SceneTree
# Headless probe for the places a body walks INTO (the bats' hill, the wolves'
# pile, Rotfang's lair): on the zone's own ground and obstacle data, a body
# goes from outside to the back of each and out again by the rule the server
# runs too (scripts/zone/zone_obstacles.gd), always with room over its head,
# and the stone behind the cave holds it. Every beast of every place stands clear.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_caves.gd

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const RADIUS := 0.4
const TALL := 2.0
const STEP := 0.1
# How far the server may move a camp's spawn off its own scenery and nobody mind.
const AT_MOST := 2.0
# [name, the ready-made asset (each stands once), outside, the back of it,
# behind its back wall], from the asset's own middle, turned as it is.
const CAVES := [
	["the bat cave", "bat_cave", Vector2(0, -9), Vector2(0, 7.5), Vector2(0, 13)],
	["the wolves' lair", "wolf_rocks", Vector2(0, 7), Vector2(0, -1.4), Vector2(0, -9)],
	["Rotfang's lair", "rotfang_lair", Vector2(0, 2), Vector2(0, -7.2), Vector2(0, -13)],
	["the Crawler's burrow", "burrow", Vector2(0, -10), Vector2(0, 0), Vector2(0, 11)],
]
var _fails := 0
var _lowest_at := Vector2.ZERO
var _solid: ZoneObstacles
var _ground: TerrainMesh


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var world := (load(WORLD_SCENE) as PackedScene).instantiate()
	world.set_script(null)
	for skip in SKIP_NODES + ["Flora", "Grass", "Town", "Landmarks"]:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	await process_frame
	_ground = world.get_node("TerrainMesh") as TerrainMesh
	_solid = ZoneObstacles.load_file()
	for cave: Array in CAVES:
		var den: PlacedAsset = null
		for placed in world.get_node("Assets").get_children():
			if placed is PlacedAsset and placed.asset == cave[1]:
				den = placed
		if den == null:
			_check(false, "%s: the zone has no %s" % [cave[0], cave[1]])
			continue
		var at := den.map_point()
		var spots: Array[Vector2] = []
		for spot: Vector2 in cave.slice(2):
			spots.append(at + spot.rotated(den.map_turn()))
		var lowest := [INF]
		var inside := _walk(_flat(spots[0]), _flat(spots[1]), lowest)
		_check(inside.distance_to(_flat(spots[1])) < 0.6, "%s: a body walks to its back (%.1f m short)" % [cave[0], inside.distance_to(_flat(spots[1]))])
		_check(lowest[0] >= TALL, "%s: the roof is %.1f m over the floor at its lowest, at %s" % [cave[0], lowest[0], _lowest_at - at])
		var out := _walk(inside, _flat(spots[0]), [INF])
		_check(out.distance_to(_flat(spots[0])) < 0.6, "%s: and walks out again" % cave[0])
		var through := _walk(inside, _flat(spots[2]), [INF])
		_check(through.distance_to(_flat(spots[2])) > 2.0, "%s: its back wall holds" % cave[0])
	for place: Dictionary in ZoneLayout.PLACES:
		for beast: Vector2 in place["spawns"]:
			var p := _flat(beast)
			var feet := _ground.height_at(p.x, p.y)
			var span := Vector2(feet, ZoneObstacles.STEP_UP)
			var moved := 0.0 if _solid.is_free_at(p, RADIUS, span) else _solid.clear_of_at(p, RADIUS, span).distance_to(p)
			_check(moved <= AT_MOST, "%s: the beast at %s stands clear (the server moves it %.1f m)" % [place["name"], beast, moved])
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


static func _flat(map: Vector2) -> Vector2:
	return ZoneLayout.to_world_xz(map)


# Walks straight at `to`, a step at a time, sliding as the rule slides; where
# it ends. `lowest` keeps the least room there was over its feet.
func _walk(from: Vector2, to: Vector2, lowest: Array) -> Vector2:
	var p := from
	for _i in int(from.distance_to(to) / STEP * 1.5):
		if p.distance_to(to) < STEP:
			break
		var feet := _ground.height_at(p.x, p.y)
		var roof := _solid.ceiling(p, RADIUS, feet + 1.0)
		if not is_nan(roof) and roof - feet < lowest[0]:
			lowest[0] = roof - feet
			_lowest_at = ZoneLayout.to_map_xz(p)
		p = _solid.resolve_at(p, p + (to - p).normalized() * STEP, RADIUS, Vector2(feet, ZoneObstacles.STEP_UP))
	return p
