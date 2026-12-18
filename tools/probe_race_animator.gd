extends SceneTree
# Headless probe for the race models' animation (2026-12-02). The gnome is the first
# model built with clips (tools/blender/build_gnome_anims.py): this mounts it on a body
# the way player.gd and remote_player.gd do and checks what a player would see go wrong:
# the model sunk or floating, facing backward, a clip missing or not looping, the wrong
# clip for how the body moves (standing, the walk for slowed movement, the long-striding
# run for the rest), a gait not keeping pace with the ground, the two gaits
# flickering at one speed or swapping feet as one takes over, a teleport read as a
# sprint, a body running sideways or on a diagonal with its legs still running ahead (or
# pointing the wrong way, or its feet sliding, or the clips flickering between two ways),
# a jump on the run that is not the run's own leap off the nearer foot or does
# not set the stride down where the run takes it up, a stand that never shifts its weight
# or never looks round, shifts too soon, looks round from the wrong stand, turns the chest
# further than the head, or jumps as one of those takes over, a standing body turned on
# the spot with its feet carried round under it like a turntable's (or shuffling the wrong
# way round, or not as far as the body turns, or going on shuffling after the turning
# stops, or sliding its feet home when it does in place of stepping them home, or
# shuffling for a facing that was set at once, or under a body that is running or lying
# down), a seated body left standing there, or sitting with its feet slid out from under
# it, or shuffling round when it is turned where it sits, or getting up on the spot while
# the body runs off, a dead body left standing or breathing, or one that gets up, sits,
# jumps or shuffles while it lies there). Exits 1 on any miss. Run:
#   godot --headless --path . --fixed-fps 60 -s tools/probe_race_animator.gd
# At the fixed rate: the clips laid over the body advance on drawn frames, and a headless run
# draws as fast as the machine does, so without it the handover checks vary from run to run.

const RACE := "Gnome"
# How far the soles may sit off the ground, and how near the run's rate must be.
const FOOT_SLACK := 0.01
const RATE_SLACK := 0.05
# Metres the pelvis may move in one physics tick while standing: a shift of weight moves
# it about half a millimetre a tick at its fastest, a clip taking over on the wrong foot
# twenty at once.
const STAND_STEP := 0.003
# The trunk's bones: the pelvis, the chest and the head.
const PELVIS := "DEF-spine"
const CHEST := "DEF-spine.003"
const HEAD := "DEF-spine.006"
# How far a planted foot's ankle may travel over the ground, as a share of how far the
# body does in the same time. The run's own reads about 0.3 (the ankle rolls forward over
# the foot); legs still running ahead under a body going sideways read 1, and legs running
# the wrong way 2. And how near the pelvis must be turned to what the notes say, in degrees.
const PLANT_SLIP := 0.6
const TURNED_SLACK := 3.0
# Metres an ankle that is down may move over the ground from where it was put, while the
# body is turned on the spot. A foot carried round with the body, as the stand's are, moves
# nine centimetres in the time one of the turn's is down.
const TURN_DRIFT := 0.012
# How far above its standing height an ankle may be and still count as down.
const DOWN := 0.004
# Metres an ankle may be from where it stood while he sits down, sits and gets up. The clips
# hold both feet still (the build measures it); the model's import thins the keys of every
# bone to within a small angle, which down a folded leg is a few millimetres at the ankle.
const SEAT_DRIFT := 0.010
const SEAT_REACH := 0.14    # metres a foot may go from where it stood, sliding ahead over the ground
const SEAT_LIFT := 0.03     # metres a foot's ankle may rise above where it stood (it turns out as it slides)
const SEAT_HAND := 0.14     # metres above the ground the wrist of the hand he leans on may be, seated
# Metres a hand may move in one tick (at 60 a second) as a cast's hands come up into place or the
# spell's push takes over from them: about a metre a second. A snap into place was 56 mm.
const CAST_STEP_MOST := 0.02
# And the least a hand may move in a tick as the push takes over from the circling hands: they go
# round at 3 to 4 mm a tick, and one held where it was when the spell went off stops dead.
const CAST_CARRY_LEAST := 0.002

var _fails: int = 0

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

func _initialize() -> void:
	_run()

# Move `body` at `speed` metres a second along `dir` for `seconds`, a physics tick at a time.
func _move(body: Node3D, dir: Vector3, speed: float, seconds: float) -> void:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	for i in int(seconds / dt):
		body.global_position += dir * speed * dt
		await physics_frame

# Whether `clip` is one of the deaths (`death`, or a collapse for a body that dies on its feet).
func _dying(clip: StringName) -> bool:
	return str(clip).begins_with("death")

func _bone(skel: Skeleton3D, bone: String) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone)).origin

# Stand for up to `ticks` physics ticks, until `animator` plays one of `clips` and then four
# ticks more. Returns how far the pelvis moved in the worst single tick on the way: one clip
# taking over from another with a jump in the pose shows as one big step.
func _stand_until(animator: RaceAnimator, skel: Skeleton3D, clips: Array, ticks: int) -> float:
	var worst: float = 0.0
	var last: Vector3 = _bone(skel, "DEF-spine")
	var after: int = 4
	for i in ticks:
		await physics_frame
		var now: Vector3 = _bone(skel, "DEF-spine")
		worst = maxf(worst, now.distance_to(last))
		last = now
		if clips.has(animator.current_clip()):
			after -= 1
			if after <= 0:
				break
	return worst

# Turn `body` on the spot `rate` degrees a second to its left (less than 0, to its right)
# for `seconds`, a physics tick at a time.
func _spin(body: Node3D, rate: float, seconds: float) -> void:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	for i in int(seconds / dt):
		body.rotation.y += deg_to_rad(rate) * dt
		await physics_frame

# Turn `body` on as `_spin` does: how many times round its loop the clip in play went
# (less than 0, backward).
func _turn_loops(body: Node3D, player: AnimationPlayer, rate: float, seconds: float) -> float:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	var length: float = player.current_animation_length
	var last: float = player.current_animation_position
	var loops: float = 0.0
	for i in int(seconds / dt):
		body.rotation.y += deg_to_rad(rate) * dt
		await physics_frame
		var now: float = player.current_animation_position
		loops += (fposmod(now - last + 0.5 * length, length) - 0.5 * length) / length
		last = now
	return loops

# Turn `body` on as `_spin` does and watch both ankles: how far the one that moved most
# went over the ground from where it was put down, while it stayed down (`ankle_y` is an
# ankle's height when its foot is flat on the ground).
func _turn_drift(body: Node3D, skel: Skeleton3D, rate: float, seconds: float, ankle_y: float) -> float:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	var put: Dictionary = {}
	var worst: float = 0.0
	for i in int(seconds / dt):
		body.rotation.y += deg_to_rad(rate) * dt
		await physics_frame
		for bone: String in ["DEF-foot.L", "DEF-foot.R"]:
			var at: Vector3 = _bone(skel, bone)
			if at.y > ankle_y + DOWN:
				put.erase(bone)
			elif not put.has(bone):
				put[bone] = at
			else:
				var was: Vector3 = put[bone]
				worst = maxf(worst, Vector2(at.x - was.x, at.z - was.z).length())
	return worst

# Put the playing clip a tenth of a second from its end.
func _to_end(player: AnimationPlayer) -> void:
	player.seek(player.current_animation_length - 0.1, true)

# How far `bone` is turned from where it first was, in degrees, seen from above (the sign
# is the side).
func _turned(skel: Skeleton3D, bone: String, rest: Dictionary) -> float:
	var side: Vector3 = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone))).basis.x
	var now: float = rad_to_deg(atan2(side.z, side.x))
	if not rest.has(bone):
		rest[bone] = now
	return wrapf(now - float(rest[bone]), -180.0, 180.0)

# Which way `bone` points, to compare with another time: its basis in the world.
func _basis(skel: Skeleton3D, bone: String) -> Basis:
	return (skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone))).basis.orthonormalized()

# How far round `bone` is turned from where `was` had it, in degrees to the left of a body
# facing -Z, seen from above.
func _round(skel: Skeleton3D, bone: String, was: Basis) -> float:
	var ahead: Vector3 = (_basis(skel, bone) * was.inverse()) * Vector3.FORWARD
	return rad_to_deg(atan2(ahead.dot(Vector3.LEFT), ahead.dot(Vector3.FORWARD)))

# With the playing gait put `through` of the way into its cycle, where its left foot is on
# the ground, move `body` along `dir` for three ticks: how far the left ankle travelled
# over the ground along `dir`, as a share of how far the body did. Near 0 for a foot that
# holds its ground.
func _plant_slip(body: Node3D, skel: Skeleton3D, player: AnimationPlayer, dir: Vector3, through: float) -> float:
	player.seek(through * player.current_animation_length, true)
	var ankle: Vector3 = _bone(skel, "DEF-foot.L")
	var from: Vector3 = body.global_position
	await _move(body, dir, 5.0, 0.05)
	return (_bone(skel, "DEF-foot.L") - ankle).dot(dir) / (body.global_position - from).dot(dir)

# Watch a swing laid over `body` for `seconds`, moving it at `speed` along `dir`. Returns
# what was seen: how high `hand` got over the chest's foot ("high") and how far ahead of it
# ("ahead"), the furthest that hand went in one tick ("step"), how far the arm's root
# (`arm`) strayed from its place by the chest ("loose": `held` is its distance from the
# chest standing), how far the ankles moved over the ground when the body stood ("feet"),
# and how far round the chest went to his right and to his left ("wound", "struck") and the
# head either way ("head") from where each was as the watch began, in degrees.
func _watch_swing(body: Node3D, skel: Skeleton3D, hand: String, arm: String, held: float,
		dir: Vector3, speed: float, seconds: float) -> Dictionary:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	var seen: Dictionary = {"high": -INF, "ahead": -INF, "step": 0.0, "step_chest": 0.0, "loose": 0.0, "feet": 0.0,
			"wound": 0.0, "struck": 0.0, "head": 0.0}
	var chest_was: Basis = _basis(skel, CHEST)
	var head_was: Basis = _basis(skel, HEAD)
	var last: Vector3 = body.global_transform.affine_inverse() * _bone(skel, hand)
	var last_on_chest: Vector3 = chest_was.inverse() * (_bone(skel, hand) - _bone(skel, CHEST))
	var ankles: Array[Vector3] = [_bone(skel, "DEF-foot.L"), _bone(skel, "DEF-foot.R")]
	for i in int(seconds / dt):
		body.global_position += dir * speed * dt
		await physics_frame
		var chest: Vector3 = _bone(skel, CHEST)
		var at: Vector3 = _bone(skel, hand)
		seen["high"] = maxf(seen["high"], at.y - chest.y)
		seen["ahead"] = maxf(seen["ahead"], (at - chest).dot(-body.global_basis.z))
		var in_body: Vector3 = body.global_transform.affine_inverse() * at
		seen["step"] = maxf(seen["step"], in_body.distance_to(last))
		last = in_body
		# the same on the chest: what the overlay does, whatever the body under it does
		var on_chest: Vector3 = _basis(skel, CHEST).inverse() * (at - chest)
		seen["step_chest"] = maxf(seen["step_chest"], on_chest.distance_to(last_on_chest))
		last_on_chest = on_chest
		seen["loose"] = maxf(seen["loose"], absf(_bone(skel, arm).distance_to(chest) - held))
		var chest_round: float = _round(skel, CHEST, chest_was)
		seen["wound"] = minf(seen["wound"], chest_round)
		seen["struck"] = maxf(seen["struck"], chest_round)
		seen["head"] = maxf(seen["head"], absf(_round(skel, HEAD, head_was)))
		seen["feet"] = maxf(seen["feet"], maxf(_bone(skel, "DEF-foot.L").distance_to(ankles[0]),
				_bone(skel, "DEF-foot.R").distance_to(ankles[1])))
	return seen

# Watch both hands for `seconds` while the body moves at `speed` along `dir`. For the left
# hand and the right ("_l", "_r") it returns the lowest and the mean height over the chest
# ("low", "mean"), the least and the most it was ahead of the chest ("near", "far"), the
# furthest it was from its own shoulder ("reach": a straight arm's is its length) and how
# far across the path it went round was, in the body's own frame ("span"); and for both
# together the biggest step either took in one tick ("step"), the smallest ("slowest": a hand
# that stops dead shows here), how far
# either arm came off its place by the chest ("loose": `held_l` and `held_r` are those
# distances standing) and how far the ankles moved over the ground ("feet"). `act`, if given,
# is called at tick `act_at` (to watch from a moment before something is told to the model).
func _watch_hands(body: Node3D, skel: Skeleton3D, held_l: float, held_r: float,
		dir: Vector3, speed: float, seconds: float, act_at: int = -1, act: Callable = Callable()) -> Dictionary:
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	var seen: Dictionary = {"step": 0.0, "slowest": INF, "loose": 0.0, "feet": 0.0}
	var sides: Dictionary = {"_l": ["DEF-hand.L", "DEF-upper_arm.L", held_l], "_r": ["DEF-hand.R", "DEF-upper_arm.R", held_r]}
	var last: Dictionary = {}
	var least: Dictionary = {}
	var most: Dictionary = {}
	var sum: Dictionary = {}
	for side: String in sides:
		seen["low" + side] = INF
		seen["near" + side] = INF
		seen["far" + side] = -INF
		seen["reach" + side] = 0.0
		sum[side] = 0.0
		seen["on_chest" + side] = Vector3.ZERO
		last[side] = body.global_transform.affine_inverse() * _bone(skel, sides[side][0])
		least[side] = last[side]
		most[side] = last[side]
	var ankles: Array[Vector3] = [_bone(skel, "DEF-foot.L"), _bone(skel, "DEF-foot.R")]
	var ticks: int = int(seconds / dt)
	for i in ticks:
		if i == act_at and act.is_valid():
			act.call()
		body.global_position += dir * speed * dt
		await physics_frame
		var chest: Vector3 = _bone(skel, CHEST)
		for side: String in sides:
			var at: Vector3 = _bone(skel, sides[side][0])
			var ahead: float = (at - chest).dot(-body.global_basis.z)
			seen["low" + side] = minf(seen["low" + side], at.y - chest.y)
			seen["near" + side] = minf(seen["near" + side], ahead)
			seen["far" + side] = maxf(seen["far" + side], ahead)
			seen["reach" + side] = maxf(seen["reach" + side], at.distance_to(_bone(skel, sides[side][1])))
			sum[side] += at.y - chest.y
			seen["on_chest" + side] += _basis(skel, CHEST).inverse() * (at - chest)
			var in_body: Vector3 = body.global_transform.affine_inverse() * at
			seen["step"] = maxf(seen["step"], in_body.distance_to(last[side]))
			seen["slowest"] = minf(seen["slowest"], in_body.distance_to(last[side]))
			last[side] = in_body
			least[side] = (least[side] as Vector3).min(in_body)
			most[side] = (most[side] as Vector3).max(in_body)
			seen["loose"] = maxf(seen["loose"], absf(_bone(skel, sides[side][1]).distance_to(chest) - float(sides[side][2])))
		seen["feet"] = maxf(seen["feet"], maxf(_bone(skel, "DEF-foot.L").distance_to(ankles[0]),
				_bone(skel, "DEF-foot.R").distance_to(ankles[1])))
	for side: String in sides:
		seen["mean" + side] = float(sum[side]) / maxi(ticks, 1)
		seen["on_chest" + side] = (seen["on_chest" + side] as Vector3) / maxi(ticks, 1)
		seen["span" + side] = ((most[side] as Vector3) - (least[side] as Vector3)).length()
	return seen

