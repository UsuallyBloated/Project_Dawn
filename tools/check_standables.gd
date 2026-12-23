extends SceneTree
# Standing on scenery check (docs/design/standing_on_scenery.md): every
# standable piece of the zone's scenery, as the shipped obstacle file has it
# (data/zone_obstacles.bin), held to the content rules the server's rule
# relies on. Since 2026-12-11 every solid that stands in a body's way is
# stood on (zone_obstacle_bake.gd); the pieces built standable (the decks,
# steps, tiers and daises made to be stood on) are held to all the rules, the
# rest to those that keep a body out of a pocket or a ghost:
#   REACH  (built) a body gets onto it: from ground beside it no more than a
#          step below (STEP_UP), or a jump below (JUMP_REACH), or from another
#          standable top the same; or it is covered (a pier under its deck).
#          Any other solid is stood on if a body gets there, and not otherwise.
#   LEAVE  a body on it can get off: somewhere beside it the ground or another
#          top is no more than a step above it, or lower.
#   DRY    no water stands over it: a top in the water would be stood on by a
#          swimmer (the server keeps tops out of the water, and so does this).
#   JUMP   (built) it is not in the band where a jump reaches it on one side
#          and not the other: both jumps peak at 1.225 m (the client's arc is
#          the server's parabola since 2026-12-10), but the server's body moves
#          in 20 Hz steps and the client's capsule slides, so they meet a top
#          near the peak differently; a top 1.1 to 1.4 m over the ground beside
#          it could be landed on here and refused there. (Anything else that
#          tall is landed on at the very top of a jump or not at all.)
#   HIDDEN no solid that is not a floor stands inside it with its top under
#          the floor's: such a solid is a column from its underside up, an
#          invisible wall on the deck.
#   ON     every solid of the scenery a body standing on it would run into,
#          as it would on the ground (its underside within WALK_REACH of the
#          top, its top over a step), stands in a body's way: the bake
#          measures a solid from the floor it rests on
#          (ZoneObstacleBake.floor_under), so a spire, a pier or a stone set
#          on a dais or a tier, a merlon on a wall or a roof on its room is a
#          wall there, not a ghost. What hangs higher (a winch, a lantern) is
#          walked under on a top as on the ground. This one reads the scenery
#          as built, not the file, and asks the bake's own question.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_standables.gd
# Exit code 1 on any failure.

const Exporter := preload("res://tools/export_terrain.gd")
const ExportObstacles := preload("res://tools/export_obstacles.gd")
# How far apart the points are at which ON asks whether a solid is over a top.
const RESTING_GRID := 0.25
# How far beside a top's outline the ground is read: a body's radius and a
# little more, where a body stands that steps on.
const BESIDE := 0.6
const SAMPLE := 0.5
# The highest top a jump is meant to reach, over the ground it leaves.
const JUMP_REACH := 1.0
const JUMP_BAND := Vector2(1.1, 1.4)

var _fails := 0
# The pieces built standable (ZoneObstacleBake.built_standable). REACH and JUMP
# hold for these: every other solid is stood on because it is there, reached
# or not.
var _built: Dictionary = {}


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var obstacles := ZoneObstacles.load_file()
	if obstacles == null:
		printerr("The obstacle file does not load.")
		quit(2)
		return
	var terrain: Dictionary = Exporter.read_scene("res://scenes/world.tscn")
	var world := ExportObstacles.build_world(root)
	if world == null:
		_fail("ON the world scene does not load")
		quit(1)
		return
	await process_frame
	_built = ZoneObstacleBake.built_standable(world)
	var standables: Array[int] = []
	var built := 0
	for i in obstacles.size():
		if obstacles.flags_of(i) & ZoneObstacles.FLAG_STAND:
			standables.append(i)
	if standables.is_empty():
		_fail("STANDABLES none in the obstacle file")
	for i in standables:
		if _check_one(obstacles, terrain, i):
			built += 1
	if built != _built.size():
		_fail("BUILT %d pieces are built standable, but %d of the file's tops are theirs" % [_built.size(), built])
	_check_resting(world, ZoneObstacleBake.standable_floors(world))
	print("%d standable tops checked (%d built standable), %d failure(s)" % [standables.size(), built, _fails])
	quit(1 if _fails > 0 else 0)


# ON: every non-standable solid of the town, the landmarks and the planted
# things, judged as the bake judges it, against every standable top under it.
func _check_resting(world: Node, floors: ZoneObstacleBake.Floors) -> void:
	var terrain := world.get_node("TerrainMesh") as TerrainMesh
	var checked := 0
	for node in ZoneDressing.all_in(world):
		var dressing_name := node.said_name()
		var xf := node.global_transform
		for v in node.volumes():
			if v.size() > 2 and v[2]:
				continue
			checked += 1
			_check_solid(dressing_name, xf * (v[0] as PackedVector3Array), terrain, floors)
	var flora := world.get_node("Flora") as ZoneFlora
	var kinds := flora.placed_kinds()
	var transforms := flora.placed_transforms()
	var groups_of := {}
	for i in kinds.size():
		var kind := kinds[i]
		if not groups_of.has(kind):
			groups_of[kind] = ZoneObstacleBake.flora_groups(ZoneFlora.kind_volumes(kind), ZoneFlora.bake_mode(kind))
		var tree := ZoneFlora.bake_mode(kind) == "trunk"
		for group in groups_of[kind]:
			# A tree's crown is walked through wherever a body is (the user's
			# call, 2026-12-11), on a top as on the ground.
			if tree and _lowest(group[0]) >= ZoneFlora.CROWN_FROM:
				continue
			checked += 1
			_check_solid(kind, transforms[i] * (group[0] as PackedVector3Array), terrain, floors)
	print("%d solids checked for resting on a top" % checked)


