extends SceneTree
# Headless probe for the race models' animation (2026-12-02). The gnome is the first
# model built with clips (tools/blender/build_gnome_anims.py): this mounts it on a body
# the way player.gd and remote_player.gd do and checks what a player would see go wrong:
# the model sunk or floating, facing backward, a clip missing or not looping, the wrong
# clip for how the body moves (standing, the short-striding jog for slow movement, the
# long-striding run for fast), a gait not keeping pace with the ground, the two gaits
# flickering at one speed or swapping feet as one takes over, a teleport read as a
# sprint. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_race_animator.gd

const RACE := "Gnome"
# How far the soles may sit off the ground, and how near the run's rate must be.
const FOOT_SLACK := 0.01
const RATE_SLACK := 0.05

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

func _run() -> void:
	var cfg: Dictionary = RaceModel.MODELS[RACE]
	var notes: Resource = load(cfg["anim"])
	_check(notes != null, "the model's notes file loads (%s)" % cfg["anim"])
	if notes == null:
		quit(1)
		return
	var clips: Dictionary = notes.get_meta("clips", {})
	var ground_speed: float = float(clips.get("run", {}).get("ground_speed", 0.0))
	var jog_speed: float = float(clips.get("jog", {}).get("ground_speed", 0.0))
	var run_from: float = float(clips.get("run", {}).get("from_speed", 0.0))
	_check(clips.has("idle") and ground_speed > 0.0 and jog_speed > 0.0,
		"the notes list idle, jog and run, and how fast each gait covers ground (%.3f and %.3f m/s)" % [jog_speed, ground_speed])
	_check(run_from > 1.0 and float(clips.get("jog", {}).get("from_speed", -1.0)) == 0.0,
		"the jog is for any movement and the run takes over at a speed of its own (%.1f m/s)" % run_from)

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

	# Slowing: the run is kept a little under its own starting speed, then the jog takes
	# over with the same foot forward.
	await _move(body, Vector3.FORWARD, run_from - 0.15, 0.6)
	_check(animator.current_clip() == &"run", "just under the run's starting speed, a body already running keeps the run")
	var through_run: float = player.current_animation_position / player.current_animation_length
	await _move(body, Vector3.FORWARD, 3.0, 0.02)
	while animator.current_clip() == &"run":
		through_run = player.current_animation_position / player.current_animation_length
		await _move(body, Vector3.FORWARD, 3.0, 0.02)
	var through_jog: float = player.current_animation_position / player.current_animation_length
	var apart: float = absf(fposmod(through_jog - through_run + 0.5, 1.0) - 0.5)
	_check(apart < 0.15, "the jog takes over where the run was in its step (%.2f of a cycle apart)" % apart)
	await _move(body, Vector3.FORWARD, 3.0, 0.5)
	_check(animator.current_clip() == &"jog" and absf(player.speed_scale - 3.0 / jog_speed) <= RATE_SLACK,
		"at 3 m/s the jog plays, at %.2f times its own rate (it plays at %.2f)" % [3.0 / jog_speed, player.speed_scale])
	await _move(body, Vector3.FORWARD, run_from - 0.15, 0.6)
	_check(animator.current_clip() == &"jog", "just under the run's starting speed, a body jogging keeps the jog")

	await _move(body, Vector3.RIGHT, 1.0, 0.6)
	_check(animator.current_clip() == &"jog" and absf(player.speed_scale - RaceAnimator.GAIT_RATE_MIN) <= RATE_SLACK,
		"a crawl jogs, at the slowest rate (%.2f)" % player.speed_scale)

	for i in 40:
		await physics_frame
	_check(animator.current_clip() == &"idle", "stopping returns to idle")

	body.global_position += Vector3(60.0, 0.0, -45.0)
	for i in 6:
		await physics_frame
	_check(animator.current_clip() == &"idle", "a teleport is not read as a sprint")

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
