class_name DeckWalk
extends RefCounted

# A body's step on a vehicle's deck (docs/design/vehicles.md, slice 1c): the
# client's copy of the server's `world/decks.rs`. The server moves everyone on
# a deck; this body takes the same step for itself so it answers the keys at
# once (scripts/deck_walker.gd). Held to the server's by its own answers,
# replayed (tools/check_deck_step.gd), and the decks' numbers by
# tools/check_vehicle_lockstep.gd.
#
# Everything is in the vehicle's own frame: +x to its right, -z ahead, y up
# from the base of its hull. The body's place in the world is worked out from
# the vehicle's pose afterwards, so nothing the vehicle does moves anyone on it.
#
# The step is the walk on the ground over a flat floor: the zone's own solids
# rule (ZoneObstacles), the same step up, the same jump and fall. Three things
# are a deck's own: a wall nobody crosses stands round its outline at any
# height; a fall costs nothing; and a body stays up on a thing's top until no
# part of it is over that thing, and then falls beside it.
#
# On its feet a body stands on something: the deck's floor, or the top of a
# thing part of it is over. Its side may be over a top within a step above its
# feet (that is how a bench is walked onto); when it comes down past where that
# is still a step, with nothing under it to hold it up, the thing is a wall to
# it and it is put out of its side, by as far as it was into it and no further.

# The server's numbers (world/fall.rs, decks.rs, terrain.rs), held to it by
# tools/check_constant_lockstep.gd.
const GRAVITY := 20.0
const JUMP_SPEED := 7.0
const FLOOR_MAX_ANGLE_DEG := 55.0
const FLOOR_SNAP_LENGTH := 0.5
const SAFE_DROP := 2.0
# Two heights this near are one: a body a hair under a top stands on it.
const LEVEL_EPS := 0.001
const WALL_THICK := 1.0
const WALL_UNDER := 1.0
const WALL_OVER := 100.0

const BODY_RADIUS := ZoneObstacles.BODY_RADIUS
const BODY_HEIGHT := ZoneObstacles.BODY_HEIGHT
const STEP_UP := ZoneObstacles.STEP_UP

# A post's outline round its middle, as shares of its radius: written out, not
# worked out with a cosine, so this and the server build the same prism.
const OCTAGON: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.70710677, 0.70710677), Vector2(0.0, 1.0), Vector2(-0.70710677, 0.70710677),
	Vector2(-1.0, 0.0), Vector2(-0.70710677, -0.70710677), Vector2(0.0, -1.0), Vector2(0.70710677, -0.70710677),
]


# A body on a deck: where its feet are, and its jump or fall.
class Body extends RefCounted:
	var pos := Vector3.ZERO
	var airborne := false
	var vy := 0.0
	# Where it left its footing, for the jump or fall it is in.
	var from_y := 0.0

	func copy() -> Body:
		var b := Body.new()
		b.pos = pos
		b.airborne = airborne
		b.vy = vy
		b.from_y = from_y
		return b

	func stand() -> void:
		airborne = false
		vy = 0.0
		from_y = 0.0

	# Takes another's place and state.
	func take(other: Body) -> void:
		pos = other.pos
		airborne = other.airborne
		vy = other.vy
		from_y = other.from_y


