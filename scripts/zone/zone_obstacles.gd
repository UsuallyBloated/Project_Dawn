class_name ZoneObstacles
extends RefCounted

# What stands in a body's way in the zone, and the rule for it. The client's
# copy of the server's `world/obstacles.rs`: the same data file, the same
# rule, the same numbers, so the body drawn here stops where the server stops
# it (the server moves every player; this is the prediction).
#
# The data (data/zone_obstacles.bin, written by tools/export_obstacles.gd) is
# a list of prisms. A prism is one solid of the scenery seen from above: a
# convex outline in world x and z, with the height of its lowest and highest
# point. Each carries flags:
#   WALK   it stands in a body's way, from its underside up, as a column: a
#          body walks under one whose underside is above its head, and never
#          over one that is not a floor (docs/design/standing_on_scenery.md).
#   STAND  its top is a flat floor (a deck, a step, a dais): a body on foot
#          steps onto it from STEP_UP below and stands on it. Only with WALK.
#   SIGHT  it blocks a line of sight where the line passes through the
#          outline between its base and its top.
#   DOOR   it is a door's shut leaf (always with the other three): a solid
#          like any other while the door is shut, and not there while it
#          stands open. A door's number is its place among the file's door
#          prisms, so the server's numbers and these are the same; which stand
#          open is the server's word, passed on by ZoneDoors (`set_open`).
#
# A body's span, for the walking rule, is a Vector2: its feet's height and how
# far over them a floor may be and still be stepped onto (STEP_UP on foot, what
# is left of that over the floor below in the air: `over_floor`). COLUMN (feet at
# minus infinity) is the old rule, every solid a column: what a question with no
# body in it asks.
#
# The rule (`resolve`): a step is taken in short pieces; after each, a body
# whose centre is inside a WALK outline grown by the body's radius is moved
# out the shortest way, which keeps the part of the step along the surface
# and drops the part into it: a slide. A piece that cannot be settled ends
# the step where the body last stood free.
#
# Every constant marked "lockstep" is held equal to the server's by
# tools/check_constant_lockstep.gd, and the rule itself is held to the
# server's by tools/check_obstacle_rule.gd (the server's own answers, replayed).

const FILE_PATH := "res://data/zone_obstacles.bin"

# The file: a 12-byte header (magic, version, prism count, little-endian u32),
# then 32-bit floats (per prism: flags, base, top, sight scale, corner count,
# then x and z of each corner, counter-clockwise), then the SHA-256 of
# everything before it.
const MAGIC := 0x424F4450  # "PDOB"
const VERSION := 3
const HEADER_BYTES := 12
const HASH_BYTES := 32
const FLAG_WALK := 1
const FLAG_SIGHT := 2
const FLAG_STAND := 4
const FLAG_DOOR := 8

# The rule's numbers (lockstep with world/obstacles.rs).
const BODY_RADIUS := 0.4
const BODY_HEIGHT := 2.0
const STEP_UP := 0.5
const COLUMN := Vector2(-INF, 0.0)
const CELL := 8.0
const SUBSTEP := 0.1
const PIECE_STRETCH := 1.5
const PASSES := 4
const CLEAR_PASSES := 16
const CLEAR_RING_STEP := 0.25
const CLEAR_RINGS := 160
# The directions tried on each ring, written out (not computed with a cosine)
# so this and every build of the server try exactly the same points. Sixteen
# ways round the compass, to two places: directions to look in.
const CLEAR_SPOKES: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.92, 0.38), Vector2(0.7, 0.7), Vector2(0.38, 0.92),
	Vector2(0.0, 1.0), Vector2(-0.38, 0.92), Vector2(-0.7, 0.7), Vector2(-0.92, 0.38),
	Vector2(-1.0, 0.0), Vector2(-0.92, -0.38), Vector2(-0.7, -0.7), Vector2(-0.38, -0.92),
	Vector2(0.0, -1.0), Vector2(0.38, -0.92), Vector2(0.7, -0.7), Vector2(0.92, -0.38),
]
const ESCAPE_REACH := 4.0
const ESCAPE_NEED := 3.0
const ESCAPE_CELL := 0.25
const FREE_SLACK := 0.001
const DEFLECT_EPS := 0.0001
const WEDGE_REACH := 1.2
const WEDGE_RING_STEP := 0.1
const WEDGE_RING_GROWTH := 0.15
const OVER_SLACK := 0.0005

# Past this many grid cells under a sight line, every prism is tested instead.
const SIGHT_CELL_LIMIT := 1024

# A body asks about the same few metres some ten times a frame, and a street of
# furnished houses holds hundreds of solids to a grid cell, so the WALK prisms
# within this far of the last place asked about are kept to hand (`_walk_in`).
const LOCAL_MARGIN := 2.0
# A question about more ground than this is not kept.
const LOCAL_LIMIT := 10.0

