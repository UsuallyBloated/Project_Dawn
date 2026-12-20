extends SceneTree

# Terrain author: composes the zone's relief from data/terrain_features.toml
# into the TerrainMesh's heights in scenes/world.tscn, after a report that
# fails on ground a camp or an NPC could not stand on, and paints the ground
# texture (roads, farms, forest floor) from data/zone_layout.gd.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/author_terrain.gd -- <server data dir>
#   godot --headless --path . -s tools/author_terrain.gd -- <server data dir> --report-only
#
# The server data dir is where zone_camps.toml and npcs.toml live (the report
# needs them); always pass it, since the default is the deploy checkout.
#
# Two frames meet here. The features file and data/zone_layout.gd are a map
# (x east, z north); the scene's heights, the paint and the server's files are
# the world, where north is -Z (ZoneLayout.to_world). The composition reads
# each vertex at its map point, and the report converts every map point to the
# world and prints world coordinates (what /loc raw prints).
#
# The report: for every camp spawn and the four corners of its jitter square,
# and for every NPC, the steepest slope under it (FAIL past 55 degrees, the
# steepest floor a body stands on, fall.rs::FLOOR_MAX_ANGLE_DEG); the town
# (FAIL if any ground inside town_flat_radius is not at 0); the steepest grade
# on the straight line from the town to each camp (WARN past 30 degrees: a
# route that bends round a feature is fine); the edge (FAIL if a camp spawn
# or an NPC stands within 60 m of the mountains, or a road runs outside it);
# each road's steepest grade and the nearest it comes to a camp; how much of
# the ground is floor, too steep to stand on (55 to 60 degrees: a body slides,
# a step up is still allowed) and face (past 60: a step up is refused); how far
# each set piece in data/zone_layout.gd stands from the camp it dresses (FAIL
# past 80 m); and who can walk where: a walk from the town must reach every
# camp spawn, and must reach neither the plate's outer edge, nor any triangle
# wholly outside the walkable edge, nor any point the features file lists as
# unreachable. Nothing is written when the report fails.
#
# What it writes: the TerrainMesh node's grid_size, cell_size and heights
# (the node builds its meshes and colliders from them at load), and the paint
# texture at PAINT_PATH. Every other byte of the scene is left alone. Then run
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
const Models := preload("res://scripts/zone/scenery_models.gd")

# The steepest floor a body (a player's or a mob's) stands on, fall.rs.
const FLOOR_MAX_ANGLE_DEG := 55.0
# The steepest step up the server allows, terrain.rs::SLOPE_LIMIT_DEG.
const SLOPE_LIMIT_DEG := 60.0
# How far either side of a water's reach its edge is looked at, metres.
const WATER_EDGE_BAND := 15.0
# A river's bank stands at least this far over its level out to its reach and
# this far past it (the grid's triangles between vertices must not dip under
# the level there), metres.
const RIVER_BANK_CLEAR := 0.3
const RIVER_EDGE_MARGIN := 10.0
# The server's rules for a river (world/water.rs RIVER_MAX_GRADE, MAX_CURRENT),
# repeated so the report fails before the server would refuse to boot.
const RIVER_MAX_GRADE := 1.0
const RIVER_MAX_CURRENT := 1.3
# A reach falling more steeply than this is a chute or a fall: the bed's depth
# at its foot must be at least RIVER_POOL_DEPTH (the server's CUSHION_DEPTH,
# water that catches a fall).
const RIVER_STEEP_GRADE := 0.1
const RIVER_POOL_DEPTH := 2.0
# A route from the town steeper than this is worth a look.
const ROUTE_WARN_DEG := 30.0
# A set piece further than this from its camp's nearest spawn has drifted
# (tools/check_compass.gd reads it too).
const SITE_DRIFT_M := 80.0
# A large rock (ZoneLayout.ROCKS) keeps this far, past its own footprint, from
# a road's verge and from where a camp's creatures spawn or an NPC stands.
const ROCK_ROAD_GAP := 3.0
const ROCK_SPAWN_GAP := 8.0
const DEFAULT_TOWN_FLAT_RADIUS := 10.0
const DEFAULT_CAMP_RADIUS := 3.0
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
# How long the wander of a scarp's line is, metres, and the ring a butte's or a
# lake's outline is read round (its circumference is about four of the crest
# noise's wavelengths, so an outline has about four lobes).
const SCARP_BEND_WAVELENGTH := 240.0
const OUTLINE_RING := 60.0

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
	var edge := edge_distances(features, terrain)
	terrain["outside"] = edge["outside"]
	terrain["depth"] = edge["depth"]
	for key in ["bay", "sea_land", "sea_bay", "sea_open"]:
		terrain[key] = edge[key]
	terrain["heights"] = compose(features, terrain)

	var fails := report(terrain, features, camps, npcs)
	if fails > 0:
		print("\n%d FAIL(s): nothing written. Move or soften the feature, never the camp." % fails)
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
# are numbers, quoted strings, arrays of numbers or `{ k = v, ... }` tables of
# numbers, and `#` comments. Not a general TOML reader.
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
	if s.begins_with("{") and s.ends_with("}"):
		var table := {}
		for part in s.substr(1, s.length() - 2).split(","):
			var p := part.strip_edges()
			if p.is_empty():
				continue
			var eq := p.find("=")
			if eq < 0:
				return null
			var v := p.substr(eq + 1).strip_edges()
			if not v.is_valid_float():
				return null
			table[p.substr(0, eq).strip_edges()] = float(v)
		return table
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


# The heights, row-major by world z then x, as the TerrainMesh stores them.
# The features are on the map, so each vertex is read at its map point.
static func compose(features: Dictionary, terrain: Dictionary) -> PackedFloat32Array:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	var noises := make_noises(features)
	var outside: PackedFloat32Array = terrain.get("outside", PackedFloat32Array())
	var depth: PackedFloat32Array = terrain.get("depth", PackedFloat32Array())
	var bay: PackedByteArray = terrain.get("bay", PackedByteArray())
	var sea_land: PackedFloat32Array = terrain.get("sea_land", PackedFloat32Array())
	var sea_bay: PackedFloat32Array = terrain.get("sea_bay", PackedFloat32Array())
	var sea_open: PackedFloat32Array = terrain.get("sea_open", PackedFloat32Array())
	var seas: Array = features.get("sea", [])
	var floor_y := float(terrain.get("floor_y", 0.0))
	var mountains: Array = features.get("mountains", [])
	var heights := PackedFloat32Array()
	heights.resize((gs + 1) * (gs + 1))
	for iz in gs + 1:
		for ix in gs + 1:
			var i := iz * (gs + 1) + ix
			var p := vertex_map_point(origin, half, cell, ix, iz)
			var h := height_at(features, noises, p, half)
			var in_bay := not bay.is_empty() and bay[i] == 1
			if in_bay:
				# The sea's own ground: the beach and the bed (sea_height).
				h = sea_height(seas[0], noises, p, sea_land[i], sea_open[i])
			elif not outside.is_empty() and outside[i] > 0.0:
				for f in mountains:
					h += mountain_height(f, noises, p, outside[i])
			else:
				if not depth.is_empty():
					for f in mountains:
						h += talus_inside(f, noises, p, depth[i])
				if not sea_bay.is_empty() and not seas.is_empty():
					h = coast_lower(seas[0], features, noises, p, h, sea_bay[i])
			# The harbour town's terraces and basin are set after the sea and
			# the mountains have shaped the ground: they are levelled ground
			# the town is built on, whatever was there.
			h = terrace_height(features, p, h)
			# A river's channel is cut last, through whatever the ground is by
			# then (scree, swells, a hump in its way), and never outside the
			# walkable edge: the face at the foot keeps its height.
			if outside.is_empty() or outside[i] <= 0.0:
				for f in features.get("river", []):
					h = _river_height(f, features, p, h)
			heights[i] = snappedf(maxf(h, floor_y), HEIGHT_STEP)
	return heights


