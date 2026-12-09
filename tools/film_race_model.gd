extends SceneTree
# A film of a race model moving in the engine, as the game mounts and drives it: one take of
# standing, walking, running, a jump on the run, slowing to a stop and a standing jump (or,
# with `--take run_jump`, the running jump alone). The
# clips are chosen and blended by the model's own RaceAnimator from how the body moves, and
# the jumps are told to it as scripts/player.gd tells them, so this is what the game shows.
# (The Blender previews show one clip at a time and cut from one to the next.)
#
# Run from a desktop session (it opens a window). The frame rate must be fixed, or the time
# a frame takes to save would count as game time:
#   godot --path . -s tools/film_race_model.gd --fixed-fps 60 -- --out <dir> [--race Gnome]
# For half speed, film at twice the ticks and play the frames back at 60 a second:
#   godot --path . -s tools/film_race_model.gd --fixed-fps 120 -- --out <dir> --ticks 120
# `--take run_jump` films the running jump alone instead: the run, a jump as each foot
# pushes off (the run has a leap off either), and one from the worst moment for it, a
# quarter of a stride from both.
# It writes <dir>/f_00001.jpg and so on, 1280 x 720: from the side on the left, from behind
# as the game's camera sees it on the right, over a chequered floor of 1 m squares (so a foot
# that slides shows). tools/blender/frames_to_mp4.py joins the frames into an MP4.
#
# For looking, not a check: tools/probe_race_animator.gd holds the rules.

const PANE := Vector2i(640, 720)
const JPG_QUALITY := 0.95
# The body's speeds and its jump, as scripts/player.gd has them (SPEED, JUMP_VELOCITY,
# GRAVITY). A walk is what a slowed character does: nothing in the game walks by choice.
const WALK_SPEED := 1.0
const RUN_SPEED := 5.0
const JUMP_UP := 7.0
const GRAVITY := 20.0
# Each camera: where it stands and what it looks at, both from the spot on the ground under
# the body. FOLLOW_JUMP is how much of a jump's height the side camera rises with him (all of
# it would hold the jumper still on the screen, none would lose him off the top). The camera
# behind rises with nearly all of it, as the game's own camera rides the body.
const SIDE_FROM := Vector3(-3.2, 0.55, 0.0)
const SIDE_AT := Vector3(0.0, 0.8, 0.0)
const BEHIND_FROM := Vector3(0.9, 1.5, 3.0)
const BEHIND_AT := Vector3(0.0, 0.6, 0.0)
const FOLLOW_JUMP := 0.5
const BEHIND_FOLLOW_JUMP := 0.85
const FLOOR_SHADER := """
shader_type spatial;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float square = mod(floor(at.x) + floor(at.z), 2.0);
	ALBEDO = mix(vec3(0.15, 0.18, 0.14), vec3(0.21, 0.25, 0.19), square);
	ROUGHNESS = 1.0;
}
"""

var _out := ""
var _race := "Gnome"
var _ticks := 60
var _take := "all"
var _dt := 1.0 / 60.0
var _frame_delta := 0.0
var _body: CharacterBody3D
var _animator: RaceAnimator
var _height := 0.0
var _panes: Array[SubViewport] = []
var _cameras: Array[Camera3D] = []
var _doing: Label
var _pace := ""                   # added to the caption when the film is not at the game's speed
var _playing: Label
var _count := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
		elif args[i] == "--race" and i + 1 < args.size():
			_race = args[i + 1]
		elif args[i] == "--ticks" and i + 1 < args.size():
			_ticks = int(args[i + 1])
		elif args[i] == "--take" and i + 1 < args.size():
			_take = args[i + 1]
	if _out == "":
		_out = OS.get_user_data_dir()
	Engine.physics_ticks_per_second = _ticks
	_dt = 1.0 / _ticks
	if _ticks == 120:
		_pace = "   (half speed)"
	elif _ticks != 60:
		_pace = "   (%.2f of full speed)" % (60.0 / _ticks)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _process(delta: float) -> bool:
	_frame_delta = delta
	return false


