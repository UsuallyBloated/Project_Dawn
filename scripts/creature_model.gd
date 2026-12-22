class_name CreatureModel
extends Node3D

# A creature's body: the model data/creature_models.gd gives its name, playing
# its clips from what the body it rides does. It stands or walks or runs by how
# fast that body moves over the ground (nothing is sent for it), and the body
# tells it of a blow given, a blow taken and its death (RemoteEnemy, RemotePet).
# A dead creature lies as its death clip leaves it; the body left to loot
# (CorpseBody) is the same model laid straight down that way.
#
# Only looks: nothing here moves the body or decides anything.

const MODELS := "res://assets/models/creatures/%s.glb"
const COATS := "res://assets/textures/creatures/%s.png"
const LOOPS := ["idle", "walk", "run"]
# Under this (m/s) a body is standing still; its speed is eased over SETTLE
# seconds, so the server's 20 steps a second do not show as stutter.
const STILL := 0.12
const SETTLE := 0.12
# A jump in place faster than any creature runs is a correction, not a step.
const TELEPORT_SPEED := 20.0
# A gait is never played slower or faster than this share of its own pace.
const PACE := Vector2(0.55, 1.7)
const GAIT_BLEND := 0.2
const BLOW_BLEND := 0.08
# The server's word of a blow comes as it lands: the clip is taken up this long
# before its own blow lands.
const BLOW_LEAD := 0.14
const BLOW_AT := 0.35
# A creature on the run does not stop to show a blow, and one being hit by
# three people does not flinch without end.
const BUSY_SPEED := 1.4
const FLINCH_EVERY := 0.9
const FLASH_FADE := 0.25
# Frames are not worked out for a creature further from the camera than this
# more than FAR_RATE times a second.
const FAR := 70.0
const FAR_RATE := 12.0

var creature_name := ""
var height := 1.8
var reach := 0.5
# The box it stands in as made, for clicks.
var bounds := AABB()

var _player: AnimationPlayer
var _clips: Dictionary
var _attack := "attack"
var _scale := 1.0
var _material: BaseMaterial3D
# Every surface that wears a coat or a skin: [mesh, which surface, the shared
# material it wears].
var _surfaces: Array = []
var _coat := Color.WHITE
var _flash: Tween
var _last := Vector3.INF
var _speed := 0.0
var _gait := ""
# The one-shot clip playing over the gait ("" for none), and when a flinch may next show.
var _shot := ""
var _flinch_at := 0.0
var _dead := false
var _owed := 0.0

# What a person's skin is called in the model (its picture is the entry's "skin").
const SKIN := "human_skin"

static var _coats: Dictionary = {}


# The model for `creature_name`, or null when it has none of its own.
static func make(named: String) -> CreatureModel:
	var entry := CreatureModels.entry(named)
	if entry.is_empty() or not CreatureClips.ALL.has(entry["model"]):
		return null
	var scene := load(MODELS % entry["model"]) as PackedScene
	if scene == null:
		push_warning("CreatureModel: no model for %s" % named)
		return null
	var made := CreatureModel.new()
	made.name = "CreatureModel"
	made.creature_name = named
	made._dress(entry, scene)
	return made


func _dress(entry: Dictionary, scene: PackedScene) -> void:
	var facts: Dictionary = CreatureClips.ALL[entry["model"]]
	_clips = facts["clips"]
	_scale = entry.get("scale", 1.0)
	_attack = entry.get("attack", "attack")
	_coat = entry.get("tint", Color.WHITE)
	height = facts["height"] * _scale
	reach = facts["reach"] * _scale
	# The models look toward +Z, the way a creature's body faces (the server's
	# yaw is measured from +Z), so nothing is turned round.
	var body := scene.instantiate() as Node3D
	body.scale = Vector3.ONE * _scale
	add_child(body)
	_player = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in LOOPS:
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.animation_finished.connect(_on_finished)
	var coat: String = entry["coat"]
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var held := _under(body, mesh) * mesh.get_aabb()
		bounds = held if bounds.size == Vector3.ZERO else bounds.merge(held)
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if own != null and own.resource_name == "glow_eyes":
				mesh.set_surface_override_material(i, _eyes(own))
			else:
				# A person's skin is a picture of its own under the clothes.
				var skin: bool = own != null and entry.has("skin") and own.resource_name == SKIN
				var worn := _worn(entry["model"], entry["skin"] if skin else coat, own)
				mesh.set_surface_override_material(i, worn)
				_surfaces.append([mesh, i, worn])
				if not skin:
					_material = worn


