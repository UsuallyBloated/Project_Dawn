extends SceneTree
# Standing on scenery check (docs/design/standing_on_scenery.md): every
# standable piece of the zone's scenery, as the shipped obstacle file has it
# (data/zone_obstacles.bin), held to the content rules the server's rule
# relies on. For each standable top:
#   REACH  a body gets onto it: from ground beside it no more than a step
#          below (STEP_UP), or a jump below (JUMP_REACH), or from another
#          standable top the same; or it is covered (a pier under its deck).
#   LEAVE  a body on it can get off: somewhere beside it the ground or another
#          top is no more than a step above it, or lower.
#   DRY    no water stands over it: a top in the water would be stood on by a
#          swimmer (the server keeps tops out of the water, and so does this).
#   JUMP   it is not in the band where a jump reaches it on one side and not
#          the other: both jumps peak at 1.225 m (the client's arc is the
#          server's parabola since 2026-12-10), but the server's body moves in
#          20 Hz steps and the client's capsule slides, so they meet a top
#          near the peak differently; a top 1.1 to 1.4 m over the ground beside
#          it could be landed on here and refused there.
#   HIDDEN no solid that is not a floor stands inside it with its top under
#          the floor's: such a solid is a column from its underside up, an
#          invisible wall on the deck.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_standables.gd
# Exit code 1 on any failure.

const Exporter := preload("res://tools/export_terrain.gd")
# How far beside a top's outline the ground is read: a body's radius and a
# little more, where a body stands that steps on.
const BESIDE := 0.6
const SAMPLE := 0.5
# The highest top a jump is meant to reach, over the ground it leaves.
const JUMP_REACH := 1.0
const JUMP_BAND := Vector2(1.1, 1.4)

var _fails := 0


func _initialize() -> void:
	var obstacles := ZoneObstacles.load_file()
	if obstacles == null:
		printerr("The obstacle file does not load.")
		quit(2)
		return
	var terrain: Dictionary = Exporter.read_scene("res://scenes/world.tscn")
	var standables: Array[int] = []
	for i in obstacles.size():
		if obstacles.flags_of(i) & ZoneObstacles.FLAG_STAND:
			standables.append(i)
	if standables.is_empty():
		_fail("STANDABLES none in the obstacle file")
	for i in standables:
		_check_one(obstacles, terrain, i, standables)
	print("%d standable tops checked, %d failure(s)" % [standables.size(), _fails])
	quit(1 if _fails > 0 else 0)


func _check_one(o: ZoneObstacles, terrain: Dictionary, i: int, standables: Array[int]) -> void:
	var top := o.top_of(i)
	var corners := o.corners_of(i)
	var mid := Vector2.ZERO
	for c in corners:
		mid += c
	mid /= corners.size()
	var name := "top %.2f at (%.1f, %.1f) [map %s]" % [top, mid.x, mid.y, ZoneLayout.to_map_xz(mid).round()]
	var ring := _ring(corners)
	var reach := false
	var leave := false
	var lowest_rise := INF
	for q in ring:
		var g: float = Exporter.ground_at(terrain, q.x, q.y)
		var floor_y := g
		for j in standables:
			if j != i and _holds(o.corners_of(j), q) and o.top_of(j) > floor_y and o.top_of(j) <= top + ZoneObstacles.STEP_UP:
				floor_y = o.top_of(j)
		var rise := top - floor_y
		lowest_rise = minf(lowest_rise, rise)
		if rise <= JUMP_REACH:
			reach = true
		if floor_y <= top + ZoneObstacles.STEP_UP:
			leave = true
	var covered := false
	for j in o.walk_near(mid, 0.0):
		if j != i and _holds(o.corners_of(j), mid) and o.base_of(j) >= top - 0.05 and o.base_of(j) < top + ZoneObstacles.BODY_HEIGHT:
			covered = true
	_judge(reach or covered, "REACH %s: no ground or top beside it within a jump (lowest rise %.2f m)" % [name, lowest_rise])
	_judge(leave, "LEAVE %s: everything beside it is more than a step above it" % name)
	_judge(covered or lowest_rise <= JUMP_BAND.x or lowest_rise >= JUMP_BAND.y,
		"JUMP %s: %.2f m over the ground beside it, where the client's jump and the server's disagree" % [name, lowest_rise])
	var wet := false
	for q in _inside(corners):
		var level := ZoneLayout.water_level_over(ZoneLayout.to_map_xz(q), Exporter.ground_at(terrain, q.x, q.y))
		if level > -INF and level >= top - 0.05:
			wet = true
			break
	_judge(not wet, "DRY %s: water stands over it" % name)
	for j in o.walk_near(mid, 30.0):
		if j == i or o.flags_of(j) & ZoneObstacles.FLAG_STAND:
			continue
		if o.top_of(j) < top and o.top_of(j) > o.base_of(i) and _overlap(o.corners_of(j), corners):
			_judge(false, "HIDDEN %s: a solid that is no floor (base %.2f, middle %s) stands in it with its top at %.2f" % [name, o.base_of(j), _middle(o.corners_of(j)).round(), o.top_of(j)])


func _middle(corners: PackedVector2Array) -> Vector2:
	var m := Vector2.ZERO
	for c in corners:
		m += c
	return m / corners.size()


# Points SAMPLE apart round an outline, BESIDE outside it.
func _ring(corners: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for k in n:
		var a := corners[k]
		var b := corners[(k + 1) % n]
		var e := b - a
		var length := e.length()
		if length <= 0.0:
			continue
		var normal := Vector2(e.y, -e.x) / length
		var steps := maxi(1, int(length / SAMPLE))
		for s in steps + 1:
			out.append(a + e * (float(s) / steps) + normal * BESIDE)
	return out


# Points across the inside of an outline.
func _inside(corners: PackedVector2Array) -> PackedVector2Array:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in corners:
		lo = lo.min(c)
		hi = hi.max(c)
	var out := PackedVector2Array()
	var x := lo.x
	while x <= hi.x:
		var z := lo.y
		while z <= hi.y:
			if _holds(corners, Vector2(x, z)):
				out.append(Vector2(x, z))
			z += 1.0
		x += 1.0
	return out


func _holds(corners: PackedVector2Array, q: Vector2) -> bool:
	var n := corners.size()
	for k in n:
		var a := corners[k]
		var e := corners[(k + 1) % n] - a
		if (q - a).dot(Vector2(e.y, -e.x)) > 0.0:
			return false
	return true


# Whether two convex outlines overlap (one holds a corner or the middle of the other).
func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for c in a:
		if _holds(b, c):
			return true
	for c in b:
		if _holds(a, c):
			return true
	return false


func _judge(ok: bool, what: String) -> void:
	if not ok:
		_fail(what)


func _fail(what: String) -> void:
	_fails += 1
	print("FAIL  " + what)
