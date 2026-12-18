extends SceneTree
# Headless probe for feet on slopes (2026-12-12, scripts/race_foot_ik.gd): the gnome is
# mounted on a body as player.gd mounts it, stood on a tilted plane (the foot solve's
# `ground_fn`, so no zone is needed), and checked for what a player would see go wrong: a
# foot sunk into the hill or standing on air, a leg stretched or shortened, a knee bent
# the wrong way, a foot not lying along the slope, anything changed on level ground, or the
# feet still being moved for a body that is not on them (in the air, seated). Exits 1 on
# any miss. Run:
#   godot --headless --path . -s tools/probe_feet_on_slopes.gd

const RACE := "Gnome"
# How near, metres, a foot must keep the height over its own ground the clip gave it over
# flat ground, and a bone's length must stay what it was.
const HEIGHT_SLACK := 0.012
const LENGTH_SLACK := 0.002
# How far under the ground the front of a planted foot may go on the run up a hill.
const SINK_SLACK := 0.02

var _fails: int = 0
var _slope := Vector2.ZERO        # rise per metre along x and along z
var _origin := Vector3.ZERO       # a point on the plane

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

func _initialize() -> void:
	_run()

func _ground(x: float, z: float, _highest: float) -> float:
	return _origin.y + (x - _origin.x) * _slope.x + (z - _origin.z) * _slope.y

func _set_slope(degrees: float, uphill: Vector2) -> void:
	var rise: float = tan(deg_to_rad(degrees))
	_slope = uphill.normalized() * rise

func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame

# Move `body` along `dir` at `speed`, kept on the plane, a tick at a time; returns the
# deepest any planted toe went under its ground (metres, more than 0 when under).
func _walk(body: Node3D, ik: RaceFootIK, dir: Vector3, speed: float, seconds: float) -> float:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	var deepest: float = -INF
	for i in int(seconds / dt):
		var p: Vector3 = body.global_position + dir * speed * dt
		p.y = _ground(p.x, p.z, 0.0)
		body.global_position = p
		await physics_frame
		for side: String in ["L", "R"]:
			if ik.last.has(side):
				var tip: Vector3 = ik.last[side]["tip"]
				deepest = maxf(deepest, _ground(tip.x, tip.z, 0.0) - tip.y)
	return deepest

# The solve's last frame against the clip's own pose of the same frame (the solve keeps
# both, since Godot puts the clip's pose back once it is drawn): for each
# leg how far its ankle's height over its own ground is from the clip's over the body's,
# the worst change in a leg bone's length, and whether its knee points the way it did.
func _against_clip(body: Node3D, ik: RaceFootIK) -> Dictionary:
	var out := {"height": 0.0, "length": 0.0, "knees": true}
	for side: String in ["L", "R"]:
		if not ik.last.has(side):
			out["height"] = INF
			continue
		var got: Dictionary = ik.last[side]
		var clip_ankle: Vector3 = got["clip"]["ankle"]
		var clip_knee: Vector3 = got["clip"]["knee"]
		var clip_hip: Vector3 = got["clip"]["hip"]
		var want: float = clip_ankle.y - body.global_position.y
		var have: float = got["ankle"].y - got["ground"]
		out["height"] = maxf(out["height"], absf(have - want))
		out["length"] = maxf(out["length"], absf(got["hip"].distance_to(got["knee"]) - clip_hip.distance_to(clip_knee)))
		out["length"] = maxf(out["length"], absf(got["knee"].distance_to(got["ankle"]) - clip_knee.distance_to(clip_ankle)))
		var ahead: Vector3 = -body.global_basis.z
		var clip_bend: float = (clip_knee - (clip_hip + clip_ankle) * 0.5).dot(ahead)
		var bend: float = (got["knee"] - (got["hip"] + got["ankle"]) * 0.5).dot(ahead)
		if signf(bend) != signf(clip_bend) and absf(clip_bend) > 0.005:
			out["knees"] = false
	return out

