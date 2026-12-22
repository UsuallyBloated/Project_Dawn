class_name RaceOverlay
extends RefCounted

# Lays the upper body of one clip over whatever a race model's AnimationPlayer
# is playing: a swing on top of the stand, a run, a jump. RaceAnimator owns one
# and says what to lay over and when; this does the laying.
#
# A clip's arms cannot simply replace the body's. The rig's deform bones come
# out of Blender with the spine and each arm as separate chains, every chain's
# root keyed in the model's own space: an arm taken whole from a clip keyed on
# the stand would hang where the standing chest was while the body under it
# ran. So the clip is laid over in three ways (the bone names for each come
# from the model's notes, `over_bones`, never from this file):
#   - the trunk above the hips (`trunk`) is turned by as much as the clip turns
#     it from the pose the clip is laid over (the stand), on top of what the
#     body's own clip does: a run keeps its own twist and the swing's is added;
#   - each arm's root (`riders`) is put where the clip has it on the clip's own
#     chest, carried to wherever the body's chest now is; what merely rides the
#     chest (`carried`) keeps the place the body's clip gave it there;
#   - the rest of each arm (`limbs`) takes the clip's own turn.
# Nothing below the chest is touched.
#
# The weight eases in, and out again as a one-shot ends (it ends in the pose it
# is laid over, so there is nothing left to see by then). One overlay taking
# over from another is cross-faded from the first, which plays on while it gives
# way: a hand going round its circle carries on round it as the next clip takes
# it, instead of stopping dead. (One that was itself still coming over from
# another when it was taken over is held at the pose it had reached.)
#
# When: the AnimationPlayer writes the body's pose every frame it plays, and
# says so (`mixer_applied`); the overlay goes on right after, from that pose.
# A body holding a pose (a finished one-shot) is not written again, so then the
# overlay is laid, from the pose last captured, as the clock is moved on.

# Seconds the weight takes to come in, to go out, and one overlay to give way
# to the next, unless the caller says otherwise.
const BLEND_IN: float = 0.1
const BLEND_OUT: float = 0.18
const CROSS: float = 0.1

var _player: AnimationPlayer
var _skel: Skeleton3D
var _chest: int = -1
var _trunk: PackedInt32Array
var _riders: PackedInt32Array        # the carried bones first, then the arms' roots
var _takes_from: int = 0             # the first of `_riders` that takes the clip's place on the chest
var _limbs: PackedInt32Array
# clip -> for each bone the clip keys, its tracks: Vector3i(position, rotation, scale), -1 for none
var _tracks: Dictionary = {}
# clip -> the trunk's turns in the pose the clip is laid over, one for each of `_trunk`
var _laid_over: Dictionary = {}

var _clip: StringName = &""
var _anim: Animation
var _time: float = 0.0
var _weight: float = 0.0             # 0 to 1, before easing
var _wanted: float = 0.0             # 1 while it plays, 0 once it is let go
var _in: float = BLEND_IN
var _out: float = BLEND_OUT
var _cross: float = 1.0              # under 1, still coming over from the overlay before
var _cross_for: float = CROSS        # seconds that takes
# The overlay before, played on while it gives way: &"" when it is held at the
# pose it had reached instead (`_from_*` then keep that pose).
var _from_clip: StringName = &""
var _from_anim: Animation
var _from_time: float = 0.0

# The body's own pose, as its AnimationPlayer last wrote it.
var _have_base: bool = false
var _base_trunk: Array[Quaternion] = []
var _base_on_chest: Array[Transform3D] = []
var _base_limb: Array[Quaternion] = []
# The overlay's: what it adds to each of the trunk, where it has each rider on
# its chest, how it turns each limb. `_from_*` are those of the overlay before.
var _over_trunk: Array[Quaternion] = []
var _over_on_chest: Array[Transform3D] = []
var _over_limb: Array[Quaternion] = []
var _from_trunk: Array[Quaternion] = []
var _from_on_chest: Array[Transform3D] = []
var _from_limb: Array[Quaternion] = []


