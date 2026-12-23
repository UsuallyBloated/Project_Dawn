class_name RemoteVehicle
extends Node3D

# A vehicle as this client draws it (docs/design/vehicles.md): a server entity
# with seats, and for a big one a deck people walk about on. The server
# decides where it is; this node draws it there, and puts everyone aboard it in
# their place each frame (the server sends no Position for anyone aboard: a
# seat is a place on the vehicle, and so is a spot on its deck). So nothing the
# vehicle does moves anybody on it, on any screen.
#
# Two ways its pose is set:
#   - Anyone else's vehicle, and a vehicle the local player only rides, is
#     drawn INTERP_LAG behind the server's VehiclePosition stream, between the
#     two snapshots that straddle the render time (the remote bodies' rule,
#     scripts/remote_entity.gd).
#   - The vehicle the local player drives is drawn where the driver's
#     prediction has it (scripts/vehicle_driver.gd, `set_driven_pose`), so the
#     helm answers the keys at once; the server's positions correct the
#     prediction instead of the picture.
#
# Not a physics body, and nothing here stops anybody: the hull rule and the
# deck's are the server's (scripts/vehicle_step.gd and deck_walk.gd predict
# them). Its colliders are click boxes, Area3Ds on a layer of their own, so a
# right-click on the vehicle boards it (autoloads/targeting.gd) and nothing
# else ever reads them, and, for a kind with walls to walk in behind, what the
# camera stops at (the zone's camera blockers do the same for its buildings).

# Render this far behind the newest snapshot (2 server ticks), and keep this
# many snapshots.
const INTERP_LAG := DeckTrack.LAG
const BUFFER_CAPACITY := 5
# Longer than this since the last position, and no step between them lost, the
# stream has been quiet (`on_position`).
const QUIET := 1.6 * VehicleStep.TICK_SECS
# The click box's physics layer (layer 7): no body, area or camera arm reads
# it; a click's ray reads every layer but the camera blockers'.
const CLICK_LAYER := 64
# The click box covers the lower part of the hull, so a rider sitting on it
# can still be clicked: this far over the lowest seat, within these bounds.
const CLICK_OVER_SEAT := 0.3
const CLICK_MIN_HEIGHT := 0.5
const CLICK_MAX_HEIGHT := 1.2
# A kind with a deck has the hull's box up to the deck and more on it: one
# round each seat (from the bench's foot to over the lap of whoever sits
# there), one from the wheel to whoever stands at the helm, and one at the rail
# by each gangway. Sizes, and where each one's middle is from its place.
const SEAT_BOX := Vector3(0.85, 0.9, 0.8)
const SEAT_BOX_AT := Vector3(0.0, 0.0, 0.0)
const HELM_BOX := Vector3(1.0, 1.4, 1.3)
const HELM_BOX_AT := Vector3(0.0, 0.7, -0.5)
const GANGWAY_BOX := Vector3(0.9, 1.3, 1.3)
const GANGWAY_BOX_AT := Vector3(0.0, 0.65, 0.0)
# What stands this tall on a deck is a wall the camera stops at.
const CAMERA_WALL := 2.0

var vehicle_id: int = -1
var kind_id: String = ""
# The kind's row of data/vehicle_definitions.gd; empty for a kind this build
# does not know (it is still drawn, and its riders sit at its middle).
var kind: Dictionary = {}
var owner_id: int = 0
# The newest pose the server sent.
var server_pos := Vector3.ZERO
var server_yaw := 0.0
# True while the local player is at the helm: the pose is the driver's
# prediction, set by `set_driven_pose`, and the snapshots only pile up.
var driven := false

var _snapshots: Array[Dictionary] = []
var _last_seq: int = -1
# The ground its hull is over, in its own frame (x and z).
var hull_footprint := PackedVector2Array()
# Each seat's box, by its number (a kind with a deck): out of a click's way
# while somebody sits there.
var _seat_boxes: Array[VehicleClickBox] = []
var _model: VehicleModel = null
# Where the vehicle was drawn last frame (the model is told how fast it goes).
var _drawn_at := Vector3.ZERO


# Identity and first pose, before the node enters the tree.
func setup(id: int, new_kind: String, new_owner: int, pos: Vector3, yaw: float) -> void:
	vehicle_id = id
	kind_id = new_kind
	kind = VehicleDefinitions.kind(new_kind)
	owner_id = new_owner
	server_pos = pos
	server_yaw = yaw


