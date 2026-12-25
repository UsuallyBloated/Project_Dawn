class_name RaceFootIK
extends SkeletonModifier3D

# Feet on slopes: puts a race model's feet on the ground under them, wherever
# the ground is not level. The clips are all keyed on flat ground, so on a
# slope the uphill foot would sink into the hill and the downhill one stand on
# air. Each frame, after the clip (and anything laid over it) has set the pose:
#   - each foot is raised or lowered by how far the ground under it is above or
#     below the ground under the body, so it keeps the height over its own
#     ground the clip gave it over flat ground;
#   - the whole body sinks by as much as the lower foot must go down, so that
#     leg can reach (the other bends more), eased so a step does not jolt;
#   - each leg is bent to its foot by turning the thigh and the shin in the
#     plane the clip bent them in (the knee keeps pointing where it did);
#   - a foot near the ground is turned to lie along it.
# Nothing is changed on level ground. The ground is the server's rule, as the
# body's own steps use it: the zone's terrain, or a top of the scenery a body
# stands on (ZoneObstacles.stand_top) within a step of the feet.
#
# RaceAnimator adds one to each model with legs named in its notes
# (`leg_bones`) and says when it may work (`wanted`): only with the body on
# its feet. It eases in and out (`influence`). Godot puts the clip's own pose
# back after drawing, so nothing here builds up from frame to frame.

# How far, metres, a foot may be raised or lowered from the ground under the
# body, and the body sunk: past this the ground is a ledge, not a slope.
const FOOT_SHIFT_MAX: float = 0.3
const DROP_MAX: float = 0.2
# Past this far from the ground under it, the body is not standing (a jump, a
# flier, a fall): nothing is done.
const STANDING_GAP: float = 0.15
# A leg is never bent straighter than this share of its length (the build's
# own limit for the clips).
const REACH: float = 0.985
# Seconds the sinking body, a foot's shift and the whole of this take to
# settle (each eased toward where it is headed).
const DROP_SETTLE: float = 0.08
const FOOT_SETTLE: float = 0.04
const ON_SETTLE: float = 0.15
# The most a foot is turned to lie along the ground, degrees; how high over its
# ground the front of a foot may be and still lie flat on it, and by how high
# it no longer does (metres).
const TILT_MAX: float = 35.0
const PLANT_LOW: float = 0.02
const PLANT_HIGH: float = 0.08
# How far either side of a foot the ground is read to find which way it slopes.
const SLOPE_PROBE: float = 0.12

## The body the model rides: its origin is at the soles.
var body: Node3D
## Whether the body is on its feet, so the feet should be put on the ground.
var wanted: bool = false
## How far over the body's soles the model is drawn (on a stair, whose steps the
## picture rides as a ramp): the feet go down, or up, to the treads by as much.
var lift: float = 0.0
## Where the ground is under a world point, for tests: called with (x, z,
## highest) and returning the height; empty for the zone's own ground.
var ground_fn: Callable
## What was done the last frame, for probes: the body's drop, and for each leg
## the ground under the foot, and the hip, knee, ankle and front of the foot in the world,
## as solved and (`clip`) as the clip had them that frame.
var last: Dictionary = {}

var _legs: Array[Dictionary] = []
var _roots: PackedInt32Array
var _drop: float = 0.0
var _shift: Dictionary = {}           # leg side -> its eased shift, metres
var _on: float = 0.0
var _last_usec: int = 0
var _obstacles: ZoneObstacles
var _terrain: TerrainMesh


# A foot solve for `skel` from the notes' `leg_bones`, or null when the notes
# name none or the skeleton lacks one of them.
static func make(skel: Skeleton3D, notes: Resource) -> RaceFootIK:
	var bones: Dictionary = notes.get_meta("leg_bones", {})
	if skel == null or bones.is_empty():
		return null
	var ik := RaceFootIK.new()
	ik.name = "RaceFootIK"
	for side: String in bones:
		var names: Dictionary = bones[side]
		var leg := {"side": side}
		for part: String in ["thigh", "shin", "foot", "tip"]:
			var i: int = skel.find_bone(str(names.get(part, "")))
			if i < 0:
				return null
			leg[part] = i
		leg["thigh_end"] = skel.get_bone_parent(leg["shin"])
		leg["shin_end"] = skel.get_bone_parent(leg["foot"])
		ik._legs.append(leg)
		ik._shift[side] = 0.0
	for i in skel.get_bone_count():
		if skel.get_bone_parent(i) < 0:
			ik._roots.append(i)
	ik.influence = 0.0
	skel.add_child(ik)
	return ik


func _ready() -> void:
	_obstacles = ZoneObstacles.shared()


