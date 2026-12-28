extends SceneTree
# Headless probe for the client half of the pose relay (docs/design/pose_relay.md):
# Net's world_player_pose reaches the remote body through RemotePlayerManager;
# each pose is drawn on the capsule with the feet on the ground (PoseCapsule,
# decision 5); an unknown pose draws as standing; a dead body keeps the pose
# and draws it again on the respawn; a jump cue draws no hop of its own; the
# player's own body draws its own sit, crouch, swim and flight. A race model with
# clips of its own (the Gnome) plays the seat, the crouch and lying (a feign death) with them,
# the capsule left standing, and its jump starts when the body rises after a cue
# and ends when it is down. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_pose_relay.gd

const REMOTE_SCENE := "res://scenes/remote_player.tscn"
const PLAYER_SCENE := "res://scenes/player.tscn"
const PEER_ID := 777
const EPS := 0.01

var _fails: int = 0

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	await _probe_remote()
	await _probe_own()
	await _probe_remote_gnome()
	await _probe_own_gnome()
	print("\n%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)

# The feet of an upright visual in the body's space: the capsule's centre less
# its half height (1 m standing) as squashed.
func _feet_y(visual: Node3D) -> float:
	return visual.position.y - visual.scale.y

func _probe_remote() -> void:
	var rp: CharacterBody3D = load(REMOTE_SCENE).instantiate()
	rp.char_id = PEER_ID
	rp.player_name = "Posa"
	rp.race = "Human"
	root.add_child(rp)
	await process_frame
	var mgr: Node = root.get_node("/root/RemotePlayerManager")
	mgr._by_id[PEER_ID] = rp
	var visual: Node3D = rp.get_node("Visual")
	var net: Node = root.get_node("/root/Net")
	_check(net.has_signal("world_player_pose"), "Net has world_player_pose")

	# Each pose, through Net's signal and the manager, as the wire layer emits it.
	net.world_player_pose.emit(PEER_ID, "sitting")
	_check(rp.pose == "sitting", "the manager hands the pose to the body")
	_check(absf(visual.scale.y - PoseCapsule.SIT_SCALE) < EPS and absf(_feet_y(visual)) < EPS,
		"sitting: squashed, feet on the ground (y=%.2f)" % visual.position.y)
	net.world_player_pose.emit(PEER_ID, "crouching")
	_check(absf(visual.scale.y - PoseCapsule.CROUCH_SCALE) < EPS and visual.rotation.x < 0.0
		and absf(visual.position.y - PoseCapsule.CROUCH_SCALE) < EPS,
		"crouching: half height, leaning forward")
	_check(PoseCapsule.SIT_SCALE < PoseCapsule.CROUCH_SCALE, "a seated body is lower than a crouched one")
	net.world_player_pose.emit(PEER_ID, "lying")
	_check(absf(visual.rotation.x - PI * 0.5) < EPS and absf(visual.position.y - PoseCapsule.LIE_Y) < EPS
		and absf(visual.scale.y - 1.0) < EPS, "lying: flat on the ground")
	net.world_player_pose.emit(PEER_ID, "swimming")
	_check(absf(visual.rotation.x + PI * 0.5) < EPS and absf(visual.position.y - PoseCapsule.SWIM_Y) < EPS,
		"swimming: face down, the back just under the surface")
	net.world_player_pose.emit(PEER_ID, "flying")
	_check(absf(visual.rotation.x) < EPS and absf(visual.position.y - 1.0) < EPS, "flying: upright")
	net.world_player_pose.emit(PEER_ID, "dancing")
	_check(rp.pose == "standing" and absf(visual.scale.y - 1.0) < EPS, "an unknown pose draws as standing")

	# Our own id is never a peer's: the manager ignores it.
	var own_before: String = rp.pose
	net.world_player_pose.emit(net.get_player_id(), "sitting")
	_check(rp.pose == own_before, "a pose for our own id touches no peer")

	# A jump cue lifts nothing: the server simulates the jump and its arc
	# reaches the body in its Positions (docs/design/standing_on_scenery.md),
	# so a hop drawn on top would be a second jump. The seated body stays seated.
	net.world_player_pose.emit(PEER_ID, "sitting")
	rp.play_jump()
	var top := 0.0
	for _i in 30:
		await process_frame
		top = maxf(top, visual.position.y)
	_check(absf(top - PoseCapsule.SIT_SCALE) < EPS and absf(visual.scale.y - PoseCapsule.SIT_SCALE) < EPS,
		"a jump cue draws no hop of its own (top %.2f)" % top)

	# Dead: the corpse falls as a standing body; a pose told meanwhile is kept
	# and drawn when the body stands up again.
	rp.apply_death()
	_check(absf(visual.scale.y - 1.0) < EPS, "a dead body is drawn standing (it falls whole)")
	net.world_player_pose.emit(PEER_ID, "crouching")
	_check(absf(visual.scale.y - 1.0) < EPS, "a dead body ignores a pose")
	rp.apply_health_update(50.0, 100.0)
	_check(absf(visual.scale.y - PoseCapsule.CROUCH_SCALE) < EPS, "and draws the kept pose on the respawn")

	mgr._by_id.erase(PEER_ID)
	rp.queue_free()
	await process_frame

func _probe_own() -> void:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	await process_frame
	var visual: Node3D = player.get_node("Visual")
	_check(player.own_pose() == "standing" and absf(visual.scale.y - 1.0) < EPS, "own body: standing")
	player.sit()
	await process_frame
	_check(player.own_pose() == "sitting" and absf(visual.scale.y - PoseCapsule.SIT_SCALE) < EPS,
		"own body: seated on its capsule")
	player.stand()
	player._enter_state(player.PlayerState.CROUCHING)
	await process_frame
	_check(player.own_pose() == "crouching" and absf(visual.scale.y - PoseCapsule.CROUCH_SCALE) < EPS,
		"own body: crouched")
	# No water here, so the body's own physics step would put is_swimming back
	# to false before a frame is drawn: draw at once.
	player.is_swimming = true
	player._draw_own_pose()
	_check(player.own_pose() == "swimming" and absf(visual.rotation.x + PI * 0.5) < EPS,
		"own body: swimming goes over the crouch")
	player.is_swimming = false
	player.is_flying = true
	await process_frame
	_check(player.own_pose() == "flying", "own body: flying")
	player.is_flying = false
	player.stand()
	await process_frame
	_check(player.own_pose() == "standing" and absf(visual.scale.y - 1.0) < EPS
		and absf(visual.rotation.x) < EPS, "own body: standing again")
	player.queue_free()
	await process_frame

# A peer whose race has clips of its own: the seat, the crouch, lying and swimming are
# the model's, flight is still drawn on the capsule; the jump clip follows the body's arc.
func _probe_remote_gnome() -> void:
	var rp: CharacterBody3D = load(REMOTE_SCENE).instantiate()
	rp.char_id = PEER_ID
	rp.player_name = "Gnomea"
	rp.race = "Gnome"
	root.add_child(rp)
	await process_frame
	var mgr: Node = root.get_node("/root/RemotePlayerManager")
	mgr._by_id[PEER_ID] = rp
	var net: Node = root.get_node("/root/Net")
	var visual: Node3D = rp.get_node("Visual")
	var anim: RaceAnimator = rp._race_anim
	_check(anim != null and anim.draws_pose("sitting") and anim.draws_pose("lying")
		and anim.draws_pose("crouching") and anim.draws_pose("swimming") and not anim.draws_pose("flying"),
		"gnome: the model has clips for the seat, the crouch, lying and a swim, none for flight")
	# Told just after the body is made: one who was already sitting, drawn seated at once.
	net.world_player_pose.emit(PEER_ID, "sitting")
	_check(anim.is_seated() and anim.current_clip() != RaceAnimator.CLIP_SIT_DOWN
		and absf(visual.scale.y - 1.0) < EPS,
		"gnome: a seat told on arrival is sat in at once, the capsule unsquashed (%s)" % anim.current_clip())
	net.world_player_pose.emit(PEER_ID, "standing")
	_check(not anim.is_seated(), "gnome: and stands when told")
	await create_timer(float(rp.SEAT_AT_ONCE_MS) / 1000.0 + 0.1).timeout
	net.world_player_pose.emit(PEER_ID, "sitting")
	_check(anim.is_seated() and anim.current_clip() == RaceAnimator.CLIP_SIT_DOWN,
		"gnome: a seat told later sits down (%s)" % anim.current_clip())
	net.world_player_pose.emit(PEER_ID, "crouching")
	_check(not anim.is_seated() and anim.is_crouched() and absf(visual.scale.y - 1.0) < EPS,
		"gnome: a crouch gets up from the seat into the model's crouch, the capsule unsquashed")
	net.world_player_pose.emit(PEER_ID, "swimming")
	_check(not anim.is_crouched() and anim.is_swimming() and absf(visual.rotation.x) < EPS
		and absf(visual.scale.y - 1.0) < EPS,
		"gnome: a swim leaves the crouch for the model's swim, the capsule upright and unsquashed")
	net.world_player_pose.emit(PEER_ID, "flying")
	_check(not anim.is_swimming() and absf(visual.rotation.x) < EPS,
		"gnome: flight (no clips) leaves the swim and is drawn on the capsule")
	net.world_player_pose.emit(PEER_ID, "lying")
	_check(anim.is_dead() and absf(visual.scale.y - 1.0) < EPS and absf(visual.rotation.x) < EPS,
		"gnome: lying (a feign death) plays the model's death, the capsule upright")
	net.world_player_pose.emit(PEER_ID, "standing")
	_check(not anim.is_dead(), "gnome: and the model stands up when he does")

	# A body that rises with no cue (a step up, a slope) does not jump.
	await _lift(rp, 0.1, 6)
	_check(not anim._airborne, "gnome: a rise with no jump cue plays no jump")
	await _lift(rp, 0.0, 2)      # at rest before the cue (a lift's last step is read on the next tick)
	# The cue, then the arc as the Positions bring it, a moment later.
	rp.play_jump()
	await _lift(rp, 0.0, 3)
	_check(not anim._airborne, "gnome: the cue alone starts nothing until the body rises")
	await _lift(rp, 0.1, 4)
	_check(anim._airborne, "gnome: the jump starts as the body rises after the cue")
	await _lift(rp, -0.1, 8)
	_check(anim._airborne, "gnome: still in the air coming down")
	await _lift(rp, 0.0, 3)
	_check(not anim._airborne, "gnome: down when the body stops falling")

	mgr._by_id.erase(PEER_ID)
	rp.queue_free()
	await process_frame

# Moves a body `step` metres up every physics tick for `ticks` ticks, as its
# interpolated Positions would (no snapshots: the cold start leaves it where it is put).
func _lift(body: Node3D, step: float, ticks: int) -> void:
	for _i in ticks:
		await physics_frame
		body.global_position.y += step

# Our own Gnome: the seat and the crouch are the model's (the animator is told
# them by the body's states), so the capsule is not squashed under them.
func _probe_own_gnome() -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	var race_was: String = stats.race
	stats.race = "Gnome"
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	await process_frame
	var visual: Node3D = player.get_node("Visual")
	player.sit()
	await process_frame
	_check(player.own_pose() == "sitting" and absf(visual.scale.y - 1.0) < EPS
		and player._race_anim != null and player._race_anim.is_seated(),
		"own gnome: seated by the model, the capsule unsquashed")
	player.stand()
	player._enter_state(player.PlayerState.CROUCHING)
	await process_frame
	_check(absf(visual.scale.y - 1.0) < EPS and player._race_anim.is_crouched(),
		"own gnome: crouched by the model, the capsule unsquashed")
	# swimming is the model's too (no water here, so the state is set by hand and drawn at
	# once, as above: the body's own physics step would take it back out)
	player.is_swimming = true
	player._race_anim.set_swimming(true)
	player._draw_own_pose()
	_check(player.own_pose() == "swimming" and absf(visual.rotation.x) < EPS
		and absf(visual.scale.y - 1.0) < EPS and player._race_anim.is_swimming(),
		"own gnome: swimming by the model, the capsule upright")
	player.is_swimming = false
	player._race_anim.set_swimming(false)
	player.is_flying = true
	await process_frame
	_check(absf(visual.rotation.x) < EPS and absf(visual.scale.y - 1.0) < EPS,
		"own gnome: flight (no clips) is drawn on the capsule")
	player.is_flying = false
	player.stand()
	player.queue_free()
	await process_frame
	stats.race = race_was
