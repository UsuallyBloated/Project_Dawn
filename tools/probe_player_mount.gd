extends SceneTree
# Headless probe for the client half of player flight
# (docs/design/player_flight.md): the body flies on a mount only on the
# server's word (`player_mount` for this character) and at the mount's speed,
# with no boost; it climbs no higher than MOUNT_MAX_HEIGHT over its floor;
# held down onto the ground it asks to land and keeps flying until the server
# answers; `stop_flight` asks rather than lands; the server's "" lands it, a
# Teleport ends it, another player's mount is not ours; the mount's model
# rides under the body, has no collider and beats its wings; a RemotePlayer
# draws another player's mount and takes it away.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_player_mount.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const REMOTE_PLAYER_SCENE := "res://scenes/remote_player.tscn"
const ME := 7

var _fails: int = 0
var _clock: float = 0.0
var _last_delta: float = 0.0

func _process(delta: float) -> bool:
	_clock += delta
	_last_delta = delta
	return false

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _colliders_under(n: Node) -> int:
	var count := 1 if n is CollisionObject3D else 0
	for c in n.get_children():
		count += _colliders_under(c)
	return count

func _mount_model_of(n: Node) -> Node:
	for c in n.get_children():
		if c is MountModel and not c.is_queued_for_deletion():
			return c
	return null

func _run() -> void:
	var net = root.get_node("/root/Net")
	net._player_id = ME
	net._move_sequence = 0
	net._state = net.State.CONNECTED_APP
	net.set_is_gm(false)

	# The models on their own.
	for kind in MountModel.KINDS:
		var m := MountModel.build(kind)
		root.add_child(m)
		var wing: Node3D = m._wings[0] if not m._wings.is_empty() else null
		await process_frame
		await process_frame
		var r0: float = wing.rotation.z if wing != null else 0.0
		for i in 10:
			await process_frame
		_check(m.get_child_count() > 4, "the %s model has its parts" % kind)
		_check(_colliders_under(m) == 0, "the %s model has no collider" % kind)
		_check(wing != null and not is_equal_approx(wing.rotation.z, r0), "the %s beats its wings" % kind)
		m.queue_free()
	_check(MountModel.build("dragon").kind == "ornithopter", "an unknown kind draws the ornithopter")

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)

	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player._on_world_position(ME, Vector3(3.0, 0.0, 4.0), Vector3.ZERO, 0.0, 0)
	await process_frame

	# Nothing flies a plain account but the server's word.
	player.start_flight(25.0)
	_check(not player.is_flying, "a plain account cannot take off by itself")
	net.world_player_mount.emit(99, "griffon", 16.0)
	_check(not player.is_flying, "another player's mount is not ours")

	net.world_player_mount.emit(ME, "griffon", 16.0)
	_check(player.is_flying and player.is_mounted() and player.mount_kind == "griffon",
		"the server's word puts this body on the griffon")
	_check(is_equal_approx(player.fly_speed, 16.0), "at the mount's speed (%.1f)" % player.fly_speed)
	_check(_mount_model_of(player) != null, "and the griffon is drawn under it")

	# Up with the boost held: a mount has no boost.
	Input.action_press("fly_boost")
	var y0: float = player.global_position.y
	var flown: float = await _hold("jump", 0.5)
	Input.action_release("fly_boost")
	var eased: float = FlyGlide.advance(Vector3.ZERO, Vector3.UP * 16.0, flown)[0].y
	var climbed: float = player.global_position.y - y0
	_check(absf(climbed - eased) < 0.05,
		"it climbs at the mount's speed, the boost ignored (%.2f m, the ease gives %.2f)" % [climbed, eased])

	# The ceiling: MOUNT_MAX_HEIGHT over the floor (no zone here: the floor is 0).
	await _hold("jump", 9.0)
	_check(player.global_position.y <= player.MOUNT_MAX_HEIGHT + 0.01
			and player.global_position.y > player.MOUNT_MAX_HEIGHT - 1.0,
		"it climbs no higher than %.0f m over its floor (y %.2f)" % [player.MOUNT_MAX_HEIGHT, player.global_position.y])

	# Down onto the ground: it asks to land and keeps flying until told.
	await _hold("fly_down", 9.0)
	_check(player.is_flying and player.global_position.y <= 0.01,
		"held down onto the ground it keeps flying (y %.2f)" % player.global_position.y)
	_check(player._dismount_asked_at > -INF, "and asks the server to land")
	player._dismount_asked_at = -INF
	player.stop_flight()
	_check(player.is_flying and player._dismount_asked_at > -INF, "stop_flight asks, it does not land")

	net.world_player_mount.emit(ME, "", 0.0)
	await process_frame
	_check(not player.is_flying and not player.is_mounted(), "the server's \"\" lands it")
	_check(_mount_model_of(player) == null, "and the model goes")

	net.world_player_mount.emit(ME, "ornithopter", 20.0)
	_check(player.is_flying and player.mount_kind == "ornithopter", "on the ornithopter")
	net._on_teleport(Vector3(20.0, 0.0, 20.0))
	await process_frame
	_check(not player.is_flying and not player.is_mounted() and _mount_model_of(player) == null,
		"a Teleport ends the ride")

	# Another player's mount.
	var rp = load(REMOTE_PLAYER_SCENE).instantiate()
	root.add_child(rp)
	rp.set_mount("griffon")
	_check(_mount_model_of(rp) != null and rp.mount_kind == "griffon", "another player's griffon is drawn")
	rp.set_mount("")
	await process_frame
	_check(_mount_model_of(rp) == null and rp.mount_kind == "", "and taken away when they land")

	print("probe_player_mount: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)

# Hold `action` while the game's own loop runs for at least `secs` of frame
# time (probe_flight_toggle.gd's helper): the frame time the body was given.
func _hold(action: String, secs: float) -> float:
	await process_frame
	Input.action_press(action)
	var from := _clock - _last_delta
	while _clock - _last_delta - from < secs:
		await process_frame
	Input.action_release(action)
	return _clock - _last_delta - from
