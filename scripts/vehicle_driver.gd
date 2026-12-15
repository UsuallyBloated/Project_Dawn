class_name VehicleDriver
extends RefCounted

# The helm's prediction (docs/design/vehicles.md): where the vehicle the local
# player drives is, so it answers the keys at once instead of a round trip
# later. The server flies the vehicle (its `step_air`, one step a tick along
# the driver's last Move, the heading following the driver's facing); this
# flies the same step every rendered frame (scripts/vehicle_step.gd) with the
# flight's ease on top (scripts/fly_glide.gd), and is brought to the server's
# word by the flight's reconciler (scripts/fly_reconciler.gd):
#
#   - as each Move goes out, the pose the server should reach with it (one
#     server tick along the direction sent, from where the vehicle is now) is
#     remembered under the Move's sequence;
#   - each VehiclePosition says which Move it took (`driver_ack`), and the
#     difference from the pose remembered for that Move is the real error: a
#     tick's jitter is ignored, a large one applied whole, the rest blended
#     out. The heading is held the same way with a band of its own.
#
# Nothing here decides anything: a vehicle is where the server has it.
# Pure (no nodes, no autoloads), so tools/probe_vehicles.gd can fly it against
# a model of the server.

# A heading error this small is the tick's own jitter: ignored.
const YAW_DEAD_BAND := 0.03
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


func _init(vehicle_kind: Dictionary, at: Vector3, heading: float) -> void:
	kind = vehicle_kind
	pos = at
	yaw = heading


func speed() -> float:
	return float(kind["speed"])


# One rendered frame at the helm. `wish` is the direction the keys ask for in
# the world (no longer than 1, the vertical included); `facing` is the
# driver's facing, which the heading follows at the kind's turn rate.
func advance(world: VehicleStep.World, wish: Vector3, facing: float, delta: float) -> void:
	var flown := FlyGlide.advance(vel, wish.limit_length(1.0) * speed(), delta)
	var disp: Vector3 = flown[0]
	vel = flown[1]
	var got := VehicleStep.step(world, kind, pos, yaw, disp,
		VehicleStep.turn_toward(kind, yaw, facing, delta), speed() * delta)
	var p: Vector3 = got[0]
	# Held at a wall, a cliff, the floor or an underside, the way the hull had
	# into it is spent, so letting go of the key does not leave it pressing on.
	if absf(p.x - (pos.x + disp.x)) > HELD_EPS:
		vel.x = 0.0
	if absf(p.z - (pos.z + disp.z)) > HELD_EPS:
		vel.z = 0.0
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
	return FlyGlide.plan(vel, wish.limit_length(1.0) * speed(), speed(), VehicleStep.TICK_SECS, 1.0)


# Move `seq` went out carrying `dir_sent` and `facing`: remember the pose the
# server's tick should reach with it from here.
func record(world: VehicleStep.World, seq: int, dir_sent: Vector3, facing: float) -> void:
	var got := VehicleStep.step_air(world, kind, pos, yaw, dir_sent, facing, VehicleStep.TICK_SECS)
	_recon.record(seq, got[0], maxf(vel.length(), dir_sent.length() * speed()))
	_yaw_predicted[seq] = got[1]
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
	if absf(error) <= YAW_DEAD_BAND:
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
# VehiclePosition turns with it.
func _turn_by(by: float) -> void:
	yaw = VehicleStep.wrap_angle(yaw + by)
	for k in _yaw_predicted.keys():
		_yaw_predicted[k] = VehicleStep.wrap_angle(float(_yaw_predicted[k]) + by)
