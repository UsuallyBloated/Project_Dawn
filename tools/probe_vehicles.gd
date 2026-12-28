extends SceneTree
# Headless probe for the client half of vehicles (docs/design/vehicles.md):
# things with seats that carry players, in the air and on the water. It plays the
# server's messages into the client and looks at what the client makes of
# them:
#
#   - each kind's model has its parts, no collider and something that moves;
#     the rowboat's and the airship's lie inside their hulls, between the
#     hull's base and its top; the rowboat leaves room for a rider in every
#     seat, its oars pull only while it is under way, squared back through the
#     water and flat forward through the air, and its lantern is lit at night;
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
#   - a despawn takes the vehicle and everyone's seat on it away;
#   - a boat's helm rows it flat on the water at the kind's speed (the climb
#     and dive keys do nothing, and it asks nobody off), its Moves are flat,
#     the shallows hold it where the water is too thin for its draft, a
#     river carries it with nobody rowing and its Moves then ask for nothing,
#     the head of a rapid holds it, and a server that takes the same steps
#     never has to correct it.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_vehicles.gd

# A clock whose night is set by hand.
class FixedClock extends Node:
	var night := 0.0

	func night_factor() -> float:
		return night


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

func _meshes_under(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes_under(c))
	return out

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
		var mover: Node3D = null
		if not m._wings.is_empty():
			mover = m._wings[0]
		elif m._rotor != null:
			mover = m._rotor
		elif m._rowboat != null:
			# A boat's oars pull while it is under way.
			mover = m._rowboat.oars[0]
			m.way = 1.0
		elif m._airship != null:
			mover = m._airship._screws[0]
		var r0: Vector3 = mover.rotation if mover != null else Vector3.ZERO
		await _frames(10)
		var parts := _meshes_under(m).size()
		_check(parts > 6, "the %s model has its parts (%d)" % [kind, parts])
		_check(_colliders_under(m) == 0, "the %s model has no collider" % kind)
		_check(mover != null and not mover.rotation.is_equal_approx(r0),
			"the %s moves (its wings, its rotor, its oars or its screws)" % kind)
		m.queue_free()
	_check(VehicleModel.build("zeppelin").kind == "ornithopter", "an unknown kind draws the ornithopter")

	# The airship's: every point of it inside its hull's circles, the bag and
	# the bowsprit too, so nothing drawn goes through a wall the hull was held
	# at; and as tall as the kind is taken to be.
	var airship: Dictionary = VehicleDefinitions.kind("airship")
	var ship_model := VehicleModel.build("airship")
	root.add_child(ship_model)
	await _frames(2)
	var out := -INF
	var out_at := Vector3.ZERO
	var low_y := INF
	var high_y := -INF
	var points := 0
	for mi: MeshInstance3D in _meshes_under(ship_model):
		var place: Transform3D = ship_model.global_transform.affine_inverse() * mi.global_transform
		for p: Vector3 in mi.mesh.get_faces():
			var at := place * p
			points += 1
			low_y = minf(low_y, at.y)
			high_y = maxf(high_y, at.y)
			var gap := INF
			for c in airship["hull"]:
				gap = minf(gap, Vector2(at.x - float(c[0]), at.z - float(c[1])).length() - float(c[2]))
			if gap > out:
				out = gap
				out_at = at
	_check(points > 3000 and out <= 0.001, "the airship's model lies inside its hull (%d points, the furthest out %.2f m within, at %s)"
		% [points, -out, out_at])
	_check(low_y >= -0.001 and high_y <= float(airship["top"]) + 0.001 and high_y > float(airship["top"]) - 0.6,
		"stands on its hull's base and under its top (%.2f to %.2f of %.2f)" % [low_y, high_y, float(airship["top"])])
	ship_model.queue_free()

	# The rowboat's model: inside its kind's hull, between the hull's base
	# and its top (the oars reach out over the water, as oars do).
	var rowboat: Dictionary = VehicleDefinitions.kind("rowboat")
	var draft := float(rowboat["draft"])
	var boat_model := VehicleModel.build("rowboat")
	root.add_child(boat_model)
	await _frames(2)
	var boat: RowboatModel = boat_model._rowboat
	boat_model.set_process(false)
	boat.set_process(false)
	var reach_x := 0.0
	var reach_z := 0.0
	for c in rowboat["hull"]:
		reach_x = maxf(reach_x, absf(float(c[0])) + float(c[2]))
		reach_z = maxf(reach_z, absf(float(c[1])) + float(c[2]))
	var hull_box := _box_of(boat_model, boat.oars)
	_check(hull_box.position.y >= -0.001 and hull_box.end.y <= float(rowboat["top"]) + 0.001,
		"the rowboat's model stands on its hull's base and under its top (%.2f to %.2f of %.2f)"
			% [hull_box.position.y, hull_box.end.y, float(rowboat["top"])])
	_check(hull_box.position.x >= -reach_x - 0.001 and hull_box.end.x <= reach_x + 0.001
			and hull_box.position.z >= -reach_z - 0.001 and hull_box.end.z <= reach_z + 0.001,
		"and lies inside its hull's reach (x %.2f to %.2f of %.1f, z %.2f to %.2f of %.1f)"
			% [hull_box.position.x, hull_box.end.x, reach_x, hull_box.position.z, hull_box.end.z, reach_z])
	_check(hull_box.end.y > float(rowboat["top"]) - 0.15 and hull_box.size.z > reach_z * 1.8,
		"as tall and as long as the kind is taken to be (%.2f m tall, %.2f m long)" % [hull_box.end.y, hull_box.size.z])
	var floor_y := float(rowboat["seats"][0][1])
	_check(floor_y > draft, "its riders' feet are over the water (%.2f over a draft of %.2f)" % [floor_y, draft])
	# Room for a rider in every seat, the boards under their feet; as the boat
	# is moored, a pair of oars would lie through two and one would stand in the
	# bailer.
	var timbers: MeshInstance3D = boat.get_node("Hull")
	var stowed: MeshInstance3D = timbers.get_node("Bailer")
	var planks: PackedVector3Array = timbers.transform * timbers.mesh.get_faces()
	planks.append_array(timbers.transform * stowed.transform * stowed.mesh.get_faces())
	var moored: PackedVector3Array = timbers.transform * PieceModels.mesh(RowboatModel.BOAT).get_faces()
	_check(planks.size() == moored.size() - 3 * 80, "the boat is all there but its shipped oars (%d triangles of %d)"
		% [planks.size() / 3, moored.size() / 3])
	var cramped := 0
	var bare := 0
	var cramped_moored := 0
	for s in rowboat["seats"]:
		var feet := Vector3(float(s[0]), float(s[1]), float(s[2]))
		cramped += int(_in_the_way(planks, feet, 0.2, 0.1, 0.8))
		cramped_moored += int(_in_the_way(moored, feet, 0.2, 0.1, 0.8))
		bare += int(not _in_the_way(planks, feet, 0.05, -0.05, 0.05))
	_check(cramped == 0 and bare == 0 and cramped_moored == 3,
		"nothing of the boat runs through a rider (%d of 6; %d as it is moored) and there are boards under every one (%d without)"
			% [cramped, cramped_moored, bare])
	# The oars: still at rest and on a drift, pulling under way, the blades
	# back through the water and forward through the air, still again after.
	var oar: Node3D = boat.oars[0]
	var blade: Node3D = oar.get_node("Blade")
	var rest: Vector3 = oar.rotation
	boat.way = 0.0
	for i in 60:
		boat.row(1.0 / 60.0)
	_check(oar.rotation.is_equal_approx(rest), "at rest its oars lie still")
	_check(blade.global_position.y > draft + 0.08, "their blades over the water (%.2f m over it)" % (blade.global_position.y - draft))
	boat.way = RowboatModel.OAR_WAY * 0.9
	for i in 60:
		boat.row(1.0 / 60.0)
	_check(oar.rotation.is_equal_approx(rest), "a drift slower than a pull leaves them still")
	boat.way = 1.0
	var wet_aft := 0
	var wet_fore := 0
	var dry_fore := 0
	var dry_aft := 0
	var low := INF
	var last_z: float = blade.global_position.z
	var loom: Node3D = boat._looms[0]
	var flat_pull := 0
	var square_return := 0
	for i in 240:
		boat.row(1.0 / 60.0)
		var at: Vector3 = blade.global_position
		var going := at.z - last_z
		last_z = at.z
		low = minf(low, at.y)
		if i < 60:
			# (Taking up the stroke.)
			continue
		# (The blade's own up: along the water when it is squared to pull.)
		var squared := absf(loom.global_basis.y.normalized().z) > 0.7
		if at.y < draft - 0.03 and not squared:
			flat_pull += 1
		elif at.y > draft + 0.2 and squared:
			square_return += 1
		if at.y < draft - 0.03:
			if going > 0.0:
				wet_aft += 1
			elif going < 0.0:
				wet_fore += 1
		elif at.y > draft + 0.1:
			if going < 0.0:
				dry_fore += 1
			elif going > 0.0:
				dry_aft += 1
	_check(wet_aft > 20 and dry_fore > 20, "under way they pull: back through the water (%d frames), forward through the air (%d)" % [wet_aft, dry_fore])
	_check(wet_fore == 0 and dry_aft <= 12, "and never forward through the water (%d frames; %d back in the air)" % [wet_fore, dry_aft])
	_check(low > 0.0, "a blade never reaches under the hull's base (lowest %.2f m over it)" % low)
	_check(flat_pull == 0 and square_return == 0,
		"the blades are squared to the water and flat to the air (%d frames flat in it, %d squared over it)" % [flat_pull, square_return])
	boat.way = 0.0
	for i in 60:
		boat.row(1.0 / 60.0)
	_check(oar.rotation.is_equal_approx(rest), "the boat at rest again, so are they")
	var clock := FixedClock.new()
	boat._clock = clock
	boat._process(0.0)
	var by_day := boat._lamp.visible
	clock.night = 1.0
	boat._process(0.0)
	_check(not by_day and boat._lamp.visible and boat._lamp.light_energy > 0.5, "its lantern is lit after dark and out by day")
	clock.free()
	boat_model.queue_free()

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
	# (They ride a moment first: a body learns it is aboard on its own frame.)
	await _frames(2)
	for i in 2:
		await physics_frame
	net.world_entity_despawn.emit(vid)
	await _frames(2)
	_check(vehicles.get_vehicle(vid) == null and vehicles.riders_of(vid).is_empty() and not vehicles.is_aboard(PEER),
		"a despawn takes the vehicle away, and nobody is left in a seat of it")
	# Its rider, killed as it ended, lies where the server set them down: a
	# dead body takes no positions, and this one was last drawn in its seat.
	var seat_was: Vector3 = rp.global_position
	var put_down := Vector3(14.0, 0.0, 7.0)
	net.world_entity_died.emit(PEER)
	net.world_position.emit(PEER, put_down, Vector3.ZERO, 0.0, 61)
	for i in 2:
		await physics_frame
	_check(rp.is_dead and not seat_was.is_equal_approx(put_down) and rp.global_position.is_equal_approx(put_down),
		"a rider killed as the vehicle ended lies where the server set them down (%s, from %s)" % [rp.global_position, seat_was])
	net.world_health_update.emit(PEER, 10.0, 10.0)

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

	# ── A boat ──────────────────────────────────────────────────────────────
	# A lake with its surface at 2 m: 3 m deep east of x = 100, shelving up
	# to a dry bank at x = 97. A river's current (0.9 m/s toward +z) runs
	# through it between z = 40 and z = 80, where a rapid begins.
	var lake_level := 2.0
	var flow := 0.9
	var bed := func(x: float, _z: float) -> float:
		return lake_level - clampf(x - 97.0, -0.5, 3.0)
	var surface := func(x: float, _z: float) -> float:
		return lake_level if x > 97.0 else -INF
	var stream := func(_x: float, z: float) -> Vector2:
		return Vector2(0.0, flow) if z >= 40.0 and z < 80.0 else Vector2.ZERO
	var fall := func(_x: float, z: float) -> float:
		return 0.08 if z >= 80.0 and z < 84.0 else 0.0
	var lake := VehicleStep.World.new(bed, surface, null, stream, fall)
	var waterline := lake_level - draft
	var boat_speed := float(rowboat["speed"])
	var bid := base + 5
	net.world_vehicle_spawn.emit(bid, "rowboat", ME, Vector3(110.0, waterline, 0.0), 0.0)
	net.world_player_aboard.emit(ME, bid, 0)
	await _frames(2)
	var b = vehicles.get_vehicle(bid)
	_check(player.is_at_helm() and b != null and b.driven and player._driver != null and player._driver.is_boat(),
		"launched, a boat's owner is at its helm")
	player._vehicle_world = lake
	_check(player.global_position.is_equal_approx(b.seat_world(0))
			and absf(player.global_position.y - (lake_level - draft + floor_y)) < 0.001,
		"in the helm's seat at the stern, feet over the water (y %.2f, the water at %.1f)" % [player.global_position.y, lake_level])
	# Forward: it rows at the kind's speed and stays on the water.
	player.rotation.y = 0.0
	_requests.clear()
	Input.action_press("move_forward")
	_fly(player, 120, 1.0 / 60.0)
	Input.action_release("move_forward")
	var rowed: Vector3 = player._driver.pos - Vector3(110.0, waterline, 0.0)
	var pulled: float = FlyGlide.advance(Vector3.ZERO, Vector3.FORWARD * boat_speed, 2.0)[0].length()
	_check(absf(-rowed.z - pulled) < 0.05 and absf(rowed.x) < 0.001,
		"the keys row it at the kind's speed (%.2f m in 2 s, the ease gives %.2f)" % [-rowed.z, pulled])
	_check(absf(player._driver.pos.y - waterline) < 0.0001, "on the water (y %.3f)" % player._driver.pos.y)
	_check(player._move_dir.y == 0.0 and player._move_dir.length() <= 1.0001 and player._move_dir.length() > 0.5,
		"its Moves are flat and no longer than 1 (%s)" % player._move_dir)
	_fly(player, 90, 1.0 / 60.0)
	# The climb and dive keys are no keys of a boat's.
	var lay: Vector3 = player._driver.pos
	Input.action_press("jump")
	_fly(player, 30, 1.0 / 60.0)
	Input.action_release("jump")
	Input.action_press("fly_down")
	_fly(player, 30, 1.0 / 60.0)
	Input.action_release("fly_down")
	_check(player._driver.pos.is_equal_approx(lay) and player._move_dir == Vector3.ZERO,
		"the climb and dive keys move no boat (%s)" % (player._driver.pos - lay))
	_check(_requests.is_empty() and player.is_aboard(), "and ask nobody off it")
	_check(player._driver.plan(Vector3.UP).length() < 0.001,
		"asked straight up, a boat's helm asks the server for nothing (%s)" % player._driver.plan(Vector3.UP))
	# West into the shallows: held where the water is too thin for its draft.
	player.rotation.y = PI / 2.0
	Input.action_press("move_forward")
	_fly(player, 600, 1.0 / 60.0)
	var thin := INF
	for c in rowboat["hull"]:
		for rim in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var mid := VehicleDefinitions.to_world(player._driver.pos, player._driver.yaw, c[0], c[1])
			var p: Vector2 = mid + rim * float(c[2])
			thin = minf(thin, lake_level - float(bed.call(p.x, p.y)))
	_check(thin >= draft - 0.002 and thin < draft + 0.6,
		"rowed at the bank, the shallows hold it where the water is too thin (%.2f m under its shallowest part, a draft of %.2f)" % [thin, draft])
	_check(absf(player._driver.vel.x) < 0.01, "and the way it had into them is spent (%.3f m/s)" % player._driver.vel.x)
	var aground: Vector3 = player._driver.pos
	_fly(player, 60, 1.0 / 60.0)
	Input.action_release("move_forward")
	_check(player._driver.pos.is_equal_approx(aground), "held there for as long as it is rowed at the bank")
	net.world_entity_despawn.emit(bid)
	await _frames(2)
	_check(not player.is_aboard() and player._driver == null, "the boat gone, nobody is aboard it")

	# In the river: carried with nobody rowing, rowed against it and with
	# it, and held at the head of the rapid; a server taking the same steps
	# never has to correct the helm.
	var rid := base + 6
	net.world_vehicle_spawn.emit(rid, "rowboat", ME, Vector3(110.0, waterline, 50.0), 0.0)
	net.world_player_aboard.emit(ME, rid, 0)
	player.rotation.y = 0.0
	await _frames(2)
	var r = vehicles.get_vehicle(rid)
	player._vehicle_world = lake
	# (Those two frames were taken on dry land, where a boat goes nowhere.)
	var river := [Vector3(110.0, waterline, 50.0), 0.0, 0]
	_check(player.is_at_helm() and r != null and player._driver.pos.is_equal_approx(river[0]), "a boat in a river")
	var ticks: int = _row_with_server(player, net, lake, rowboat, rid, river, 120)
	_check(absf(player._driver.pos.z - (50.0 + flow * 2.0)) < 0.02 and absf(player._driver.pos.x - 110.0) < 0.001,
		"the river carries it with nobody rowing (%.2f m in 2 s at %.1f m/s)" % [player._driver.pos.z - 50.0, flow])
	_check(player._move_dir == Vector3.ZERO and ticks > 30, "and its Moves ask for nothing (%d sent)" % ticks)
	_check(absf((river[0] as Vector3).z - player._driver.pos.z) < 0.06,
		"the server's boat is carried as far (%.2f m apart)" % absf((river[0] as Vector3).z - player._driver.pos.z))
	var z0: float = player._driver.pos.z
	Input.action_press("move_forward")
	_row_with_server(player, net, lake, rowboat, rid, river, 120)
	Input.action_release("move_forward")
	_check(absf((z0 - player._driver.pos.z) - (pulled - flow * 2.0)) < 0.05,
		"rowed against the river it makes the pull less the current (%.2f m upstream in 2 s)" % (z0 - player._driver.pos.z))
	_row_with_server(player, net, lake, rowboat, rid, river, 90)
	_check(player._driver.snaps() == 0 and player._driver.corrections() == 0 and player._driver.yaw_corrections == 0,
		"in open water a server that takes the same steps never corrects the helm (%d snaps, %d corrections, %d of the heading)"
			% [player._driver.snaps(), player._driver.corrections(), player._driver.yaw_corrections])
	# With the river, to the rapid: held at its head. The helm's steps are a
	# frame long and the server's a tick, so the two are held up to a tick's
	# pull apart for as long as it is rowed at the rapid.
	player.rotation.y = PI
	Input.action_press("move_forward")
	_row_with_server(player, net, lake, rowboat, rid, river, 720)
	var head: float = 80.0 - player._driver.pos.z
	_check(head >= reach_z - 0.002 and head < reach_z + 0.6,
		"rowed with the river, it is held at the head of the rapid (its middle %.2f m short of it, its hull %.1f m long)" % [head, reach_z * 2.0])
	var a_tick := (boat_speed + flow) * VehicleStep.TICK_SECS
	_check((river[0] as Vector3).distance_to(player._driver.pos) <= a_tick + 0.05,
		"the server holds its boat within a tick's pull of there (%.2f m apart, a tick's pull %.2f)"
			% [(river[0] as Vector3).distance_to(player._driver.pos), a_tick])
	var held_at: Vector3 = player._driver.pos
	_row_with_server(player, net, lake, rowboat, rid, river, 60)
	_check(player._driver.pos.is_equal_approx(held_at), "and it stays there for as long as it is rowed at the rapid")
	# Let go, the river alone carries both up to the rapid's head, where
	# they rest together.
	Input.action_release("move_forward")
	_row_with_server(player, net, lake, rowboat, rid, river, 240)
	head = 80.0 - player._driver.pos.z
	var server_head: float = 80.0 - (river[0] as Vector3).z
	_check(head >= reach_z - 0.002 and head < reach_z + 0.03 and server_head >= reach_z - 0.002 and server_head < reach_z + 0.06,
		"let go, the river carries it no further than the rapid's head (the helm's %.3f m short of it, the server's %.3f)"
			% [head - reach_z, server_head - reach_z])
	_check((river[0] as Vector3).distance_to(player._driver.pos) < 0.06
			and absf(wrapf(float(river[1]) - player._driver.yaw, -PI, PI)) < 0.01 and player._driver.snaps() == 0,
		"where the server has the boat too, and never put it there whole (%.3f m apart, %d snaps)"
			% [(river[0] as Vector3).distance_to(player._driver.pos), player._driver.snaps()])
	net.world_entity_despawn.emit(rid)
	await _frames(2)

	# ── The heading at any frame rate ───────────────────────────────────────
	# A turn held at the helm, against a server ticking on its own clock that
	# takes the last Move on every tick: at 60 frames a second a Move a tick,
	# at 15 and 10 a Move a frame, which the server turns on with for the
	# ticks between (which ticks those are is its clock's: its ticks fall on
	# the frames' edges or half a tick off them). Never corrected, and both
	# end on the facing.
	var rates := [[60.0, 0.0], [15.0, 0.0], [15.0, 0.5], [10.0, 0.0], [10.0, 0.5]]
	for n in rates.size():
		var fps: float = rates[n][0]
		var phase: float = rates[n][1]
		var tid := base + 20 + n
		net.world_vehicle_spawn.emit(tid, "rowboat", ME, Vector3(110.0, waterline, 0.0), 0.0)
		net.world_player_aboard.emit(ME, tid, 0)
		player.rotation.y = 0.0
		await _frames(2)
		player._vehicle_world = lake
		var turning := [Vector3(110.0, waterline, 0.0), 0.0, 0]
		player.rotation.y = 2.5
		_turn_with_a_ticking_server(player, net, lake, rowboat, tid, turning, 1.0 / fps, phase, 2.0)
		_check(player._driver.yaw_corrections == 0 and absf(wrapf(player._driver.yaw - 2.5, -PI, PI)) < 0.001
				and absf(wrapf(float(turning[1]) - 2.5, -PI, PI)) < 0.001,
			"at %d frames a second (the server's ticks %.1f of a tick off the frames') a held turn is never corrected (%d corrections; the helm at %.3f, the server at %.3f)"
				% [int(fps), phase, player._driver.yaw_corrections, player._driver.yaw, float(turning[1])])
		net.world_entity_despawn.emit(tid)
		await _frames(2)

	# Carried by the fastest current a river may have (world/water.rs
	# MAX_CURRENT) with nobody rowing, at 15 and 10 frames a second: the
	# helm's bands are measured by how fast it really goes, the current
	# with the rest, so the two drift on together, never corrected.
	var swift_flow := 1.3
	var swift_stream := func(_x: float, z: float) -> Vector2:
		return Vector2(0.0, swift_flow) if z >= 40.0 and z < 80.0 else Vector2.ZERO
	var swift := VehicleStep.World.new(bed, surface, null, swift_stream, fall)
	var drift_rates := [15.0, 10.0]
	for n in drift_rates.size():
		var fps: float = drift_rates[n]
		var did := base + 30 + n
		net.world_vehicle_spawn.emit(did, "rowboat", ME, Vector3(110.0, waterline, 45.0), 0.0)
		net.world_player_aboard.emit(ME, did, 0)
		player.rotation.y = 0.0
		await _frames(2)
		player._vehicle_world = swift
		var drifting := [Vector3(110.0, waterline, 45.0), 0.0, 0]
		_turn_with_a_ticking_server(player, net, swift, rowboat, did, drifting, 1.0 / fps, 0.0, 1.5)
		var apart: float = (drifting[0] as Vector3).distance_to(player._driver.pos)
		_check(player._driver.corrections() == 0 and player._driver.snaps() == 0 and apart < 0.1
				and player._driver.pos.z > 46.5,
			"at %d frames a second the fastest river carries helm and server on together (%d corrections, %d snaps; %.3f m apart, %.2f m carried)"
				% [int(fps), player._driver.corrections(), player._driver.snaps(), apart, player._driver.pos.z - 45.0])
		net.world_entity_despawn.emit(did)
		await _frames(2)

	# ── A stream gone quiet ─────────────────────────────────────────────────
	# A parked vehicle is told twice a second. Its next place after a quiet
	# stretch (it comes to rest, it sets off) is drawn from where it was a
	# tick ago, not jumped most of the way to in one frame.
	var qid := base + 9
	net.world_vehicle_spawn.emit(qid, "gyrocopter", OWNER, Vector3(50.0, 3.0, 50.0), 0.0)
	await _frames(2)
	var q = vehicles.get_vehicle(qid)
	net.world_vehicle_position.emit(qid, Vector3(50.0, 3.0, 50.0), 0.0, 1, 0)
	await _frames(2)
	for snap in q._snapshots:
		snap["time"] -= 0.5
	net.world_vehicle_position.emit(qid, Vector3(50.0, 0.0, 50.0), 0.0, 2, 0)
	q._process(0.0)
	_check(q.global_position.y > 2.9,
		"after a quiet stretch its next place is not jumped most of the way to (drawn %.2f m up)" % q.global_position.y)
	net.world_entity_despawn.emit(qid)
	await _frames(2)

	# A place lost on the way (the channel is unreliable) is no quiet stretch:
	# the numbers on the two either side of it say it flew on between them, and
	# so does the picture.
	var lid := base + 10
	var frame_clock := [50.0]
	vehicles.clock_source = func() -> float: return frame_clock[0]
	net.world_vehicle_spawn.emit(lid, "gyrocopter", OWNER, Vector3(70.0, 9.0, 70.0), 0.0)
	await _frames(2)
	var lost = vehicles.get_vehicle(lid)
	lost.set_process(false)
	var worst := 0.0
	for frame in 90:
		# Three frames to a server tick; the tenth and the twenty-first are lost.
		if frame % 3 == 0 and frame / 3 not in [10, 21]:
			var n: int = frame / 3
			net.world_vehicle_position.emit(lid, Vector3(70.0 + 0.9 * n, 9.0, 70.0), 0.0, n + 1, 0)
		lost._process(0.0)
		if frame >= 9:
			var due: float = 70.0 + 0.9 * (frame - 6) / 3.0
			worst = maxf(worst, absf(lost.global_position.x - due))
		frame_clock[0] += VehicleStep.TICK_SECS / 3.0
	vehicles.clock_source = Callable()
	_check(worst < 0.35,
		"a place lost on the way leaves no hitch in the picture (%.2f m off at the most)" % worst)
	net.world_entity_despawn.emit(lid)
	await _frames(2)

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

