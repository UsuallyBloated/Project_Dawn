extends SceneTree
# Suggests where large rocks stand along a cliff. Prints ZoneLayout.ROCKS rows
# (data/zone_layout.gd) for the foot of a cliff, and a few for its lip, found
# on the ground the terrain author would compose from
# data/terrain_features.toml. Nothing is written: the rows are pasted into
# ROCKS by hand and edited there, and the author's report then holds each to
# the roads, the camps and the water.
#
#   godot --headless --path . -s tools/suggest_cliff_rocks.gd -- feature "<name>" [spacing] [seed]
#       a [[scarp]] or a [[butte]] by name (a butte's causeway is left clear)
#   godot --headless --path . -s tools/suggest_cliff_rocks.gd -- line <x0> <z0> <x1> <z1> [spacing] [seed]
#       any cliff along a line, the high ground on the LEFT of from -> to
#   godot --headless --path . -s tools/suggest_cliff_rocks.gd -- edge <x> <z> <bearing>
#       where the walkable edge (the mountains' foot) is from a point along a
#       compass bearing (0 north, 90 east)
#   godot --headless --path . -s tools/suggest_cliff_rocks.gd -- foot <server data dir> [spacing] [seed]
#       clusters of crags all the way round the mountains' foot (every basin's
#       edge), one cluster about every `spacing` metres (default 90), leaving
#       out every rock the terrain author's report would fail (a road, a camp's
#       spawn ground, an NPC, the town, a set piece's clearing, water) and the
#       ground by the doors and the pass. The rows go between the FOOT_BEGIN
#       and FOOT_END markers in ROCKS.
#
# Map coordinates (x east, z north), metres. A rock is sized to the cliff
# behind it, and the two long crags (variants 3 and 4) are turned to lie along
# the cliff. The mountains outside the edge are not composed here, and a lip
# row suggested for a ridge stands on its crest, which is outside the edge:
# leave those out.

const Author := preload("res://tools/author_terrain.gd")
const Layout := preload("res://data/zone_layout.gd")
const Models := preload("res://scripts/zone/scenery_models.gd")

const CELL := 10.0
# How far either side of the line the cliff is looked for, and the least rise
# over one cell that counts as one. A face may be several cells deep (the
# ridge's is three): every stretch that rises at least FACE_SHARE of the
# steepest is part of it.
const SCAN := 45.0
const LEAST_RISE := 10.0
const FACE_SHARE := 0.75
# A foot rock stands on the low ground this far out from the face's foot (its
# back half is then in the face, and its base is level with the foot: stood in
# the face itself it would hang in the air on its low side); a lip rock stands
# this far behind the face's top.
const OUT_FROM_FOOT := 1.0
const BEHIND_LIP := 9.0
# How often each crag variant is chosen at a cliff's foot.
const VARIANT_WEIGHTS := {1: 3.0, 2: 1.5, 3: 2.0, 4: 2.0, 5: 2.0, 6: 2.5}
const LONG_VARIANTS := [3, 4]

var _features: Dictionary
var _noises: Dictionary
var _grid: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		printerr("Usage: -- feature \"<name>\" [spacing] [seed] | line x0 z0 x1 z1 [spacing] [seed] | edge x z bearing")
		quit(2)
		return
	_features = Author.parse_features("res://data/terrain_features.toml")
	_noises = Author.make_noises(_features)
	match a[0]:
		"feature":
			_rng.seed = int(a[3]) if a.size() > 3 else hash(a[1])
			_feature(a[1], float(a[2]) if a.size() > 2 else 45.0)
		"line":
			_rng.seed = int(a[6]) if a.size() > 6 else hash("%s %s" % [a[1], a[2]])
			_line(Vector2(float(a[1]), float(a[2])), Vector2(float(a[3]), float(a[4])),
				float(a[5]) if a.size() > 5 else 45.0, 0.0)
		"edge":
			_edge(Vector2(float(a[1]), float(a[2])), float(a[3]))
		"foot":
			_rng.seed = int(a[3]) if a.size() > 3 else 4242
			_foot(a[1], float(a[2]) if a.size() > 2 else 90.0)
		_:
			printerr("Unknown mode %s" % a[0])
			quit(2)
			return
	quit(0)


