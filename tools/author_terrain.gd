extends SceneTree

# Terrain author: composes the zone's ground into the TerrainMesh's heights in
# scenes/world.tscn, after a report that fails on ground a camp or an NPC could
# not stand on, and paints the ground's colours and surfaces (the kinds of
# ground, the roads, the shore).
#
# Run from the client repo root:
#   godot --headless --path . -s tools/author_terrain.gd -- <server data dir>
#   godot --headless --path . -s tools/author_terrain.gd -- <server data dir> --report-only
#   godot --headless --path . -s tools/author_terrain.gd -- <server data dir> --paint-only
#
# The server data dir is where zone_camps.toml and npcs.toml live (the report
# needs them); always pass it, since the default is the deploy checkout.
#
# The ground inside the zone's edge, the bay's bed and Coldrun's terraces are a
# file (`ground_file` in data/terrain_features.toml: data/valley/ground.f32,
# made by tools/import_valley.py from the art agent's design): one height for
# every grid vertex, by rows from the north, not-a-number where nothing was
# designed. What this tool adds is the mountains round it ([[mountains]]).
#
# Two frames meet here. The ground file and data/zone_layout.gd are a map (x
# east, y north); the scene's heights, the paint and the server's files are the
# world, where north is -Z (ZoneLayout.to_world). The report prints world
# coordinates for what the server places (what /loc raw prints) and map points
# for the rest.
#
# The report: for every camp spawn and the four corners of its jitter square,
# and for every NPC, the steepest slope under it (FAIL past 55 degrees, the
# steepest floor a body stands on, fall.rs::FLOOR_MAX_ANGLE_DEG); Coldrun's
# terraces (FAIL if any is not at its level); the edge (FAIL if a camp spawn or
# an NPC stands within EDGE_CLEARANCE_M of the mountains, or a road runs outside
# it); each road's steepest grade and the nearest it comes to a camp; the waters
# (closed at their edges, deep enough to swim); how much of the ground is floor,
# too steep to stand on (55 to 60 degrees: a body slides, a step up is still
# allowed) and face (past 60: a step up is refused); every place that is a home
# in data/valley_layout.gd against the camp of its name (FAIL past
# SITE_DRIFT_M); and who can walk where: a walk from Coldrun must reach every
# camp spawn and every place, and must reach neither the plate's outer edge nor
# any triangle wholly outside the walkable edge. Nothing is written when the
# report fails.
#
# What it writes: the TerrainMesh node's grid_size, cell_size and heights
# (the node builds its meshes and colliders from them at load), and the paint
# textures. Every other byte of the scene is left alone. Then run
# `godot --headless --path . --import` (the paint is an imported texture),
# tools/export_terrain.gd (with the path) and tools/check_terrain_lockstep.gd.
#
# Exit code 0 when written (or a clean report with --report-only), 1 when the
# report fails, 2 when a file cannot be read, 3 when the scene cannot be
# written as expected.

const FEATURES_PATH := "res://data/terrain_features.toml"
const WORLD_SCENE_PATH := "res://scenes/world.tscn"
const PAINT_PATH := "res://assets/textures/environment/zone_paint.png"
# The surface maps: what the ground is made of, painted from the same layout as
# the colours. Each channel of each map is one painted texture's share
# (assets/materials/terrain.gdshader reads them): the first map dirt, forest
# floor and dry grass, the second scree, sand and tilled field.
const SURFACE_PATHS := [
	"res://assets/textures/environment/zone_surface_a.png",
	"res://assets/textures/environment/zone_surface_b.png"]
const DEFAULT_SERVER_DATA := "F:/Projects/server/crates/projectdawn-server/data"
const Exporter := preload("res://tools/export_terrain.gd")
const Layout := preload("res://data/zone_layout.gd")
const Ground := preload("res://scripts/zone/zone_ground.gd")

# The steepest floor a body (a player's or a mob's) stands on, fall.rs.
const FLOOR_MAX_ANGLE_DEG := 55.0
# The steepest step up the server allows, terrain.rs::SLOPE_LIMIT_DEG.
const SLOPE_LIMIT_DEG := 60.0
# How far either side of a water's reach its edge is looked at, metres.
const WATER_EDGE_BAND := 15.0
# The server's rules for a river (world/water.rs RIVER_MAX_GRADE, MAX_CURRENT),
# repeated so the report fails before the server would refuse to boot.
const RIVER_MAX_GRADE := 1.0
const RIVER_MAX_CURRENT := 1.3
# A reach falling more steeply than this is a chute or a fall: the bed's depth
# at its foot must be at least RIVER_POOL_DEPTH (the server's CUSHION_DEPTH,
# water that catches a fall).
const RIVER_STEEP_GRADE := 0.1
const RIVER_POOL_DEPTH := 2.0
# A home further than this from its camp's nearest spawn has drifted
# (tools/check_compass.gd reads it too).
const SITE_DRIFT_M := 80.0
const DEFAULT_CAMP_RADIUS := 3.0
# How far into the mountains their foot is reckoned from the highest ground
# beside it (`foot_of_mountains`), metres.
const WALL_DEPTH := 35.0
# A height closer to 0 than this is 0 (float noise in the composition).
const FLAT_EPSILON := 0.0001
# Every height is rounded to this, so the text the scene and the server's file
# carry is short and both sides read back the same 32-bit number.
const HEIGHT_STEP := 0.0001
# The paint texture: this many pixels a side over the whole plate.
const PAINT_SIZE := 2048
# The ground paint turns to the mountains' rock over this far past the edge.
const PAINT_EDGE_FADE := 26.0
# A camp spawn or an NPC closer to the mountains than this has no room.
const EDGE_CLEARANCE_M := 60.0
# A road steeper than this, or closer to a camp than ROAD_CAMP_WARN_M, is worth a look.
const ROAD_WARN_DEG := 20.0
const ROAD_CAMP_WARN_M := 80.0

const TERRAIN_NODE_HEADER := "[node name=\"TerrainMesh\" type=\"Node3D\" parent=\".\"]"


func _initialize() -> void:
	var data_dir := DEFAULT_SERVER_DATA
	var report_only := false
	var paint_only := false
	for a in OS.get_cmdline_user_args():
		if a == "--report-only":
			report_only = true
		elif a == "--paint-only":
			paint_only = true
		else:
			data_dir = a
	quit(_run(data_dir, report_only, paint_only))


func _run(data_dir: String, report_only: bool, paint_only: bool) -> int:
	var features := parse_features(FEATURES_PATH)
	if features.has("error"):
		printerr("Cannot read %s: %s" % [FEATURES_PATH, features["error"]])
		return 2
	var scene := Exporter.read_scene(WORLD_SCENE_PATH)
	if scene.has("error"):
		printerr("Cannot read the terrain from %s: %s" % [WORLD_SCENE_PATH, scene["error"]])
		return 2
	var camps := parse_camps(data_dir.path_join("zone_camps.toml"))
	var npcs := parse_npcs(data_dir.path_join("npcs.toml"))
	if camps.is_empty() or npcs.is_empty():
		printerr("No camps or NPCs read from %s (pass the server's data dir after --)." % data_dir)
		return 2

	var terrain := {
		"grid_size": int(features["grid_size"]),
		"cell_size": float(features["cell_size"]),
		"origin": scene["origin"],
		"floor_y": scene["floor_y"],
	}
	terrain.merge(edge_distances(features, terrain))
	terrain["heights"] = compose(features, terrain)
	if (terrain["heights"] as PackedFloat32Array).is_empty():
		return 2

	var fails := report(terrain, features, camps, npcs)
	if fails > 0:
		print("\n%d FAIL(s): nothing written." % fails)
		return 1
	if report_only:
		print("\nReport clean (--report-only: nothing written).")
		return 0
	var paint_code := _write_paint(terrain)
	if paint_code != 0:
		return paint_code
	if paint_only:
		print("\nPainted only (--paint-only: the scene's heights are as they were).")
		return 0
	var scene_code := _write_scene(terrain)
	if scene_code == 0:
		# The ground changed, so what stands on it moved too: both exports, or
		# the server runs a different ground and different obstacles from the
		# client's (check_terrain_lockstep.gd and check_obstacle_lockstep.gd
		# catch the omission, after the fact).
		print("\nWritten. Next, so both sides stand on this ground: tools/export_terrain.gd (the server's terrain.toml), then tools/export_obstacles.gd (the scenery's prisms, both repos), then tools/check_all.ps1.")
	return scene_code


# --- The features file ---------------------------------------------------

# The shape data/terrain_features.toml uses: top-level `key = value` lines,
# `[[name]]` tables (each appended to an array under that name), values that
# are numbers, quoted strings or arrays of numbers, and `#` comments. Not a general TOML reader.
static func parse_features(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "cannot open (error %d)" % FileAccess.get_open_error()}
	var out := {}
	var current: Dictionary = out
	var line_no := 0
	while not f.eof_reached():
		line_no += 1
		var line := _strip_comment(f.get_line()).strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("[[") and line.ends_with("]]"):
			var table_name := line.substr(2, line.length() - 4).strip_edges()
			if not out.has(table_name):
				out[table_name] = []
			current = {}
			out[table_name].append(current)
			continue
		var eq := line.find("=")
		if eq < 0:
			return {"error": "line %d is not key = value: %s" % [line_no, line]}
		var key := line.substr(0, eq).strip_edges()
		var value = _parse_value(line.substr(eq + 1).strip_edges())
		if value == null:
			return {"error": "line %d has a value this reader does not know: %s" % [line_no, line]}
		current[key] = value
	if not (out.has("grid_size") and out.has("cell_size")):
		return {"error": "grid_size and cell_size are required"}
	return out


