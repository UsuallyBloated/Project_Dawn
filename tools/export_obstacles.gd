extends SceneTree

# Obstacle exporter (docs/design/obstacle_collision.md): builds
# scenes/world.tscn's ground and scenery headless, bakes every solid into the
# zone's obstacle data (scripts/zone/zone_obstacle_bake.gd), and writes the
# same bytes twice: the client's data/zone_obstacles.bin and the server's
# data/obstacles.bin. The server moves every body, so the two files must be
# one file; tools/check_obstacle_lockstep.gd (in check_all.ps1) fails when
# they are not, or when the scenery has changed since they were written.
#
# Beside the server's file it writes town_rooms.txt, the list of Coldrun's
# rooms (assets/models/town/insides.json) the server's own proof walks a body
# to (world/rooms_content.rs). It names the obstacle file it goes with.
#
# Run from the client repo root after any change to the scenery or the ground:
#   godot --headless --path . -s tools/export_obstacles.gd
#   godot --headless --path . -s tools/export_obstacles.gd -- <path to the server's obstacles.bin>
#
# Commit both files, each in its own repo, with the change that moved them.
# On a feature branch pass the server worktree's path: the default is the
# deploy checkout.

const DEFAULT_SERVER_OUTPUT := "F:/Projects/server/crates/projectdawn-server/data/obstacles.bin"
const WORLD_SCENE := "res://scenes/world.tscn"
const ROOMS_FILE := "town_rooms.txt"
# The route map (docs/design/mob_navigation.md) is a map of the ground with
# what stands on it: it is made again after this, in the server repo.
const ROUTES_REMINDER := "Now make the server's route map again, in the server repo:\n  cargo run --release -p projectdawn-server --bin make_routes -- --out crates/projectdawn-server/data/routes.bin"
# Nodes of the world scene that are not scenery and need a running game.
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var server_path := DEFAULT_SERVER_OUTPUT
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		server_path = args[0]

	var world := build_world(root)
	if world == null:
		printerr("Cannot load %s." % WORLD_SCENE)
		quit(2)
		return
	await process_frame
	var started := Time.get_ticks_msec()
	var baked := ZoneObstacleBake.bake(world)
	if baked.has("error"):
		printerr("Cannot bake the obstacles: %s" % baked["error"])
		quit(2)
		return
	var bytes: PackedByteArray = baked["bytes"]
	# Read the file back as the game will, so a file the loader refuses is
	# never written.
	var problem: Array = []
	var loaded := ZoneObstacles.from_bytes(bytes, problem)
	if loaded == null:
		printerr("The baked data does not load: %s" % ", ".join(problem))
		quit(2)
		return
	for path in [ProjectSettings.globalize_path(ZoneObstacles.FILE_PATH), server_path]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			printerr("Cannot open %s for writing (error %d)." % [path, FileAccess.get_open_error()])
			quit(2)
			return
		f.store_buffer(bytes)
		f.close()
		print("Wrote %s" % path)
	print("%d prisms (%d stand in a body's way, %d block sight, %d doors), %d bytes, hash %s, baked in %d ms" % [
		baked["count"], baked["walk"], baked["sight"], baked["doors"], bytes.size(), loaded.hash_hex(), Time.get_ticks_msec() - started])
	var rooms_path := server_path.get_base_dir().path_join(ROOMS_FILE)
	var rooms := room_list(loaded.hash_hex())
	var list := FileAccess.open(rooms_path, FileAccess.WRITE)
	if rooms.is_empty() or list == null:
		printerr("Cannot write the town's rooms to %s." % rooms_path)
		quit(2)
		return
	list.store_string(rooms)
	list.close()
	print("Wrote %s (%d rooms and landings)" % [rooms_path, rooms.count("\nspot ")])
	var sources: Dictionary = baked["sources"]
	var names := sources.keys()
	names.sort()
	for source in names:
		print("  %-12s %d" % [source, sources[source]])
	print(ROUTES_REMINDER)
	quit(0)


# Every place in Coldrun a body must be able to walk to, a building at a time:
# its box on the ground (x0 z0 x1 z1), then a point on the floor of each of
# its rooms, landings and walks. For the server's proof; "" when the town's
# rooms cannot be read.
static func room_list(obstacle_hash: String) -> String:
	var rooms: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZoneInsides.MANIFEST_PATH))
	if not (rooms is Dictionary):
		return ""
	var lines := PackedStringArray([
		"# Written by tools/export_obstacles.gd (client repo) beside obstacles.bin. Do not edit.",
		"obstacles " + obstacle_hash,
	])
	for inside: Dictionary in rooms["insides"]:
		var from: Array = inside["from"]
		var to: Array = inside["to"]
		lines.append("building %s %.4f %.4f %.4f %.4f" % [inside["name"], from[0], from[2], to[0], to[2]])
		for spot: Array in inside["spots"]:
			var at: Array = spot[1]
			lines.append("spot %.4f %.4f %.4f %s" % [at[0], at[1], at[2], spot[0]])
	return "\n".join(lines) + "\n"


# The world scene with its scenery built and nothing that needs a running
# game, added under `parent`; null when the scene cannot be loaded. Static so
# the lockstep check builds the same thing.
static func build_world(parent: Node) -> Node:
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		return null
	var world := packed.instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	parent.add_child(world)
	return world