# The composed ground at a map point, between the grid's vertices as a level
# quad would lie (near enough to the mesh's two triangles for standing a rock).
func _ground(p: Vector2) -> float:
	var gx := floorf(p.x / CELL)
	var gz := floorf(p.y / CELL)
	var fx := p.x / CELL - gx
	var fz := p.y / CELL - gz
	var low := lerpf(_vertex(int(gx), int(gz)), _vertex(int(gx) + 1, int(gz)), fx)
	var high := lerpf(_vertex(int(gx), int(gz) + 1), _vertex(int(gx) + 1, int(gz) + 1), fx)
	return lerpf(low, high, fz)


func _vertex(ix: int, iz: int) -> float:
	var key := Vector2i(ix, iz)
	if not _grid.has(key):
		_grid[key] = Author.height_at(_features, _noises, Vector2(ix * CELL, iz * CELL), 2000.0)
	return _grid[key]


func _feature(feature_name: String, spacing: float) -> void:
	for f in _features.get("scarp", []):
		if f.get("name", "") == feature_name:
			var taper: float = f.get("taper", 0.0)
			print("\t# The foot and the lip of %s." % feature_name)
			_line(Author._v2(f["from"]), Author._v2(f["to"]), spacing, taper * 0.3)
			return
	for f in _features.get("butte", []):
		if f.get("name", "") == feature_name:
			print("\t# Round the foot of %s." % feature_name)
			_butte(f, spacing)
			return
	printerr("No [[scarp]] or [[butte]] named %s" % feature_name)


# Rocks along from -> to, the high ground on the left, leaving `inset` clear at
# each end.
func _line(from: Vector2, to: Vector2, spacing: float, inset: float) -> void:
	var length := from.distance_to(to)
	var dir := (to - from) / length
	var left := Vector2(-dir.y, dir.x)
	var t := inset + spacing * _rng.randf_range(0.2, 0.6)
	var count := 0
	while t < length - inset:
		var on_line := from + dir * t
		var face := _face(on_line, left, -SCAN, SCAN)
		if face[2] >= LEAST_RISE:
			_print_rock(on_line + left * (face[0] - OUT_FROM_FOOT), face[3], dir, false)
			count += 1
			if count % 3 == 2:
				var along := dir * spacing * _rng.randf_range(0.3, 0.6)
				_print_rock(on_line + along + left * (face[1] + BEHIND_LIP), face[3], dir, true)
		t += spacing * _rng.randf_range(0.65, 1.35)


# The face met going from `from` along `up` (a unit vector that climbs it),
# between `near` and `far` metres: [where its foot is, where its top is, the
# steepest rise over one cell, the whole height from foot to top].
func _face(from: Vector2, up: Vector2, near: float, far: float) -> Array:
	var rises := PackedFloat32Array()
	var steepest := 0.0
	var s := near
	while s <= far:
		var r := _ground(from + up * (s + CELL)) - _ground(from + up * s)
		rises.append(r)
		steepest = maxf(steepest, r)
		s += 1.0
	var foot := near
	var top := near
	var found := false
	for i in rises.size():
		if rises[i] >= steepest * FACE_SHARE:
			if not found:
				foot = near + i
				found = true
			top = near + i + CELL
	return [foot, top, steepest, _ground(from + up * top) - _ground(from + up * foot)]


func _butte(f: Dictionary, spacing: float) -> void:
	var c := Author._v2(f["center"])
	var radius: float = f["radius"]
	var wobble: float = f.get("wobble", 0.0)
	var ramp_length: float = f.get("ramp_length", 0.0)
	var ramp_bearing := deg_to_rad(float(f.get("ramp_bearing", 0.0)))
	var ramp_half := asin(minf(1.0, (float(f.get("ramp_width", 30.0)) * 0.5 + 14.0) / radius))
	var step := spacing / radius
	var angle := _rng.randf() * step
	while angle < TAU:
		var here := angle
		angle += step * _rng.randf_range(0.7, 1.3)
		if ramp_length > 0.0 and absf(angle_difference(here, ramp_bearing)) < ramp_half:
			continue
		var out := Vector2(sin(here), cos(here))
		# Looked at from outside, climbing in towards the middle.
		var start := c + out * (radius * (1.0 + wobble) + 35.0)
		var face := _face(start, -out, 0.0, radius * 2.0 * wobble + 55.0)
		if face[2] >= LEAST_RISE:
			_print_rock(start - out * (face[0] - OUT_FROM_FOOT), face[3], Vector2(out.y, -out.x), false)