static func _strip_comment(line: String) -> String:
	var in_string := false
	for i in line.length():
		var c := line[i]
		if c == "\"":
			in_string = not in_string
		elif c == "#" and not in_string:
			return line.substr(0, i)
	return line


static func _parse_value(s: String) -> Variant:
	if s.begins_with("\"") and s.ends_with("\"") and s.length() >= 2:
		return s.substr(1, s.length() - 2)
	if s.begins_with("[") and s.ends_with("]"):
		var arr: Array = []
		for part in s.substr(1, s.length() - 2).split(","):
			var p := part.strip_edges()
			if p.is_empty():
				continue
			if not p.is_valid_float():
				return null
			arr.append(float(p))
		return arr
	if s.is_valid_float():
		return float(s)
	return null


# --- The composition -----------------------------------------------------

static func smoothstep01(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


# The distance from p to the segment a..b (its ends rounded).
static func segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	var t := 0.0 if len2 == 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


# The map point a grid vertex reads: the vertex's world (x, z) on the map. The
# heights and the edge mask both read it, so they agree on every vertex.
static func vertex_map_point(origin: Vector3, half: float, cell: float, ix: int, iz: int) -> Vector2:
	return Layout.to_map_xz(Vector2(origin.x - half + ix * cell, origin.z - half + iz * cell))


# The designed heights as the ground file holds them: map rows from the north,
# which are the world's rows as they stand. Not-a-number where nothing was
# designed (the mountains), or empty when the file is not this grid's.
static func designed_ground(features: Dictionary, row: int) -> PackedFloat32Array:
	var path: String = features.get("ground_file", "")
	var held := FileAccess.get_file_as_bytes(path).to_float32_array()
	if held.size() != row * row:
		printerr("%s does not hold %d x %d heights." % [path, row, row])
		return PackedFloat32Array()
	return held


# The heights, row-major by world z then x, as the TerrainMesh stores them: the
# designed ground inside the edge, and outside it the mountains, standing on
# the ground beside them (`foot`).
static func compose(features: Dictionary, terrain: Dictionary) -> PackedFloat32Array:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var row := gs + 1
	var heights := designed_ground(features, row)
	if heights.is_empty():
		return heights
	var outside: PackedFloat32Array = terrain["outside"]
	foot_of_mountains(heights, outside, row)
	var noises := make_noises(features)
	for iz in row:
		for ix in row:
			var i := iz * row + ix
			var h := heights[i]
			if outside[i] > 0.0:
				var p := vertex_map_point(origin, gs * cell * 0.5, cell, ix, iz)
				for f in features.get("mountains", []):
					h += mountain_height(f, noises, p, outside[i])
			heights[i] = snappedf(maxf(h, float(terrain["floor_y"])), HEIGHT_STEP)
	return heights


# Carries the ground on under the mountains, in place: every vertex outside the
# edge, and any inside it that was not designed, takes the height of the ground
# beside it, ring by ring outward: the middle of what each touches, so the
# range behind has no seams. The first WALL_DEPTH metres are then lifted to the
# highest ground near them, so the cliff is reckoned from the top of whatever
# stands against it.
static func foot_of_mountains(heights: PackedFloat32Array, outside: PackedFloat32Array, row: int) -> void:
	var known := PackedByteArray()
	known.resize(row * row)
	var ring := PackedInt32Array()
	for i in row * row:
		if outside[i] <= 0.0 and not is_nan(heights[i]):
			known[i] = 1
	var waiting := PackedInt32Array()
	for i in row * row:
		if known[i] == 0:
			waiting.append(i)
	while not waiting.is_empty():
		var later := PackedInt32Array()
		var found := PackedFloat32Array()
		ring.clear()
		for i in waiting:
			var sum := 0.0
			var n := 0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var x := i % row + dx
					var z := i / row + dz
					if x < 0 or z < 0 or x >= row or z >= row or known[z * row + x] == 0:
						continue
					sum += heights[z * row + x]
					n += 1
			if n == 0:
				later.append(i)
			else:
				ring.append(i)
				found.append(sum / n)
		if ring.is_empty():
			return
		for k in ring.size():
			heights[ring[k]] = found[k]
			known[ring[k]] = 1
		waiting = later
	# Beside the edge, no lower than any designed ground within three grid
	# points: a cliff top a little way in must not look down on the wall.
	for i in row * row:
		if outside[i] <= 0.0 or outside[i] > WALL_DEPTH:
			continue
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				var x := i % row + dx
				var z := i / row + dz
				if x >= 0 and z >= 0 and x < row and z < row and outside[z * row + x] <= 0.0:
					heights[i] = maxf(heights[i], heights[z * row + x])
	# Nor lower than the sea: a swimmer meets the cliff at the surface, however
	# deep the bed is under it.
	for i in row * row:
		if outside[i] > 0.0:
			for sea in Layout.SEAS:
				heights[i] = maxf(heights[i], float(sea["level"]))


# How far every grid vertex is from the walkable edge. "outside": 0 for a vertex
# inside the edge (data/zone_layout.gd BASINS, or the sea's bay), else the
# metres to the nearest inside vertex. "depth": 0 for an outside vertex, else
# the metres to the nearest outside one. "sea_land": for a vertex in the bay,
# the metres to the nearest land.
static func edge_distances(features: Dictionary, terrain: Dictionary) -> Dictionary:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var row := gs + 1
	# The bay counts as inside: it is the sea's ground, never mountain, and the
	# mountains rise from its edge where the land does not meet it (the
	# headlands' faces into the water).
	var bays: Array = features.get("sea", []).map(func(f: Dictionary) -> Array: return bay_points(f))
	var inside := PackedByteArray()
	inside.resize(row * row)
	var land := PackedByteArray()
	land.resize(row * row)
	for iz in row:
		for ix in row:
			var i := iz * row + ix
			var p := vertex_map_point(origin, gs * cell * 0.5, cell, ix, iz)
			var in_bay := bays.any(func(bay: Array) -> bool: return Layout.in_polygon(bay, p))
			land[i] = 1 if Layout.inside(p) and not in_bay else 0
			inside[i] = 1 if in_bay or land[i] == 1 else 0
	return {"outside": _distance_to(inside, row, cell, 1), "depth": _distance_to(inside, row, cell, 0),
		"sea_land": _distance_to(land, row, cell, 1)}


# For every vertex, the metres to the nearest vertex whose mask is `target`
# (0 where the vertex is one): an exact Euclidean distance transform, by rows
# and then by columns (Felzenszwalb and Huttenlocher's lower envelope).
static func _distance_to(mask: PackedByteArray, row: int, cell: float, target: int) -> PackedFloat32Array:
	const FAR := 1.0e12
	var sq := PackedFloat64Array()
	sq.resize(row * row)
	var line := PackedFloat64Array()
	line.resize(row)
	for iz in row:
		for ix in row:
			line[ix] = 0.0 if mask[iz * row + ix] == target else FAR
		var done := _distance_line(line, row)
		for ix in row:
			sq[iz * row + ix] = done[ix]
	for ix in row:
		for iz in row:
			line[iz] = sq[iz * row + ix]
		var done := _distance_line(line, row)
		for iz in row:
			sq[iz * row + ix] = done[iz]
	var out := PackedFloat32Array()
	out.resize(row * row)
	for i in row * row:
		out[i] = sqrt(sq[i]) * cell
	return out


# One line of the transform: for each q, the least of f[p] + (q - p)^2.
static func _distance_line(f: PackedFloat64Array, n: int) -> PackedFloat64Array:
	var d := PackedFloat64Array()
	d.resize(n)
	var v := PackedInt32Array()
	v.resize(n)
	var z := PackedFloat64Array()
	z.resize(n + 1)
	var k := 0
	v[0] = 0
	z[0] = -INF
	z[1] = INF
	for q in range(1, n):
		var s := 0.0
		while true:
			var p := v[k]
			s = ((f[q] + float(q) * q) - (f[p] + float(p) * p)) / (2.0 * q - 2.0 * p)
			if s <= z[k] and k > 0:
				k -= 1
			else:
				break
		k += 1
		v[k] = q
		z[k] = s
		z[k + 1] = INF
	k = 0
	for q in n:
		while z[k + 1] < q:
			k += 1
		d[q] = float(q - v[k]) * (q - v[k]) + f[v[k]]
	return d


# What the mountains add at a vertex `d` metres outside the edge: the cliff at
# the foot, then the flank behind it with its crags.
#
# The cliff's height varies along the edge (`cliff_height` +/- `cliff_vary`,
# with short buttresses on top), so the foot is no even wall. Whatever the
# noise, the first `guard_depth` metres always rise `face_rise` a metre: at
# 10 m cells that is 30 m over the first row of cells, a face (past 60
# degrees) on every triangle with a corner on each side of the edge, so the
# walkable world stays closed (the report's walk, the server's
# nobody_walks_out_of_the_zone).
static func mountain_height(f: Dictionary, noises: Dictionary, p: Vector2, d: float) -> float:
	var face_rise: float = f["face_rise"]
	var cliff := float(f["cliff_height"]) * (1.0 + float(f["cliff_vary"]) * (n01(noises["cliff"], p.x, p.y) * 2.0 - 1.0))
	cliff += float(f["buttress_height"]) * (n01(noises["buttress"], p.x, p.y) - 0.5)
	var face_depth := maxf(cliff / face_rise, float(f["guard_depth"]))
	var h := face_rise * minf(d, face_depth)
	if d > face_depth:
		var back := d - face_depth
		var tall := 1.0 + float(f["range_noise"]) * (n01(noises["ranges"], p.x, p.y) * 2.0 - 1.0)
		h += float(f["flank_height"]) * tall * (1.0 - exp(-back / float(f["flank_run"])))
		var grown := smoothstep01(clampf(back / float(f["crag_fade"]), 0.0, 1.0))
		h += float(f["crag_height"]) * grown * (n01(noises["peaks"], p.x, p.y) - 0.4)
	return minf(h, float(f["max_height"]))


# The mountains' noise sources, each with its own wavelength.
static func make_noises(features: Dictionary) -> Dictionary:
	var out := {}
	for f in features.get("mountains", []):
		out = {"peaks": _noise(202, float(f["crag_wavelength"]), 3), "ranges": _noise(203, float(f["range_wavelength"]), 2),
			"cliff": _noise(205, float(f["cliff_wavelength"]), 2), "buttress": _noise(206, float(f["buttress_wavelength"]), 2)}
	return out


# A [[sea]]'s bay polygon as map points: its "bay" array is flat, x then z.
static func bay_points(f: Dictionary) -> Array:
	var flat: Array = f.get("bay", [])
	var out: Array = []
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out


# A noise source of the given wavelength, whose values n01() reads as 0 to 1.
static func _noise(seed_value: int, wavelength: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / maxf(wavelength, 1.0)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


static func n01(noise: FastNoiseLite, x: float, y: float) -> float:
	return clampf(noise.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)


# --- The server's camps and NPCs ------------------------------------------

# [{name, pos: Vector2, radius}] for every spawn in zone_camps.toml.
static func parse_camps(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var text := f.get_as_text().replace("\r\n", "\n")
	var default_radius := DEFAULT_CAMP_RADIUS
	var dr := RegEx.create_from_string("(?m)^default_radius\\s*=\\s*(-?[\\d.]+)")
	var m := dr.search(text)
	if m:
		default_radius = float(m.get_string(1))
	var desc_re := RegEx.create_from_string("desc\\s*=\\s*\"([^\"]*)\"")
	var radius_re := RegEx.create_from_string("(?m)^radius\\s*=\\s*(-?[\\d.]+)")
	var triple_re := RegEx.create_from_string("\\[\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*\\]")
	var out: Array = []
	var blocks := text.split("[[camp]]")
	for bi in range(1, blocks.size()):
		var block: String = blocks[bi]
		var dm := desc_re.search(block)
		var name := dm.get_string(1).get_slice(" \u2014 ", 0) if dm else "camp %d" % bi
		var rm := radius_re.search(block)
		var radius := float(rm.get_string(1)) if rm else default_radius
		var start := block.find("spawns = [")
		var end := block.find("\n]", start)
		if start < 0 or end < 0:
			continue
		for t in triple_re.search_all(block.substr(start + 9, end - start - 8)):
			out.append({"name": name, "pos": Vector2(float(t.get_string(1)), float(t.get_string(3))), "radius": radius})
	return out


# [{name, pos: Vector2}] for every NPC in npcs.toml.
static func parse_npcs(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var text := f.get_as_text().replace("\r\n", "\n")
	var name_re := RegEx.create_from_string("(?m)^name\\s*=\\s*\"([^\"]*)\"")
	var pos_re := RegEx.create_from_string("(?m)^pos\\s*=\\s*\\[\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*,\\s*(-?[\\d.]+)\\s*\\]")
	var out: Array = []
	var blocks := text.split("[[npc]]")
	for bi in range(1, blocks.size()):
		var nm := name_re.search(blocks[bi])
		var pm := pos_re.search(blocks[bi])
		if nm and pm:
			out.append({"name": nm.get_string(1), "pos": Vector2(float(pm.get_string(1)), float(pm.get_string(3)))})
	return out


# --- The report ----------------------------------------------------------

static func _steepest(terrain: Dictionary, points: Array) -> float:
	var worst := 0.0
	for p in points:
		worst = maxf(worst, Exporter.slope_deg_at(terrain, p.x, p.y))
	return worst


static func _jitter_square(p: Vector2, r: float) -> Array:
	return [p, p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(-r, r), p + Vector2(r, r)]


# Prints the report; returns the number of FAILs.
static func report(terrain: Dictionary, features: Dictionary, camps: Array, npcs: Array) -> int:
	var fails := 0
	var gs: int = terrain["grid_size"]
	print("Terrain: %dx%d cells of %s m, %d heights." % [gs, gs, str(terrain["cell_size"]), (gs + 1) * (gs + 1)])

	print("\nCamp spawns (the spawn and its jitter corners; FAIL past %d degrees):" % int(FLOOR_MAX_ANGLE_DEG))
	for c in camps:
		var p: Vector2 = c["pos"]
		var steep := _steepest(terrain, _jitter_square(p, c["radius"]))
		var bad := steep > FLOOR_MAX_ANGLE_DEG
		if bad:
			fails += 1
		print("  %-4s %-28s (%7.1f, %7.1f)  ground %6.1f m, steepest %4.1f deg" % [
			"FAIL" if bad else "ok", c["name"], p.x, p.y, Exporter.ground_at(terrain, p.x, p.y), steep])

	# Every NPC stands on level ground at one of Coldrun's levels above the sea.
	print("\nNPCs:")
	var levels: Array = []
	for f in features.get("terrace", []):
		if float(f["level"]) > 0.0:
			levels.append(float(f["level"]))
	for n in npcs:
		var p: Vector2 = n["pos"]
		var steep := Exporter.slope_deg_at(terrain, p.x, p.y)
		var h := Exporter.ground_at(terrain, p.x, p.y)
		var bad := steep > FLOOR_MAX_ANGLE_DEG or not levels.any(func(level: float) -> bool: return absf(h - level) <= FLAT_EPSILON)
		if bad:
			fails += 1
		print("  %-4s %-28s (%7.1f, %7.1f)  ground %6.1f m, steepest %4.1f deg" % ["FAIL" if bad else "ok", n["name"], p.x, p.y, h, steep])

	print("\nColdrun's terraces ([[terrace]], every grid point):")
	for f in features.get("terrace", []):
		var r: Array = f["rect"]
		var off := 0
		for x in range(int(ceilf(r[0] / 10.0)) * 10, int(r[2]) + 1, 10):
			for y in range(int(ceilf(r[1] / 10.0)) * 10, int(r[3]) + 1, 10):
				var w := Layout.to_world_xz(Vector2(x, y))
				if absf(Exporter.ground_at(terrain, w.x, w.y) - float(f["level"])) > 0.001:
					off += 1
		if off > 0:
			fails += 1
		print("  %-4s %-24s %d points off its level (%.1f m)" % ["FAIL" if off > 0 else "ok", f["name"], off, float(f["level"])])

	fails += _report_edge(terrain, camps, npcs)
	fails += _report_roads(terrain, camps)
	fails += _report_homes(terrain, camps)
	fails += _report_water(terrain, features, camps, npcs)
	fails += _report_rivers(terrain)
	fails += _report_walk(terrain, camps)
	return fails


# The value a per-vertex grid holds nearest a point: the least of the four
# corners of the cell the point is in.
static func _grid_least(terrain: Dictionary, grid: PackedFloat32Array, p: Vector2) -> float:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	var cx := clampi(int((p.x - origin.x + half) / cell), 0, gs - 1)
	var cz := clampi(int((p.y - origin.z + half) / cell), 0, gs - 1)
	var i := cz * (gs + 1) + cx
	return minf(minf(grid[i], grid[i + 1]), minf(grid[i + gs + 1], grid[i + gs + 2]))


# The walkable edge: how much of the plate is inside it, and whether every
# camp spawn and NPC has room between it and the mountains.
static func _report_edge(terrain: Dictionary, camps: Array, npcs: Array) -> int:
	var depth: PackedFloat32Array = terrain["depth"]
	var inside := 0
	for v in depth:
		if v > 0.0:
			inside += 1
	var cell: float = terrain["cell_size"]
	print("\nThe edge: %.2f square km inside it (the bay with it), the rest mountain. FAIL within %d m of the mountains:" % [
		inside * cell * cell / 1.0e6, int(EDGE_CLEARANCE_M)])
	var fails := 0
	var tightest := INF
	var tightest_name := ""
	for entry in camps + npcs:
		var p: Vector2 = entry["pos"]
		var room := _grid_least(terrain, depth, p)
		if room < tightest:
			tightest = room
			tightest_name = entry["name"]
		if room < EDGE_CLEARANCE_M:
			fails += 1
			print("  FAIL %-28s (%7.1f, %7.1f) is %.0f m from the mountains" % [entry["name"], p.x, p.y, room])
	if fails == 0:
		print("  ok   every camp spawn and NPC has room (the nearest: %s, %.0f m)" % [tightest_name, tightest])
	return fails


# Each road: its length, its steepest grade (along the road, every 2 m), the
# nearest it comes to a camp spawn, and whether it stays inside the edge (it
# may end on it: a door stands at the mountains' foot).
static func _report_roads(terrain: Dictionary, camps: Array) -> int:
	print("\nRoads (WARN past %d degrees or within %d m of a camp spawn; FAIL outside the edge):" % [int(ROAD_WARN_DEG), int(ROAD_CAMP_WARN_M)])
	var fails := 0
	for road in Layout.ROADS:
		var pts := Layout.road_points(road)
		var length := 0.0
		var steepest := 0.0
		var steep_at := Vector2.ZERO
		var outside := 0.0
		var end := pts[pts.size() - 1]
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			length += seg
			var steps := maxi(1, int(seg / 2.0))
			for k in steps:
				var q := a.lerp(b, float(k) / steps)
				var r := a.lerp(b, float(k + 1) / steps)
				var run := q.distance_to(r)
				var qw := Layout.to_world_xz(q)
				var rw := Layout.to_world_xz(r)
				var deg := rad_to_deg(atan(absf(Exporter.ground_at(terrain, rw.x, rw.y) - Exporter.ground_at(terrain, qw.x, qw.y)) / run))
				if deg > steepest:
					steepest = deg
					steep_at = qw
				if not Layout.inside(q) and q.distance_to(end) > 30.0:
					outside += run
		var nearest := INF
		var nearest_name := ""
		for c in camps:
			var cp := Layout.to_map_xz(c["pos"])
			for i in pts.size() - 1:
				var d := segment_distance(cp, pts[i], pts[i + 1])
				if d < nearest:
					nearest = d
					nearest_name = c["name"]
		var mark := "ok"
		if outside > 0.0:
			mark = "FAIL"
			fails += 1
		elif steepest > ROAD_WARN_DEG or nearest < ROAD_CAMP_WARN_M:
			mark = "WARN"
		print("  %-4s %-18s %5d m, steepest %4.1f deg at (%d, %d), nearest camp %s at %.0f m%s" % [
			mark, road["name"], int(length), steepest, int(steep_at.x), int(steep_at.y), nearest_name, nearest,
			"" if outside <= 0.0 else ", %.0f m of it OUTSIDE the edge" % outside])
	return fails


# Every home in the layout (a place its creatures live in) against the camp of
# its name: a home with no camp, a camp with no home, or the two apart (a camp
# moved, or a map and the server's files the opposite way round) puts the mobs
# where the zone shows nothing.
static func _report_homes(terrain: Dictionary, camps: Array) -> int:
	print("\nHomes (data/zone_layout.gd PLACES) against their camps (FAIL past %d m):" % int(SITE_DRIFT_M))
	var fails := 0
	var homes := {}
	for place: Dictionary in Layout.PLACES:
		if place["home_of"] == "":
			continue
		homes[place["name"]] = true
		var worst := 0.0
		var found := 0
		for c in camps:
			if (c["name"] as String).begins_with(place["name"]):
				found += 1
				worst = maxf(worst, maxf(Layout.to_world_xz(place["at"]).distance_to(c["pos"]) - float(place["radius"]), 0.0))
		var bad := found == 0 or worst > SITE_DRIFT_M
		if bad:
			fails += 1
		print("  %-4s %-20s %-22s %2d spawns, the furthest %.0f m outside it; ground %.0f m" % ["FAIL" if bad else "ok", place["name"], place["home_of"],
			found, worst, _ground_on_map(terrain, place["at"])])
	for c in camps:
		if not homes.keys().any(func(home: String) -> bool: return (c["name"] as String).begins_with(home)):
			fails += 1
			print("  FAIL %-28s is a camp at no place of the layout" % c["name"])
	return fails


static func _ground_on_map(terrain: Dictionary, p: Vector2) -> float:
	var w := Layout.to_world_xz(p)
	return Exporter.ground_at(terrain, w.x, w.y)


# Rivers (data/zone_layout.gd RIVERS; docs/design/rivers_and_currents.md). FAIL
# when one breaks a rule the server holds at boot (uphill, steeper than
# RIVER_MAX_GRADE, a current over RIVER_MAX_CURRENT, not ending in still water
# at its level); when it has no swimming depth; when it is open at its banks or
# its source (water at the edge of its reach); when a steep reach ends in a
# pool shallower than RIVER_POOL_DEPTH (a ride down it must land in water that
# would catch a fall); or when a road runs through swimming depth (a road
# crosses a river at a ford, which is waded). Its fords are listed.
static func _report_rivers(terrain: Dictionary) -> int:
	var fails := 0
	print("\nRivers (%d in data/zone_layout.gd):" % Layout.RIVERS.size())
	for river in Layout.RIVERS:
		var river_name: String = river["name"]
		var points: Array = river["points"]
		# The rules the server holds when it loads the river.
		var broken := ""
		for i in points.size():
			var a: Dictionary = points[i]
			if float(a["speed"]) < 0.0 or float(a["speed"]) > RIVER_MAX_CURRENT:
				broken = "a current of %.2f m/s" % float(a["speed"])
			if i + 1 < points.size():
				var b: Dictionary = points[i + 1]
				var run := (a["at"] as Vector2).distance_to(b["at"])
				if float(b["level"]) > float(a["level"]):
					broken = "it runs uphill at map (%d, %d)" % [int(b["at"].x), int(b["at"].y)]
				elif (float(a["level"]) - float(b["level"])) / run > RIVER_MAX_GRADE:
					broken = "it falls steeper than %.1f at map (%d, %d)" % [RIVER_MAX_GRADE, int(b["at"].x), int(b["at"].y)]
		var mouth: Dictionary = points[points.size() - 1]
		var ends_in := ""
		for water in Layout.WATERS:
			if (mouth["at"] as Vector2).distance_to(water["center"]) <= float(water["radius"]) \
					and absf(float(mouth["level"]) - float(water["level"])) <= 0.01:
				ends_in = water["name"]
		for sea in Layout.SEAS:
			if Layout.in_polygon(sea["outline"], mouth["at"]) \
					and absf(float(mouth["level"]) - float(sea["level"])) <= 0.01:
				ends_in = sea["name"]
		if ends_in.is_empty():
			broken = "it does not end in still water at that water's level"
		print("  %-4s %-24s %s" % ["ok" if broken.is_empty() else "FAIL", river_name,
			("downhill, under the steepest grade and the fastest current, into " + ends_in) if broken.is_empty() else broken])
		if not broken.is_empty():
			fails += 1
		# Depth along the line, its fords, and the steep reaches' pools.
		var half := float(river["width"]) * 0.5
		var reach := half * Layout.RIVER_REACH
		var deepest := 0.0
		var dry := 0
		var fords: Array[String] = []
		var in_ford := false
		var open := 0
		var open_at := Vector2.ZERO
		var shallow_pools := 0
		for i in points.size() - 1:
			var a: Dictionary = points[i]
			var b: Dictionary = points[i + 1]
			var pa: Vector2 = a["at"]
			var pb: Vector2 = b["at"]
			var u := (pb - pa).normalized()
			var side := Vector2(-u.y, u.x)
			var run := pa.distance_to(pb)
			var next_level := float(points[mini(i + 2, points.size() - 1)]["level"])
			if (float(a["level"]) - float(b["level"])) / run > RIVER_STEEP_GRADE \
					and float(b["level"]) - next_level < 0.02 * run and float(b["level"]) - _ground_on_map(terrain, pb) < RIVER_POOL_DEPTH:
				shallow_pools += 1
			var steps := maxi(1, int(run / 2.0))
			for k in steps + 1:
				var t := float(k) / steps
				var q := pa.lerp(pb, t)
				var depth := lerpf(float(a["level"]), float(b["level"]), t) - _ground_on_map(terrain, q)
				deepest = maxf(deepest, depth)
				if depth <= 0.0:
					dry += 1
				var wading := depth > 0.0 and depth < Layout.FLOAT_DRAFT
				if wading and not in_ford:
					fords.append("map (%d, %d)" % [int(q.x), int(q.y)])
				in_ford = wading
				for s in [-1.0, 1.0]:
					for back in [0.0, 3.0]:
						var e: Vector2 = q + side * s * (reach - back)
						if _open_river_edge(terrain, e):
							open += 1
							open_at = e
		# The source: straight back up the line from its first point.
		var p0: Vector2 = points[0]["at"]
		var u0 := ((points[1]["at"] as Vector2) - p0).normalized()
		for back in [0.0, 3.0]:
			var e: Vector2 = p0 - u0 * (reach - back)
			if _open_river_edge(terrain, e):
				open += 1
				open_at = e
		var deep_enough := deepest > Layout.FLOAT_DRAFT + 1.0 and dry == 0
		print("  %-4s %-24s deepest %.1f m (swimming depth is %.1f), dry at %d points of its line" % ["ok" if deep_enough else "FAIL", river_name, deepest, Layout.FLOAT_DRAFT, dry])
		if not deep_enough:
			fails += 1
		print("  %-4s %-24s closed at its banks and its source: %d points with water at the edge of its reach%s" % [
			"ok" if open == 0 else "FAIL", river_name, open,
			"" if open == 0 else "; one is at map (%d, %d)" % [int(open_at.x), int(open_at.y)]])
		if open > 0:
			fails += 1
		print("  %-4s %-24s every chute ends in a pool %.1f m deep or more" % [
			"ok" if shallow_pools == 0 else "FAIL", river_name, RIVER_POOL_DEPTH])
		if shallow_pools > 0:
			fails += 1
		print("  info %-24s fords (waded): %s" % [river_name, ", ".join(fords) if not fords.is_empty() else "none"])
	# No road runs through swimming depth: a road crosses at a ford.
	var wet_roads := 0
	for road in Layout.ROADS:
		var pts := Layout.road_points(road)
		for i in pts.size() - 1:
			var steps := maxi(1, int(pts[i].distance_to(pts[i + 1]) / 2.0))
			for k in steps:
				var q := pts[i].lerp(pts[i + 1], float(k) / steps)
				if Layout.float_height_over(q, _ground_on_map(terrain, q)) > -INF:
					wet_roads += 1
					print("  FAIL %-24s runs through swimming depth at map (%d, %d)" % [road["name"], int(q.x), int(q.y)])
					break
	if wet_roads == 0:
		print("  ok   no road runs through swimming depth")
	return fails + wet_roads


# Whether there is river water at a map point on the edge of a river's reach
# (still water there is the lake or the sea a river runs into, and is not
# counted).
static func _open_river_edge(terrain: Dictionary, e: Vector2) -> bool:
	var ew := Layout.to_world_xz(e)
	var ground := Exporter.ground_at(terrain, ew.x, ew.y)
	for water in Layout.WATERS:
		if e.distance_to(water["center"]) <= float(water["radius"]) * Layout.WATER_REACH:
			return false
	if not Layout.sea_at(e).is_empty():
		return false
	return not Layout.river_over(e, ground).is_empty()


# The terrain's heights with every vertex under swimming-depth water raised to
# the floating height there (ZoneLayout.float_height_over).
static func _swum_heights(terrain: Dictionary) -> PackedFloat32Array:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	var heights: PackedFloat32Array = (terrain["heights"] as PackedFloat32Array).duplicate()
	if Layout.WATERS.is_empty() and Layout.RIVERS.is_empty():
		return heights
	for iz in gs + 1:
		for ix in gs + 1:
			var i := iz * (gs + 1) + ix
			var floating := Layout.float_height_over(vertex_map_point(origin, half, cell, ix, iz), heights[i])
			if floating > -INF:
				heights[i] = floating
	return heights


# Still water (data/zone_layout.gd WATERS). FAIL when a water has no swimming
# depth, when it is open at its edge (ground below its level in the last metres
# of its reach: the surface would stop in mid-air there, and a swimmer crossing
# it would be dropped to the ground beyond), or when a camp spawn or an NPC
# stands in it.
static func _report_water(terrain: Dictionary, features: Dictionary, camps: Array, npcs: Array) -> int:
	var fails := 0
	print("\nStill water (%d in data/zone_layout.gd):" % Layout.WATERS.size())
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var heights: PackedFloat32Array = terrain["heights"]
	var half := gs * cell * 0.5
	for water in Layout.WATERS:
		var water_name: String = water["name"]
		var centre: Vector2 = water["center"]
		var level: float = water["level"]
		var reach := float(water["radius"]) * Layout.WATER_REACH
		var deepest := 0.0
		var open := 0
		var open_at := Vector2.ZERO
		for iz in gs + 1:
			for ix in gs + 1:
				var p := vertex_map_point(origin, half, cell, ix, iz)
				var d := p.distance_to(centre)
				if d > reach + WATER_EDGE_BAND:
					continue
				var h := heights[iz * (gs + 1) + ix]
				if d <= reach:
					deepest = maxf(deepest, level - h)
				# Not a river's channel running in: the river decides there,
				# and the river section holds its banks.
				if absf(d - reach) <= WATER_EDGE_BAND and h < level and not Layout.in_river_reach(p):
					open += 1
					open_at = p
		var deep_enough := deepest > Layout.FLOAT_DRAFT + 1.0
		print("  %-4s %-24s level %.1f m, deepest %.1f m (swimming depth is %.1f)" % [
			"ok" if deep_enough else "FAIL", water_name, level, deepest, Layout.FLOAT_DRAFT])
		if not deep_enough:
			fails += 1
		print("  %-4s %-24s closed at its edge: %d grid points below its level within %d m of its reach (%d m)%s" % [
			"ok" if open == 0 else "FAIL", water_name, open, int(WATER_EDGE_BAND), int(reach),
			"" if open == 0 else "; one is at map (%d, %d)" % [int(open_at.x), int(open_at.y)]])
		if open > 0:
			fails += 1
	fails += _report_seas(terrain, features)
	# Nothing that stands is put in water: world points to map points.
	var wet := 0
	for entry in camps + npcs:
		var w: Vector2 = entry["pos"]
		if Layout.water_level_over(Layout.to_map_xz(w), Exporter.ground_at(terrain, w.x, w.y)) > -INF:
			print("  FAIL %-24s stands in water at (%.1f, %.1f)" % [entry["name"], w.x, w.y])
			wet += 1
	if wet == 0:
		print("  ok   no camp spawn and no NPC stands in water")
	return fails + wet


# The seas (data/zone_layout.gd SEAS, the [[sea]] features). FAIL when a sea
# and its [[sea]] disagree, when it has no swimming depth, when it is deeper than
# its max_depth short of the open sea (a corpse there must be reachable by a
# swimmer with no skill: 30 s of air at 1.75 m/s is about 25 m down and back),
# when the open sea comes within SEA_OPEN_FROM_BEACH of the beach (fatigue is
# for the far water), or when its water outline is open on the plate (ground
# below its level inside the outline and outside the bay: the surface would end
# in mid-air there). The open water at the plate's edge is the walk's to hold.
const SEA_OPEN_FROM_BEACH := 300.0

static func _report_seas(terrain: Dictionary, features: Dictionary) -> int:
	if Layout.SEAS.is_empty():
		return 0
	var fails := 0
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var heights: PackedFloat32Array = terrain["heights"]
	var sea_land: PackedFloat32Array = terrain.get("sea_land", PackedFloat32Array())
	var half := gs * cell * 0.5
	var row := gs + 1
	print("\nSeas (%d in data/zone_layout.gd, %d [[sea]] in the features):" % [Layout.SEAS.size(), features.get("sea", []).size()])
	for sea in Layout.SEAS:
		var sea_name: String = sea["name"]
		var f: Dictionary = {}
		for g in features.get("sea", []):
			if g.get("name", "") == sea_name:
				f = g
		if f.is_empty():
			print("  FAIL %-24s has no [[sea]] of that name in the features" % sea_name)
			fails += 1
			continue
		var level := float(sea["level"])
		var bay := bay_points(f)
		var max_depth := float(f.get("max_depth", INF))
		var deepest := 0.0
		var deepest_short := 0.0
		var short_at := Vector2.ZERO
		var open_near := INF
		var open_near_at := Vector2.ZERO
		var open := 0
		var open_at := Vector2.ZERO
		var wet := 0
		for iz in row:
			for ix in row:
				var i := iz * row + ix
				var p := vertex_map_point(origin, half, cell, ix, iz)
				if not Layout.in_polygon(sea["outline"], p):
					continue
				var h := heights[i]
				if h >= level:
					continue
				var in_bay := Layout.in_polygon(bay, p)
				if not in_bay and not Layout.in_river_reach(p):
					open += 1
					open_at = p
					continue
				wet += 1
				var depth := level - h
				deepest = maxf(deepest, depth)
				if Layout.in_polygon(sea["open_sea"], p):
					if not sea_land.is_empty() and sea_land[i] < open_near:
						open_near = sea_land[i]
						open_near_at = p
				elif depth > deepest_short:
					deepest_short = depth
					short_at = p
		var deep_enough := deepest > Layout.FLOAT_DRAFT + 1.0
		print("  %-4s %-24s level %.1f m, %d wet grid points, deepest %.1f m" % [
			"ok" if deep_enough else "FAIL", sea_name, level, wet, deepest])
		if not deep_enough:
			fails += 1
		var capped := deepest_short <= max_depth
		print("  %-4s %-24s deepest short of the open sea %.1f m (at most %.1f)%s" % [
			"ok" if capped else "FAIL", sea_name, deepest_short, max_depth,
			"" if capped else "; at map (%d, %d)" % [int(short_at.x), int(short_at.y)]])
		if not capped:
			fails += 1
		var far := open_near >= SEA_OPEN_FROM_BEACH
		print("  %-4s %-24s the open sea is %.0f m from the beach at its nearest (at least %d)%s" % [
			"ok" if far else "FAIL", sea_name, open_near, int(SEA_OPEN_FROM_BEACH),
			"" if far else "; at map (%d, %d)" % [int(open_near_at.x), int(open_near_at.y)]])
		if not far:
			fails += 1
		print("  %-4s %-24s closed on the plate: %d grid points below its level outside the bay%s" % [
			"ok" if open == 0 else "FAIL", sea_name, open,
			"" if open == 0 else "; one at map (%d, %d)" % [int(open_at.x), int(open_at.y)]])
		if open > 0:
			fails += 1
	return fails


# Who can walk where. Every triangle is a place; a walker moves between two
# that share a corner. The server's rule (terrain.rs::slope_ok) refuses a step
# that rises onto ground past SLOPE_LIMIT_DEG, so a face is entered only from
# above, and from a face (which no body stands on, fall.rs) the only way is
# down. Starting in Coldrun's market: every camp spawn and every named place
# must be reached, and the plate's outer row of cells must not be.
static func _report_walk(terrain: Dictionary, camps: Array) -> int:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	# Water is a road: a swimmer crosses swimming-depth water whatever its bed
	# does, riding at the floating height, and lands wherever the ground rises
	# out of it at a slope it could walk. So a vertex under swimming depth
	# stands at the floating height in this walk (the server's own reading,
	# terrain_content.rs), and every shore of a water is reached from every
	# other.
	var heights: PackedFloat32Array = _swum_heights(terrain)
	var half := gs * cell * 0.5
	var row := gs + 1
	var limit := tan(deg_to_rad(SLOPE_LIMIT_DEG))
	var floor_limit := tan(deg_to_rad(FLOOR_MAX_ANGLE_DEG))
	var tri_count := gs * gs * 2
	var is_face := PackedByteArray()
	is_face.resize(tri_count)
	var mid := PackedFloat32Array()
	mid.resize(tri_count)
	var floors := 0
	var slides := 0
	var faces := 0
	for cz in gs:
		for cx in gs:
			var i := cz * row + cx
			var h00 := heights[i]
			var h10 := heights[i + 1]
			var h01 := heights[i + row]
			var h11 := heights[i + row + 1]
			var t := (cz * gs + cx) * 2
			var lower := Vector2(h10 - h00, h01 - h00).length() / cell
			var upper := Vector2(h11 - h01, h11 - h10).length() / cell
			mid[t] = (h00 + h10 + h01) / 3.0
			mid[t + 1] = (h10 + h11 + h01) / 3.0
			for pair in [[t, lower], [t + 1, upper]]:
				var slope: float = pair[1]
				if slope > limit:
					is_face[pair[0]] = 1
					faces += 1
				elif slope > floor_limit:
					slides += 1
				else:
					floors += 1
	print("\nTriangles: %d floor, %d too steep to stand on but climbable (%d to %d deg), %d face." % [
		floors, slides, int(FLOOR_MAX_ANGLE_DEG), int(SLOPE_LIMIT_DEG), faces])

	# The triangles that share a corner with a cell's lower and upper triangle,
	# as (dx, dz, which) offsets.
	var around := [_corner_neighbours(0), _corner_neighbours(1)]
	var reached := PackedByteArray()
	reached.resize(tri_count)
	var queue := PackedInt32Array()
	queue.resize(tri_count)
	# The triangle each was reached from, to say where a way out begins.
	var came_from := PackedInt32Array()
	came_from.resize(tri_count)
	var head := 0
	var tail := 0
	var start := _triangle_at(terrain, Layout.to_world_xz(Layout.COLDRUN_ARRIVAL))
	reached[start] = 1
	queue[tail] = start
	tail += 1
	while head < tail:
		var t := queue[head]
		head += 1
		var which := t & 1
		var c := t >> 1
		var cx := c % gs
		var cz := c / gs
		var from_face := is_face[t] == 1
		var from_mid := mid[t]
		for n in around[which]:
			var nx: int = cx + n[0]
			var nz: int = cz + n[1]
			if nx < 0 or nz < 0 or nx >= gs or nz >= gs:
				continue
			var u: int = (nz * gs + nx) * 2 + n[2]
			if reached[u] == 1:
				continue
			# Onto a face, or off one: downhill only.
			if (from_face or is_face[u] == 1) and mid[u] > from_mid:
				continue
			reached[u] = 1
			came_from[u] = t
			queue[tail] = u
			tail += 1
	print("A walk from Coldrun reaches %d of %d triangles (%.1f%% of the plate)." % [tail, tri_count, 100.0 * tail / tri_count])

	var fails := 0
	var stranded := {}
	for c in camps:
		var p: Vector2 = c["pos"]
		if reached[_triangle_at(terrain, p)] == 0:
			stranded[c["name"]] = true
	for place: Dictionary in Layout.PLACES:
		if reached[_triangle_at(terrain, Layout.to_world_xz(place["at"]))] == 0:
			stranded[place["name"]] = true
	for camp_name in stranded:
		fails += 1
		print("  FAIL no walk from Coldrun reaches %s" % camp_name)
	if stranded.is_empty():
		print("  ok   every camp spawn and every place can be walked to")

	# The sea reaches the plate's edge on purpose (docs/design/coast_and_ocean.md):
	# a reached outer cell is no way out when it is open sea, where the plate's
	# hold stops a swimmer and fatigue turns one back before it. Any other
	# reached outer cell (land, or sea short of the open sea) is.
	var escaped := 0
	var by_sea := 0
	var escaped_at := Vector2.ZERO
	for cz in gs:
		for cx in gs:
			if cx == 0 or cz == 0 or cx == gs - 1 or cz == gs - 1:
				var t := (cz * gs + cx) * 2
				if reached[t] == 1 or reached[t + 1] == 1:
					var centre := Layout.to_map_xz(Vector2(origin.x - half + (cx + 0.5) * cell, origin.z - half + (cz + 0.5) * cell))
					if Layout.in_open_sea(centre) and not Layout.sea_at(centre).is_empty():
						by_sea += 1
					else:
						escaped += 1
						escaped_at = centre
	if escaped > 0:
		fails += 1
	print("  %-4s the plate's outer row of cells: %d reached on land or short of the open sea%s (%d in the open sea)" % [
		"FAIL" if escaped > 0 else "ok", escaped,
		"" if escaped == 0 else ", one at map (%d, %d)" % [int(escaped_at.x), int(escaped_at.y)], by_sea])

	var outside: PackedFloat32Array = terrain["outside"]
	if not outside.is_empty():
		var climbed := 0
		var ways_out := {}
		for k in tail:
			var t := queue[k]
			if not _all_outside(outside, row, gs, t):
				continue
			climbed += 1
			# Reached from ground with a corner inside: a way out begins here.
			if not _all_outside(outside, row, gs, came_from[t]):
				var c := t >> 1
				var at := Layout.to_map_xz(Vector2(origin.x - half + (c % gs + 0.5) * cell, origin.z - half + (c / gs + 0.5) * cell))
				ways_out[Vector2i((at / 50.0).round() * 50.0)] = "map (%d, %d): %.0f m from %.0f m" % [int(at.x), int(at.y), mid[t], mid[came_from[t]]]
		if climbed > 0:
			fails += 1
		print("  %-4s the mountains: %d triangles wholly outside the edge can be walked to%s" % [
			"FAIL" if climbed > 0 else "ok", climbed, "" if climbed == 0 else "; the ways out: " + "; ".join(ways_out.values().slice(0, 12))])
	return fails


# Whether no corner of a triangle is inside the walkable edge.
static func _all_outside(outside: PackedFloat32Array, row: int, gs: int, t: int) -> bool:
	var c := t >> 1
	return _corners(t & 1).all(func(corner: Vector2i) -> bool: return outside[(c / gs + corner.y) * row + (c % gs + corner.x)] > 0.0)


# The index of the triangle a point is in: (cell z * grid + cell x) * 2, plus 1
# for the upper triangle (the one without the cell's first corner).
static func _triangle_at(terrain: Dictionary, p: Vector2) -> int:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	var fx := clampf((p.x - origin.x + half) / cell, 0.0, gs - 0.001)
	var fz := clampf((p.y - origin.z + half) / cell, 0.0, gs - 0.001)
	var cx := int(fx)
	var cz := int(fz)
	var upper := 1 if (fx - cx) + (fz - cz) > 1.0 else 0
	return (cz * gs + cx) * 2 + upper


# A triangle's corners as grid offsets from its cell: the lower one has the
# cell's first corner, the upper one its last.
static func _corners(which: int) -> Array:
	if which == 0:
		return [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
	return [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]


# Every other triangle that shares a corner with this one, as [dx, dz, which].
static func _corner_neighbours(which: int) -> Array:
	var mine := _corners(which)
	var out: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for other in 2:
				if dx == 0 and dz == 0 and other == which:
					continue
				for c in _corners(other):
					if mine.has(c + Vector2i(dx, dz)):
						out.append([dx, dz, other])
						break
	return out


# --- The ground paint ----------------------------------------------------

# Paints the zone's ground onto textures over the whole plate: what kind of
# ground lies where (ZoneGround), the broad patches, then the roads and the
# shore on top. Alpha is how much of the paint shows over the
# shader's own ground colour. It is painted on the map (pixel (px, py) the map
# point (-half + (px + 0.5) * m, the same for north)) and then flipped top to
# bottom, so that pixel (px, py) is the world point (-half + (px + 0.5) * m, the
# same for z) and the shader samples it at world xz / size + 0.5.
func _write_paint(terrain: Dictionary) -> int:
	var extent := int(terrain["grid_size"]) * float(terrain["cell_size"])
	var mpp := extent / PAINT_SIZE
	var image := _paint_ground(terrain, func(c: Color) -> Color: return c, -1, Color8(66, 102, 41))
	# The mountains' rock reads the world-indexed edge grid.
	var data := image.get_data()
	_clear_mountain_paint(data, terrain, extent * 0.5, mpp)
	image = Image.create_from_data(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGBA8, data)
	if image.save_png(ProjectSettings.globalize_path(PAINT_PATH)) != OK:
		printerr("Cannot write %s." % PAINT_PATH)
		return 3
	print("\nPainted %s (%d px a side, %.2f m a pixel)." % [PAINT_PATH, PAINT_SIZE, mpp])
	for map in SURFACE_PATHS.size():
		var surface := _paint_ground(terrain, func(c: Color) -> Color: return surface_of(c, map), map, Color.BLACK)
		# A share is its colour by its opacity: nothing painted is nothing there.
		var shares := surface.get_data()
		var rgb := PackedByteArray()
		rgb.resize(PAINT_SIZE * PAINT_SIZE * 3)
		for i in PAINT_SIZE * PAINT_SIZE:
			var a := shares[i * 4 + 3]
			rgb[i * 3] = shares[i * 4] * a / 255
			rgb[i * 3 + 1] = shares[i * 4 + 1] * a / 255
			rgb[i * 3 + 2] = shares[i * 4 + 2] * a / 255
		surface = Image.create_from_data(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGB8, rgb)
		if surface.save_png(ProjectSettings.globalize_path(SURFACE_PATHS[map])) != OK:
			printerr("Cannot write %s." % SURFACE_PATHS[map])
			return 3
		print("Painted %s." % SURFACE_PATHS[map])
	return 0


# Everything painted on the ground, in order, each colour as `key` gives it
# (itself for the paint, a surface's channel for surface map `map`; -1 is the
# paint), over `bare` (clear, but holding a colour: the texture filter blends a
# patch's edge with its neighbours, and black would rim it). World-indexed:
# painted on the map, then flipped (north is -z).
func _paint_ground(terrain: Dictionary, key: Callable, map: int, bare: Color) -> Image:
	var extent := int(terrain["grid_size"]) * float(terrain["cell_size"])
	var half := extent * 0.5
	var mpp := extent / PAINT_SIZE
	var mottle := _noise(303, 55.0, 3)
	var data := _paint_kinds(half, mpp, map, bare)
	for patch in Layout.GROUND_PATCHES:
		var keyed: Dictionary = patch.duplicate()
		keyed["color"] = key.call(patch["color"])
		_paint_patch(data, half, mpp, mottle, keyed)
	for road in Layout.ROADS:
		_paint_road(data, half, mpp, mottle, road, key)
	_paint_coast(data, terrain, half, mpp, mottle, key)
	var image := Image.create_from_data(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGBA8, data)
	image.flip_y()
	return image


# The kinds of ground (ZoneGround.KINDS), each by its share at every pixel, its
# opacity broken up by a noise. Rows are painted on every processor at once,
# each into a buffer of its own.
func _paint_kinds(half: float, mpp: float, map: int, bare: Color) -> PackedByteArray:
	var rows: Array[PackedByteArray] = []
	rows.resize(PAINT_SIZE)
	var broken := _noise(304, 70.0, 3)
	Ground.kind_at(Vector2.ZERO)  # Read the file before the threads ask for it.
	# A constant table is not safe to read from two threads at once: each kind's
	# colour and opacity, copied out.
	var colours := PackedColorArray()
	var strengths := PackedFloat32Array()
	for kind: Dictionary in Ground.KINDS:
		strengths.append(kind.get("strength", 0.0))
		colours.append((kind["paint"] if map < 0 else kind["surface"][map]) if kind.has("paint") else Color.BLACK)
	var paint_row := func(py: int) -> void:
		var line := PackedByteArray()
		line.resize(PAINT_SIZE * 4)
		var y := -half + (py + 0.5) * mpp
		for px in PAINT_SIZE:
			var p := Vector2(-half + (px + 0.5) * mpp, y)
			var sum := Color(0, 0, 0, 0)
			for m: Array in Ground.mix_at(p):
				var a := float(m[1]) * strengths[m[0]]
				var c := colours[m[0]]
				sum += Color(c.r * a, c.g * a, c.b * a, a)
			var i := px * 4
			if sum.a <= 0.004:
				line[i] = bare.r8
				line[i + 1] = bare.g8
				line[i + 2] = bare.b8
				continue
			line[i] = int(sum.r / sum.a * 255.0)
			line[i + 1] = int(sum.g / sum.a * 255.0)
			line[i + 2] = int(sum.b / sum.a * 255.0)
			line[i + 3] = int(clampf(sum.a * lerpf(0.72, 1.12, n01(broken, p.x, p.y)), 0.0, 1.0) * 255.0)
		rows[py] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(paint_row, PAINT_SIZE))
	var data := PackedByteArray()
	for line in rows:
		data.append_array(line)
	return data


# Which surface a painted colour is, as map `map`'s channel (black: none of
# that map's three).
static func surface_of(c: Color, map: int) -> Color:
	var channels: Array
	if c == Layout.COLOR_COBBLE:
		channels = [Color.BLACK, Color(1, 0, 0)]
	elif c == Layout.COLOR_SAND or c == Layout.COLOR_WET_SAND:
		channels = [Color.BLACK, Color(0, 1, 0)]
	else:
		channels = [Color(1, 0, 0), Color.BLACK]
	return channels[map]


# A sea's shore is sand (docs/design/coast_and_ocean.md, decision 7): every
# pixel inside a sea's outline (the bay and the 45 m of beach and dune round
# it, where nothing is planted: ZoneLayout.on_shore) turns to sand over
# SAND_FADE metres in from the outline, darker where the water wets it, and
# none of it climbs past SAND_TOP (the headlands are the mountains' rock,
# painted after this). In the map's pixels, before the flip to the world.
const SAND_FADE := 20.0
const SAND_TOP := Vector2(2.0, 5.0)
const WET_SAND := Vector2(0.45, -0.3)
const SAND_ALPHA := 0.9

static func _paint_coast(data: PackedByteArray, terrain: Dictionary, half: float, mpp: float, mottle: FastNoiseLite, key: Callable) -> void:
	var heights: PackedFloat32Array = terrain["heights"]
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	for sea in Layout.SEAS:
		var outline: Array = sea["outline"]
		var box := Rect2(outline[0], Vector2.ZERO)
		for q in outline:
			box = box.expand(q)
		var xs := _pixel_span(box.position.x, box.end.x, half, mpp)
		var zs := _pixel_span(box.position.y, box.end.y, half, mpp)
		for py in range(zs.x, zs.y):
			var z := -half + (py + 0.5) * mpp
			for px in range(xs.x, xs.y):
				var x := -half + (px + 0.5) * mpp
				var p := Vector2(x, z)
				if not Layout.in_polygon(outline, p):
					continue
				var h := _grid_height(heights, gs, cell, half, x, -z)
				if h >= SAND_TOP.y:
					continue
				var edge := INF
				for i in outline.size():
					edge = minf(edge, Geometry2D.get_closest_point_to_segment(p, outline[i], outline[(i + 1) % outline.size()]).distance_to(p))
				var a := SAND_ALPHA * smoothstep01(clampf(edge / SAND_FADE, 0.0, 1.0))
				a *= 1.0 - smoothstep01(clampf((h - SAND_TOP.x) / (SAND_TOP.y - SAND_TOP.x), 0.0, 1.0))
				a *= lerpf(0.82, 1.0, n01(mottle, x, z))
				var wet := smoothstep01(clampf((WET_SAND.x - h) / (WET_SAND.x - WET_SAND.y), 0.0, 1.0))
				_over(data, (py * PAINT_SIZE + px) * 4, (key.call(Layout.COLOR_SAND) as Color).lerp(key.call(Layout.COLOR_WET_SAND), wet), a)


# The ground's height at a world point from the grid's heights, bilinear (the
# paint's resolution does not need the triangles).
static func _grid_height(heights: PackedFloat32Array, gs: int, cell: float, half: float, wx: float, wz: float) -> float:
	var row := gs + 1
	var fx := clampf((wx + half) / cell, 0.0, gs - 0.001)
	var fz := clampf((wz + half) / cell, 0.0, gs - 0.001)
	var cx := int(fx)
	var cz := int(fz)
	var tx := fx - cx
	var tz := fz - cz
	var i := cz * row + cx
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + row], heights[i + row + 1], tx), tz)


# The mountains are painted rock: a pixel outside the edge turns to the
# mountains' colour over PAINT_EDGE_FADE metres, so the range is bare from its
# foot and no forest floor or steppe runs up it. (The shader still lays its own
# sheer rock and snow over the paint.)
static func _clear_mountain_paint(data: PackedByteArray, terrain: Dictionary, half: float, mpp: float) -> void:
	var outside: PackedFloat32Array = terrain["outside"]
	const ROCK_ALPHA := 0.82
	var rock := Layout.COLOR_MOUNTAIN_ROCK
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var row := gs + 1
	for py in PAINT_SIZE:
		var fz := clampf(((py + 0.5) * mpp) / cell, 0.0, gs - 0.001)
		var cz := int(fz)
		var tz := fz - cz
		for px in PAINT_SIZE:
			var fx := clampf(((px + 0.5) * mpp) / cell, 0.0, gs - 0.001)
			var cx := int(fx)
			var i := cz * row + cx
			var a := outside[i]
			var b := outside[i + 1]
			var c := outside[i + row]
			var d := outside[i + row + 1]
			if a <= 0.0 and b <= 0.0 and c <= 0.0 and d <= 0.0:
				continue
			var tx := fx - cx
			var out := lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)
			var t := smoothstep01(clampf(out / PAINT_EDGE_FADE, 0.0, 1.0))
			var k := (py * PAINT_SIZE + px) * 4
			data[k] = int(lerpf(data[k], rock.r * 255.0, t))
			data[k + 1] = int(lerpf(data[k + 1], rock.g * 255.0, t))
			data[k + 2] = int(lerpf(data[k + 2], rock.b * 255.0, t))
			data[k + 3] = int(lerpf(data[k + 3], ROCK_ALPHA * 255.0, t))


