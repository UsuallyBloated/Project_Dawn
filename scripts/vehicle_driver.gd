class_name VehicleDriver
extends RefCounted

# The helm's prediction (docs/design/vehicles.md): where the vehicle the local
# player drives is, so it answers the keys at once instead of a round trip
# later. The server moves the vehicle (its `step_air` or, for a boat, its
# `step_water`: one step a tick along the driver's last Move, the heading
# following the driver's facing, a boat carried by the river besides); this
# takes the same step every rendered frame (scripts/vehicle_step.gd) with the
# flight's ease on top (scripts/fly_glide.gd), and is brought to the server's
# word by the flight's reconciler (scripts/fly_reconciler.gd):
#
#   - as each Move goes out, the pose the server should reach with it (one
#     server tick along the direction sent, from where the vehicle is now) is
#     remembered under the Move's sequence;
#   - each VehiclePosition says which Move it took (`driver_ack`), and the
#     difference from the pose remembered for that Move is the real error: a
#     tick's jitter is ignored, a large one applied whole, the rest blended
#     out. The heading is held the same way with a band of its own (a tick's
#     turn and a quarter: which of its ticks the server gives a Move is its
#     clock's, not ours), and its prediction is kept as the server turns: the
#     heading drawn turns every rendered frame and so runs up to a tick's turn
#     ahead of the server's while it is on its way round, which is no error;
#     and the server takes the last Move on every tick until the next arrives
#     (or it is STALE_MOVE_SECS old), so frames longer than a tick (under 20
#     a second, a Move a frame) turn it on with the last Move for the ticks
#     between.
#
# Nothing here decides anything: a vehicle is where the server has it.
# Pure (no nodes, no autoloads), so tools/probe_vehicles.gd can fly it against
# a model of the server.

# A heading error this small is the tick's own jitter: ignored. The band is
# the larger of this and YAW_DEAD_TICKS of the kind's turn in a tick.
const YAW_DEAD_BAND := 0.03
const YAW_DEAD_TICKS := 1.25
# A Move this old steers nothing on the server (its STALE_MOVE_THRESHOLD):
# the most ticks one Move is ever given.
const STALE_MOVE_SECS := 0.5
# Past this the heading is put where the server has it.
const YAW_SNAP_BAND := 1.0
# How fast a blended heading correction closes, per second.
const YAW_BLEND_RATE := 20.0
# How many headings are remembered: an older sequence has been answered.
const RING_SIZE := 64
# A hull held this far short of where its step would have taken it has met
# something: the way it had in that direction is spent.
const HELD_EPS := 0.0001

var kind: Dictionary = {}
var pos := Vector3.ZERO
var yaw := 0.0
# The vehicle's velocity, m/s, eased toward what the keys ask for.
var vel := Vector3.ZERO
# How many corrections the server's word has cost (the probe reads them).
var yaw_corrections: int = 0

var _recon := FlyReconciler.new()
var _yaw_predicted: Dictionary = {}
var _yaw_pending := 0.0
# The heading the server should have after the last Move sent: each Move's
# prediction turns one tick on from this, not from the heading drawn.
var _yaw_sent := 0.0
# The facing the last Move carried, the frame time since it went, and the
# server ticks still to be counted to it (whole ticks, the rest carried).
var _facing_sent := 0.0
var _since_sent := 0.0
var _ticks_owed := 0.0


func _init(vehicle_kind: Dictionary, at: Vector3, heading: float) -> void:
	kind = vehicle_kind
	pos = at
	yaw = heading
	_yaw_sent = heading
	_facing_sent = heading


func speed() -> float:
	return float(kind["speed"])


# Whether the vehicle at this helm is a boat: it has no up or down, and a
# river carries it.
func is_boat() -> bool:
	return VehicleDefinitions.is_boat(kind)


# What the keys ask for, as this vehicle reads it: no longer than 1, and for a
# boat flat.
func _asked(wish: Vector3) -> Vector3:
	if is_boat():
		wish.y = 0.0
	return wish.limit_length(1.0)


