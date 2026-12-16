extends SceneTree
# Pictures of the vehicles (docs/design/vehicles.md): each kind resting on a
# plain ground with a seated RemotePlayer in every seat, in daylight, from
# three sides and from above. A boat is drawn afloat: a sheet of water lies
# round it at its waterline (its base the kind's draft under it), and it gets
# three more pictures (from above, from astern, and with its oars pulling).
# Run with a window (a headless run draws nothing):
#   godot --path . -s tools/shot_vehicles.gd -- --out F:/Projects/flight_renders
#
# The models are placeholders built in code (scripts/vehicle_model.gd); this
# is how to look at one after changing it (no two faces in one plane, a rider
# sitting on the seat and not in it).

const REMOTE_PLAYER_SCENE := "res://scenes/remote_player.tscn"
const SIZE := Vector2i(1280, 720)
# How far apart the vehicles stand, m.
const SPACING := 7.0
# The sheet of water round a boat, m across and along.
const WATER_SHEET := Vector2(6.6, 11.0)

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
	var models := {}
	for i in kinds.size():
		var kind: Dictionary = kinds[i]
		var at := Vector3((i - (kinds.size() - 1) * 0.5) * SPACING, 0.0, 0.0)
		var model := VehicleModel.build(kind["id"])
		root.add_child(model)
		model.global_position = at
		models[kind["id"]] = model
		if VehicleDefinitions.is_boat(kind):
			var sheet := MeshInstance3D.new()
			var water := PlaneMesh.new()
			water.size = WATER_SHEET
			sheet.mesh = water
			var blue := StandardMaterial3D.new()
			blue.albedo_color = Color(0.20, 0.42, 0.62, 0.6)
			blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sheet.material_override = blue
			root.add_child(sheet)
			sheet.global_position = at + Vector3(0.0, float(kind["draft"]), 0.0)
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
	# Each kind close up, from its left front; a boat, being long, from
	# further off, and then from above, from astern and under oars.
	for i in kinds.size():
		var kind: Dictionary = kinds[i]
		var at := Vector3((i - (kinds.size() - 1) * 0.5) * SPACING, 0.0, 0.0)
		var boat := VehicleDefinitions.is_boat(kind)
		var close := {"": [Vector3(-3.6, 2.4, -4.4), Vector3(0.0, 1.3, 0.0)]}
		if boat:
			close = {
				"": [Vector3(-4.6, 3.0, -5.6), Vector3(0.0, 0.8, 0.0)],
				"_above": [Vector3(0.01, 8.5, 0.6), Vector3(0.0, 0.0, 0.0)],
				"_astern": [Vector3(2.6, 2.3, 6.4), Vector3(0.0, 0.8, 0.0)],
				"_low": [Vector3(-5.5, 0.9, 1.0), Vector3(0.0, 0.7, 0.0)],
			}
		for tag in close:
			cam.global_position = at + close[tag][0]
			cam.look_at(at + close[tag][1])
			await _shoot("vehicle_%s%s.png" % [kind["id"], tag])
		if boat:
			# Under way: the oars take up the stroke over half a second.
			(models[kind["id"]] as VehicleModel).way = 1.0
			cam.global_position = at + Vector3(-4.6, 3.0, -5.6)
			cam.look_at(at + Vector3(0.0, 0.8, 0.0))
			for f in 50:
				await process_frame
			await _shoot("vehicle_%s_rowing.png" % kind["id"])
			cam.global_position = at + Vector3(0.01, 8.5, 0.6)
			cam.look_at(at)
			for f in 22:
				await process_frame
			await _shoot("vehicle_%s_rowing_above.png" % kind["id"])
	quit(0)

# One picture of what the camera sees, a few frames after it was set.
func _shoot(file: String) -> void:
	for f in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(file)
	root.get_texture().get_image().save_png(path)
	print("saved " + path)
