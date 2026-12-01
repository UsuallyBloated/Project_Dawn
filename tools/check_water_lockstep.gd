extends SceneTree

# Water lockstep check: compares the client's still water (data/zone_layout.gd
# WATERS, map coordinates) with the server's data/waters.toml (world
# coordinates, north is -z) and prints where they disagree. The server carries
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
#   DRIFT         a water both have whose centre, level or radius differ.
#
# Exit code 1 on any of them, 2 when the server's file cannot be read, 0 when
# the two agree. Read-only. (The numbers both sides share, the draft and the
# reach, are held by tools/check_constant_lockstep.gd, and the terrain
# author's report holds each water to its [[lake]].)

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
	var server := _parse(FileAccess.get_file_as_string(path))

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

	if problems.is_empty():
		print("Waters in lockstep: %d on each side." % Layout.WATERS.size())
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
	var blocks := text.split("[[water]]")
	for bi in range(1, blocks.size()):
		var block: String = blocks[bi]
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
