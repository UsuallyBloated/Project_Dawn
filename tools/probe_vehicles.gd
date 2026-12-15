extends SceneTree
# Headless probe for the client half of vehicles (docs/design/vehicles.md,
# slice 1a): things with seats that carry players. It plays the server's
# messages into the client and looks at what the client makes of them:
#
#   - each kind's model has its parts, no collider and something that moves;
#   - a vehicle_spawn draws a vehicle, with a click box nothing else reads;
#   - nothing boards a vehicle but the server's word (player_aboard), and
#     what the client can see for itself is refused before it is sent (out of
#     reach, nothing near); a right-click through the game's own picking, and
#     /board, ask the server;
#   - a passenger's body is where its seat is, follows the vehicle the server
#     moves (an older position dropped, a keepalive taken only when it says
#     something new), sends Moves with no direction, fights nothing, takes
#     off nowhere, and a stray Position of its own never moves it;
#   - at the helm the keys fly the vehicle at the kind's speed with no boost,
#     the heading follows the body's facing at the kind's turn rate, it climbs
#     no higher than its ceiling over the floor and rests on the floor, its
#     Moves are no longer than 1, and the server's positions correct the
#     prediction; moved to a passenger seat, or to another vehicle's helm,
#     the helm is let go;
#   - a Teleport sets the body down at once, whenever the player_aboard that
#     says so arrives; a one-seat vehicle held down onto the floor asks to get
#     off, once for each time it is held down there, and one with more seats
#     does not; a held key asks at most twice a second; a seat number the
#     kind does not have is never sent;
#   - another player aboard is drawn in their seat, their own Positions
#     ignored until they are on foot again, when the next is taken whole;
#   - a despawn takes the vehicle and everyone's seat on it away.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_vehicles.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
const ME := 7
const PEER := 42
const OWNER := 99

var _fails: int = 0
var _clock: float = 0.0
var _last_delta: float = 0.0
var _requests: Array = []
var _lines: Array[String] = []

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

func _on_request(what: String, vehicle: int, seat: int) -> void:
	_requests.append([what, vehicle, seat])

func _on_line(text: String, _type: int = 0) -> void:
	_lines.append(text)

func _said(text: String) -> bool:
	return text in _lines

func _frames(count: int) -> void:
	for i in count:
		await process_frame

# Step the body's own frame `count` times with a chosen frame time (the helm's
# ease is exact for any), so a long flight costs no wall time.
func _fly(player: Node, count: int, dt: float) -> void:
	for i in count:
		player._aboard_tick(dt, false)

