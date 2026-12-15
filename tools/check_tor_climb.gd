extends SceneTree
# Climb check for the lookout tors: a body walks and jumps from the ground
# round each tor (ZoneLayout.LOOKOUT_TORS), as the obstacle rule lets it, and
# every top of the tor built standable (its tiers) must be reached. (Every
# other solid is stood on too since 2026-12-11, a spire or a boulder on a tier
# included, but only if a body gets there.) check_standables holds each
# top's own edges (a top a jump or a step above what is beside it); this holds
# the way up as a whole, so a solid set on a tier (a spire, a boulder) cannot
# cut a tier off.
#
# The walk is a search over a grid of GRID metres: a body stands at a point on
# a floor (the ground or a standable top) when the shipped obstacle file
# (data/zone_obstacles.bin) has it free there; from a point it reaches another
# up to MOVE_CELLS away in a straight line by walking (the highest floor no more
# than a step above it) or by jumping (the highest floor no more than
# JUMP_REACH above it), dropping to any floor below, with every point between
# free at the higher of the two floors.
#
# The Great Tor (ZoneLayout.GREAT_TOR) is walked the same way on a coarser
# grid (GREAT_GRID, a body's move up to GREAT_MOVE_CELLS of it), over a square
# round all its tops: it is too broad for the small tors' grid in good time.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_tor_climb.gd
# Exit code 1 when a tor has a top no walk reaches.

const Exporter := preload("res://tools/export_terrain.gd")
const ExportObstacles := preload("res://tools/export_obstacles.gd")
const GRID := 0.25
# Half the side of the square searched round a tor: past its widest tier
# (the first tier's radius times the landmarks' TOR_REACH, about 14.8 m), so
# the walk starts on the ground all round it.
const HALF := 18.0
# The highest a jump takes the feet onto a top; check_standables' JUMP_REACH.
const JUMP_REACH := 1.0
const TOR_TOPS_WITHIN := 16.0
# The longest move in grid cells: a body keeps a radius off a wall it cannot
# step onto, so going up onto a top crosses that gap in the air (a jump carries
# a body some 3.5 m).
const MOVE_CELLS := 4

# The Great Tor's grid and longest move: half a metre, and a metre.
const GREAT_GRID := 0.5
const GREAT_MOVE_CELLS := 2
# Past its widest top, the ground walked round the Great Tor.
const GREAT_MARGIN := 8.0
# The Great Tor's tops are looked for this far from its middle.
const GREAT_TOPS_WITHIN := 260.0

var _o: ZoneObstacles
var _terrain: Dictionary
var _ground := {}
# The tops built standable (ZoneObstacleBake.built_standable).
var _built: Dictionary = {}
# The square being walked: its half side and its grid.
var _half := HALF
var _grid := GRID


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_o = ZoneObstacles.load_file()
	if _o == null:
		printerr("The obstacle file does not load.")
		quit(2)
		return
	_terrain = Exporter.read_scene("res://scenes/world.tscn")
	var world := ExportObstacles.build_world(root)
	if world == null:
		printerr("The world scene does not load.")
		quit(2)
		return
	await process_frame
	_built = ZoneObstacleBake.built_standable(world)
	var fails := 0
	var n := 0
	for at in ZoneLayout.LOOKOUT_TORS:
		fails += _climb(n, ZoneLayout.to_world_xz(at), TOR_TOPS_WITHIN, HALF, GRID, MOVE_CELLS)
		n += 1
	var great := ZoneLayout.to_world_xz(ZoneLayout.GREAT_TOR)
	var half := 0.0
	for i in _built_tops(great, GREAT_TOPS_WITHIN):
		for q in _o.corners_of(i):
			half = maxf(half, maxf(absf(q.x - great.x), absf(q.y - great.y)))
	fails += _climb(n, great, GREAT_TOPS_WITHIN, half + GREAT_MARGIN, GREAT_GRID, GREAT_MOVE_CELLS)
	n += 1
	print("%d tor(s) climbed, %d failure(s)" % [n, fails])
	quit(1 if fails > 0 else 0)