# Where `node` stands in this body's own frame (nothing is in the tree yet).
func _under(body: Node3D, node: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	var n: Node = node
	while n != self and n != null:
		if n is Node3D:
			at = (n as Node3D).transform * at
		if n == body:
			break
		n = n.get_parent()
	return at


# The shared material of a coat in a tint: the model's own (two-sided, cut out
# or not) with its picture put back.
func _worn(model: String, coat: String, own: BaseMaterial3D) -> BaseMaterial3D:
	var key := "%s:%s:%s" % [model, coat, _coat.to_html()]
	if not _coats.has(key):
		var m := own.duplicate() as BaseMaterial3D
		m.albedo_texture = load(COATS % coat)
		m.albedo_color = _coat
		_coats[key] = m
	return _coats[key]


static func _eyes(own: BaseMaterial3D) -> BaseMaterial3D:
	if not _coats.has("glow_eyes"):
		var m := own.duplicate() as BaseMaterial3D
		m.emission_enabled = true
		m.emission = own.albedo_color
		m.emission_energy_multiplier = 3.0
		_coats["glow_eyes"] = m
	return _coats["glow_eyes"]


func _ready() -> void:
	if not _dead:
		_play_gait("idle", 1.0)
		# A pack does not breathe as one.
		_player.seek(randf() * float(_clips["idle"]["length"]), true)


func _process(delta: float) -> void:
	if _player == null or delta <= 0.0:
		return
	_follow(delta)
	_owed += delta
	var camera := get_viewport().get_camera_3d()
	if camera != null and _owed < 1.0 / FAR_RATE \
			and camera.global_position.distance_squared_to(global_position) > FAR * FAR:
		return
	_player.advance(_owed)
	_owed = 0.0


# Reads how fast the body goes over the ground and picks the gait for it.
func _follow(delta: float) -> void:
	var at := global_position
	if _last == Vector3.INF:
		_last = at
	var speed := Vector2(at.x - _last.x, at.z - _last.z).length() / delta
	_last = at
	if _dead or speed > TELEPORT_SPEED:
		return
	_speed = lerpf(_speed, speed, 1.0 - exp(-delta / SETTLE))
	if _shot != "":
		return
	if _speed < STILL:
		_play_gait("idle", 1.0)
		return
	var walk: float = _clips["walk"]["speed"] * _scale
	var run: float = _clips["run"]["speed"] * _scale
	# The gait whose own pace is nearer, the one in play kept for a little over.
	var border := sqrt(walk * run) * (0.9 if _gait == "run" else 1.1)
	if _speed < border:
		_play_gait("walk", _speed / walk)
	else:
		_play_gait("run", _speed / run)


func _play_gait(clip: String, pace: float) -> void:
	_player.speed_scale = clampf(pace, PACE.x, PACE.y) if clip != "idle" else 1.0
	if _gait == clip and _player.is_playing():
		return
	_gait = clip
	_player.play(clip, GAIT_BLEND)


func _play_shot(clip: String, from: float) -> void:
	_shot = clip
	_gait = ""
	_player.speed_scale = 1.0
	_player.stop(true)
	_player.play(clip, BLOW_BLEND)
	if from > 0.0:
		_player.seek(from, false)


func _on_finished(clip: StringName) -> void:
	if clip == StringName(_shot) and not _dead:
		_shot = ""


# The server says this creature's blow has landed, missed or been evaded.
func strike() -> void:
	if _dead or _speed > BUSY_SPEED:
		return
	var impact: Variant = _clips[_attack]["impact"]
	_play_shot(_attack, maxf(0.0, (BLOW_AT if impact == null else float(impact)) - BLOW_LEAD))


# The server says it was hurt: a flinch, unless it is running or striking.
func flinch() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _dead or _shot != "" or _speed > BUSY_SPEED or now < _flinch_at:
		return
	_flinch_at = now + FLINCH_EVERY
	_play_shot("hit", 0.0)


func die() -> void:
	if _dead:
		return
	_dead = true
	_play_shot("death", 0.0)


# Lies as its death leaves it, at once (the body left to loot).
func lie_dead() -> void:
	_dead = true
	_shot = "death"
	_player.play("death")
	_player.seek(float(_clips["death"]["length"]), true)
	set_process(false)


# A coloured flash over the coat, the spell that struck it.
func flash(color: Color) -> void:
	if _material == null:
		return
	if _flash:
		_flash.kill()
	# The coat is shared by the whole pack: this one takes its own to flash in.
	_flash = create_tween().set_parallel()
	var mine := {}
	for s in _surfaces:
		if not mine.has(s[2]):
			var own := (s[2] as BaseMaterial3D).duplicate() as BaseMaterial3D
			own.albedo_color = _coat.lerp(color, 0.8)
			_flash.tween_property(own, "albedo_color", _coat, FLASH_FADE)
			mine[s[2]] = own
		(s[0] as MeshInstance3D).set_surface_override_material(s[1], mine[s[2]])
	_flash.chain().tween_callback(_wear_shared)


func _wear_shared() -> void:
	for s in _surfaces:
		(s[0] as MeshInstance3D).set_surface_override_material(s[1], s[2])