# The ground at p under the [[terrace]] features: inside a terrace's rect
# ([x0, z0, x1, z1], map coordinates, edges included) the ground is its level
# outright (the first terrace that holds p wins); outside every rect, ground
# within the nearest terrace's `blend` metres eases from its level back to
# `ground`. A terrace that meets another along an edge leaves one row of
# triangles between them as a bank: the town covers it with a retaining wall.
static func terrace_height(features: Dictionary, p: Vector2, ground: float) -> float:
	var terraces: Array = features.get("terrace", [])
	if terraces.is_empty():
		return ground
	var nearest: Dictionary = {}
	var nearest_d := INF
	for f in terraces:
		var d := rect_distance(f["rect"], p)
		if d <= 0.0:
			return float(f["level"])
		if d < nearest_d:
			nearest_d = d
			nearest = f
	var blend: float = nearest.get("blend", 30.0)
	if nearest_d >= blend:
		return ground
	return lerpf(float(nearest["level"]), ground, smoothstep01(nearest_d / blend))


# How far p is outside a rect [x0, z0, x1, z1] (0 on it or inside).
static func rect_distance(r: Array, p: Vector2) -> float:
	var dx := maxf(maxf(float(r[0]) - p.x, p.x - float(r[2])), 0.0)
	var dz := maxf(maxf(float(r[1]) - p.y, p.y - float(r[3])), 0.0)
	return Vector2(dx, dz).length()


# A [[river]]'s line as points: its "points" array is flat, x then z for each
# point from the source down (the reader takes one-line number arrays).
static func river_points(f: Dictionary) -> PackedVector2Array:
	var flat: Array = f["points"]
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out


# A river's bank blend at its point i: "blends" when it has them (a gorge's
# walls are a short blend), else its one "blend".
static func _river_blend(f: Dictionary, i: int) -> float:
	var blends: Array = f.get("blends", [])
	if i < blends.size():
		return float(blends[i])
	return float(f.get("blend", 20.0))