func _process_modification() -> void:
	var skel := get_skeleton()
	var now := Time.get_ticks_usec()
	var delta: float = clampf((now - _last_usec) / 1e6, 0.0, 0.1) if _last_usec > 0 else 0.0
	_last_usec = now
	last = {}
	_terrain = get_tree().get_first_node_in_group(TerrainMesh.GROUP) as TerrainMesh if is_inside_tree() else null
	if skel == null or body == null or _legs.is_empty():
		return
	var to_world := skel.global_transform
	var to_skel := to_world.affine_inverse()
	var body_y: float = body.global_position.y
	var under: float = _ground(body.global_position.x, body.global_position.z, body_y)
	var on_to: float = 1.0 if wanted and absf(under - body_y) <= STANDING_GAP else 0.0
	_on = on_to if delta <= 0.0 else lerpf(_on, on_to, 1.0 - exp(-delta / ON_SETTLE))
	if on_to == 0.0 and _on < 0.01:
		_on = 0.0
	influence = _on
	if _on == 0.0:
		_drop = 0.0
		for side: String in _shift:
			_shift[side] = 0.0
		return
	# Where each foot is in the clip, the ground under it, and how far the foot
	# must go up or down to keep its height over that ground.
	var lowest: float = 0.0
	var reads: Array[Dictionary] = []
	for leg in _legs:
		var ankle_w: Vector3 = to_world * skel.get_bone_global_pose(leg["foot"]).origin
		var tip_w: Vector3 = to_world * skel.get_bone_global_pose(leg["tip"]).origin
		var ground: float = _ground(ankle_w.x, ankle_w.z, body_y)
		var shift: float = clampf(ground - under - lift, -FOOT_SHIFT_MAX, FOOT_SHIFT_MAX)
		var eased: float = shift if delta <= 0.0 else lerpf(_shift[leg["side"]], shift, 1.0 - exp(-delta / FOOT_SETTLE))
		_shift[leg["side"]] = eased
		lowest = minf(lowest, eased)
		reads.append({"ground": ground, "shift": eased, "ankle_w": ankle_w,
				"height": tip_w.y - body_y, "clip": {
					"hip": to_world * skel.get_bone_global_pose(leg["thigh"]).origin,
					"knee": to_world * skel.get_bone_global_pose(leg["shin"]).origin,
					"ankle": ankle_w, "tip": tip_w}})
	var drop_to: float = minf(-lowest, DROP_MAX)
	_drop = drop_to if delta <= 0.0 else lerpf(_drop, drop_to, 1.0 - exp(-delta / DROP_SETTLE))
	# Sink the body: every chain hangs from a root, so each root goes down.
	var down_s: Vector3 = to_skel.basis * Vector3(0.0, -_drop, 0.0)
	for r in _roots:
		skel.set_bone_pose_position(r, skel.get_bone_pose_position(r) + down_s)
	var up_s: Vector3 = (to_skel.basis * Vector3.UP).normalized()
	var unit: float = (to_skel.basis * Vector3.UP).length()   # metres to the skeleton's units
	last["drop"] = _drop
	for k in _legs.size():
		var leg: Dictionary = _legs[k]
		var read: Dictionary = reads[k]
		var lift: float = (read["shift"] + _drop) * unit
		_bend(skel, leg, lift * up_s, _tilt(read, to_skel, up_s))
		last[leg["side"]] = {
			"ground": read["ground"],
			"hip": to_world * skel.get_bone_global_pose(leg["thigh"]).origin,
			"knee": to_world * skel.get_bone_global_pose(leg["shin"]).origin,
			"ankle": to_world * skel.get_bone_global_pose(leg["foot"]).origin,
			"tip": to_world * skel.get_bone_global_pose(leg["tip"]).origin,
			"clip": read["clip"],
		}


