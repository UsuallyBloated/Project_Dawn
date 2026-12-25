extends SceneTree

# Held up check: nothing built or planted in the zone hangs in the air. From
# every solid of the shipped obstacle file (data/zone_obstacles.bin) that rests
# on the ground, or in the water, it goes on to each one that touches it, and
# to each that touches those; what it never comes to is held up by nothing. The
# ground moves and what was built on it stays: when the hill under Coldrun's
# keep was taken away (2026-12-22) the whole keep hung twenty metres up, and
# nothing said so.
#
# Left out: the crown of a tree over its trunk (one solid that no body meets),
# and what is small (a skull on a pole: a pole too thin to stop a body is not
# in the file).
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_held_up.gd
#   godot --headless --path . -s tools/check_held_up.gd -- <another obstacle file>
#
# Exit code 1 when something hangs, 2 when the zone cannot be read, 0 otherwise.

const Exporter := preload("res://tools/export_terrain.gd")
const WORLD_SCENE := "res://scenes/world.tscn"
# Two solids whose outlines are this close touch, when no more than a step lies
# between them in height: what is lower than a step (a plinth, the foot of a
# post) stops nobody and is not in the file.
const TOUCH := 0.12
const RISE := ZoneObstacles.STEP_UP
# The least a thing measures that is looked at.
const LEAST := 1.5
const CELL := 6.0
# How many of what hangs are printed.
const SHOWN := 25

var _solids: ZoneObstacles
var _outline: Array[PackedVector2Array] = []
var _box: Array[Rect2] = []
var _cells: Dictionary = {}
# By each solid: whether it is held up.
var _held := PackedByteArray()


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_solids = ZoneObstacles.load_file(args[0]) if args.size() > 0 else ZoneObstacles.load_file()
	var terrain: Dictionary = Exporter.read_scene(WORLD_SCENE)
	if _solids == null or terrain.has("error"):
		printerr("The obstacle file or the zone's ground cannot be read.")
		quit(2)
		return
	var started := Time.get_ticks_msec()
	_held.resize(_solids.size())
	var next := PackedInt32Array()
	for i in _solids.size():
		var corners := _solids.corners_of(i)
		_outline.append(corners)
		var box := Rect2(corners[0], Vector2.ZERO)
		for c in corners:
			box = box.expand(c)
		_box.append(box.grow(TOUCH * 0.5))
		for cell in _cells_of(_box[i]):
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(i)
		if _rests(i, terrain):
			_held[i] = 1
			next.append(i)
	var grounded := next.size()
	_spread(next)
	var hanging := 0
	for i in _solids.size():
		if _held[i] != 0:
			continue
		# One line for all that hangs together.
		_held[i] = 1
		var cluster := _spread(PackedInt32Array([i]))
		if not _matters(cluster):
			continue
		hanging += 1
		if hanging <= SHOWN:
			_say(cluster, terrain)
	print("%d solids, %d of them on the ground or in the water; %d thing(s) hang in the air (%d ms)" % [
		_solids.size(), grounded, hanging, Time.get_ticks_msec() - started])
	quit(1 if hanging > 0 else 0)


# Goes on from the solids in `next`, held up already, to all they touch and so
# on; gives back every one it came to, `next` with them.
func _spread(next: PackedInt32Array) -> PackedInt32Array:
	var at := 0
	while at < next.size():
		var i := next[at]
		at += 1
		var low := _solids.base_of(i) - RISE
		var high := _solids.top_of(i) + RISE
		for cell in _cells_of(_box[i]):
			for j: int in _cells[cell]:
				if _held[j] != 0 or _solids.base_of(j) > high or _solids.top_of(j) < low or not _box[i].intersects(_box[j]):
					continue
				if _touch(_outline[i], _outline[j]):
					_held[j] = 1
					next.append(j)
	return next


# Whether two convex outlines come within TOUCH of one another: no line along
# a side of either parts them by more.
func _touch(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for pair: Array in [[a, b], [b, a]]:
		var own: PackedVector2Array = pair[0]
		var other: PackedVector2Array = pair[1]
		for k in own.size():
			var along := own[(k + 1) % own.size()] - own[k]
			if along.length_squared() < 1e-8:
				continue
			var out := Vector2(along.y, -along.x).normalized()
			var a_hi := -INF
			var a_lo := INF
			for p in own:
				a_hi = maxf(a_hi, out.dot(p))
				a_lo = minf(a_lo, out.dot(p))
			var b_hi := -INF
			var b_lo := INF
			for p in other:
				b_hi = maxf(b_hi, out.dot(p))
				b_lo = minf(b_lo, out.dot(p))
			if b_lo > a_hi + TOUCH or a_lo > b_hi + TOUCH:
				return false
	return true


# Whether a solid's underside comes down to the ground somewhere under it, or
# to the water it floats in.
func _rests(i: int, terrain: Dictionary) -> bool:
	var base := _solids.base_of(i) - RISE
	var middle := Vector2.ZERO
	for c in _outline[i]:
		if base <= _under(c, terrain):
			return true
		middle += c
	return base <= _under(middle / _outline[i].size(), terrain)


# The height of the ground at a point, or of the water over it.
func _under(p: Vector2, terrain: Dictionary) -> float:
	var ground := Exporter.ground_at(terrain, p.x, p.y)
	return maxf(ground, ZoneLayout.water_level_over(ZoneLayout.to_map_xz(p), ground))


func _cells_of(box: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			out.append(Vector2i(x, z))
	return out


func _box_of(cluster: PackedInt32Array) -> Rect2:
	var box := _box[cluster[0]]
	for i in cluster:
		box = box.merge(_box[i])
	return box


# Whether a thing is large enough to look at, and no tree's crown. (Not whether
# a body meets it: the bake makes a wall only of what stands on something.)
func _matters(cluster: PackedInt32Array) -> bool:
	var size := _box_of(cluster).size
	return maxf(size.x, size.y) >= LEAST and (cluster.size() > 1 or _solids.flags_of(cluster[0]) & ZoneObstacles.FLAG_WALK != 0)


func _say(cluster: PackedInt32Array, terrain: Dictionary) -> void:
	var base := INF
	var top := -INF
	for i in cluster:
		base = minf(base, _solids.base_of(i))
		top = maxf(top, _solids.top_of(i))
	var box := _box_of(cluster)
	var middle := box.get_center()
	print("FAIL  %d solid(s) %.1f by %.1f m hang from %.2f to %.2f at map %s, %.2f m over what is under them" % [
		cluster.size(), box.size.x, box.size.y, base, top, ZoneLayout.to_map_xz(middle).snappedf(0.1), base - _under(middle, terrain)])