func _ready() -> void:
	name = "Vehicle_%d" % vehicle_id
	add_to_group("remote_vehicles")
	_model = VehicleModel.build(kind_id)
	add_child(_model)
	if VehicleDefinitions.has_deck(kind):
		hull_footprint = _deck_hull_box().footprint
		_add_deck_boxes()
		_add_camera_walls()
		RemoteVehicleManager.aboard_changed.connect(_on_aboard_changed)
		_note_seats()
	else:
		var hull := _click_size()
		hull_footprint = _click_block(hull, Vector3(0.0, hull.y * 0.5, 0.0)).footprint
	global_position = server_pos
	rotation.y = server_yaw
	_drawn_at = server_pos


# What a click lands on: `sides` at `at`, over the ground inside `footprint`.
func _click_box(sides: Shape3D, at: Vector3, footprint: PackedVector2Array) -> VehicleClickBox:
	var box := VehicleClickBox.new()
	box.vehicle = self
	box.footprint = footprint
	box.collision_layer = CLICK_LAYER
	box.collision_mask = 0
	box.monitoring = false
	var shape := CollisionShape3D.new()
	shape.shape = sides
	shape.position = at
	box.add_child(shape)
	add_child(box)
	return box


# A square-cornered one, its middle at `at`.
func _click_block(size: Vector3, at: Vector3) -> VehicleClickBox:
	var sides := BoxShape3D.new()
	sides.size = size
	var x := size.x * 0.5
	var z := size.z * 0.5
	return _click_box(sides, at, PackedVector2Array([Vector2(at.x - x, at.z - z),
		Vector2(at.x + x, at.z - z), Vector2(at.x + x, at.z + z), Vector2(at.x - x, at.z + z)]))


# The hull under a deck: the deck's own outline (the server holds one convex),
# from the ground up to its floor. A square box round it had a corner of open
# air on each side of the bow, and a right-click on somebody standing there
# put whoever clicked aboard.
func _deck_hull_box() -> VehicleClickBox:
	var deck := VehicleDefinitions.deck_of(kind)
	var outline := PackedVector2Array()
	var corners := PackedVector3Array()
	for c in deck["outline"]:
		outline.append(Vector2(c[0], c[1]))
		corners.append(Vector3(c[0], 0.0, c[1]))
		corners.append(Vector3(c[0], deck["floor"], c[1]))
	var sides := ConvexPolygonShape3D.new()
	sides.points = corners
	return _click_box(sides, Vector3.ZERO, outline)


# A box at each seat and each gangway of the deck.
func _add_deck_boxes() -> void:
	for n in VehicleDefinitions.seat_count(kind):
		var at := VehicleDefinitions.seat_local(kind, n)
		var helm: bool = n == VehicleDefinitions.HELM
		var box := _click_block(HELM_BOX if helm else SEAT_BOX, at + (HELM_BOX_AT if helm else SEAT_BOX_AT))
		box.seat = n
		_seat_boxes.append(box)
	var deck := VehicleDefinitions.deck_of(kind)
	for g in deck["gangways"]:
		# (At the rail: between where one stands and where one steps down.)
		var rail := Vector3(g[0] + signf(g[2] - g[0]) * 0.5, deck["floor"], g[1])
		_click_block(GANGWAY_BOX, rail + GANGWAY_BOX_AT).ashore = true


# The deck's walls and what is over it, on the camera's own layer
# (zone_camera_blockers.gd): inside a cabin the camera stays in it, and under
# the gas bag it does not end up in that. A static body, which is where its
# node is the moment it is put there, so it never trails the ship.
func _add_camera_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "CameraWalls"
	body.collision_layer = ZoneCameraBlockers.LAYER
	body.collision_mask = 0
	var deck := VehicleDefinitions.deck_of(kind)
	for b in deck["boxes"]:
		if float(b[5]) - float(deck["floor"]) <= CAMERA_WALL:
			continue
		var sides := BoxShape3D.new()
		sides.size = Vector3(b[2] - b[0], b[5] - b[4], b[3] - b[1])
		_add_shape(body, sides, Transform3D(Basis.IDENTITY,
			Vector3(b[0] + b[2], b[4] + b[5], b[1] + b[3]) * 0.5))
	for solid in VehicleModel.camera_shapes(kind_id):
		_add_shape(body, solid[0], solid[1])
	add_child(body)


func _add_shape(body: CollisionObject3D, sides: Shape3D, at: Transform3D) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = sides
	shape.transform = at
	body.add_child(shape)


