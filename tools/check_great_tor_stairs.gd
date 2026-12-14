extends SceneTree
# Great Tor stairs check: the stairs the world reads (data/great_tor_stairs.gd)
# are the ones the search finds now (tools/author_great_tor.gd), so a change to
# the Great Tor, its site or the ground under it cannot leave the climb on old
# stairs that may stand in the cliff or the air. Every number to within
# SAME_WITHIN.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_great_tor_stairs.gd
# Exit code 1 when the file is stale: run tools/author_great_tor.gd.

const Author := preload("res://tools/author_great_tor.gd")
const ZoneLandmarksScript := preload("res://scripts/zone/zone_landmarks.gd")


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var found: Array = await Author.search(root)
	var held: Array = ZoneLandmarksScript.great_tor_stairs_from_data()
	var fails := 0
	if found.is_empty():
		printerr("FAIL  SEARCH the search found no stairs")
		fails += 1
	elif found.size() != held.size():
		printerr("FAIL  STALE the search finds %d stairs, the file holds %d" % [found.size(), held.size()])
		fails += 1
	else:
		for i in found.size():
			if not _same(found[i], held[i]):
				printerr("FAIL  STALE stair %d (to tier %d) is not the one the search finds" % [i, found[i]["tier"]])
				fails += 1
	if fails == 0:
		var blocks := 0
		for stair in held:
			blocks += stair["steps"].size()
		print("ok    STAIRS the file's %d stairs of %d blocks are the search's" % [held.size(), blocks])
	else:
		printerr("Run tools/author_great_tor.gd, then tools/export_obstacles.gd.")
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)


func _same(a: Dictionary, b: Dictionary) -> bool:
	if a["tier"] != b["tier"] or a["steps"].size() != b["steps"].size():
		return false
	if not _near(a["head"], b["head"]) or not _near(a["land"], b["land"]):
		return false
	for s in a["steps"].size():
		var x: Array = a["steps"][s]
		var y: Array = b["steps"][s]
		if absf(x[1] - y[1]) > Author.SAME_WITHIN or absf(x[2] - y[2]) > Author.SAME_WITHIN or x[0].size() != y[0].size():
			return false
		for c in x[0].size():
			if not _near(x[0][c], y[0][c]):
				return false
	return true


func _near(p: Vector2, q: Vector2) -> bool:
	return absf(p.x - q.x) <= Author.SAME_WITHIN and absf(p.y - q.y) <= Author.SAME_WITHIN
