extends SceneTree
# Headless probe for the client half of the pose relay (docs/design/pose_relay.md):
# Net's world_player_pose reaches the remote body through RemotePlayerManager;
# each pose is drawn on the capsule with the feet on the ground (PoseCapsule,
# decision 5); an unknown pose draws as standing; a dead body keeps the pose
# and draws it again on the respawn; a hop rides on top of a pose; the
# player's own body draws its own sit, crouch, swim and flight. Exits 1 on any
# miss. Run:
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

	# A hop on a seated body rides on top of the seat and comes back down to it.
	net.world_player_pose.emit(PEER_ID, "sitting")
	# Timed by the clock, not by frames: headless frames run far faster than
	# real time, and the hop runs on frame deltas (0.7 s in the air).
	rp.play_jump()
	var top := 0.0
	var until := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < until:
		await process_frame
		top = maxf(top, visual.position.y)
	_check(top > PoseCapsule.SIT_SCALE + 0.2 and absf(visual.scale.y - PoseCapsule.SIT_SCALE) < EPS,
		"a hop lifts the seated body and keeps it seated (top %.2f)" % top)
	_check(absf(visual.position.y - PoseCapsule.SIT_SCALE) < EPS, "and lands back on the seat")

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
