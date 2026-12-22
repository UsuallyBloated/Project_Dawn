extends SceneTree

# Town lockstep check: Coldrun (docs/design/harbour_town_plan.md) is built by
# tools/blender/build_coldrun.py, which writes where the town's people stand
# and where a newcomer arrives into the manifest the game reads
# (assets/models/town/coldrun.json). Three other places must agree with it:
# the NPC nodes in scenes/world.tscn (the people the client draws and talks
# to), ZoneLayout's COLDRUN_ARRIVAL (where the client puts a body before the
# server's first Position) and the server's STARTER_SPAWN (where it really
# arrives). The server's npcs.toml is held to world.tscn by
# check_terrain_lockstep.gd, so a shopkeeper moved in the script and not in
# all four fails here or there.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_town_lockstep.gd
#   godot --headless --path . -s tools/check_town_lockstep.gd -- <server crate src dir>
#
# It reports:
#   NPC       a person in the manifest has no node in the scene, stands
#             elsewhere, or faces another way
#   ARRIVAL   the manifest, ZoneLayout and the server name different arrival
#             points
#
# Exit code 1 on any of them, 2 when a file cannot be read, 0 otherwise.

const Exporter := preload("res://tools/export_terrain.gd")
const DEFAULT_SERVER_SRC := "F:/Projects/server/crates/projectdawn-server/src"
# How far a person may stand from the manifest's spot, and how far their
# facing may turn from it (radians).
const TOLERANCE := 0.05
const FACING_TOLERANCE := 0.02


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var server_src: String = args[0] if args.size() > 0 else DEFAULT_SERVER_SRC
	var m := ZoneTown.manifest()
	if m.is_empty():
		printerr("Cannot read %s." % ZoneTown.MANIFEST_PATH)
		quit(2)
		return
	var scene := Exporter.read_scene(Exporter.WORLD_SCENE)
	if scene.has("error"):
		printerr("Cannot read %s: %s" % [Exporter.WORLD_SCENE, scene["error"]])
		quit(2)
		return
	var spawn: Variant = _server_starter_spawn(server_src.path_join("world/mod.rs"))
	if spawn == null:
		printerr("Cannot read STARTER_SPAWN from %s." % server_src.path_join("world/mod.rs"))
		quit(2)
		return

	var problems: Array[String] = []
	var service: Dictionary = m.get("service", {})
	for person in service:
		var want: Dictionary = service[person]
		var pos := ZoneTown._vec3(want["pos"])
		var facing := ZoneTown._vec3(want["facing"])
		var found := false
		for n in scene["npcs"]:
			var placed: String = n["name"]
			if placed != person and not placed.begins_with(person):
				continue
			found = true
			var xf: Transform3D = n["transform"]
			if xf.origin.distance_to(pos) > TOLERANCE:
				problems.append("NPC %s stands at %s in world.tscn, %s in the manifest" % [person, xf.origin, pos])
			var faces := -xf.basis.z.normalized()
			if faces.angle_to(facing.normalized()) > FACING_TOLERANCE:
				problems.append("NPC %s faces %s in world.tscn, %s in the manifest" % [person, faces, facing])
		if not found:
			problems.append("NPC %s is in the manifest but has no node in world.tscn" % person)

	var arrival := ZoneTown._vec3(m["arrival"])
	var layout := ZoneLayout.to_world(ZoneLayout.COLDRUN_ARRIVAL, ZoneLayout.COLDRUN_ARRIVAL_LEVEL)
	if arrival.distance_to(layout) > TOLERANCE:
		problems.append("ARRIVAL the manifest says %s, ZoneLayout %s" % [arrival, layout])
	if arrival.distance_to(spawn) > TOLERANCE:
		problems.append("ARRIVAL the manifest says %s, the server's STARTER_SPAWN %s" % [arrival, spawn])

	if problems.is_empty():
		print("Coldrun in lockstep: %d people where the manifest stands them, the arrival at %s on all three sides." % [service.size(), arrival])
		quit(0)
		return
	for p in problems:
		print(p)
	print("%d problem(s)." % problems.size())
	quit(1)


# The server's STARTER_SPAWN: `x: <n>, y: <NAME or n>, z: <n>` in its
# `pub const STARTER_SPAWN` block, a named y read from `const NAME: f32 = n;`
# in the same file. Null when it cannot be read.
func _server_starter_spawn(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return null
	var block := RegEx.create_from_string("pub const STARTER_SPAWN[^{]*\\{([^}]*)\\}").search(text)
	if block == null:
		return null
	var field := RegEx.create_from_string("(x|y|z)\\s*:\\s*([A-Za-z_]+|-?[0-9.]+)")
	var out := {}
	for f in field.search_all(block.get_string(1)):
		var v := f.get_string(2)
		if v.is_valid_float():
			out[f.get_string(1)] = v.to_float()
		else:
			var named := RegEx.create_from_string("const %s\\s*:\\s*f32\\s*=\\s*(-?[0-9.]+)" % v).search(text)
			if named == null:
				return null
			out[f.get_string(1)] = named.get_string(1).to_float()
	if out.size() != 3:
		return null
	return Vector3(out["x"], out["y"], out["z"])
