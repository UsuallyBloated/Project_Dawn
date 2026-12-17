extends SceneTree

# Water lockstep check: compares the client's still water, rivers and seas
# (data/zone_layout.gd WATERS, RIVERS and SEAS, map coordinates) with the server's
# data/waters.toml (world coordinates, north is -z) and prints where they
# disagree. The server carries
# every swimmer and keeps land creatures to the shore by its own waters, and
# the client draws the surface and predicts its own body by its own: a water
# on one side alone is either drawn and walked under, or swum unseen.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_water_lockstep.gd
#   godot --headless --path . -s tools/check_water_lockstep.gd -- <the server's data dir>
#
# It reports:
#   CLIENT-ONLY   a water in ZoneLayout.WATERS the server does not have.
#   SERVER-ONLY   a water in waters.toml the client does not draw.
#   DRIFT         a water both have whose centre, level or radius differ, or a
#                 river both have whose width or any point (where, its level,
#                 its current) differs, or a sea both have whose level or any
#                 point of its outline or its open sea's differs.
#
# Exit code 1 on any of them, 2 when the server's file cannot be read, 0 when
# the two agree. Read-only. (The numbers both sides share, the draft and the
# reach, are held by tools/check_constant_lockstep.gd, and the terrain
# author's report holds each water to its [[lake]] and each river to its
# [[river]].)

const DEFAULT_SERVER_DATA := "F:/Projects/server/crates/projectdawn-server/data"
const Layout := preload("res://data/zone_layout.gd")
const TOLERANCE := 0.001


func _initialize() -> void:
	var data_dir := DEFAULT_SERVER_DATA
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		data_dir = args[0]
	var path := data_dir.path_join("waters.toml")
	if not FileAccess.file_exists(path):
		printerr("No waters.toml at %s (wrong path, or a server from before water)." % path)
		quit(2)
		return
	# A Windows checkout holds the file with CRLF line ends; the sea parser looks
	# for a bare newline after an outline's closing bracket.
	var text := FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	var server := _parse(text)
	var server_rivers := _parse_rivers(text)

	var problems: Array[String] = []
	var seen := {}
	for water in Layout.WATERS:
		var water_name: String = water["name"]
		seen[water_name] = true
		if not server.has(water_name):
			problems.append("CLIENT-ONLY  %s is in ZoneLayout.WATERS and not in waters.toml" % water_name)
			continue
		var theirs: Dictionary = server[water_name]
		var centre := Layout.to_world_xz(water["center"])
		if absf(centre.x - theirs["x"]) > TOLERANCE or absf(centre.y - theirs["z"]) > TOLERANCE:
			problems.append("DRIFT        %s: centre (%.3f, %.3f) here, (%.3f, %.3f) on the server (world x, z)" % [
				water_name, centre.x, centre.y, theirs["x"], theirs["z"]])
		for key in ["level", "radius"]:
			if absf(float(water[key]) - float(theirs[key])) > TOLERANCE:
				problems.append("DRIFT        %s: %s %.3f here, %.3f on the server" % [
					water_name, key, float(water[key]), float(theirs[key])])
	for water_name in server:
		if not seen.has(water_name):
			problems.append("SERVER-ONLY  %s is in waters.toml and not in ZoneLayout.WATERS" % water_name)

	var seen_rivers := {}
	for river in Layout.RIVERS:
		var river_name: String = river["name"]
		seen_rivers[river_name] = true
		if not server_rivers.has(river_name):
			problems.append("CLIENT-ONLY  %s is in ZoneLayout.RIVERS and not in waters.toml" % river_name)
			continue
		var theirs: Dictionary = server_rivers[river_name]
		if absf(float(river["width"]) - float(theirs["width"])) > TOLERANCE:
			problems.append("DRIFT        %s: width %.3f here, %.3f on the server" % [river_name, float(river["width"]), float(theirs["width"])])
		var ours: Array = river["points"]
		var their_points: Array = theirs["points"]
		if ours.size() != their_points.size():
			problems.append("DRIFT        %s: %d points here, %d on the server" % [river_name, ours.size(), their_points.size()])
			continue
		for i in ours.size():
			var a: Dictionary = ours[i]
			var b: Dictionary = their_points[i]
			var w := Layout.to_world_xz(a["at"])
			if absf(w.x - float(b["x"])) > TOLERANCE or absf(w.y - float(b["z"])) > TOLERANCE \
					or absf(float(a["level"]) - float(b["level"])) > TOLERANCE \
					or absf(float(a["speed"]) - float(b["speed"])) > TOLERANCE:
				problems.append("DRIFT        %s point %d: (%.3f, %.3f) level %.3f speed %.3f here, (%.3f, %.3f) level %.3f speed %.3f on the server (world x, z)" % [
					river_name, i, w.x, w.y, float(a["level"]), float(a["speed"]),
					float(b["x"]), float(b["z"]), float(b["level"]), float(b["speed"])])
	for river_name in server_rivers:
		if not seen_rivers.has(river_name):
			problems.append("SERVER-ONLY  %s is in waters.toml and not in ZoneLayout.RIVERS" % river_name)

	var server_seas := _parse_seas(text)
	var seen_seas := {}
	for sea in Layout.SEAS:
		var sea_name: String = sea["name"]
		seen_seas[sea_name] = true
		if not server_seas.has(sea_name):
			problems.append("CLIENT-ONLY  %s is in ZoneLayout.SEAS and not in waters.toml" % sea_name)
			continue
		var theirs: Dictionary = server_seas[sea_name]
		if absf(float(sea["level"]) - float(theirs["level"])) > TOLERANCE:
			problems.append("DRIFT        %s: level %.3f here, %.3f on the server" % [sea_name, float(sea["level"]), float(theirs["level"])])
		for key in ["outline", "open_sea"]:
			var ours: Array = sea[key]
			var their_points: Array = theirs[key]
			if ours.size() != their_points.size():
				problems.append("DRIFT        %s: %d %s points here, %d on the server" % [sea_name, ours.size(), key, their_points.size()])
				continue
			for i in ours.size():
				var w := Layout.to_world_xz(ours[i])
				var t: Vector2 = their_points[i]
				if absf(w.x - t.x) > TOLERANCE or absf(w.y - t.y) > TOLERANCE:
					problems.append("DRIFT        %s: %s point %d is (%.3f, %.3f) here, (%.3f, %.3f) on the server (world x, z)" % [
						sea_name, key, i, w.x, w.y, t.x, t.y])
	for sea_name in server_seas:
		if not seen_seas.has(sea_name):
			problems.append("SERVER-ONLY  %s is in waters.toml and not in ZoneLayout.SEAS" % sea_name)

	if problems.is_empty():
		print("Waters in lockstep: %d waters, %d rivers and %d seas on each side." % [Layout.WATERS.size(), Layout.RIVERS.size(), Layout.SEAS.size()])
		quit(0)
		return
	for line in problems:
		print(line)
	print("%d problem(s)." % problems.size())
	quit(1)


