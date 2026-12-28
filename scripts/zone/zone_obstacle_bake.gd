class_name ZoneObstacleBake
extends RefCounted

# Makes the zone's obstacle data (zone_obstacles.gd) from the scenery as it is
# built: every solid the town's and the landmarks' pieces recorded
# (LowPoly.volumes) and every planted tree, bush, boulder and bone (its
# model's solids, SceneryModels). A solid's
# boundary is its own shape: the outline of its corners seen from above, with
# the height of its lowest and highest corner. Nothing is drawn by hand, so a
# piece that changes shape changes its boundary with it.
#
# tools/export_obstacles.gd writes what this returns for both sides;
# tools/check_obstacle_lockstep.gd bakes again and fails when the files differ.

# A solid stands in a body's way when it comes down to within this of the
# floor under it, the ground or a standable top it rests on (`floor_under`; a
# crown, a roof's overhang and a gate's lintel do not)...
const WALK_REACH := 1.0
# ...and rises at least this far above it (anything lower is stepped over).
const WALK_MIN_HEIGHT := 0.3
# A solid blocks a line of sight when it is at least this wide at its
# narrowest (a banner's pole and a fence's rail hide nothing)...
const SIGHT_MIN_WIDTH := 0.3
# ...and has at least this much of itself above the ground.
const SIGHT_MIN_HEIGHT := 0.3
# An outline smaller than this (square metres) is no solid at all.
const MIN_AREA := 0.0004
# Two outlines that cross by less than this only touch (square metres).
const CROSSING_AREA := 0.04
# A solid wider than this (metres) is judged by the ground all round it, at
# points this far apart.
const WIDE := 0.8
const WIDE_STEP := 1.0
# Everything is rounded to a millimetre before it is written.
const SNAP := 0.001
# A bush or a rock ("merge", see flora_groups) is at most two prisms: its foot
# (the solids that start under this height, on a thing of scale 1) and its
# crown (the rest), each the outline of its solids taken together.
const FLORA_SPLIT := 1.0


# What a solid's builder said it is, whatever its shape (ZoneTown._add_solids):
# FLAG_DOOR for a door's shut leaf, FLAG_SIGHT for a thin wall or floor that
# hides what is behind it.
static func forced_flags(volume: Array) -> int:
	return int(volume[3]) if volume.size() > 3 else 0


# The zone's obstacle file from a built world scene. Returns a dictionary:
# "bytes" (the file), "count", "walk", "sight", "doors" (prisms holding each
# flag), "sources" (prism count by what made them), or "error".
static func bake(world: Node) -> Dictionary:
	var terrain := world.get_node_or_null("TerrainMesh") as TerrainMesh
	if terrain == null:
		return {"error": "the scene has no TerrainMesh"}
	var floats := PackedFloat32Array()
	var stats := {"count": 0, "walk": 0, "sight": 0, "doors": 0, "sources": {}}
	var dressing := ZoneDressing.all_in(world)
	if dressing.size() < 2:
		return {"error": "the scene has no Town or no Landmarks node"}
	var floors := standable_floors(world)
	for node in dressing:
		var dressing_name := node.said_name()
		var xf := node.global_transform
		for v in node.volumes():
			var standable: bool = v.size() > 2 and v[2]
			_emit(floats, stats, dressing_name, xf * (v[0] as PackedVector3Array), v[1], terrain, floors, standable, forced_flags(v))
	var flora := world.get_node_or_null("Flora") as ZoneFlora
	if flora == null:
		return {"error": "the scene has no Flora node"}
	var groups_of: Dictionary = {}
	var kinds := flora.placed_kinds()
	var transforms := flora.placed_transforms()
	for i in kinds.size():
		var kind := kinds[i]
		if not groups_of.has(kind):
			groups_of[kind] = flora_groups(ZoneFlora.kind_volumes(kind), ZoneFlora.bake_mode(kind))
		var source := kind.get_slice("#", 0)
		for group in groups_of[kind]:
			_emit(floats, stats, source, transforms[i] * (group[0] as PackedVector3Array), group[1], terrain, floors, false, 0, group.size() > 2)
	stats["bytes"] = ZoneObstacles.encode_file(stats["count"], floats)
	return stats