# Lays `color` at opacity `a` over what pixel `i` holds.
static func _over(data: PackedByteArray, i: int, color: Color, a: float) -> void:
	if a <= 0.004:
		return
	var da := data[i + 3] / 255.0
	var keep := da * (1.0 - a)
	var out_a := a + keep
	data[i] = int(clampf((color.r * a + data[i] / 255.0 * keep) / out_a, 0.0, 1.0) * 255.0)
	data[i + 1] = int(clampf((color.g * a + data[i + 1] / 255.0 * keep) / out_a, 0.0, 1.0) * 255.0)
	data[i + 2] = int(clampf((color.b * a + data[i + 2] / 255.0 * keep) / out_a, 0.0, 1.0) * 255.0)
	data[i + 3] = int(clampf(out_a, 0.0, 1.0) * 255.0)


# The pixel range [from, to) that covers the map span lo..hi on one axis.
static func _pixel_span(lo: float, hi: float, half: float, mpp: float) -> Vector2i:
	return Vector2i(clampi(int((lo + half) / mpp), 0, PAINT_SIZE), clampi(int(ceil((hi + half) / mpp)) + 1, 0, PAINT_SIZE))


static func _paint_patch(data: PackedByteArray, half: float, mpp: float, mottle: FastNoiseLite, patch: Dictionary) -> void:
	var color: Color = patch["color"]
	var feather: float = maxf(patch.get("feather", 1.0), 0.01)
	var strength: float = patch.get("strength", 1.0)
	var mottled: float = patch.get("mottle", 0.0)
	var is_rect := patch.has("rect")
	var rect: Rect2 = patch.get("rect", Rect2())
	var center: Vector2 = patch.get("center", Vector2.ZERO)
	var radius: float = patch.get("radius", 0.0)
	if not is_rect:
		rect = Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	var xs := _pixel_span(rect.position.x, rect.end.x, half, mpp)
	var zs := _pixel_span(rect.position.y, rect.end.y, half, mpp)
	for py in range(zs.x, zs.y):
		var z := -half + (py + 0.5) * mpp
		for px in range(xs.x, xs.y):
			var x := -half + (px + 0.5) * mpp
			var inside: float
			if is_rect:
				inside = minf(minf(x - rect.position.x, rect.end.x - x), minf(z - rect.position.y, rect.end.y - z))
			else:
				inside = radius - Vector2(x, z).distance_to(center)
			if inside <= 0.0:
				continue
			var a := strength * smoothstep01(clampf(inside / feather, 0.0, 1.0))
			if mottled > 0.0:
				a *= lerpf(1.0, smoothstep01(clampf(n01(mottle, x, z) * 1.6 - 0.3, 0.0, 1.0)), mottled)
			_over(data, (py * PAINT_SIZE + px) * 4, color, a)


