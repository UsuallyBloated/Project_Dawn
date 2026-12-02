class_name RaceAnimator
extends Node

# Plays a race model's animation clips from what its body is doing.
#
# RaceModel adds one of these under a model that came with clips (see
# tools/blender/build_gnome_anims.py). It reads how fast the body it rides is
# moving over the ground and plays "idle", or the gait that suits the speed (a
# short-striding "jog" for slow movement, a long-striding "run" for fast), sped
# up or slowed with the body so the feet keep pace with the ground. It asks
# nothing of the player or remote-player scripts: both are bodies that move, and
# movement is all it reads, so your own character and everyone else's animate
# the same way.
#
# Which clips are gaits, how fast each covers ground at its own rate and from
# what speed each is used all come from the model's notes file, so a new gait
# is a line in the clip script and nothing here.
#
# Purely cosmetic: nothing here feeds position, speed or anything the server
# hears about.

const CLIP_IDLE: StringName = &"idle"

# Metres a second. Faster than START is moving; slower than STOP is standing
# again. Two numbers, so a body moving at about one speed does not flicker
# between the clips.
const MOVE_START_SPEED: float = 0.5
const MOVE_STOP_SPEED: float = 0.25
# Metres a second a body must drop under a gait's own starting speed before the
# slower gait takes over again: the same guard, between two gaits.
const GAIT_SLACK: float = 0.3
# Seconds the measured speed takes to settle (a remote body arrives in steps),
# and seconds one clip takes to blend into the next.
const SPEED_SETTLE: float = 0.1
const BLEND: float = 0.15
# How far a gait is sped up or slowed to match the body's speed. Outside this
# the feet slide a little: under MIN a walk clip is what is missing, over MAX
# the legs would only blur.
const GAIT_RATE_MIN: float = 0.6
const GAIT_RATE_MAX: float = 4.0
# Further than this in one physics tick is a teleport (a respawn, a port, a
# login), not a step, and says nothing about speed.
const TELEPORT_STEP: float = 4.0

var _player: AnimationPlayer
var _body: Node3D                 # whose movement is read
# The gaits, slowest first: { clip: StringName, ground_speed: float, from_speed: float }.
var _gaits: Array[Dictionary] = []
var _gait: int = -1               # which of them is playing; -1 while standing
var _last_pos: Vector3
var _speed: float = 0.0


# Add an animator under `model` (a freshly instanced race model) if it came
# with an AnimationPlayer. `notes` is the model's `*_anim.tres`: a Resource
# whose `clips` metadata says which clips loop, and for a gait how fast it
# covers ground and from what speed it is used. Returns the animator, or null
# for a model with no clips.
static func attach(model: Node3D, notes: Resource) -> RaceAnimator:
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or notes == null:
		return null
	var player: AnimationPlayer = players[0]
	var animator := RaceAnimator.new()
	animator.name = "RaceAnimator"
	animator._player = player
	var clips: Dictionary = notes.get_meta("clips", {})
	for clip: String in clips:
		if not player.has_animation(clip):
			continue
		var facts: Dictionary = clips[clip]
		if bool(facts.get("loop", false)):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if float(facts.get("ground_speed", 0.0)) > 0.0:
			animator._gaits.append({
				"clip": StringName(clip),
				"ground_speed": float(facts["ground_speed"]),
				"from_speed": float(facts.get("from_speed", 0.0)),
			})
	animator._gaits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["from_speed"] < b["from_speed"])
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
	var want: int = _wanted_gait()
	if want != _gait:
		if want < 0:
			if _player.has_animation(CLIP_IDLE):
				_player.play(CLIP_IDLE, BLEND)
		else:
			# From one gait to another the step carries over: every gait starts as
			# the left foot lands, so the same share of the way through the new clip
			# has the same foot forward.
			var through: float = _through() if _gait >= 0 else 0.0
			_player.play(_gaits[want]["clip"], BLEND)
			if through > 0.0:
				_player.seek(through * _player.current_animation_length, true)
		_gait = want
	_player.speed_scale = gait_rate(_gait, _speed) if _gait >= 0 else 1.0


# Which gait suits the speed now: -1 for standing. The gait that is playing is
# kept until the speed is clearly another's.
func _wanted_gait() -> int:
	if _gaits.is_empty():
		return -1
	if _gait < 0:
		if _speed <= MOVE_START_SPEED:
			return -1
	elif _speed < MOVE_STOP_SPEED:
		return -1
	var want: int = 0
	for i in _gaits.size():
		var from_speed: float = _gaits[i]["from_speed"]
		# the gait in play, and those under it, are given up only with slack
		if _speed >= (from_speed - GAIT_SLACK if i <= _gait else from_speed):
			want = i
	return want


# How far through its clip the playing gait is, 0 to 1.
func _through() -> float:
	var length: float = _player.current_animation_length
	return fposmod(_player.current_animation_position, length) / length if length > 0.0 else 0.0


# How fast gait `index`'s clip plays for a body moving at `speed` metres a second.
func gait_rate(index: int, speed: float) -> float:
	return clampf(speed / float(_gaits[index]["ground_speed"]), GAIT_RATE_MIN, GAIT_RATE_MAX)


# What is playing now: for probes and the debug console.
func current_clip() -> StringName:
	return StringName(_player.current_animation)
