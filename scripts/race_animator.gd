class_name RaceAnimator
extends Node

# Plays a race model's animation clips from what its body is doing.
#
# RaceModel adds one of these under a model that came with clips (see
# tools/blender/build_gnome_anims.py). It reads how fast, and which way, the
# body it rides is moving over the ground and plays "idle", or the gait that
# suits the speed (a "walk" for slowed movement, a long-striding "run" for
# the rest), sped up or slowed with the body so the feet keep pace with the
# ground. A body moving against the way it faces (backing
# up) plays the same gait in reverse.
#
# On top of that it plays one-shot clips: a clip played once over whatever the
# body is doing, which then hands back to it. The jump is one: the player
# scripts say when the body leaves the ground (`jumped`) and when it is down
# again (`landed`), since a remote player's hop is drawn on its visual and its
# body never leaves the ground at all. A standing jump is wound up first: the
# player scripts ask (`wind_up`) and hold the body on the ground for as long
# as the knees take to bend and spring. Everything else is read from movement,
# so your own character and everyone else's animate the same way.
#
# Which clips are gaits, how fast each covers ground at its own rate and from
# what speed each is used all come from the model's notes file, so a new gait
# is a line in the clip script and nothing here.
#
# Purely cosmetic: nothing here feeds position, speed or anything the server
# hears about.

const CLIP_IDLE: StringName = &"idle"
const CLIP_WINDUP: StringName = &"windup"
const CLIP_JUMP: StringName = &"jump"
const CLIP_FALL: StringName = &"fall"
const CLIP_LAND: StringName = &"land"

# Metres a second. Faster than START is moving; slower than STOP is standing
# again. Two numbers, so a body moving at about one speed does not flicker
# between the clips.
const MOVE_START_SPEED: float = 0.5
const MOVE_STOP_SPEED: float = 0.25
# Metres a second a body must drop under a gait's own starting speed before the
# slower gait takes over again: the same guard, between two gaits.
const GAIT_SLACK: float = 0.3
# Backing up: the share of the body's speed that is against its facing. Past
# START it is backing up, and it stays so until the share falls under STOP. A
# straight strafe (none of it against the facing) plays the forward gait.
const BACK_START: float = 0.4
const BACK_STOP: float = 0.2
# Seconds the measured movement takes to settle (a remote body arrives in
# steps), and seconds one clip takes to blend into the next.
const SPEED_SETTLE: float = 0.1
const BLEND: float = 0.15
# Blends around the jump: quick at the take-off and the touch-down, where the
# body's own motion is sudden.
const JUMP_BLEND: float = 0.06
const LAND_BLEND: float = 0.08
# Into the wind-up, and how long a finished wind-up waits for its jump before
# the movement takes the model back (a jump called off without a word).
const WINDUP_BLEND: float = 0.06
const WINDUP_GRACE: float = 0.25
# A landing told sooner than this after the jump is the take-off frame's own
# floor contact, not a landing.
const MIN_AIR_TIME: float = 0.1
# How far a gait is sped up or slowed to match the body's speed. Outside this
# the feet slide a little: under MIN the gait would crawl (the run takes over
# from the walk at about four fifths of its own rate), over MAX the legs would
# only blur.
const GAIT_RATE_MIN: float = 0.5
const GAIT_RATE_MAX: float = 4.0
# Further than this in one physics tick is a teleport (a respawn, a port, a
# login), not a step, and says nothing about speed.
const TELEPORT_STEP: float = 4.0
# `_gait` while a one-shot has the model: nothing of the movement is playing,
# so the next choice starts its clip afresh with a blend.
const NOTHING: int = -2

var _player: AnimationPlayer
var _body: Node3D                 # whose movement is read
# The gaits, slowest first: { clip: StringName, ground_speed: float, from_speed: float }.
var _gaits: Array[Dictionary] = []
var _gait: int = -1               # which of them is playing; -1 standing, NOTHING under a one-shot
var _last_pos: Vector3
var _vel: Vector2 = Vector2.ZERO  # settled movement over the ground, metres a second (x, z)
var _speed: float = 0.0
var _backing: bool = false
# The one-shot playing over the movement, or &"" for none.
var _action: StringName = &""
var _airborne: bool = false
var _air_time: float = 0.0
var _windup_left: float = 0.0     # seconds of the wind-up still to play; under 0, time since it ended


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
	var step := Vector2(here.x - _last_pos.x, here.z - _last_pos.z)
	_last_pos = here
	if delta <= 0.0 or step.length() > TELEPORT_STEP:
		return
	_vel = _vel.lerp(step / delta, 1.0 - exp(-delta / SPEED_SETTLE))
	_speed = _vel.length()
	_backing = _is_backing()
	if _airborne:
		_air_time += delta
		# The jump runs out while the body is still coming down (off a ledge,
		# or onto lower ground): the legs keep reaching for the ground.
		if _action == CLIP_JUMP and _near_end() and _player.has_animation(CLIP_FALL):
			_action = CLIP_FALL
			_player.play(CLIP_FALL, BLEND)
		return
	if _action == CLIP_WINDUP:
		# Held on its last pose, up on the toes, until the body leaves the
		# ground (`jumped`); the other one-shots hand back as they near their end.
		_windup_left -= delta
		if _windup_left > -WINDUP_GRACE:
			return
		_action = &""
		_gait = NOTHING
	elif _action != &"":
		if not _near_end():
			return
		_action = &""
		_gait = NOTHING
	_choose_clip()