static func _paint_road(data: PackedByteArray, half: float, mpp: float, mottle: FastNoiseLite, road: Dictionary, key: Callable) -> void:
	var pts := Layout.road_points(road)
	var road_color: Color = key.call(Layout.COLOR_ROAD)
	var half_width: float = float(road["width"]) * 0.5
	# The road fades out over this much past its edge.
	var soft := 2.5
	var reach := half_width + soft
	for s in pts.size() - 1:
		var a := pts[s]
		var b := pts[s + 1]
		var xs := _pixel_span(minf(a.x, b.x) - reach, maxf(a.x, b.x) + reach, half, mpp)
		var zs := _pixel_span(minf(a.y, b.y) - reach, maxf(a.y, b.y) + reach, half, mpp)
		for py in range(zs.x, zs.y):
			var z := -half + (py + 0.5) * mpp
			for px in range(xs.x, xs.y):
				var x := -half + (px + 0.5) * mpp
				var d := segment_distance(Vector2(x, z), a, b)
				if d >= reach:
					continue
				var alpha := 0.93 * (1.0 - smoothstep01(clampf((d - half_width + 1.0) / (soft + 1.0), 0.0, 1.0)))
				var i := (py * PAINT_SIZE + px) * 4
				# Segments overlap at their joints: never darken a pixel twice.
				if data[i + 3] / 255.0 >= alpha and _is_road_pixel(data, i, road_color):
					continue
				var shade := lerpf(0.9, 1.08, n01(mottle, x * 3.0, z * 3.0))
				_over(data, i, Color(road_color.r * shade, road_color.g * shade, road_color.b * shade), alpha)