# The box round every mesh under `n`, in `n`'s own frame, leaving out the
# nodes in `skip` and everything under them.
# Whether any of the triangles `tris` (three corners each) comes within `r` of
# the upright line over `feet`, between `low` and `high` over it.
func _in_the_way(tris: PackedVector3Array, feet: Vector3, r: float, low: float, high: float) -> bool:
	var column := AABB(feet + Vector3(-r, low, -r), Vector3(r * 2.0, high - low, r * 2.0))
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		if not AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001).intersects(column):
			continue
		var steps := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.03))
		for i in steps + 1:
			for j in steps + 1 - i:
				var p := a + (b - a) * (float(i) / steps) + (c - a) * (float(j) / steps)
				if p.y > feet.y + low and p.y < feet.y + high and Vector2(p.x - feet.x, p.z - feet.z).length() < r:
					return true
	return false


func _box_of(n: Node3D, skip: Array) -> AABB:
	var box := AABB()
	var first := true
	var back := n.global_transform.affine_inverse()
	var todo: Array = [n]
	while not todo.is_empty():
		var at: Node = todo.pop_back()
		if at in skip:
			continue
		if at is MeshInstance3D:
			var mine: AABB = back * (at as MeshInstance3D).global_transform * (at as MeshInstance3D).get_aabb()
			box = mine if first else box.merge(mine)
			first = false
		for c in at.get_children():
			todo.append(c)
	return box