func _check_solid(source: String, pts: PackedVector3Array, terrain: TerrainMesh, floors: ZoneObstacleBake.Floors) -> void:
	var base := INF
	var top := -INF
	var flat := PackedVector2Array()
	for p in pts:
		base = minf(base, p.y)
		top = maxf(top, p.y)
		flat.append(Vector2(snappedf(p.x, ZoneObstacleBake.SNAP), snappedf(p.z, ZoneObstacleBake.SNAP)))
	var hull := ZoneObstacleBake.convex_hull(flat)
	if hull.size() < 3 or ZoneObstacleBake.area(hull) < ZoneObstacleBake.MIN_AREA:
		return
	var box := Rect2(hull[0], Vector2.ZERO)
	for c in hull:
		box = box.expand(c)
	var mid := _middle(hull)
	if ZoneObstacleBake.is_wall(hull, base, top, ZoneObstacleBake.grounds_under(hull, terrain), floors):
		return
	for f in floors.near(box):
		var f_top: float = f[1]
		if not (base < f_top + ZoneObstacleBake.WALK_REACH and top > f_top + ZoneObstacles.STEP_UP):
			continue
		var outline: PackedVector2Array = f[0]
		for q in _inside_by(hull, box, RESTING_GRID):
			if not Geometry2D.is_point_in_polygon(q, outline):
				continue
			# Where the ground covers the top, a body stands on the ground.
			var stood := maxf(f_top, terrain.global_position.y + terrain.height_at(q.x - terrain.global_position.x, q.y - terrain.global_position.z))
			if base < stood + ZoneObstacleBake.WALK_REACH and top > stood + ZoneObstacles.STEP_UP:
				_fail("ON %s at %s [map %s]: base %.2f, top %.2f over a top at %.2f, and no wall" % [
					source, mid.round(), ZoneLayout.to_map_xz(mid).round(), base, top, f_top])
				return


func _lowest(pts: PackedVector3Array) -> float:
	var y := INF
	for p in pts:
		y = minf(y, p.y)
	return y


# Points `step` apart across the inside of an outline, and its corners, all a
# centimetre in from its edge: two solids that only touch are not one over the
# other.
func _inside_by(whole: PackedVector2Array, box: Rect2, step: float) -> PackedVector2Array:
	var smaller := Geometry2D.offset_polygon(whole, -0.01)
	if smaller.is_empty():
		return PackedVector2Array([_middle(whole)])
	var hull := smaller[0]
	var out := hull.duplicate()
	var x := box.position.x
	while x <= box.end.x:
		var z := box.position.y
		while z <= box.end.y:
			var q := Vector2(x, z)
			if Geometry2D.is_point_in_polygon(q, hull):
				out.append(q)
			z += step
		x += step
	return out


# Holds one top to the rules; returns whether it is one of the pieces built
# standable.
func _check_one(o: ZoneObstacles, terrain: Dictionary, i: int) -> bool:
	var top := o.top_of(i)
	var corners := o.corners_of(i)
	var mid := Vector2.ZERO
	var radius := 0.0
	for c in corners:
		mid += c
	mid /= corners.size()
	for c in corners:
		radius = maxf(radius, c.distance_to(mid))
	var built := _built.has(ZoneObstacleBake.built_key(top, mid))
	var name := "top %.2f at (%.1f, %.1f) [map %s]" % [top, mid.x, mid.y, ZoneLayout.to_map_xz(mid).round()]
	var ring := _ring(corners)
	var reach := false
	var leave := false
	var lowest_rise := INF
	for q in ring:
		var g: float = Exporter.ground_at(terrain, q.x, q.y)
		var floor_y := g
		for j in o.walk_near(q, 0.0):
			if j != i and o.flags_of(j) & ZoneObstacles.FLAG_STAND and _holds(o.corners_of(j), q) and o.top_of(j) > floor_y and o.top_of(j) <= top + ZoneObstacles.STEP_UP:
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
	if built:
		_judge(reach or covered, "REACH %s: no ground or top beside it within a jump (lowest rise %.2f m)" % [name, lowest_rise])
		_judge(covered or lowest_rise <= JUMP_BAND.x or lowest_rise >= JUMP_BAND.y,
			"JUMP %s: %.2f m over the ground beside it, where the client's jump and the server's disagree" % [name, lowest_rise])
	_judge(leave, "LEAVE %s: everything beside it is more than a step above it" % name)
	var wet := false
	for q in _inside(corners):
		var level := ZoneLayout.water_level_over(ZoneLayout.to_map_xz(q), Exporter.ground_at(terrain, q.x, q.y))
		if level > -INF and level >= top - 0.05:
			wet = true
			break
	_judge(not wet, "DRY %s: water stands over it" % name)
	for j in o.walk_near(mid, radius):
		if j == i or o.flags_of(j) & ZoneObstacles.FLAG_STAND:
			continue
		if o.top_of(j) < top and o.top_of(j) > o.base_of(i) and _overlap(o.corners_of(j), corners):
			_judge(false, "HIDDEN %s: a solid that is no floor (base %.2f, middle %s) stands in it with its top at %.2f" % [name, o.base_of(j), _middle(o.corners_of(j)).round(), o.top_of(j)])
	return built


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
