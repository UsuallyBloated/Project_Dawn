extends SceneTree

# Z-fighting check: builds scenes/world.tscn's town and set pieces headless
# with LowPoly.record_faces on, and looks for two faces drawn in one plane.
#
# Two faces that lie in the same plane and overlap flicker: the depth buffer
# cannot say which is in front. The scenery is boxes and sheets placed by
# numbers, so a flush face is one careless number away, and nobody sees it
# until it shimmers in a build. This tool finds them from the geometry:
#
#   FLUSH    two faces of different solids, facing the same way, within
#            PLANE_GAP of one plane, overlapping by MIN_OVERLAP or more, where
#            no solid covers the place (a point just off the faces is in the
#            open).
#   GROUND   a face that looks up and lies in the terrain's surface (a floor
#            or a rug laid exactly on the ground).
#
# Faces that meet back to back (a box standing on a box, a wall's end against
# a wall's side) share a plane too and are not reported: each is hidden by the
# other's body. Nor is the underside of something standing on the ground, or
# a hand above it where the ground slopes away. The fix for a hit is in the script that placed the piece:
# lift, sink or stand one of the two proud by a few centimetres (low_poly.gd's
# header has the rule).
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_zone_zfight.gd [-- --list] [--solids]
# --list prints every hit instead of three per pair of pieces; --solids also
# prints the size and height of the two solids behind each (as it finds them).
#
# Exit code 1 on any hit, 2 when the scene cannot be loaded, 0 otherwise.

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const DRESSING_NODES := ["Town", "Landmarks"]
# Two faces this close to one plane (metres) share it.
const PLANE_GAP := 0.008
# ...when their normals agree this closely.
const SAME_WAY := 0.9995
# An overlap smaller than this (square metres) is a seam, not a fight.
const MIN_OVERLAP := 0.004
# How far off a face a point is taken, to ask whether a solid covers it.
const NUDGE := 0.02
# A face that looks straight down this close to the ground is an underside
# nobody's eye gets under (a house standing a hand above a slope).
const UNDERSIDE_REACH := 1.5
# Normals are sorted into buckets this fine. The grating is set half a cell
# off zero, so the commonest normals (along an axis) sit in the middle of a
# cell, and a normal within NORMAL_SLACK of a cell's edge goes into the cells
# on both sides of it: two normals a rounding error apart always share one.
const NORMAL_GRID := 40.0
const NORMAL_SLACK := 0.002
# The grid the solids are indexed on, to find what might cover a point.
const CELL := 3.0
# The grid faces are sorted into, so only near ones are compared.
const FACE_CELL := 4.0
# How far a corner of an overlap is drawn towards its middle before it is
# asked whether a solid covers it there.
const INSET := 0.15

var _terrain: TerrainMesh
# One entry per primitive: {piece, closed, planes (outward normal and offset
# per triangle), lo, hi}.
var _prims: Array = []
# One entry per triangle: [normal, offset, a, b, c, primitive index].
var _tris: Array = []
var _cells: Dictionary = {}
var _hits: Dictionary = {}
var _hit_count := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	LowPoly.record_faces = true
	var packed := load(WORLD_SCENE) as PackedScene
	if packed == null:
		printerr("Cannot load %s." % WORLD_SCENE)
		quit(2)
		return
	var started := Time.get_ticks_msec()
	var world := packed.instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	await process_frame
	var terrain := world.get_node_or_null("TerrainMesh") as TerrainMesh
	if terrain == null:
		printerr("%s has no TerrainMesh." % WORLD_SCENE)
		quit(2)
		return
	_terrain = terrain

	for dressing_name in DRESSING_NODES:
		var node := world.get_node_or_null(dressing_name) as ZoneDressing
		if node == null:
			printerr("%s has no %s node." % [WORLD_SCENE, dressing_name])
			quit(2)
			return
		var xf := node.global_transform
		for f in node.faces():
			_add_primitive("%s/%s" % [dressing_name, f[0]], xf * (f[1] as PackedVector3Array), f[2])
	if _tris.is_empty():
		printerr("No faces recorded: is LowPoly.record_faces read by the builders?")
		quit(2)
		return

	_find_flush()
	_find_in_ground(terrain)
	_report(started)