# The nearest point of a river's line to p: its distance, and the level, the
# bed's depth and the bank's blend there, interpolated along the segment it falls on; and "high", the
# highest level at the nearest point of any segment within `bank_reach` of p (a
# bank beside a chute must clear the stretch above it as well as the one below).
static func _river_nearest(f: Dictionary, p: Vector2, bank_reach: float) -> Dictionary:
	var pts := river_points(f)
	var levels: Array = f["levels"]
	var depths: Array = f["depths"]
	var best := {}
	var high := -INF
	for i in pts.size() - 1:
		var ab := pts[i + 1] - pts[i]
		var t := clampf((p - pts[i]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var off := p.distance_to(pts[i] + ab * t)
		var level := lerpf(float(levels[i]), float(levels[i + 1]), t)
		if off <= bank_reach:
			high = maxf(high, level)
		if best.is_empty() or off < float(best["off"]):
			best = {
				"off": off,
				"level": level,
				"depth": lerpf(float(depths[i]), float(depths[i + 1]), t),
				"blend": lerpf(_river_blend(f, i), _river_blend(f, i + 1), t),
			}
	best["high"] = maxf(high, float(best["level"]))
	return best


# A river's ground at p, given the ground composed so far. Across its width the
# channel is set outright: the bed (level - depth) over the middle half, rising
# to the bank (the level plus a freeboard) at the edge, so a hump is cut through
# and low ground is banked up; past the edge the bank blends back into the
# ground over `blend`, never lower than just over the level while within the
# river's reach (the water must stop at its banks, not run out over low
# ground). The blend can vary along the line ("blends", one a point): a short
# one where the river runs deep in the ground cuts a gorge with walls of rock
# (faces), a long one a valley. Inside a lake's shore the channel only deepens the ground: the lake's
# bed and the river's mouth meet with no wall between. The water itself is
# drawn by the client from data/zone_layout.gd RIVERS.
static func _river_height(f: Dictionary, features: Dictionary, p: Vector2, ground: float) -> float:
	var half := float(f["width"]) * 0.5
	var bank_reach := half * Layout.RIVER_REACH + RIVER_EDGE_MARGIN
	var near := _river_nearest(f, p, bank_reach)
	var blend: float = near["blend"]
	var off: float = near["off"]
	if off >= half + blend:
		return ground
	var level: float = near["level"]
	var bed := level - float(near["depth"])
	var bank := level + float(f.get("freeboard", 0.6))
	var channel: float
	if off <= half * 0.5:
		channel = bed
	elif off <= half:
		channel = lerpf(bed, bank, smoothstep01((off - half * 0.5) / (half * 0.5)))
	else:
		channel = lerpf(bank, ground, smoothstep01((off - half) / blend))
		if off <= bank_reach:
			channel = maxf(channel, float(near["high"]) + RIVER_BANK_CLEAR)
	for lake in features.get("lake", []):
		if p.distance_to(_v2(lake["center"])) <= float(lake["radius"]):
			return minf(ground, channel) if off <= half else ground
	for sea in features.get("sea", []):
		if Layout.in_polygon(bay_points(sea), p):
			return minf(ground, channel) if off <= half else ground
	return channel


# How far every grid vertex is from the walkable edge. "outside": 0 for a vertex
# inside the edge (in a basin of data/zone_layout.gd, in the pass, or on a
# ridge's own footprint), else the metres to the nearest inside vertex. "depth":
# 0 for an outside vertex, else the metres to the nearest outside one. With no
# [[mountains]] in the features, everything is inside and "outside" is empty.
static func edge_distances(features: Dictionary, terrain: Dictionary) -> Dictionary:
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	var row := gs + 1
	var none := {"outside": PackedFloat32Array(), "depth": PackedFloat32Array(), "bay": PackedByteArray(),
		"sea_land": PackedFloat32Array(), "sea_bay": PackedFloat32Array(), "sea_open": PackedFloat32Array()}
	if features.get("mountains", []).is_empty():
		return none
	# The sea's bay (the [[sea]]'s "bay" polygon) counts as inside: it is the
	# sea's ground, never mountain, and the mountains rise from its edge where
	# the basin does not meet it (the headlands' faces into the water).
	var seas: Array = features.get("sea", [])
	var bay_poly: Array = bay_points(seas[0]) if not seas.is_empty() else []
	var open_poly: Array = []
	if not seas.is_empty():
		var sea := Layout.sea_named(seas[0].get("name", ""))
		open_poly = sea.get("open_sea", [])
	var inside := PackedByteArray()
	inside.resize(row * row)
	var bay := PackedByteArray()
	bay.resize(row * row)
	var land := PackedByteArray()
	land.resize(row * row)
	var open := PackedByteArray()
	open.resize(row * row)
	for iz in row:
		for ix in row:
			var i := iz * row + ix
			var p := vertex_map_point(origin, half, cell, ix, iz)
			var in_basin := Layout.inside(p)
			var is_in := in_basin
			if not is_in:
				for f in features.get("ridge", []):
					if _on_ridge_footprint(f, p):
						is_in = true
						break
			var in_bay := not bay_poly.is_empty() and Layout.in_polygon(bay_poly, p)
			bay[i] = 1 if in_bay else 0
			land[i] = 1 if in_basin and not in_bay else 0
			open[i] = 1 if in_bay and not open_poly.is_empty() and Layout.in_polygon(open_poly, p) else 0
			inside[i] = 1 if is_in or in_bay else 0
	var out := {"outside": _distance_to(inside, row, cell, 1), "depth": _distance_to(inside, row, cell, 0)}
	if bay_poly.is_empty():
		out.merge(none)
		return out
	out["bay"] = bay
	# For a bay vertex, the metres to the nearest basin land (the beach is
	# where that is small); for a land vertex, to the nearest bay vertex (the
	# coast is lowered within coast_run of it); for an open-sea vertex, to the
	# nearest one that is not (how far into the open sea it lies).
	out["sea_land"] = _distance_to(land, row, cell, 1)
	out["sea_bay"] = _distance_to(bay, row, cell, 1)
	out["sea_open"] = _distance_to(open, row, cell, 0)
	return out


# Whether p is on a ridge's footprint: beside its line (never past its ends,
# where the mountains take over) and within its half width.
static func _on_ridge_footprint(f: Dictionary, p: Vector2) -> bool:
	var a := _v2(f["from"])
	var ab := _v2(f["to"]) - a
	var t := (p - a).dot(ab) / ab.length_squared()
	if t < 0.0 or t > 1.0:
		return false
	return p.distance_to(a + ab * t) <= float(f["half_width"])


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


# What the mountains add at a vertex `d` metres outside the edge: the scree at
# the foot (`talus_at`, carried under the cliff so the step at the edge is the
# cliff's alone), the cliff, then the flank behind it with its crags.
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
	var cliff := cliff_height_at(f, noises, p)
	var face_depth := cliff / face_rise
	var h := talus_at(f, noises, p) + face_rise * minf(d, face_depth)
	if d > face_depth:
		var back := d - face_depth
		var tall := 1.0 + float(f.get("range_noise", 0.0)) * (n01(noises["ranges"], p.x, p.y) * 2.0 - 1.0)
		h += float(f.get("flank_height", 0.0)) * tall * (1.0 - exp(-back / maxf(float(f.get("flank_run", 1.0)), 1.0)))
		var grown := smoothstep01(clampf(back / maxf(float(f.get("crag_fade", 1.0)), 1.0), 0.0, 1.0))
		h += float(f.get("crag_height", 0.0)) * grown * (n01(noises["peaks"], p.x, p.y) - 0.4)
	return minf(h, float(f.get("max_height", INF)))


# The cliff's height at the foot at p: `cliff_height` varied by a broad noise
# (`cliff_vary` of it either way) and short buttresses (`buttress_height` from
# top to bottom), never under `face_rise` x `guard_depth`. Without the newer
# keys it is the old even cliff, `face_rise` x `face_depth`.
static func cliff_height_at(f: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var face_rise: float = f["face_rise"]
	var floor_h := face_rise * float(f.get("guard_depth", f["face_depth"]))
	if not f.has("cliff_height"):
		return face_rise * float(f["face_depth"])
	var h := float(f["cliff_height"]) * (1.0 + float(f.get("cliff_vary", 0.0)) * (n01(noises["cliff"], p.x, p.y) * 2.0 - 1.0))
	h += float(f.get("buttress_height", 0.0)) * (n01(noises["buttress"], p.x, p.y) - 0.5)
	return maxf(h, floor_h)


# The scree at the foot at p: up to `talus_height`, laid in stretches where its
# noise is past `talus_cover` and nowhere within `talus_clear` metres of a door
# (a road climbs to each). Under the mountains it is carried at full height;
# inside the edge it falls away over `talus_run` metres (`talus_inside`), a
# walkable apron up to the cliff.
static func talus_at(f: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var top := float(f.get("talus_height", 0.0))
	if top <= 0.0:
		return 0.0
	var cover := float(f.get("talus_cover", 0.0))
	var lay := smoothstep01(clampf((n01(noises["talus"], p.x, p.y) - cover) / maxf(1.0 - cover, 0.01) * 2.0, 0.0, 1.0))
	var clear := float(f.get("talus_clear", 0.0))
	for door in [Layout.NORTH_DOOR, Layout.EAST_DOOR, Layout.SOUTH_DOOR]:
		lay *= smoothstep01(clampf((p.distance_to(door) - clear) / 100.0, 0.0, 1.0))
	return top * lay


# The scree a vertex `depth` metres inside the edge carries: the foot's scree
# falling away to nothing at `talus_run`.
static func talus_inside(f: Dictionary, noises: Dictionary, p: Vector2, depth: float) -> float:
	var run := float(f.get("talus_run", 0.0))
	if run <= 0.0 or depth >= run:
		return 0.0
	return talus_at(f, noises, p) * smoothstep01(1.0 - depth / run)


# --- The sea (docs/design/coast_and_ocean.md) ------------------------------

# A [[sea]]'s bay polygon as map points: its "bay" array is flat, x then z.
static func bay_points(f: Dictionary) -> Array:
	var flat: Array = f.get("bay", [])
	var out: Array = []
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out


# The sea's ground at a bay vertex `land` metres from the nearest basin land
# and `open` metres into the open sea: the beach and the bed by the profile
# ("profile_d" metres from the land, "profile_h" the height there, eased
# between), its waterline wobbled by `shore_wobble` over `shore_wavelength`, a
# bed with `bed_noise` of noise past `bed_from` metres, and past the open sea's
# line `open_drop` metres deeper over `open_run`. A bay vertex beside the
# mountains and far from the land is deep right to the cliff's foot.
static func sea_height(f: Dictionary, noises: Dictionary, p: Vector2, land: float, open: float) -> float:
	var ds: Array = f["profile_d"]
	var hs: Array = f["profile_h"]
	var d := land + float(f.get("shore_wobble", 0.0)) * (2.0 * n01(noises["shore"], p.x, p.y) - 1.0)
	var h := float(hs[0])
	if d >= float(ds[ds.size() - 1]):
		h = float(hs[hs.size() - 1])
	else:
		for k in range(1, ds.size()):
			if d < float(ds[k]):
				var t := clampf((d - float(ds[k - 1])) / (float(ds[k]) - float(ds[k - 1])), 0.0, 1.0)
				h = lerpf(float(hs[k - 1]), float(hs[k]), smoothstep01(t))
				break
	var bed_from := float(f.get("bed_from", 100.0))
	var share := smoothstep01(clampf((d - bed_from) / 150.0, 0.0, 1.0))
	h += float(f.get("bed_noise", 0.0)) * (2.0 * n01(noises["sea_bed"], p.x, p.y) - 1.0) * share
	if open > 0.0:
		h -= float(f.get("open_drop", 0.0)) * smoothstep01(clampf(open / maxf(float(f.get("open_run", 1.0)), 1.0), 0.0, 1.0))
	return h


# The land's ground within `coast_run` metres of the bay, lowered towards the
# dune height (`dune`) at the shore so the coast comes down to a beach: the
# ground less its cliffs (scarps and buttes, which keep their whole height and
# meet the sea as bluffs) is eased down, the cliffs laid back on top. Ground
# already at or under the dune height is left alone.
static func coast_lower(f: Dictionary, features: Dictionary, noises: Dictionary, p: Vector2, h: float, to_bay: float) -> float:
	var run := float(f.get("coast_run", 0.0))
	if run <= 0.0 or to_bay >= run:
		return h
	var relief := 0.0
	for g in features.get("scarp", []):
		relief += _scarp_height(g, noises, p)
	for g in features.get("butte", []):
		relief += _butte_height(g, noises, p)
	var base := h - relief
	var dune := float(f.get("dune", 1.0))
	if base > dune:
		base = dune + (base - dune) * smoothstep01(to_bay / run)
	return base + relief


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


# The noise sources the composition uses: one per [[noise]] entry, one for the
# ridges' crests and one for the mountains' peaks.
static func make_noises(features: Dictionary) -> Dictionary:
	var layers: Array = []
	var varies: Array = []
	for f in features.get("noise", []):
		layers.append(_noise(int(f.get("seed", 1)), float(f["wavelength"]), int(f.get("octaves", 2))))
		# A layer that varies has a second, broader noise scaling its height,
		# so its hills are tall in some stretches and low swells in others.
		varies.append(_noise(int(f.get("vary_seed", 1)), float(f.get("vary_wavelength", 1.0)), 2)
			if float(f.get("vary", 0.0)) > 0.0 else null)
	var crag_wavelength := 260.0
	var range_wavelength := 900.0
	var cliff_wavelength := 320.0
	var buttress_wavelength := 70.0
	var talus_wavelength := 450.0
	for f in features.get("mountains", []):
		crag_wavelength = float(f.get("crag_wavelength", crag_wavelength))
		range_wavelength = float(f.get("range_wavelength", range_wavelength))
		cliff_wavelength = float(f.get("cliff_wavelength", cliff_wavelength))
		buttress_wavelength = float(f.get("buttress_wavelength", buttress_wavelength))
		talus_wavelength = float(f.get("talus_wavelength", talus_wavelength))
	return {"layers": layers, "varies": varies, "crest": _noise(101, 95.0, 2),
		"peaks": _noise(202, crag_wavelength, 3), "ranges": _noise(203, range_wavelength, 2),
		"cliff": _noise(205, cliff_wavelength, 2), "buttress": _noise(206, buttress_wavelength, 2),
		"talus": _noise(207, talus_wavelength, 2),
		"scarp": _noise(404, SCARP_BEND_WAVELENGTH, 2),
		"shore": _noise(501, _sea_key(features, "shore_wavelength", 170.0), 2),
		"sea_bed": _noise(502, _sea_key(features, "bed_wavelength", 110.0), 3)}


static func _sea_key(features: Dictionary, key: String, default_value: float) -> float:
	var seas: Array = features.get("sea", [])
	return float(seas[0].get(key, default_value)) if not seas.is_empty() else default_value


static func height_at(features: Dictionary, noises: Dictionary, p: Vector2, half: float) -> float:
	var h := 0.0
	for f in features.get("hill", []):
		var d := p.distance_to(_v2(f["center"]))
		var radius: float = f["radius"]
		if d < radius:
			var flat: float = f.get("flat_radius", 0.0)
			var t := 1.0 if d <= flat else 1.0 - (d - flat) / (radius - flat)
			h += float(f["height"]) * smoothstep01(t)
	for f in features.get("ring", []):
		var t := 1.0 - absf(p.distance_to(_v2(f["center"])) - float(f["radius"])) / float(f["width"])
		if t > 0.0:
			h += float(f["height"]) * smoothstep01(t)
	for f in features.get("ridge", []):
		h += _ridge_height(f, noises, p)
	for f in features.get("scarp", []):
		h += _scarp_height(f, noises, p)
	for f in features.get("butte", []):
		h += _butte_height(f, noises, p)
	# The plateau and the cut set heights outright, so they shape the ground
	# before the rolling ground is laid over everything: the plateau's cliff
	# keeps its height above the ground at its foot, and the pass's floor
	# follows the ground at its mouths, however high the swells there run.
	for f in features.get("plateau", []):
		h = maxf(h, _plateau_height(f, p))
	for f in features.get("cut", []):
		var d := segment_distance(p, _v2(f["from"]), _v2(f["to"]))
		var half_width: float = f["half_width"]
		var wall: float = f.get("wall_slope", 0.0)
		if d <= half_width:
			h = minf(h, f["floor"])
		elif wall > 0.0:
			h = minf(h, float(f["floor"]) + (d - half_width) * wall)
	h += rolling_at(features, noises, p)
	# A lake is level water, so its bed and its shore are set outright, last:
	# the rolling ground would otherwise tilt the shore out of the water.
	for f in features.get("lake", []):
		h = _lake_height(f, noises, p, h)
	return maxf(h, 0.0)


# The rolling ground at p: every [[noise]] layer's height there, masked away
# from the town (and, for the foothills, towards the plate's edge), each one
# scaled by its own broad variation noise when it has one, so the same layer
# runs to low swells in one stretch and tall hills in the next.
static func rolling_at(features: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var h := 0.0
	var layers: Array = noises["layers"]
	var varies: Array = noises["varies"]
	var noise_features: Array = features.get("noise", [])
	for i in noise_features.size():
		var f: Dictionary = noise_features[i]
		var mask := 1.0
		if f.has("full_radius"):
			var calm: float = f.get("calm_radius", 0.0)
			mask *= smoothstep01(clampf((p.length() - calm) / (float(f["full_radius"]) - calm), 0.0, 1.0))
		if f.has("edge_to"):
			var from: float = f.get("edge_from", 0.0)
			mask *= smoothstep01(clampf((maxf(absf(p.x), absf(p.y)) - from) / (float(f["edge_to"]) - from), 0.0, 1.0))
		if varies[i] != null:
			# 1 - vary to 1 + vary times the layer's amplitude, about 1 on average.
			var vary: float = f["vary"]
			mask *= 1.0 + vary * (2.0 * smoothstep01(n01(varies[i], p.x, p.y)) - 1.0)
		if mask > 0.0:
			h += float(f["amplitude"]) * mask * n01(layers[i], p.x, p.y)
	return h


# A ridge's height at p: its height inside, falling in a straight line to 0
# over face_width at its edge (the face), plus on its flat top a crown that
# swells towards the middle and noise that breaks the skyline. The top's extras
# are 0 at the lip, so the faces stay the slope face_width makes them.
static func _ridge_height(f: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var d := segment_distance(p, _v2(f["from"]), _v2(f["to"]))
	var half_width: float = f["half_width"]
	if d >= half_width:
		return 0.0
	var height: float = f["height"]
	var face: float = f.get("face_width", 0.0)
	if face <= 0.0:
		return height * smoothstep01(1.0 - d / half_width)
	var top := half_width - face
	if d > top:
		return height * (half_width - d) / face
	var inside := smoothstep01(1.0 - d / top)
	return height + inside * (float(f.get("crown", 0.0))
		+ float(f.get("crest_noise", 0.0)) * n01(noises["crest"], p.x, p.y))


# A scarp's height at p: a tilted block of ground with a cliff along one edge.
# The cliff runs along from -> to with the high ground on the LEFT of that
# direction (map frame: from west to east, the high ground is north and the
# cliff faces south). The height is full at the line and falls away behind it
# over `back` metres (the dip slope, a gentle way up); it fades to nothing over
# `taper` at each end (the banks that are the ways round); `vary` lets the lip
# stand higher and lower along its length and `bend` lets the line wander, so
# the cliff is neither level nor ruler straight. The step at the line is a true
# step: the grid vertices either side of it differ by the whole height, so the
# triangles between them are a face wherever that is more than 17.4 m.
static func _scarp_height(f: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var a := _v2(f["from"])
	var along := _v2(f["to"]) - a
	var length := along.length()
	if length <= 0.0:
		return 0.0
	var dir := along / length
	var rel := p - a
	var t := rel.dot(dir)
	if t <= 0.0 or t >= length:
		return 0.0
	var on_line := a + dir * t
	var s := rel.dot(Vector2(-dir.y, dir.x))
	var bend: float = f.get("bend", 0.0)
	if bend > 0.0:
		s += bend * (2.0 * n01(noises["scarp"], on_line.x, on_line.y) - 1.0)
	var back: float = f["back"]
	if s <= 0.0 or s >= back:
		return 0.0
	var taper: float = f.get("taper", 0.0)
	var ends := 1.0 if taper <= 0.0 else smoothstep01(clampf(minf(t, length - t) / taper, 0.0, 1.0))
	var lip := 1.0 + float(f.get("vary", 0.0)) * (2.0 * n01(noises["crest"], on_line.x, on_line.y) - 1.0)
	return float(f["height"]) * lip * ends * (1.0 - smoothstep01(s / back))


# How far a butte's or a lake's outline stands in or out at the bearing of p
# from its centre: 1 - wobble to 1 + wobble, read from the crest noise round a
# ring, so the outline has a few lobes and is no circle.
static func _outline_scale(f: Dictionary, noises: Dictionary, c: Vector2, rel: Vector2, d: float) -> float:
	var wobble: float = f.get("wobble", 0.0)
	if wobble <= 0.0 or d <= 0.0:
		return 1.0
	var on_ring := c + rel / d * OUTLINE_RING
	return 1.0 + wobble * (2.0 * n01(noises["crest"], on_ring.x, on_ring.y) - 1.0)


# A butte's height at p: a flat-topped rock with faces all round, its outline
# wobbled, and (with ramp_length) one causeway falling from its top to the
# ground along a compass bearing (0 north, 90 east), the way up to a lookout.
static func _butte_height(f: Dictionary, noises: Dictionary, p: Vector2) -> float:
	var c := _v2(f["center"])
	var rel := p - c
	var d := rel.length()
	var height: float = f["height"]
	var radius: float = f["radius"]
	if d <= radius * _outline_scale(f, noises, c, rel, d):
		return height
	var ramp_length: float = f.get("ramp_length", 0.0)
	if ramp_length <= 0.0:
		return 0.0
	var bearing := deg_to_rad(float(f.get("ramp_bearing", 0.0)))
	var axis := Vector2(sin(bearing), cos(bearing))
	var out := rel.dot(axis)
	var off := absf(rel.dot(Vector2(axis.y, -axis.x)))
	if out <= 0.0 or off > float(f.get("ramp_width", 30.0)) * 0.5:
		return 0.0
	# The ramp leaves the top where the outline can be at its smallest, so it
	# always joins the top however the outline wobbles.
	var start := radius * (1.0 - float(f.get("wobble", 0.0)))
	return height * clampf(1.0 - (out - start) / ramp_length, 0.0, 1.0)


# A lake's ground at p, given the ground composed so far: the bed, level - depth,
# inside bed_radius; the banks rising to the shore (the water's level plus a
# freeboard) at radius; then a blend back into the ground over `blend`. Ground
# standing more than keep_above over the shore is left as it is: a cliff or a
# hill over the water stays, and the water runs to its foot. The water itself
# is drawn by the client from data/zone_layout.gd WATERS (same centre, level
# and radius); the server knows the bed only.
static func _lake_height(f: Dictionary, noises: Dictionary, p: Vector2, ground: float) -> float:
	var c := _v2(f["center"])
	var rel := p - c
	var d := rel.length()
	var scale := _outline_scale(f, noises, c, rel, d)
	var shore_r: float = float(f["radius"]) * scale
	var blend: float = f.get("blend", 40.0)
	if d >= shore_r + blend:
		return ground
	var level: float = f["level"]
	var shore := level + float(f.get("freeboard", 0.6))
	if ground > shore + float(f.get("keep_above", 8.0)):
		return ground
	var bed := level - float(f["depth"])
	var bed_r: float = float(f["bed_radius"]) * scale
	if d <= bed_r:
		return bed
	if d <= shore_r:
		return lerpf(bed, shore, smoothstep01((d - bed_r) / (shore_r - bed_r)))
	return lerpf(shore, ground, smoothstep01((d - shore_r) / blend))


# A plateau's height at p: its top inside the rect; a ramp falling to 0 over
# its width outside an edge, measured straight out from that edge, within the
# edge's span (a corner outside two edges gets nothing); 0 elsewhere.
static func _plateau_height(f: Dictionary, p: Vector2) -> float:
	var r: Array = f["rect"]
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var top: float = f["height"]
	var ramps: Dictionary = f.get("ramps", {})
	var inside_x := p.x >= x0 and p.x <= x1
	var inside_z := p.y >= z0 and p.y <= z1
	if inside_x and inside_z:
		return top
	var best := 0.0
	if inside_z:
		best = maxf(best, _ramp(top, ramps.get("west", 0.0), x0 - p.x))
		best = maxf(best, _ramp(top, ramps.get("east", 0.0), p.x - x1))
	if inside_x:
		best = maxf(best, _ramp(top, ramps.get("south", 0.0), z0 - p.y))
		best = maxf(best, _ramp(top, ramps.get("north", 0.0), p.y - z1))
	return best


static func _ramp(top: float, width: float, dist: float) -> float:
	if width <= 0.0 or dist <= 0.0 or dist >= width:
		return 0.0
	return top * (1.0 - dist / width)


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
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var half := gs * cell * 0.5
	print("Terrain: %dx%d cells of %s m, %d heights." % [gs, gs, str(cell), (gs + 1) * (gs + 1)])

	print("\nCamp spawns (the spawn and its jitter corners; FAIL past %d degrees):" % int(FLOOR_MAX_ANGLE_DEG))
	for c in camps:
		var p: Vector2 = c["pos"]
		var steep := _steepest(terrain, _jitter_square(p, c["radius"]))
		var bad := steep > FLOOR_MAX_ANGLE_DEG
		if bad:
			fails += 1
		print("  %-4s %-28s (%7.1f, %7.1f)  ground %6.1f m, steepest %4.1f deg" % [
			"FAIL" if bad else "ok", c["name"], p.x, p.y, Exporter.ground_at(terrain, p.x, p.y), steep])

	# Every NPC stands on level ground at one of the town's levels: the Old
	# Watch's, or a Coldrun terrace above the sea (the basin is water).
	print("\nNPCs:")
	var levels: Array = [float(features.get("town_level", 0.0))]
	for f in features.get("terrace", []):
		if float(f["level"]) > 0.0:
			levels.append(float(f["level"]))
	for n in npcs:
		var p: Vector2 = n["pos"]
		var steep := Exporter.slope_deg_at(terrain, p.x, p.y)
		var h := Exporter.ground_at(terrain, p.x, p.y)
		var on_level := false
		for level in levels:
			on_level = on_level or absf(h - float(level)) <= FLAT_EPSILON
		var bad := steep > FLOOR_MAX_ANGLE_DEG or not on_level
		if bad:
			fails += 1
		print("  %-4s %-28s (%7.1f, %7.1f)  ground %6.1f m, steepest %4.1f deg" % ["FAIL" if bad else "ok", n["name"], p.x, p.y, h, steep])

	# The town, every other metre: all level, at town_level.
	var town_radius := int(features.get("town_flat_radius", DEFAULT_TOWN_FLAT_RADIUS))
	var town_level: float = features.get("town_level", 0.0)
	var town_bad := 0
	var town_points := 0
	for ix in range(-town_radius, town_radius + 1, 2):
		for iz in range(-town_radius, town_radius + 1, 2):
			if Vector2(ix, iz).length() > town_radius:
				continue
			town_points += 1
			if not _flat_at(terrain, Vector2(origin.x + ix, origin.z + iz), town_level):
				town_bad += 1
	if town_bad > 0 or not is_equal_approx(town_level, Layout.TOWN_LEVEL):
		fails += 1
	print("\n  %-4s the town (radius %d m): %d of %d points off its level (%.1f m; ZoneLayout.TOWN_LEVEL %.1f)" % [
		"FAIL" if town_bad > 0 or not is_equal_approx(town_level, Layout.TOWN_LEVEL) else "ok",
		town_radius, town_bad, town_points, town_level, Layout.TOWN_LEVEL])

	print("\nRoutes from the town, the straight line to each camp's first spawn, every metre (WARN past %d degrees):" % int(ROUTE_WARN_DEG))
	var seen := {}
	for c in camps:
		if seen.has(c["name"]):
			continue
		seen[c["name"]] = true
		var target: Vector2 = c["pos"]
		var start := Vector2(origin.x, origin.z)
		var steps := maxi(1, int(start.distance_to(target)))
		var worst := 0.0
		for i in steps + 1:
			var q := start.lerp(target, float(i) / steps)
			worst = maxf(worst, Exporter.slope_deg_at(terrain, q.x, q.y))
		print("  %-4s %-28s %5d m, steepest %4.1f deg" % ["WARN" if worst > ROUTE_WARN_DEG else "", c["name"], steps, worst])

	# The plate's edge: the ground round it, every metre.
	var rim_min := INF
	var rim_max := 0.0
	var edge := half - 0.001
	for i in range(int(-half), int(half) + 1):
		for q in [Vector2(i, -edge), Vector2(i, edge), Vector2(-edge, i), Vector2(edge, i)]:
			var g := Exporter.ground_at(terrain, origin.x + q.x, origin.z + q.y)
			rim_min = minf(rim_min, g)
			rim_max = maxf(rim_max, g)
	print("\nThe plate's edge: the ground round it runs from %.1f m to %.1f m." % [rim_min, rim_max])

	fails += _report_edge(terrain, camps, npcs)
	fails += _report_roads(terrain, camps)
	fails += _report_sites(camps)
	fails += _report_water(terrain, features, camps, npcs)
	fails += _report_rivers(terrain, features)
	fails += _report_rocks(terrain, camps, npcs)
	fails += _report_walk(terrain, features, camps)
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
	var depth: PackedFloat32Array = terrain.get("depth", PackedFloat32Array())
	if depth.is_empty():
		print("\nNo [[mountains]]: the whole plate is inside the edge.")
		return 0
	var inside := 0
	for v in depth:
		if v > 0.0:
			inside += 1
	var cell: float = terrain["cell_size"]
	print("\nThe edge: %.2f square km inside it (basins, pass and ridge), the rest mountain. FAIL within %d m of the mountains:" % [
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


# Each set piece in the layout against the camp of the same name: a set piece
# with no camp is a WARN (it may dress a place no mob holds); one that has
# drifted from its camp's spawns is a FAIL, since a camp and its dressing apart
# (a camp moved, or a map and the server's files the opposite way round) puts
# the mobs where the zone shows nothing.
static func _report_sites(camps: Array) -> int:
	print("\nSet pieces (data/zone_layout.gd SITES) against their camps (FAIL past %d m):" % int(SITE_DRIFT_M))
	var fails := 0
	for site_name in Layout.SITES:
		var at := Layout.to_world_xz(Layout.SITES[site_name])
		var nearest := INF
		for c in camps:
			var camp_name: String = c["name"]
			if camp_name == site_name or camp_name.begins_with(site_name) or site_name.begins_with(camp_name):
				nearest = minf(nearest, at.distance_to(c["pos"]))
		if nearest == INF:
			print("  WARN %-24s no camp of that name in zone_camps.toml" % site_name)
		else:
			var drifted := nearest > SITE_DRIFT_M
			if drifted:
				fails += 1
			print("  %-4s %-24s %5.1f m from its nearest spawn" % ["FAIL" if drifted else "ok", site_name, nearest])
	return fails


# Rivers (data/zone_layout.gd RIVERS, the [[river]] features;
# docs/design/rivers_and_currents.md). FAIL when a river and its feature
# disagree; when it breaks a rule the server holds at boot (uphill, steeper
# than RIVER_MAX_GRADE, a current over RIVER_MAX_CURRENT, not ending in still
# water at its level); when it has no swimming depth; when it is open at its
# banks or its source (water at the edge of its reach); when a steep reach ends
# in a pool shallower than RIVER_POOL_DEPTH (a ride down it must land in water
# that would catch a fall); or when a road runs through swimming depth (a road
# crosses a river at a ford, which is waded). Its fords are listed.
static func _report_rivers(terrain: Dictionary, features: Dictionary) -> int:
	var fails := 0
	var rivers: Array = features.get("river", [])
	print("\nRivers (%d in data/zone_layout.gd, %d [[river]] in the features):" % [Layout.RIVERS.size(), rivers.size()])
	for river in Layout.RIVERS:
		var river_name: String = river["name"]
		var f: Dictionary = {}
		for candidate in rivers:
			if candidate.get("name", "") == river_name:
				f = candidate
		var points: Array = river["points"]
		var agrees := not f.is_empty() and is_equal_approx(float(f["width"]), float(river["width"]))
		if agrees:
			var pts := river_points(f)
			agrees = pts.size() == points.size() and (f["levels"] as Array).size() == points.size() \
					and (f["speeds"] as Array).size() == points.size() and (f["depths"] as Array).size() == points.size()
			for i in (mini(pts.size(), points.size()) if agrees else 0):
				var point: Dictionary = points[i]
				if not ((point["at"] as Vector2).is_equal_approx(pts[i]) and is_equal_approx(float(point["level"]), float(f["levels"][i]))
						and is_equal_approx(float(point["speed"]), float(f["speeds"][i]))):
					agrees = false
		print("  %-4s %-24s and its [[river]] agree (width, points, levels, speeds)" % ["ok" if agrees else "FAIL", river_name])
		if not agrees:
			fails += 1
			continue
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
		var fords: Array[String] = []
		var in_ford := false
		var open := 0
		var open_at := Vector2.ZERO
		var depths: Array = f["depths"]
		var shallow_pools := 0
		for i in points.size() - 1:
			var a: Dictionary = points[i]
			var b: Dictionary = points[i + 1]
			var pa: Vector2 = a["at"]
			var pb: Vector2 = b["at"]
			var u := (pb - pa).normalized()
			var side := Vector2(-u.y, u.x)
			var run := pa.distance_to(pb)
			if (float(a["level"]) - float(b["level"])) / run > RIVER_STEEP_GRADE and float(depths[i + 1]) < RIVER_POOL_DEPTH:
				shallow_pools += 1
			var steps := maxi(1, int(run / 2.0))
			for k in steps + 1:
				var t := float(k) / steps
				var q := pa.lerp(pb, t)
				var level := lerpf(float(a["level"]), float(b["level"]), t)
				var qw := Layout.to_world_xz(q)
				var depth := level - Exporter.ground_at(terrain, qw.x, qw.y)
				deepest = maxf(deepest, depth)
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
		var deep_enough := deepest > Layout.FLOAT_DRAFT + 1.0
		print("  %-4s %-24s deepest %.1f m (swimming depth is %.1f)" % ["ok" if deep_enough else "FAIL", river_name, deepest, Layout.FLOAT_DRAFT])
		if not deep_enough:
			fails += 1
		print("  %-4s %-24s closed at its banks and its source: %d points with water at the edge of its reach%s" % [
			"ok" if open == 0 else "FAIL", river_name, open,
			"" if open == 0 else "; one is at map (%d, %d)" % [int(open_at.x), int(open_at.y)]])
		if open > 0:
			fails += 1
		print("  %-4s %-24s every steep reach ends in a pool %.1f m deep or more" % [
			"ok" if shallow_pools == 0 else "FAIL", river_name, RIVER_POOL_DEPTH])
		if shallow_pools > 0:
			fails += 1
		print("  info %-24s fords (waded): %s" % [river_name, ", ".join(fords) if not fords.is_empty() else "none"])
	for f in rivers:
		var found := false
		for river in Layout.RIVERS:
			if river["name"] == f.get("name", ""):
				found = true
		if not found:
			print("  FAIL %-24s is a [[river]] with no entry in ZoneLayout.RIVERS: no water would be drawn or swum" % f.get("name", "a river"))
			fails += 1
	# No road runs through swimming depth: a road crosses at a ford.
	var wet_roads := 0
	for road in Layout.ROADS:
		var pts := Layout.road_points(road)
		for i in pts.size() - 1:
			var steps := maxi(1, int(pts[i].distance_to(pts[i + 1]) / 2.0))
			for k in steps:
				var q := pts[i].lerp(pts[i + 1], float(k) / steps)
				var qw := Layout.to_world_xz(q)
				if not Layout.river_over(q, Exporter.ground_at(terrain, qw.x, qw.y)).is_empty() \
						and Layout.float_height_over(q, Exporter.ground_at(terrain, qw.x, qw.y)) > -INF:
					wet_roads += 1
					print("  FAIL %-24s runs through a river's swimming depth at map (%d, %d)" % [road["name"], int(q.x), int(q.y)])
					break
	if wet_roads == 0 and not Layout.RIVERS.is_empty():
		print("  ok   no road runs through a river's swimming depth")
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


# Still water (data/zone_layout.gd WATERS, the [[lake]] features). FAIL when a
# lake and its water disagree, when a water has no swimming depth, when it is
# open at its edge (ground below its level in the last metres of its reach:
# the surface would stop in mid-air there, and a swimmer crossing it would be
# dropped to the ground beyond), or when a camp spawn or an NPC stands in it.
static func _report_water(terrain: Dictionary, features: Dictionary, camps: Array, npcs: Array) -> int:
	var fails := 0
	var lakes: Array = features.get("lake", [])
	print("\nStill water (%d in data/zone_layout.gd, %d [[lake]] in the features):" % [Layout.WATERS.size(), lakes.size()])
	var gs: int = terrain["grid_size"]
	var cell: float = terrain["cell_size"]
	var origin: Vector3 = terrain["origin"]
	var heights: PackedFloat32Array = terrain["heights"]
	var half := gs * cell * 0.5
	for water in Layout.WATERS:
		var water_name: String = water["name"]
		var centre: Vector2 = water["center"]
		var level: float = water["level"]
		var radius: float = water["radius"]
		var lake: Dictionary = {}
		for f in lakes:
			if f.get("name", "") == water_name:
				lake = f
		if lake.is_empty():
			print("  FAIL %-24s has no [[lake]] of that name in the features" % water_name)
			fails += 1
		elif not (_v2(lake["center"]).is_equal_approx(centre) and is_equal_approx(float(lake["level"]), level)
				and is_equal_approx(float(lake["radius"]), radius)):
			print("  FAIL %-24s its [[lake]] has another centre, level or radius" % water_name)
			fails += 1
		var reach := radius * Layout.WATER_REACH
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
	for f in lakes:
		var found := false
		for water in Layout.WATERS:
			if water["name"] == f.get("name", ""):
				found = true
		if not found:
			print("  FAIL %-24s is a [[lake]] with no entry in ZoneLayout.WATERS: no water would be drawn or swum" % f.get("name", "a lake"))
			fails += 1
	fails += _report_seas(terrain, features)
	# Nothing that stands is put in water: world points to map points.
	var wet := 0
	for entry in camps + npcs:
		for q in (entry["spawns"] if entry.has("spawns") else [entry["pos"]]):
			var w: Vector2 = q
			var p := Layout.to_map_xz(w)
			if Layout.water_level_over(p, Exporter.ground_at(terrain, w.x, w.y)) > -INF:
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


# The large rocks (data/zone_layout.gd ROCKS). Each is a solid on both sides
# (it stops a body and blocks a spell), so one in the wrong place shuts a road
# or walls a creature in. FAIL when a rock stands outside the walkable edge
# (a ridge's face and crest are outside it: tools/check_zone_scenery.gd holds
# all scenery to the same edge), in the town, on a road, on the ground a camp spawns on or an NPC stands on,
# inside a set piece's clearing, or in water deep enough to swim.
static func _report_rocks(terrain: Dictionary, camps: Array, npcs: Array) -> int:
	print("
Large rocks (%d in data/zone_layout.gd ROCKS):" % Layout.ROCKS.size())
	var curves := Layout.road_curves()
	var bad := 0
	for rock in Layout.ROCKS:
		var at: Vector2 = rock["at"]
		var w := Layout.to_world_xz(at)
		var radius := Models.footprint_radius("crag", int(rock["variant"])) * float(rock.get("scale", 1.0))
		var faults: Array[String] = []
		if not Layout.inside(at):
			faults.append("outside the edge")
		if at.length() < Layout.TOWN_CLEARING + radius:
			faults.append("in the Old Watch's clearing")
		if Layout.COLDRUN_GROUND.grow(radius).has_point(at):
			faults.append("in Coldrun")
		var on_road := false
		for curve in curves:
			var pts: PackedVector2Array = curve["points"]
			for i in pts.size() - 1:
				if segment_distance(at, pts[i], pts[i + 1]) < float(curve["half_width"]) + radius + ROCK_ROAD_GAP:
					on_road = true
		if on_road:
			faults.append("on a road")
		for c in camps:
			if w.distance_to(c["pos"]) < radius + float(c["radius"]) + ROCK_SPAWN_GAP:
				faults.append("on the spawn ground of %s" % c["name"])
				break
		for n in npcs:
			if w.distance_to(n["pos"]) < radius + ROCK_SPAWN_GAP:
				faults.append("on %s" % n["name"])
		for site_name in Layout.SITES:
			var clearing: float = Layout.SITE_CLEARINGS.get(site_name, Layout.SITE_CLEARING)
			if at.distance_to(Layout.SITES[site_name]) < clearing + radius:
				faults.append("in the clearing of %s" % site_name)
		for extra in Layout.EXTRA_CLEARINGS:
			if at.distance_to(extra[0]) < float(extra[1]) + radius:
				faults.append("in a set piece's clearing at (%d, %d)" % [int(extra[0].x), int(extra[0].y)])
		if Layout.float_height_over(at, Exporter.ground_at(terrain, w.x, w.y)) > -INF:
			faults.append("in water deep enough to swim")
		if not faults.is_empty():
			bad += 1
			print("  FAIL the rock at map (%d, %d), %.0f m across: %s" % [int(at.x), int(at.y), radius * 2.0, ", ".join(faults)])
	if bad == 0:
		print("  ok   none outside the edge, in the town, on a road, on a spawn or an NPC, in a clearing or in swimming water")
	return bad


# Who can walk where. Every triangle is a place; a walker moves between two
# that share a corner. The server's rule (terrain.rs::slope_ok) refuses a step
# that rises onto ground past SLOPE_LIMIT_DEG, so a face is entered only from
# above, and from a face (which no body stands on, fall.rs) the only way is
# down. Starting in the town: every camp spawn must be reached, and neither
# the plate's outer row of cells nor any [[unreachable]] point may be.
static func _report_walk(terrain: Dictionary, features: Dictionary, camps: Array) -> int:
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
	var head := 0
	var tail := 0
	var start := _triangle_at(terrain, Vector2(origin.x, origin.z))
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
			queue[tail] = u
			tail += 1
	print("A walk from the town reaches %d of %d triangles (%.1f%% of the plate)." % [tail, tri_count, 100.0 * tail / tri_count])

	var fails := 0
	var stranded := {}
	for c in camps:
		var p: Vector2 = c["pos"]
		if reached[_triangle_at(terrain, p)] == 0:
			stranded[c["name"]] = true
	for camp_name in stranded:
		fails += 1
		print("  FAIL no walk from the town reaches %s" % camp_name)
	if stranded.is_empty():
		print("  ok   every camp spawn can be walked to")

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

	var outside: PackedFloat32Array = terrain.get("outside", PackedFloat32Array())
	if not outside.is_empty():
		var climbed := 0
		var example := Vector2.ZERO
		for t in tri_count:
			if reached[t] == 0:
				continue
			var c := t >> 1
			var all_out := true
			for corner in _corners(t & 1):
				if outside[(c / gs + corner.y) * row + (c % gs + corner.x)] <= 0.0:
					all_out = false
					break
			if all_out:
				climbed += 1
				example = Vector2(origin.x - half + (c % gs + 0.5) * cell, origin.z - half + (c / gs + 0.5) * cell)
		if climbed > 0:
			fails += 1
		print("  %-4s the mountains: %d triangles wholly outside the edge can be walked to%s" % [
			"FAIL" if climbed > 0 else "ok", climbed, "" if climbed == 0 else " (one is at %d, %d)" % [int(example.x), int(example.y)]])

	for u in features.get("unreachable", []):
		var p := Layout.to_world_xz(_v2(u["point"]))
		var hit := reached[_triangle_at(terrain, p)] == 1
		if hit:
			fails += 1
		print("  %-4s %s (%d, %d, ground %.1f m) %s" % [
			"FAIL" if hit else "ok", u.get("name", "a point"), int(p.x), int(p.y),
			Exporter.ground_at(terrain, p.x, p.y), "can be walked to" if hit else "cannot be walked to"])
	return fails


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


static func _flat_at(terrain: Dictionary, p: Vector2, level: float = 0.0) -> bool:
	return absf(Exporter.ground_at(terrain, p.x, p.y) - level) <= FLAT_EPSILON \
		and Exporter.slope_deg_at(terrain, p.x, p.y) <= FLAT_EPSILON


# --- The ground paint ----------------------------------------------------

# Paints data/zone_layout.gd's ground onto one texture over the whole plate:
# the broad patches, the worn ground under the camps, the farm strips, then the
# roads on top. Alpha is how much of the paint shows over the shader's own
# ground colour. It is painted on the map (pixel (px, py) the map point
# (-half + (px + 0.5) * m, the same for north)) and then flipped top to bottom,
# so that pixel (px, py) is the world point (-half + (px + 0.5) * m, the same
# for z) and the shader samples it at world xz / size + 0.5.
func _write_paint(terrain: Dictionary) -> int:
	var extent := int(terrain["grid_size"]) * float(terrain["cell_size"])
	var mpp := extent / PAINT_SIZE
	var image := _paint_ground(terrain, func(c: Color) -> Color: return c, Color8(66, 102, 41))
	# The mountains' rock reads the world-indexed edge grid.
	var data := image.get_data()
	_clear_mountain_paint(data, terrain, extent * 0.5, mpp)
	image = Image.create_from_data(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGBA8, data)
	if image.save_png(ProjectSettings.globalize_path(PAINT_PATH)) != OK:
		printerr("Cannot write %s." % PAINT_PATH)
		return 3
	print("\nPainted %s (%d px a side, %.2f m a pixel)." % [PAINT_PATH, PAINT_SIZE, mpp])
	for map in SURFACE_PATHS.size():
		var surface := _paint_ground(terrain, func(c: Color) -> Color: return surface_of(c, map), Color.BLACK)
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


# Everything the layout paints on the ground, in order, each colour as `key`
# gives it (itself for the paint, a surface's channel for a surface map), over
# `bare` (clear, but holding a colour: the texture filter blends a patch's edge
# with its neighbours, and black would rim it). World-indexed: painted on the
# map, then flipped (north is -z).
func _paint_ground(terrain: Dictionary, key: Callable, bare: Color) -> Image:
	var extent := int(terrain["grid_size"]) * float(terrain["cell_size"])
	var half := extent * 0.5
	var mpp := extent / PAINT_SIZE
	var data := PackedByteArray()
	data.resize(PAINT_SIZE * PAINT_SIZE * 4)
	for i in range(0, data.size(), 4):
		data[i] = bare.r8
		data[i + 1] = bare.g8
		data[i + 2] = bare.b8
	var mottle := _noise(303, 55.0, 3)
	for patch in Layout.GROUND_PATCHES:
		var keyed: Dictionary = patch.duplicate()
		keyed["color"] = key.call(patch["color"])
		_paint_patch(data, half, mpp, mottle, keyed)
	for site_name in Layout.SITE_GROUND:
		var entry: Array = Layout.SITE_GROUND[site_name]
		_paint_patch(data, half, mpp, mottle, {
			"center": Layout.SITES[site_name], "radius": entry[0], "color": key.call(entry[1]),
			"feather": float(entry[0]) * 0.6, "strength": 0.7, "mottle": 0.5})
	for field in Layout.FIELDS:
		_paint_field(data, half, mpp, field, key)
	for road in Layout.ROADS:
		_paint_road(data, half, mpp, mottle, road, key)
	_paint_coast(data, terrain, half, mpp, mottle, key)
	var image := Image.create_from_data(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGBA8, data)
	image.flip_y()
	return image


# Which surface a painted colour is, as map `map`'s channel (black: none of
# that map's three).
static func surface_of(c: Color, map: int) -> Color:
	var channels: Array
	if c == Layout.COLOR_FOREST_FLOOR:
		channels = [Color(0, 1, 0), Color.BLACK]
	elif c == Layout.COLOR_DRY_GRASS:
		channels = [Color(0, 0, 1), Color.BLACK]
	elif c == Layout.COLOR_PLATEAU_STONE or c == Layout.COLOR_COBBLE or c == Layout.COLOR_BONE_DUST or c == Layout.COLOR_MOUNTAIN_ROCK:
		channels = [Color.BLACK, Color(1, 0, 0)]
	elif c == Layout.COLOR_SAND or c == Layout.COLOR_WET_SAND:
		channels = [Color.BLACK, Color(0, 1, 0)]
	elif c == Layout.COLOR_FIELD_GOLD or c == Layout.COLOR_FIELD_GREEN or c == Layout.COLOR_FURROW:
		channels = [Color.BLACK, Color(0, 0, 1)]
	elif c == Layout.COLOR_SICK_GROUND:
		channels = [Color(0.3, 0.7, 0), Color.BLACK]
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
	var outside: PackedFloat32Array = terrain.get("outside", PackedFloat32Array())
	if outside.is_empty():
		return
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


# A farm strip: its crop's colour with a furrow every fourth pixel row.
static func _paint_field(data: PackedByteArray, half: float, mpp: float, field: Dictionary, key: Callable) -> void:
	var rect: Rect2 = field["rect"]
	var crop: Color = field["color"]
	var xs := _pixel_span(rect.position.x, rect.end.x, half, mpp)
	var zs := _pixel_span(rect.position.y, rect.end.y, half, mpp)
	for py in range(zs.x, zs.y):
		var z := -half + (py + 0.5) * mpp
		if z < rect.position.y or z > rect.end.y:
			continue
		var row: Color = key.call(Layout.COLOR_FURROW if py % 4 == 0 else crop)
		var color := row.darkened(0.12) if py % 4 == 2 else row
		for px in range(xs.x, xs.y):
			var x := -half + (px + 0.5) * mpp
			if x < rect.position.x or x > rect.end.x:
				continue
			_over(data, (py * PAINT_SIZE + px) * 4, color, 0.95)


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
