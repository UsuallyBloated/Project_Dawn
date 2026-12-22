extends SceneTree
# Headless probe for the places a body walks INTO (the bats' hill, the wolves'
# pile, Rotfang's lair): on the zone's own ground and obstacle data, a body
# goes from outside to the back of each and out again by the rule the server
# runs too (scripts/zone/zone_obstacles.gd), always with room over its head,
# and the stone behind the cave holds it. Every beast of the dens stands clear.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_caves.gd

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const RADIUS := 0.4
const TALL := 2.0
const STEP := 0.1
# [name, the place, its offset, outside, the back of it, behind its back wall],
# on the map from the place's own middle.
const CAVES := [
	["the bat cave", "Bat Hollow", Vector2.ZERO, Vector2(0, -9), Vector2(0, 7.5), Vector2(0, 13)],
	["the wolves' lair", "Wolf Run", Vector2.ZERO, Vector2(0, 7), Vector2(0, -1.4), Vector2(0, -9)],
	["Rotfang's lair", "Rotfang's Den", Vector2(-12, -36), Vector2(0, 2), Vector2(0, -7.2), Vector2(0, -13)],
	["the Crawler's burrow", "The Crawler's burrow", Vector2.ZERO, Vector2(0, -10), Vector2(0, 0), Vector2(0, 11)],
]
# Where the server stands the dens' beasts (zone_camps.toml), from their place.
const BEASTS := {
	"Bat Hollow": [Vector2(4, -10), Vector2(-26, 2), Vector2(22, 8)],
	"Wolf Run": [Vector2(-6, 6), Vector2(12, -6), Vector2(-12, -18), Vector2(6, 12)],
	"Rat Warrens": [Vector2(-10, -4), Vector2(4, -4), Vector2(-4, 8), Vector2(10, -1)],
	"Rotfang's Den": [Vector2(-12, -36), Vector2(15, 6), Vector2(-15, -6)],
	"Sable's roost": [Vector2.ZERO],
	"The Crawler's burrow": [Vector2.ZERO],
	"Spider Copse": [Vector2(-12, 26), Vector2(12, 2), Vector2(0, -28)],
	"Festering Mound": [Vector2(-9, 10), Vector2(27, 22), Vector2(-18, -32)],
}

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
		var at: Vector2 = ZoneLayout.SITES[cave[1]] + cave[2]
		var lowest := [INF]
		var inside := _walk(_flat(at + cave[3]), _flat(at + cave[4]), lowest)
		_check(inside.distance_to(_flat(at + cave[4])) < 0.6, "%s: a body walks to its back (%.1f m short)" % [cave[0], inside.distance_to(_flat(at + cave[4]))])
		_check(lowest[0] >= TALL, "%s: the roof is %.1f m over the floor at its lowest, at %s" % [cave[0], lowest[0], _lowest_at - at])
		var out := _walk(inside, _flat(at + cave[3]), [INF])
		_check(out.distance_to(_flat(at + cave[3])) < 0.6, "%s: and walks out again" % cave[0])
		var through := _walk(inside, _flat(at + cave[5]), [INF])
		_check(through.distance_to(_flat(at + cave[5])) > 2.0, "%s: its back wall holds" % cave[0])
	for place: String in BEASTS:
		for offset: Vector2 in BEASTS[place]:
			var p := _flat(ZoneLayout.SITES[place] + offset)
			var feet := _ground.height_at(p.x, p.y)
			_check(_solid.is_free_at(p, RADIUS, Vector2(feet, ZoneObstacles.STEP_UP)), "%s: the beast at %s stands clear" % [place, offset])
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
