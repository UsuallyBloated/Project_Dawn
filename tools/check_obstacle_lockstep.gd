extends SceneTree

# Obstacle lockstep check: the zone's obstacle data is one file held three
# times, and all three must be the same bytes.
#
#   SCENERY  what the scenery bakes to now (scripts/zone/zone_obstacle_bake.gd)
#            is the client's data/zone_obstacles.bin: nobody moved a wall or
#            the ground without exporting.
#   SERVER   the client's file is the server's data/obstacles.bin: the body
#            the client draws stops where the server stops it.
#   ROOMS    the list of Coldrun's rooms beside the server's file
#            (town_rooms.txt) is the town's own list, with this file's hash: the
#            server's proof walks to the rooms there are.
#   SAME     a second bake gives the same bytes: every machine exports the
#            same file.
#   LOADS    the file loads as the game loads it.
#   EXPORT   export_presets.cfg ships the file, and the zone's kinds of ground
#            (data/valley/kinds.bin): neither is a Godot resource, so
#            an export leaves them out unless the include filter names them.
#   CAMERA   the camera's blockers (scripts/zone/zone_camera_blockers.gd) are
#            on a layer the player's body does not read: the one set of
#            physics shapes made from the scenery stops the camera and
#            nothing else.
#
# The server moves every player, so a client holding different obstacles
# shows a body stopping at things the server walks it through, and the next
# correction pulls it through them (invariant L2).
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_obstacle_lockstep.gd
#   godot --headless --path . -s tools/check_obstacle_lockstep.gd -- <path to the server's obstacles.bin>
#
# Fix a FAIL with tools/export_obstacles.gd and commit both files.
# Exit code 1 on any FAIL, 2 when a file or the scene cannot be read, 0 otherwise.

const Exporter := preload("res://tools/export_obstacles.gd")
const EXPORT_PRESETS := "res://export_presets.cfg"

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var server_path: String = Exporter.DEFAULT_SERVER_OUTPUT
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		server_path = args[0]

	var held := FileAccess.get_file_as_bytes(ZoneObstacles.FILE_PATH)
	if held.is_empty():
		printerr("Cannot read %s: run tools/export_obstacles.gd." % ZoneObstacles.FILE_PATH)
		quit(2)
		return
	var served := FileAccess.get_file_as_bytes(server_path)
	if served.is_empty():
		printerr("Cannot read the server's file at %s." % server_path)
		quit(2)
		return
	var world := Exporter.build_world(root)
	if world == null:
		printerr("Cannot load %s." % Exporter.WORLD_SCENE)
		quit(2)
		return
	await process_frame

	var first := ZoneObstacleBake.bake(world)
	if first.has("error"):
		printerr("Cannot bake the obstacles: %s" % first["error"])
		quit(2)
		return
	var baked: PackedByteArray = first["bytes"]
	_check(baked == held, "SCENERY the scenery bakes to the client's file (%d prisms, %d bytes)%s" % [
		first["count"], baked.size(), "" if baked == held else ": the scenery or the ground changed since the last export"])
	_check(held == served, "SERVER the client's file is the server's (%s)%s" % [
		server_path, "" if held == served else ": the two repos hold different exports"])
	# (Git may have given the checkout Windows line ends.)
	var listed := FileAccess.get_file_as_string(server_path.get_base_dir().path_join(Exporter.ROOMS_FILE)).replace("\r\n", "\n")
	var problem: Array = []
	var loaded := ZoneObstacles.load_file(ZoneObstacles.FILE_PATH, problem)
	_check(loaded != null and not listed.is_empty() and listed == Exporter.room_list(loaded.hash_hex()),
		"ROOMS the server's list of the town's rooms is the town's (%d)" % listed.count("\nspot "))
	var second: PackedByteArray = ZoneObstacleBake.bake(world)["bytes"]
	_check(second == baked, "SAME a second bake gives the same bytes")

	_check(loaded != null, "LOADS the file loads%s" % ("" if loaded != null else ": " + ", ".join(problem)))
	if loaded != null:
		print("      %d prisms, hash %s (the server's boot line prints the same twelve digits)" % [loaded.size(), loaded.hash_hex()])

	var presets := FileAccess.get_file_as_string(EXPORT_PRESETS)
	for path: String in [ZoneObstacles.FILE_PATH, ZoneGround.PATH]:
		var shipped := 0
		var preset_count := 0
		for line in presets.split("\n"):
			if line.begins_with("include_filter="):
				preset_count += 1
				if line.contains(path.get_file()) or line.contains("*.bin"):
					shipped += 1
		_check(preset_count > 0 and shipped == preset_count, "EXPORT every export preset's include filter ships %s (%d of %d)" % [path.get_file(), shipped, preset_count])

	var player: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	_check(player.collision_mask & ZoneCameraBlockers.LAYER == 0 and player.collision_layer & ZoneCameraBlockers.LAYER == 0,
		"CAMERA the player's body neither reads nor sits on the camera blockers' layer (mask %d, layer %d)" % [player.collision_mask, player.collision_layer])
	player.free()
	var blockers := ZoneCameraBlockers.ensure(world)
	var body := world.get_node_or_null(ZoneCameraBlockers.NODE_NAME) as StaticBody3D
	_check(body != null and body.collision_layer == ZoneCameraBlockers.LAYER and body.collision_mask == 0 and blockers > 50,
		"CAMERA the blockers are built on their own layer alone (%d solids)" % blockers)

	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