# One planted kind's solids as the prisms the bake makes of them, in the
# kind's own space: a list of [corners, sight scale], a tree's crown with a
# third entry: a body passes through it wherever it hangs. By `mode`:
#   "merge"   a bush or a rock: its foot and its crown (see FLORA_SPLIT).
#   "trunk"   a tree: every piece that starts under ZoneFlora.CROWN_FROM on
#             its own (the trunk's lengths, so a bent trunk walls nothing
#             off), and the rest as one crown. Merged with the trunk, a crown
#             would come down to the trunk's middle, and on a small tree that
#             is low enough for the whole crown to stop a body.
#   "pieces"  bones: every piece on its own, so a body steps over the low ones.
# A crown keeps only solids wide enough to hide something (bare branches do not).
static func flora_groups(volumes: Array, mode: String = "merge") -> Array:
	if mode == "pieces":
		return volumes.duplicate()
	var split := ZoneFlora.CROWN_FROM if mode == "trunk" else FLORA_SPLIT
	var out: Array = []
	var foot := PackedVector3Array()
	var crown := PackedVector3Array()
	var foot_scale := 1.0
	var crown_scale := 1.0
	for v in volumes:
		var pts: PackedVector3Array = v[0]
		var lowest := INF
		var flat := PackedVector2Array()
		for p in pts:
			lowest = minf(lowest, p.y)
			flat.append(Vector2(p.x, p.z))
		if lowest < split:
			if mode == "trunk":
				out.append(v)
			else:
				foot.append_array(pts)
				foot_scale = minf(foot_scale, v[1])
		elif min_width(convex_hull(flat)) >= SIGHT_MIN_WIDTH:
			crown.append_array(pts)
			crown_scale = minf(crown_scale, v[1])
	if not foot.is_empty():
		out.append([_unique(foot), foot_scale])
	if not crown.is_empty():
		var made: Array = [_unique(crown), crown_scale]
		if mode == "trunk":
			made.append("crown")
		out.append(made)
	return out


static func _unique(pts: PackedVector3Array) -> PackedVector3Array:
	var seen: Dictionary = {}
	var out := PackedVector3Array()
	for p in pts:
		if not seen.has(p):
			seen[p] = true
			out.append(p)
	return out


# One solid (its corners in world space) as a prism, if it is one. A solid
# built standable (LowPoly.standable) is a floor wherever it stands, a deck in
# the air as much as a step on the ground: it always stands in a body's way
# (from its underside up, so a body walks under a deck that clears its head)
# and its top is stood on. Every other solid that stands in a body's way is
# stood on too, flat at its highest corner, whatever its shape or size: a
# barrel, a wall, a boulder, a roof, a trunk (the user's call, 2026-12-11:
# the game is not after realism, and a body on a boulder stands level with
# its top). What a body walks under (a tree's crown, a lintel, a lantern)
# stands in nobody's way and is no floor; a tree's crown (`passed`) is that
# whatever it hangs over, a roof or the walk on a wall as much as the ground
# (the user: "that is something a player should pass through"). A door's shut
# leaf is all of it at once, a wall, a floor (a body on a half-height one) and out of sight's way,
# until it is opened: the two sides leave it out while it stands open.
static func _emit(floats: PackedFloat32Array, stats: Dictionary, source: String, pts: PackedVector3Array, sight_scale: float, terrain: TerrainMesh, floors: Floors, standable: bool = false, forced: int = 0, passed: bool = false) -> void:
	var base := INF
	var top := -INF
	var flat := PackedVector2Array()
	for p in pts:
		base = minf(base, p.y)
		top = maxf(top, p.y)
		flat.append(Vector2(snappedf(p.x, SNAP), snappedf(p.z, SNAP)))
	var hull := convex_hull(flat)
	if hull.size() < 3 or area(hull) < MIN_AREA:
		return
	var grounds := grounds_under(hull, terrain)
	var flags := forced
	if forced & ZoneObstacles.FLAG_DOOR:
		flags |= ZoneObstacles.FLAG_WALK | ZoneObstacles.FLAG_STAND | ZoneObstacles.FLAG_SIGHT
		stats["doors"] += 1
	elif standable:
		flags |= ZoneObstacles.FLAG_WALK | ZoneObstacles.FLAG_STAND
	elif not passed and is_wall(hull, base, top, grounds, floors):
		flags |= ZoneObstacles.FLAG_WALK | ZoneObstacles.FLAG_STAND
	if min_width(hull) >= SIGHT_MIN_WIDTH and top - maxf(base, lowest(grounds)) >= SIGHT_MIN_HEIGHT:
		flags |= ZoneObstacles.FLAG_SIGHT
	if flags == 0:
		return
	floats.append_array(ZoneObstacles.encode_prism(flags, snappedf(base, SNAP), snappedf(top, SNAP), snappedf(sight_scale, SNAP), hull))
	stats["count"] += 1
	if flags & ZoneObstacles.FLAG_WALK:
		stats["walk"] += 1
	if flags & ZoneObstacles.FLAG_SIGHT:
		stats["sight"] += 1
	if flags & ZoneObstacles.FLAG_STAND:
		stats["stand"] = int(stats.get("stand", 0)) + 1
	stats["sources"][source] = int(stats["sources"].get(source, 0)) + 1


