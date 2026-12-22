class_name DeckTrack
extends RefCounted

# Where another player is on a vehicle's deck (docs/design/vehicles.md, slice
# 1c), as this client draws them: a little behind the server's
# `passenger_position` stream, between the two of its places that straddle the
# moment drawn, in the deck's own frame. The vehicle is drawn the same way and
# as far behind (scripts/remote_vehicle.gd), so the two together are where the
# server had that body, and a deck that turns or climbs moves nobody on it.
#
# The server sends a place only when it has changed (and a keepalive), so a
# stream that has been quiet says the body stood still: it sets off from where
# it stood when the next place comes, not from however long ago that was sent.

# How far behind, as every vehicle is drawn (RemoteVehicle.INTERP_LAG): two
# server ticks.
const LAG := 0.1
# Places come a server tick apart while a body moves; a gap longer than this
# was a body standing still.
const TICK_SECS := VehicleStep.TICK_SECS
const QUIET := 1.6 * TICK_SECS
const CAPACITY := 6

var _times: Array[float] = []
var _places: Array[Vector3] = []
var _yaws: Array[float] = []
var _last_seq := -1


func _init(pos: Vector3, yaw: float, now: float) -> void:
	_push(pos, yaw, now)


# A place the server sent at `now` (this client's clock). `sequence` never
# falls while its sender's Moves arrive in order; the channel is unreliable,
# so an older one is dropped.
func note(pos: Vector3, yaw: float, sequence: int, now: float) -> void:
	if sequence < _last_seq:
		return
	_last_seq = sequence
	var last: float = _times[-1]
	if now - last > QUIET:
		_push(_places[-1], _yaws[-1], now - TICK_SECS)
	_push(pos, yaw, now)


# The last place the server told.
func newest() -> Vector3:
	return _places[-1]


# The place and the facing to draw at `now`.
func place(now: float) -> Vector3:
	var i := _at(now - LAG)
	return _places[i] if i == _times.size() - 1 else _places[i].lerp(_places[i + 1], _share(i, now - LAG))


func facing(now: float) -> float:
	var i := _at(now - LAG)
	return _yaws[i] if i == _times.size() - 1 else lerp_angle(_yaws[i], _yaws[i + 1], _share(i, now - LAG))


func _push(pos: Vector3, yaw: float, at: float) -> void:
	_times.append(at)
	_places.append(pos)
	_yaws.append(yaw)
	if _times.size() > CAPACITY:
		_times.pop_front()
		_places.pop_front()
		_yaws.pop_front()


# The last place at or before `t` (the first one for a moment before them all).
func _at(t: float) -> int:
	for i in range(_times.size() - 1, 0, -1):
		if _times[i] <= t:
			return i
	return 0


func _share(i: int, t: float) -> float:
	var span: float = _times[i + 1] - _times[i]
	return clampf((t - _times[i]) / span, 0.0, 1.0) if span > 0.0 else 1.0
