extends "res://autoloads/remote_entity_manager.gd"

# RemoteVehicleManager: every vehicle this client can see, and who is aboard
# what (docs/design/vehicles.md). The server sends three things:
#
#   vehicle_spawn     a vehicle came into view (or was summoned in it); it
#                     leaves by the shared entity_despawn.
#   vehicle_position  where it is: every tick while someone is at its helm, a
#                     keepalive while it is parked. On the position channel,
#                     so one can arrive before the spawn it belongs to.
#   player_aboard     which vehicle and seat a player is in (vehicle 0: on
#                     foot again), for this character too.
#
# A player aboard has no position of their own: they are where their seat is,
# and the vehicle's node puts them there each frame (RemoteVehicle).
#
# Two maps with the managers' two lifetimes (remote_entity_manager.gd), and a
# third beside them:
#   _aboard  player id -> [vehicle id, seat], as the server last said. Kept
#            across scene swaps like the spawn data; cleared for a player when
#            the server takes them out of view or shows them afresh (the
#            spawn's own player_aboard follows it), and for everyone aboard a
#            vehicle that leaves view.

const REMOTE_VEHICLE := preload("res://scripts/remote_vehicle.gd")
# The local reach check lets a boarder ask from this much further than the
# server will take them from (a vehicle is drawn a moment behind where the
# server has it): the server's own check is the rule.
const BOARD_REACH_SLACK := 0.5

# Someone's seat changed: `vehicle_id` 0 means they are on foot again.
signal aboard_changed(player_id: int, vehicle_id: int, seat: int)
# The newest position of a vehicle, as the server sent it (the local helm's
# reconciler listens: `driver_ack` is the sequence of the driver's last Move
# the server took into it).
signal vehicle_moved(vehicle_id: int, pos: Vector3, yaw: float, driver_ack: int)

var _last_scene: Node = null
var _needs_rehydrate := false
var _aboard: Dictionary = {}


func _ready() -> void:
	Net.world_vehicle_spawn.connect(_on_vehicle_spawn)
	Net.world_vehicle_position.connect(_on_vehicle_position)
	Net.world_player_aboard.connect(_on_player_aboard)
	Net.world_entity_despawn.connect(_on_entity_despawn)
	Net.world_entity_spawn.connect(_on_entity_spawn)
	# A new session starts with nothing in view and nobody aboard.
	Net.app_connected.connect(func(_player_id: int) -> void: clear_all())


func _process(_delta: float) -> void:
	var scene: Node = get_tree().current_scene
	if scene != _last_scene:
		for v in _by_id.values():
			if is_instance_valid(v):
				v.queue_free()
		_last_scene = scene
		_by_id.clear()
		_needs_rehydrate = true
	if not _needs_rehydrate or scene == null:
		return
	if not _scene_hosts_local_player(scene):
		return
	for id in _spawn_data:
		if not _by_id.has(id):
			_instantiate_into(id, scene)
	_needs_rehydrate = false


func clear_all() -> void:
	super()
	_aboard.clear()


# ── Lookups ───────────────────────────────────────────────────────────────────

static func is_vehicle_id(id: int) -> bool:
	return id >= VehicleDefinitions.ID_BASE


func get_vehicle(id: int) -> RemoteVehicle:
	var v = _by_id.get(id)
	return v as RemoteVehicle if v != null and is_instance_valid(v) else null


# The vehicle a player is aboard (0 on foot) and their seat (-1 on foot).
func vehicle_of(player_id: int) -> int:
	return int(_aboard[player_id][0]) if _aboard.has(player_id) else 0


func seat_of(player_id: int) -> int:
	return int(_aboard[player_id][1]) if _aboard.has(player_id) else -1


func is_aboard(player_id: int) -> bool:
	return _aboard.has(player_id)


# seat -> player id for everyone the server says is aboard `vehicle_id`.
func riders_of(vehicle_id: int) -> Dictionary:
	var out := {}
	for pid in _aboard:
		if int(_aboard[pid][0]) == vehicle_id:
			out[int(_aboard[pid][1])] = pid
	return out


# The vehicle whose hull is nearest `p`, within its own boarding reach of it;
# null when none is. What `/board` with no target boards.
func nearest_boardable(p: Vector3) -> RemoteVehicle:
	var best: RemoteVehicle = null
	var best_gap := INF
	for v in _by_id.values():
		if not is_instance_valid(v):
			continue
		var gap: float = v.hull_gap(p)
		if gap <= v.boarding_reach() and gap < best_gap:
			best = v
			best_gap = gap
	return best