# Whether a pixel already holds road colour (within the mottle's range of it).
static func _is_road_pixel(data: PackedByteArray, i: int, c: Color) -> bool:
	return absf(data[i] / 255.0 - c.r) < 0.08 and absf(data[i + 1] / 255.0 - c.g) < 0.08 and absf(data[i + 2] / 255.0 - c.b) < 0.08


# --- Writing the scene ---------------------------------------------------

func _write_scene(terrain: Dictionary) -> int:
	var scene_file := ProjectSettings.globalize_path(WORLD_SCENE_PATH)
	var f := FileAccess.open(scene_file, FileAccess.READ)
	if f == null:
		printerr("Cannot open %s." % scene_file)
		return 2
	var text := f.get_as_text()
	f.close()

	var out := _replace_node_properties(text, terrain)
	if out.is_empty():
		printerr("The scene's TerrainMesh node is not in the shape this tool writes.")
		return 3
	var w := FileAccess.open(scene_file, FileAccess.WRITE)
	if w == null:
		printerr("Cannot write %s." % scene_file)
		return 3
	w.store_string(out)
	w.close()

	# Read it back the way the exporter does.
	var reread := Exporter.read_scene(WORLD_SCENE_PATH)
	if reread.has("error") or (reread["heights"] as PackedFloat32Array).size() != (terrain["heights"] as PackedFloat32Array).size():
		printerr("The written scene does not read back: %s" % reread.get("error", "the heights differ in number"))
		return 3
	print("Wrote %d heights (%dx%d cells of %s m) into %s." % [
		(terrain["heights"] as PackedFloat32Array).size(), terrain["grid_size"], terrain["grid_size"],
		str(terrain["cell_size"]), WORLD_SCENE_PATH])
	print("Next: godot --headless --path . --import, then tools/export_terrain.gd -- <server data dir>/terrain.toml, then tools/check_terrain_lockstep.gd -- <server data dir>.")
	return 0