# The [[water]] tables of the server's file, by name: x, z (world), level, radius.
static func _parse(text: String) -> Dictionary:
	var out := {}
	var name_re := RegEx.create_from_string("(?m)^name\\s*=\\s*\"([^\"]*)\"")
	var centre_re := RegEx.create_from_string("(?m)^center\\s*=\\s*\\[\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*\\]")
	var level_re := RegEx.create_from_string("(?m)^level\\s*=\\s*(-?[\\d.]+)")
	var radius_re := RegEx.create_from_string("(?m)^radius\\s*=\\s*(-?[\\d.]+)")
	for block in _blocks(text, "[[water]]"):
		var nm := name_re.search(block)
		var cm := centre_re.search(block)
		var lm := level_re.search(block)
		var rm := radius_re.search(block)
		if nm == null or cm == null or lm == null or rm == null:
			continue
		out[nm.get_string(1)] = {
			"x": float(cm.get_string(1)), "z": float(cm.get_string(2)),
			"level": float(lm.get_string(1)), "radius": float(rm.get_string(1)),
		}
	return out


# The [[river]] tables of the server's file, by name: width, and each point's
# x, z (world), level and speed, in order.
static func _parse_rivers(text: String) -> Dictionary:
	var out := {}
	var name_re := RegEx.create_from_string("(?m)^name\\s*=\\s*\"([^\"]*)\"")
	var width_re := RegEx.create_from_string("(?m)^width\\s*=\\s*(-?[\\d.]+)")
	var point_re := RegEx.create_from_string("\\{\\s*at\\s*=\\s*\\[\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*\\]\\s*,\\s*level\\s*=\\s*(-?[\\d.]+)\\s*,\\s*speed\\s*=\\s*(-?[\\d.]+)\\s*\\}")
	for block in _blocks(text, "[[river]]"):
		var nm := name_re.search(block)
		var wm := width_re.search(block)
		if nm == null or wm == null:
			continue
		var points: Array = []
		for m in point_re.search_all(block):
			points.append({
				"x": float(m.get_string(1)), "z": float(m.get_string(2)),
				"level": float(m.get_string(3)), "speed": float(m.get_string(4)),
			})
		out[nm.get_string(1)] = {"width": float(wm.get_string(1)), "points": points}
	return out


# The [[sea]] tables of the server's file, by name: level, and the outline's
# and the open sea's points (world x, z), in order.
static func _parse_seas(text: String) -> Dictionary:
	var out := {}
	var name_re := RegEx.create_from_string("(?m)^name\\s*=\\s*\"([^\"]*)\"")
	var level_re := RegEx.create_from_string("(?m)^level\\s*=\\s*(-?[\\d.]+)")
	var point_re := RegEx.create_from_string("\\[\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*\\]")
	for block in _blocks(text, "[[sea]]"):
		var nm := name_re.search(block)
		var lm := level_re.search(block)
		if nm == null or lm == null:
			continue
		var lists := {"outline": [], "open_sea": []}
		for key in lists:
			var at := block.find("\n" + key)
			if at < 0:
				continue
			var close := block.find("]\n", block.find("=", at) + 1)
			for m in point_re.search_all(block.substr(at, close + 1 - at)):
				lists[key].append(Vector2(float(m.get_string(1)), float(m.get_string(2))))
		out[nm.get_string(1)] = {"level": float(lm.get_string(1)), "outline": lists["outline"], "open_sea": lists["open_sea"]}
	return out


# The text of every table headed `header`, each up to the next table of any kind.
static func _blocks(text: String, header: String) -> Array[String]:
	var out: Array[String] = []
	var at := text.find(header)
	while at >= 0:
		var start := at + header.length()
		var next := text.find("[[", start)
		out.append(text.substr(start, (next if next >= 0 else text.length()) - start))
		at = text.find(header, start)
	return out