func _on_aboard_changed(_player_id: int, _vehicle: int, _seat: int) -> void:
	_note_seats()


# A seat somebody is in is not clicked (they are).
func _note_seats() -> void:
	var riders: Dictionary = RemoteVehicleManager.riders_of(vehicle_id)
	for n in _seat_boxes.size():
		_seat_boxes[n].collision_layer = 0 if riders.has(n) else CLICK_LAYER


# The click box of a hull with no deck: as wide and as long as the hull's
# circles reach, and as tall as the lower part of the vehicle.
func _click_size() -> Vector3:
	var half_x := ZoneObstacles.BODY_RADIUS
	var half_z := ZoneObstacles.BODY_RADIUS
	var low_seat := INF
	if kind.has("hull"):
		for c in kind["hull"]:
			half_x = maxf(half_x, absf(float(c[0])) + float(c[2]))
			half_z = maxf(half_z, absf(float(c[1])) + float(c[2]))
		for s in kind["seats"]:
			low_seat = minf(low_seat, float(s[1]))
	var tall := CLICK_MAX_HEIGHT if is_inf(low_seat) else clampf(low_seat + CLICK_OVER_SEAT, CLICK_MIN_HEIGHT, CLICK_MAX_HEIGHT)
	return Vector3(half_x * 2.0, tall, half_z * 2.0)


# A VehiclePosition for this vehicle. `sequence` rises with every step the
# server takes with it; the channel is unreliable, so a reorder is dropped.
# True for a step this node had not seen (the helm's reconciler reads those).
# A parked vehicle's keepalives repeat its sequence: they say nothing new,
# unless what is drawn is not where they say (a helm let go in mid-flight
# leaves the picture at the prediction), and then the picture goes there.
func on_position(pos: Vector3, yaw: float, sequence: int) -> bool:
	if sequence < _last_seq:
		return false
	var fresh := sequence > _last_seq
	var steps := maxi(sequence - _last_seq, 1) if _last_seq >= 0 else 1
	if not fresh and not _snapshots.is_empty():
		var newest: Dictionary = _snapshots[_snapshots.size() - 1]
		if (newest["pos"] as Vector3).is_equal_approx(pos) and is_equal_approx(newest["yaw"], yaw):
			return false
	_last_seq = sequence
	server_pos = pos
	server_yaw = yaw
	var now: float = RemoteVehicleManager.deck_clock()
	# A stream gone quiet (a parked vehicle is told twice a second): where it
	# was then is where it was until the steps it has taken since, one a tick,
	# and it is drawn from there. Read across the whole quiet stretch, the
	# picture hung where it was and then jumped most of the way to the new
	# place in one frame (a vehicle coming to rest, one setting off). Its
	# number says how many steps: a place lost on the way is a gap in those,
	# and no quiet. `DeckTrack.note` does the same for a walker, whose number
	# does not say.
	if not _snapshots.is_empty():
		var last: Dictionary = _snapshots[_snapshots.size() - 1]
		var set_off := now - steps * VehicleStep.TICK_SECS
		if set_off - float(last["time"]) > QUIET - VehicleStep.TICK_SECS:
			_snapshots.append({"time": set_off, "pos": last["pos"], "yaw": last["yaw"]})
	_snapshots.append({"time": now, "pos": pos, "yaw": yaw})
	while _snapshots.size() > BUFFER_CAPACITY:
		_snapshots.pop_front()
	return fresh


# The local player took the helm, or left it. Driven, the pose is the
# driver's prediction (`set_driven_pose`). Let go, the vehicle is drawn from
# the server's positions again, starting from where the prediction had it, so
# the picture glides to the server's word instead of stepping back to it.
func set_driven(on: bool) -> void:
	if on == driven:
		return
	driven = on
	if not on:
		_snapshots.clear()
		_snapshots.append({"time": RemoteVehicleManager.deck_clock(),
			"pos": global_position, "yaw": rotation.y})