func _run() -> void:
	var net = root.get_node("/root/Net")
	var vehicles = root.get_node("/root/RemoteVehicleManager")
	var players = root.get_node("/root/RemotePlayerManager")
	var combat = root.get_node("/root/Combat")
	var combat_log = root.get_node("/root/CombatLog")
	var targeting = root.get_node("/root/Targeting")
	var chat = combat_log
	net._player_id = ME
	net._move_sequence = 0
	net._state = net.State.CONNECTED_APP
	net.set_is_gm(false)
	net.vehicle_request_sent.connect(_on_request)
	combat_log.line_added.connect(_on_line)
	var base: int = VehicleDefinitions.ID_BASE
	var gyro: Dictionary = VehicleDefinitions.kind("gyrocopter")
	var griffon: Dictionary = VehicleDefinitions.kind("griffon")
	var gyro_speed := float(gyro["speed"])

	# ── The models ──────────────────────────────────────────────────────────
	for kind in VehicleModel.KINDS:
		var m := VehicleModel.build(kind)
		root.add_child(m)
		await _frames(2)
		var mover: Node3D = m._wings[0] if not m._wings.is_empty() else m._rotor
		var r0: Vector3 = mover.rotation if mover != null else Vector3.ZERO
		await _frames(10)
		_check(m._body.get_child_count() > 6, "the %s model has its parts (%d)" % [kind, m._body.get_child_count()])
		_check(_colliders_under(m) == 0, "the %s model has no collider" % kind)
		_check(mover != null and not mover.rotation.is_equal_approx(r0), "the %s moves (its wings or its rotor)" % kind)
		m.queue_free()
	_check(VehicleModel.build("zeppelin").kind == "ornithopter", "an unknown kind draws the ornithopter")

	# ── A world: a floor, the local body ────────────────────────────────────
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	world.add_child(player)
	# No scenery here: the zone's own stands where this floor is.
	player._obstacles = null
	player._on_world_position(ME, Vector3(3.0, 0.0, 4.0), Vector3.ZERO, 0.0, 0)
	# The chat line's commands, as the HUD builds them.
	var commands: Node = load("res://scripts/hud_chat_commands.gd").new()
	world.add_child(commands)
	commands.set_player(player)
	await _frames(2)

	# ── A vehicle comes into view ───────────────────────────────────────────
	var vid := base + 1
	net.world_vehicle_spawn.emit(vid, "gyrocopter", OWNER, Vector3(10.0, 0.0, 4.0), 0.0)
	await process_frame
	var v = vehicles.get_vehicle(vid)
	_check(v != null and v.is_inside_tree(), "a vehicle_spawn draws the vehicle")
	_check(v.global_position.is_equal_approx(Vector3(10.0, 0.0, 4.0)) and v.kind_id == "gyrocopter" and v.owner_id == OWNER,
		"where the server has it, of its kind, its owner known")
	var boxes := 0
	var box: Area3D = null
	for c in v.get_children():
		if c is Area3D:
			boxes += 1
			box = c
	_check(boxes == 1 and _colliders_under(v) == 1, "its only collider is the click box")
	_check(box != null and box.collision_layer == 64 and box.collision_mask == 0 and not box.monitoring,
		"which is on a layer of its own and reads nothing")
	_check((box.collision_layer & ZoneCameraBlockers.LAYER) == 0 and (box.collision_layer & 1) == 0,
		"so no body walks into it and no camera stops at it")

	# ── Out of reach ────────────────────────────────────────────────────────
	_lines.clear()
	chat.chat_submitted.emit("/board")
	_check(_requests.is_empty() and _said("There is nothing in reach to board."),
		"/board with nothing in reach says so and sends nothing")
	vehicles.request_board(v, VehicleDefinitions.ANY_SEAT)
	_check(_requests.is_empty() and _said("You are too far away to board."),
		"a right-click from out of reach says so and sends nothing")
	chat.chat_submitted.emit("/disembark")
	_check(_requests.is_empty() and _said("You are not aboard anything."), "/disembark on foot says so")

	# ── In reach: the request goes, and only the server's word seats ────────
	net._on_teleport(Vector3(8.0, 0.0, 4.0))
	await process_frame
	chat.chat_submitted.emit("/board")
	_check(_requests == [["board", vid, VehicleDefinitions.ANY_SEAT]], "/board in reach asks the server for a seat (%s)" % [_requests])
	_check(not player.is_aboard(), "and the body is on foot until the server answers")
	_requests.clear()
	chat.chat_submitted.emit("/board 2")
	_check(_requests == [["board", vid, 1]], "/board 2 asks for the second seat (%s)" % [_requests])
	_requests.clear()
	chat.chat_submitted.emit("/board helm")
	_check(_requests == [["board", vid, 0]], "/board helm asks for the helm (%s)" % [_requests])
	_requests.clear()
	# A seat the kind does not have is said here and never sent: the wire's
	# seat is one byte, and a number past it used to arrive as "any seat".
	_lines.clear()
	chat.chat_submitted.emit("/board 3")
	_check(_requests.is_empty() and _said("There is no such seat."),
		"/board 3 aboard a two-seat kind says so and sends nothing (%s)" % [_requests])
	_lines.clear()
	chat.chat_submitted.emit("/board 256")
	_check(_requests.is_empty() and _said("There is no such seat."),
		"and so does /board 256 (%s)" % [_requests])
	_requests.clear()
	# A right-click, through the game's own picking: the ray finds the click
	# box and the vehicle is asked for a seat.
	for i in 3:
		await physics_frame
	var cam: Camera3D = player.get_viewport().get_camera_3d()
	var click: Vector2 = cam.unproject_position(v.global_position + Vector3(0.0, 0.3, 0.0))
	_check(targeting.interact_at(click) and _requests == [["board", vid, VehicleDefinitions.ANY_SEAT]],
		"a right-click on the vehicle asks the server for a seat (%s)" % [_requests])
	_requests.clear()
	net.world_player_aboard.emit(PEER, vid, 1)
	_check(not player.is_aboard(), "another player's seat is not ours")
	net.world_player_aboard.emit(PEER, 0, 0)

	# ── A passenger ─────────────────────────────────────────────────────────
	net.world_player_aboard.emit(ME, vid, 1)
	await _frames(2)
	_check(player.is_aboard() and not player.is_at_helm() and player.aboard_seat == 1, "the server's word seats this body (seat 2)")
	var seat1: Vector3 = v.seat_world(1)
	_check(player.global_position.is_equal_approx(seat1) and seat1.is_equal_approx(Vector3(10.0, 0.4, 4.6)),
		"the body is where its seat is (%s)" % player.global_position)
	_check(player.own_pose() == "sitting", "and sits")
	var sent_before: int = net._move_sequence
	await _hold("move_forward", 0.3)
	_check(net._move_sequence > sent_before, "a passenger's Moves flow")
	_check(player._move_dir == Vector3.ZERO, "and carry no direction (%s)" % player._move_dir)
	_check(v.global_position.is_equal_approx(Vector3(10.0, 0.0, 4.0)) and player.global_position.is_equal_approx(seat1),
		"and steer nothing: the keys move neither the vehicle nor the body")
	_check(not v.driven and player._driver == null, "nothing is predicted from a passenger seat")
	_lines.clear()
	_check(combat.refuse_if_untouchable() and combat.refuse_if_untouchable() and _lines == ["You cannot do that while aboard."],
		"a swing, a cast or a skill is refused aboard, the line said once")
	player.sit()
	_check(player.state == player.PlayerState.STANDING and _lines.count("You cannot do that while aboard.") == 2,
		"nobody sits down in a seat")
	_check(combat.is_player_seated_for_camp() and not combat.is_player_seated(), "a seat is a seat to /camp")
	net.set_is_gm(true)
	player.start_flight(25.0)
	_check(not player.is_flying, "a GM does not take to the air out of a seat")
	net.set_is_gm(false)
	_requests.clear()
	vehicles.request_board(v, VehicleDefinitions.ANY_SEAT)
	_check(_requests.is_empty() and _said("You are already aboard."), "a right-click on the vehicle from aboard sends nothing")
	chat.chat_submitted.emit("/seat 1")
	_check(_requests == [["board", vid, 0]], "/seat 1 from aboard asks for the helm (%s)" % [_requests])
	_requests.clear()

	# Someone else flies it: the server's positions move the vehicle, and the
	# body with it.
	var seq := 1
	var at := Vector3(10.0, 0.0, 4.0)
	var next := _clock
	var until := _clock + 0.8
	while _clock < until:
		if _clock >= next:
			at += Vector3(0.5, 0.05, 0.0)
			net.world_vehicle_position.emit(vid, at, 0.3, seq, 0)
			seq += 1
			next += 0.05
		await process_frame
	await _frames(20)
	_check(v.global_position.is_equal_approx(at) and absf(v.rotation.y - 0.3) < 0.001,
		"the vehicle goes where the server's positions take it (%s)" % v.global_position)
	_check(player.global_position.is_equal_approx(v.seat_world(1)), "and its passenger with it")
	_check(absf(wrapf(player.visual.rotation.y + player.rotation.y - 0.3, -PI, PI)) < 0.001,
		"drawn facing the way it heads")
	net.world_position.emit(ME, Vector3(-50.0, 0.0, -50.0), Vector3.ZERO, 0.0, 9999)
	_check(player.global_position.is_equal_approx(v.seat_world(1)),
		"a stray Position of its own does not move a seated body, not for a frame")
	await _frames(2)
	_check(player.global_position.is_equal_approx(v.seat_world(1)), "nor after")

	# A position older than the newest is dropped; a keepalive (the same
	# sequence) is taken only when it says something new, as when a vehicle
	# left by its driver settles onto the floor under it.
	net.world_vehicle_position.emit(vid, Vector3(-99.0, 0.0, -99.0), 0.0, seq - 5, 0)
	_check(v.server_pos.is_equal_approx(at), "an older position is dropped")
	var held: int = v._snapshots.size()
	net.world_vehicle_position.emit(vid, at, 0.3, seq - 1, 0)
	_check(v._snapshots.size() == held and v.server_pos.is_equal_approx(at), "a keepalive that says nothing new is not kept")
	at += Vector3(0.0, -0.2, 0.0)
	net.world_vehicle_position.emit(vid, at, 0.3, seq - 1, 0)
	await _frames(20)
	_check(v.server_pos.is_equal_approx(at) and v.global_position.is_equal_approx(at),
		"a keepalive with a new pose moves the vehicle (%s)" % v.global_position)

	# ── The helm ────────────────────────────────────────────────────────────
	net.world_player_aboard.emit(ME, vid, 0)
	await _frames(2)
	_check(player.is_at_helm() and player._driver != null and v.driven, "moved to the helm, the body drives")
	_check(player.global_position.is_equal_approx(v.seat_world(0)), "from the helm's seat")
	# Forward with the boost held: a vehicle has no boost.
	player.rotation.y = 0.3
	var start: Vector3 = v.global_position
	Input.action_press("fly_boost")
	var flown: float = await _hold("move_forward", 0.5)
	Input.action_release("fly_boost")
	var went: Vector3 = v.global_position - start
	var eased: float = FlyGlide.advance(Vector3.ZERO, Vector3.FORWARD * gyro_speed, flown)[0].length()
	_check(absf(went.length() - eased) < 0.05,
		"the keys fly it at the kind's speed, the boost ignored (%.2f m, the ease gives %.2f)" % [went.length(), eased])
	var ahead := Vector3(-sin(0.3), 0.0, -cos(0.3))
	_check(went.normalized().dot(ahead) > 0.999, "the way the body faces")
	_check(player.global_position.is_equal_approx(v.seat_world(0)), "the driver rides in the helm's seat every frame")
	_check(player._move_dir.length() <= 1.0001 and player._move_dir.length() > 0.5
			and player._move_dir.normalized().dot(ahead) > 0.99,
		"its Moves carry the way it flies, no longer than 1 (%s)" % player._move_dir)
	# Two quick presses of the climb key are no takeoff for a GM at a helm.
	net.set_is_gm(true)
	_lines.clear()
	player.toggle_flight()
	_check(not player.is_flying and _lines.is_empty() and player.is_at_helm(), "a GM's double tap of the jump key at a helm does nothing")
	net.set_is_gm(false)
	_fly(player, 60, 1.0 / 60.0)
	_check(player._driver.vel.length() < 0.5, "let go, it glides to a stop (%.2f m/s)" % player._driver.vel.length())

	# The heading follows the body's facing at the kind's turn rate.
	var yaw0: float = player._driver.yaw
	player.rotation.y = yaw0 + 1.2
	_fly(player, 12, 1.0 / 60.0)
	var turned: float = wrapf(player._driver.yaw - yaw0, -PI, PI)
	_check(absf(turned - float(gyro["turn_rate"]) * 0.2) < 0.01,
		"the heading follows the facing at the kind's turn rate (%.3f rad in 0.2 s)" % turned)
	_fly(player, 60, 1.0 / 60.0)
	_check(absf(wrapf(player._driver.yaw - (yaw0 + 1.2), -PI, PI)) < 0.001, "and comes to rest on it")

	# Up to the ceiling over the floor, down onto the floor.
	Input.action_press("jump")
	_fly(player, 600, 1.0 / 60.0)
	Input.action_release("jump")
	_check(player._driver.pos.y <= VehicleStep.MAX_HEIGHT + 0.001 and player._driver.pos.y > VehicleStep.MAX_HEIGHT - 0.5,
		"it climbs no higher than %.0f m over its floor (y %.2f)" % [VehicleStep.MAX_HEIGHT, player._driver.pos.y])
	_requests.clear()
	Input.action_press("fly_down")
	_fly(player, 600, 1.0 / 60.0)
	Input.action_release("fly_down")
	_check(absf(player._driver.pos.y) < 0.001 and player._driver.vel.y == 0.0, "held down, it rests on the floor (y %.3f)" % player._driver.pos.y)
	_check(player.is_aboard() and _requests.is_empty(), "and a vehicle with two seats stays put: nobody is asked off it")

	# A Move records what the server should make of it; the server's position
	# for that Move corrects the prediction.
	_fly(player, 6, 1.0 / 60.0)
	var recorded: Dictionary = player._driver._recon._predicted
	_check(not recorded.is_empty(), "each Move's pose is remembered for the server's answer")
	var newest := -1
	for k in recorded.keys():
		newest = maxi(newest, k)
	var wrong: Vector3 = recorded[newest][0] + Vector3(0.0, 0.0, -10.0)
	var before: Vector3 = player._driver.pos
	net.world_vehicle_position.emit(vid, wrong, player._driver.yaw, seq, newest)
	seq += 1
	_check((player._driver.pos - before).is_equal_approx(Vector3(0.0, 0.0, -10.0)) and player._driver.snaps() == 1,
		"a position far from the prediction puts the vehicle where the server has it")
	before = player._driver.pos
	_fly(player, 3, 1.0 / 60.0)
	recorded = player._driver._recon._predicted
	newest = -1
	for k in recorded.keys():
		newest = maxi(newest, k)
	net.world_vehicle_position.emit(vid, recorded[newest][0] + Vector3(0.01, 0.0, 0.0), player._driver.yaw, seq, newest)
	seq += 1
	_fly(player, 3, 1.0 / 60.0)
	_check(player._driver.snaps() == 1 and player._driver.corrections() == 0,
		"one that agrees with it changes nothing")

	# Moved to the passenger seat, the helm is let go: the vehicle is the
	# server's to draw again, and the keys fly nothing.
	net.world_player_aboard.emit(ME, vid, 1)
	await _frames(2)
	_check(player.is_aboard() and not player.is_at_helm() and player._driver == null and not v.driven,
		"moved to a passenger seat, the helm is let go")
	var parked: Vector3 = v.global_position
	await _hold("move_forward", 0.2)
	_check(v.global_position.is_equal_approx(parked), "and the keys fly nothing")
	net.world_player_aboard.emit(ME, vid, 0)
	await _frames(2)
	_check(player.is_at_helm() and player._driver != null and v.driven, "back at the helm, it drives again")

	# Getting off: the sit key and the command ask (a held key at most twice
	# a second); the server's Teleport sets the body down at once.
	_requests.clear()
	player._disembark_asked_at = -INF
	player.request_disembark()
	player.request_disembark()
	player.request_disembark()
	_check(_requests == [["disembark", 0, 0]], "asked three times in a moment, the server is asked once (%s)" % [_requests])
	_requests.clear()
	player._disembark_asked_at = -INF
	var key := InputEventKey.new()
	for ev in InputMap.action_get_events("toggle_sit"):
		if ev is InputEventKey:
			key = ev.duplicate()
	key.pressed = true
	player._unhandled_input(key)
	_check(_requests == [["disembark", 0, 0]], "the sit key asks to get off (%s)" % [_requests])
	_check(player.is_aboard(), "and the body stays aboard until the server answers")
	_requests.clear()
	player._disembark_asked_at = -INF
	chat.chat_submitted.emit("/disembark")
	_check(_requests == [["disembark", 0, 0]], "so does /disembark")
	var down := Vector3(player._driver.pos.x, 0.0, player._driver.pos.z)
	net._on_teleport(down)
	_check(not player.is_aboard() and player._driver == null and not v.driven,
		"the server's Teleport sets the body down at once, before any player_aboard")
	_check(player.global_position.is_equal_approx(down) and player.visual.rotation.y == 0.0, "where the server put it")
	net.world_player_aboard.emit(ME, 0, 0)
	await _frames(3)
	_check(not player.is_aboard() and player.global_position.distance_to(down) < 0.3 and player.own_pose() == "standing",
		"and it stands there, on foot")
	var walked_from: Vector3 = player.global_position
	await _hold("move_forward", 0.3)
	_check(player.global_position.distance_to(walked_from) > 0.1, "and walks again")

	# ── Another player aboard ───────────────────────────────────────────────
	net.world_entity_spawn.emit(PEER, "Bob", "Human", "Warrior", 5, Vector3(0.0, 0.0, 0.0), 0.0)
	net.world_position.emit(PEER, Vector3(1.0, 0.0, 1.0), Vector3.ZERO, 0.0, 50)
	for i in 3:
		await physics_frame
	net.world_player_aboard.emit(PEER, vid, 1)
	await _frames(3)
	var rp = players.get_by_id(PEER)
	_check(rp != null and rp.global_position.is_equal_approx(v.seat_world(1)), "another player aboard is drawn in their seat")
	_check(absf(wrapf(rp.rotation.y - v.rotation.y, -PI, PI)) < 0.001, "facing the way the vehicle heads")
	net.world_position.emit(PEER, Vector3(-30.0, 0.0, -30.0), Vector3.ZERO, 0.0, 60)
	await _frames(3)
	_check(rp.global_position.is_equal_approx(v.seat_world(1)), "a Position of theirs does not move them out of it")
	net.world_player_aboard.emit(PEER, 0, 0)
	net.world_position.emit(PEER, Vector3(12.0, 0.0, 9.0), Vector3.ZERO, 0.0, 1)
	for i in 2:
		await physics_frame
	_check(rp.global_position.is_equal_approx(Vector3(12.0, 0.0, 9.0)),
		"on foot again, their next Position is taken whole, whatever its sequence (%s)" % rp.global_position)
	net.world_player_aboard.emit(PEER, vid, 1)
	_check(vehicles.riders_of(vid) == {1: PEER}, "aboard again")

	# ── The vehicle leaves ──────────────────────────────────────────────────
	net.world_entity_despawn.emit(vid)
	await _frames(2)
	_check(vehicles.get_vehicle(vid) == null and vehicles.riders_of(vid).is_empty() and not vehicles.is_aboard(PEER),
		"a despawn takes the vehicle away, and nobody is left in a seat of it")

	# ── A vehicle with one seat is a mount ──────────────────────────────────
	var gid := base + 2
	var spot: Vector3 = player.global_position
	net.world_vehicle_spawn.emit(gid, "griffon", ME, Vector3(spot.x, 0.0, spot.z), 0.0)
	net.world_player_aboard.emit(ME, gid, 0)
	await _frames(2)
	var g = vehicles.get_vehicle(gid)
	_check(player.is_at_helm() and g != null and g.driven, "summoned, its owner is at the helm")
	_check(absf(player.global_position.y - float(griffon["seats"][0][1])) < 0.001,
		"sitting at the seat's height over the ground (y %.2f)" % player.global_position.y)
	Input.action_press("jump")
	_fly(player, 30, 1.0 / 60.0)
	Input.action_release("jump")
	_check(player._driver.pos.y > 2.0, "up (y %.2f)" % player._driver.pos.y)
	_requests.clear()
	player._disembark_asked_at = -INF
	Input.action_press("fly_down")
	_fly(player, 120, 1.0 / 60.0)
	Input.action_release("fly_down")
	_check(absf(player._driver.pos.y) < 0.001 and _requests == [["disembark", 0, 0]],
		"held down onto the floor, its rider asks to get off, once (%s)" % [_requests])
	_check(player.is_aboard(), "and rides until the server answers")
	# Still held down there (the server refused: a roof, a lake): it does not
	# ask again until the key is let go and held down again.
	_requests.clear()
	player._disembark_asked_at = -INF
	Input.action_press("fly_down")
	_fly(player, 30, 1.0 / 60.0)
	_check(_requests.is_empty(), "still held down there, it does not ask again (%s)" % [_requests])
	Input.action_release("fly_down")
	_fly(player, 1, 1.0 / 60.0)
	Input.action_press("fly_down")
	_fly(player, 2, 1.0 / 60.0)
	Input.action_release("fly_down")
	_check(_requests == [["disembark", 0, 0]], "let go and held down again, it asks again (%s)" % [_requests])
	# The server's word puts the body at another vehicle's helm: the first is
	# let go, and what is predicted is the new one.
	var oid := base + 4
	net.world_vehicle_spawn.emit(oid, "ornithopter", ME, Vector3(spot.x + 6.0, 0.0, spot.z), 0.0)
	net.world_player_aboard.emit(ME, oid, 0)
	await _frames(2)
	var o = vehicles.get_vehicle(oid)
	_check(not g.driven and o != null and o.driven and player._driver != null and player._driver.kind["id"] == "ornithopter",
		"seated at another vehicle's helm, the first is let go and the new one is driven")
	_check(o.global_position.is_equal_approx(Vector3(spot.x + 6.0, 0.0, spot.z)) and player.global_position.is_equal_approx(o.seat_world(0)),
		"from where the server has it")
	net.world_entity_despawn.emit(gid)
	net.world_entity_despawn.emit(oid)
	await _frames(2)
	_check(not player.is_aboard() and player._driver == null, "the vehicle gone, nobody is aboard it")

	# ── A kind this build does not know ─────────────────────────────────────
	var zid := base + 3
	net.world_vehicle_spawn.emit(zid, "zeppelin", OWNER, Vector3(40.0, 0.0, 40.0), 0.0)
	net.world_player_aboard.emit(ME, zid, 0)
	await _frames(2)
	var z = vehicles.get_vehicle(zid)
	_check(z != null and z.kind.is_empty() and player.is_aboard() and player._driver == null,
		"a kind this build does not know is drawn and ridden, and not driven")
	_check(player.global_position.is_equal_approx(Vector3(40.0, 0.0, 40.0)), "its rider at its middle")
	net._on_teleport(Vector3(40.0, 0.0, 40.0))
	net.world_entity_despawn.emit(zid)
	await _frames(2)

	net.vehicle_request_sent.disconnect(_on_request)
	combat_log.line_added.disconnect(_on_line)
	net._state = net.State.DISCONNECTED
	net._move_sequence = 0
	net._player_id = -1
	print("")
	print("probe_vehicles: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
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
