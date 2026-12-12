extends SceneTree

# Town plan: builds scenes/world.tscn's scenery headless, bakes its obstacle
# prisms (ZoneObstacleBake, the same bake the export writes) and draws the
# ones near the town from above as a PNG, north up: what stops a body in dark
# grey, what only blocks sight (roofs, lintels, crowns) as an outline, where
# each of the town's people stands, the arrival point and the server's 15 m
# service range round it. No window: it draws into an Image.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/draw_town_plan.gd -- <output png> [half-width in metres, default 70]

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const PX_PER_M := 12.0
const SERVICE_RANGE := 15.0

const GROUND := Color(0.80, 0.76, 0.66)
const STREET := Color(0.70, 0.64, 0.52)
const SOLID := Color(0.24, 0.23, 0.22)
const LOW := Color(0.50, 0.44, 0.36)
const OVERHEAD := Color(0.20, 0.38, 0.62)
const PERSON := Color(0.85, 0.12, 0.10)
const ARRIVAL := Color(0.10, 0.55, 0.15)
const READABLE := Color(0.75, 0.45, 0.05)
const GRID := Color(0.72, 0.68, 0.58)

var _image: Image
var _half := 70.0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Usage: godot --headless --path . -s tools/draw_town_plan.gd -- <output png> [half-width]")
		quit(2)
		return
	if args.size() > 1:
		_half = float(args[1])
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		printerr("Cannot load %s." % WORLD_SCENE)
		quit(2)
		return
	var world := packed.instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	await process_frame
	var baked := ZoneObstacleBake.bake(world)
	if baked.has("error"):
		printerr(baked["error"])
		quit(2)
		return
	var problem: Array = []
	var obstacles := ZoneObstacles.from_bytes(baked["bytes"], problem)
	if obstacles == null:
		printerr("The bake did not load: %s" % str(problem))
		quit(2)
		return

	var side := int(_half * 2.0 * PX_PER_M)
	_image = Image.create(side, side, false, Image.FORMAT_RGB8)
	_image.fill(GROUND)
	# The streets' paint, so the plan reads as the ground does.
	for curve in ZoneLayout.road_curves():
		var pts: PackedVector2Array = curve["points"]
		for i in pts.size() - 1:
			_thick_line(pts[i], pts[i + 1], float(curve["half_width"]), STREET)
	# A 10 m grid.
	var lines := int(_half / 10.0)
	for k in range(-lines, lines + 1):
		_thin_line(Vector2(k * 10.0, -_half), Vector2(k * 10.0, _half), GRID)
		_thin_line(Vector2(-_half, k * 10.0), Vector2(_half, k * 10.0), GRID)

	var drawn := 0
	var overhead: Array = []
	for i in obstacles.size():
		var corners := obstacles.corners_of(i)
		var map := PackedVector2Array()
		var near := false
		for c in corners:
			var m := ZoneLayout.to_map_xz(c)
			map.append(m)
			if absf(m.x) < _half and absf(m.y) < _half:
				near = true
		if not near:
			continue
		drawn += 1
		if obstacles.flags_of(i) & ZoneObstacles.FLAG_WALK:
			_fill(map, SOLID if obstacles.top_of(i) - obstacles.base_of(i) > 1.6 else LOW)
		else:
			overhead.append(map)
	for map in overhead:
		_outline(map, OVERHEAD)

	# The service range, the arrival point, the town's people, the readables.
	var steps := 360
	for s in steps:
		var a := TAU * s / steps
		_dot(Vector2(cos(a), sin(a)) * SERVICE_RANGE, 1, ARRIVAL)
	_dot(Vector2.ZERO, 5, ARRIVAL)
	for person in ZoneTown.SERVICE_SPOTS:
		_dot(ZoneTown.SERVICE_SPOTS[person], 5, PERSON)
	for entry in ZoneLayout.READABLES:
		_dot(entry["at"], 4, READABLE)

	var out := args[0]
	var err := _image.save_png(out)
	if err != OK:
		printerr("Could not write %s (error %d)." % [out, err])
		quit(2)
		return
	print("Town plan: %d prisms within %d m drawn to %s (%d px, north up, %d px to a metre)." % [drawn, int(_half), out, side, int(PX_PER_M)])
	print("  dark: stops a body. brown: stops a body, low (a counter, a bench, a fence). blue outline: overhead only (a roof, a beam).")
	print("  red: the town's people. green: the arrival point and the %d m service range. orange: things to read." % int(SERVICE_RANGE))
	quit(0)


# A map point's pixel (north up, east right).
func _px(p: Vector2) -> Vector2i:
	return Vector2i(int((p.x + _half) * PX_PER_M), int((_half - p.y) * PX_PER_M))


func _put(at: Vector2i, color: Color) -> void:
	if at.x >= 0 and at.y >= 0 and at.x < _image.get_width() and at.y < _image.get_height():
		_image.set_pixelv(at, color)


func _dot(p: Vector2, radius: int, color: Color) -> void:
	var c := _px(p)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy <= radius * radius:
				_put(c + Vector2i(dx, dy), color)


func _thin_line(a: Vector2, b: Vector2, color: Color) -> void:
	var pa := Vector2(_px(a))
	var pb := Vector2(_px(b))
	var n := int(maxf(1.0, pa.distance_to(pb)))
	for i in n + 1:
		_put(Vector2i(pa.lerp(pb, float(i) / n)), color)


func _thick_line(a: Vector2, b: Vector2, half_width: float, color: Color) -> void:
	var ab := b - a
	if ab.length() < 0.001:
		return
	var side := Vector2(-ab.y, ab.x).normalized() * half_width
	_fill(PackedVector2Array([a + side, b + side, b - side, a - side]), color)


func _fill(poly: PackedVector2Array, color: Color) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var a := _px(Vector2(lo.x, hi.y))
	var b := _px(Vector2(hi.x, lo.y))
	for y in range(maxi(0, a.y), mini(_image.get_height() - 1, b.y) + 1):
		for x in range(maxi(0, a.x), mini(_image.get_width() - 1, b.x) + 1):
			var m := Vector2((x + 0.5) / PX_PER_M - _half, _half - (y + 0.5) / PX_PER_M)
			if Geometry2D.is_point_in_polygon(m, poly):
				_image.set_pixel(x, y, color)


func _outline(poly: PackedVector2Array, color: Color) -> void:
	for i in poly.size():
		_thin_line(poly[i], poly[(i + 1) % poly.size()], color)