# Every hit, and the exit code.
func _report(started: int) -> void:
	var list_all := OS.get_cmdline_user_args().has("--list")
	var pairs := _hits.keys()
	pairs.sort()
	for pair in pairs:
		var entries: Array = _hits[pair]
		print("FAIL  %s: %d place(s)" % [pair, entries.size()])
		var shown := entries.size() if list_all else mini(3, entries.size())
		for i in shown:
			print("        %s" % entries[i])
	print("%d solids and sheets, %d faces, %d ms: %d place(s) where two faces share a plane." % [
		_prims.size(), _tris.size(), Time.get_ticks_msec() - started, _hit_count])
	if _hit_count == 0:
		print("No two faces drawn in one plane.")
	quit(1 if _hit_count > 0 else 0)


# --- Gathering -------------------------------------------------------------

func _add_primitive(piece: String, pts: PackedVector3Array, closed: bool) -> void:
	var mid := Vector3.ZERO
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p in pts:
		mid += p
		lo = lo.min(p)
		hi = hi.max(p)
	mid /= pts.size()
	var index := _prims.size()
	var planes: Array = []
	for t in range(0, pts.size() - 2, 3):
		var a := pts[t]
		var b := pts[t + 1]
		var c := pts[t + 2]
		var n := (b - a).cross(c - a)
		if n.length() < 1e-6:
			continue
		n = n.normalized()
		if closed:
			# A solid's face looks away from its middle, however it was wound.
			if n.dot(a - mid) < 0.0:
				n = -n
			planes.append([n, n.dot(a)])
			_tris.append([n, n.dot(a), a, b, c, index])
		else:
			# A sheet is seen from both sides.
			_tris.append([n, n.dot(a), a, b, c, index])
			_tris.append([-n, -n.dot(a), a, b, c, index])
	_prims.append({"piece": piece, "closed": closed, "planes": planes, "lo": lo, "hi": hi})
	if closed:
		for cx in range(int(floor(lo.x / CELL)), int(floor(hi.x / CELL)) + 1):
			for cz in range(int(floor(lo.z / CELL)), int(floor(hi.z / CELL)) + 1):
				var key := Vector2i(cx, cz)
				if not _cells.has(key):
					_cells[key] = PackedInt32Array()
				_cells[key].append(index)


# Whether a point is out of sight: under the ground, or inside a solid other
# than `skip_a` and `skip_b`.
func _covered(p: Vector3, skip_a: int, skip_b: int) -> bool:
	var origin := _terrain.global_position
	if p.y < origin.y + _terrain.height_at(p.x - origin.x, p.z - origin.z):
		return true
	return _inside_a_solid(p, skip_a, skip_b)


func _inside_a_solid(p: Vector3, skip_a: int, skip_b: int) -> bool:
	var found = _cells.get(Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL))))
	if found == null:
		return false
	for index in found:
		if index == skip_a or index == skip_b:
			continue
		var prim: Dictionary = _prims[index]
		var lo: Vector3 = prim["lo"]
		var hi: Vector3 = prim["hi"]
		if p.x < lo.x or p.y < lo.y or p.z < lo.z or p.x > hi.x or p.y > hi.y or p.z > hi.z:
			continue
		var inside := true
		for plane in prim["planes"]:
			if (plane[0] as Vector3).dot(p) - float(plane[1]) > 0.001:
				inside = false
				break
		if inside:
			return true
	return false


# --- Flush faces -------------------------------------------------------------