# The standable tops built standable within `within` of `c`.
func _built_tops(c: Vector2, within: float) -> Array[int]:
	var tops: Array[int] = []
	for i in _o.walk_near(c, within):
		if _o.flags_of(i) & ZoneObstacles.FLAG_STAND == 0:
			continue
		var mid := Vector2.ZERO
		var corners := _o.corners_of(i)
		for q in corners:
			mid += q
		mid /= corners.size()
		if mid.distance_to(c) <= within and _built.has(ZoneObstacleBake.built_key(_o.top_of(i), mid)):
			tops.append(i)
	return tops


func _climb(n: int, c: Vector2, within: float, half: float, grid: float, move_cells: int) -> int:
	_ground.clear()
	_half = half
	_grid = grid
	var tops := _built_tops(c, within)
	var is_top := {}
	for i in tops:
		is_top[i] = true
	var size := int(round(2.0 * half / grid)) + 1
	var seen := {}
	var queue: Array = []
	for gx in size:
		for gz in size:
			if gx != 0 and gz != 0 and gx != size - 1 and gz != size - 1:
				continue
			var q := _point(c, gx, gz)
			var g := _ground_at(gx, gz, q)
			if _free(q, g):
				_visit(seen, queue, gx, gz, g)
	var reached := {}
	var highest := -INF
	var head := 0
	while head < queue.size():
		var node: Array = queue[head]
		head += 1
		var gx: int = node[0]
		var gz: int = node[1]
		var f: float = node[2]
		highest = maxf(highest, f)
		var p := _point(c, gx, gz)
		for i in _o.walk_near(p, 0.0):
			if is_top.has(i) and absf(_o.top_of(i) - f) < 0.001 and _o._holds(i, p):
				reached[i] = true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				for reach in range(1, move_cells + 1):
					var nx: int = gx + dx * reach
					var nz: int = gz + dz * reach
					if nx < 0 or nz < 0 or nx >= size or nz >= size:
						break
					var q := _point(c, nx, nz)
					var g := _ground_at(nx, nz, q)
					for cap in [f + ZoneObstacles.STEP_UP, f + JUMP_REACH]:
						var f2 := _floor_under(q, g, cap)
						if is_nan(f2) or not _free(q, f2):
							continue
						var clear := true
						for k in range(1, reach):
							if not _free(_point(c, gx + dx * k, gz + dz * k), maxf(f, f2)):
								clear = false
								break
						if clear:
							_visit(seen, queue, nx, nz, f2)
	var highest_top := -INF
	var missed: Array[String] = []
	for i in tops:
		highest_top = maxf(highest_top, _o.top_of(i))
		if not reached.has(i):
			missed.append("%.2f" % _o.top_of(i))
	print("tor %d at %s: %d of %d tops reached, the highest %.2f of %.2f" % [
		n, ZoneLayout.to_map_xz(c).round(), reached.size(), tops.size(), highest, highest_top])
	if not missed.is_empty():
		printerr("FAIL tor %d: no walk reaches the tops at %s" % [n, ", ".join(missed)])
		return 1
	return 0


func _point(c: Vector2, gx: int, gz: int) -> Vector2:
	return c + Vector2(gx * _grid - _half, gz * _grid - _half)


func _ground_at(gx: int, gz: int, q: Vector2) -> float:
	var key := gx * 100000 + gz
	if not _ground.has(key):
		_ground[key] = Exporter.ground_at(_terrain, q.x, q.y)
	return _ground[key]


# The highest floor at `q` no higher than `cap`: a standable top or the ground.
func _floor_under(q: Vector2, g: float, cap: float) -> float:
	var top := _o.stand_top(q, cap)
	if not is_nan(top) and top > g:
		return top
	return g if g <= cap else top


func _free(q: Vector2, f: float) -> bool:
	return _o.is_free_at(q, ZoneObstacles.BODY_RADIUS, Vector2(f, ZoneObstacles.STEP_UP))


func _visit(seen: Dictionary, queue: Array, gx: int, gz: int, f: float) -> void:
	var key := (gx * 1000 + gz) * 1000000 + int(round(f * 1000.0)) + 500000
	if seen.has(key):
		return
	seen[key] = true
	queue.append([gx, gz, f])
