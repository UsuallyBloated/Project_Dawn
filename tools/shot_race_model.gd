extends SceneTree
# Pictures of a race model animating in the engine, as the game mounts and drives it:
# standing, then moving at a set speed over a chequered floor (1 m squares, so a foot
# that slides shows). No server and no character: a bare body with the model on it.
#
# Run from a desktop session (it opens a window):
#   godot --path . -s tools/shot_race_model.gd -- --out <dir> [--race Gnome] [--speed 5.0]
# Files: <dir>/race_<race>_idle.png (four moments of the idle, from the front quarter)
#        <dir>/race_<race>_run.png  (eight moments across one cycle of the gait the game
#                                    plays at that speed: from the side on top, from
#                                    behind as the game's camera sees it below)
#
# For looking, not a check: tools/probe_race_animator.gd holds the rules.

const TILE := Vector2i(360, 420)
const FLOOR_SHADER := """
shader_type spatial;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float square = mod(floor(at.x) + floor(at.z), 2.0);
	ALBEDO = mix(vec3(0.34, 0.38, 0.31), vec3(0.44, 0.49, 0.40), square);
	ROUGHNESS = 1.0;
}
"""

var _out := ""
var _race := "Gnome"
var _speed := 5.0
var _body: CharacterBody3D
var _camera: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
		elif args[i] == "--race" and i + 1 < args.size():
			_race = args[i + 1]
		elif args[i] == "--speed" and i + 1 < args.size():
			_speed = float(args[i + 1])
	if _out == "":
		_out = OS.get_user_data_dir()
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _stage() -> void:
	DisplayServer.window_set_size(TILE)
	root.size = TILE
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.82, 0.86)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.environment.ambient_light_energy = 1.0
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -140.0, 0.0)   # from ahead and to the body's left
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400.0, 400.0)
	floor_mesh.mesh = plane
	var shader := Shader.new()
	shader.code = FLOOR_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	floor_mesh.material_override = material
	root.add_child(floor_mesh)
	_camera = Camera3D.new()
	_camera.fov = 35.0
	root.add_child(_camera)
	_camera.make_current()

	# A body with a capsule "Visual" a metre up, as the player scenes have.
	_body = CharacterBody3D.new()
	root.add_child(_body)
	var mount := MeshInstance3D.new()
	mount.mesh = CapsuleMesh.new()
	mount.position.y = 1.0
	_body.add_child(mount)
	RaceModel.apply(mount, _race)


# Put the camera `offset` from the body, looking at its middle.
func _look(offset: Vector3) -> void:
	var middle: Vector3 = _body.global_position + Vector3(0.0, 0.5, 0.0)
	_camera.global_position = middle + offset
	_camera.look_at(middle)


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _strip(rows: Array) -> Image:
	var columns: int = (rows[0] as Array).size()
	var sheet := Image.create(TILE.x * columns, TILE.y * rows.size(), false, Image.FORMAT_RGBA8)
	for r in rows.size():
		for c in columns:
			var tile: Image = rows[r][c]
			tile.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(c * TILE.x, r * TILE.y))
	return sheet


func _run() -> void:
	if not RaceModel.MODELS.has(_race):
		push_error("no model for race %s" % _race)
		quit(2)
		return
	_stage()
	DirAccess.make_dir_recursive_absolute(_out)
	var dt: float = 1.0 / Engine.physics_ticks_per_second

	# standing: four moments, most of a second apart
	var idle: Array = []
	for i in 4:
		for k in 48:
			await physics_frame
		_look(Vector3(-1.1, 0.35, -2.1))
		idle.append(await _shot())
	var idle_path := "%s/race_%s_idle.png" % [_out, _race.to_lower()]
	_strip([idle]).save_png(idle_path)
	print("wrote ", idle_path)

	# moving: up to speed first, then eight moments spread over one cycle of whatever
	# gait the animator chose for the speed
	for k in 40:
		_body.global_position += Vector3.FORWARD * _speed * dt
		await physics_frame
	var player: AnimationPlayer = _body.find_children("*", "AnimationPlayer", true, false)[0]
	var cycle: float = player.current_animation_length / maxf(player.speed_scale, 0.01)
	var apart: int = maxi(1, roundi(cycle / dt / 8.0))
	print("playing ", player.current_animation, " at ", snappedf(player.speed_scale, 0.01),
		" times its own rate: a cycle every ", snappedf(cycle, 0.001), " s")
	var side: Array = []
	var behind: Array = []
	for i in 8:
		for k in apart:
			_body.global_position += Vector3.FORWARD * _speed * dt
			await physics_frame
		_look(Vector3(-2.6, 0.2, 0.0))
		side.append(await _shot())
		_look(Vector3(0.8, 0.9, 2.6))
		behind.append(await _shot())
	var run_path := "%s/race_%s_run.png" % [_out, _race.to_lower()]
	_strip([side, behind]).save_png(run_path)
	print("wrote ", run_path)
	quit(0)