# --- Floors under solids -------------------------------------------------

# The floors solids rest on, each [outline, top, bounding box], with a grid
# over them so a solid asks only the floors near it.
class Floors:
	const CELL := 4.0
	var list: Array = []
	var _cells: Dictionary = {}

	func add(hull: PackedVector2Array, top: float) -> void:
		var box := Rect2(hull[0], Vector2.ZERO)
		for c in hull:
			box = box.expand(c)
		var index := list.size()
		list.append([hull, top, box])
		for cx in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for cz in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _cells.has(key):
					_cells[key] = []
				(_cells[key] as Array).append(index)

	# The floors whose bounding box meets `box`, each once.
	func near(box: Rect2) -> Array:
		var seen := {}
		var out: Array = []
		for cx in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for cz in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
				for index in _cells.get(Vector2i(cx, cz), []):
					if not seen.has(index):
						seen[index] = true
						var f: Array = list[index]
						if (f[2] as Rect2).grow(0.001).intersects(box):
							out.append(f)
		return out


# Every top of the town's and the landmarks' pieces that other solids rest on:
# the solids built standable, and every solid that stands in a body's way
# (`_emit` stands a body on those too). A solid is judged from the floor it
# rests on, which can be another solid's top (a merlon on a wall, a crate on a
# crate), so they are found lowest first, again and again until no more are,
# exactly as `_emit` will judge each of them. Planted things are not floors to
# anything (nothing is set on a rock).
static func standable_floors(world: Node) -> Floors:
	var floors := Floors.new()
	var terrain := world.get_node_or_null("TerrainMesh") as TerrainMesh
	var pending: Array = []
	for node in ZoneDressing.all_in(world):
		var xf := node.global_transform
		for v in node.volumes():
			var base := INF
			var top := -INF
			var flat := PackedVector2Array()
			for p in xf * (v[0] as PackedVector3Array):
				base = minf(base, p.y)
				top = maxf(top, p.y)
				flat.append(Vector2(snappedf(p.x, SNAP), snappedf(p.z, SNAP)))
			var hull := convex_hull(flat)
			# Nothing rests on a door: it may stand open.
			if hull.size() < 3 or forced_flags(v) & ZoneObstacles.FLAG_DOOR:
				continue
			if v.size() > 2 and v[2]:
				floors.add(hull, snappedf(top, SNAP))
			elif terrain != null and area(hull) >= MIN_AREA:
				pending.append([hull, base, top, grounds_under(hull, terrain)])
	pending.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var found := true
	while found:
		found = false
		var left: Array = []
		for s in pending:
			if is_wall(s[0], s[1], s[2], s[3], floors):
				floors.add(s[0], snappedf(s[2], SNAP))
				found = true
			else:
				left.append(s)
		pending = left
	return floors


