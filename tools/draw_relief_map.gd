extends SceneTree
# A relief map of the zone from above, north up: the ground as the author last
# wrote it in scenes/world.tscn, shaded from the north-west and tinted by height,
# with contours, water, the walkable edge, the roads and every camp. For
# planning changes to the lie of the land (and for showing them to the art
# agent to paint over). Writes <out>.png and <out>.txt, the second listing where
# each named place falls on the picture, and <out>_heights.f32: the ground's
# grid as raw little-endian 32-bit floats, (grid + 1) squared of them, rows from
# the north edge down and each row from west to east, one every cell_size metres
# (the .txt says how many and how far apart).
#
#   godot --headless --path . -s tools/draw_relief_map.gd -- <out path without extension> [px]
#
# px is the picture's side (default 1600; the plate is 4 km).
const Exporter := preload("res://tools/export_terrain.gd")
const CONTOUR := 20.0
const LIGHT := Vector3(-1.0, 1.4, -1.0)
const SITE_COLOR := Color(0.85, 0.1, 0.1)
const ROAD_COLOR := Color(0.45, 0.3, 0.18)
const EDGE_COLOR := Color(1.0, 1.0, 1.0, 0.85)

var _ground: TerrainMesh
var _half := 0.0
var _px := 1600


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	if a.size() > 1:
		_px = int(a[1])
	var scene: Dictionary = Exporter.read_scene("res://scenes/world.tscn")
	_ground = TerrainMesh.new()
	_ground.grid_size = int(scene["grid_size"])
	_ground.cell_size = float(scene["cell_size"])
	_ground.heights = scene["heights"]
	_half = _ground.grid_size * _ground.cell_size * 0.5
	var img := Image.create(_px, _px, false, Image.FORMAT_RGB8)
	var m := 2.0 * _half / _px
	var light := LIGHT.normalized()
	var lowest := INF
	var highest := -INF
	for row in _px:
		for col in _px:
			var p := _map(col, row)
			var h := _height(p)
			lowest = minf(lowest, h)
			highest = maxf(highest, h)
			var dx := _height(p + Vector2(m, 0)) - _height(p - Vector2(m, 0))
			var dy := _height(p + Vector2(0, m)) - _height(p - Vector2(0, m))
			# Picture x is map x, picture up is map y: the normal in (east, up, north).
			var n := Vector3(-dx, 2.0 * m, -dy).normalized()
			var shade := clampf(0.35 + 0.75 * n.dot(Vector3(light.x, light.y, -light.z)), 0.15, 1.15)
			var c := _tint(h) * shade
			var level := ZoneLayout.water_level_over(p, h)
			if level > h:
				c = Color(0.22, 0.38, 0.55).lerp(Color(0.08, 0.16, 0.3), clampf((level - h) / 12.0, 0.0, 1.0))
			elif floori(h / CONTOUR) != floori(_height(p + Vector2(m, 0)) / CONTOUR) or floori(h / CONTOUR) != floori(_height(p + Vector2(0, m)) / CONTOUR):
				c = c.darkened(0.35)
			if not ZoneLayout.inside(p) and ZoneLayout.inside(p + Vector2(m, 0)) or ZoneLayout.inside(p) and not ZoneLayout.inside(p + Vector2(m, 0)):
				c = EDGE_COLOR
			img.set_pixel(col, row, Color(c.r, c.g, c.b))
	for road: Dictionary in ZoneLayout.ROADS:
		var pts := ZoneLayout.road_points(road)
		for i in pts.size() - 1:
			_line(img, pts[i], pts[i + 1], ROAD_COLOR, 1)
	var lines := ["# %s: %d x %d px, north up, %.1f m a pixel; ground %.0f to %.0f m" % [out.get_file(), _px, _px, m, lowest, highest]]
	var places := ZoneLayout.SITES.duplicate()
	places["Coldrun"] = ZoneLayout.COLDRUN_ARRIVAL
	places["the Old Watch"] = Vector2.ZERO
	places["Wraith Gate arch"] = ZoneLayout.WRAITH_GATE_ARCH
	for water: Dictionary in ZoneLayout.WATERS:
		places[water["name"]] = water["center"]
	for place: String in places:
		var p: Vector2 = places[place]
		var q := _pixel(p)
		_dot(img, q, 5 if place == "Coldrun" else 3, Color.BLACK if place == "Coldrun" else SITE_COLOR)
		lines.append("%s: pixel (%d, %d), map (%d, %d), ground %.0f m" % [place, q.x, q.y, p.x, p.y, _height(p)])
	img.save_png(out + ".png")
	var n := _ground.grid_size + 1
	var grid := PackedFloat32Array()
	grid.resize(n * n)
	for i in n:
		for j in n:
			# Grid row i is world z = -half + i * cell, map y = half - i * cell: north first.
			grid[i * n + j] = _ground.heights[i * n + j]
	var raw := FileAccess.open(out + "_heights.f32", FileAccess.WRITE)
	raw.store_buffer(grid.to_byte_array())
	raw.close()
	lines.insert(1, "# %s_heights.f32: %d x %d floats, %.0f m apart, row 0 the north edge (map y %.0f), column 0 the west edge (map x %.0f)" % [out.get_file(), n, n, _ground.cell_size, _half, -_half])
	var f := FileAccess.open(out + ".txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote %s.png and %s.txt" % [out, out])
	_ground.free()
	quit(0)


func _map(col: int, row: int) -> Vector2:
	var m := 2.0 * _half / _px
	return Vector2(-_half + (col + 0.5) * m, _half - (row + 0.5) * m)


func _pixel(p: Vector2) -> Vector2i:
	var m := 2.0 * _half / _px
	return Vector2i(int((p.x + _half) / m), int((_half - p.y) / m))


func _height(p: Vector2) -> float:
	var w := ZoneLayout.to_world_xz(p)
	return _ground.height_at(w.x, w.y)


# Low ground green, then tan, grey rock and white tops.
static func _tint(h: float) -> Color:
	var stops := [[-60.0, Color(0.55, 0.5, 0.38)], [0.0, Color(0.78, 0.72, 0.5)], [5.0, Color(0.46, 0.6, 0.32)],
		[60.0, Color(0.6, 0.62, 0.36)], [140.0, Color(0.62, 0.55, 0.42)], [260.0, Color(0.55, 0.53, 0.52)], [420.0, Color(0.95, 0.95, 0.97)]]
	for i in stops.size() - 1:
		if h <= stops[i + 1][0]:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], clampf((h - stops[i][0]) / (stops[i + 1][0] - stops[i][0]), 0.0, 1.0))
	return stops[-1][1]


func _line(img: Image, a: Vector2, b: Vector2, c: Color, r: int) -> void:
	var steps := int(a.distance_to(b) / (2.0 * _half / _px)) + 1
	for i in steps + 1:
		_dot(img, _pixel(a.lerp(b, float(i) / steps)), r, c)


func _dot(img: Image, q: Vector2i, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r and q.x + x >= 0 and q.y + y >= 0 and q.x + x < _px and q.y + y < _px:
				img.set_pixel(q.x + x, q.y + y, c)
