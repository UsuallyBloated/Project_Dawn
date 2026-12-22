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
# quarter of a stride from both. `--take strafe` films the run in each of the eight ways
# the keys can send a body that keeps facing ahead (round the circle, then from the left
# straight to the right, then a jump on the way), with the left picture taken from in
# front of him. `--take turn` films him turned on the spot, as the mouse turns a standing
# body: to each side at the clip's own rate, slowly, quickly, a flick each way, and a turn
# that goes straight into a run. Its left picture is from a camera that stays put, low and
# in front, over a floor of 20 cm squares (so a foot that moves over the ground shows); its
# right picture is from behind and turns with him, as the game's camera does.
# `--take crouch` films him crouched: still, moving, turned, and in and out of it.
# `--take swim` films him in deep water: treading, swimming slow and fast, diving, coming up,
# swimming to the side and backing up (the backstroke).
# `--take combat` films the combat stance: taken up, swung from, run out of, turned in,
# dropped, and another player's body taking it from a swing seen. `--take strike` films each
# swing from the stance with its step (push off, step in, hop back), then auto-attack with the
# swings picked at random. `--take hit` films him struck: light and hard, in the stance, a
# flurry, mid-swing and on the run. `--take shoot` films bow shots: standing, from the combat
# stance, on the run, at a walk, and another player's body seen shooting. `--take ride` films
# him astride a placeholder mount fitted to the notes' saddle: still, carried slow and fast,
# stopped, a swing and a bow shot from the saddle.
# `--take slope` films him on a hill (a plane at SLOPE_DEGREES): standing, walking and running
# up it, standing and backing down it, then across it, his feet put on the ground by
# scripts/race_foot_ik.gd.
# `--take sit`, `death`, `swing` and `cast` film him sitting down and getting up, dying and
# revived, swinging each hand, and casting (a bar, an instant spell, a cast broken off, a song
# on the run), each as the player scripts tell the animator.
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
const CROUCH_SPEED := 2.5     # player.gd's CROUCH_SPEED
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
# The first camera for a take about which way he runs: in front of him and to his left,
# so the turn of his hips, chest and head shows.
const FRONT_FROM := Vector3(-0.9, 1.5, -3.0)
const FRONT_AT := Vector3(0.0, 0.6, 0.0)
# The first camera for a take about his feet as he turns on the spot: low, in front and to
# one side, and staying where it is while he turns.
const FEET_FROM := Vector3(-1.5, 0.75, -2.0)
const FEET_AT := Vector3(0.0, 0.38, 0.0)
# Sitting: the first camera low at his front left quarter, where the arms and the knees show.
const SIT_FROM := Vector3(-2.1, 0.7, -1.7)
const SIT_AT := Vector3(0.0, 0.36, 0.15)
# Dying: the first camera at his left side, wide enough for a body lying behind where it stood.
const DEATH_FROM := Vector3(-3.6, 0.7, 0.45)
const DEATH_AT := Vector3(0.0, 0.4, 0.45)
# Swinging: the first camera in front of him and to his right, where the main hand shows.
const SWING_FROM := Vector3(1.5, 1.1, -2.6)
const SWING_AT := Vector3(0.0, 0.55, 0.0)
# Swimming: the first camera off to his side and a little above the surface, the floor sunk
# to make deep water, and the slowest and fastest a swimmer goes (player.gd: SPEED times the
# Swimming skill's share, 35% to 70%).
const SWIM_FROM := Vector3(-3.0, 1.9, 0.9)
const SWIM_AT := Vector3(0.0, 1.0, 0.0)
const SWIM_BED := -2.5
const SWIM_SLOW := 1.75
const SWIM_FAST := 3.5
const FOLLOW_JUMP := 0.5
# The hill of `--take slope`, degrees.
const SLOPE_DEGREES := 20.0
const BEHIND_FOLLOW_JUMP := 0.85
const FLOOR_SHADER := """
shader_type spatial;
uniform float cell = 1.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float square = mod(floor(at.x / cell) + floor(at.z / cell), 2.0);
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
var _way := Vector3.FORWARD       # the way the body goes; it faces -Z (its left at -X) all take
var _first_from := SIDE_FROM      # the first camera's place and aim
var _first_at := SIDE_AT
var _spin := 0.0                  # degrees a second the body is being turned to its left
var _behind_turns := false        # whether the camera behind turns with the body, as the game's does
var _floor: ShaderMaterial
var _height := 0.0
var _slope := Vector2.ZERO        # the ground's rise per metre along x and along z (a hill), 0 for level
var _follow := FOLLOW_JUMP        # how much of the body's height each camera follows
var _follow_behind := BEHIND_FOLLOW_JUMP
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
	_floor = material
	root.add_child(floor_mesh)

	# A body with a capsule "Visual" a metre up, as the player scenes have.
	_body = CharacterBody3D.new()
	root.add_child(_body)
	var mount := MeshInstance3D.new()
	mount.mesh = CapsuleMesh.new()
	mount.position.y = 1.0
	_body.add_child(mount)
	_animator = RaceModel.apply(mount, _race)
	if _animator != null:
		_animator.variety = false     # each hand's first swing, unless a take says otherwise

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

# The next physics tick: the body moves `speed` along its way at the jump's height, before
# the animator reads it (its own tick comes after this signal, as it comes after the player's).
func _tick(speed: float) -> void:
	await physics_frame
	_body.global_position += _way * speed * _dt
	_body.rotation.y += deg_to_rad(_spin) * _dt
	_place()


# The body at the jump's height over the ground, and the cameras on it.
func _place() -> void:
	var ground: float = _ground_at(_body.global_position.x, _body.global_position.z)
	_body.global_position.y = ground + _height
	var under := Vector3(_body.global_position.x, ground + _follow * _height, _body.global_position.z)
	_cameras[0].global_position = under + _first_from
	_cameras[0].look_at(under + _first_at)
	under.y = ground + _follow_behind * _height
	var round_by: float = _body.rotation.y if _behind_turns else 0.0
	_cameras[1].global_position = under + BEHIND_FROM.rotated(Vector3.UP, round_by)
	_cameras[1].look_at(under + BEHIND_AT.rotated(Vector3.UP, round_by))


# That tick's picture, once it is drawn. The caption is written after the animator's own
# tick, so it names the clip this picture shows.
func _shoot() -> void:
	await process_frame
	var player: AnimationPlayer = _body.find_children("*", "AnimationPlayer", true, false)[0]
	_playing.text = "clip: %s" % _animator.current_clip()
	if _animator.laid_over() != &"":
		_playing.text += "  with %s over it" % _animator.laid_over()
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


# The ground's height under a point: level at 0, or the hill of `--take slope`.
func _ground_at(x: float, z: float) -> float:
	return x * _slope.x + z * _slope.y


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


# Run `way` (as the body's own keys send it: it goes on facing -Z) for `seconds`.
func _go(way: Vector3, seconds: float, doing: String) -> void:
	_way = way.normalized()
	await _move(seconds, RUN_SPEED, doing)


# Which way he runs: the eight ways the keys can send a body that keeps facing ahead, taken
# round the circle; then from the left straight to the right, and a jump on the way.
func _take_strafe() -> void:
	_first_from = FRONT_FROM
	_first_at = FRONT_AT
	var left := Vector3.LEFT
	var right := Vector3.RIGHT
	var ahead := Vector3.FORWARD
	var back := Vector3.BACK
	await _move(0.5, 0.0, "standing, facing away from the right-hand camera")
	await _go(ahead, 1.2, "running ahead (W)")
	await _go(ahead + left, 1.3, "ahead and to his left (W + A)")
	await _go(left, 1.8, "to his left (A)")
	await _go(back + left, 1.3, "back and to his left (S + A)")
	await _go(back, 1.0, "backing up (S)")
	await _go(back + right, 1.3, "back and to his right (S + D)")
	await _go(right, 1.8, "to his right (D)")
	await _go(ahead + right, 1.3, "ahead and to his right (W + D)")
	await _go(ahead, 0.8, "running ahead (W)")
	await _go(left, 1.0, "to his left (A)")
	await _go(right, 1.2, "straight over to his right (D)")
	await _jump(RUN_SPEED, "a jump on the way")
	await _go(right, 0.8, "to his right (D)")
	await _move(0.8, 0.0, "standing")


# Turn the standing body `rate` degrees a second to its left (less than 0, to its right)
# for `seconds`, as the mouse turns it.
func _turn(rate: float, seconds: float, doing: String) -> void:
	_spin = rate
	await _move(seconds, 0.0, doing)
	_spin = 0.0


# Turned on the spot: to each side at the clip's own rate, slowly, quickly, a flick of the
# mouse each way, and a turn that goes straight into a run.
func _take_turn() -> void:
	_first_from = FEET_FROM
	_first_at = FEET_AT
	_behind_turns = true
	_floor.set_shader_parameter("cell", 0.2)
	await _move(0.8, 0.0, "standing (the floor's squares are 20 cm)")
	await _turn(120.0, 3.0, "turning to his left, 120 degrees a second")
	await _move(1.0, 0.0, "standing")
	await _turn(-120.0, 3.0, "turning to his right, 120 degrees a second")
	await _move(1.0, 0.0, "standing")
	await _turn(60.0, 2.0, "slowly to his left, 60 degrees a second")
	await _turn(240.0, 1.5, "quickly to his left, 240 degrees a second")
	await _move(1.0, 0.0, "standing")
	await _turn(-450.0, 0.2, "a flick of the mouse: 90 degrees to his right")
	await _move(1.0, 0.0, "standing")
	await _turn(450.0, 0.2, "a flick to his left")
	await _move(1.0, 0.0, "standing")
	await _turn(180.0, 0.6, "turning to his left, 180 degrees a second")
	_way = -_body.global_basis.z
	await _move(1.2, RUN_SPEED, "and off at a run the way he faces")
	await _move(0.8, 0.0, "standing")


# He sits and gets up as scripts/player.gd tells the animator: on the tick the body's state
# changes, with the body standing where it is.
func _sit(seated: bool, seconds: float, doing: String) -> void:
	_animator.set_seated(seated)
	await _move(seconds, 0.0, doing)


func _take_sit() -> void:
	_first_from = SIT_FROM
	_first_at = SIT_AT
	await _move(1.0, 0.0, "standing")
	await _sit(true, 2.0, "sitting down, and sitting")
	# what he does now and then while he sits, each shown once (in the game: one every
	# 1 to 3 loops of the seat, drawn at random)
	for fidget: StringName in [&"sit_look_round", &"sit_look_up"]:
		_animator.look_after(1, fidget)
		while _animator.current_clip() != fidget:
			await _move(_dt * 1.5, 0.0, "sitting")
		while _animator.current_clip() == fidget:
			await _move(_dt * 1.5, 0.0, "sitting: now and then he looks round or looks up")
	await _move(0.6, 0.0, "sitting")
	await _sit(false, 1.4, "getting up")
	await _move(0.6, 0.0, "standing")
	await _sit(true, 2.4, "sitting down again")
	_animator.set_seated(false)
	await _move(1.2, RUN_SPEED, "running off from where he sat")
	await _move(0.8, 0.0, "standing")
	await _sit(true, 0.25, "starting to sit")
	await _sit(false, 1.2, "told to stand before he is half way down")


# He crouches as scripts/player.gd tells the animator (its CROUCHING state, at CROUCH_SPEED):
# still, moving, turned, standing up into the run and dropping back into a crouch on the move.
func _take_crouch() -> void:
	_first_from = SIT_FROM
	_first_at = SIT_AT
	await _move(1.0, 0.0, "standing")
	_animator.set_crouched(true)
	await _move(2.5, 0.0, "crouching")
	await _move(2.4, CROUCH_SPEED, "moving crouched, 2.5 m/s")
	await _move(1.2, 0.0, "crouching")
	await _turn(120.0, 1.5, "turned where he crouches")
	_way = -_body.global_basis.z
	await _move(1.6, CROUCH_SPEED, "moving crouched the way he faces")
	_animator.set_crouched(false)
	await _move(1.2, RUN_SPEED, "standing up into the run")
	_animator.set_crouched(true)
	await _move(1.2, CROUCH_SPEED, "dropping into a crouch on the move")
	await _move(1.2, 0.0, "crouching")
	_animator.set_crouched(false)
	await _move(1.2, 0.0, "standing up")


# Swimming: the floor sunk to make deep water and a surface laid FLOAT_DRAFT over the body's
# place, where a floating body is held (scripts/player.gd), so he swims as he would in a lake.
# He treads water, swims at the slowest and the fastest a swimmer goes, dives, comes up,
# swims to his left and backs up, as the body tells the animator; the body moves in three
# dimensions (`_swim_go`).
func _take_swim() -> void:
	_first_from = SWIM_FROM
	_first_at = SWIM_AT
	_follow = 1.0                 # he dives well under: both cameras go with him
	_follow_behind = 1.0
	for child in root.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).material_override == _floor:
			(child as MeshInstance3D).position.y = SWIM_BED
	var water := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(400.0, 400.0)
	water.mesh = sheet
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.22, 0.42, 0.58, 0.62)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.2
	water.material_override = look
	water.position.y = ZoneLayout.FLOAT_DRAFT
	root.add_child(water)
	_animator.set_swimming(true)
	await _swim_go(Vector3.FORWARD, 2.5, 0.0, "treading water")
	await _swim_go(Vector3.FORWARD, 3.0, SWIM_SLOW, "swimming, %.2f m/s (no Swimming skill)" % SWIM_SLOW)
	await _swim_go(Vector3.FORWARD, 2.4, SWIM_FAST, "swimming, %.2f m/s (all the skill)" % SWIM_FAST)
	await _swim_go(Vector3.FORWARD, 1.6, 0.0, "drifting to a stop")
	await _swim_go(Vector3(0.0, -1.0, -1.0), 2.2, SWIM_SLOW, "diving")
	await _swim_go(Vector3(0.0, 1.0, -1.0), 2.2, SWIM_SLOW, "coming back up")
	await _swim_go(Vector3.LEFT, 2.4, SWIM_SLOW, "swimming to his left")
	await _swim_go(Vector3.BACK, 3.0, SWIM_SLOW, "backing up: the backstroke")
	await _swim_go((Vector3.BACK + Vector3.LEFT).normalized(), 2.0, SWIM_SLOW, "backing up to his left")
	await _swim_go(Vector3.FORWARD, 2.0, 0.0, "treading water")


# Astride a mount: the body carried RIDE_HEIGHT over the floor, and under it a placeholder
# mount of plain shapes fitted to the notes' saddle (a barrel whose top is `ride_seat` under his
# soles and `ride_width` across, a neck and head ahead, four legs to the floor). The game's
# mounts are drawn by the mount's own model; this only shows where the saddle is.
const RIDE_HEIGHT := 0.95
const RIDE_FROM := Vector3(-3.0, 0.9, -0.6)
const RIDE_AT := Vector3(0.0, 0.4, 0.0)

func _take_ride() -> void:
	_first_from = RIDE_FROM
	_first_at = RIDE_AT
	_follow = 1.0
	_follow_behind = 1.0
	_height = RIDE_HEIGHT
	var notes: Resource = load(RaceModel.MODELS[_race]["anim"])
	var seat: float = float(notes.get_meta("ride_seat", -0.06))
	var radius: float = 0.5 * float(notes.get_meta("ride_width", 0.42))
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.45, 0.33, 0.22)
	var mount := Node3D.new()
	_body.add_child(mount)
	var barrel := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = radius
	shape.height = 1.4
	barrel.mesh = shape
	barrel.material_override = hide
	barrel.rotation.x = PI / 2.0
	barrel.position = Vector3(0.0, seat - radius, 0.05)
	mount.add_child(barrel)
	var neck := MeshInstance3D.new()
	var neck_shape := CapsuleMesh.new()
	neck_shape.radius = 0.11
	neck_shape.height = 0.7
	neck.mesh = neck_shape
	neck.material_override = hide
	neck.rotation.x = -0.6
	neck.position = Vector3(0.0, seat + 0.05, -0.72)
	mount.add_child(neck)
	var head := MeshInstance3D.new()
	var head_shape := BoxMesh.new()
	head_shape.size = Vector3(0.18, 0.18, 0.36)
	head.mesh = head_shape
	head.material_override = hide
	head.position = Vector3(0.0, seat + 0.3, -1.0)
	mount.add_child(head)
	var leg_length: float = RIDE_HEIGHT + seat - radius
	for x in [-0.12, 0.12]:
		for z in [-0.45, 0.5]:
			var leg := MeshInstance3D.new()
			var leg_shape := CylinderMesh.new()
			leg_shape.top_radius = 0.06
			leg_shape.bottom_radius = 0.045
			leg_shape.height = leg_length
			leg.mesh = leg_shape
			leg.material_override = hide
			leg.position = Vector3(x, seat - radius - 0.5 * leg_length, z)
			mount.add_child(leg)
	_animator.set_riding(true)
	await _move(2.5, 0.0, "astride a mount, sitting still")
	await _move(3.0, WALK_SPEED * 1.5, "carried along: he leans in")
	await _move(2.5, 8.0, "carried fast")
	await _move(2.0, 0.0, "stopped")
	await _swing(false, 1.2, 0.0, "a swing from the saddle")
	await _bow_shot(1.6, 0.0, "a bow shot from the saddle")
	await _move(1.5, 0.0, "sitting still")


# On a hill: the floor tilted, the body kept on it (`_place`), and the model's foot solve
# told where the ground is, as the zone's terrain would tell it in the game.
func _take_slope() -> void:
	var feet := _body.find_children("RaceFootIK", "", true, false)
	if not feet.is_empty():
		(feet[0] as RaceFootIK).ground_fn = func(x: float, z: float, _highest: float) -> float: return _ground_at(x, z)
	var floor_mesh: MeshInstance3D
	for child in root.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).material_override == _floor:
			floor_mesh = child
	var rise: float = tan(deg_to_rad(SLOPE_DEGREES))
	floor_mesh.rotation = Vector3(deg_to_rad(SLOPE_DEGREES), 0.0, 0.0)
	_slope = Vector2(0.0, -rise)
	_place()
	await _move(2.0, 0.0, "standing on a %.0f degree hill, facing up it" % SLOPE_DEGREES)
	await _move(2.5, WALK_SPEED, "walking up it")
	await _move(2.0, RUN_SPEED, "running up it")
	await _move(1.5, 0.0, "standing")
	_way = Vector3.BACK
	await _move(1.6, RUN_SPEED, "backing down it")
	await _move(1.5, 0.0, "standing, facing up it")
	_way = Vector3.FORWARD
	floor_mesh.rotation = Vector3(0.0, 0.0, deg_to_rad(SLOPE_DEGREES))
	_slope = Vector2(rise, 0.0)
	_place()
	await _move(2.0, 0.0, "standing across the hill, uphill to his right")
	await _move(2.5, WALK_SPEED, "walking across it")
	await _move(2.0, RUN_SPEED, "running across it")
	await _move(1.5, 0.0, "standing")
	_slope = Vector2.ZERO
	floor_mesh.rotation = Vector3.ZERO
	_place()
	await _move(1.5, 0.0, "level ground again")


# The body moved `speed` metres a second along `way` (up and down too) for `seconds`.
func _swim_go(way: Vector3, seconds: float, speed: float, doing: String) -> void:
	var dir := way.normalized()
	_doing.text = doing + _pace
	for k in roundi(seconds * _ticks):
		await physics_frame
		_body.global_position += Vector3(dir.x, 0.0, dir.z) * speed * _dt
		_height += dir.y * speed * _dt
		_place()
		await _shoot()


# He dies and lives again as the player scripts tell the animator; a body that dies stops
# where it is.
func _take_death() -> void:
	_first_from = DEATH_FROM
	_first_at = DEATH_AT
	await _move(1.0, 0.0, "standing")
	_animator.died()
	await _move(3.4, 0.0, "killed where he stands: the knees go, he pitches forward")
	_animator.revived()
	await _move(1.0, 0.0, "revived (in the game he is at his bind point by now)")
	await _move(1.0, RUN_SPEED, "running")
	_animator.died()
	await _move(2.8, 0.0, "killed on the run: he collapses")
	_animator.revived()
	await _move(0.8, 0.0, "revived")
	await _sit(true, 1.8, "sitting")
	_animator.died()
	await _move(2.8, 0.0, "killed where he sits: back from the seat")


# He swings as the player scripts tell the animator: on the tick the swing goes out to the
# server, whatever the body is doing.
func _swing(offhand: bool, seconds: float, speed: float, doing: String, which: StringName = &"") -> void:
	_animator.swing(offhand, which)
	await _move(seconds, speed, doing)


# The combat stance: standing, then auto-attack on (the stance), swings from it, a run and
# a stop in it, a turn on the spot, auto-attack off; then another player's body, which takes
# the stance from a swing seen and drops it after COMBAT_HOLD.
func _take_combat() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(1.5, 0.0, "standing")
	_animator.set_combat(true)
	await _move(3.5, 0.0, "auto-attack on: the combat stance")
	await _swing(false, 0.9, 0.0, "a swing from it")
	await _swing(true, 0.9, 0.0, "the off hand")
	await _move(1.0, 0.0, "the stance")
	await _move(1.5, RUN_SPEED, "running in combat")
	await _move(1.5, 0.0, "stopping: the stance again")
	_spin = 90.0
	await _move(1.2, 0.0, "turned on the spot")
	_spin = 0.0
	await _move(1.5, 0.0, "the stance")
	_animator.set_combat(false)
	await _move(2.0, 0.0, "auto-attack off: the idle")
	_animator.swing_seen()
	await _move(RaceAnimator.COMBAT_HOLD + 0.3, 0.0, "another player's body, a swing seen")
	await _move(2.0, 0.0, "and the stance dropped")


func _take_strike() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(0.8, 0.0, "standing")
	_animator.set_combat(true)
	await _move(1.5, 0.0, "auto-attack on: the combat stance")
	await _swing(false, 1.5, 0.0, "the chop: push off, step in, hop back", &"swing_r")
	await _swing(false, 1.5, 0.0, "the hack", &"swing_r_hack")
	await _swing(false, 1.8, 0.0, "the overhead: hop in, over-commit, hop out", &"swing_r_over")
	await _swing(true, 1.4, 0.0, "the off hand: the thrust", &"swing_l")
	await _swing(true, 1.4, 0.0, "the off hand: the uppercut", &"swing_l_hook")
	# auto-attack as it plays: the dice pick each swing, a blow every 1.4 seconds
	_animator.variety = true
	seed(7)
	for i: int in 8:
		await _swing(false, 1.4, 0.0, "auto-attack: picked at random")
	_animator.variety = false
	await _swing(false, 0.35, 0.0, "two weapons: the main hand")
	await _swing(true, 1.4, 0.0, "two weapons: the off hand, mid-step")
	await _swing(false, 0.25, 0.0, "a swing, and moving off mid-step")
	await _move(1.0, RUN_SPEED, "running: no step, the run under the swing")
	await _move(1.0, 0.0, "the stance")
	_animator.set_combat(false)
	await _move(1.0, 0.0, "auto-attack off")


func _hit(hard: bool, seconds: float, speed: float, doing: String) -> void:
	_animator.hit_taken(hard)
	await _move(seconds, speed, doing)


func _take_hit() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(1.0, 0.0, "standing")
	_animator.variety = true
	seed(3)
	await _hit(false, 1.0, 0.0, "a light hit")
	await _hit(false, 1.0, 0.0, "another")
	await _hit(false, 1.0, 0.0, "another")
	await _hit(true, 1.4, 0.0, "a hard hit")
	_animator.set_combat(true)
	await _move(1.0, 0.0, "in the combat stance")
	await _hit(false, 1.0, 0.0, "a light hit in the stance")
	await _hit(true, 1.4, 0.0, "a hard hit in the stance")
	for i: int in 5:
		await _hit(false, 0.25, 0.0, "a flurry of light hits, a quarter second apart")
	await _move(1.0, 0.0, "the stance")
	await _swing(false, 0.15, 0.0, "struck mid-swing: the swing keeps his arms", &"swing_r")
	await _hit(true, 1.4, 0.0, "struck mid-swing: the swing keeps his arms")
	_animator.set_combat(false)
	await _move(0.6, RUN_SPEED, "running")
	await _hit(false, 0.9, RUN_SPEED, "a light hit on the run")
	await _hit(true, 1.2, RUN_SPEED, "a hard hit on the run")
	await _move(1.0, 0.0, "standing")
	_animator.variety = false


func _bow_shot(seconds: float, speed: float, doing: String) -> void:
	_animator.shoot()
	await _move(seconds, speed, doing)


func _take_shoot() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(1.0, 0.0, "standing")
	await _bow_shot(1.6, 0.0, "a bow shot: draw, hold, let go")
	await _bow_shot(1.6, 0.0, "and again")
	_animator.set_combat(true)
	await _move(1.0, 0.0, "auto-attack on: the combat stance")
	for i: int in 3:
		await _bow_shot(1.2, 0.0, "from the stance he turns sideways to shoot, hips and feet too")
	await _move(0.6, RUN_SPEED, "running")
	await _bow_shot(1.2, RUN_SPEED, "a shot on the run: only the upper body turns")
	await _move(0.6, WALK_SPEED, "walking")
	await _bow_shot(1.3, WALK_SPEED, "a shot at a walk")
	_animator.set_combat(false)
	await _move(1.2, 0.0, "auto-attack off")
	_animator.shot_seen()
	await _move(1.6, 0.0, "another player's body, a shot seen from afar")


func _take_swing() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(0.8, 0.0, "standing")
	await _swing(false, 1.3, 0.0, "a swing of the main hand: he drops into the combat stance")
	await _swing(false, 1.3, 0.0, "and again")
	await _swing(true, 1.2, 0.0, "a swing of the off hand")
	# two weapons: each hand on its own timer, here a third of a second apart
	await _swing(false, 0.35, 0.0, "two weapons: the main hand")
	await _swing(true, 1.0, 0.0, "two weapons: the off hand, before the main hand's swing is over")
	await _swing(false, 0.35, 0.0, "two weapons: the main hand")
	await _swing(true, 1.2, 0.0, "two weapons: the off hand")
	await _move(0.6, RUN_SPEED, "running")
	await _swing(false, 1.0, RUN_SPEED, "a swing of the main hand on the run")
	await _swing(true, 1.0, RUN_SPEED, "a swing of the off hand on the run")
	_way = Vector3.LEFT
	await _move(0.5, RUN_SPEED, "running to his left")
	await _swing(false, 1.0, RUN_SPEED, "a swing while running to his left")
	_way = Vector3.FORWARD
	await _move(0.5, WALK_SPEED, "walking")
	await _swing(false, 1.1, WALK_SPEED, "a swing at a walk")
	await _move(0.4, 0.0, "standing")
	await _sit(true, 1.6, "sitting")
	# the game stands a seated body that swings: both on the same tick
	_animator.set_seated(false)
	await _swing(false, 1.6, 0.0, "a swing from the seat: he gets up swinging")
	await _move(0.4, 0.0, "standing")


# Sitting down and getting up alone, for a film at half speed.
func _take_sit_close() -> void:
	_first_from = SIT_FROM
	_first_at = SIT_AT
	await _move(0.8, 0.0, "standing")
	await _sit(true, 1.6, "sitting down")
	await _sit(false, 1.2, "getting up")
	await _move(0.6, 0.0, "standing")


# He casts as the player scripts tell the animator: the hands at work from the moment a
# spell's bar starts, the release as it goes off (an instant spell is the release alone),
# or the cast broken off.
func _take_cast() -> void:
	_first_from = SWING_FROM
	_first_at = SWING_AT
	await _move(0.8, 0.0, "standing")
	_animator.cast_begun()
	await _move(2.5, 0.0, "a spell with a 2.5 second bar: the casting stance, knees bent")
	_animator.cast_released()
	await _move(1.5, 0.0, "the spell goes off")
	_animator.cast_released()
	await _move(1.5, 0.0, "an instant spell")
	_animator.cast_begun()
	await _move(1.2, 0.0, "a spell begun")
	_animator.cast_broken()
	await _move(0.9, 0.0, "and broken off (he moved, or was hit)")
	await _move(0.5, RUN_SPEED, "running")
	_animator.cast_begun()
	await _move(2.5, RUN_SPEED, "a song begun on the run (a song is sung on the move)")
	_animator.cast_released()
	await _move(0.9, RUN_SPEED, "the song begins")
	await _move(0.4, WALK_SPEED, "walking")
	_animator.cast_released()
	await _move(1.1, WALK_SPEED, "an instant spell at a walk")
	await _move(1.0, 0.0, "standing: back out of the casting stance")
	# a fight: a swing, a spell begun, a swing that comes due during its bar, the release
	_animator.swing()
	await _move(0.9, 0.0, "a swing")
	_animator.cast_begun()
	await _move(0.9, 0.0, "a spell begun")
	_animator.swing()
	await _move(0.9, 0.0, "a swing due during the bar: his hands are busy")
	_animator.cast_released()
	await _move(1.1, 0.0, "the spell goes off")
	await _move(0.4, 0.0, "standing")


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
	elif _take == "strafe":
		await _take_strafe()
	elif _take == "turn":
		await _take_turn()
	elif _take == "sit":
		await _take_sit()
	elif _take == "crouch":
		await _take_crouch()
	elif _take == "swim":
		await _take_swim()
	elif _take == "slope":
		await _take_slope()
	elif _take == "combat":
		await _take_combat()
	elif _take == "strike":
		await _take_strike()
	elif _take == "hit":
		await _take_hit()
	elif _take == "shoot":
		await _take_shoot()
	elif _take == "ride":
		await _take_ride()
	elif _take == "sit_close":
		await _take_sit_close()
	elif _take == "death":
		await _take_death()
	elif _take == "swing":
		await _take_swing()
	elif _take == "cast":
		await _take_cast()
	else:
		await _take_all()
	print("wrote %d frames to %s (%d ticks a second)" % [_count, _out, _ticks])
	quit(0)