func _stage() -> void:
	DisplayServer.window_set_size(Vector2i(480, 270))
	# The project stretches its 2D to the window, and fonts everywhere are drawn at that
	# scale: left on, the small window would blur the captions in the panes.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.82, 0.86)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.environment.ambient_light_energy = 0.3
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -140.0, 0.0)   # from ahead and to the body's left
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	root.add_child(sun)
	var fill := DirectionalLight3D.new()                 # so the back, seen from behind, has shape
	fill.rotation_degrees = Vector3(-25.0, 50.0, 0.0)    # from behind and to the body's right
	fill.light_energy = 0.3
	root.add_child(fill)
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

	# A body with a capsule "Visual" a metre up, as the player scenes have.
	_body = CharacterBody3D.new()
	root.add_child(_body)
	var mount := MeshInstance3D.new()
	mount.mesh = CapsuleMesh.new()
	mount.position.y = 1.0
	_body.add_child(mount)
	_animator = RaceModel.apply(mount, _race)

	# Two views of the one world, each its own picture; the frame is the two side by side.
	for i in 2:
		var pane := SubViewport.new()
		pane.size = PANE
		pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(pane)
		var camera := Camera3D.new()
		camera.fov = 35.0
		pane.add_child(camera)
		camera.make_current()
		_panes.append(pane)
		_cameras.append(camera)
	_doing = _caption(_panes[0])
	_playing = _caption(_panes[1])


func _caption(pane: SubViewport) -> Label:
	var label := Label.new()
	label.position = Vector2(20.0, 18.0)
	var look := LabelSettings.new()
	var plain := SystemFont.new()             # the project's theme font is for the game's windows
	plain.font_names = PackedStringArray(["Segoe UI", "Arial", "sans-serif"])
	look.font = plain
	look.font_size = 24
	look.font_color = Color.WHITE
	look.outline_size = 5
	look.outline_color = Color(0.1, 0.12, 0.1)
	label.label_settings = look
	pane.add_child(label)
	return label


# ---- one frame ---------------------------------------------------------------

# The next physics tick: the body moves `speed` forward at the jump's height, before the
# animator reads it (its own tick comes after this signal, as it comes after the player's).
func _tick(speed: float) -> void:
	await physics_frame
	_body.global_position += Vector3.FORWARD * speed * _dt
	_place()


# The body at the jump's height, and the cameras on it.
func _place() -> void:
	_body.global_position.y = _height
	var under := Vector3(_body.global_position.x, FOLLOW_JUMP * _height, _body.global_position.z)
	_cameras[0].global_position = under + SIDE_FROM
	_cameras[0].look_at(under + SIDE_AT)
	under.y = BEHIND_FOLLOW_JUMP * _height
	_cameras[1].global_position = under + BEHIND_FROM
	_cameras[1].look_at(under + BEHIND_AT)


# That tick's picture, once it is drawn. The caption is written after the animator's own
# tick, so it names the clip this picture shows.
func _shoot() -> void:
	await process_frame
	var player: AnimationPlayer = _body.find_children("*", "AnimationPlayer", true, false)[0]
	_playing.text = "clip: %s" % _animator.current_clip()
	if player.speed_scale != 1.0:
		_playing.text += "  x %.2f" % player.speed_scale
	await RenderingServer.frame_post_draw
	var frame := Image.create(PANE.x * 2, PANE.y, false, Image.FORMAT_RGB8)
	for i in 2:
		var picture: Image = _panes[i].get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		frame.blit_rect(picture, Rect2i(Vector2i.ZERO, PANE), Vector2i(i * PANE.x, 0))
	_count += 1
	frame.save_jpg("%s/f_%05d.jpg" % [_out, _count], JPG_QUALITY)


# ---- the take ----------------------------------------------------------------

func _move(seconds: float, speed: float, doing: String) -> void:
	_doing.text = doing + _pace
	for k in roundi(seconds * _ticks):
		await _tick(speed)
		await _shoot()