# One rendered frame at the helm. `wish` is the direction the keys ask for in
# the world (no longer than 1, the vertical included); `facing` is the
# driver's facing, which the heading follows at the kind's turn rate.
func advance(world: VehicleStep.World, wish: Vector3, facing: float, delta: float) -> void:
	_since_sent += delta
	var flown := FlyGlide.advance(vel, _asked(wish) * speed(), delta)
	var disp: Vector3 = flown[0]
	vel = flown[1]
	var turn := VehicleStep.turn_toward(kind, yaw, facing, delta)
	var got: Array
	if is_boat():
		# The river carries a boat as the server's step does: the current
		# where the hull's middle is, on top of the pull. It is kept out of
		# the ease, so the Move carries the pull and nothing more.
		var flow := world.current(pos.x, pos.z) * delta
		disp = Vector3(disp.x + flow.x, 0.0, disp.z + flow.y)
		got = VehicleStep.step_boat(world, kind, pos, yaw, Vector2(disp.x, disp.z), turn)
	else:
		got = VehicleStep.step(world, kind, pos, yaw, disp, turn, speed() * delta)
	var p: Vector3 = got[0]
	# Held at a wall, a cliff, the floor or an underside (a boat: at a bank,
	# a pier, the head of a rapid), the way the hull had into it is spent, so
	# letting go of the key does not leave it pressing on.
	if absf(p.x - (pos.x + disp.x)) > HELD_EPS:
		vel.x = 0.0
	if absf(p.z - (pos.z + disp.z)) > HELD_EPS:
		vel.z = 0.0
	if is_boat():
		# A boat's height is the water's.
		vel.y = 0.0
	else:
		var asked_y := pos.y + disp.y
		if (p.y > asked_y + HELD_EPS and vel.y < 0.0) or (p.y < asked_y - HELD_EPS and vel.y > 0.0):
			vel.y = 0.0
	pos = p
	yaw = got[1]
	# The server's corrections, paid out over a few frames.
	pos += _recon.step(delta)
	if _yaw_pending != 0.0:
		var share := _yaw_pending * (1.0 - exp(-YAW_BLEND_RATE * delta))
		_yaw_pending -= share
		if absf(_yaw_pending) < 0.0005:
			share += _yaw_pending
			_yaw_pending = 0.0
		_turn_by(share)


# The direction to send with the next Move: where the ease carries the
# vehicle over the next server tick, as a share of the kind's speed (never
# longer than 1: a vehicle has no boost).
func plan(wish: Vector3) -> Vector3:
	return FlyGlide.plan(vel, _asked(wish) * speed(), speed(), VehicleStep.TICK_SECS, 1.0)


# Move `seq` went out carrying `dir_sent` and `facing`: remember the pose the
# server's tick should reach with it from here, turning on from the heading
# it should have had before it. A boat in a river is carried as well as
# rowed, and the bands the position is held within are measured by how fast
# it really goes.
func record(world: VehicleStep.World, seq: int, dir_sent: Vector3, facing: float) -> void:
	# The ticks the server gave the last Move past the one counted when it
	# went: none while frames are shorter than a tick, more as they run over.
	_ticks_owed = maxf(_ticks_owed + _since_sent / VehicleStep.TICK_SECS - 1.0, -1.0)
	_since_sent = 0.0
	var more := clampi(int(floor(_ticks_owed + 0.5)), 0, int(round(STALE_MOVE_SECS / VehicleStep.TICK_SECS)) - 1)
	_ticks_owed = clampf(_ticks_owed - more, -1.0, 1.0)
	if more > 0:
		_yaw_sent = VehicleStep.wrap_angle(_yaw_sent
			+ VehicleStep.turn_toward(kind, _yaw_sent, _facing_sent, more * VehicleStep.TICK_SECS))
	var got := VehicleStep.step_tick(world, kind, pos, _yaw_sent, dir_sent, facing, VehicleStep.TICK_SECS)
	var going := maxf(vel.length(), dir_sent.length() * speed())
	if is_boat():
		going += world.current(pos.x, pos.z).length()
	_recon.record(seq, got[0], going)
	_yaw_predicted[seq] = got[1]
	_yaw_sent = got[1]
	_facing_sent = facing
	if _yaw_predicted.size() > RING_SIZE:
		var oldest := seq
		for k in _yaw_predicted.keys():
			if k < oldest:
				oldest = k
		_yaw_predicted.erase(oldest)


# A VehiclePosition for the driven vehicle: the server's pose after the step
# that took Move `ack`.
func observe(ack: int, server_pos: Vector3, server_yaw: float) -> void:
	pos += _recon.observe(ack, server_pos)
	if not _yaw_predicted.has(ack):
		return
	var error := VehicleStep.wrap_angle(server_yaw - float(_yaw_predicted[ack]))
	for k in _yaw_predicted.keys():
		if k <= ack:
			_yaw_predicted.erase(k)
	if absf(error) <= maxf(YAW_DEAD_BAND, YAW_DEAD_TICKS * float(kind["turn_rate"]) * VehicleStep.TICK_SECS):
		_yaw_pending = 0.0
	elif absf(error) > YAW_SNAP_BAND:
		_yaw_pending = 0.0
		yaw_corrections += 1
		_turn_by(error)
	else:
		yaw_corrections += 1
		_yaw_pending = error


# How many times the server's position was applied whole, and how many times
# it was blended in (the probe's measure of how well the prediction holds).
func snaps() -> int:
	return _recon.snaps


func corrections() -> int:
	return _recon.corrections


# The heading turned by a correction: every heading still waiting for its
# VehiclePosition turns with it, and so does the one the next is turned from.
func _turn_by(by: float) -> void:
	yaw = VehicleStep.wrap_angle(yaw + by)
	_yaw_sent = VehicleStep.wrap_angle(_yaw_sent + by)
	for k in _yaw_predicted.keys():
		_yaw_predicted[k] = VehicleStep.wrap_angle(float(_yaw_predicted[k]) + by)
