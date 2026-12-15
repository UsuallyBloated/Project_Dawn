extends SceneTree
# Great Tor author: runs the search for the Great Tor's stairs (ZoneLandmarks
# great_tor_search_stairs, seconds of work) and writes what it finds to
# data/great_tor_stairs.gd, which the world reads at load instead of searching.
# Run it after any change to the Great Tor's numbers, its site, the ground
# under it or anything the search keeps clear of, then export the obstacles
# (tools/export_obstacles.gd). tools/check_great_tor_stairs.gd fails while the
# file is not what the search gives.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/author_great_tor.gd

const ExportObstacles := preload("res://tools/export_obstacles.gd")
const DATA_PATH := "res://data/great_tor_stairs.gd"
# The numbers are written to a tenth of a millimetre, and compared to twice that.
const DIGITS := "%.4f"
const SAME_WITHIN := 0.0002


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var stairs := await search(root)
	if stairs.is_empty():
		printerr("The search found no stairs.")
		quit(1)
		return
	var f := FileAccess.open(DATA_PATH, FileAccess.WRITE)
	if f == null:
		printerr("Cannot write %s (error %d)." % [DATA_PATH, FileAccess.get_open_error()])
		quit(2)
		return
	f.store_string(render(stairs))
	f.close()
	var blocks := 0
	for stair in stairs:
		blocks += stair["steps"].size()
	print("%d stairs of %d blocks written to %s" % [stairs.size(), blocks, DATA_PATH])
	quit(0)


# The world built under `parent`, and the search run on its landmarks.
static func search(parent: Node) -> Array:
	var world := ExportObstacles.build_world(parent)
	if world == null:
		return []
	await parent.get_tree().process_frame
	var landmarks := world.get_node("Landmarks")
	return landmarks.great_tor_search_stairs(landmarks.great_tor_plan())


# The stairs as the data file's text: one row a stair, [tier, head, landing,
# blocks], each block [its root, its top, its outline's corners flat].
static func render(stairs: Array) -> String:
	var lines: Array[String] = [
		"# The Great Tor's stairs, written by tools/author_great_tor.gd: do not edit.",
		"# A row a stair: [the tier it climbs to, its head and its landing (map), its",
		"# blocks from the head down, each [root, top (world heights), corners (map,",
		"# x and z in turn)]].",
		"extends RefCounted",
		"",
		"const STAIRS := [",
	]
	for stair in stairs:
		var blocks: Array[String] = []
		for step in stair["steps"]:
			var flat: Array[String] = []
			for q in step[0]:
				flat.append(DIGITS % q.x)
				flat.append(DIGITS % q.y)
			blocks.append("[%s, %s, [%s]]" % [DIGITS % step[1], DIGITS % step[2], ", ".join(flat)])
		var head: Vector2 = stair["head"]
		var land: Vector2 = stair["land"]
		lines.append("\t[%d, [%s, %s], [%s, %s], [\n\t\t%s]]," % [stair["tier"], DIGITS % head.x, DIGITS % head.y, DIGITS % land.x, DIGITS % land.y, ",\n\t\t".join(blocks)])
	lines.append("]")
	return "\n".join(lines) + "\n"