# The driver's prediction, this frame: the vehicle is drawn there and
# everyone aboard is moved with it at once (the local body among them, so the
# camera never trails the vehicle by a frame).
func set_driven_pose(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation.y = yaw
	place_riders()


func _process(delta: float) -> void:
	_note_way(delta)
	if driven:
		return
	if _snapshots.size() >= 2:
		var target_time: float = RemoteVehicleManager.deck_clock() - INTERP_LAG
		var a: Dictionary = _snapshots[_snapshots.size() - 2]
		var b: Dictionary = _snapshots[_snapshots.size() - 1]
		for i in range(_snapshots.size() - 1):
			if _snapshots[i]["time"] <= target_time and _snapshots[i + 1]["time"] >= target_time:
				a = _snapshots[i]
				b = _snapshots[i + 1]
				break
		var span: float = b["time"] - a["time"]
		if span <= 0.0:
			global_position = b["pos"]
			rotation.y = b["yaw"]
		else:
			var t: float = clampf((target_time - a["time"]) / span, 0.0, 1.0)
			global_position = (a["pos"] as Vector3).lerp(b["pos"], t)
			rotation.y = lerp_angle(a["yaw"], b["yaw"], t)
	elif _snapshots.size() == 1:
		global_position = _snapshots[0]["pos"]
		rotation.y = _snapshots[0]["yaw"]
	place_riders()


# How fast the vehicle is drawn going across the ground since the last
# frame, told to its model as a share of the kind's speed (a boat's oars pull
# by it). Read from the picture, so it is right for the helm's prediction and
# for the server's stream alike.
func _note_way(delta: float) -> void:
	if _model == null or delta <= 0.0:
		return
	var here := global_position
	var flat := Vector2(here.x - _drawn_at.x, here.z - _drawn_at.z).length() / delta
	_drawn_at = here
	var flat_out := float(kind["speed"]) if kind.has("speed") else 0.0
	_model.way = clampf(flat / flat_out, 0.0, 1.0) if flat_out > 0.0 else 0.0


# Everyone aboard, put in their place as the vehicle is drawn now: the local
# player's body, and every other player's that this client can see.
func place_riders() -> void:
	var riders: Dictionary = RemoteVehicleManager.riders_of(vehicle_id)
	for seat in riders:
		var body := _body_of(riders[seat])
		if body == null:
			continue
		body.global_position = seat_world(seat)
		# Everyone seated is drawn facing the way the vehicle heads. The local
		# body turns itself (`carry`): the camera rides it, and at the helm it
		# is what the vehicle turns toward.
		if body.has_method("carry"):
			body.carry(rotation.y)
		else:
			body.rotation.y = rotation.y
	var now := RemoteVehicleManager.deck_clock()
	for id in RemoteVehicleManager.walkers_of(vehicle_id):
		var body := _body_of(id)
		if body == null:
			continue
		if body.has_method("carry"):
			body.global_position = _place_world(body.deck_place())
			body.carry(rotation.y)
			continue
		var track: DeckTrack = RemoteVehicleManager.track_of(id)
		if track == null:
			continue
		var at := track.place(now)
		body.global_position = _place_world(at)
		body.rotation.y = rotation.y + track.facing(now)
		body.set("deck_height", at.y)


# The body of a player aboard, if this client has one: its own, or another's.
func _body_of(id: int) -> Node3D:
	var body: Node3D = null
	if id == Net.get_player_id():
		body = get_tree().get_first_node_in_group("player") as Node3D
	else:
		body = RemotePlayerManager.get_by_id(id) as Node3D
	return body if body != null and is_instance_valid(body) else null


# Where a place on the vehicle (its own frame) is, as it is drawn now.
func _place_world(place: Vector3) -> Vector3:
	return VehicleDefinitions.place_world(place, global_position, rotation.y)


# Where a body in seat `n` is, as the vehicle is drawn now.
func seat_world(n: int) -> Vector3:
	return VehicleDefinitions.seat_world(kind, n, global_position, rotation.y)


# How far `p` is from the hull as the vehicle is drawn now, as the server
# measures a boarder's reach: across the ground to the nearest hull circle's
# edge, and up or down to the hull's base.
func hull_gap(p: Vector3) -> float:
	var best := INF
	var circles: Array = kind["hull"] if kind.has("hull") else [[0.0, 0.0, ZoneObstacles.BODY_RADIUS]]
	for c in circles:
		var at := VehicleDefinitions.to_world(global_position, rotation.y, c[0], c[1])
		var flat := maxf(Vector2(p.x, p.z).distance_to(at) - float(c[2]), 0.0)
		var up := p.y - global_position.y
		best = minf(best, sqrt(flat * flat + up * up))
	return best


# How near a body must be to take a seat on this vehicle.
func boarding_reach() -> float:
	return float(kind["boarding_reach"]) if kind.has("boarding_reach") else 4.0


func display_name() -> String:
	return VehicleDefinitions.display_name(kind_id)