# ---- one-shots ---------------------------------------------------------------

## Play `clip` once over whatever the body is doing; the movement takes the
## model back as the clip ends. A clip the model lacks is ignored.
func play_once(clip: StringName, blend: float = BLEND) -> void:
	if not _player.has_animation(clip):
		return
	_action = clip
	_player.speed_scale = 1.0
	_player.play(clip, blend)


## A jump is asked for. Standing, the model first bends its knees and springs
## (the `windup` clip) and the body should leave the ground only as that ends:
## this returns the seconds to wait before `jumped`. Moving, already in the
## air, or on a model with no wind-up, it plays nothing and returns 0: jump now.
func wind_up() -> float:
	if _action == CLIP_WINDUP:
		return maxf(_windup_left, 0.0)
	if _airborne or _speed > MOVE_START_SPEED or not _player.has_animation(CLIP_WINDUP):
		return 0.0
	play_once(CLIP_WINDUP, WINDUP_BLEND)
	_windup_left = _player.get_animation(CLIP_WINDUP).length
	return _windup_left


## The body has left the ground in a jump.
func jumped() -> void:
	if not _player.has_animation(CLIP_JUMP):
		return
	_airborne = true
	_air_time = 0.0
	play_once(CLIP_JUMP, JUMP_BLEND)


## The body is on the ground. Safe to tell every frame: it means something
## only after a jump. Moving, the gait takes the landing in its stride;
## standing, the knees take it (`land`).
func landed() -> void:
	if not _airborne or _air_time < MIN_AIR_TIME:
		return
	_airborne = false
	_action = &""
	_gait = NOTHING
	if _speed <= MOVE_START_SPEED and _player.has_animation(CLIP_LAND):
		play_once(CLIP_LAND, LAND_BLEND)
	else:
		_choose_clip(LAND_BLEND)


## Drop any one-shot and hand the model back to the movement (flight, a
## teleport mid-jump: the body is no longer doing what the clip shows).
func stop_actions() -> void:
	_airborne = false
	if _action == &"":
		return
	_action = &""
	_gait = NOTHING
	_choose_clip()


func _near_end() -> bool:
	var length: float = _player.current_animation_length
	return not _player.is_playing() or length <= 0.0 \
		or _player.current_animation_position >= length - BLEND


# ---- movement ----------------------------------------------------------------

# Whether the body is moving against the way it faces, by more than the
# thresholds' share of its speed. The body faces its -Z.
func _is_backing() -> bool:
	if _speed <= 0.0:
		return _backing
	var ahead: Vector3 = -_body.global_basis.z
	var facing := Vector2(ahead.x, ahead.z)
	if facing.length_squared() <= 0.0:
		return false
	var along: float = _vel.dot(facing.normalized()) / _speed
	return along < (-BACK_STOP if _backing else -BACK_START)


func _choose_clip(blend: float = BLEND) -> void:
	var want: int = _wanted_gait()
	if want != _gait:
		if want < 0:
			if _player.has_animation(CLIP_IDLE):
				_player.play(CLIP_IDLE, blend)
		else:
			# From one gait to another the step carries over: every gait starts as
			# the left foot lands, so the same share of the way through the new clip
			# has the same foot forward.
			var through: float = _through() if _gait >= 0 else 0.0
			_player.play(_gaits[want]["clip"], blend)
			if through > 0.0:
				_player.seek(through * _player.current_animation_length, true)
		_gait = want
	if _gait < 0:
		_player.speed_scale = 1.0
	else:
		_player.speed_scale = gait_rate(_gait, _speed) * (-1.0 if _backing else 1.0)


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
	# a one-shot that has played out and is held on its last pose is still the clip shown
	var now: String = _player.current_animation
	return StringName(now if now != "" else _player.assigned_animation)


# Whether the body is read as backing up: for probes.
func is_backing() -> bool:
	return _backing
