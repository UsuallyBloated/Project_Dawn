extends SceneTree
# Pictures of the vehicles (docs/design/vehicles.md): each kind resting on a
# plain ground with a seated RemotePlayer in every seat, in daylight, from
# three sides and from above. Run with a window (a headless run draws
# nothing):
#   godot --path . -s tools/shot_vehicles.gd -- --out F:/Projects/flight_renders
#
# The models are placeholders built in code (scripts/vehicle_model.gd); this
# is how to look at one after changing it (no two faces in one plane, a rider
# sitting on the seat and not in it).

const REMOTE_PLAYER_SCENE := "res://scenes/remote_player.tscn"
const SIZE := Vector2i(1280, 720)
# How far apart the vehicles stand, m.
const SPACING := 7.0

var _out := "user://vehicle_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	root.size = SIZE
	# A small window blurs every viewport's text and edges when the content
	# scale is on: draw at the window's own size.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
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
	plane.size = Vector2(80.0, 80.0)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.48, 0.25)
	ground.material_override = grass
	root.add_child(ground)

	var kinds: Array = VehicleDefinitions.ALL
	for i in kinds.size():
		var kind: Dictionary = kinds[i]
		var at := Vector3((i - (kinds.size() - 1) * 0.5) * SPACING, 0.0, 0.0)
		var model := VehicleModel.build(kind["id"])
		root.add_child(model)
		model.global_position = at
		for n in VehicleDefinitions.seat_count(kind):
			var rp = load(REMOTE_PLAYER_SCENE).instantiate()
			rp.player_name = "seat %d" % (n + 1)
			root.add_child(rp)
			# A still picture: the body is put in its seat once, and its own
			# interpolation (which has no Positions to draw from) left out.
			rp.set_physics_process(false)
			rp.global_position = VehicleDefinitions.seat_world(kind, n, at, 0.0)
			rp.set_pose("sitting")

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var views := {
		"side": Vector3(0.0, 2.6, 13.0),
		"front": Vector3(5.0, 2.8, -12.0),
		"rear_quarter": Vector3(-9.0, 4.0, 10.0),
		"above": Vector3(0.5, 16.0, 6.0),
	}
	for view in views:
		cam.global_position = views[view]
		cam.look_at(Vector3(0.0, 1.4, 0.0))
		for f in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := _out.path_join("vehicles_%s.png" % view)
		img.save_png(path)
		print("saved " + path)
	# Each kind close up, from its left front.
	for i in kinds.size():
		var at := Vector3((i - (kinds.size() - 1) * 0.5) * SPACING, 0.0, 0.0)
		cam.global_position = at + Vector3(-3.6, 2.4, -4.4)
		cam.look_at(at + Vector3(0.0, 1.3, 0.0))
		for f in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("vehicle_%s.png" % kinds[i]["id"])
		root.get_texture().get_image().save_png(path)
		print("saved " + path)
	quit(0)
