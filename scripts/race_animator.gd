class_name RaceAnimator
extends Node

# Plays a race model's animation clips from what its body is doing.
#
# RaceModel adds one of these under a model that came with clips (see
# tools/blender/build_gnome_anims.py). It reads how fast the body it rides is
# moving over the ground and plays "idle" or "run" to match, the run sped up or
# slowed with the body so the feet keep pace with the ground. It asks nothing of
# the player or remote-player scripts: both are bodies that move, and movement
# is all it reads, so your own character and everyone else's animate the same way.
#
# Purely cosmetic: nothing here feeds position, speed or anything the server
# hears about.

const CLIP_IDLE: StringName = &"idle"
const CLIP_RUN: StringName = &"run"

# Metres a second. Faster than START is running; slower than STOP is standing
# again. Two numbers, so a body moving at about one speed does not flicker
# between the clips.
const RUN_START_SPEED: float = 0.5
const RUN_STOP_SPEED: float = 0.25
# Seconds the measured speed takes to settle (a remote body arrives in steps),
# and seconds one clip takes to blend into the next.
const SPEED_SETTLE: float = 0.1
const BLEND: float = 0.15
# How far the run is sped up or slowed to match the body's speed. Outside this
# the feet slide a little: under MIN a walk clip is what is missing, over MAX
# the legs would only blur.
const RUN_RATE_MIN: float = 0.6
const RUN_RATE_MAX: float = 2.2
# Further than this in one physics tick is a teleport (a respawn, a port, a
# login), not a step, and says nothing about speed.
const TELEPORT_STEP: float = 4.0

var _player: AnimationPlayer
var _body: Node3D                 # whose movement is read
var _run_ground_speed: float = 0.0  # metres a second the run clip covers at its own rate
var _last_pos: Vector3
var _speed: float = 0.0
var _running: bool = false


# Add an animator under `model` (a freshly instanced race model) if it came
# with an AnimationPlayer. `notes` is the model's `*_anim.tres`: a Resource
# whose `clips` metadata says which clips loop and how fast the run covers
# ground. Returns the animator, or null for a model with no clips.
static func attach(model: Node3D, notes: Resource) -> RaceAnimator:
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or notes == null:
		return null
	var player: AnimationPlayer = players[0]
	var clips: Dictionary = notes.get_meta("clips", {})
	for clip: String in clips:
		if player.has_animation(clip) and bool(clips[clip].get("loop", false)):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var animator := RaceAnimator.new()
	animator.name = "RaceAnimator"
	animator._player = player
	animator._run_ground_speed = float(clips.get(String(CLIP_RUN), {}).get("ground_speed", 0.0))
	model.add_child(animator)
	return animator


func _ready() -> void:
	_body = _find_body()
	_last_pos = _body.global_position
	if _player.has_animation(CLIP_IDLE):
		_player.play(CLIP_IDLE)


# The body the model rides: the nearest CharacterBody3D above it (the player or
# a remote player), or failing that the model itself.
func _find_body() -> Node3D:
	var node: Node = get_parent()
	while node != null:
		if node is CharacterBody3D:
			return node
		node = node.get_parent()
	return get_parent() as Node3D


func _physics_process(delta: float) -> void:
	var here: Vector3 = _body.global_position
	var step: float = Vector2(here.x - _last_pos.x, here.z - _last_pos.z).length()
	_last_pos = here
	if delta <= 0.0 or step > TELEPORT_STEP:
		return
	_speed = lerpf(_speed, step / delta, 1.0 - exp(-delta / SPEED_SETTLE))
	_choose_clip()


func _choose_clip() -> void:
	var can_run: bool = _run_ground_speed > 0.0 and _player.has_animation(CLIP_RUN)
	if _running and (_speed < RUN_STOP_SPEED or not can_run):
		_running = false
		if _player.has_animation(CLIP_IDLE):
			_player.play(CLIP_IDLE, BLEND)
	elif not _running and _speed > RUN_START_SPEED and can_run:
		_running = true
		_player.play(CLIP_RUN, BLEND)
	_player.speed_scale = run_rate(_speed) if _running else 1.0


# How fast the run clip plays for a body moving at `speed` metres a second. A
# model whose notes give the run no ground speed plays it at its own rate.
func run_rate(speed: float) -> float:
	if _run_ground_speed <= 0.0:
		return 1.0
	return clampf(speed / _run_ground_speed, RUN_RATE_MIN, RUN_RATE_MAX)


# What is playing now: for probes and the debug console.
func current_clip() -> StringName:
	return StringName(_player.current_animation)
