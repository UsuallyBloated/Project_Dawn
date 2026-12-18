extends SceneTree

# Sky benchmark: loads scenes/world.tscn's scenery the way tools/shoot_zone.gd
# does, points a camera at the sky at a given hour and prints the GPU time a
# frame takes, averaged over a few hundred frames. Run it on two checkouts to
# compare an old sky with a new one. It opens a window, since the headless
# renderer draws nothing.
#
#   godot --path . -s tools/bench_sky.gd -- <hour> [day] [x,y,z:x,y,z] [the Marches' sky, 0 to 1] [its design, 0 to 2]

const WORLD_SCENE := "res://scenes/world.tscn"
const SIZE := Vector2i(1600, 900)
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const WARM_FRAMES := 90
const FRAMES := 300

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hour := 23.0 if args.is_empty() else float(args[0])
	var day := 14.0 if args.size() < 2 else float(args[1])
	var eye := Vector3(0, 12, 0)
	var at := Vector3(0, 260, 300)
	if args.size() >= 3:
		var ends: PackedStringArray = args[2].split(":")
		var e := ends[0].split_floats(",")
		var t := ends[1].split_floats(",")
		eye = Vector3(e[0], e[1], e[2])
		at = Vector3(t[0], t[1], t[2])
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var world := (load(WORLD_SCENE) as PackedScene).instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			node.free()
	root.add_child(world)
	current_scene = world
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	camera.global_position = eye
	camera.look_at(at)
	var clock := root.get_node_or_null("TimeOfDay")
	if clock != null:
		clock.paused = true
		clock.time_of_day = hour / 24.0
		if "day_override" in clock:
			clock.day_override = day
		if args.size() >= 4:
			clock.marches_sky = float(args[3])
		if args.size() >= 5:
			clock.marches_design = clampi(int(args[4]), 0, 2)
		clock._find_world_nodes()
		clock._apply()
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i in WARM_FRAMES:
		await process_frame
	var gpu := 0.0
	var cpu := 0.0
	for i in FRAMES:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	print("BENCH hour=%.2f day=%.0f gpu_ms=%.3f cpu_ms=%.3f fps=%.1f" % [hour, day, gpu / FRAMES, cpu / FRAMES, Engine.get_frames_per_second()])
	quit(0)
