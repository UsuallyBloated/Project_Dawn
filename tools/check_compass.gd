extends SceneTree

# Compass check: the world must be the map, not its mirror image. The zone is
# authored on a map (data/zone_layout.gd, data/valley_layout.gd): north up, east
# right. Godot is right-handed, so a world that put north at +Z would stand
# east on the LEFT of anyone facing north; that was
# the zone until 2026-11-14 ("the compass is mirrored", the To-Do entry).
#
# What it holds, from the built world and the server's files:
#   SOUTH   the Sundered Bay (found in the scene's ground, not in the map) is
#           where /sense says South from Coldrun's quay.
#   EAST    from Coldrun, with the bay behind, the server's Riddle (the rats'
#           camp) is on the right, and /sense says East facing that way.
#   MAP     data/zone_layout.gd's map reaches the world the same way round:
#           its south is towards the bay, its east on the right, a map
#           facing turns to the same direction on the ground, and the Riddle's
#           place on the map is at the server's camp.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_compass.gd
#   godot --headless --path . -s tools/check_compass.gd -- <server data dir>
#
# Exit code 1 on any FAIL, 2 when a file cannot be read, 0 otherwise.

const DEFAULT_SERVER_DATA := "F:/Projects/server/crates/projectdawn-server/data"
const WORLD_SCENE := "res://scenes/world.tscn"
const Exporter := preload("res://tools/export_terrain.gd")
const Author := preload("res://tools/author_terrain.gd")
# The bay is looked for from Coldrun's arrival point out to this far north and
# south of it, and is ground this deep.
const BAY_FROM := 200.0
const BAY_TO := 800.0
const BAY_DEPTH := -3.0
const EAST_CAMP := "The Riddle"

var _fails := 0
var _data_dir := DEFAULT_SERVER_DATA


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_data_dir = a
	# The autoloads join the tree after _initialize; /sense is one of them.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var terrain := Exporter.read_scene(WORLD_SCENE)
	if terrain.has("error"):
		printerr("Cannot read the terrain from %s: %s" % [WORLD_SCENE, terrain["error"]])
		quit(2)
		return
	var camps := Author.parse_camps(_data_dir.path_join("zone_camps.toml"))
	var camp := Vector2.ZERO
	var spawns := 0
	for c in camps:
		if c["name"] == EAST_CAMP:
			camp += c["pos"]
			spawns += 1
	if spawns == 0:
		printerr("No %s in %s (pass the server's data dir after --)." % [EAST_CAMP, _data_dir])
		quit(2)
		return
	camp /= spawns
	var sense := root.get_node_or_null("SenseHeading")
	if sense == null:
		printerr("The SenseHeading autoload is not in the tree.")
		quit(2)
		return
	sense.set("_skill", SenseHeadingDefinitions.get_cap(int(sense.get("_level"))))

	# SOUTH: which side of Coldrun the bay lies on, read from the ground.
	var town := ZoneLayout.to_world_xz(ZoneLayout.COLDRUN_ARRIVAL)
	var side := _bay_side(terrain, town)
	if side == 0:
		_check(false, "SOUTH the bay was not found in the scene's ground")
		print("%d failure(s)" % _fails)
		quit(1)
		return
	var to_bay := Vector3(0, 0, side)
	_check(_sense_facing(sense, to_bay) == "South", "SOUTH /sense says South facing the bay (it says %s)" % _sense_facing(sense, to_bay))

	# EAST: the Riddle is on the right of a body with the bay at its back.
	var away := camp - town
	var to_camp := Vector3(away.x, 0, away.y).normalized()
	var right := (-to_bay).cross(Vector3.UP)
	_check(to_camp.dot(right) > 0.8, "EAST %s (%.0f, %.0f) is on the right with the bay behind" % [EAST_CAMP, camp.x, camp.y])
	_check(_sense_facing(sense, right) == "East", "EAST /sense says East facing right of the bay's north (it says %s)" % _sense_facing(sense, right))

	# MAP: the authoring frame reaches the world the same way round.
	var south := ZoneLayout.to_world(Vector2(0, -1))
	var east := ZoneLayout.to_world(Vector2(1, 0))
	_check(south.dot(to_bay) > 0.999, "MAP the map's south is towards the bay")
	_check(east.dot(right) > 0.999, "MAP the map's east is on the right facing north")
	var p := Vector2(123.5, -456.25)
	_check(ZoneLayout.to_map(ZoneLayout.to_world(p, 7.0)).is_equal_approx(p) and ZoneLayout.to_map_xz(ZoneLayout.to_world_xz(p)).is_equal_approx(p), "MAP a map point comes back from the world unchanged")
	var turned := 0
	for i in 16:
		var d := Vector2.from_angle(i * TAU / 16.0 + 0.1)
		var world_yaw := ZoneLayout.yaw_to_world(atan2(-d.x, -d.y))
		var faces := Vector3(-sin(world_yaw), 0, -cos(world_yaw))
		if faces.dot(ZoneLayout.to_world(d).normalized()) > 0.9999:
			turned += 1
	_check(turned == 16, "MAP a thing turned to a map direction faces that direction in the world (%d of 16)" % turned)
	var place := ZoneLayout.to_world_xz(ZoneLayout.place_at(EAST_CAMP))
	_check(place.distance_to(camp) <= Author.SITE_DRIFT_M, "MAP %s on the map stands at its camp (%.0f m off)" % [EAST_CAMP, place.distance_to(camp)])

	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


# +1 when the bay is at +Z of the town, -1 at -Z, 0 when neither or both.
func _bay_side(terrain: Dictionary, town: Vector2) -> int:
	var deep := {1: 0, -1: 0}
	var steps := 0
	var d := BAY_FROM
	while d <= BAY_TO:
		steps += 1
		for s in [1, -1]:
			if Exporter.ground_at(terrain, town.x, town.y + s * d) < BAY_DEPTH:
				deep[s] += 1
		d += 10.0
	for s in [1, -1]:
		if deep[s] > steps * 0.8 and deep[-s] == 0:
			return s
	return 0


# What /sense prints, as a direction word, for a body facing `dir` (world).
# A body turned rotation.y faces (-sin y, 0, -cos y).
func _sense_facing(sense: Node, dir: Vector3) -> String:
	var line: String = sense.call("query", atan2(-dir.x, -dir.z))
	return line.trim_prefix("You are facing ").trim_suffix(".")