func _run() -> void:
	var body := CharacterBody3D.new()
	root.add_child(body)
	var mount := MeshInstance3D.new()
	mount.mesh = CapsuleMesh.new()
	mount.position.y = 1.0
	body.add_child(mount)
	var animator: RaceAnimator = RaceModel.apply(mount, RACE)
	var model := mount.get_child(0) as Node3D
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var ik := skel.get_node_or_null("RaceFootIK") as RaceFootIK
	_check(animator != null and ik != null, "the model came with a foot solve, from its notes' legs")
	if ik == null:
		quit(1)
		return
	ik.ground_fn = _ground
	await _wait(1.0)

	# Level ground: nothing moves.
	_check(ik.influence > 0.99 and absf(float(ik.last.get("drop", 1.0))) < 0.001,
		"standing on level ground the body is not sunk (%.4f m)" % float(ik.last.get("drop", 1.0)))
	var flat: Dictionary = _against_clip(body, ik)
	_check(flat["height"] < 0.002 and flat["length"] < 0.001,
		"and the feet are where the clip has them (%.1f mm off)" % (flat["height"] * 1000.0))

	# Standing on slopes, every way round.
	for case: Array in [[15.0, Vector2(0, -1), "uphill ahead"], [15.0, Vector2(0, 1), "uphill behind"],
			[20.0, Vector2(-1, 0), "uphill to his left"], [20.0, Vector2(1, 1), "uphill behind to his right"],
			[30.0, Vector2(0, -1), "a steep 30 degrees ahead"]]:
		_set_slope(case[0], case[1])
		_origin = body.global_position
		await _wait(1.0)
		var got: Dictionary = _against_clip(body, ik)
		_check(got["height"] <= HEIGHT_SLACK,
			"standing on %.0f degrees %s, each foot keeps its height over its own ground (%.1f mm off)" % [
				case[0], case[2], got["height"] * 1000.0])
		_check(got["length"] <= LENGTH_SLACK and got["knees"],
			"and the legs keep their length and bend their knees forward (%.1f mm)" % (got["length"] * 1000.0))
		var tips_ok: bool = true
		for side: String in ["L", "R"]:
			var tip: Vector3 = ik.last[side]["tip"]
			var clip_tip: float = ik.last[side]["clip"]["tip"].y - body.global_position.y
			if absf(tip.y - _ground(tip.x, tip.z, 0.0) - clip_tip) > HEIGHT_SLACK:
				tips_ok = false
		_check(tips_ok, "and each foot lies along the slope (its toes as high over the ground as the clip has them)")
		_check(float(ik.last["drop"]) > 0.0, "and the body is sunk for the lower foot (%.3f m)" % float(ik.last["drop"]))

	# On the move, up, down and across a hill.
	_set_slope(15.0, Vector2(0, -1))
	_origin = body.global_position
	for run: Array in [[Vector3(0, 0, -1), 5.0, "running up"], [Vector3(0, 0, 1), 5.0, "running down (backing)"],
			[Vector3(0, 0, -1), 1.0, "walking up"], [Vector3(1, 0, 0), 5.0, "running across"]]:
		var deepest: float = await _walk(body, ik, run[0], run[1], 1.5)
		_check(deepest <= SINK_SLACK, "%s a 15 degree hill no toe goes into the ground (deepest %.1f mm)" % [
			run[2], deepest * 1000.0])
		await _walk(body, ik, run[0], 0.0, 0.3)

	# Off its feet nothing is moved.
	body.global_position.y += 1.0
	await _wait(1.0)
	_check(ik.influence == 0.0, "a body a metre over the ground (a jump, a flier) has its clip's legs (%.2f)" % ik.influence)
	body.global_position.y -= 1.0
	await _wait(1.0)
	_check(ik.influence > 0.99, "and on the ground again its feet are put on it (%.2f)" % ik.influence)
	animator.set_seated(true, true)
	await _wait(1.0)
	_check(ik.influence == 0.0, "seated, the seat's legs are left as they are (%.2f)" % ik.influence)
	animator.set_seated(false)
	await _wait(1.5)
	animator.died()
	await _wait(1.0)
	_check(ik.influence == 0.0, "dead, the body lies as it fell (%.2f)" % ik.influence)

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
