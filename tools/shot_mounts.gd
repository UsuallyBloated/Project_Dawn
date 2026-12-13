extends SceneTree
# Pictures of the flying mounts (player flight, docs/design/player_flight.md):
# a RemotePlayer in its flying pose on each mount, in daylight over a plain
# ground, from three sides. Run with a window (a headless run draws nothing):
#   godot --path . -s tools/shot_mounts.gd -- --out F:/Projects/flight_renders

const REMOTE_PLAYER_SCENE := "res://scenes/remote_player.tscn"
const SIZE := Vector2i(1280, 720)

var _out := "user://mount_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	root.size = SIZE
	DirAccess.make_dir_recursive_absolute(_out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.48, 0.25)
	ground.material_override = grass
	root.add_child(ground)

	var riders := []
	for i in MountModel.KINDS.size():
		var rp = load(REMOTE_PLAYER_SCENE).instantiate()
		root.add_child(rp)
		rp.global_position = Vector3(-2.5 + i * 5.0, 2.2, 0.0)
		rp.set_pose("flying")
		rp.set_mount(MountModel.KINDS[i])
		riders.append(rp)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var views := {
		"side": Vector3(0.0, 3.5, 9.0),
		"front": Vector3(4.0, 3.2, -8.0),
		"above": Vector3(6.0, 8.0, 6.0),
	}
	for view in views:
		cam.global_position = views[view]
		cam.look_at(Vector3(0.0, 1.8, 0.0))
		for f in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := _out.path_join("mounts_%s.png" % view)
		img.save_png(path)
		print("saved " + path)
	quit(0)