func _find_flush() -> void:
	var seen: Dictionary = {}
	# Faces that look the same way, then faces near each other: two faces are
	# only compared when a cell of the grid holds a corner box of both.
	var buckets: Dictionary = {}
	for i in _tris.size():
		var n: Vector3 = _tris[i][0]
		var lo_key := _normal_cell(n - Vector3.ONE * NORMAL_SLACK)
		var hi_key := _normal_cell(n + Vector3.ONE * NORMAL_SLACK)
		for kx in range(lo_key.x, hi_key.x + 1):
			for ky in range(lo_key.y, hi_key.y + 1):
				for kz in range(lo_key.z, hi_key.z + 1):
					var key := Vector3i(kx, ky, kz)
					if not buckets.has(key):
						buckets[key] = PackedInt32Array()
					buckets[key].append(i)
	for key in buckets:
		var members: PackedInt32Array = buckets[key]
		if members.size() < 2:
			continue
		var grid: Dictionary = {}
		for index in members:
			var t: Array = _tris[index]
			var lo := (t[2] as Vector3).min(t[3]).min(t[4]) - Vector3.ONE * PLANE_GAP
			var hi := (t[2] as Vector3).max(t[3]).max(t[4]) + Vector3.ONE * PLANE_GAP
			for cx in range(int(floor(lo.x / FACE_CELL)), int(floor(hi.x / FACE_CELL)) + 1):
				for cy in range(int(floor(lo.y / FACE_CELL)), int(floor(hi.y / FACE_CELL)) + 1):
					for cz in range(int(floor(lo.z / FACE_CELL)), int(floor(hi.z / FACE_CELL)) + 1):
						var cell := Vector3i(cx, cy, cz)
						if not grid.has(cell):
							grid[cell] = PackedInt32Array()
						grid[cell].append(index)
		for cell in grid:
			var here: PackedInt32Array = grid[cell]
			for m in here.size():
				var ti: Array = _tris[here[m]]
				for k in range(m + 1, here.size()):
					var tj: Array = _tris[here[k]]
					if ti[5] == tj[5]:
						continue
					if (ti[0] as Vector3).dot(tj[0]) < SAME_WAY:
						continue
					# How far the second face's corners stand off the first's
					# plane, measured from a corner of the first: small
					# numbers, so it is exact far from the origin too (a
					# plane's offset from the world's origin is not, two
					# kilometres out).
					var n: Vector3 = ti[0]
					var base: Vector3 = ti[2]
					if absf(n.dot((tj[2] as Vector3) - base)) >= PLANE_GAP or absf(n.dot((tj[3] as Vector3) - base)) >= PLANE_GAP or absf(n.dot((tj[4] as Vector3) - base)) >= PLANE_GAP:
						continue
					var pair_key := Vector2i(mini(here[m], here[k]), maxi(here[m], here[k]))
					if seen.has(pair_key):
						continue
					seen[pair_key] = true
					_test_pair(ti, tj)


# The bucket a normal falls in.
func _normal_cell(n: Vector3) -> Vector3i:
	return Vector3i(int(floor(n.x * NORMAL_GRID + 0.5)), int(floor(n.y * NORMAL_GRID + 0.5)), int(floor(n.z * NORMAL_GRID + 0.5)))


