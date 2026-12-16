class_name RemoteVehicle
extends Node3D

# A vehicle as this client draws it (docs/design/vehicles.md): a server entity
# with seats. The server decides where it is; this node draws it there, and
# puts everyone aboard it in their seat each frame (the server sends no
# Position for a seated body: a seat is a place on the vehicle).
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
# Not a physics body, and nothing here stops anything: the hull rule is the
# server's (scripts/vehicle_step.gd predicts it). The one collider is a click
# box, an Area3D on a layer of its own, so a right-click on the vehicle boards
# it (autoloads/targeting.gd) and nothing else ever reads it.

# Render this far behind the newest snapshot (2 server ticks), and keep this
# many snapshots.
const INTERP_LAG := 0.1
const BUFFER_CAPACITY := 5
# The click box's physics layer (layer 7): no body, area or camera arm reads
# it; a click's ray reads every layer but the camera blockers'.
const CLICK_LAYER := 64
# The click box covers the lower part of the hull, so a rider sitting on it
# can still be clicked: this far over the lowest seat, within these bounds.
const CLICK_OVER_SEAT := 0.3
const CLICK_MIN_HEIGHT := 0.5
const CLICK_MAX_HEIGHT := 1.2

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
var _click: VehicleClickBox = null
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
	_click = VehicleClickBox.new()
	_click.vehicle = self
	_click.collision_layer = CLICK_LAYER
	_click.collision_mask = 0
	_click.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _click_size()
	shape.shape = box
	shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)
	_click.add_child(shape)
	add_child(_click)
	global_position = server_pos
	rotation.y = server_yaw
	_drawn_at = server_pos


# The click box: as wide and as long as the hull's circles reach, and as tall
# as the lower part of the vehicle.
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
	if not fresh and not _snapshots.is_empty():
		var newest: Dictionary = _snapshots[_snapshots.size() - 1]
		if (newest["pos"] as Vector3).is_equal_approx(pos) and is_equal_approx(newest["yaw"], yaw):
			return false
	_last_seq = sequence
	server_pos = pos
	server_yaw = yaw
	_snapshots.append({"time": Time.get_unix_time_from_system(), "pos": pos, "yaw": yaw})
	if _snapshots.size() > BUFFER_CAPACITY:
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
		_snapshots.append({"time": Time.get_unix_time_from_system(),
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
		var target_time := Time.get_unix_time_from_system() - INTERP_LAG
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


# Everyone aboard, put in their seat as the vehicle is drawn now: the local
# player's body, and every other player's that this client can see.
func place_riders() -> void:
	var riders: Dictionary = RemoteVehicleManager.riders_of(vehicle_id)
	if riders.is_empty():
		return
	var me := Net.get_player_id()
	for seat in riders:
		var id: int = riders[seat]
		var body: Node3D = null
		if id == me:
			body = get_tree().get_first_node_in_group("player") as Node3D
		else:
			body = RemotePlayerManager.get_by_id(id) as Node3D
		if body == null or not is_instance_valid(body):
			continue
		body.global_position = seat_world(seat)
		# Everyone aboard is drawn facing the way the vehicle heads. Another
		# player's body is turned; the local body keeps its own facing (the
		# camera rides it, and at the helm it is what the vehicle turns
		# toward), so only what is drawn of it is turned.
		if id != me:
			body.rotation.y = rotation.y
		elif body.has_method("set_seat_facing"):
			body.set_seat_facing(rotation.y)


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