# One ROCKS row: a rock at `at` against a cliff `rise` metres high (foot to
# top) that runs along `dir`.
func _print_rock(at: Vector2, rise: float, dir: Vector2, on_lip: bool) -> void:
	var total := 0.0
	for v in VARIANT_WEIGHTS:
		total += VARIANT_WEIGHTS[v]
	var throw := _rng.randf() * total
	var variant := 1
	for v in VARIANT_WEIGHTS:
		throw -= VARIANT_WEIGHTS[v]
		if throw <= 0.0:
			variant = v
			break
	var height := 0.0
	for volume in Models.volumes("crag", variant):
		for corner in volume[0]:
			height = maxf(height, corner.y)
	var scale := _rng.randf_range(0.7, 0.9) if on_lip else clampf(_rng.randf_range(1.0, 1.6), 0.8, maxf(0.8, rise * 0.9 / height))
	var yaw := _rng.randf() * 360.0
	if variant in LONG_VARIANTS:
		# The model's long axis is its own x; a map yaw turns that to
		# (-cos yaw, sin yaw) on the map.
		yaw = fposmod(rad_to_deg(atan2(dir.y, -dir.x)) + _rng.randf_range(-25.0, 25.0), 360.0)
	var row := "\t{\"at\": Vector2(%d, %d), \"variant\": %d, \"yaw\": %.1f, \"scale\": %.1f" % [
		roundi(at.x), roundi(at.y), variant, roundf(yaw / 5.0) * 5.0, scale]
	if on_lip:
		row += ", \"sink\": 1.0"
	print(row + "},")


func _edge(from: Vector2, bearing_deg: float) -> void:
	var bearing := deg_to_rad(bearing_deg)
	var dir := Vector2(sin(bearing), cos(bearing))
	if not Layout.inside(from):
		print("(%d, %d) is outside the edge already." % [int(from.x), int(from.y)])
		return
	var d := 0.0
	while d < 3000.0 and Layout.inside(from + dir * (d + 1.0)):
		d += 1.0
	var last := from + dir * d
	print("The edge is %.0f m from (%d, %d) along %.0f degrees: the last point inside is (%d, %d)." % [
		d, int(from.x), int(from.y), bearing_deg, roundi(last.x), roundi(last.y)])


# --- The mountains' foot ------------------------------------------------------

# A cluster at the foot: up to this many crags, strung along the edge over
# about FOOT_CLUSTER_SPAN metres, the largest of them sized to stand against a
# cliff 30 to 85 m high. Nothing is stood this near a door or the pass.
const FOOT_CLUSTER_MAX := 5
const FOOT_CLUSTER_SPAN := 40.0
const FOOT_SCALE := Vector2(1.6, 3.2)
const FOOT_DOOR_CLEAR := 90.0
const FOOT_PASS_CLEAR := 110.0
# A rock's middle stands this share of its footprint in from the edge (its back
# then reaches into the face) plus FOOT_IN metres, sunk FOOT_SINK of its
# footprint so its low side is not in the air on the scree.
const FOOT_IN := 2.0
const FOOT_DEPTH_SHARE := 0.55
const FOOT_SINK := 0.12

var _camps: Array = []
var _npcs: Array = []
var _curves: Array = []


func _foot(data_dir: String, spacing: float) -> void:
	_camps = Author.parse_camps(data_dir.path_join("zone_camps.toml"))
	_npcs = Author.parse_npcs(data_dir.path_join("npcs.toml"))
	if _camps.is_empty():
		printerr("No camps read from %s (pass the server's data dir)." % data_dir)
		return
	_curves = Layout.road_curves()
	var kept := 0
	var left_out := 0
	for outline in Layout.basin_outlines():
		var n := outline.size()
		var perimeter := 0.0
		for i in n:
			perimeter += outline[i].distance_to(outline[(i + 1) % n])
		var t := spacing * _rng.randf_range(0.2, 0.8)
		while t < perimeter:
			var cluster := _rng.randi_range(1, FOOT_CLUSTER_MAX)
			var start := t
			for k in cluster:
				var along := start + float(k) * FOOT_CLUSTER_SPAN / float(cluster) + _rng.randf_range(-4.0, 4.0)
				var row := _foot_rock(outline, fposmod(along, perimeter))
				if row.is_empty():
					left_out += 1
				else:
					print(row)
					kept += 1
			t += spacing * _rng.randf_range(0.6, 1.4)
	print("\t# %d rocks at the foot (%d left out where the report would fail)." % [kept, left_out])


