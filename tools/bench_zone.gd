extends SceneTree

# What the zone costs to draw: the GPU and CPU render time per frame at a few
# places, averaged over FRAMES frames each, with the draw calls and triangles.
# Opens a window (the headless renderer draws nothing). Close other programs.
#
#   godot --path . -s tools/bench_zone.gd [-- hide=near|mid|far|shadows ...] [places=<how many>]
#       [quality=low|medium|high] [hour=<0 to 24>]
#
# It draws at one graphics quality on every machine (medium without quality=),
# whatever the machine's own setting is.

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const SIZE := Vector2i(1600, 900)
const SETTLE := 40
const FRAMES := 120
# [name, eye (height over the ground), look at], world coordinates; with a true
# after them the heights are the world's own (a room upstairs, a roof).
const PLACES := [
	["the lowlands from Hide Rack", Vector3(-600, 1.8, -190), Vector3(-300, 10, -60)],
	["the House of Names", Vector3(1100, 2.0, -1040), Vector3(1100, 14, -1260)],
	["the deep wood", Vector3(-1460, 1.8, -620), Vector3(-1200, 4, -560)],
	["Coldrun market", Vector3(-822, 1.7, 739), Vector3(-820, 18, 690)],
	["Coldrun quay", Vector3(-760, 1.7, 788), Vector3(-900, 4, 780)],
	["Coldrun upper street", Vector3(-760, 1.7, 690), Vector3(-880, 18, 670)],
	["in Brom's shop", Vector3(-834.6, 9.8, 717.0), Vector3(-834.6, 9.5, 730.0), true],
	["in the inn's common room", Vector3(-896.0, 9.9, 722.0), Vector3(-886.0, 9.3, 715.0), true],
	["the keep's roof, over the town", Vector3(-830, 63.4, 525.0), Vector3(-830, 8, 740), true],
	["over the whole zone", Vector3(0, 300, 1200), Vector3(0, 0, -600)],
]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var started := Time.get_ticks_msec()
	var world := (load(WORLD_SCENE) as PackedScene).instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	current_scene = world
	print("zone built in %d ms" % (Time.get_ticks_msec() - started))
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	var places := PLACES.size()
	var quality := GraphicsQuality.MEDIUM
	var hour := 10.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("places="):
			places = int(arg.substr(7))
		elif arg.begins_with("quality="):
			quality = GraphicsQuality.NAMES.find(arg.substr(8).capitalize())
			if quality < 0:
				printerr("quality= takes low, medium or high")
				quit(2)
				return
		elif arg.begins_with("hour="):
			hour = float(arg.substr(5))
		elif arg == "hide=shadows":
			(world.get_node("Sun") as DirectionalLight3D).shadow_enabled = false
		elif arg.begins_with("hide="):
			for node in world.get_node("Flora").get_children():
				if String(node.name).contains("_%s_" % arg.substr(5)):
					node.visible = false
	(world.get_node("Light") as ZoneLight).put_on(quality)
	var clock := root.get_node_or_null("TimeOfDay")
	if clock != null:
		clock.paused = true
		clock.time_of_day = hour / 24.0
		clock._find_world_nodes()
	print("%s quality at %04.1f, on %s" % [GraphicsQuality.NAMES[quality], hour, RenderingServer.get_video_adapter_name()])
	var terrain: TerrainMesh = world.get_node("TerrainMesh")
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for place in PLACES.slice(0, places):
		var eye: Vector3 = place[1]
		var at: Vector3 = place[2]
		if place.size() == 3:
			eye.y += terrain.height_at(eye.x, eye.z)
			at.y += terrain.height_at(at.x, at.z)
		camera.look_at_from_position(eye, at)
		for i in SETTLE:
			await process_frame
		while not (world.get_node("Grass") as ZoneGrass).settled():
			await process_frame
		var gpu := 0.0
		var cpu := 0.0
		for i in FRAMES:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		print("%-31s gpu %5.2f ms  cpu %5.2f ms  draws %5d  triangles %.2f M" % [place[0], gpu / FRAMES, cpu / FRAMES,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	quit()