# Ask the server for a seat aboard `vehicle` for the local body: `seat` is a
# seat's number (0 the helm) or VehicleDefinitions.ANY_SEAT for the server's
# pick; from aboard that vehicle it is a move to another seat. What the
# client can see for itself is refused here with the server's own line (out
# of reach, already aboard); the server decides everything else.
func request_board(vehicle: RemoteVehicle, seat: int) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var me := Net.get_player_id()
	var refusal := ""
	if is_aboard(me):
		if vehicle_of(me) != vehicle.vehicle_id:
			refusal = Combat.ABOARD_LINE
		elif seat == VehicleDefinitions.ANY_SEAT or seat == seat_of(me):
			refusal = "You are already aboard."
	elif vehicle.hull_gap(player.global_position) > vehicle.boarding_reach() + BOARD_REACH_SLACK:
		refusal = "You are too far away to board."
	if refusal == "" and seat != VehicleDefinitions.ANY_SEAT \
			and (seat < 0 or seat >= VehicleDefinitions.seat_count(vehicle.kind)):
		# A seat the kind does not have (the server says the same). Never
		# sent: the wire's seat is one byte, and 255 means "any seat".
		refusal = "There is no such seat."
	if refusal != "":
		CombatLog.add_line(refusal, CombatLog.MsgType.INFO)
		return
	Net.board(vehicle.vehicle_id, seat)


# The local body left its vehicle by the server's own hand (a Teleport: a
# set-down, a port, a death) before the player_aboard that says so arrived:
# it is on foot from now, so no vehicle goes on putting it in a seat.
func local_left() -> void:
	_set_aboard(Net.get_player_id(), 0, 0)


# ── The server's word ─────────────────────────────────────────────────────────

func _on_vehicle_spawn(id: int, kind: String, owner_id: int, pos: Vector3, yaw: float) -> void:
	_spawn_data[id] = {"kind": kind, "owner": owner_id, "pos": pos, "yaw": yaw}
	var scene: Node = get_tree().current_scene
	if scene == null or not _scene_hosts_local_player(scene):
		return
	var old = _by_id.get(id)
	if old != null:
		if is_instance_valid(old):
			old.queue_free()
		_by_id.erase(id)
	_instantiate_into(id, scene)


func _on_vehicle_position(id: int, pos: Vector3, yaw: float, sequence: int, driver_ack: int) -> void:
	if not _spawn_data.has(id):
		# Before its spawn (the position channel is not ordered with the
		# spawn's), or after its despawn: dropped. The spawn carries the pose
		# of its own moment and the next position is at most a keepalive away.
		return
	var data: Dictionary = _spawn_data[id]
	data["pos"] = pos
	data["yaw"] = yaw
	var v := get_vehicle(id)
	if v != null and v.on_position(pos, yaw, sequence):
		vehicle_moved.emit(id, pos, yaw, driver_ack)


func _on_player_aboard(player_id: int, vehicle_id: int, seat: int) -> void:
	_set_aboard(player_id, vehicle_id, seat)


func _on_entity_despawn(id: int) -> void:
	if is_vehicle_id(id):
		# The vehicle left view or ended. Whoever was aboard it is told by
		# their own messages (a despawn for a player out of view, a Teleport
		# and a player_aboard for one set down); nobody stays in a seat of a
		# vehicle this client no longer draws.
		for pid in _aboard.keys():
			if int(_aboard[pid][0]) == id:
				_set_aboard(pid, 0, 0)
		_spawn_data.erase(id)
		var v = _by_id.get(id)
		if v != null:
			if is_instance_valid(v):
				v.queue_free()
			_by_id.erase(id)
		return
	# A player out of view takes their seat with them: if they come back
	# aboard, the spawn's own player_aboard says so.
	if _aboard.has(id) and id != Net.get_player_id():
		_set_aboard(id, 0, 0)


# A player shown afresh is on foot until the player_aboard that follows the
# spawn says otherwise.
func _on_entity_spawn(id: int, _name: String, _race: String, _class: String, _level: int,
		_pos: Vector3, _yaw: float) -> void:
	if _aboard.has(id) and id != Net.get_player_id():
		_set_aboard(id, 0, 0)


func _set_aboard(player_id: int, vehicle_id: int, seat: int) -> void:
	var was_vehicle := vehicle_of(player_id)
	var was_seat := seat_of(player_id)
	if vehicle_id == 0:
		if not _aboard.has(player_id):
			return
		_aboard.erase(player_id)
	else:
		if was_vehicle == vehicle_id and was_seat == seat:
			return
		_aboard[player_id] = [vehicle_id, seat]
	aboard_changed.emit(player_id, vehicle_id, seat if vehicle_id != 0 else -1)


func _instantiate_into(id: int, scene: Node) -> void:
	var data: Dictionary = _spawn_data[id]
	var v: RemoteVehicle = REMOTE_VEHICLE.new()
	v.setup(id, data["kind"], data["owner"], data["pos"], data["yaw"])
	scene.add_child(v)
	_by_id[id] = v