# `text` with the TerrainMesh node's grid_size, cell_size and heights lines
# written (the scene keeps an exported property only when it differs from the
# script's default, and the exporter falls back to the defaults, so all three
# are always written), or "" when the node block is not where it should be.
static func _replace_node_properties(text: String, terrain: Dictionary) -> String:
	var at := text.find(TERRAIN_NODE_HEADER + "\n")
	if at < 0:
		return ""
	var start := at + TERRAIN_NODE_HEADER.length() + 1
	var next := text.find("\n\n[", start)
	if next < 0:
		return ""
	var kept: PackedStringArray = []
	for line in text.substr(start, next - start).split("\n"):
		if line.begins_with("grid_size = ") or line.begins_with("cell_size = ") or line.begins_with("heights = "):
			continue
		kept.append(line)
	if kept.is_empty() or not kept[0].begins_with("script = "):
		return ""
	var props: PackedStringArray = [kept[0]]
	props.append("grid_size = %s" % var_to_str(int(terrain["grid_size"])))
	props.append("cell_size = %s" % var_to_str(float(terrain["cell_size"])))
	props.append("heights = %s" % var_to_str(terrain["heights"]))
	for i in range(1, kept.size()):
		props.append(kept[i])
	return text.substr(0, start) + "\n".join(props) + text.substr(next)