# An overlay for the model `player` animates, from its notes; null when the
# notes name no bones to lay over or the model lacks one of them.
static func make(player: AnimationPlayer, notes: Resource) -> RaceOverlay:
	var bones: Dictionary = notes.get_meta("over_bones", {})
	if bones.is_empty():
		return null
	var skel: Skeleton3D = _skeleton_of(player)
	if skel == null:
		return null
	var overlay := RaceOverlay.new()
	overlay._player = player
	overlay._skel = skel
	overlay._chest = skel.find_bone(str(bones.get("chest", "")))
	overlay._trunk = _indices(skel, bones.get("trunk", []))
	var carried: PackedInt32Array = _indices(skel, bones.get("carried", []))
	overlay._takes_from = carried.size()
	overlay._riders = carried + _indices(skel, bones.get("riders", []))
	overlay._limbs = _indices(skel, bones.get("limbs", []))
	if overlay._chest < 0 or overlay._trunk.has(-1) or overlay._riders.has(-1) or overlay._limbs.has(-1):
		push_warning("RaceOverlay: the model lacks a bone its notes lay over; nothing will be laid over it")
		return null
	for list: Array in [overlay._base_trunk, overlay._over_trunk, overlay._from_trunk]:
		list.resize(overlay._trunk.size())
		list.fill(Quaternion.IDENTITY)
	for list: Array in [overlay._base_on_chest, overlay._over_on_chest, overlay._from_on_chest]:
		list.resize(overlay._riders.size())
		list.fill(Transform3D.IDENTITY)
	for list: Array in [overlay._base_limb, overlay._over_limb, overlay._from_limb]:
		list.resize(overlay._limbs.size())
		list.fill(Quaternion.IDENTITY)
	player.mixer_applied.connect(overlay._on_mixed)
	return overlay


# The skeleton the player's clips move: the node their bone tracks name.
static func _skeleton_of(player: AnimationPlayer) -> Skeleton3D:
	var root: Node = player.get_node_or_null(player.root_node)
	if root == null:
		return null
	for clip: StringName in player.get_animation_list():
		var anim: Animation = player.get_animation(clip)
		for track: int in anim.get_track_count():
			var path: NodePath = anim.track_get_path(track)
			if path.get_subname_count() == 0:
				continue
			var skel := root.get_node_or_null(NodePath(str(path.get_concatenated_names()))) as Skeleton3D
			if skel != null:
				return skel
	return null