# Bend `leg` so its ankle moves by `move` (skeleton space) from where the clip
# put it, the knee kept in the plane the clip bent it in, and turn the foot by
# `tilt` as well.
func _bend(skel: Skeleton3D, leg: Dictionary, move: Vector3, tilt: Quaternion) -> void:
	var hip: Vector3 = skel.get_bone_global_pose(leg["thigh"]).origin
	var knee: Vector3 = skel.get_bone_global_pose(leg["shin"]).origin
	var ankle: Vector3 = skel.get_bone_global_pose(leg["foot"]).origin
	var upper: float = hip.distance_to(knee)
	var lower: float = knee.distance_to(ankle)
	if upper < 1e-5 or lower < 1e-5:
		return
	var to_target: Vector3 = ankle + move - hip
	var reach: float = clampf(to_target.length(), absf(upper - lower) + 1e-4, (upper + lower) * REACH)
	var axis: Vector3 = (ankle - hip).normalized()
	var aim: Vector3 = to_target.normalized()
	# the way the knee points, off the line from the hip to the ankle, carried round with the line
	var pole: Vector3 = (knee - hip) - axis * (knee - hip).dot(axis)
	if pole.length() < 1e-5:
		pole = skel.get_bone_global_pose(leg["shin"]).basis.z
	pole = (_arc(axis, aim) * pole)
	pole = (pole - aim * pole.dot(aim)).normalized()
	var cos_hip: float = clampf((upper * upper + reach * reach - lower * lower) / (2.0 * upper * reach), -1.0, 1.0)
	var knee_to: Vector3 = hip + aim * (upper * cos_hip) + pole * (upper * sqrt(1.0 - cos_hip * cos_hip))
	var ankle_to: Vector3 = hip + aim * reach
	# the thigh, a root, turned about the hip so the knee comes to its place
	var turn_thigh: Quaternion = _arc((knee - hip).normalized(), (knee_to - hip).normalized())
	var ankle_carried: Vector3 = hip + turn_thigh * (ankle - hip)
	var turn_shin: Quaternion = _arc((ankle_carried - knee_to).normalized(), (ankle_to - knee_to).normalized())
	# Each bone turned about its own joint, worked as whole transforms so a bone's
	# scale in the clip (the legs may stretch) is kept and carried to its children.
	var about_hip := Transform3D(Basis(turn_thigh), hip - turn_thigh * hip)
	var about_knee := Transform3D(Basis(turn_shin), knee_to - turn_shin * knee_to)
	var thigh_g: Transform3D = about_hip * skel.get_bone_global_pose(leg["thigh"])
	var thigh_end_g: Transform3D = about_hip * skel.get_bone_global_pose(leg["thigh_end"])
	var shin_g: Transform3D = about_knee * about_hip * skel.get_bone_global_pose(leg["shin"])
	var shin_end_g: Transform3D = about_knee * about_hip * skel.get_bone_global_pose(leg["shin_end"])
	# the foot keeps the turn the clip gave it, laid along the slope, at the ankle's new place
	var foot_g: Transform3D = skel.get_bone_global_pose(leg["foot"])
	foot_g = Transform3D(Basis(tilt) * foot_g.basis, ankle_to)
	_set_pose(skel, leg["thigh"], thigh_g)
	_set_pose(skel, leg["shin"], thigh_end_g.affine_inverse() * shin_g)
	_set_pose(skel, leg["foot"], shin_end_g.affine_inverse() * foot_g)


static func _set_pose(skel: Skeleton3D, bone: int, pose: Transform3D) -> void:
	skel.set_bone_pose_position(bone, pose.origin)
	skel.set_bone_pose_rotation(bone, pose.basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(bone, pose.basis.get_scale())


# How to turn a foot so it lies along the slope under it (skeleton space): the
# turn from straight up to the ground's own up, at most TILT_MAX, and only as
# much as the front of the foot is down on the ground.
func _tilt(read: Dictionary, to_skel: Transform3D, up_s: Vector3) -> Quaternion:
	var at: Vector3 = read["ankle_w"]
	var ground: float = read["ground"]
	var hx: float = _ground(at.x + SLOPE_PROBE, at.z, ground) - _ground(at.x - SLOPE_PROBE, at.z, ground)
	var hz: float = _ground(at.x, at.z + SLOPE_PROBE, ground) - _ground(at.x, at.z - SLOPE_PROBE, ground)
	var normal := Vector3(-hx, 2.0 * SLOPE_PROBE, -hz).normalized()
	var angle: float = minf(Vector3.UP.angle_to(normal), deg_to_rad(TILT_MAX))
	var planted: float = 1.0 - smoothstep(PLANT_LOW, PLANT_HIGH, read["height"])
	if angle < 1e-4 or planted <= 0.0:
		return Quaternion.IDENTITY
	var axis_w: Vector3 = Vector3.UP.cross(normal).normalized()
	var axis_s: Vector3 = (to_skel.basis * axis_w).normalized()
	return Quaternion(axis_s, angle * planted)


# The shortest turn taking direction `from` to direction `to`.
static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var c: Vector3 = from.cross(to)
	var d: float = from.dot(to)
	if c.length() < 1e-6:
		return Quaternion.IDENTITY if d > 0.0 else Quaternion(from.cross(Vector3.RIGHT if absf(from.x) < 0.9 else Vector3.UP).normalized(), PI)
	return Quaternion(c.normalized(), atan2(c.length(), d))


# The ground under a world point for a body whose soles are at `feet`: the
# zone's terrain, or a top of the scenery within a step over the feet,
# whichever is higher; level ground at 0 with no zone.
func _ground(x: float, z: float, feet: float) -> float:
	if ground_fn.is_valid():
		return ground_fn.call(x, z, feet + ZoneObstacles.STEP_UP)
	var g: float = 0.0
	if _terrain != null:
		g = _terrain.height_at(x - _terrain.global_position.x, z - _terrain.global_position.z) + _terrain.global_position.y
	if _obstacles != null:
		var top: float = _obstacles.stand_top(Vector2(x, z), feet + ZoneObstacles.STEP_UP)
		if not is_nan(top) and top > g:
			g = top
	return g
