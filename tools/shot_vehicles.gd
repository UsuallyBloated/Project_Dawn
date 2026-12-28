extends SceneTree
# Pictures of the vehicles (docs/design/vehicles.md): each kind resting on a
# plain ground with a seated RemotePlayer in every seat, in daylight, from
# three sides and from above. A boat is drawn afloat: a sheet of water lies
# round it at its waterline (its base the kind's draft under it), and it gets
# three more pictures (from above, from astern, and with its oars pulling). A
# kind with a deck stands by itself, with people about it and in every seat,
# and is looked at all round, from the deck and from the cabin.
# Run with a window (a headless run draws nothing), hidden while somebody plays:
#   .\tools\run_hidden.ps1 tools/shot_vehicles.gd --out F:\Projects\flight_renders [--only airship] [--night] [--race Gnome]
#
# This is how to look at a model after changing it (no two faces in one plane, a
# rider sitting on the seat and not in it). The riders are the plain capsule a
# race without a model is drawn as, unless --race names one that has one.

const REMOTE_PLAYER_SCENE := "res://scenes/remote_player.tscn"
const SIZE := Vector2i(1280, 720)
# How far apart the vehicles stand, m.
const SPACING := 7.0
# The sheet of water round a boat, m across and along.
const WATER_SHEET := Vector2(6.6, 11.0)
# Where a kind with a deck stands, well away from the row of small ones.
const SHIP_AT := Vector3(0.0, 0.0, 90.0)
# Who is about its deck: [where, facing (degrees), pose].
const ON_DECK := [
	[Vector3(-1.5, 1.6, 2.6), 200.0, "standing"], [Vector3(-0.7, 1.6, 3.2), 60.0, "standing"],
	[Vector3(1.3, 1.6, -1.6), -90.0, "standing"], [Vector3(-0.3, 1.6, -6.4), 0.0, "standing"],
	[Vector3(0.2, 1.6, 0.6), -70.0, "standing"], [Vector3(-1.75, 1.6, -0.2), 90.0, "sitting"],
	[Vector3(-1.3, 2.5, 5.1), 20.0, "standing"]]

var _out := "user://vehicle_shots"
var _only := ""
var _night := false
var _race := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
		if args[i] == "--only" and i + 1 < args.size():
			_only = args[i + 1]
		if args[i] == "--race" and i + 1 < args.size():
			_race = args[i + 1]
		if args[i] == "--night":
			_night = true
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
	if _night:
		sun.light_energy = 0.12
		sun.light_color = Color(0.6, 0.7, 1.0)
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.03, 0.04, 0.08)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.25, 0.3, 0.45)
		env.environment.ambient_light_energy = 0.5
		root.get_node("/root/TimeOfDay").set_process(false)
		root.get_node("/root/TimeOfDay").time_of_day = 0.0
		PieceModels.glass().emission_energy_multiplier = 1.6
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400.0, 400.0)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.48, 0.25)
	ground.material_override = grass
	root.add_child(ground)

	var kinds: Array = VehicleDefinitions.ALL.filter(func(k: Dictionary) -> bool:
		return not VehicleDefinitions.has_deck(k) and (_only == "" or k["id"] == _only))
	var ships: Array = VehicleDefinitions.ALL.filter(func(k: Dictionary) -> bool:
		return VehicleDefinitions.has_deck(k) and (_only == "" or k["id"] == _only))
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
			if _race != "":
				rp.race = _race
			root.add_child(rp)
			# A still picture: the body is put in its seat once, and its own
			# interpolation (which has no Positions to draw from) left out.
			rp.set_physics_process(false)
			rp.global_position = VehicleDefinitions.seat_world(kind, n, at, 0.0)
			rp.set_pose("sitting")

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	for i in ships.size():
		await _shoot_ship(ships[i], SHIP_AT + Vector3(40.0 * i, 0.0, 0.0), cam)
	if kinds.is_empty():
		quit(0)
		return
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

# A ship with people about her deck: from all round, from her deck, from her
# cabin and from the wheel.
func _shoot_ship(kind: Dictionary, at: Vector3, cam: Camera3D) -> void:
	var model := VehicleModel.build(kind["id"])
	root.add_child(model)
	model.global_position = at
	model.way = 0.6
	for n in VehicleDefinitions.seat_count(kind):
		if n % 3 != 1:
			_somebody(VehicleDefinitions.seat_world(kind, n, at, 0.0), 0.0, VehicleModel.seat_pose(kind["id"], n), n)
	for i in ON_DECK.size():
		_somebody(at + ON_DECK[i][0], deg_to_rad(ON_DECK[i][1]), ON_DECK[i][2], 20 + i)
	_somebody(at + Vector3(4.6, 0.0, 2.6), 1.4, "standing", 30)
	var views := {
		"side": [Vector3(21.0, 5.5, 0.0), Vector3(0.0, 5.8, 0.0)],
		"bow": [Vector3(11.0, 4.5, -17.0), Vector3(0.0, 5.6, -1.0)],
		"quarter": [Vector3(-12.0, 7.0, 17.0), Vector3(0.0, 5.0, 0.0)],
		"astern": [Vector3(2.0, 3.8, 18.0), Vector3(0.0, 5.0, 0.0)],
		"below": [Vector3(8.0, 0.8, -9.0), Vector3(0.0, 3.0, 0.0)],
		"waist": [Vector3(7.5, 5.6, 4.6), Vector3(0.0, 2.4, 1.0)],
		"gangway": [Vector3(6.6, 1.9, 5.6), Vector3(2.0, 1.9, 2.8)],
		"foredeck": [Vector3(-4.6, 5.2, -9.4), Vector3(0.0, 2.2, -3.2)],
		"from_wheel": [Vector3(0.6, 4.6, 7.4), Vector3(0.0, 3.0, -1.0)],
		"wheel": [Vector3(1.9, 4.0, 3.6), Vector3(0.0, 3.1, 5.6)],
		"cabin": [Vector3(0.75, 3.3, 1.55), Vector3(-0.5, 2.3, -1.0)],
		"deck_forward": [Vector3(0.9, 3.2, 3.6), Vector3(0.0, 2.6, -4.0)],
	}
	for view in views:
		cam.global_position = at + views[view][0]
		cam.look_at(at + views[view][1])
		await _shoot("ship_%s_%s%s.png" % [kind["id"], view, "_night" if _night else ""])


func _somebody(at: Vector3, facing: float, pose: String, number: int) -> void:
	var rp = load(REMOTE_PLAYER_SCENE).instantiate()
	rp.player_name = ""
	rp.race = "Gnome" if number % 3 != 0 or pose == "riding" else "Human"
	root.add_child(rp)
	rp.set_physics_process(false)
	rp.global_position = at
	rp.rotation.y = facing
	rp.set_pose(pose)


# One picture of what the camera sees, a few frames after it was set.
func _shoot(file: String) -> void:
	for f in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(file)
	root.get_texture().get_image().save_png(path)
	print("saved " + path)