# The helm for `count` frames of a sixtieth, against a model of the server:
# every Move the body sends is taken by the server's own step (one tick along
# it from where the server has the vehicle, a river carrying a boat besides),
# and the position that gives is told back at once. `server` is the server's
# [position, heading, sequence], kept between calls. The Moves sent.
func _row_with_server(player: Node, net: Node, world: VehicleStep.World, kind: Dictionary,
		vid: int, server: Array, count: int) -> int:
	var sent := 0
	for i in count:
		var before: int = net._move_sequence
		player._aboard_tick(1.0 / 60.0, false)
		if net._move_sequence == before:
			continue
		sent += 1
		var got := VehicleStep.step_tick(world, kind, server[0], server[1], player._move_dir,
			player.rotation.y, VehicleStep.TICK_SECS)
		server[0] = got[0]
		server[1] = got[1]
		server[2] += 1
		net.world_vehicle_position.emit(vid, server[0], server[1], server[2], net._move_sequence)
	return sent

# The helm for `secs` of frames `frame` long against a server on its own
# clock, its ticks `phase` of a tick off the frames': every tick it takes the
# last Move the body sent, a tick along it from where it has the vehicle (as
# it steps a vehicle with no Move yet: nowhere but where a river carries it),
# and tells that position back at once under the Move's sequence (0 before
# the first). A tick inside a frame takes the Move from before the frame; one
# at its very end, the Move the frame sent. `server` is [position, heading,
# sequence].
func _turn_with_a_ticking_server(player: Node, net: Node, world: VehicleStep.World, kind: Dictionary,
		vid: int, server: Array, frame: float, phase: float, secs: float) -> void:
	var clock := 0.0
	var next_tick := VehicleStep.TICK_SECS * (1.0 + phase)
	# Changed in place: a lambda holds the array it was made with.
	var last := [Vector3.ZERO, float(server[1]), 0]
	var tick := func() -> void:
		var got := VehicleStep.step_tick(world, kind, server[0], server[1], last[0], last[1],
			VehicleStep.TICK_SECS)
		server[0] = got[0]
		server[1] = got[1]
		server[2] += 1
		net.world_vehicle_position.emit(vid, server[0], server[1], server[2], last[2])
	while clock < secs:
		var before: int = net._move_sequence
		player._aboard_tick(frame, false)
		clock += frame
		while next_tick < clock - 0.000001:
			tick.call()
			next_tick += VehicleStep.TICK_SECS
		if net._move_sequence != before:
			last.assign([player._move_dir, player.rotation.y, net._move_sequence])
		while next_tick <= clock + 0.000001:
			tick.call()
			next_tick += VehicleStep.TICK_SECS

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
