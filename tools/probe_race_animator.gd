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
# further than the head, or jumps as one of those takes over. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_race_animator.gd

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
	var gaits: Array = clips.keys().filter(func(c: String) -> bool: return clips[c].has("ground_speed"))
	gaits.sort()
	_check(gaits == ["run", "walk"], "the walk and the run are the only gaits (the notes list %s)" % [gaits])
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
		if clips[clip].has("from_idle"):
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

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