# The deck's solids under the zone's own rule. A deck has a few dozen in two or
# three of the rule's cells, and a body meets three of them, so the ones nowhere
# near it are left out first: a push moves a body by less than NEAR, so the
# answer is the one the whole list would give.
class Solids extends ZoneObstacles:
	const NEAR := 1.0
	var _lo := PackedVector2Array()
	var _hi := PackedVector2Array()

	func add(flags: int, base: float, top: float, corners: PackedFloat32Array) -> void:
		_add(flags, base, top, 1.0, corners)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in corners.size() / 2:
			var c := Vector2(corners[2 * k], corners[2 * k + 1])
			lo = lo.min(c)
			hi = hi.max(c)
		_lo.append(lo)
		_hi.append(hi)

	func walk_near(p: Vector2, reach: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var far := reach + NEAR
		for i in _lo.size():
			if p.x + far >= _lo[i].x and p.x - far <= _hi[i].x and p.y + far >= _lo[i].y and p.y - far <= _hi[i].y:
				out.append(i)
		return out


var floor_y := 0.0
var solids := Solids.new()
var _outline := PackedVector2Array()
# How many of `solids` stand on the deck (the rest are the wall round it).
var _standing := 0

static var _by_kind: Dictionary = {}


# The deck of a vehicle kind (a row of VehicleDefinitions), built once; null for
# a kind with none.
static func of(kind: Dictionary) -> DeckWalk:
	if not VehicleDefinitions.has_deck(kind):
		return null
	var id := String(kind["id"])
	if not _by_kind.has(id):
		_by_kind[id] = DeckWalk.new(VehicleDefinitions.deck_of(kind))
	return _by_kind[id]


# A deck from its table (`floor`, `outline`, `boxes`, `posts`).
func _init(table: Dictionary) -> void:
	floor_y = float(table["floor"])
	for c in table["outline"]:
		_outline.append(Vector2(c[0], c[1]))
	for b in table.get("boxes", []):
		solids.add(_flags(b[5]), b[4], b[5], PackedFloat32Array([b[0], b[1], b[2], b[1], b[2], b[3], b[0], b[3]]))
	for p in table.get("posts", []):
		var corners := PackedFloat32Array()
		for c in OCTAGON:
			corners.append(p[0] + c.x * p[2])
			corners.append(p[1] + c.y * p[2])
		solids.add(_flags(p[4]), p[3], p[4], corners)
	_standing = solids.size()
	# The wall: outside each edge, along the whole of it.
	for k in _outline.size():
		var a := _outline[k]
		var b := _outline[(k + 1) % _outline.size()]
		var e := b - a
		var n := Vector2(e.y, -e.x) / e.length() * WALL_THICK
		solids.add(ZoneObstacles.FLAG_WALK, floor_y - WALL_UNDER, floor_y + WALL_OVER,
				PackedFloat32Array([b.x, b.y, a.x, a.y, a.x + n.x, a.y + n.y, b.x + n.x, b.y + n.y]))


# What can be stood on is what a body falls off unhurt; anything taller is a wall.
func _flags(top: float) -> int:
	return ZoneObstacles.FLAG_WALK | (ZoneObstacles.FLAG_STAND if top - floor_y <= SAFE_DROP else 0)


# How many things stand on the deck.
func standing() -> int:
	return _standing


# Whether a body with its middle at `p` is wholly on the deck.
func holds(p: Vector2) -> bool:
	return depth(p) >= BODY_RADIUS - 2.0 * ZoneObstacles.FREE_SLACK


# How far inside the outline a point is; negative outside.
func depth(p: Vector2) -> float:
	var out := INF
	for k in _outline.size():
		var a := _outline[k]
		var e := _outline[(k + 1) % _outline.size()] - a
		out = minf(out, (e.x * (p.y - a.y) - e.y * (p.x - a.x)) / e.length())
	return out


# The floor under a body's middle: the top of the highest thing there it could
# stand on, no higher than `max_y`, or the deck's own floor.
func floor_at(p: Vector2, max_y: float) -> float:
	var top := solids.stand_top(p, max_y)
	return floor_y if is_nan(top) else maxf(top, floor_y)


# The heights a body fills with its feet at `y`, for the solids rule: a step up
# on its feet; in the air none, but for what it could have stepped onto where it
# jumped, until it comes down past there. (`from_y` is where the body left its
# footing, for as long as it is in the air: `_come_to` keeps it so.)
static func span(body: Body, y: float) -> Vector2:
	if not body.airborne:
		return Vector2(y, STEP_UP)
	if y >= body.from_y:
		return Vector2(y, maxf(body.from_y + STEP_UP - y, 0.0))
	return Vector2(y, 0.0)


# One step of a body on the deck: across it by (dx, dz), into the air when it
# asks to `jump` and is not in it already, up onto a top within a step, down
# after one, or on with its fall. Whether it jumped.
func step(body: Body, dx: float, dz: float, jump: bool, dt: float) -> bool:
	dt = maxf(dt, 0.0) if is_finite(dt) else 0.0
	if not (is_finite(dx) and is_finite(dz)):
		dx = 0.0
		dz = 0.0
	var from := body.pos
	var here := Vector2(from.x, from.z)
	var jumped := jump and not body.airborne
	if jumped:
		body.airborne = true
		body.vy = JUMP_SPEED
		body.from_y = from.y
	var start := body.copy()
	var filled := span(start, from.y)
	var to := _walk(here, Vector2(from.x + dx, from.z + dz), filled)
	var got := _come_to(start, to, dt)
	if got.failed:
		# It would come down against the side of something it was part-way
		# onto with nothing under it to hold it up: that is a wall to it now,
		# and it is put out of it, by as far as it was into it and no further
		# than its own radius.
		var out := solids._settle(got.at, BODY_RADIUS, ZoneObstacles.PASSES, got.low)
		if got.at.distance_to(out) <= BODY_RADIUS + ZoneObstacles.FREE_SLACK and holds(out) \
				and solids.is_free_at(out, BODY_RADIUS, got.low) and solids.is_free_at(out, BODY_RADIUS, filled):
			got = _come_to(start, out, dt)
	if got.failed:
		# No room beside it either: it does not go across, and comes down where
		# it is if it can.
		got = _come_to(start, here, dt)
	if got.failed:
		# Wedged: it stays as it is.
		start.pos = from
		start.stand()
		got.body = start
	body.take(got.body)
	return jumped


# What `_come_to` answers: the body where the step leaves it, or, when it would
# come down where it has no room and nothing under it holds it up, where that
# is (`at`) and what it would fill there (`low`).
class Came extends RefCounted:
	var body: Body = null
	var failed := false
	var at := Vector2.ZERO
	var low := Vector2.ZERO


# The rest of a step, for a body that began it as `start` and is now across the
# deck at `to`: up onto a top within a step, down after one, or on with its
# jump or fall.
func _come_to(start: Body, to: Vector2, dt: float) -> Came:
	var body := start.copy()
	var from := start.pos
	var here := Vector2(from.x, from.z)
	var filled := span(body, from.y)
	var under := floor_at(to, from.y + filled.y)
	# A step up under something that hangs too low for the head is not taken.
	if under > from.y and _too_low(to, under, from.y):
		to = here
		under = floor_at(here, from.y)
	# Where it left its footing, for a body in the air already.
	var was_airborne := body.airborne
	var left_at := body.from_y
	var y := _vertical(body, from.y, under, here.distance_to(to), dt)
	# The fall rule raises `from_y` as a body rises; here it stays where the
	# body left its footing (the server's `Deck::come_to` says why).
	if body.airborne:
		body.from_y = left_at if was_airborne else from.y
	if y > from.y and body.airborne:
		# Going up, the head stops under what hangs over it.
		var hangs := solids.ceiling(to, BODY_RADIUS, from.y + BODY_HEIGHT)
		if not is_nan(hangs) and y + BODY_HEIGHT > hangs:
			y = maxf(hangs - BODY_HEIGHT, from.y)
			body.vy = minf(body.vy, 0.0)
	var came := Came.new()
	if y < from.y:
		var after := span(body, y)
		if not solids.is_free_at(to, BODY_RADIUS, after):
			# Part of it is still over what it stood on, or over what it is
			# coming down beside: it stands on the edge of that.
			var edge := _edge_under(to, from.y, y)
			if is_nan(edge):
				came.failed = true
				came.at = to
				came.low = after
				return came
			y = edge
			body.stand()
	body.pos = Vector3(to.x, y, to.y)
	came.body = body
	return came


func _too_low(p: Vector2, feet: float, from_y: float) -> bool:
	var hangs := solids.ceiling(p, BODY_RADIUS, from_y + BODY_HEIGHT)
	return not is_nan(hangs) and feet + BODY_HEIGHT > hangs


# Across the deck, sliding along what it meets and never off it. A body found
# inside something spends the step getting out, as far as it overlaps.
func _walk(here: Vector2, want: Vector2, filled: Vector2) -> Vector2:
	if not solids.is_free_at(here, BODY_RADIUS, filled):
		var out := solids._settle(here, BODY_RADIUS, ZoneObstacles.PASSES, filled)
		return out if solids.is_free_at(out, BODY_RADIUS, filled) and holds(out) else here
	var to := solids.resolve_at(here, want, BODY_RADIUS, filled)
	return to if holds(to) else here


# One tick of up and down over a flat floor (the server's `fall::vertical_step`).
func _vertical(body: Body, y: float, under: float, across: float, dt: float) -> float:
	if not body.airborne:
		if under >= y - (across * tan(deg_to_rad(FLOOR_MAX_ANGLE_DEG)) + FLOOR_SNAP_LENGTH):
			return under
		body.airborne = true
		body.vy = 0.0
		body.from_y = y
	body.from_y = maxf(body.from_y, y)
	var next := y + body.vy * dt - 0.5 * GRAVITY * dt * dt
	body.vy -= GRAVITY * dt
	if next <= under:
		body.stand()
		return under
	return next


# The height a body stays up at when it would come down from `from` to `to` and
# part of it is over something between: the top of the highest such thing, where
# it has room standing there. NAN when nothing under it holds it up. (It stands
# on the top itself, not half a metre under it where a body on its feet may
# still be.)
func _edge_under(p: Vector2, from: float, to: float) -> float:
	var top := solids.top_under(p, BODY_RADIUS, from + LEVEL_EPS)
	if is_nan(top) or top <= to or not solids.is_free_at(p, BODY_RADIUS, Vector2(top, STEP_UP)):
		return NAN
	return top