func _test_pair(ti: Array, tj: Array) -> void:
	# A quick box test before the exact one.
	var lo_i := (ti[2] as Vector3).min(ti[3]).min(ti[4])
	var hi_i := (ti[2] as Vector3).max(ti[3]).max(ti[4])
	var lo_j := (tj[2] as Vector3).min(tj[3]).min(tj[4])
	var hi_j := (tj[2] as Vector3).max(tj[3]).max(tj[4])
	if lo_i.x > hi_j.x or lo_j.x > hi_i.x or lo_i.y > hi_j.y or lo_j.y > hi_i.y or lo_i.z > hi_j.z or lo_j.z > hi_i.z:
		return
	var n: Vector3 = ti[0]
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var origin: Vector3 = ti[2]
	var poly_i := _flat([ti[2], ti[3], ti[4]], origin, u, v)
	var poly_j := _flat([tj[2], tj[3], tj[4]], origin, u, v)
	var area := 0.0
	var mid := Vector2.ZERO
	var shared := PackedVector2Array()
	for piece in Geometry2D.intersect_polygons(poly_i, poly_j):
		area += ZoneObstacleBake.area(piece)
		for c in piece:
			mid += c
			shared.append(c)
	if area < MIN_OVERLAP or shared.is_empty():
		return
	mid /= shared.size()
	# The overlap is in the open if any of these is: its middle, and each of
	# its corners drawn a little way in (a rug may cover the middle of a floor
	# that shows all round it).
	var at := origin + u * mid.x + v * mid.y
	var open := not _covered(at + n * NUDGE, ti[5], tj[5])
	for c in shared:
		if open:
			break
		var inner := c.lerp(mid, INSET)
		var p := origin + u * inner.x + v * inner.y
		if not _covered(p + n * NUDGE, ti[5], tj[5]):
			open = true
			at = p
	if not open:
		return
	if n.y < -0.999 and at.y - _ground_under(at) < UNDERSIDE_REACH:
		return
	var a: String = _prims[ti[5]]["piece"]
	var b: String = _prims[tj[5]]["piece"]
	_hit("FLUSH %s + %s" % [a, b] if a <= b else "FLUSH %s + %s" % [b, a], at, "%.0f cm2, facing (%.2f, %.2f, %.2f)" % [area * 10000.0, n.x, n.y, n.z])
	if OS.get_cmdline_user_args().has("--solids"):
		for index in [ti[5], tj[5]]:
			var prim: Dictionary = _prims[index]
			var size: Vector3 = (prim["hi"] as Vector3) - (prim["lo"] as Vector3)
			print("          solid %d: %.2f x %.2f x %.2f m, from %.2f to %.2f m up, plane offset %.4f" % [index, size.x, size.y, size.z, (prim["lo"] as Vector3).y, (prim["hi"] as Vector3).y, float(ti[1]) if index == ti[5] else float(tj[1])])


func _ground_under(at: Vector3) -> float:
	var origin := _terrain.global_position
	return origin.y + _terrain.height_at(at.x - origin.x, at.z - origin.z)


func _flat(corners: Array, origin: Vector3, u: Vector3, v: Vector3) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in corners:
		var d: Vector3 = c - origin
		out.append(Vector2(d.dot(u), d.dot(v)))
	# Counter-clockwise, for the clipper.
	if (out[1] - out[0]).cross(out[2] - out[0]) < 0.0:
		out.reverse()
	return out


# --- Faces in the ground -------------------------------------------------------

func _find_in_ground(terrain: TerrainMesh) -> void:
	var origin := terrain.global_position
	for t in _tris:
		var n: Vector3 = t[0]
		if n.y < 0.999:
			continue
		var in_ground := true
		for c in [t[2], t[3], t[4]]:
			var p: Vector3 = c
			if absf(p.y - (origin.y + terrain.height_at(p.x - origin.x, p.z - origin.z))) >= PLANE_GAP:
				in_ground = false
				break
		if not in_ground:
			continue
		# In the open if its middle is, or any corner drawn a little way in.
		var mid: Vector3 = ((t[2] as Vector3) + t[3] + t[4]) / 3.0
		var at := mid
		var open := not _covered(mid + Vector3.UP * NUDGE, t[5], -1)
		for c in [t[2], t[3], t[4]]:
			if open:
				break
			var p: Vector3 = (c as Vector3).lerp(mid, INSET)
			if not _covered(p + Vector3.UP * NUDGE, t[5], -1):
				open = true
				at = p
		if not open:
			continue
		_hit("GROUND %s" % _prims[t[5]]["piece"], at, "a face that looks up, lying in the terrain")


func _hit(group: String, at: Vector3, what: String) -> void:
	if not _hits.has(group):
		_hits[group] = []
	var m := ZoneLayout.to_map(at)
	_hits[group].append("map (%.2f, %.2f), %.2f m up: %s" % [m.x, m.y, at.y, what])
	_hit_count += 1