# A jump as scripts/player.gd makes one: the animator is asked for a wind-up and the body
# keeps the ground for as long as it says (nothing, on the move), then leaves it, and the
# animator is told on the tick it comes down.
func _jump(speed: float, doing: String) -> void:
	_doing.text = doing + _pace
	await _tick(speed)
	var wait: float = _animator.wind_up()
	while wait > 0.5 * _dt:
		await _shoot()
		await _tick(speed)
		wait -= _dt
	# this tick leaves the ground, and rises its first step
	_animator.jumped()
	var air: float = _dt
	_height = _arc(air)
	_place()
	while true:
		if _height <= 0.0:
			_animator.landed()
		await _shoot()
		if _height <= 0.0:
			break
		air += _dt
		_height = _arc(air)
		await _tick(speed)


func _arc(air: float) -> float:
	return maxf(0.0, JUMP_UP * air - 0.5 * GRAVITY * air * air)


# Move on at `speed` until the gait in play is `share` of the way through its stride (0 as
# the left foot lands), so the next thing filmed starts from a known footfall.
func _stride_to(share: float, speed: float, doing: String) -> void:
	_doing.text = doing + _pace
	var player: AnimationPlayer = _body.find_children("*", "AnimationPlayer", true, false)[0]
	for k in 4 * _ticks:
		var length: float = player.current_animation_length
		var through: float = fposmod(player.current_animation_position / length, 1.0)
		# the share of a stride one tick covers; stop when the next tick would reach it
		if fposmod(share - through, 1.0) < 1.5 * absf(player.speed_scale) * _dt / length:
			return
		await _tick(speed)
		await _shoot()


# The whole of it: standing, walking, running, a jump on the run, slowing, a standing jump.
func _take_all() -> void:
	await _move(1.0, 0.0, "standing")
	await _move(2.5, WALK_SPEED, "walking, %.0f m/s (a slowed character)" % WALK_SPEED)
	await _move(2.5, RUN_SPEED, "running, %.0f m/s" % RUN_SPEED)
	await _jump(RUN_SPEED, "a jump on the run")
	await _move(1.5, RUN_SPEED, "running, %.0f m/s" % RUN_SPEED)
	await _move(2.0, WALK_SPEED, "slowed to a walk")
	await _move(1.2, 0.0, "standing")
	await _jump(0.0, "a standing jump")
	await _move(0.6, 0.0, "a standing jump")    # the landing
	await _move(1.4, 0.0, "standing")


# The running jump: off each foot as it pushes, then from the moment that suits neither.
func _take_run_jump() -> void:
	var clips: Dictionary = load(RaceModel.MODELS[_race]["anim"]).get_meta("clips", {})
	var leaps: Array = clips.keys().filter(func(c: String) -> bool:
		return str(clips[c].get("of_gait", "")) == "run")
	leaps.sort()
	if leaps.is_empty():
		push_error("the %s model's run has no jump of its own" % _race)
		return
	var running: String = "running, %.0f m/s" % RUN_SPEED
	await _move(1.2, RUN_SPEED, running)
	for leap: String in leaps:
		await _stride_to(float(clips[leap]["leaves_at"]), RUN_SPEED, running)
		await _jump(RUN_SPEED, "a running jump, as a foot pushes off")
		await _move(1.0, RUN_SPEED, running)
	await _stride_to(fposmod(float(clips[leaps[0]]["leaves_at"]) + 0.25, 1.0), RUN_SPEED, running)
	await _jump(RUN_SPEED, "a running jump from mid-stride (the worst moment)")
	await _move(1.2, RUN_SPEED, running)


func _run() -> void:
	if not RaceModel.MODELS.has(_race):
		push_error("no model for race %s" % _race)
		quit(2)
		return
	_stage()
	DirAccess.make_dir_recursive_absolute(_out)
	if _animator == null:
		push_error("the %s model came with no clips" % _race)
		quit(2)
		return
	# Two frames in, the frame time is known: it must be the tick, or the film runs at the
	# speed the pictures happen to save at.
	await process_frame
	await process_frame
	if absf(_frame_delta - _dt) > 0.0001:
		push_error("frames take %.4f s and a tick %.4f s: run with --fixed-fps %d" % [
				_frame_delta, _dt, _ticks])
		quit(2)
		return

	if _take == "run_jump":
		await _take_run_jump()
	else:
		await _take_all()
	print("wrote %d frames to %s (%d ticks a second)" % [_count, _out, _ticks])
	quit(0)