# The pieces built standable (LowPoly.standable: the decks, steps, tiers and
# daises made to be stood on), each as `built_key` of its top and middle as
# the file has them, for the checks that hold those to more than the rest
# (tools/check_standables.gd, tools/check_tor_climb.gd).
static func built_standable(world: Node) -> Dictionary:
	var out := {}
	for node in ZoneDressing.all_in(world):
		var xf := node.global_transform
		for v in node.volumes():
			if not (v.size() > 2 and v[2]):
				continue
			var top := -INF
			var flat := PackedVector2Array()
			for p in xf * (v[0] as PackedVector3Array):
				top = maxf(top, p.y)
				flat.append(Vector2(snappedf(p.x, SNAP), snappedf(p.z, SNAP)))
			var hull := convex_hull(flat)
			if hull.size() < 3 or area(hull) < MIN_AREA:
				continue
			var mid := Vector2.ZERO
			for c in hull:
				mid += c
			out[built_key(snappedf(top, SNAP), mid / hull.size())] = true
	return out


# The top to the millimetre the bake snaps it to: rounded to centimetres, a
# top snapped to a .xx5 read back from the file's 32-bit floats rounds the
# other way (63.525 is stored as 63.525001), and the piece no longer matched.
static func built_key(top: float, mid: Vector2) -> String:
	return "%.3f %.1f %.1f" % [top, mid.x, mid.y]


# The floor a solid with outline `hull`, underside `base` and top `top` rests
# on: the highest floor that lies at least WALK_MIN_HEIGHT under its top and
# meets it from above (the floor holds the solid's middle or one of its
# corners, the solid holds one of the floor's, or the two cross), or the ground at its middle
# when that is higher or there is none. A spire set on a dais rests on the
# dais, not on the hillside under it; a merlon rests on its wall, a crate on
# the crate under it, a roof on the thin walls round its room, and an arch's
# stone on the pier it is sunk into; the bottom half of a barrel does not rest
# on its own top half, nor a solid on its own top. Whether the solid then
# stands in a body's way is `stands_in_way`'s question: a lintel high over a
# step rests on the step and still does not.
static func floor_under(hull: PackedVector2Array, base: float, top: float, ground: float, floors: Floors) -> float:
	var mid := Vector2.ZERO
	var span := Rect2(hull[0], Vector2.ZERO)
	for c in hull:
		mid += c
		span = span.expand(c)
	mid /= hull.size()
	var best := ground
	var highest := top - WALK_MIN_HEIGHT
	for f in floors.near(span):
		var f_top: float = f[1]
		if f_top <= best or f_top > highest:
			continue
		var outline: PackedVector2Array = f[0]
		var box: Rect2 = f[2]
		if box.has_point(mid) and Geometry2D.is_point_in_polygon(mid, outline):
			best = f_top
			continue
		var under := false
		for c in hull:
			if box.has_point(c) and Geometry2D.is_point_in_polygon(c, outline):
				under = true
				break
		if not under:
			for c in outline:
				if span.has_point(c) and Geometry2D.is_point_in_polygon(c, hull):
					under = true
					break
		# Two outlines that cross with no corner of either in the other (a
		# leaning slab over its neighbour's shoulder).
		if not under and box.intersection(span).get_area() > CROSSING_AREA:
			for shared in Geometry2D.intersect_polygons(hull, outline):
				if area(shared) > CROSSING_AREA:
					under = true
					break
		if under:
			best = f_top
	return best