var _flags := PackedInt32Array()
var _base := PackedFloat32Array()
var _top := PackedFloat32Array()
var _scale := PackedFloat32Array()
# Where prism i's corners start in `_pts` (pairs of x, z), and how many it has.
var _first := PackedInt32Array()
var _count := PackedInt32Array()
var _pts := PackedFloat32Array()
# The corners drawn in towards the outline's middle by the prism's sight
# scale: what a line of sight is tested against.
var _sight_pts := PackedFloat32Array()
# The box round prism i's outline, so one far from a question is passed over
# without a look at its corners.
var _lo := PackedVector2Array()
var _hi := PackedVector2Array()
# The prism of each door by its number, the number by the prism, and whether it
# stands open (1) or shut (0).
var _doors := PackedInt32Array()
var _door_of: Dictionary = {}
var _open := PackedByteArray()
# While true, `meets` answers as if every door stood open (the server's
# `Span::past_doors`): set for the length of one question, `can_leave_at`.
var _past_doors := false
# The WALK prisms kept to hand and the box they are whole for (LOCAL_MARGIN).
var _local := PackedInt32Array()
var _local_lo := Vector2(INF, INF)
var _local_hi := Vector2(-INF, -INF)
var _walk_cells: Dictionary = {}
var _sight_cells: Dictionary = {}
var _sight_all := PackedInt32Array()
var _hash_hex := ""

# Whether the last `resolve` was turned aside or stopped by anything.
var last_deflected := false

static var _shared: ZoneObstacles
static var _shared_tried := false


# The zone's obstacles as the running game uses them: read once from the
# exported file. Null, with an error logged, when the file is missing or
# damaged: the body then stops at nothing here while the server still stops
# it, which shows as being pulled back at every tree, so a build without the
# file is a broken build (tools/check_obstacle_lockstep.gd, EXPORT).
static func shared() -> ZoneObstacles:
	if not _shared_tried:
		_shared_tried = true
		var problem: Array = []
		_shared = load_file(FILE_PATH, problem)
		if _shared == null:
			push_error("ZoneObstacles: %s. Nothing in the zone will stop this client's body." % ", ".join(problem))
		# In the log beside the build stamp: the server's boot line prints the
		# same twelve digits for its copy, so a client and a server holding
		# different obstacles can be told apart from two logs. (The autoload
		# is looked up, never named: tools load this script with no autoloads.)
		var tree := Engine.get_main_loop() as SceneTree
		var debug_log: Node = tree.root.get_node_or_null("/root/DebugLog") if tree != null else null
		if debug_log != null:
			if _shared != null:
				debug_log.info("ZoneObstacles: %d prisms, hash %s" % [_shared.size(), _shared.hash_hex()])
			else:
				debug_log.error("ZoneObstacles: %s" % ", ".join(problem))
	return _shared


# --- Loading -------------------------------------------------------------

# The zone's obstacles from the exported file, or null (with the reason in
# `problem`) when the file is missing or damaged.
static func load_file(path: String = FILE_PATH, problem: Array = []) -> ZoneObstacles:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		problem.append("%s is missing or empty" % path)
		return null
	return from_bytes(bytes, problem)


static func from_bytes(bytes: PackedByteArray, problem: Array = []) -> ZoneObstacles:
	if bytes.size() < HEADER_BYTES + HASH_BYTES or (bytes.size() - HEADER_BYTES - HASH_BYTES) % 4 != 0:
		problem.append("the obstacle data is %d bytes: not a whole file" % bytes.size())
		return null
	if bytes.decode_u32(0) != MAGIC or bytes.decode_u32(4) < 1 or bytes.decode_u32(4) > VERSION:
		problem.append("the obstacle data has the wrong magic or version")
		return null
	var body_end := bytes.size() - HASH_BYTES
	var digest := sha256(bytes.slice(0, body_end))
	if digest != bytes.slice(body_end):
		problem.append("the obstacle data does not match its own hash (edited by hand, or cut short)")
		return null
	var out := ZoneObstacles.new()
	out._hash_hex = digest.hex_encode().substr(0, 12)
	var declared := bytes.decode_u32(8)
	var f := bytes.slice(HEADER_BYTES, body_end).to_float32_array()
	var i := 0
	while i < f.size():
		if i + 5 > f.size():
			problem.append("the obstacle data ends inside a prism")
			return null
		var flags := f[i]
		if flags != floorf(flags) or flags < 1.0 or flags > 15.0 \
				or (int(flags) & FLAG_STAND != 0 and int(flags) & FLAG_WALK == 0) \
				or (int(flags) & FLAG_DOOR != 0 and int(flags) != 15):
			problem.append("a prism has flags %s" % flags)
			return null
		var n := int(f[i + 4])
		if n < 3 or i + 5 + 2 * n > f.size():
			problem.append("a prism has %d corners" % n)
			return null
		out._add(int(f[i]), f[i + 1], f[i + 2], f[i + 3], f.slice(i + 5, i + 5 + 2 * n))
		i += 5 + 2 * n
	if out.size() != declared:
		problem.append("the obstacle data declares %d prisms and holds %d" % [declared, out.size()])
		return null
	return out