# The rock at `along` metres round `outline`, or "" when it would stand where
# the report fails it.
func _foot_rock(outline: PackedVector2Array, along: float) -> String:
	var n := outline.size()
	var walked := 0.0
	var at := outline[0]
	var dir := Vector2.RIGHT
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var seg := a.distance_to(b)
		if walked + seg >= along:
			dir = (b - a) / seg
			at = a + dir * (along - walked)
			break
		walked += seg
	var inward := Vector2(-dir.y, dir.x)
	if not Layout.inside(at + inward * 6.0):
		inward = -inward
	for door in [Layout.NORTH_DOOR, Layout.EAST_DOOR, Layout.SOUTH_DOOR]:
		if at.distance_to(door) < FOOT_DOOR_CLEAR:
			return ""
	if absf(at.x - Layout.PASS_X) < Layout.PASS_HALF_WIDTH + FOOT_PASS_CLEAR \
			and at.y > Layout.PASS_SOUTH - FOOT_PASS_CLEAR and at.y < Layout.PASS_NORTH + FOOT_PASS_CLEAR:
		return ""
	var variant := _pick_variant()
	var scale := _rng.randf_range(FOOT_SCALE.x, FOOT_SCALE.y)
	var radius := Models.footprint_radius("crag", variant) * scale
	var p := at + inward * (radius * FOOT_DEPTH_SHARE + FOOT_IN)
	if not _foot_clear(p, radius):
		return ""
	var yaw := _rng.randf() * 360.0
	if variant in LONG_VARIANTS:
		yaw = fposmod(rad_to_deg(atan2(dir.y, -dir.x)) + _rng.randf_range(-25.0, 25.0), 360.0)
	return "\t{\"at\": Vector2(%d, %d), \"variant\": %d, \"yaw\": %.1f, \"scale\": %.1f, \"sink\": %.1f}," % [
		roundi(p.x), roundi(p.y), variant, roundf(yaw / 5.0) * 5.0, scale, snappedf(radius * FOOT_SINK, 0.5)]


func _pick_variant() -> int:
	var total := 0.0
	for v in VARIANT_WEIGHTS:
		total += VARIANT_WEIGHTS[v]
	var throw := _rng.randf() * total
	for v in VARIANT_WEIGHTS:
		throw -= VARIANT_WEIGHTS[v]
		if throw <= 0.0:
			return v
	return 1


# The terrain author's rock checks (_report_rocks), but the water's: a rock in
# the edge, out of the town, off the roads, the camps' spawn ground, the NPCs,
# the set pieces' clearings, and clear of every water.
func _foot_clear(at: Vector2, radius: float) -> bool:
	if not Layout.inside(at) or at.length() < Layout.TOWN_CLEARING + radius:
		return false
	if Layout.COLDRUN_GROUND.grow(radius).has_point(at):
		return false
	for curve in _curves:
		var pts: PackedVector2Array = curve["points"]
		for i in pts.size() - 1:
			if Author.segment_distance(at, pts[i], pts[i + 1]) < float(curve["half_width"]) + radius + Author.ROCK_ROAD_GAP + 4.0:
				return false
	var w := Layout.to_world_xz(at)
	for c in _camps:
		if w.distance_to(c["pos"]) < radius + float(c["radius"]) + Author.ROCK_SPAWN_GAP + 4.0:
			return false
	for npc in _npcs:
		if w.distance_to(npc["pos"]) < radius + Author.ROCK_SPAWN_GAP + 4.0:
			return false
	for site_name in Layout.SITES:
		var clearing: float = Layout.SITE_CLEARINGS.get(site_name, Layout.SITE_CLEARING)
		if at.distance_to(Layout.SITES[site_name]) < clearing + radius + 4.0:
			return false
	for extra in Layout.EXTRA_CLEARINGS:
		if at.distance_to(extra[0]) < float(extra[1]) + radius + 4.0:
			return false
	for water in Layout.WATERS:
		if at.distance_to(water["center"]) < float(water["radius"]) + radius + 30.0:
			return false
	return true