static func _indices(skel: Skeleton3D, names: Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	for bone_name: Variant in names:
		found.append(skel.find_bone(str(bone_name)))
	return found


# `clip` may be laid over the body: it was keyed over the first pose of `over`
# (a stand). False when the model has not both.
func add(clip: StringName, over: StringName) -> bool:
	if not _player.has_animation(clip) or not _player.has_animation(over):
		return false
	_tracks[clip] = _tracks_of(_player.get_animation(clip))
	var stand: Animation = _player.get_animation(over)
	var stand_tracks: Dictionary = _tracks_of(stand)
	var turns: Array[Quaternion] = []
	for bone: int in _trunk:
		turns.append(_turn(stand, stand_tracks, bone, 0.0))
	_laid_over[clip] = turns
	return true


func has(clip: StringName) -> bool:
	return _tracks.has(clip)


# Lay `clip` over the body from its first frame: a loop until `stop`, a
# one-shot once. With nothing laid over yet it comes in over `blend_in` seconds;
# over another overlay it takes over from that one over `cross` seconds, the one
# before playing on as it gives way (held where it is if it was still coming
# over from another).
func play(clip: StringName, blend_in: float = BLEND_IN, cross: float = CROSS) -> void:
	if not has(clip):
		return
	if is_active():
		if _cross >= 1.0:
			_from_clip = _clip
			_from_anim = _anim
			_from_time = _time
		else:
			_from_clip = &""
			for i: int in _over_trunk.size():
				_from_trunk[i] = _over_trunk[i]
			for i: int in _over_on_chest.size():
				_from_on_chest[i] = _over_on_chest[i]
			for i: int in _over_limb.size():
				_from_limb[i] = _over_limb[i]
		_cross = 0.0
	else:
		_from_clip = &""
		_cross = 1.0
		_weight = 0.0
	_clip = clip
	_anim = _player.get_animation(clip)
	_time = 0.0
	_wanted = 1.0
	_in = maxf(blend_in, 0.001)
	_out = BLEND_OUT
	_cross_for = maxf(cross, 0.001)


# Let the overlay go: the body's own pose comes back over `blend_out` seconds.
func stop(blend_out: float = BLEND_OUT) -> void:
	_wanted = 0.0
	_out = maxf(blend_out, 0.001)


# Take the overlay off at once (the body has died: its own clip is all of it).
func drop() -> void:
	if not is_active():
		return
	if _have_base and not _player.is_playing():
		_lay(0.0)
	_clip = &""
	_from_clip = &""
	_weight = 0.0


func is_active() -> bool:
	return _clip != &""


# The clip laid over the body, or &"" for none.
func clip() -> StringName:
	return _clip


# Whether that clip is being held on the body, not let go of (`stop`, or a
# one-shot's own last moments).
func held() -> bool:
	return is_active() and _wanted > 0.0


# Seconds into that clip.
func through() -> float:
	return _time


# How much of the overlay shows, 0 to 1.
func weight() -> float:
	return smoothstep(0.0, 1.0, _weight)


# Move the overlay's clock on by `delta` seconds: its clip, its weight, and the
# cross-fade from the overlay before it. Called once a drawn frame.
func advance(delta: float) -> void:
	if not is_active():
		return
	_time += delta
	if _anim.loop_mode != Animation.LOOP_NONE:
		_time = fposmod(_time, _anim.length)
	else:
		_time = minf(_time, _anim.length)
		if _time >= _anim.length - _out:
			_wanted = 0.0
	_cross = minf(_cross + delta / _cross_for, 1.0)
	if _from_clip != &"":
		if _cross >= 1.0:
			_from_clip = &""
		elif _from_anim.loop_mode != Animation.LOOP_NONE:
			_from_time = fposmod(_from_time + delta, _from_anim.length)
		else:
			_from_time = minf(_from_time + delta, _from_anim.length)
	_weight = move_toward(_weight, _wanted, delta / (_in if _wanted > _weight else _out))
	var done: bool = _wanted <= 0.0 and _weight <= 0.0
	# A body holding a pose is not written again by its player: lay the overlay
	# over the pose last captured (and, as it ends, hand that pose back).
	if _have_base and not _player.is_playing():
		_lay(0.0 if done else weight())
	if done:
		_clip = &""
		_from_clip = &""


# The player has just written the body's own pose.
func _on_mixed() -> void:
	if not is_active():
		return
	_capture()
	_lay(weight())


func _capture() -> void:
	for i: int in _trunk.size():
		_base_trunk[i] = _skel.get_bone_pose_rotation(_trunk[i])
	var to_chest: Transform3D = _frame(_skel.get_bone_global_pose(_chest)).affine_inverse()
	for i: int in _riders.size():
		_base_on_chest[i] = to_chest * _frame(_skel.get_bone_global_pose(_riders[i]))
	for i: int in _limbs.size():
		_base_limb[i] = _skel.get_bone_pose_rotation(_limbs[i])
	_have_base = true


# Write the body's pose with the overlay over it at weight `w`.
func _lay(w: float) -> void:
	_read_clip()
	for i: int in _trunk.size():
		var turned: Quaternion = (_over_trunk[i] * _base_trunk[i]).normalized()
		_skel.set_bone_pose_rotation(_trunk[i], _base_trunk[i].slerp(turned, w))
	var chest: Transform3D = _frame(_skel.get_bone_global_pose(_chest))
	for i: int in _riders.size():
		var on_chest: Transform3D = _base_on_chest[i]
		if i >= _takes_from:
			on_chest = on_chest.interpolate_with(_over_on_chest[i], w)
		var pose: Transform3D = chest * on_chest
		var parent: int = _skel.get_bone_parent(_riders[i])
		if parent >= 0:
			pose = _skel.get_bone_global_pose(parent).affine_inverse() * pose
		_skel.set_bone_pose_position(_riders[i], pose.origin)
		_skel.set_bone_pose_rotation(_riders[i], pose.basis.get_rotation_quaternion())
	for i: int in _limbs.size():
		_skel.set_bone_pose_rotation(_limbs[i], _base_limb[i].slerp(_over_limb[i], w))


# What the clip has at its clock: `_over_*`, cross-faded from the overlay
# before while that is still giving way.
func _read_clip() -> void:
	var coming: float = smoothstep(0.0, 1.0, _cross)
	if coming < 1.0 and _from_clip != &"":
		_sample(_from_clip, _from_anim, _from_time, _from_trunk, _from_on_chest, _from_limb)
	_sample(_clip, _anim, _time, _over_trunk, _over_on_chest, _over_limb)
	if coming >= 1.0:
		return
	for i: int in _trunk.size():
		_over_trunk[i] = _from_trunk[i].slerp(_over_trunk[i], coming)
	for i: int in range(_takes_from, _riders.size()):
		_over_on_chest[i] = _from_on_chest[i].interpolate_with(_over_on_chest[i], coming)
	for i: int in _limbs.size():
		_over_limb[i] = _from_limb[i].slerp(_over_limb[i], coming)


# What `clip` (`anim`) has at `time`, written into the three lists: what it adds
# to each of the trunk, where it has each rider on its chest, how it turns each
# limb.
func _sample(clip: StringName, anim: Animation, time: float, trunk: Array[Quaternion],
		on_chest: Array[Transform3D], limb: Array[Quaternion]) -> void:
	var tracks: Dictionary = _tracks[clip]
	var laid_over: Array[Quaternion] = _laid_over[clip]
	for i: int in _trunk.size():
		# the turn the clip has made from the pose it is laid over, as the bone's parent sees it
		trunk[i] = _turn(anim, tracks, _trunk[i], time) * laid_over[i].inverse()
	var to_chest: Transform3D = _frame(_in_model(anim, tracks, _chest, time)).affine_inverse()
	for i: int in range(_takes_from, _riders.size()):
		on_chest[i] = to_chest * _frame(_in_model(anim, tracks, _riders[i], time))
	for i: int in _limbs.size():
		limb[i] = _turn(anim, tracks, _limbs[i], time)


# A transform without its scale: the frame a bone gives what rides it.
static func _frame(pose: Transform3D) -> Transform3D:
	return Transform3D(pose.basis.orthonormalized(), pose.origin)


# Which of `anim`'s tracks move each bone.
func _tracks_of(anim: Animation) -> Dictionary:
	var found: Dictionary = {}
	for track: int in anim.get_track_count():
		var path: NodePath = anim.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone: int = _skel.find_bone(path.get_subname(0))
		if bone < 0:
			continue
		var at: Vector3i = found.get(bone, Vector3i(-1, -1, -1))
		match anim.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				at.x = track
			Animation.TYPE_ROTATION_3D:
				at.y = track
			Animation.TYPE_SCALE_3D:
				at.z = track
		found[bone] = at
	return found


# A bone's turn in `anim` at `time`, as its parent sees it (its rest turn where
# the clip does not key it).
func _turn(anim: Animation, tracks: Dictionary, bone: int, time: float) -> Quaternion:
	var at: Vector3i = tracks.get(bone, Vector3i(-1, -1, -1))
	if at.y < 0:
		return _skel.get_bone_rest(bone).basis.get_rotation_quaternion()
	return anim.rotation_track_interpolate(at.y, time)


# Where `anim` has a bone at `time`, in the model's own space.
func _in_model(anim: Animation, tracks: Dictionary, bone: int, time: float) -> Transform3D:
	var pose: Transform3D = _in_parent(anim, tracks, bone, time)
	var parent: int = _skel.get_bone_parent(bone)
	while parent >= 0:
		pose = _in_parent(anim, tracks, parent, time) * pose
		parent = _skel.get_bone_parent(parent)
	return pose


func _in_parent(anim: Animation, tracks: Dictionary, bone: int, time: float) -> Transform3D:
	var at: Vector3i = tracks.get(bone, Vector3i(-1, -1, -1))
	var rest: Transform3D = _skel.get_bone_rest(bone)
	var place: Vector3 = anim.position_track_interpolate(at.x, time) if at.x >= 0 else rest.origin
	var size: Vector3 = anim.scale_track_interpolate(at.z, time) if at.z >= 0 else rest.basis.get_scale()
	return Transform3D(Basis(_turn(anim, tracks, bone, time)) * Basis.from_scale(size), place)