static func sha256(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


# One prism as the file holds it (see the header): the bytes of its floats.
static func encode_prism(flags: int, base: float, top: float, sight_scale: float, corners: PackedVector2Array) -> PackedFloat32Array:
	var f := PackedFloat32Array([float(flags), base, top, sight_scale, float(corners.size())])
	for c in corners:
		f.append(c.x)
		f.append(c.y)
	return f


# A whole file from every prism's floats laid end to end.
static func encode_file(prism_count: int, floats: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(HEADER_BYTES)
	bytes.encode_u32(0, MAGIC)
	bytes.encode_u32(4, VERSION)
	bytes.encode_u32(8, prism_count)
	bytes.append_array(floats.to_byte_array())
	bytes.append_array(sha256(bytes))
	return bytes


func _add(flags: int, base: float, top: float, sight_scale: float, corners: PackedFloat32Array) -> void:
	var index := _flags.size()
	var n := corners.size() / 2
	_flags.append(flags)
	_base.append(base)
	_top.append(top)
	_scale.append(sight_scale)
	_first.append(_pts.size())
	_count.append(n)
	_pts.append_array(corners)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var mid := Vector2.ZERO
	for k in n:
		var c := Vector2(corners[2 * k], corners[2 * k + 1])
		lo = lo.min(c)
		hi = hi.max(c)
		mid += c
	mid /= n
	for k in n:
		_sight_pts.append(mid.x + (corners[2 * k] - mid.x) * sight_scale)
		_sight_pts.append(mid.y + (corners[2 * k + 1] - mid.y) * sight_scale)
	_lo.append(lo)
	_hi.append(hi)
	if flags & FLAG_DOOR:
		_door_of[index] = _doors.size()
		_doors.append(index)
		_open.append(0)
	for cz in range(_cell(lo.y), _cell(hi.y) + 1):
		for cx in range(_cell(lo.x), _cell(hi.x) + 1):
			var key := Vector2i(cx, cz)
			if flags & FLAG_WALK:
				if not _walk_cells.has(key):
					_walk_cells[key] = PackedInt32Array()
				_walk_cells[key].append(index)
			if flags & FLAG_SIGHT:
				if not _sight_cells.has(key):
					_sight_cells[key] = PackedInt32Array()
				_sight_cells[key].append(index)
	if flags & FLAG_SIGHT:
		_sight_all.append(index)


static func _cell(v: float) -> int:
	return int(floor(v / CELL))


# --- Reading -------------------------------------------------------------

func size() -> int:
	return _flags.size()


# The first twelve hex digits of the file's SHA-256: what the server's boot
# line prints for its own copy.
func hash_hex() -> String:
	return _hash_hex


func flags_of(i: int) -> int:
	return _flags[i]


func base_of(i: int) -> float:
	return _base[i]


func top_of(i: int) -> float:
	return _top[i]


func corners_of(i: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in _count[i]:
		out.append(Vector2(_pts[_first[i] + 2 * k], _pts[_first[i] + 2 * k + 1]))
	return out


# --- Doors ---------------------------------------------------------------

func door_count() -> int:
	return _doors.size()


# The prism that is door `id`'s shut leaf, or -1 for an id no door has.
func door_prism(id: int) -> int:
	return _doors[id] if id >= 0 and id < _doors.size() else -1


# The middle of door `id`'s shut leaf over the ground, and its foot's height.
func door_middle(id: int) -> Vector3:
	var i := _doors[id]
	var sum := Vector2.ZERO
	for c in corners_of(i):
		sum += c
	sum /= _count[i]
	return Vector3(sum.x, _base[i], sum.y)


func is_open(id: int) -> bool:
	return id >= 0 and id < _open.size() and _open[id] != 0


# The server's word on door `id` (ZoneDoors). Nothing else moves one.
func set_open(id: int, open: bool) -> void:
	if id >= 0 and id < _open.size():
		_open[id] = 1 if open else 0


# Whether prism i is the leaf of a door that stands open, and so is not there.
func _is_open_leaf(i: int) -> bool:
	return _flags[i] & FLAG_DOOR != 0 and _open[_door_of[i]] != 0


# --- What is near ----------------------------------------------------------

# The WALK prisms whose outline comes within `reach` of `p`, lowest index first.
func walk_near(p: Vector2, reach: float) -> PackedInt32Array:
	return _walk_in(p.x - reach, p.y - reach, p.x + reach, p.y + reach)


# The WALK prisms whose outline's box touches the box from (x0, z0) to
# (x1, z1), lowest index first: from the ones kept to hand when they cover it.
func _walk_in(x0: float, z0: float, x1: float, z1: float) -> PackedInt32Array:
	if _walk_cells.is_empty():
		return PackedInt32Array()
	var held := _local
	if x0 < _local_lo.x or z0 < _local_lo.y or x1 > _local_hi.x or z1 > _local_hi.y:
		if x1 - x0 > LOCAL_LIMIT or z1 - z0 > LOCAL_LIMIT:
			held = _gather(_walk_cells, x0, z0, x1, z1)
		else:
			_local_lo = Vector2(x0 - LOCAL_MARGIN, z0 - LOCAL_MARGIN)
			_local_hi = Vector2(x1 + LOCAL_MARGIN, z1 + LOCAL_MARGIN)
			_local = _touching(_gather(_walk_cells, _local_lo.x, _local_lo.y, _local_hi.x, _local_hi.y),
				_local_lo.x, _local_lo.y, _local_hi.x, _local_hi.y)
			held = _local
	return _touching(held, x0, z0, x1, z1)


# Those of `prisms` whose outline's box touches the box from (x0, z0) to (x1, z1).
func _touching(prisms: PackedInt32Array, x0: float, z0: float, x1: float, z1: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in prisms:
		var hi := _hi[i]
		if hi.x < x0 or hi.y < z0:
			continue
		var lo := _lo[i]
		if lo.x <= x1 and lo.y <= z1:
			out.append(i)
	return out


# The WALK prisms near `p` that stand in the way of a body filling `span`.
func walk_near_span(p: Vector2, reach: float, span: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in walk_near(p, reach):
		if meets(i, span):
			out.append(i)
	return out


# The span of a body in the air with its feet at `feet` over a floor at
# `floor_y`: what it would step over standing there is no wall to it on its way
# up from there or down to it (the server's `Span::over_floor`).
static func over_floor(feet: float, floor_y: float) -> Vector2:
	var up := floor_y + STEP_UP - feet
	return Vector2(feet, up + OVER_SLACK if up > 0.0 else 0.0)


# Whether prism i stands in the way of a body filling `span`: its underside
# below the body's head, and then, for a standable prism, its top more than
# the span's step over the feet; any other prism is a column from its
# underside up, however high the feet. Every prism meets COLUMN, and a span
# that is not a number. The leaf of a door that stands open meets nothing.
func meets(i: int, span: Vector2) -> bool:
	if _flags[i] & FLAG_DOOR != 0 and (_past_doors or _open[_door_of[i]] != 0):
		return false
	if not (is_finite(span.x) and is_finite(span.y)):
		return true
	if _base[i] >= span.x + BODY_HEIGHT - OVER_SLACK:
		return false
	return _flags[i] & FLAG_STAND == 0 or _top[i] > span.x + span.y


# The highest top of a standable prism whose outline holds `p`, no higher than
# `max_y`: the floor a body over `p` could stand on besides the ground. NAN
# where there is none (and for a point or a height that is not a number).
func stand_top(p: Vector2, max_y: float) -> float:
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(max_y)):
		return NAN
	var best := NAN
	for i in walk_near(p, 0.0):
		if _flags[i] & FLAG_STAND == 0 or _top[i] > max_y or not _holds(i, p) or _is_open_leaf(i):
			continue
		if is_nan(best) or _top[i] > best:
			best = _top[i]
	return best


# The highest top of a standable prism that any part of a body of `radius` at
# `p` is over, no higher than `max_y`: what holds a body up by its edge, where a
# rule keeps one up on a thing until no part of it is over that thing (a deck's:
# scripts/deck_walk.gd). "Over" is `is_free_at`'s overlap. NAN where there is
# none.
func top_under(p: Vector2, radius: float, max_y: float) -> float:
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(max_y) and is_finite(radius)):
		return NAN
	var best := NAN
	for i in walk_near(p, radius):
		if _flags[i] & FLAG_STAND == 0 or _top[i] > max_y or not _blocks(i, p, radius - FREE_SLACK) \
				or _is_open_leaf(i):
			continue
		if is_nan(best) or _top[i] > best:
			best = _top[i]
	return best


# The lowest underside of a WALK prism over any part of a body of `radius` at
# `p`, at or above `above` (or the hair under it that `meets` allows): the
# ceiling over the body. NAN where nothing hangs over it.
func ceiling(p: Vector2, radius: float, above: float) -> float:
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(above) and is_finite(radius)):
		return NAN
	var best := NAN
	for i in walk_near(p, radius):
		if _base[i] < above - OVER_SLACK or not _blocks(i, p, radius) or _is_open_leaf(i):
			continue
		if is_nan(best) or _base[i] < best:
			best = _base[i]
	return best


# Whether prism i's outline holds the point (its edge included).
func _holds(i: int, q: Vector2) -> bool:
	var first := _first[i]
	var n := _count[i]
	var a := Vector2(_pts[first + 2 * (n - 1)], _pts[first + 2 * (n - 1) + 1])
	for k in n:
		var b := Vector2(_pts[first + 2 * k], _pts[first + 2 * k + 1])
		var e := b - a
		if (q - a).dot(Vector2(e.y, -e.x)) > 0.0:
			return false
		a = b
	return true


# Every prism, of either kind, with a corner's cell inside the box from
# (x0, z0) to (x1, z1): what the dev outline view draws.
func prisms_near(x0: float, z0: float, x1: float, z1: float) -> PackedInt32Array:
	var found := _gather(_walk_cells, x0, z0, x1, z1)
	found.append_array(_gather(_sight_cells, x0, z0, x1, z1))
	found.sort()
	var out := PackedInt32Array()
	for v in found:
		if out.is_empty() or out[out.size() - 1] != v:
			out.append(v)
	return out


func _gather(cells: Dictionary, x0: float, z0: float, x1: float, z1: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	for cz in range(_cell(z0), _cell(z1) + 1):
		for cx in range(_cell(x0), _cell(x1) + 1):
			var held = cells.get(Vector2i(cx, cz))
			if held != null:
				found.append_array(held)
	if found.size() < 2:
		return found
	found.sort()
	var out := PackedInt32Array()
	for v in found:
		if out.is_empty() or out[out.size() - 1] != v:
			out.append(v)
	return out


# --- The walk ------------------------------------------------------------

# Where `p` ends up after prism i has had its say: `p` itself when the body
# (a circle of `radius` round p) is clear of the outline, otherwise p moved
# out the shortest way until it only touches.
func _push_from(i: int, p: Vector2, radius: float) -> Vector2:
	var first := _first[i]
	var n := _count[i]
	var inside := true
	# For a centre inside the outline: the edge it is least far behind.
	var best_d := -INF
	var best_n := Vector2.ZERO
	# For a centre outside it: the nearest point of the outline.
	var near_d2 := INF
	var near := Vector2.ZERO
	var a := Vector2(_pts[first + 2 * (n - 1)], _pts[first + 2 * (n - 1) + 1])
	for k in n:
		var b := Vector2(_pts[first + 2 * k], _pts[first + 2 * k + 1])
		var e := b - a
		var length := e.length()
		if length > 0.0:
			# The outline runs counter-clockwise, so this points out of it.
			var normal := Vector2(e.y, -e.x) / length
			var d := (p - a).dot(normal)
			if d > 0.0:
				inside = false
			if d > best_d:
				best_d = d
				best_n = normal
			var t := clampf((p - a).dot(e) / (length * length), 0.0, 1.0)
			var q := a + e * t
			var d2 := p.distance_squared_to(q)
			if d2 < near_d2:
				near_d2 = d2
				near = q
		a = b
	if inside:
		return p + best_n * (radius - best_d)
	if near_d2 >= radius * radius:
		return p
	var dist := sqrt(near_d2)
	if dist < 0.000001:
		return p + best_n * radius
	return near + (p - near) * (radius / dist)


# Whether a body of `radius` at `p` touches no WALK prism (a millimetre of
# overlap is allowed: a body pushed out to exactly its radius is free).
func is_free(p: Vector2, radius: float) -> bool:
	return is_free_at(p, radius, COLUMN)


# `is_free` for a body filling `span`: only the solids that meet it.
func is_free_at(p: Vector2, radius: float, span: Vector2) -> bool:
	if not (is_finite(p.x) and is_finite(p.y)):
		return false
	for i in walk_near_span(p, radius, span):
		if _blocks(i, p, radius - FREE_SLACK):
			return false
	return true


func _blocks(i: int, p: Vector2, radius: float) -> bool:
	var first := _first[i]
	var n := _count[i]
	var inside := true
	var near_d2 := INF
	var a := Vector2(_pts[first + 2 * (n - 1)], _pts[first + 2 * (n - 1) + 1])
	for k in n:
		var b := Vector2(_pts[first + 2 * k], _pts[first + 2 * k + 1])
		var e := b - a
		var length := e.length()
		if length > 0.0:
			if (p - a).dot(Vector2(e.y, -e.x)) > 0.0:
				inside = false
			var t := clampf((p - a).dot(e) / (length * length), 0.0, 1.0)
			near_d2 = minf(near_d2, p.distance_squared_to(a + e * t))
		a = b
	return inside or near_d2 < radius * radius


# `p` after every nearby prism has pushed it, up to `passes` times over (a
# corner between two solids takes more than one).
func _settle(p: Vector2, radius: float, passes: int, span: Vector2 = COLUMN) -> Vector2:
	for _pass in passes:
		var moved := false
		for i in walk_near_span(p, radius, span):
			var q := _push_from(i, p, radius)
			if q != p:
				moved = true
				p = q
		if not moved:
			break
	return p


# One step of a body of `radius` from `from` towards `to`: where it ends.
# `last_deflected` says whether anything turned it aside or stopped it. With
# nothing near the step, `to` comes back untouched.
func resolve(from: Vector2, to: Vector2, radius: float) -> Vector2:
	return resolve_at(from, to, radius, COLUMN)


# `resolve` for a body filling `span`: a solid whose span does not meet the
# body's is no wall to it (a floor it steps onto, a deck it walks under).
func resolve_at(from: Vector2, to: Vector2, radius: float, span: Vector2) -> Vector2:
	last_deflected = false
	if not (is_finite(from.x) and is_finite(from.y) and is_finite(to.x) and is_finite(to.y)):
		return from
	# With nothing near the step, it is taken whole.
	if _walk_in(minf(from.x, to.x) - radius, minf(from.y, to.y) - radius,
			maxf(from.x, to.x) + radius, maxf(from.y, to.y) + radius).is_empty():
		return to
	if not is_free_at(from, radius, span):
		# Overlapping something: the step is spent getting out. By a graze, the
		# way it came in; wedged, to the nearest room beside it. One with
		# neither stays (the server lets one on foot out: `way_out`).
		var out := _off_a_graze(from, radius, span)
		if is_nan(out.x):
			out = _off_a_wedge(from, radius, span)
		last_deflected = true
		return from if is_nan(out.x) else out
	var whole := to - from
	var length := whole.length()
	if length == 0.0:
		return from
	var pieces := int(floor(length / SUBSTEP)) + 1
	var piece := whole / pieces
	# No piece moves the body much further than it asked to go (the server's
	# PIECE_STRETCH has the reasoning): one that would ends the step.
	var furthest := length / pieces * PIECE_STRETCH + 2.0 * FREE_SLACK
	var p := from
	for _s in pieces:
		var want := p + piece
		var got := _settle(want, radius, PASSES, span)
		if not is_free_at(got, radius, span) or got.distance_squared_to(p) > furthest * furthest:
			last_deflected = true
			return p
		if got.distance_squared_to(want) > DEFLECT_EPS * DEFLECT_EPS:
			last_deflected = true
		p = got
	# Pieces each turned by less than DEFLECT_EPS can add up to a step that
	# ends short of a target inside a solid (the server's resolve has the
	# find); a target that is not free means the step was turned.
	if not last_deflected and not is_free_at(to, radius, span):
		last_deflected = true
	return p


# `p` pushed clear of solids it only grazes: its middle is outside every one of
# them, and the push is no further than the body's radius, so it ends on the
# side it is on. NAN for a body with its middle inside something, or one the
# push does not free.
func _off_a_graze(p: Vector2, radius: float, span: Vector2) -> Vector2:
	for i in walk_near_span(p, radius, span):
		if _holds(i, p):
			return Vector2(NAN, NAN)
	var q := _settle(p, radius, PASSES, span)
	if q.distance_squared_to(p) <= radius * radius and is_free_at(q, radius, span):
		return q
	return Vector2(NAN, NAN)


# The nearest place to `p` a body wedged between solids has room, within
# WEDGE_REACH of it and a radius more: points on widening rings, each pushed clear
# of what it grazes. The straight line there goes through nothing the body is
# wedged against but a solid its middle is already in, and keeps the body's width
# from everything else. NAN where there is none.
func _off_a_wedge(p: Vector2, radius: float, span: Vector2) -> Vector2:
	var against := PackedInt32Array()
	var others := PackedInt32Array()
	for i in walk_near_span(p, WEDGE_REACH + 2.0 * radius, span):
		if not _blocks(i, p, radius - FREE_SLACK):
			others.append(i)
		elif not _holds(i, p):
			against.append(i)
	var r := 0.0
	while r < WEDGE_REACH:
		r += maxf(WEDGE_RING_STEP, r * WEDGE_RING_GROWTH)
		for spoke in CLEAR_SPOKES:
			var c := _settle(p + spoke * r, radius, PASSES, span)
			if c.distance_to(p) <= WEDGE_REACH + radius and is_free_at(c, radius, span) \
					and _goes_past(against, p, c) and _run_clears(others, p, c, radius - FREE_SLACK):
				return c
	return Vector2(NAN, NAN)


# Whether the segment from `a` to `b` goes through none of `prisms`.
func _goes_past(prisms: PackedInt32Array, a: Vector2, b: Vector2) -> bool:
	for i in prisms:
		if _segment_gap(i, a, b) <= 0.0:
			return false
	return true


# Where a body at `p` filling `span` has room: there, or at the end of a push off
# what it only grazes. NAN where it does not fit.
func room_at(p: Vector2, radius: float, span: Vector2) -> Vector2:
	return p if is_free_at(p, radius, span) else _off_a_graze(p, radius, span)


# The tops under a body of `radius` at `p`, its rim counted, that a body can stand
# on: those higher than `over` and no higher than `highest`, the highest first
# (`BodyFloor.under` asks which of them holds it up).
func rim_tops(p: Vector2, radius: float, over: float, highest: float) -> PackedFloat32Array:
	var tops := PackedFloat32Array()
	for i in walk_near(p, radius):
		var top := _top[i]
		if _flags[i] & FLAG_STAND != 0 and top > over and top <= highest and not tops.has(top) \
				and not _is_open_leaf(i) and _blocks(i, p, radius - FREE_SLACK):
			tops.append(top)
	tops.sort()
	tops.reverse()
	return tops


# Whether a body standing free at `p` can walk away from it: a walk of
# ESCAPE_REACH in one of the ring directions ends ESCAPE_NEED or more from
# `p`, or a winding one gets as far (`_winds_away`). False in a gap closed all
# round by solids. Every door counts as open: a body in a room can open its
# door, and is not moved out of the room because it is shut.
func can_leave(p: Vector2, radius: float) -> bool:
	return can_leave_at(p, radius, COLUMN)


func can_leave_at(p: Vector2, radius: float, span: Vector2) -> bool:
	var asked := _past_doors
	_past_doors = true
	var out := _leaves(p, radius, span)
	_past_doors = asked
	return out


func _leaves(p: Vector2, radius: float, span: Vector2) -> bool:
	if walk_near_span(p, radius + ESCAPE_REACH, span).is_empty():
		return true
	for spoke in CLEAR_SPOKES:
		var ended := resolve_at(p, p + spoke * ESCAPE_REACH, radius, span)
		if ended.distance_squared_to(p) >= ESCAPE_NEED * ESCAPE_NEED:
			return true
	return _winds_away(p, radius, span)


# Whether some walk, however winding, takes a body from `p` to a place
# ESCAPE_NEED or more from it: from step to step of a grid of ESCAPE_CELL round
# `p`, eight ways, each a straight run that touches nothing. A room is left by
# its doorway, which no straight walk from most of the room finds.
func _winds_away(p: Vector2, radius: float, span: Vector2) -> bool:
	const REACH := int(ESCAPE_NEED / ESCAPE_CELL) + 1
	const WAYS: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
	]
	var near := walk_near_span(p, radius + REACH * ESCAPE_CELL, span)
	var seen := {Vector2i.ZERO: true}
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		var from := p + Vector2(c) * ESCAPE_CELL
		for way in WAYS:
			var n := c + way
			if absi(n.x) > REACH or absi(n.y) > REACH or seen.has(n):
				continue
			var to := p + Vector2(n) * ESCAPE_CELL
			if not _run_clears(near, from, to, radius - FREE_SLACK):
				continue
			if to.distance_squared_to(p) >= ESCAPE_NEED * ESCAPE_NEED:
				return true
			seen[n] = true
			stack.append(n)
	return false


# Whether the segment from `a` to `b` keeps `reach` from every one of `prisms`.
func _run_clears(prisms: PackedInt32Array, a: Vector2, b: Vector2, reach: float) -> bool:
	var lo := a.min(b) - Vector2(reach, reach)
	var hi := a.max(b) + Vector2(reach, reach)
	for i in prisms:
		if _hi[i].x < lo.x or _lo[i].x > hi.x or _hi[i].y < lo.y or _lo[i].y > hi.y:
			continue
		if _segment_gap(i, a, b) < reach:
			return false
	return true


# How near the segment from `a` to `b` comes to prism i's outline: 0 when it
# crosses it or an end is inside.
func _segment_gap(i: int, a: Vector2, b: Vector2) -> float:
	if _holds(i, a) or _holds(i, b):
		return 0.0
	var first := _first[i]
	var n := _count[i]
	var best := INF
	var p := Vector2(_pts[first + 2 * (n - 1)], _pts[first + 2 * (n - 1) + 1])
	for k in n:
		var q := Vector2(_pts[first + 2 * k], _pts[first + 2 * k + 1])
		if (b - a).cross(p - a) * (b - a).cross(q - a) < 0.0 and (q - p).cross(a - p) * (q - p).cross(b - p) < 0.0:
			return 0.0
		best = minf(best, minf(
			minf(_to_segment(a, p, q), _to_segment(b, p, q)),
			minf(_to_segment(p, a, b), _to_segment(q, a, b))))
		p = q
	return best


static func _to_segment(r: Vector2, p: Vector2, q: Vector2) -> float:
	var e := q - p
	var len2 := e.length_squared()
	var t := clampf((r - p).dot(e) / len2, 0.0, 1.0) if len2 > 0.0 else 0.0
	return r.distance_to(p + e * t)


# Whether a body may be put at `p`: free of every solid, and able to walk away.
func stands(p: Vector2, radius: float) -> bool:
	return stands_at(p, radius, COLUMN)


func stands_at(p: Vector2, radius: float, span: Vector2) -> bool:
	return is_free_at(p, radius, span) and can_leave_at(p, radius, span)


# The nearest place to `p` a body of `radius` can be put (`stands`): `p` itself
# when it will do, else where the push-out settles, else the first such point
# on widening rings round it. Everything that puts a body somewhere without
# walking it there goes through this, so nothing ever stands inside a solid or
# in a gap it cannot leave.
func clear_of(p: Vector2, radius: float) -> Vector2:
	return clear_of_at(p, radius, COLUMN)


func clear_of_at(p: Vector2, radius: float, span: Vector2) -> Vector2:
	if not (is_finite(p.x) and is_finite(p.y)):
		return p
	if stands_at(p, radius, span):
		return p
	var q := _settle(p, radius, CLEAR_PASSES, span)
	if stands_at(q, radius, span):
		return q
	for ring in range(1, CLEAR_RINGS + 1):
		var reach := ring * CLEAR_RING_STEP
		for spoke in CLEAR_SPOKES:
			var c := p + spoke * reach
			if stands_at(c, radius, span):
				return c
	return p


# --- Sight ---------------------------------------------------------------

# Whether a SIGHT prism stands between `a` and `b` (world points, already at
# eye height): the line passes through an outline between its base and top.
func sight_blocked(a: Vector3, b: Vector3) -> bool:
	if not (a.is_finite() and b.is_finite()):
		return true
	var x0 := minf(a.x, b.x)
	var x1 := maxf(a.x, b.x)
	var z0 := minf(a.z, b.z)
	var z1 := maxf(a.z, b.z)
	var cells := (_cell(x1) - _cell(x0) + 1) * (_cell(z1) - _cell(z0) + 1)
	var candidates := _sight_all if cells > SIGHT_CELL_LIMIT else _gather(_sight_cells, x0, z0, x1, z1)
	for i in candidates:
		if _line_meets(i, a, b) and not _is_open_leaf(i):
			return true
	return false


func _line_meets(i: int, a: Vector3, b: Vector3) -> bool:
	var first := _first[i]
	var n := _count[i]
	var t0 := 0.0
	var t1 := 1.0
	var from := Vector2(a.x, a.z)
	var along := Vector2(b.x - a.x, b.z - a.z)
	var p := Vector2(_sight_pts[first + 2 * (n - 1)], _sight_pts[first + 2 * (n - 1) + 1])
	for k in n:
		var q := Vector2(_sight_pts[first + 2 * k], _sight_pts[first + 2 * k + 1])
		var e := q - p
		var normal := Vector2(e.y, -e.x)
		var behind := (from - p).dot(normal)
		var rate := along.dot(normal)
		if absf(rate) < 0.000000000001:
			if behind > 0.0:
				return false
		else:
			var t := -behind / rate
			if rate < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
			if t0 > t1:
				return false
		p = q
	var base := _base[i]
	var top := _top[i]
	# A line that begins or ends inside this prism is not blocked by it: a body
	# under a tree on a slope has its eye inside the crown, and sees out as it
	# is seen. (No body is ever inside a prism that stands in its way; this is
	# crowns, roofs and lintels.) Every other prism on the line still blocks.
	if (t0 == 0.0 and a.y > base and a.y < top) or (t1 == 1.0 and b.y > base and b.y < top):
		return false
	var y0 := a.y + (b.y - a.y) * t0
	var y1 := a.y + (b.y - a.y) * t1
	return maxf(y0, y1) > base and minf(y0, y1) < top
