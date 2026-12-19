extends SceneTree

# Pictures of the creatures as the game draws them (RemoteEnemy with its model),
# for looking: standing in a row beside a 1.8 m post, and one at a time running
# and striking. Opens a window.
#
#   godot --path . -s tools/shot_creatures.gd -- <output dir> [name ...]

const ENEMY := "res://scenes/remote_enemy.tscn"
const SIZE := Vector2i(1800, 700)
# Every death is over by then (seconds).
const FALLEN := 3.0
var _out := ""

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var names: Array = args.slice(1) if args.size() > 1 else CreatureModels.ALL.keys()
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.64, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.66, 0.75)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.36, 0.42, 0.26)
	ground.material_override = earth
	root.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 32
	root.add_child(camera)
	camera.make_current()
	var page := 0
	for first in range(0, names.size(), 6):
		var row := names.slice(first, first + 6)
		var mobs: Array = []
		for i in row.size():
			var mob = load(ENEMY).instantiate()
			mob.mob_name = row[i]
			mob.enemy_id = 1000000000 + i
			root.add_child(mob)
			mob.set_physics_process(false)
			mob.global_position = Vector3((i - (row.size() - 1) * 0.5) * 2.6, 0, 0)
			mob.rotation.y = 0.7
			mobs.append(mob)
		camera.position = Vector3(0, 2.6, 15)
		camera.look_at(Vector3(0, 0.9, 0))
		for what in ["stand", "strike", "run", "dead"]:
			for mob in mobs:
				if mob.creature == null:
					continue
				if what == "strike":
					mob.show_swing()
				elif what == "dead":
					mob.apply_death()
			var frames: int = {"stand": 20, "strike": 10, "run": 40, "dead": 1}[what]
			for f in frames:
				if what == "run":
					for mob in mobs:
						var pace: float = mob.creature._clips["run"]["speed"] * mob.creature._scale if mob.creature else 0.0
						mob.global_position += mob.global_basis.z * pace * root.get_process_delta_time()
				await process_frame
			if what == "strike":
				mobs[0].set_targeted(true)
			if what == "dead":
				await create_timer(FALLEN).timeout
			RenderingServer.force_draw()
			root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_out, page, what])
			if what == "strike":
				for f in 60:
					await process_frame
			if what == "run":
				for i in mobs.size():
					mobs[i].global_position = Vector3((i - (mobs.size() - 1) * 0.5) * 2.6, 0, 0)
		for mob in mobs:
			mob.queue_free()
		await process_frame
		page += 1
	print("%d pages" % page)
	quit()