# The ground's height under a solid: at its middle, and for one wider than WIDE
# also all round its outline, since a great rock sunk in a hillside
# is buried at its middle and a cliff on its downhill side.
static func grounds_under(hull: PackedVector2Array, terrain: TerrainMesh) -> PackedFloat32Array:
	var mid := Vector2.ZERO
	var span := Rect2(hull[0], Vector2.ZERO)
	for c in hull:
		mid += c
		span = span.expand(c)
	mid /= hull.size()
	var points := PackedVector2Array([mid])
	if minf(span.size.x, span.size.y) > WIDE:
		for i in hull.size():
			var next := hull[(i + 1) % hull.size()]
			var steps := ceili(hull[i].distance_to(next) / WIDE_STEP)
			for s in steps:
				points.append(hull[i].lerp(next, float(s) / steps))
	var origin := terrain.global_position
	var out := PackedFloat32Array()
	for p in points:
		out.append(origin.y + terrain.height_at(p.x - origin.x, p.y - origin.z))
	return out


static func lowest(heights: PackedFloat32Array) -> float:
	var y := INF
	for h in heights:
		y = minf(y, h)
	return y


# Whether a solid stands in a body's way anywhere under it: `stands_in_way` from
# the floor it rests on, at each of the grounds under it.
static func is_wall(hull: PackedVector2Array, base: float, top: float, grounds: PackedFloat32Array, floors: Floors) -> bool:
	var rests_on := floor_under(hull, base, top, -INF, floors)
	for ground in grounds:
		if stands_in_way(base, top, maxf(ground, rests_on)):
			return true
	return false


# Whether a solid from `base` to `top` over the floor it rests on stands in a
# body's way: it comes down to within WALK_REACH of the floor and rises at
# least WALK_MIN_HEIGHT above it.
static func stands_in_way(base: float, top: float, floor_y: float) -> bool:
	return base < floor_y + WALK_REACH and top >= floor_y + WALK_MIN_HEIGHT


# --- Outlines ------------------------------------------------------------

# The convex outline of a set of points, counter-clockwise (x to the right,
# the second coordinate up), with no three corners in a line.
static func convex_hull(points: PackedVector2Array) -> PackedVector2Array:
	var pts := points.duplicate()
	pts.sort()
	var unique := PackedVector2Array()
	for p in pts:
		if unique.is_empty() or unique[unique.size() - 1] != p:
			unique.append(p)
	if unique.size() < 3:
		return unique
	var lower := PackedVector2Array()
	for p in unique:
		while lower.size() >= 2 and _turn(lower[lower.size() - 2], lower[lower.size() - 1], p) <= 0.0:
			lower.remove_at(lower.size() - 1)
		lower.append(p)
	var upper := PackedVector2Array()
	for k in range(unique.size() - 1, -1, -1):
		var p := unique[k]
		while upper.size() >= 2 and _turn(upper[upper.size() - 2], upper[upper.size() - 1], p) <= 0.0:
			upper.remove_at(upper.size() - 1)
		upper.append(p)
	lower.remove_at(lower.size() - 1)
	upper.remove_at(upper.size() - 1)
	lower.append_array(upper)
	return lower


# Twice the signed area of the triangle a, b, c: positive when c is to the
# left of the line from a to b. In doubles, so corners a millimetre apart on
# a line 100 m long still read as a line.
static func _turn(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (float(b.x) - float(a.x)) * (float(c.y) - float(a.y)) - (float(b.y) - float(a.y)) * (float(c.x) - float(a.x))


static func area(hull: PackedVector2Array) -> float:
	var twice := 0.0
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		twice += float(a.x) * float(b.y) - float(b.x) * float(a.y)
	return absf(twice) * 0.5


# How wide a convex outline is at its narrowest: the least, over its edges, of
# how far its furthest corner stands from that edge's line.
static func min_width(hull: PackedVector2Array) -> float:
	if hull.size() < 3:
		return 0.0
	var narrowest := INF
	for i in hull.size():
		var a := hull[i]
		var e := hull[(i + 1) % hull.size()] - a
		var length := e.length()
		if length <= 0.0:
			continue
		var normal := Vector2(e.y, -e.x) / length
		var widest := 0.0
		for c in hull:
			widest = maxf(widest, absf((c - a).dot(normal)))
		narrowest = minf(narrowest, widest)
	return narrowest
