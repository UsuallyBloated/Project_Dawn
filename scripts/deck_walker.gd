class_name DeckWalker
extends RefCounted

# The local body's walk about a vehicle's deck (docs/design/vehicles.md, slice
# 1c): where on the deck it is, so it answers the keys at once and not a round
# trip later. The server moves everyone on a deck, one step a tick along the
# last Move (`world/decks.rs`); this takes the same step (scripts/deck_walk.gd)
# as each Move goes out, one Move being one server tick, and draws the body
# between the last two of them.
#
#   - Each step is remembered under its Move's sequence, with where it led.
#   - Each `passenger_position` says where the server has the body and which
#     Move it had taken by then. Which of its ticks the server gives a Move is
#     its clock's and not ours, so a body somewhere along the way that Move and
#     its neighbours walked is where it should be.
#   - Anywhere else, the server is right: the body is put where the server has
#     it, the Moves since are walked again from there, and the picture lets the
#     difference go over a few frames.
#
# Everything is in the deck's own frame, so nothing the ship does shows here.
# Nothing here decides anything. Pure (no nodes, no autoloads), so
# tools/probe_deck_walker.gd can walk it against a model of the server.

# One server tick, the length of every step.
const TICK_SECS := VehicleStep.TICK_SECS
# How far off the way it walked a body may be and be left alone: this share of
# a tick's travel, and never less than a hair.
const DEAD_TICKS := 0.6
const STILL_DEAD_BAND := 0.03
# Past this the picture is put right at once.
const SNAP := 2.0
# How fast the picture lets a difference go, per second (95% in a quarter of a
# second).
const BLEND_RATE := 12.0
# How many steps are remembered: an older Move has been answered.
const RING_SIZE := 64
# The most ticks one Move is given when a frame came late: a Move older than
# this steers nothing on the server (its STALE_MOVE_THRESHOLD).
const MAX_TICKS := int(VehicleDriver.STALE_MOVE_SECS / TICK_SECS)
# Two heights this near are one floor (32-bit floats on the wire).
const LEVEL := 0.01


# One Move's walk: what it asked for, and where that led.
class Step extends RefCounted:
	var sequence := 0
	var dx := 0.0
	var dz := 0.0
	var jump := false
	# The ticks it was given (more than one when a frame came late).
	var ticks := 1
	var before := Vector3.ZERO
	# Where each of its ticks left the body, and the body after the last.
	var reached := PackedVector3Array()
	var after: DeckWalk.Body = null


# How many times the server's word moved the body (the probe reads it).
var corrections := 0

var _deck: DeckWalk = null
var _body := DeckWalk.Body.new()
# Where the last tick began: the picture goes from there to the body's place.
var _from := Vector3.ZERO
# What the picture still owes to the server's word.
var _off := Vector3.ZERO
var _steps: Array[Step] = []


func _init(deck: DeckWalk, at: Vector3) -> void:
	_deck = deck
	_body.pos = at
	_from = at


# Whether the body is in a jump or a fall.
func airborne() -> bool:
	return _body.airborne


# Where the body is on the deck, as the last Move left it.
func at() -> Vector3:
	return _body.pos


# Where to draw the body, `ahead` (0 to 1) of the way through this tick.
func drawn(ahead: float) -> Vector3:
	return _from.lerp(_body.pos, clampf(ahead, 0.0, 1.0)) + _off


# Move `sequence` goes out: along `dir` (in the deck's frame, no longer than 1)
# at `speed`, jumping or not. `late` is how many server ticks went by with no
# Move of their own before it (a frame that took longer than a tick): the
# server gave those to the Move before. Whether the body jumped.
func take(sequence: int, dir: Vector3, speed: float, jump: bool, late: int = 0) -> bool:
	if not _steps.is_empty():
		var last: Step = _steps[-1]
		for _i in mini(late, MAX_TICKS - last.ticks):
			last.ticks += 1
			_deck.step(_body, last.dx, last.dz, false, TICK_SECS)
			last.reached.append(_body.pos)
		last.after = _body.copy()
	_from = _body.pos
	var s := Step.new()
	s.sequence = sequence
	s.dx = dir.x * speed * TICK_SECS
	s.dz = dir.z * speed * TICK_SECS
	s.jump = jump
	s.before = _body.pos
	var jumped := _deck.step(_body, s.dx, s.dz, jump, TICK_SECS)
	s.reached.append(_body.pos)
	s.after = _body.copy()
	_steps.append(s)
	if _steps.size() > RING_SIZE:
		_steps.pop_front()
	return jumped


# A rendered frame: the picture pays what it owes.
func settle(delta: float) -> void:
	if _off == Vector3.ZERO:
		return
	_off *= exp(-BLEND_RATE * delta)
	if _off.length_squared() < 0.000001:
		_off = Vector3.ZERO


# The server had the body at `pos` once it had taken Move `sequence`.
func observe(sequence: int, pos: Vector3) -> void:
	var i := _steps.size() - 1
	while i >= 0 and _steps[i].sequence != sequence:
		i -= 1
	if i < 0:
		# A Move made for somewhere else (a seat, the ground), or one answered
		# already.
		return
	# The step before it stays: the next answer is judged by its neighbours.
	for _k in i - 1:
		_steps.pop_front()
	i = mini(i, 1)
	var off := INF
	var travel := 0.0
	for k in range(maxi(i - 1, 0), mini(i + 2, _steps.size())):
		var s: Step = _steps[k]
		var here := s.before
		off = minf(off, here.distance_to(pos))
		for there in s.reached:
			off = minf(off, there.distance_to(pos))
			travel = maxf(travel, here.distance_to(there))
			here = there
	if off <= maxf(DEAD_TICKS * travel, STILL_DEAD_BAND):
		return
	corrections += 1
	_put_right(i, pos)


# The server's word on step `i`, and every Move since walked again from there.
func _put_right(i: int, pos: Vector3) -> void:
	var was := _body.pos
	var s: Step = _steps[i]
	var body := s.after.copy()
	if absf(body.pos.y - pos.y) > LEVEL:
		# The server says where the body is and not whether it stands: it
		# does on a floor or on the edge of a top part of it is over, and
		# anywhere else it is in the jump or fall this body made (or, when
		# this body thought it stood, one from the floor under it).
		var p := Vector2(pos.x, pos.z)
		var under := _deck.floor_at(p, pos.y + LEVEL)
		var edge := _deck.solids.top_under(p, DeckWalk.BODY_RADIUS, pos.y + LEVEL)
		if absf(pos.y - under) <= LEVEL or (not is_nan(edge) and absf(pos.y - edge) <= LEVEL):
			# (But a body this one had going up is not stood there: a jump up
			# a step is taken as a jump, so the server lifts a rising body
			# onto the top it came over and it goes on up from there
			# (`DeckWalk._vertical`). Stood on the step, it was pulled down
			# and up again by every answer until the server's jump landed.)
			if not (body.airborne and body.vy > 0.0):
				body.stand()
		elif not body.airborne:
			body.airborne = true
			body.vy = 0.0
			body.from_y = under
	body.pos = pos
	s.reached = PackedVector3Array([pos])
	s.ticks = 1
	s.after = body.copy()
	for k in range(i + 1, _steps.size()):
		var next: Step = _steps[k]
		next.before = body.pos
		next.reached.clear()
		for tick in next.ticks:
			_deck.step(body, next.dx, next.dz, next.jump and tick == 0, TICK_SECS)
			next.reached.append(body.pos)
		next.after = body.copy()
	_body = body
	var moved := _body.pos - was
	_from += moved
	_off -= moved
	if _off.length() > SNAP:
		_off = Vector3.ZERO