func _run() -> void:
	var cfg: Dictionary = RaceModel.MODELS[RACE]
	var notes: Resource = load(cfg["anim"])
	_check(notes != null, "the model's notes file loads (%s)" % cfg["anim"])
	if notes == null:
		quit(1)
		return
	var clips: Dictionary = notes.get_meta("clips", {})
	var ground_speed: float = float(clips.get("run", {}).get("ground_speed", 0.0))
	var walk_speed: float = float(clips.get("walk", {}).get("ground_speed", 0.0))
	var run_from: float = float(clips.get("run", {}).get("from_speed", 0.0))
	_check(clips.has("idle") and walk_speed > 0.0 and ground_speed > 0.0,
		"the notes list idle, walk and run, and how fast each gait covers ground (%.3f and %.3f m/s)" % [walk_speed, ground_speed])
	_check(float(clips.get("walk", {}).get("from_speed", -1.0)) == 0.0 and run_from > 1.0 and run_from < 4.5,
		"the walk is for any movement, and the run takes over at %.1f m/s, under the game's run speed" % run_from)
	var gaits: Array = clips.keys().filter(func(c: String) -> bool:
		return clips[c].has("ground_speed") and not bool(clips[c].get("crouched", false)) and not bool(clips[c].get("sneak", false)))
	gaits.sort()
	_check(gaits == ["run", "walk"], "the walk and the run are the only gaits standing (the notes list %s)" % [gaits])
	for one_shot: String in ["windup", "jump", "land"]:
		_check(clips.has(one_shot) and not bool(clips[one_shot]["loop"]), "the notes list %s as a one-shot" % one_shot)
	_check(clips.has("fall") and bool(clips["fall"]["loop"]), "the notes list fall as a loop")
	# The run to each side and on each forward diagonal: the run's own clips, its legs
	# turned that far round. The walk has none.
	var sides: Dictionary = {}
	for clip: String in clips:
		if str(clips[clip].get("turned_of", "")) == "run":
			sides[float(clips[clip].get("turned", 0.0))] = StringName(clip)
	_check(sides.size() == 4 and sides.has(90.0) and sides.has(-90.0) and sides.has(45.0) and sides.has(-45.0),
		"the notes list the run turned to each side and each forward diagonal (%s)" % [sides])
	if not (sides.has(90.0) and sides.has(-90.0) and sides.has(45.0) and sides.has(-45.0)):
		quit(1)
		return
	_check(sides.values().all(func(c: StringName) -> bool:
			return bool(clips[String(c)]["loop"]) and is_equal_approx(float(clips[String(c)]["length"]), float(clips["run"]["length"]))),
		"each is a loop as long as the run (%.3f s)" % float(clips["run"]["length"]))
	_check(not clips.values().any(func(facts: Dictionary) -> bool: return str(facts.get("turned_of", "")) == "walk"),
		"the walk has no clips of its own to the side")
	# The stand: a loop on each foot and a shift of weight each way between them, each
	# shift as long as the loop it takes over from.
	var shifts: Dictionary = {}
	for clip: String in clips:
		# a shift goes from one stand to another; a look (and the seat's own) ends where it began
		if clips[clip].has("from_idle") and str(clips[clip]["from_idle"]) != str(clips[clip].get("to_idle", "")):
			shifts[str(clips[clip]["from_idle"])] = clip
	var other: String = str(clips.get(shifts.get("idle", ""), {}).get("to_idle", ""))
	_check(shifts.size() == 2 and other != "" and other != "idle" and clips.has(other) and bool(clips[other]["loop"]),
		"the notes list a second stand, a loop (%s), and a shift of weight to it from idle (%s)" % [other, shifts.get("idle", "none")])
	if shifts.size() != 2 or not clips.has(other):
		quit(1)
		return
	_check(str(clips[shifts.get(other, "")].get("to_idle", "")) == "idle",
		"and a shift back from it to idle (%s)" % shifts.get(other, "none"))
	_check(shifts.values().all(func(c: String) -> bool:
			return not bool(clips[c]["loop"]) and is_equal_approx(float(clips[c]["length"]), float(clips["idle"]["length"]))),
		"each shift is a one-shot as long as the stand's loop (%.1f s)" % float(clips["idle"]["length"]))
	# The looks: from each stand, two clips that begin and end in it.
	var looks: Dictionary = {"idle": [], other: []}
	for clip: String in clips:
		var from: String = str(clips[clip].get("from_idle", ""))
		if from != "" and from == str(clips[clip].get("to_idle", "")) and looks.has(from):
			looks[from].append(StringName(clip))
	_check(looks["idle"].size() == 2 and looks[other].size() == 2,
		"the notes list two looks from each stand (%s; %s)" % [looks["idle"], looks[other]])
	if looks["idle"].is_empty() or looks[other].is_empty():
		quit(1)
		return
	_check((looks["idle"] + looks[other]).all(func(c: StringName) -> bool:
			return not bool(clips[String(c)]["loop"]) and is_equal_approx(float(clips[String(c)]["length"]), float(clips["idle"]["length"]))),
		"each look is a one-shot as long as the stand's loop")
	# The run's own jumps: a leap off each foot, half a stride apart, each as long in the
	# stride as the other.
	var leaps: Array = clips.keys().filter(func(c: String) -> bool: return str(clips[c].get("of_gait", "")) == "run")
	leaps.sort()
	_check(leaps.size() == 2, "the notes list two jumps of the run's own, one off each foot (%s)" % [leaps])
	if leaps.size() != 2:
		quit(1)
		return
	var gap: float = fposmod(float(clips[leaps[0]]["leaves_at"]) - float(clips[leaps[1]]["leaves_at"]), 1.0)
	var spans: Array = leaps.map(func(c: String) -> float:
		return fposmod(float(clips[c]["lands_at"]) - float(clips[c]["leaves_at"]), 1.0))
	_check(absf(gap - 0.5) < 0.001 and absf(spans[0] - spans[1]) < 0.001 and not bool(clips[leaps[0]]["loop"]),
		"they are one-shots that leave the run half a stride apart and cover the same part of it (%.3f of a cycle)" % spans[0])

	# A body with a capsule "Visual" a metre up, as the player scenes have.
	var body := CharacterBody3D.new()
	root.add_child(body)
	var mount := MeshInstance3D.new()
	mount.mesh = CapsuleMesh.new()
	mount.position.y = 1.0
	body.add_child(mount)
	RaceModel.apply(mount, RACE)
	_check(mount.mesh == null and mount.get_child_count() == 1, "the model takes the capsule's place")
	var model := mount.get_child(0) as Node3D
	var animator := model.get_node_or_null("RaceAnimator") as RaceAnimator
	# each hand's first swing every time, until the section on the others
	if animator != null:
		animator.variety = false
	_check(animator != null, "the model came with an animator")
	if animator == null:
		quit(1)
		return
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for clip: String in clips:
		var has: bool = player.has_animation(clip)
		_check(has, "the model has the clip the notes name: %s" % clip)
		if not has:
			continue
		var anim: Animation = player.get_animation(clip)
		_check(absf(anim.length - float(clips[clip]["length"])) < 0.02,
			"%s is as long as the notes say (%.3f s)" % [clip, anim.length])
		_check((anim.loop_mode == Animation.LOOP_LINEAR) == bool(clips[clip]["loop"]),
			"%s loops as the notes say" % clip)

	# Standing where it should and facing where it should. A frame first: a node added
	# in _initialize is not in the tree, and has no place in the world, until one has run.
	await physics_frame
	var low: float = INF
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		low = minf(low, box.position.y)
	_check(absf(low) <= FOOT_SLACK, "the soles rest on the ground (lowest point at y %.3f)" % low)
	var ankle: Vector3 = _bone(skel, "DEF-foot.L")
	var toes: Vector3 = _bone(skel, "DEF-toe.L")
	_check(toes.z < ankle.z - 0.02, "the toes point the way the body moves (-Z)")
	_check(ankle.x < -0.02, "the left foot is on the body's left (-X when facing -Z)")

	# What plays, and how fast.
	for i in 12:
		await physics_frame
	_check(animator.current_clip() == &"idle", "standing still plays idle")
	_check(is_equal_approx(player.speed_scale, 1.0), "idle plays at its own rate")

	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	var want: float = clampf(5.0 / ground_speed, RaceAnimator.GAIT_RATE_MIN, RaceAnimator.GAIT_RATE_MAX)
	_check(animator.current_clip() == &"run", "moving at the game's run speed plays run")
	_check(absf(player.speed_scale - want) <= RATE_SLACK,
		"at 5 m/s the run plays at %.2f times its own rate (it plays at %.2f)" % [want, player.speed_scale])
	_check(want * ground_speed >= 4.9, "so the feet keep pace with the ground at 5 m/s (no slide)")
	var before: Vector3 = _bone(skel, "DEF-foot.L") - body.global_position
	await _move(body, Vector3.FORWARD, 5.0, 0.1)
	var after: Vector3 = _bone(skel, "DEF-foot.L") - body.global_position
	_check(before.distance_to(after) > 0.02, "the run moves the legs (the ankle went %.3f m)" % before.distance_to(after))

	# A slowed body still runs down to the run's starting speed: at a crouch's 2.5 m/s the
	# run plays, slowed to the ground.
	await _move(body, Vector3.FORWARD, 2.5, 0.6)
	_check(animator.current_clip() == &"run" and absf(player.speed_scale - 2.5 / ground_speed) <= RATE_SLACK,
		"at 2.5 m/s the run plays, at %.2f times its own rate (it plays at %.2f)" % [2.5 / ground_speed, player.speed_scale])

	# Slowing: the run is kept a little under its own starting speed, then the walk takes
	# over with the same foot forward.
	var slow: float = run_from - 0.6
	await _move(body, Vector3.FORWARD, run_from - 0.15, 0.6)
	_check(animator.current_clip() == &"run", "just under the run's starting speed, a body already running keeps the run")
	var through_run: float = player.current_animation_position / player.current_animation_length
	await _move(body, Vector3.FORWARD, slow, 0.02)
	while animator.current_clip() == &"run":
		through_run = player.current_animation_position / player.current_animation_length
		await _move(body, Vector3.FORWARD, slow, 0.02)
	var through_walk: float = player.current_animation_position / player.current_animation_length
	var apart: float = absf(fposmod(through_walk - through_run + 0.5, 1.0) - 0.5)
	_check(apart < 0.15, "the walk takes over where the run was in its step (%.2f of a cycle apart)" % apart)
	await _move(body, Vector3.FORWARD, slow, 0.5)
	_check(animator.current_clip() == &"walk" and absf(player.speed_scale - slow / walk_speed) <= RATE_SLACK,
		"at %.1f m/s the walk plays, at %.2f times its own rate (it plays at %.2f)" % [slow, slow / walk_speed, player.speed_scale])
	await _move(body, Vector3.FORWARD, run_from - 0.15, 0.6)
	_check(animator.current_clip() == &"walk", "just under the run's starting speed, a body walking keeps the walk")

	# A walk at a stroll's speed plays near its own rate; speeding up, the run takes over.
	await _move(body, Vector3.FORWARD, 0.8, 1.0)
	_check(animator.current_clip() == &"walk" and absf(player.speed_scale - 0.8 / walk_speed) <= RATE_SLACK,
		"at 0.8 m/s the walk plays, at %.2f times its own rate (it plays at %.2f)" % [0.8 / walk_speed, player.speed_scale])
	await _move(body, Vector3.FORWARD, run_from + 0.2, 0.6)
	_check(animator.current_clip() == &"run", "past the run's starting speed (%.1f m/s) the run takes over" % run_from)

	# Backing up plays the gait in reverse. The body faces -Z with its left at -X.
	await _move(body, Vector3.BACK, 5.0, 0.6)
	_check(animator.current_clip() == &"run" and animator.is_backing(), "backing up at run speed plays the run, read as backing up")
	_check(absf(player.speed_scale + want) <= RATE_SLACK,
		"the run plays in reverse at the same rate (%.2f, wanted %.2f)" % [player.speed_scale, -want])
	var pos_a: float = player.current_animation_position
	await _move(body, Vector3.BACK, 5.0, 0.1)
	var went: float = fposmod(player.current_animation_position - pos_a + player.current_animation_length * 0.5,
		player.current_animation_length) - player.current_animation_length * 0.5
	_check(went < -0.05, "backing up, the clip runs backward (%.3f s in 0.1 s)" % went)

	# Sideways and on the diagonals the run plays its own clip run that way, the legs
	# pointing the way the body goes; behind the sides, the opposite diagonal backward.
	# The eight ways the keys can send a body, taken in turn round the circle.
	var fwd_left: Vector3 = (Vector3.FORWARD + Vector3.LEFT).normalized()
	var fwd_right: Vector3 = (Vector3.FORWARD + Vector3.RIGHT).normalized()
	var eight: Array = [
		[Vector3.FORWARD, &"run", false, "ahead"],
		[fwd_left, sides[45.0], false, "ahead and to its left"],
		[Vector3.LEFT, sides[90.0], false, "to its left"],
		[-fwd_right, sides[-45.0], true, "back and to its left"],
		[Vector3.BACK, &"run", true, "back"],
		[-fwd_left, sides[45.0], true, "back and to its right"],
		[Vector3.RIGHT, sides[-90.0], false, "to its right"],
		[fwd_right, sides[-45.0], false, "ahead and to its right"],
	]
	for way: Array in eight:
		await _move(body, way[0], 5.0, 0.6)
		_check(animator.current_clip() == way[1] and animator.is_backing() == way[2]
				and absf(player.speed_scale - (-want if way[2] else want)) <= RATE_SLACK,
			"a body moving %s at 5 m/s plays %s %s at the run's rate (it plays %s at %.2f)" % [
				way[3], way[1], "backward" if way[2] else "forward", animator.current_clip(), player.speed_scale])
		# the planted foot holds its ground: the legs really do run the way the body goes
		var slip: float = await _plant_slip(body, skel, player, way[0], 0.15 if way[2] else 0.02)
		_check(absf(slip) <= PLANT_SLIP,
			"and its planted foot holds its ground (it travels %.2f of what the body does; %.2f allowed)" % [slip, PLANT_SLIP])
	# In each of the run's side clips the pelvis is turned as far round as the notes say
	# (the legs point the way they run), the chest the same way and about half as far, the
	# head less again: he goes on looking where he faces. Measured against the run itself
	# at the same point of the stride.
	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	var at: float = 0.3 * player.current_animation_length
	player.seek(at, true)
	var ahead: Dictionary = {PELVIS: _basis(skel, PELVIS), CHEST: _basis(skel, CHEST), HEAD: _basis(skel, HEAD)}
	for turned: float in [90.0, -90.0, 45.0, -45.0]:
		await _move(body, Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(turned)), 5.0, 0.6)
		_check(is_equal_approx(animator.way(), turned), "running %.0f degrees round, the clip in play is the one turned %.0f (%s)" % [
			turned, animator.way(), animator.current_clip()])
		player.seek(at, true)
		var pelvis: float = _round(skel, PELVIS, ahead[PELVIS])
		var chest: float = _round(skel, CHEST, ahead[CHEST])
		var head: float = _round(skel, HEAD, ahead[HEAD])
		_check(absf(pelvis - turned) <= TURNED_SLACK, "in %s the pelvis is turned %.0f degrees to his left (the notes say %.0f)" % [
			animator.current_clip(), pelvis, turned])
		_check(chest * turned > 0.0 and absf(chest) > 0.3 * absf(turned) and absf(chest) < 0.7 * absf(turned),
			"the chest the same way, about half as far (%.0f degrees)" % chest)
		_check(head * turned > 0.0 and absf(head) > 2.0 and absf(head) < 0.5 * absf(chest),
			"and the head less again: he looks where he faces (%.0f degrees)" % head)
	# From one way to another the step carries over: the same foot is forward as each clip
	# takes over. Ahead to the left goes by the diagonal.
	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	var clip_was: StringName = animator.current_clip()
	var through_was: float = player.current_animation_position / player.current_animation_length
	var swaps: int = 0
	var worst_swap: float = 0.0
	for i in 30:
		await _move(body, Vector3.LEFT, 5.0, 0.02)
		var through_now: float = player.current_animation_position / player.current_animation_length
		if animator.current_clip() != clip_was:
			swaps += 1
			worst_swap = maxf(worst_swap, absf(fposmod(through_now - through_was + 0.5, 1.0) - 0.5))
			clip_was = animator.current_clip()
		through_was = through_now
	_check(animator.current_clip() == sides[90.0] and swaps >= 1 and worst_swap < 0.1,
		"turning from ahead to the left, each clip takes over where the last was in its step (%d swaps, at most %.2f of a cycle apart)" % [swaps, worst_swap])
	# Between two ways the clip in play is kept: a body wavering about the halfway line
	# (18 to 27 degrees round, the line at 22.5) does not flicker between them.
	await _move(body, Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(18.0)), 5.0, 0.5)
	clip_was = animator.current_clip()
	swaps = 0
	for i in 8:
		await _move(body, Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(27.0 if i % 2 == 0 else 18.0)), 5.0, 0.3)
		if animator.current_clip() != clip_was:
			swaps += 1
			clip_was = animator.current_clip()
	_check(swaps == 0, "a body wavering between two ways keeps the clip it has (%s; %d swaps)" % [clip_was, swaps])
	# The way is read against the body's own facing, wherever the body faces.
	body.rotation.y = PI * 0.5            # now facing -X, its left at +Z
	await _move(body, Vector3.RIGHT, 5.0, 0.6)
	_check(animator.current_clip() == &"run" and animator.is_backing() and player.speed_scale < 0.0,
		"turned to face -X, moving +X is backing up (%s at %.2f)" % [animator.current_clip(), player.speed_scale])
	await _move(body, Vector3.LEFT, 5.0, 0.6)
	_check(animator.current_clip() == &"run" and not animator.is_backing() and player.speed_scale > 0.0,
		"moving -X is ahead again (%s at %.2f)" % [animator.current_clip(), player.speed_scale])
	await _move(body, Vector3.BACK, 5.0, 0.6)
	_check(animator.current_clip() == sides[90.0] and not animator.is_backing(),
		"and moving +Z is to its left (%s)" % animator.current_clip())
	body.rotation.y = 0.0
	# A body turning as it runs ahead is not read as sliding sideways: spun two full turns
	# a second (a flick of the mouse), running the way it faces all the while, it keeps the
	# run. Read against the world, its settled movement would trail the turn by 45 degrees.
	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	swaps = 0
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	for i in Engine.physics_ticks_per_second:
		body.rotation.y += 2.0 * TAU * tick
		body.global_position += -body.global_basis.z * 5.0 * tick
		await physics_frame
		if animator.current_clip() != &"run":
			swaps += 1
	_check(swaps == 0, "a body spun two full circles a second as it runs ahead keeps the run (off it for %d ticks)" % swaps)
	body.rotation.y = 0.0
	# The walk has no side clips: sideways it plays as it is, forward; behind, in reverse.
	await _move(body, Vector3.LEFT, 0.8, 1.0)
	_check(animator.current_clip() == &"walk" and not animator.is_backing() and player.speed_scale > 0.0,
		"sideways at a walk's speed the walk plays forward (%s at %.2f)" % [animator.current_clip(), player.speed_scale])
	await _move(body, -fwd_right, 0.8, 1.0)
	_check(animator.current_clip() == &"walk" and animator.is_backing() and player.speed_scale < 0.0,
		"back and to one side at a walk's speed the walk plays in reverse (%s at %.2f)" % [animator.current_clip(), player.speed_scale])

	for i in 40:
		await physics_frame
	_check(animator.current_clip() == &"idle", "stopping returns to idle")

	body.global_position += Vector3(60.0, 0.0, -45.0)
	for i in 6:
		await physics_frame
	_check(animator.current_clip() == &"idle", "a teleport is not read as a sprint")

	# Standing on: the weight stays on one foot for a few loops, then goes over to the
	# other, and later back. Each clip takes over from the last with no jump in the pose.
	# (The looks are held off until their own checks below.)
	animator.look_after(1000)
	var turned_rest: Dictionary = {}
	_turned(skel, "DEF-spine.006", turned_rest)
	_turned(skel, "DEF-spine.003", turned_rest)
	var hips: float = _bone(skel, "DEF-spine").x - body.global_position.x
	_check(hips < -0.005, "the stand has the weight over the left foot (the pelvis %.1f mm to his left)" % (-hips * 1000.0))
	var step: float = 0.0
	for i in RaceAnimator.STAND_LOOPS_MIN - 1:
		_to_end(player)
		step = maxf(step, await _stand_until(animator, skel, [&"none"], 14))
	_check(animator.current_clip() == &"idle",
		"%d times round the loop, the weight has not moved (it stays at least %d)" % [
			RaceAnimator.STAND_LOOPS_MIN - 1, RaceAnimator.STAND_LOOPS_MIN])
	animator.shift_weight_soon()
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(shifts["idle"])], 30))
	_check(animator.current_clip() == StringName(shifts["idle"]) and player.current_animation_position < 0.5,
		"as the loop next comes round the shift of weight takes over, from its start (%s, %.2f s in)" % [
			animator.current_clip(), player.current_animation_position])
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(other)], 30))
	hips = _bone(skel, "DEF-spine").x - body.global_position.x
	_check(animator.current_clip() == StringName(other) and hips > 0.005,
		"the shift ends in the other stand, the weight over the right foot (%s, the pelvis %.1f mm to his right)" % [
			animator.current_clip(), hips * 1000.0])
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [&"none"], 14))
	_check(animator.current_clip() == StringName(other), "and stays there as its loop comes round")
	animator.shift_weight_soon()
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(shifts[other])], 30))
	_check(animator.current_clip() == StringName(shifts[other]), "later the weight comes back (%s)" % animator.current_clip())
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [&"idle"], 30))
	hips = _bone(skel, "DEF-spine").x - body.global_position.x
	_check(animator.current_clip() == &"idle" and hips < -0.005, "onto the left foot again (%s)" % animator.current_clip())
	_check(step <= STAND_STEP,
		"through all of it the pelvis never jumped (%.2f mm in the worst tick; %.0f mm allowed)" % [step * 1000.0, STAND_STEP * 1000.0])
	# Looking round: when its count runs out, as the loop comes round, one of the stand's
	# own looks plays from its start. The head turns, the chest turns the same way and less
	# far, and the look ends in the stand it began in.
	for i in 2:
		await _stand_until(animator, skel, [&"none"], 14)
		_to_end(player)
	_check(animator.current_clip() == &"idle", "with no look due, the stand plays on (%s)" % animator.current_clip())
	animator.look_after(1)
	_to_end(player)
	step = await _stand_until(animator, skel, looks["idle"], 30)
	_check(looks["idle"].has(animator.current_clip()) and player.current_animation_position < 0.5,
		"as the loop next comes round he looks round, with one of the stand's own looks from its start (%s, %.2f s in)" % [
			animator.current_clip(), player.current_animation_position])
	player.seek(player.current_animation_length * 0.47, true)
	await physics_frame
	var head_turn: float = _turned(skel, "DEF-spine.006", turned_rest)
	var chest_turn: float = _turned(skel, "DEF-spine.003", turned_rest)
	_check(absf(head_turn) > 25.0, "in the middle of the look his head is turned well round (%.0f degrees)" % absf(head_turn))
	_check(chest_turn * head_turn > 0.0 and absf(chest_turn) > 4.0 and absf(chest_turn) < 0.5 * absf(head_turn),
		"and his chest the same way, less far (%.0f degrees)" % absf(chest_turn))
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [&"idle"], 30))
	hips = _bone(skel, "DEF-spine").x - body.global_position.x
	_check(animator.current_clip() == &"idle" and hips < -0.005 and absf(_turned(skel, "DEF-spine.006", turned_rest)) < 6.0,
		"the look ends in the stand it began in, facing ahead again (%s)" % animator.current_clip())
	# A shift of weight due on the same loop goes first, and the look follows on the other
	# foot, with that stand's own look.
	animator.look_after(1)
	animator.shift_weight_soon()
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(shifts["idle"])], 30))
	_check(animator.current_clip() == StringName(shifts["idle"]), "a shift of weight due on the same loop goes first (%s)" % animator.current_clip())
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(other)], 30))
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, looks[other], 30))
	_check(looks[other].has(animator.current_clip()),
		"and the look follows on the other foot, with that stand's own look (%s)" % animator.current_clip())
	_to_end(player)
	step = maxf(step, await _stand_until(animator, skel, [StringName(other)], 30))
	hips = _bone(skel, "DEF-spine").x - body.global_position.x
	_check(animator.current_clip() == StringName(other) and hips > 0.005, "which ends on that foot (%s)" % animator.current_clip())
	_check(step <= STAND_STEP,
		"through the looks the pelvis never jumped (%.2f mm in the worst tick; %.0f mm allowed)" % [step * 1000.0, STAND_STEP * 1000.0])
	# Moving in the middle of a look takes the model at once.
	animator.look_after(1)
	_to_end(player)
	await _stand_until(animator, skel, looks[other], 30)
	player.seek(player.current_animation_length * 0.4, true)
	await _move(body, Vector3.FORWARD, 5.0, 0.4)
	_check(animator.current_clip() == &"run", "moving in the middle of a look plays the run")
	for i in 40:
		await physics_frame
	_check(animator.current_clip() == &"idle", "and stopping stands him facing ahead on the first stand (%s)" % animator.current_clip())
	animator.look_after(1000)

	# Moving takes the model at once, mid-shift too, and standing again starts over on
	# the stand everything else hands back to, whichever foot the weight was on.
	animator.shift_weight_soon()
	_to_end(player)
	await _stand_until(animator, skel, [StringName(shifts["idle"])], 30)
	_to_end(player)
	await _stand_until(animator, skel, [StringName(other)], 30)
	animator.shift_weight_soon()
	_to_end(player)
	await _stand_until(animator, skel, [StringName(shifts[other])], 30)
	player.seek(player.current_animation_length * 0.45, true)
	await _move(body, Vector3.FORWARD, 5.0, 0.4)
	_check(animator.current_clip() == &"run", "moving in the middle of a shift plays the run")
	for i in 40:
		await physics_frame
	_check(animator.current_clip() == &"idle", "and stopping stands him on the first stand again")
	animator.look_after(1000)
	animator.shift_weight_soon()
	_to_end(player)
	await _stand_until(animator, skel, [StringName(shifts["idle"])], 30)
	_check(animator.current_clip() == StringName(shifts["idle"]),
		"from which the weight next goes over as from any fresh stand, whichever foot it was on before (%s)" % animator.current_clip())

	# A standing jump is wound up first: the knees bend while the body waits on the
	# ground, and the pose holds, up on the toes, until the body leaves.
	var windup: float = float(clips.get("windup", {}).get("length", 0.0))
	if windup <= 0.0 or not player.has_animation("windup"):
		_check(false, "the model has a wind-up for the jump")
		quit(1)
		return
	var wait: float = animator.wind_up()
	await physics_frame
	_check(absf(wait - windup) < 0.001 and animator.current_clip() == &"windup",
		"standing, a jump is wound up first: the body is to wait %.2f s (the clip is %.2f s)" % [wait, windup])
	_check(animator.wind_up() < wait and animator.wind_up() > 0.0, "asked again while winding up, it says how long is left")
	for i in int((windup + 0.1) * Engine.physics_ticks_per_second):
		await physics_frame
	_check(animator.current_clip() == &"windup" and not player.is_playing(),
		"the wind-up holds its last pose until the body leaves the ground")
	animator.stop_actions()
	await physics_frame
	_check(animator.current_clip() == &"idle", "a wind-up called off (death, sitting down) goes back to the stand")
	animator.wind_up()
	for i in int((windup + RaceAnimator.WINDUP_GRACE + 0.2) * Engine.physics_ticks_per_second):
		await physics_frame
	_check(animator.current_clip() == &"idle", "a wind-up whose jump never comes hands back by itself")

	# The jump: wound up, it plays jump, the fall if it runs out in the air, and the
	# landing, then the idle again.
	animator.wind_up()
	for i in int(windup * Engine.physics_ticks_per_second):
		await physics_frame
	animator.jumped()
	await physics_frame
	_check(animator.current_clip() == &"jump" and is_equal_approx(player.speed_scale, 1.0), "a jump plays the jump at its own rate")
	_check(is_zero_approx(animator.wind_up()), "in the air there is nothing to wind up")
	animator.landed()
	await physics_frame
	_check(animator.current_clip() == &"jump", "the take-off frame's own floor contact is not a landing")
	for i in int(0.9 * Engine.physics_ticks_per_second):
		await physics_frame
	_check(animator.current_clip() == &"fall", "still in the air after the jump's 0.7 s, the fall plays")
	animator.landed()
	await physics_frame
	_check(animator.current_clip() == &"land", "landing standing plays the landing")
	for i in int(float(clips["land"]["length"]) * Engine.physics_ticks_per_second) + 4:
		await physics_frame
	_check(animator.current_clip() == &"idle", "after the landing, the idle again")

	# A running jump has no wind-up (the stride is the push) and plays the run's own
	# jump: the leap that leaves from nearest where the stride is, off either foot. The
	# run then takes up where the leap set the stride down.
	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	_check(is_zero_approx(animator.wind_up()) and animator.current_clip() == &"run", "on the move a jump leaves at once: no wind-up")
	for leap: String in leaps:
		var leaves: float = float(clips[leap]["leaves_at"])
		var lands: float = float(clips[leap]["lands_at"])
		# with the stride where the leap leaves from, and a fifth of a cycle either side
		for off: float in [0.0, 0.2, -0.2]:
			player.seek(fposmod(leaves + off, 1.0) * player.current_animation_length, true)
			animator.jumped()
			await _move(body, Vector3.FORWARD, 5.0, 0.3)
			_check(animator.current_clip() == StringName(leap) and is_equal_approx(player.speed_scale, 1.0),
				"a jump with the run %.2f through its stride plays %s at its own rate (it plays %s)" % [
					fposmod(leaves + off, 1.0), leap, animator.current_clip()])
			animator.landed()
			var through: float = player.current_animation_position / player.current_animation_length
			_check(animator.current_clip() == &"run" and absf(fposmod(through - lands + 0.5, 1.0) - 0.5) < 0.02,
				"landing, the run takes up where %s set the stride down (%.2f of a cycle; it is at %.2f)" % [leap, lands, through])
			await _move(body, Vector3.FORWARD, 5.0, 0.3)
	# Still in the air when the leap runs out (off a ledge): it waits on its last pose,
	# the foot reaching for the ground, then the fall takes over.
	animator.jumped()
	var leap_length: float = float(clips[leaps[0]]["length"])
	await _move(body, Vector3.FORWARD, 5.0, leap_length + 0.5 * RaceAnimator.LEAP_HOLD)
	_check(animator.current_clip() != &"fall" and animator.current_clip() != &"run",
		"just past its end, a running jump still in the air holds its last pose (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 5.0, RaceAnimator.LEAP_HOLD + 0.1)
	_check(animator.current_clip() == &"fall", "and still in the air after that, the fall plays")
	animator.landed()
	await _move(body, Vector3.FORWARD, 5.0, 0.05)
	_check(animator.current_clip() == &"run", "landing on the run goes straight back into the run")
	# Backing up, running to one side and walking have no leap: the standing jump serves.
	await _move(body, Vector3.BACK, 5.0, 0.6)
	animator.jumped()
	await _move(body, Vector3.BACK, 5.0, 0.2)
	_check(animator.current_clip() == &"jump", "a jump while backing up plays the standing jump")
	animator.landed()
	await _move(body, Vector3.LEFT, 5.0, 0.6)
	animator.jumped()
	await _move(body, Vector3.LEFT, 5.0, 0.2)
	_check(animator.current_clip() == &"jump", "a jump while running to one side plays the standing jump")
	animator.landed()
	await _move(body, Vector3.LEFT, 5.0, 0.1)
	_check(animator.current_clip() == sides[90.0], "and landing goes back into the run to that side (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.8, 1.0)
	animator.jumped()
	await _move(body, Vector3.FORWARD, 0.8, 0.2)
	_check(animator.current_clip() == &"jump", "a jump at a walk plays the standing jump")
	animator.landed()
	await _move(body, Vector3.FORWARD, 5.0, 0.6)
	_check(animator.current_clip() == &"run", "and the run takes over again after them")

	# Anything that takes the body out of the jump hands the model back.
	animator.jumped()
	await physics_frame
	animator.stop_actions()
	await _move(body, Vector3.FORWARD, 5.0, 0.1)
	_check(animator.current_clip() == &"run", "a jump cut short (flight, death) hands back to the movement")
	animator.landed()
	await _move(body, Vector3.FORWARD, 5.0, 0.1)
	_check(animator.current_clip() == &"run", "and a later floor contact plays no landing")

	# ---- turning on the spot ----
	# A standing body can still be turned (the mouse turns it). The notes give a loop for
	# each side, and how far round one loop brings the body.
	var turn_left: String = ""
	var turn_right: String = ""
	for clip: String in clips:
		var round_by: float = float(clips[clip].get("turns", 0.0))
		if round_by > 0.0:
			turn_left = clip
		elif round_by < 0.0:
			turn_right = clip
	_check(turn_left != "" and turn_right != "" and bool(clips[turn_left]["loop"]) and bool(clips[turn_right]["loop"]),
		"the notes list a turn on the spot to each side, both loops (%s, %s)" % [turn_left, turn_right])
	if turn_left == "" or turn_right == "":
		quit(1)
		return
	var loop_turn: float = float(clips[turn_left]["turns"])
	var loop_length: float = float(clips[turn_left]["length"])
	_check(is_equal_approx(float(clips[turn_right]["turns"]), -loop_turn) and is_equal_approx(float(clips[turn_right]["length"]), loop_length),
		"each brings the body as far round in a loop as the other (%.0f degrees in %.2f s)" % [loop_turn, loop_length])
	var pace: float = loop_turn / loop_length       # degrees a second at the clip's own rate
	body.rotation = Vector3.ZERO
	await _move(body, Vector3.FORWARD, 0.0, 1.2)
	_check(animator.current_clip() == &"idle", "standing again, he stands (%s)" % animator.current_clip())
	var ankle_y: float = _bone(skel, "DEF-foot.L").y
	# Turned slowly, under the speed the shuffle starts at, he stands as before.
	await _spin(body, 0.75 * RaceAnimator.TURN_START_SPEED, 1.0)
	_check(animator.current_clip() == &"idle",
		"turned slowly (%.0f degrees a second) he goes on standing (%s)" % [0.75 * RaceAnimator.TURN_START_SPEED, animator.current_clip()])
	# At the clip's own pace: the turn for that side, at its own rate, with each foot that
	# is down staying where it was put.
	await _spin(body, pace, 1.0)
	_check(animator.current_clip() == StringName(turn_left),
		"a standing body turned to its left shuffles round to its left (%s)" % animator.current_clip())
	_check(absf(animator.spin() - pace) < 2.0, "it reads the turning as %.0f degrees a second (%.0f)" % [pace, animator.spin()])
	# The clip is geared to the turn: it goes round its loop as far as the body turns over
	# what one loop is worth, at any speed, and each foot that is down stays where it was put.
	var loops: float = await _turn_loops(body, player, pace, 1.0)
	_check(absf(loops - pace / loop_turn) < RATE_SLACK * pace / loop_turn,
		"turned %.0f degrees in a second, the clip's own pace, it goes %.2f times round its loop (%.2f)" % [pace, pace / loop_turn, loops])
	var drift: float = await _turn_drift(body, skel, pace, 2.0 * loop_length, ankle_y)
	_check(drift < TURN_DRIFT, "a foot that is down stays where it was put as he turns (the furthest one moves %.3f m)" % drift)
	# Slower than the shuffle starts at, but still turning: the shuffle in play is kept,
	# and steps as slowly as the body turns.
	var slow_turn: float = 0.5 * (RaceAnimator.TURN_START_SPEED + RaceAnimator.TURN_STOP_SPEED)
	loops = await _turn_loops(body, player, slow_turn, 1.0)
	_check(animator.current_clip() == StringName(turn_left) and absf(loops - slow_turn / loop_turn) < RATE_SLACK,
		"slowed to %.0f degrees a second he keeps shuffling, as slowly as he turns (%s, %.2f times round for %.2f)" % [
			slow_turn, animator.current_clip(), loops, slow_turn / loop_turn])
	# Twice as fast goes twice as far round the loop, the feet still staying put.
	await _spin(body, 2.0 * pace, 0.3)
	loops = await _turn_loops(body, player, 2.0 * pace, 0.5)
	_check(animator.current_clip() == StringName(turn_left) and absf(loops - pace / loop_turn) < RATE_SLACK * pace / loop_turn,
		"turned twice as fast it steps twice as fast (%.2f times round in half a second, for %.2f)" % [loops, pace / loop_turn])
	drift = await _turn_drift(body, skel, 2.0 * pace, loop_length, ankle_y)
	_check(drift < TURN_DRIFT, "and a foot that is down still stays put (%.3f m)" % drift)
	# The body stops: the feet stop with it at once, where they are (a shuffle paced by
	# the settled speed would go on stepping under a still body).
	var dt: float = 1.0 / Engine.physics_ticks_per_second
	drift = await _turn_drift(body, skel, 0.0, 2.5 * dt, ankle_y)
	_check(drift < 0.5 * TURN_DRIFT, "when the body stops turning the feet stop with it (they move %.3f m in the next two ticks)" % drift)
	# A moment later the turning is over: a close, the one for where the loop stopped,
	# steps the feet home, with a foot that is down not moving; then the stand.
	var closes: Dictionary = {turn_left: [], turn_right: []}
	for clip: String in clips:
		if closes.has(str(clips[clip].get("closes", ""))):
			closes[str(clips[clip]["closes"])].append(float(clips[clip]["at"]))
	_check(closes[turn_left].size() >= 5 and closes[turn_left].size() == closes[turn_right].size(),
		"the notes list as many closes for each turn (%d and %d), from all round its loop" % [closes[turn_left].size(), closes[turn_right].size()])
	var stopped_at: float = player.current_animation_position / player.current_animation_length
	await _move(body, Vector3.FORWARD, 0.0, RaceAnimator.TURN_REST + 0.03)
	var closing: String = animator.current_clip()
	_check(str(clips.get(closing, {}).get("closes", "")) == turn_left,
		"%.2f s after the turning stops, one of that turn's closes plays (%s)" % [RaceAnimator.TURN_REST + 2.5 * dt + 0.03, closing])
	if clips.has(closing) and clips[closing].has("closes"):
		var loop_apart: float = absf(fposmod(stopped_at - float(clips[closing]["at"]) + 0.5, 1.0) - 0.5)
		_check(loop_apart <= 0.5 / closes[turn_left].size() + 0.01,
			"it is the close for where the loop stopped (%.2f of the way round; the close begins at %.2f)" % [stopped_at, float(clips[closing]["at"])])
		drift = await _turn_drift(body, skel, 0.0, float(clips[closing]["length"]) - 0.05, ankle_y)
		_check(drift < TURN_DRIFT, "through the close a foot that is down does not move (%.3f m): the feet are stepped home, not slid" % drift)
		await _move(body, Vector3.FORWARD, 0.0, 0.15)
		_check(animator.current_clip() == StringName(str(clips[closing]["stand"])) and animator.current_clip() == &"idle",
			"and after it he stands (%s)" % animator.current_clip())
	# Faster than feet can follow, the clip goes as fast as it may and no faster.
	await _spin(body, 6.0 * pace, 0.3)
	loops = await _turn_loops(body, player, 6.0 * pace, 0.4)
	var most: float = RaceAnimator.TURN_RATE_MAX * 0.4 / loop_length
	_check(absf(loops - most) < RATE_SLACK * most,
		"turned faster than feet can follow (%.0f degrees a second) it steps as fast as it may (%.2f times round in 0.4 s, for %.2f)" % [6.0 * pace, loops, most])
	# What the feet could not keep up with is let go: they do not go on stepping to make it up.
	drift = await _turn_drift(body, skel, 0.0, 2.5 * dt, ankle_y)
	_check(drift < 0.5 * TURN_DRIFT, "and when that stops the feet stop too (they move %.3f m in the next two ticks)" % drift)
	await _move(body, Vector3.FORWARD, 0.0, 1.0)
	# To his right: the other clip, and its feet stay put too (the wrong one's would go
	# round twice as fast as a turntable's). Its close ends in the stand on the other foot.
	await _spin(body, -pace, 1.0)
	_check(animator.current_clip() == StringName(turn_right),
		"turned to its right it shuffles round to its right (%s)" % animator.current_clip())
	drift = await _turn_drift(body, skel, -pace, 2.0 * loop_length, ankle_y)
	_check(drift < TURN_DRIFT, "a foot that is down stays where it was put, turning to his right (%.3f m)" % drift)
	await _move(body, Vector3.FORWARD, 0.0, RaceAnimator.TURN_REST + 0.08)
	closing = animator.current_clip()
	_check(str(clips.get(closing, {}).get("closes", "")) == turn_right, "stopped, one of the right turn's closes plays (%s)" % closing)
	await _move(body, Vector3.FORWARD, 0.0, 0.6)
	_check(animator.current_clip() == StringName(other), "and it ends in the stand on the other foot (%s)" % animator.current_clip())
	# An uneven turn (the hand does not move a mouse evenly): the feet still stay put.
	await _spin(body, pace, 0.6)
	var put: Dictionary = {}
	drift = 0.0
	for i in int(1.2 / dt):
		body.rotation.y += deg_to_rad(pace * (1.8 if i % 6 < 3 else 0.2)) * dt
		await physics_frame
		for bone: String in ["DEF-foot.L", "DEF-foot.R"]:
			var foot_at: Vector3 = _bone(skel, bone)
			if foot_at.y > ankle_y + DOWN:
				put.erase(bone)
			elif not put.has(bone):
				put[bone] = foot_at
			else:
				drift = maxf(drift, Vector2(foot_at.x - put[bone].x, foot_at.z - put[bone].z).length())
	_check(drift < TURN_DRIFT, "turned unevenly, fast and slow by turns, a foot that is down still stays put (%.3f m)" % drift)
	# Turned back the other way, the clip in play runs backward until the other takes over.
	loops = await _turn_loops(body, player, -0.9 * RaceAnimator.TURN_START_SPEED, 2.0 * dt)
	_check(loops < 0.0, "turned back a little, the shuffle in play steps backward (%.3f of a loop)" % loops)
	await _spin(body, -pace, 0.5)
	_check(animator.current_clip() == StringName(turn_right), "turned back the other way he shuffles the other way (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 1.2)
	# A facing that is set at once (a login, a respawn, a port) is not a turn.
	body.rotation.y += deg_to_rad(120.0)
	var shuffled: bool = false
	for i in 20:
		await physics_frame
		shuffled = shuffled or clips[String(animator.current_clip())].has("turns")
	_check(not shuffled, "a facing set at once, 120 degrees round in a tick, starts no shuffle")
	# A body lying down (a dead player's is tipped over) has no facing to turn.
	body.rotation.x = deg_to_rad(80.0)
	await _spin(body, pace, 0.8)
	_check(not clips[String(animator.current_clip())].has("turns"), "a body tipped over shuffles for no turn of its own (%s)" % animator.current_clip())
	body.rotation = Vector3.ZERO
	await _move(body, Vector3.FORWARD, 0.0, 0.5)
	# Running in a curve is the run: the shuffle is for a body that stands.
	var only_ran: bool = true
	for i in int(1.2 / dt):
		body.rotation.y += deg_to_rad(pace) * dt
		body.global_position += -body.global_basis.z * 5.0 * dt
		await physics_frame
		if i > int(0.4 / dt):
			only_ran = only_ran and animator.current_clip() == &"run"
	_check(only_ran, "a body running in a curve, turning as fast, plays the run throughout")
	body.rotation = Vector3.ZERO
	await _move(body, Vector3.FORWARD, 0.0, 1.0)
	# Turning, then off at a run; and a jump out of a turn is the standing jump, wound up.
	await _spin(body, pace, 0.6)
	await _move(body, -body.global_basis.z, 5.0, 0.5)
	_check(animator.current_clip() == &"run", "from a turn on the spot he goes off at a run (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 1.0)
	await _spin(body, pace, 0.6)
	var wound: float = animator.wind_up()
	_check(wound > 0.0 and animator.current_clip() == &"windup",
		"a jump asked for in mid-turn is wound up like any standing jump (%s, %.2f s)" % [animator.current_clip(), wound])
	await _spin(body, pace, wound)
	animator.jumped()
	await _spin(body, pace, 0.2)
	_check(animator.current_clip() == &"jump", "and plays the standing jump (%s)" % animator.current_clip())
	animator.landed()
	await _move(body, Vector3.FORWARD, 0.0, 1.2)
	_check(animator.current_clip() == &"idle", "after which he stands (%s)" % animator.current_clip())

	# ---- sitting down, sitting and getting up ----
	# A seated body used to stand there breathing. The notes give a way down, the seat's loop
	# and a way up, and the body tells the animator when it sits (player.gd, from its state).
	_check(clips.has("sit_down") and not bool(clips["sit_down"]["loop"]) and clips.has("stand_up")
			and not bool(clips["stand_up"]["loop"]) and clips.has("sit_idle") and bool(clips["sit_idle"]["loop"]),
		"the notes list sitting down and getting up as one-shots and the seat as a loop")
	var sit_length: float = float(clips["sit_down"]["length"])
	var rise_length: float = float(clips["stand_up"]["length"])
	var hz: int = Engine.physics_ticks_per_second
	await _move(body, Vector3.FORWARD, 0.0, 0.5)
	var feet_stood: Array = [_bone(skel, "DEF-foot.L"), _bone(skel, "DEF-foot.R")]
	# and in the body's own frame, since he is turned where he sits before he gets up
	var feet_own: Array = [body.global_transform.affine_inverse() * feet_stood[0], body.global_transform.affine_inverse() * feet_stood[1]]
	var hips_stood: float = _bone(skel, PELVIS).y
	animator.set_seated(true)
	await _move(body, Vector3.FORWARD, 0.0, 0.1)
	_check(animator.current_clip() == &"sit_down" and animator.is_seated(),
		"told to sit, he sits down (%s)" % animator.current_clip())
	# He sits with the left knee up and his hand on it, the right leg out ahead, leaning back on
	# his right hand on the ground behind him (the user, 2026-12-10). The feet slide ahead over
	# the ground once he is down: neither goes further than SEAT_REACH from where it stood, nor
	# its ankle more than SEAT_LIFT above it.
	var sit_far: float = 0.0
	var sit_up: float = 0.0
	for sit_tick in int((sit_length + 0.3) * hz):
		await physics_frame
		for st_i: int in 2:
			var st_moved: Vector3 = _bone(skel, ["DEF-foot.L", "DEF-foot.R"][st_i]) - (feet_stood[st_i] as Vector3)
			sit_far = maxf(sit_far, st_moved.length())
			sit_up = maxf(sit_up, st_moved.y)
	_check(animator.current_clip() == &"sit_idle", "and then sits (%s)" % animator.current_clip())
	_check(sit_far < SEAT_REACH and sit_up < SEAT_LIFT,
		"the feet no further than %.2f m from where they stood (%.0f mm) and low (%.0f mm up at most)" % [
			SEAT_REACH, sit_far * 1000.0, sit_up * 1000.0])
	var st_own: Transform3D = body.global_transform.affine_inverse()
	var knee_l: Vector3 = st_own * _bone(skel, "DEF-shin.L")
	var knee_r: Vector3 = st_own * _bone(skel, "DEF-shin.R")
	var ankle_l: Vector3 = st_own * _bone(skel, "DEF-foot.L")
	var ankle_r: Vector3 = st_own * _bone(skel, "DEF-foot.R")
	_check(knee_l.y > knee_r.y + 0.05 and ankle_r.z < ankle_l.z - 0.05,
		"seated, his left knee is up and his right leg out ahead (the left knee %.0f mm higher, the right foot %.0f mm further ahead)" % [
			(knee_l.y - knee_r.y) * 1000.0, (ankle_l.z - ankle_r.z) * 1000.0])
	var wrist_r: Vector3 = st_own * _bone(skel, "DEF-hand.R")
	var seat_at: Vector3 = st_own * _bone(skel, PELVIS)
	# the body's origin is on the ground, under him
	_check(wrist_r.y < SEAT_HAND and wrist_r.z > seat_at.z,
		"and he leans on his right hand, down by the ground behind his hips (the wrist %.0f mm up, %.0f mm behind)" % [
			wrist_r.y * 1000.0, (wrist_r.z - seat_at.z) * 1000.0])
	var sank: float = hips_stood - _bone(skel, PELVIS).y
	_check(sank > 0.25, "and his hips down by the ground (%.2f m lower than he stands)" % sank)
	await _spin(body, pace, 1.0)
	_check(animator.current_clip() == &"sit_idle",
		"turned where he sits, he goes on sitting (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 0.3)
	var feet_sat: Array = [_bone(skel, "DEF-foot.L"), _bone(skel, "DEF-foot.R")]
	animator.set_seated(false)
	await _move(body, Vector3.FORWARD, 0.0, 0.1)
	_check(animator.current_clip() == &"stand_up" and not animator.is_seated(),
		"told to stand, he gets up (%s)" % animator.current_clip())
	var rise_slip: float = 0.0
	var rise_up: float = 0.0
	for rise_tick in int((rise_length + 0.4) * hz):
		await physics_frame
		rise_slip = maxf(rise_slip, maxf(_bone(skel, "DEF-foot.L").distance_to(feet_sat[0]),
			_bone(skel, "DEF-foot.R").distance_to(feet_sat[1])))
		# measured from the higher of where the ankle sat and where it stands: the right foot
		# sits upright on the back of its heel, its ankle lower than standing, and must come up
		rise_up = maxf(rise_up, maxf(
			_bone(skel, "DEF-foot.L").y - maxf((feet_sat[0] as Vector3).y, (feet_stood[0] as Vector3).y),
			_bone(skel, "DEF-foot.R").y - maxf((feet_sat[1] as Vector3).y, (feet_stood[1] as Vector3).y)))
	var st_back: Transform3D = body.global_transform.affine_inverse()
	var st_home: float = maxf((st_back * _bone(skel, "DEF-foot.L")).distance_to(feet_own[0]),
			(st_back * _bone(skel, "DEF-foot.R")).distance_to(feet_own[1]))
	_check(animator.current_clip() == &"idle", "and stands (%s)" % animator.current_clip())
	_check(rise_slip < SEAT_REACH and rise_up < SEAT_LIFT,
		"drawing his feet in low over the ground (the ankles moved %.0f mm at most on the way up, %.0f mm above the seat or the stand)" % [
			rise_slip * 1000.0, rise_up * 1000.0])
	_check(st_home < SEAT_DRIFT, "to where they stood before he sat (%.1f mm off it)" % (st_home * 1000.0))
	_check(rise_length > 1.0 and rise_length < 1.4,
		"and he is up in %.2f s, unhurried (the user, 2026-12-11: \"it doesnt need to be quick. i like the speed\")" % rise_length)
	_check(absf(_bone(skel, PELVIS).y - hips_stood) < 0.01,
		"at the height he stood at (%.1f mm off it)" % (absf(_bone(skel, PELVIS).y - hips_stood) * 1000.0))
	# Seated, he does now and then what the stand does: looks round or looks up, each one
	# loop of the seat that ends as the seat does, so he goes on sitting after it.
	var st_fidgets: Array = []
	for st_clip: String in clips:
		if str(clips[st_clip].get("from_idle", "")) == "sit_idle" and str(clips[st_clip].get("to_idle", "")) == "sit_idle":
			st_fidgets.append(st_clip)
	_check(st_fidgets.size() >= 2, "the notes list the seat's own looks, from the seat back to it (%s)" % ", ".join(st_fidgets))
	animator.set_seated(true)
	await _move(body, Vector3.FORWARD, 0.0, sit_length + 0.3)
	animator.look_after(1)
	var st_seen: StringName = &""
	var st_hips: float = _bone(skel, PELVIS).y
	var st_rose: float = 0.0
	for st_tick in int(8.0 * hz):
		await physics_frame
		st_rose = maxf(st_rose, absf(_bone(skel, PELVIS).y - st_hips))
		if st_seen == &"" and st_fidgets.has(str(animator.current_clip())):
			st_seen = animator.current_clip()
		if st_seen != &"" and animator.current_clip() == &"sit_idle":
			break
	_check(st_seen != &"" and animator.is_seated(), "seated, a look comes round as it does standing (%s)" % st_seen)
	_check(animator.current_clip() == &"sit_idle" and st_rose < 0.03,
		"and he goes on sitting after it, his seat on the ground (%s; the hips moved %.0f mm)" % [animator.current_clip(), st_rose * 1000.0])
	# Told to stand in the middle of one, he gets up.
	animator.look_after(1)
	for st_tick in int(8.0 * hz):
		await physics_frame
		if st_fidgets.has(str(animator.current_clip())):
			break
	await _move(body, Vector3.FORWARD, 0.0, 0.5)
	var st_mid: StringName = animator.current_clip()
	animator.set_seated(false)
	await _move(body, Vector3.FORWARD, 0.0, 0.1)
	_check(st_fidgets.has(str(st_mid)) and animator.current_clip() == &"stand_up",
		"told to stand in the middle of one, he gets up (%s, then %s)" % [st_mid, animator.current_clip()])
	await _move(body, Vector3.FORWARD, 0.0, rise_length + 0.5)
	_check(animator.current_clip() == &"idle", "and stands, with the stand's own looks again (%s)" % animator.current_clip())
	# A body that moves off from the seat stands and goes on the same tick (player.gd): the
	# run takes him from where he is, he does not get up on the spot while the body slides.
	animator.set_seated(true)
	await _move(body, Vector3.FORWARD, 0.0, sit_length + 0.3)
	animator.set_seated(false)
	await _move(body, -body.global_basis.z, 5.0, 0.4)
	_check(animator.current_clip() == &"run",
		"a body that runs off from the seat is running within 0.4 s (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 1.0)
	# Told to stand when he has barely begun to sit, he straightens up: getting up starts
	# on the ground, and he is not there.
	animator.set_seated(true)
	await _move(body, Vector3.FORWARD, 0.0, 0.2)
	animator.set_seated(false)
	await _move(body, Vector3.FORWARD, 0.0, 0.1)
	_check(animator.current_clip() == &"idle",
		"told to stand when he has barely begun to sit, he straightens up (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 0.5)
	# A player who comes into view already seated is in the seat, with no sitting down.
	animator.set_seated(true, true)
	await _move(body, Vector3.FORWARD, 0.0, 0.05)
	_check(animator.current_clip() == &"sit_idle",
		"a body that is already seated is in the seat at once (%s)" % animator.current_clip())
	_check(animator.wind_up() == 0.0 and animator.current_clip() == &"sit_idle",
		"and a jump asked of a seated body winds nothing up (%s)" % animator.current_clip())
	animator.set_seated(false)
	await _move(body, Vector3.FORWARD, 0.0, rise_length + 0.5)
	_check(animator.current_clip() == &"idle", "after which he gets up and stands (%s)" % animator.current_clip())

	# ---- crouching ----
	# A crouched body was the capsule squashed to half height. The notes give a crouched stand
	# and a crouched gait, and the body tells the animator when it crouches (player.gd, from its
	# state; other players' from the pose relay).
	var crouched_clips: Array = clips.keys().filter(func(c: String) -> bool: return bool(clips[c].get("crouched", false)))
	crouched_clips.sort()
	_check(crouched_clips == ["crouch", "crouch_run"] and bool(clips["crouch"]["loop"]) and bool(clips["crouch_run"]["loop"])
			and float(clips["crouch_run"].get("ground_speed", 0.0)) > 0.0 and not clips["crouch"].has("ground_speed"),
		"the notes list a crouched stand and a crouched gait, both loops (%s)" % [crouched_clips])
	# The first crouch was kept as the sneak (the user: "Keep this as the sneak and we can revisit
	# it later"): the notes mark its two clips, and nothing plays them until the skill is built.
	var sneak_clips: Array = clips.keys().filter(func(c: String) -> bool: return bool(clips[c].get("sneak", false)))
	sneak_clips.sort()
	var played: Array = []
	for g: Dictionary in animator._gaits + animator._other_gaits:
		played.append(String(g["clip"]))
	_check(sneak_clips == ["sneak", "sneak_run"] and not played.has("sneak_run") and animator._crouch_stand == &"crouch",
		"the sneak's two clips are set aside: the animator takes neither as a gait or a stand (%s; gaits %s)" % [sneak_clips, played])
	var crouch_ground: float = float(clips["crouch_run"].get("ground_speed", 1.0))
	var crouch_ahead: Vector3 = -body.global_basis.z    # the way he faces (the seat above turned him)
	await _move(body, Vector3.FORWARD, 0.0, 0.3)
	var hips_up: float = _bone(skel, PELVIS).y
	animator.set_crouched(true)
	await _move(body, Vector3.FORWARD, 0.0, 0.6)
	_check(animator.is_crouched() and animator.current_clip() == &"crouch",
		"told to crouch, he crouches where he stands (%s)" % animator.current_clip())
	# low enough to duck under something small (the user: "bend more at the knees and get lower
	# to the ground"): the hips about half way to the ground
	_check(hips_up - _bone(skel, PELVIS).y > 0.16,
		"his hips are well down (%.0f mm under where he stood)" % ((hips_up - _bone(skel, PELVIS).y) * 1000.0))
	await _spin(body, 180.0, 0.5)
	_check(animator.current_clip() == &"crouch", "turned on the spot crouched, he takes no turning steps (%s)" % animator.current_clip())
	await _spin(body, -180.0, 0.5)    # and back round, facing the way he moves next
	await _move(body, crouch_ahead, 2.5, 0.6)
	var crouch_want: float = 2.5 / crouch_ground
	_check(animator.current_clip() == &"crouch_run" and absf(player.speed_scale - crouch_want) <= RATE_SLACK,
		"crouched at 2.5 m/s he scurries (%s at %.2f times its own rate; %.2f wanted)" % [
			animator.current_clip(), player.speed_scale, crouch_want])
	await _move(body, crouch_ahead, 5.0, 0.6)
	_check(animator.current_clip() == &"crouch_run",
		"and still at 5 m/s: crouched, he never breaks into the run (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 0.6)
	_check(animator.current_clip() == &"crouch", "stopped, he crouches again (%s)" % animator.current_clip())
	# A jump from the crouch lands back in it.
	animator.jumped()
	await _move(body, Vector3.FORWARD, 0.0, 0.7)
	animator.landed()
	await _move(body, Vector3.FORWARD, 0.0, float(clips["land"]["length"]) + 0.4)
	_check(animator.current_clip() == &"crouch", "a jump from the crouch comes down into it (%s)" % animator.current_clip())
	animator.set_crouched(false)
	await _move(body, Vector3.FORWARD, 0.0, 0.5)
	_check(not animator.is_crouched() and animator.current_clip() == &"idle",
		"told to stand, he stands (%s)" % animator.current_clip())
	await _move(body, crouch_ahead, 5.0, 0.6)
	_check(animator.current_clip() == &"run", "and runs again at 5 m/s (%s)" % animator.current_clip())
	await _move(body, Vector3.FORWARD, 0.0, 0.8)

	# ---- swimming ----
	# A swimming Gnome was the capsule laid face down. The notes give a stroke (the
	# breaststroke, with its metres a second) and treading water, and where the surface is
	# on him; the body tells the animator when it is in the water (player.gd, from its own
	# state; other players' from the pose relay).
	_check(clips.has("swim") and float(clips["swim"].get("swim_speed", 0.0)) > 0.0 and bool(clips["swim"]["loop"])
			and clips.has("swim_tread") and bool(clips["swim_tread"].get("tread", false))
			and clips.has("swim_back") and float(clips["swim_back"].get("back_speed", 0.0)) > 0.0
			and bool(clips["swim_back"]["loop"])
			and float(notes.get_meta("swim_water", 0.0)) > 0.3 and animator.draws_pose("swimming"),
		"the notes list a stroke, a backstroke and treading water, all loops, and where the surface is on him")
	var swim_gaits: Array = []
	for g: Dictionary in animator._gaits + animator._other_gaits:
		swim_gaits.append(String(g["clip"]))
	_check(not swim_gaits.has("swim") and not swim_gaits.has("swim_tread") and not swim_gaits.has("swim_back"),
		"none is taken as a gait on land (%s)" % [swim_gaits])
	var swim_speed: float = float(clips["swim"]["swim_speed"])
	var lift_want: float = ZoneLayout.FLOAT_DRAFT - float(notes.get_meta("swim_water", 0.0))
	var model_base: Transform3D = animator._model_base
	var swim_ahead: Vector3 = -body.global_basis.z
	var to_left: Vector3 = -body.global_basis.x
	# jumping into the water: whatever was playing gives way
	animator.jumped()
	await _move(body, swim_ahead, 0.0, 0.2)
	animator.set_swimming(true)
	await _move(body, swim_ahead, 0.0, 1.5)
	var lifted: float = animator._model.transform.origin.y - model_base.origin.y
	_check(animator.is_swimming() and not animator._airborne and animator.current_clip() == &"swim_tread",
		"in the water and still, he treads water, the jump given up (%s)" % animator.current_clip())
	_check(absf(lifted - lift_want) < 0.02,
		"and is lifted so the surface is at his chin (%.3f m, %.3f wanted)" % [lifted, lift_want])
	await _move(body, swim_ahead, 2.0, 1.5)
	var swim_rate: float = clampf(2.0 / swim_speed, RaceAnimator.SWIM_RATE_MIN, RaceAnimator.SWIM_RATE_MAX)
	_check(animator.current_clip() == &"swim" and absf(player.speed_scale - swim_rate) <= RATE_SLACK
			and absf(animator.swim_turn().x) < 3.0 and absf(animator.swim_turn().y) < 3.0,
		"swimming ahead at 2 m/s he strokes, level and facing ahead (%s at %.2f, %.2f wanted; turned %s)" % [
			animator.current_clip(), player.speed_scale, swim_rate, animator.swim_turn()])
	await _move(body, (swim_ahead - Vector3.UP).normalized(), 2.0, 1.5)
	_check(animator.current_clip() == &"swim" and animator.swim_turn().x < -35.0,
		"diving, his head goes down (%.0f degrees)" % animator.swim_turn().x)
	await _move(body, (swim_ahead + Vector3.UP).normalized(), 2.0, 1.5)
	_check(animator.swim_turn().x > 35.0, "rising, it comes up (%.0f degrees)" % animator.swim_turn().x)
	await _move(body, to_left, 2.0, 1.5)
	_check(animator.current_clip() == &"swim" and animator.swim_turn().y > 70.0 and absf(animator.swim_turn().x) < 5.0,
		"swimming to his left, he turns to swim that way (%.0f degrees round)" % animator.swim_turn().y)
	var back_rate: float = clampf(1.5 / float(clips["swim_back"]["back_speed"]),
			RaceAnimator.SWIM_RATE_MIN, RaceAnimator.SWIM_RATE_MAX)
	await _move(body, -swim_ahead, 1.5, 1.5)
	_check(animator.current_clip() == &"swim_back" and absf(player.speed_scale - back_rate) <= RATE_SLACK
			and absf(animator.swim_turn().y) < 5.0,
		"backing up, he swims the backstroke forward, head first the way he goes (%s at %.2f, %.2f wanted; %.0f degrees round)" % [
			animator.current_clip(), player.speed_scale, back_rate, animator.swim_turn().y])
	await _move(body, (-swim_ahead + to_left).normalized(), 1.5, 1.5)
	_check(animator.current_clip() == &"swim_back" and absf(animator.swim_turn().y + 45.0) < 5.0,
		"backing up to his left, the backstroke is turned so his head leads that way (%.0f degrees round, -45 wanted)" %
			animator.swim_turn().y)
	await _move(body, (-swim_ahead + Vector3.UP).normalized(), 1.5, 1.5)
	_check(animator.current_clip() == &"swim_back" and animator.swim_turn().x < -35.0,
		"backing up and rising, his head (behind) comes up (%.0f degrees)" % animator.swim_turn().x)
	await _move(body, (-swim_ahead - Vector3.UP).normalized(), 1.5, 1.5)
	_check(animator.current_clip() == &"swim_back" and animator.swim_turn().x > 35.0,
		"backing up and diving, his head goes down (%.0f degrees)" % animator.swim_turn().x)
	await _move(body, swim_ahead, 0.0, 1.5)
	_check(animator.current_clip() == &"swim_tread" and absf(animator.swim_turn().x) < 1.0 and absf(animator.swim_turn().y) < 1.0,
		"stopped, he treads water again, upright (%s, turned %s)" % [animator.current_clip(), animator.swim_turn()])
	animator.set_seated(true)
	await _move(body, swim_ahead, 0.0, 0.2)
	_check(animator.current_clip() == &"swim_tread" and not animator.is_seated(), "a seat asked in the water is not taken")
	animator.set_swimming(false)
	await _move(body, swim_ahead, 0.0, 1.5)
	_check(not animator.is_swimming() and animator.current_clip() == &"idle"
			and animator._model.transform.is_equal_approx(model_base),
		"out of the water he stands, the model back where it rides on land (%s)" % animator.current_clip())

	# ---- dying ----
	# A dead body used to stand there breathing (other players' were tipped over stiff). The
	# model has a death of its own: it falls, and lies on the clip's last pose until revived.
	_check(clips.has("death") and not bool(clips["death"]["loop"]) and animator.has_death(),
		"the notes list a death, played once")
	var feet_deaths: Array = clips.keys().filter(func(c: String) -> bool: return bool(clips[c].get("on_feet", false)))
	_check(not feet_deaths.is_empty() and feet_deaths.all(func(c: String) -> bool: return not bool(clips[c]["loop"])),
		"and a collapse or more for dying on his feet, each played once (%s)" % [feet_deaths])
	var death_length: float = 0.0
	for c: String in feet_deaths + ["death"]:
		death_length = maxf(death_length, float(clips[c]["length"]))
	var own_way: Vector3 = -body.global_basis.z
	await _move(body, own_way, 0.0, 0.5)
	animator.died()
	await _move(body, own_way, 0.0, 0.1)
	_check(feet_deaths.has(str(animator.current_clip())) and animator.is_dead(),
		"killed on his feet, he collapses (%s), no sitting first" % animator.current_clip())
	await _move(body, own_way, 0.0, death_length + 0.4)
	_check(_dying(animator.current_clip()) and not player.is_playing(),
		"and lies on the death's last pose (%s, %s)" % [animator.current_clip(), "held" if not player.is_playing() else "still playing"])
	var head_up: float = _bone(skel, HEAD).y - body.global_position.y
	_check(head_up < 0.25, "his head by the ground (%.2f m up)" % head_up)
	var lay_at: Vector3 = _bone(skel, PELVIS)
	animator.set_seated(true)
	var dead_wind: float = animator.wind_up()
	animator.jumped()
	await _spin(body, pace, 0.5)
	animator.landed()
	_check(_dying(animator.current_clip()) and dead_wind == 0.0 and not animator.is_seated(),
		"told to sit, jump and turn, a dead body goes on lying (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 0.3)
	animator.revived()
	# The game tells the animator "on the ground" every frame: the jump asked of the corpse
	# must not have left a landing owed to the living body.
	await _move(body, own_way, 0.0, 0.2)
	animator.landed()
	await _move(body, own_way, 0.0, 0.1)
	_check(animator.current_clip() != &"land", "revived, no landing is owed for a jump asked of the corpse (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 0.5)
	_check(animator.current_clip() == &"idle" and not animator.is_dead()
			and absf(_bone(skel, PELVIS).y - body.global_position.y - (hips_stood - body.global_position.y)) < 0.01,
		"revived, he is on his feet (%s)" % animator.current_clip())
	# (the hip joint is nearer his back than his belly: face down it lies higher than on his back)
	var ground_y: float = body.global_position.y
	_check(lay_at.y - ground_y < 0.5 * (hips_stood - ground_y),
		"where dead his hips had been by the ground (the hip joint %.2f m up, %.2f standing)" % [lay_at.y - ground_y, hips_stood - ground_y])
	# Killed on the run, and killed where he sits: the death takes over from either.
	own_way = -body.global_basis.z
	await _move(body, own_way, 5.0, 0.5)
	animator.died()
	await _move(body, own_way, 0.0, 0.2)
	_check(feet_deaths.has(str(animator.current_clip())), "killed on the run, he collapses (%s)" % animator.current_clip())
	animator.revived()
	await _move(body, own_way, 0.0, 0.8)
	animator.set_seated(true)
	await _move(body, own_way, 0.0, sit_length + 0.3)
	var sat_hips: float = _bone(skel, PELVIS).y
	animator.died()
	# Seated, he is on the ground already: he must fall back from there, not stand up to fall.
	var rose: float = 0.0
	for _i: int in 24:
		await _move(body, own_way, 0.0, 0.02)
		rose = maxf(rose, _bone(skel, PELVIS).y - sat_hips)
	_check(animator.current_clip() == &"death", "killed where he sits, he falls back from the seat (%s)" % animator.current_clip())
	_check(rose < 0.03, "from where he sits, not from a stand (his hips rose %.0f mm)" % (rose * 1000.0))
	_check(clips["death"].has("down_at") and float(clips["death"]["down_at"]) > 0.0
			and float(clips["death"]["down_at"]) < death_length, "the notes say when the death has him on the ground")
	animator.revived()
	await _move(body, own_way, 0.0, 0.8)
	_check(animator.current_clip() == &"idle" and not animator.is_seated(),
		"and revived he stands, not seated (%s)" % animator.current_clip())

	# ---- swinging ----
	# A swing is laid over the body's clip, not played in place of it: the chest, head and
	# arms of `swing_r` (the main hand) or `swing_l` (the off hand) over whatever the legs do.
	var over_bones: Dictionary = notes.get_meta("over_bones", {})
	_check(clips.has("swing_r") and str(clips["swing_r"].get("over", "")) == "idle"
			and clips.has("swing_l") and str(clips["swing_l"].get("over", "")) == "idle"
			and skel.find_bone(str(over_bones.get("chest", ""))) >= 0,
		"the notes list a swing for each hand, laid over the stand, and the bones to lay over")
	var swing_length: float = float(clips["swing_r"]["length"])
	var thrust_length: float = float(clips["swing_l"]["length"])
	own_way = -body.global_basis.z
	await _move(body, own_way, 0.0, 1.0)
	var sw_chest: Vector3 = _bone(skel, CHEST)
	var hung_r: Vector3 = _bone(skel, "DEF-hand.R") - sw_chest
	var hung_l: Vector3 = _bone(skel, "DEF-hand.L") - sw_chest
	var held_r: float = _bone(skel, "DEF-upper_arm.R").distance_to(sw_chest)
	var held_l: float = _bone(skel, "DEF-upper_arm.L").distance_to(sw_chest)
	var breast_held: float = _bone(skel, "DEF-breast.R").distance_to(sw_chest)
	var stood_clip: StringName = animator.current_clip()
	var stood_hips: float = _bone(skel, PELVIS).y
	animator.swing()
	await _move(body, own_way, 0.0, 0.03)
	# A blow is a fight: with auto-attack off (a strike skill) he takes up the combat stance,
	# its knees bent, and steps into the blow; the swing is laid over that.
	_check(stood_clip == &"idle" and animator.laid_over() == &"swing_r" and animator.current_clip() == &"step_r" and animator.in_combat(),
		"told to swing standing, the main hand's swing is laid over him and he steps into it from the combat stance (%s over %s, from %s)" % [
			animator.laid_over(), animator.current_clip(), stood_clip])
	_check(animator.laid_over_weight() < 0.7, "it comes in over a moment, not at once (%.2f of it after two ticks)" % animator.laid_over_weight())
	var sw_stand: Dictionary = await _watch_swing(body, skel, "DEF-hand.R", "DEF-upper_arm.R", held_r, own_way, 0.0, swing_length - 0.03)
	_check(sw_stand["high"] > hung_r.y + 0.25, "the hand goes up over the shoulder (%.2f m higher than it hangs)" % (sw_stand["high"] - hung_r.y))
	_check(sw_stand["ahead"] > hung_r.dot(own_way) + 0.12, "and is brought down in front of him (%.2f m ahead of where it hangs)" % (sw_stand["ahead"] - hung_r.dot(own_way)))
	_check(sw_stand["feet"] > 0.05, "standing, the back foot steps into the blow (it moved %.0f mm)" % (sw_stand["feet"] * 1000.0))
	_check(_bone(skel, PELVIS).y < stood_hips - 0.02, "his knees bent in the stance, not straight (the hips %.0f mm lower than standing)" % (
		(stood_hips - _bone(skel, PELVIS).y) * 1000.0))
	_check(sw_stand["wound"] < -10.0 and sw_stand["wound"] > -30.0 and sw_stand["struck"] > 12.0 and sw_stand["struck"] < 35.0,
		"his chest winds back and comes round with the blow (%.0f degrees one way, %.0f the other)" % [sw_stand["wound"], sw_stand["struck"]])
	_check(sw_stand["head"] < 14.0, "while his head stays on what he hits (it turns %.0f degrees at most)" % sw_stand["head"])
	_check(sw_stand["loose"] < 0.012, "the arm stays on its shoulder (%.1f mm off its place by the chest)" % (sw_stand["loose"] * 1000.0))
	await _move(body, own_way, 0.0, 0.3)
	var sw_after: StringName = animator.laid_over()
	# the stance is held a while after a blow; then he stands as he did
	while animator.in_combat():
		await physics_frame
	await _move(body, own_way, 0.0, 0.5)
	_check(sw_after == &"" and animator.laid_over() == &"" and animator.current_clip() == &"idle"
			and (_bone(skel, "DEF-hand.R") - _bone(skel, CHEST)).distance_to(hung_r) < 0.02,
		"the swing over and the stance let go, nothing is laid over him and the hand hangs where it did (%s, %.1f mm off)" % [
			animator.laid_over(), (_bone(skel, "DEF-hand.R") - _bone(skel, CHEST)).distance_to(hung_r) * 1000.0])
	# The off hand's is a different swing: a thrust with the left.
	animator.swing(true)
	await _move(body, own_way, 0.0, 0.03)
	_check(animator.laid_over() == &"swing_l", "the off hand's swing is its own clip (%s)" % animator.laid_over())
	var sw_off: Dictionary = await _watch_swing(body, skel, "DEF-hand.L", "DEF-upper_arm.L", held_l, own_way, 0.0, thrust_length - 0.03)
	_check(sw_off["ahead"] > hung_l.dot(own_way) + 0.12 and sw_off["high"] < hung_l.y + 0.25,
		"a thrust: the left hand driven out in front (%.2f m ahead), not raised (%.2f m up)" % [
			sw_off["ahead"] - hung_l.dot(own_way), sw_off["high"] - hung_l.y])
	await _move(body, own_way, 0.0, 0.3)
	# On the run the legs go on running under it, and the arm is carried on the running chest.
	await _move(body, own_way, 5.0, 0.6)
	var run_clip: StringName = animator.current_clip()
	var stride_at: float = player.current_animation_position
	animator.swing()
	var sw_run: Dictionary = await _watch_swing(body, skel, "DEF-hand.R", "DEF-upper_arm.R", held_r, own_way, 5.0, swing_length * 0.6)
	_check(animator.current_clip() == &"run" and run_clip == &"run" and animator.laid_over() == &"swing_r"
			and player.current_animation_position != stride_at,
		"on the run the swing is laid over the run, which runs on (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	_check(sw_run["high"] > hung_r.y + 0.2, "the hand goes up as it does standing (%.2f m higher than it hangs)" % (sw_run["high"] - hung_r.y))
	_check(sw_run["loose"] < 0.012, "and the arm is carried on the running chest (%.1f mm off its place by it)" % (sw_run["loose"] * 1000.0))
	_check(absf(_bone(skel, "DEF-breast.R").distance_to(_bone(skel, CHEST)) - breast_held) < 0.006,
		"with what rides the chest still on it (%.1f mm off)" % (absf(_bone(skel, "DEF-breast.R").distance_to(_bone(skel, CHEST)) - breast_held) * 1000.0))
	await _move(body, own_way, 5.0, swing_length * 0.4 + 0.3)
	_check(animator.laid_over() == &"" and animator.current_clip() == &"run", "and the run has its arms back when the swing is over (%s)" % animator.laid_over())
	await _move(body, own_way, 0.0, 0.8)
	# Another player's swing comes with no word of which hand: a second one seen while the
	# main hand's is in play is the off hand's, and it takes over without a jump in the pose.
	# (from the idle, as the reference was taken when the check was written: the swing on the run
	# above holds the combat stance a while)
	while animator.in_combat():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	animator.swing_seen()
	var sw_first: StringName = animator.laid_over()
	var sw_plain: Dictionary = await _watch_swing(body, skel, "DEF-hand.R", "DEF-upper_arm.R", held_r, own_way, 0.0, 0.25)
	animator.swing_seen()
	var sw_second: StringName = animator.laid_over()
	var sw_cross: Dictionary = await _watch_swing(body, skel, "DEF-hand.R", "DEF-upper_arm.R", held_r, own_way, 0.0, 0.2)
	_check(sw_first == &"swing_r" and sw_second == &"swing_l", "a swing seen is the main hand's, and one seen during it the off hand's (%s, then %s)" % [sw_first, sw_second])
	# measured on the chest: the swing seen steps into the blow, and the lunge is not the overlay's
	_check(sw_cross["step_chest"] < sw_plain["step_chest"] * 1.6 + 0.01,
		"one swing takes over from another with no jump in the pose (the hand's biggest step on the chest %.0f mm, %.0f in a swing alone)" % [
			sw_cross["step_chest"] * 1000.0, sw_plain["step_chest"] * 1000.0])
	await _move(body, own_way, 0.0, thrust_length + 0.3)
	animator.swing_seen()
	_check(animator.laid_over() == &"swing_r", "and with none in play it is the main hand's again (%s)" % animator.laid_over())
	# A body that swings is fighting: a look round in play gives way to the stand.
	await _move(body, own_way, 0.0, swing_length + 0.3)
	# (a swing seen holds another player's body in its combat stance a while: no looks)
	while animator.in_combat():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	animator.look_after(1)
	var sw_looked: bool = false
	for _k: int in 500:
		await physics_frame
		if str(animator.current_clip()).contains("look"):
			sw_looked = true
			break
	await _move(body, own_way, 0.0, 0.8)
	var sw_looking: StringName = animator.current_clip()
	animator.swing()
	await _move(body, own_way, 0.0, 0.1)
	_check(sw_looked and str(sw_looking).contains("look") and not str(animator.current_clip()).contains("look"),
		"looking round when he swings, he gives the look up for the stand (%s, then %s)" % [sw_looking, animator.current_clip()])
	await _move(body, own_way, 0.0, swing_length + 0.3)
	# A body that dies mid-swing drops it, and a dead one does not swing.
	animator.swing()
	await _move(body, own_way, 0.0, 0.2)
	var sw_dying: StringName = animator.laid_over()
	animator.died()
	var sw_dropped: StringName = animator.laid_over()
	animator.swing()
	await _move(body, own_way, 0.0, 0.1)
	_check(sw_dying == &"swing_r" and sw_dropped == &"" and animator.laid_over() == &"" and _dying(animator.current_clip()),
		"killed mid-swing he drops it, and dead he does not swing (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	animator.revived()
	await _move(body, own_way, 0.0, 0.5)

	# ---- casting ----
	# A cast is laid over the body as a swing is, in two parts: `cast`, a loop that holds for
	# as long as the spell's bar runs, and `cast_release`, the spell let go.
	_check(clips.has("cast") and bool(clips["cast"].get("loop", false)) and str(clips["cast"].get("over", "")) == "idle"
			and clips.has("cast_release") and not bool(clips["cast_release"].get("loop", false))
			and str(clips["cast_release"].get("over", "")) == "idle",
		"the notes list a cast that loops and its release, both laid over the stand")
	var cast_length: float = float(clips["cast"]["length"])
	var release_length: float = float(clips["cast_release"]["length"])
	own_way = -body.global_basis.z
	await _move(body, own_way, 0.0, 0.5)
	var ca_stood: StringName = animator.current_clip()
	var ca_stood_hips: float = _bone(skel, PELVIS).y
	animator.cast_begun()
	await _move(body, own_way, 0.0, 0.03)
	_check(ca_stood == &"idle" and animator.laid_over() == &"cast" and animator.current_clip() == &"cast_stance" and animator.in_cast_stance(),
		"told a cast has begun, the cast is laid over him and he takes up the casting stance (%s over %s, from %s)" % [
			animator.laid_over(), animator.current_clip(), ca_stood])
	var ca_rise: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0, RaceAnimator.CAST_RISE)
	_check(ca_rise["step"] < CAST_STEP_MOST,
		"the hands come up into place over a moment, not at once (a hand's biggest step %.0f mm a tick)" % (ca_rise["step"] * 1000.0))
	await _move(body, own_way, 0.0, maxf(RaceAnimator.COMBAT_BLEND - RaceAnimator.CAST_RISE, 0.0))
	var ca_hold: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0, cast_length * 2.5)
	_check(animator.laid_over() == &"cast" and animator.laid_over_weight() > 0.99,
		"and it holds for as long as the bar runs (%s, all of it, two and a half loops on)" % animator.laid_over())
	_check(ca_hold["low_l"] > hung_l.y + 0.1 and ca_hold["low_r"] > hung_r.y + 0.1,
		"both hands are held up (never less than %.2f and %.2f m higher than they hang)" % [ca_hold["low_l"] - hung_l.y, ca_hold["low_r"] - hung_r.y])
	_check(ca_hold["near_l"] > hung_l.dot(own_way) + 0.08 and ca_hold["near_r"] > hung_r.dot(own_way) + 0.08,
		"in front of his chest (never less than %.2f and %.2f m ahead of where they hang)" % [
			ca_hold["near_l"] - hung_l.dot(own_way), ca_hold["near_r"] - hung_r.dot(own_way)])
	_check(ca_hold["span_l"] > 0.03 and ca_hold["span_r"] > 0.03,
		"each going round a path of its own (%.0f and %.0f mm across)" % [ca_hold["span_l"] * 1000.0, ca_hold["span_r"] * 1000.0])
	# measured on the chest, so the stand under the cast (its lean, its weight on one foot) is not read as the cast's
	var ca_mirror: float = (ca_hold["on_chest_l"] as Vector3).distance_to((ca_hold["on_chest_r"] as Vector3) * Vector3(-1.0, 1.0, 1.0))
	_check(ca_mirror > 0.01,
		"and not a mirror of the other (on the chest the left hand is held %.0f mm from where the right's mirror is)" % (ca_mirror * 1000.0))
	_check(_bone(skel, PELVIS).y < ca_stood_hips - 0.02,
		"in the casting stance his knees are bent (the hips %.0f mm lower than standing)" % ((ca_stood_hips - _bone(skel, PELVIS).y) * 1000.0))
	_check(ca_hold["feet"] < 0.003 and ca_hold["loose"] < 0.012,
		"his feet stay where they stand and his arms on their shoulders (%.1f mm, %.1f mm)" % [ca_hold["feet"] * 1000.0, ca_hold["loose"] * 1000.0])
	# The spell goes off: the release takes over from the loop, wherever the loop had got to.
	animator.cast_released()
	var ca_let: StringName = animator.laid_over()
	var ca_push: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0, release_length - 0.05)
	_check(ca_let == &"cast_release", "released, the spell's release takes over from the loop (%s)" % ca_let)
	_check(ca_push["reach_l"] > ca_hold["reach_l"] + 0.015 and ca_push["reach_r"] > ca_hold["reach_r"] + 0.015
			and ca_push["far_l"] > ca_hold["far_l"] and ca_push["far_r"] > ca_hold["far_r"],
		"the arms are pushed out straight in front of him (the hands %.0f and %.0f mm further from their shoulders than they were held)" % [
			(ca_push["reach_l"] - ca_hold["reach_l"]) * 1000.0, (ca_push["reach_r"] - ca_hold["reach_r"]) * 1000.0])
	await _move(body, own_way, 0.0, 0.3)
	var ca_gone: StringName = animator.laid_over()
	var ca_still: bool = animator.in_cast_stance()
	while animator.in_cast_stance():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	_check(ca_gone == &"" and ca_still and animator.current_clip() == &"idle",
		"the spell gone, he holds the casting stance a moment, then stands as he did (%s, then %s)" % [ca_gone, animator.current_clip()])
	_check(animator.laid_over() == &"" and (_bone(skel, "DEF-hand.R") - _bone(skel, CHEST)).distance_to(hung_r) < 0.02
			and (_bone(skel, "DEF-hand.L") - _bone(skel, CHEST)).distance_to(hung_l) < 0.02,
		"and his hands hang where they did (%s, %.1f and %.1f mm off)" % [animator.laid_over(),
			(_bone(skel, "DEF-hand.L") - _bone(skel, CHEST)).distance_to(hung_l) * 1000.0,
			(_bone(skel, "DEF-hand.R") - _bone(skel, CHEST)).distance_to(hung_r) * 1000.0])
	# An instant spell has no bar: the release alone, from his sides.
	animator.cast_released()
	var ca_alone: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0, release_length - 0.05)
	_check(ca_alone["far_r"] > hung_r.dot(own_way) + 0.12 and ca_alone["far_l"] > hung_l.dot(own_way) + 0.12,
		"an instant spell is the release alone: from his sides the hands are pushed out (%.2f and %.2f m ahead of where they hang)" % [
			ca_alone["far_l"] - hung_l.dot(own_way), ca_alone["far_r"] - hung_r.dot(own_way)])
	await _move(body, own_way, 0.0, 0.3)
	_check(animator.laid_over() == &"", "and it is over when the hands are home (%s)" % animator.laid_over())
	# The hands come up for an instant spell over a moment too, and a spell that goes off with the
	# hands round the far side of their circle is taken over as the circle plays on: no snap.
	animator.cast_released()
	var ca_quick: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0, RaceAnimator.CAST_RISE + 0.1)
	await _move(body, own_way, 0.0, release_length + RaceAnimator.CAST_HOLD)
	animator.cast_begun()
	var ca_before: int = 6
	await _move(body, own_way, 0.0, 0.5 * cast_length - ca_before * dt)
	var ca_handed: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 0.0,
			(ca_before + 1) * dt + RaceAnimator.CAST_HANDOVER + 0.1, ca_before, animator.cast_released)
	await _move(body, own_way, 0.0, release_length + RaceAnimator.CAST_HOLD)
	_check(ca_quick["step"] < CAST_STEP_MOST and ca_handed["step"] < CAST_STEP_MOST and animator.laid_over() == &"",
		"an instant spell's hands come up over a moment, and fired halfway round the circle the push takes over with no snap (a hand's biggest step %.0f and %.0f mm a tick)" % [
			ca_quick["step"] * 1000.0, ca_handed["step"] * 1000.0])
	_check(ca_handed["slowest"] > CAST_CARRY_LEAST,
		"and the hands carry on round their circle into it, never stopping dead (the slowest a hand moved %.1f mm a tick)" % (ca_handed["slowest"] * 1000.0))
	# A cast broken off (he moved, was hit, let it go): the hands fall, over a moment.
	animator.cast_begun()
	await _move(body, own_way, 0.0, 0.5)
	animator.cast_broken()
	await _move(body, own_way, 0.0, 0.06)
	var ca_falling: float = animator.laid_over_weight()
	await _move(body, own_way, 0.0, 0.3)
	var ca_fell: StringName = animator.laid_over()
	while animator.in_cast_stance():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	_check(ca_falling > 0.0 and ca_falling < 1.0 and ca_fell == &""
			and (_bone(skel, "DEF-hand.R") - _bone(skel, CHEST)).distance_to(hung_r) < 0.02,
		"a cast broken off lets the hands fall over a moment (%.2f of it left after three ticks, then %s)" % [ca_falling, ca_fell])
	# An instant spell holds the casting stance through its push and a moment after.
	animator.cast_released()
	await _move(body, own_way, 0.0, 0.1)
	var ca_instant: StringName = animator.current_clip()
	while animator.in_cast_stance():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	_check(ca_instant == &"cast_stance" and animator.current_clip() == &"idle",
		"an instant spell takes the casting stance for its push, then he stands (%s, then %s)" % [ca_instant, animator.current_clip()])
	# Fighting, a spell is still cast from the casting stance, and gone he is back in the combat stance.
	animator.set_combat(true)
	await _move(body, own_way, 0.0, 0.5)
	var ca_fighting: StringName = animator.current_clip()
	animator.cast_begun()
	await _move(body, own_way, 0.0, 0.4)
	var ca_fight_cast: StringName = animator.current_clip()
	animator.cast_released()
	while animator.in_cast_stance():
		await physics_frame
	await _move(body, own_way, 0.0, 0.4)
	_check(ca_fighting == &"combat" and ca_fight_cast == &"cast_stance" and animator.current_clip() == &"combat",
		"fighting, he casts from the casting stance and goes back to the combat stance (%s, %s, then %s)" % [
			ca_fighting, ca_fight_cast, animator.current_clip()])
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 0.5)
	# Killed mid-cast, the stance goes with the spell: revived, he stands.
	animator.cast_begun()
	await _move(body, own_way, 0.0, 0.3)
	animator.died()
	var ca_dead_stance: bool = animator.in_cast_stance()
	animator.revived()
	await _move(body, own_way, 0.0, 0.6)
	_check(not ca_dead_stance and animator.current_clip() == &"idle",
		"killed mid-cast he lets the stance go, and revived he stands (%s)" % animator.current_clip())
	# Hands that are casting do not swing; let go, they can at once. And breaking off a
	# cast that is not there leaves a swing alone.
	animator.cast_begun()
	await _move(body, own_way, 0.0, 0.3)
	animator.swing()
	var ca_swung: StringName = animator.laid_over()
	animator.cast_broken()
	animator.swing()
	var ca_then: StringName = animator.laid_over()
	_check(ca_swung == &"cast" and ca_then == &"swing_r",
		"hands that are casting do not swing, and with the cast broken off they do at once (%s, then %s)" % [ca_swung, ca_then])
	await _move(body, own_way, 0.0, 0.15)
	animator.cast_broken()
	await _move(body, own_way, 0.0, 0.1)
	_check(animator.laid_over() == &"swing_r" and animator.laid_over_weight() > 0.9,
		"and a cast broken off that was not there leaves a swing alone (%s, %.2f of it)" % [animator.laid_over(), animator.laid_over_weight()])
	await _move(body, own_way, 0.0, swing_length + 0.3)
	# On the run (a song is sung on the move) the legs run on under it.
	await _move(body, own_way, 5.0, 0.6)
	animator.cast_begun()
	await _move(body, own_way, 5.0, 0.3)
	var ca_run: Dictionary = await _watch_hands(body, skel, held_l, held_r, own_way, 5.0, cast_length)
	_check(animator.current_clip() == &"run" and animator.laid_over() == &"cast",
		"on the run the cast is laid over the run (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	_check(ca_run["low_l"] > hung_l.y + 0.08 and ca_run["low_r"] > hung_r.y + 0.08 and ca_run["loose"] < 0.012,
		"the hands held up as they are standing, the arms carried on the running chest (%.2f and %.2f m up, %.1f mm off)" % [
			ca_run["low_l"] - hung_l.y, ca_run["low_r"] - hung_r.y, ca_run["loose"] * 1000.0])
	animator.cast_released()
	await _move(body, own_way, 5.0, release_length + 0.3)
	_check(animator.laid_over() == &"" and animator.current_clip() == &"run", "and the run has its arms back when the spell has gone (%s)" % animator.laid_over())
	await _move(body, own_way, 0.0, 0.8)
	# His eyes stay on what his hands are doing: no look round while a cast is held.
	animator.cast_begun()
	animator.look_after(1)
	var ca_looked: bool = false
	for _k: int in int(7.0 * Engine.physics_ticks_per_second):
		await physics_frame
		if str(animator.current_clip()).contains("look"):
			ca_looked = true
	_check(not ca_looked and animator.laid_over() == &"cast",
		"he does not look round while his hands are at work (a look was due; none in two loops of the stand)")
	# A body that dies mid-cast drops it, and a dead one casts nothing.
	var ca_dying: StringName = animator.laid_over()
	animator.died()
	var ca_dropped: StringName = animator.laid_over()
	animator.cast_begun()
	animator.cast_released()
	await _move(body, own_way, 0.0, 0.1)
	_check(ca_dying == &"cast" and ca_dropped == &"" and animator.laid_over() == &"" and _dying(animator.current_clip()),
		"killed mid-cast he drops it, and dead he casts nothing (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	animator.revived()
	await _move(body, own_way, 0.0, 0.5)

	# The combat stance: the player's auto-attack on, the stand is the stance (no looks
	# round), the run is the run, and off again the idle; another player's body takes it
	# for a while after each swing it is seen to make.
	_check(clips.has("combat") and bool(clips["combat"]["loop"]) and bool(clips["combat"].get("combat", false)),
		"the notes list a combat stance, a loop")
	await _move(body, own_way, 0.0, 1.5)
	animator.set_combat(true)
	await _move(body, own_way, 0.0, 0.5)
	_check(animator.current_clip() == &"combat" and animator.in_combat(), "auto-attack on, standing he takes the combat stance (%s)" % animator.current_clip())
	animator.look_after(1)
	var co_looked: bool = false
	for _k: int in int(7.0 * Engine.physics_ticks_per_second):
		await physics_frame
		if animator.current_clip() != &"combat":
			co_looked = true
	_check(not co_looked, "and holds it, no look round or shift of weight (two loops with a look due)")
	await _move(body, own_way, 5.0, 0.6)
	_check(animator.current_clip() == &"run", "running in combat plays the run (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 0.8)
	_check(animator.current_clip() == &"combat", "and stopping, the stance again (%s)" % animator.current_clip())
	# Swinging from the stance the back foot steps into the blow: a step under each
	# hand's swing, as long as it, then the stance again; a swing in the middle of a
	# step leaves it running; moving off cuts it short; on the run there is none.
	for st: Array in [[&"step_r", &"swing_r"], [&"step_r_hack", &"swing_r_hack"], [&"step_r_over", &"swing_r_over"],
			[&"step_l", &"swing_l"], [&"step_l_hook", &"swing_l_hook"]]:
		_check(clips.has(st[0]) and str(clips[st[0]].get("step_for", "")) == str(st[1])
			and is_equal_approx(float(clips[st[0]]["length"]), float(clips[st[1]]["length"])),
			"the notes list %s, under %s and as long as it" % [st[0], st[1]])
	animator.swing()
	await physics_frame
	_check(animator.current_clip() == &"step_r" and animator.laid_over() == &"swing_r",
		"a swing from the stance steps into it (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	await _move(body, own_way, 0.0, 0.2)
	animator.swing(true)
	await physics_frame
	_check(animator.current_clip() == &"step_r" and animator.laid_over() == &"swing_l",
		"the off hand swinging mid-step leaves the step running (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	await _move(body, own_way, 0.0, 1.0)
	_check(animator.current_clip() == &"combat", "the step over, the stance again (%s)" % animator.current_clip())
	animator.swing(true)
	await physics_frame
	_check(animator.current_clip() == &"step_l", "the off hand's swing alone has its own step (%s)" % animator.current_clip())
	await _move(body, own_way, 5.0, 0.3)
	_check(animator.current_clip() == &"run", "moving off mid-step, the run takes him (%s)" % animator.current_clip())
	await _move(body, own_way, 5.0, 0.8)
	animator.swing()
	await physics_frame
	_check(animator.current_clip() == &"run" and animator.laid_over() == &"swing_r",
		"swinging on the run, no step: the run under the swing (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	await _move(body, own_way, 0.0, 1.2)
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 0.5)
	_check(animator.current_clip() == &"idle" and not animator.in_combat(), "auto-attack off, the idle (%s)" % animator.current_clip())
	animator.swing_seen()
	await physics_frame
	_check(animator.current_clip() == &"step_r", "another player seen to swing steps into it (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 1.0)
	_check(animator.current_clip() == &"combat", "another player seen to swing takes the stance (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 5.5)
	_check(animator.current_clip() == &"idle", "and drops it %.0f s after the last swing seen (%s)" % [RaceAnimator.COMBAT_HOLD, animator.current_clip()])
	animator.set_crouched(true)
	animator.set_combat(true)
	await _move(body, own_way, 0.0, 0.5)
	_check(animator.current_clip() == &"crouch", "crouched in combat he stays crouched (%s)" % animator.current_clip())
	animator.set_crouched(false)
	await _move(body, own_way, 0.0, 0.5)
	_check(animator.current_clip() == &"combat", "and standing up, the stance (%s)" % animator.current_clip())

	# More than one swing: each hand's swings, picked at random by their shares, each with
	# its own step; a hand only ever swings its own; a swing seen during any of the main
	# hand's is the off hand's.
	var hands: Dictionary = {"main": {}, "off": {}}
	for clip: String in clips:
		var hand: String = str(clips[clip].get("hand", ""))
		if hands.has(hand):
			hands[hand][StringName(clip)] = float(clips[clip].get("share", 0.0))
	_check(hands["main"].size() == 3 and hands["off"].size() == 2,
		"the notes give the main hand three swings and the off hand two (%s, %s)" % [hands["main"].keys(), hands["off"].keys()])
	animator.variety = true
	seed(12)
	var picked: Dictionary = {}
	var wrong_hand: Array = []
	var stepless: Array = []
	for i: int in 200:
		var off: bool = i % 2 == 1
		animator.swing(off)
		await physics_frame
		var got: StringName = animator.laid_over()
		picked[got] = int(picked.get(got, 0)) + 1
		if not hands["off" if off else "main"].has(got):
			wrong_hand.append(got)
		if animator.current_clip() != StringName(str(got).replace("swing", "step")):
			stepless.append("%s under %s" % [animator.current_clip(), got])
		animator.stop_actions()
		await _move(body, own_way, 0.0, 0.05)
	_check(wrong_hand.is_empty(), "a hand swings only its own swings (%s)" % [wrong_hand])
	_check(stepless.is_empty(), "every swing from the stance has its own step under it (%s)" % [stepless.slice(0, 3)])
	var shares_ok: bool = true
	for hand: String in hands:
		for clip: StringName in hands[hand]:
			var seen_share: float = float(picked.get(clip, 0)) / 100.0
			if absf(seen_share - float(hands[hand][clip])) > 0.12:
				shares_ok = false
	_check(shares_ok, "each is picked about as often as its share (%s)" % [picked])
	var seen_ok: bool = true
	for main: StringName in hands["main"]:
		animator.stop_actions()
		await _move(body, own_way, 0.0, 1.0)
		animator.variety = false
		animator.swing()
		animator.variety = true
		seed(1)
		while animator.laid_over() != main:
			animator.swing()
		animator.swing_seen()
		seen_ok = seen_ok and hands["off"].has(animator.laid_over())
	_check(seen_ok, "a swing seen during any of the main hand's swings is the off hand's")
	animator.variety = false
	await _move(body, own_way, 0.0, 1.5)
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 0.5)

	# A hit taken: a flinch laid over the body, light or hard; another light one gives way
	# to it only once most of it has run, a hard one at once; a swing keeps the arms; dead
	# there is none.
	_check(str(clips.get("hit", {}).get("hit", "")) == "light" and str(clips.get("hit_b", {}).get("hit", "")) == "light"
		and str(clips.get("hit_hard", {}).get("hit", "")) == "hard" and str(clips["hit"].get("over", "")) == "idle",
		"the notes list two light flinches and a hard one, laid over the stand")
	_check(RaceAnimator.is_hard_hit(10.0, 100.0) and not RaceAnimator.is_hard_hit(9.0, 100.0)
		and not RaceAnimator.is_hard_hit(50.0, 0.0), "a hit of a tenth of the hit points or more is a hard one")
	animator.set_combat(false)
	while animator.in_combat():
		await _move(body, own_way, 0.0, 0.25)
	await _move(body, own_way, 0.0, 1.0)
	animator.hit_taken()
	await _move(body, own_way, 0.0, 0.1)
	_check(animator.laid_over() == &"hit" and animator.current_clip() == &"idle",
		"struck, he flinches over the stand (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	var hit_at: float = animator._overlay.through()
	animator.hit_taken()
	await physics_frame
	_check(animator._overlay.through() > hit_at, "a second light hit at once does not start the flinch over")
	animator.hit_taken(true)
	await physics_frame
	_check(animator.laid_over() == &"hit_hard", "a hard hit takes over at once (%s)" % animator.laid_over())
	await _move(body, own_way, 0.0, 1.2)
	_check(animator.laid_over() == &"", "the flinch over, nothing is laid over him (%s)" % animator.laid_over())
	animator.swing()
	await physics_frame
	animator.hit_taken(true)
	await physics_frame
	_check(animator.laid_over() == &"swing_r", "struck mid-swing, the swing keeps his arms (%s)" % animator.laid_over())
	await _move(body, own_way, 0.0, 1.2)
	# the swing took up the combat stance a while (auto-attack is off): out of it, he flinches as ever
	while animator.in_combat():
		await physics_frame
	await _move(body, own_way, 5.0, 0.8)
	animator.hit_taken()
	await physics_frame
	_check(animator.laid_over() == &"hit" and animator.current_clip() == &"run",
		"struck on the run, the flinch is laid over the run (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	await _move(body, own_way, 0.0, 1.0)
	animator.variety = true
	var hit_kinds: Dictionary = {}
	for _i: int in 40:
		animator._overlay.stop(0.001)
		await physics_frame
		await physics_frame
		animator.hit_taken()
		hit_kinds[animator.laid_over()] = true
	_check(hit_kinds.has(&"hit") and hit_kinds.has(&"hit_b") and not hit_kinds.has(&"hit_hard"),
		"light hits pick both light flinches, never the hard one (%s)" % [hit_kinds.keys()])
	animator.variety = false
	await _move(body, own_way, 0.0, 1.0)
	# Fighting, the hands come up instead: a guard flinch over the combat stance, the lead
	# hand raised above where the stance holds it.
	_check(str(clips.get("hit_guard", {}).get("hit", "")) == "guard_light" and str(clips.get("hit_guard_b", {}).get("hit", "")) == "guard_light"
		and str(clips.get("hit_guard_hard", {}).get("hit", "")) == "guard_hard" and str(clips["hit_guard"].get("over", "")) == "combat",
		"the notes list two light guard flinches and a hard one, laid over the combat stance")
	animator.set_combat(true)
	await _move(body, own_way, 0.0, 1.0)
	var lead_held: float = _bone(skel, "DEF-hand.L").y - _bone(skel, CHEST).y
	animator.hit_taken(true)
	var lead_high: float = -INF
	for _k: int in 12:
		await physics_frame
		lead_high = maxf(lead_high, _bone(skel, "DEF-hand.L").y - _bone(skel, CHEST).y)
	_check(animator.laid_over() == &"hit_guard_hard" and animator.current_clip() == &"combat",
		"struck hard in the stance, the guard flinch over the stance (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	_check(lead_high > lead_held + 0.02, "and the lead hand comes up to cover (%.0f mm higher than the stance holds it)" % ((lead_high - lead_held) * 1000.0))
	await _move(body, own_way, 0.0, 1.2)
	animator.variety = true
	var guard_kinds: Dictionary = {}
	for _i: int in 40:
		animator._overlay.stop(0.001)
		await physics_frame
		await physics_frame
		animator.hit_taken()
		guard_kinds[animator.laid_over()] = true
	_check(guard_kinds.has(&"hit_guard") and guard_kinds.has(&"hit_guard_b") and guard_kinds.size() == 2,
		"light hits in the stance pick both light guard flinches and nothing else (%s)" % [guard_kinds.keys()])
	animator.variety = false
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 1.0)
	animator.died()
	animator.hit_taken(true)
	await physics_frame
	_check(animator.laid_over() == &"", "dead, he does not flinch (%s)" % animator.laid_over())
	animator.revived()
	await _move(body, own_way, 0.0, 0.5)

	# A bow shot: laid over the stand, the bow arm out in front and the string hand drawn
	# back by the head at the release, which the notes time; dead or casting, none.
	_check(str(clips.get("shoot", {}).get("over", "")) == "idle"
		and absf(float(clips.get("shoot", {}).get("strike_at", 0.0)) - animator.shot_release()) < 0.001
		and animator.shot_release() > 0.2 and animator.shot_release() < 0.6,
		"the notes list a bow shot laid over the stand, let go %.2f s in" % animator.shot_release())
	await _move(body, own_way, 0.0, 1.0)
	var chest_at: Vector3 = _bone(skel, CHEST)
	animator.shoot()
	await _move(body, own_way, 0.0, animator.shot_release())
	var bow_hand: Vector3 = _bone(skel, "DEF-hand.L") - _bone(skel, CHEST)
	var string_hand: Vector3 = _bone(skel, "DEF-hand.R") - _bone(skel, CHEST)
	var ahead_dir: Vector3 = -body.global_basis.z
	_check(animator.laid_over() == &"shoot" and animator.current_clip() == &"shoot_stance" and animator.in_combat(),
		"told to shoot standing, he takes up the combat stance and his legs turn under the shot (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	var hips_z: Vector3 = (skel.global_transform.basis * skel.get_bone_global_pose(skel.find_bone("DEF-spine")).basis).z.normalized()
	var hips_turned: float = rad_to_deg(acos(clampf(Vector2(hips_z.x, hips_z.z).normalized().dot(Vector2(ahead_dir.x, ahead_dir.z).normalized()), -1.0, 1.0)))
	_check(hips_turned >= 45.0, "aiming, his hips are turned sideways at least 45 degrees (%.1f)" % hips_turned)
	_check(bow_hand.dot(ahead_dir) > 0.15 and bow_hand.y > 0.0,
		"at the release the bow hand is out in front at shoulder height (%.2f m ahead, %.2f m up)" % [bow_hand.dot(ahead_dir), bow_hand.y])
	_check(string_hand.y > 0.08 and string_hand.dot(ahead_dir) < bow_hand.dot(ahead_dir) - 0.15,
		"and the string hand drawn back by the head (%.2f m up, %.2f m behind the bow hand)" % [string_hand.y, bow_hand.dot(ahead_dir) - string_hand.dot(ahead_dir)])
	var head_at_release: float = (_bone(skel, HEAD) - _bone(skel, CHEST)).dot(ahead_dir)
	_check(string_hand.dot(ahead_dir) > head_at_release - 0.04,
		"drawn straight back from the bow to beside his ear, not round behind his head (%.2f m from where his head sits on his neck)" % (string_hand.dot(ahead_dir) - head_at_release))
	await _move(body, own_way, 0.0, 2.0 / 60.0)
	var snapped: Vector3 = _bone(skel, "DEF-hand.R") - _bone(skel, CHEST)
	_check(string_hand.dot(ahead_dir) - snapped.dot(ahead_dir) > 0.03,
		"let go, the string hand snaps back (%.2f m in a thirtieth of a second)" % (string_hand.dot(ahead_dir) - snapped.dot(ahead_dir)))
	await _move(body, own_way, 0.0, 0.12)
	var let_go: Vector3 = _bone(skel, "DEF-hand.R") - _bone(skel, CHEST)
	_check(let_go.dot(ahead_dir) > head_at_release - 0.1,
		"and stays beside his head as it drops (%.2f m from where his head sits on his neck)" % (let_go.dot(ahead_dir) - head_at_release))
	await _move(body, own_way, 0.0, 1.0)
	_check(animator.laid_over() == &"", "the shot over, nothing is laid over him (%s)" % animator.laid_over())
	# In the combat stance he turns sideways to shoot, the hips and feet too; on the move
	# only the upper body turns.
	animator.set_combat(true)
	await _move(body, own_way, 0.0, 1.0)
	animator.shoot()
	await physics_frame
	_check(animator.current_clip() == &"shoot_stance" and animator.laid_over() == &"shoot",
		"in the combat stance, the legs turn sideways under the shot (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	await _move(body, own_way, 0.0, 1.2)
	_check(animator.current_clip() == &"combat", "and he turns back into the stance (%s)" % animator.current_clip())
	await _move(body, own_way, 4.0, 0.6)
	animator.shoot()
	await physics_frame
	_check(animator.current_clip() != &"shoot_stance" and animator.laid_over() == &"shoot",
		"on the move the legs keep running (%s under %s)" % [animator.current_clip(), animator.laid_over()])
	await _move(body, own_way, 0.0, 1.5)
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 1.0)
	animator.cast_begun()
	await physics_frame
	animator.shoot()
	await physics_frame
	_check(animator.laid_over() == &"cast", "hands that are casting do not shoot (%s)" % animator.laid_over())
	animator.cast_broken()
	await _move(body, own_way, 0.0, 1.0)
	animator.shot_seen()
	await physics_frame
	_check(animator.laid_over() == &"shoot" and animator.in_combat(), "another player seen to shoot shoots, and takes the stance")
	await _move(body, own_way, 0.0, 1.0)
	animator.died()
	animator.shoot()
	await physics_frame
	_check(animator.laid_over() == &"", "dead, he does not shoot (%s)" % animator.laid_over())
	animator.revived()
	await _move(body, own_way, 0.0, 0.5)

	# ---- riding ----
	# Astride a mount: the notes name the ride still and carried along, and the saddle (its
	# top under his soles, its width); told he rides, he sits down onto it, his hips well down
	# and his feet hanging below the ground he stood on (the mount is drawn under him), leans
	# in when carried, and plays nothing on foot; swings and shots are laid over the ride.
	animator.set_combat(false)
	await _move(body, own_way, 0.0, 7.0)
	_check(clips.has("ride") and clips.has("ride_move") and bool(clips["ride"]["loop"]) and bool(clips["ride_move"]["loop"])
		and float(notes.get_meta("ride_seat", 1.0)) < 0.0 and float(notes.get_meta("ride_width", 0.0)) > 0.3
		and animator.draws_pose("riding"),
		"the notes list the ride, still and carried along, and the saddle (%.2f m under his soles, %.2f m wide)" % [
			float(notes.get_meta("ride_seat", 0.0)), float(notes.get_meta("ride_width", 0.0))])
	var hips_standing: float = _bone(skel, "DEF-spine").y - body.global_position.y
	animator.set_riding(true)
	await _move(body, own_way, 0.0, 0.8)
	var hips_riding: float = _bone(skel, "DEF-spine").y - body.global_position.y
	var feet_riding: float = maxf(_bone(skel, "DEF-foot.L").y, _bone(skel, "DEF-foot.R").y) - body.global_position.y
	_check(animator.is_riding() and animator.current_clip() == &"ride",
		"told he rides, he sits astride (%s)" % animator.current_clip())
	_check(hips_standing - hips_riding > 0.3 and feet_riding < 0.0,
		"his hips down onto the saddle (%.2f m lower than standing) and his feet hanging below the ground he stood on (ankles %.2f m)" % [
			hips_standing - hips_riding, feet_riding])
	await _move(body, own_way, 8.0, 0.8)
	_check(animator.current_clip() == &"ride_move", "carried along, he leans in (%s)" % animator.current_clip())
	await _move(body, own_way, 0.0, 0.8)
	_check(animator.current_clip() == &"ride", "stopped, he sits still again (%s)" % animator.current_clip())
	animator.set_seated(true)
	var waited: float = animator.wind_up()
	animator.jumped()
	await physics_frame
	_check(animator.current_clip() == &"ride" and not animator.is_seated() and waited == 0.0,
		"riding, nothing on foot plays: told to sit or jump, he rides on (%s)" % animator.current_clip())
	animator.swing()
	await physics_frame
	_check(animator.laid_over() == &"swing_r" and animator.current_clip() == &"ride",
		"a swing is laid over the ride (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	await _move(body, own_way, 0.0, 1.0)
	animator.shoot()
	await physics_frame
	_check(animator.laid_over() == &"shoot" and animator.current_clip() == &"ride",
		"and so is a bow shot, the legs staying astride (%s over %s)" % [animator.laid_over(), animator.current_clip()])
	await _move(body, own_way, 0.0, 1.2)
	animator.set_riding(false)
	await _move(body, own_way, 0.0, 0.6)
	_check(not animator.is_riding() and [&"idle", &"combat"].has(animator.current_clip()),
		"off the mount, he stands (%s)" % animator.current_clip())
	animator.set_riding(true)
	await _move(body, own_way, 0.0, 0.5)
	animator.died()
	await physics_frame
	_check(animator.is_dead() and not animator.is_riding() and _dying(animator.current_clip()),
		"killed riding, he falls and the ride is over (%s)" % animator.current_clip())
	animator.revived()
	await _move(body, own_way, 0.0, 0.5)

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
