@tool
class_name ZoneLayout
extends RefCounted

# Where things are in the starting zone, apart from the heights
# (data/valley/ground.f32): the outline, the roads, the waters, the places and
# the shore. The valley itself (since 2026-12-22, designed from scratch by the
# art agent: docs/design/valley.md) comes from data/valley_layout.gd, which
# tools/import_valley.py writes; what kind of ground lies where is
# scripts/zone/zone_ground.gd's, and what stands in it is
# scenes/zone/valley.tscn's. Coordinates are map points, Vector2(east, north)
# in metres; to_world() says where a map point is in the world.
#
# Nothing here collides or reaches the server by itself: the server's camps
# are in its zone_camps.toml, and the author's report fails when a place has
# drifted away from the camp it is home to.

const ZONE_SIZE := 4000.0

# --- The map and the world -----------------------------------------------------

# North is the world's -Z and east its +X (the compass, decided 2026-11-14).
# Godot is right-handed, so this is the one way round that puts east on the
# right of a body facing north, as on the map; until then the zone stood the
# other way round, a mirror image of its map. Every map point and map facing
# reaches the world through these, so the map stays the authoring frame
# (tools/check_compass.gd holds the result).

# The world position of a map point, `height` metres up.
static func to_world(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x, height, -p.y)


# The world (x, z) of a map point: what TerrainMesh.height_at() and the
# server's files take.
static func to_world_xz(p: Vector2) -> Vector2:
	return Vector2(p.x, -p.y)


# The map point of a world position.
static func to_map(v: Vector3) -> Vector2:
	return Vector2(v.x, -v.z)


# The map point of a world (x, z).
static func to_map_xz(q: Vector2) -> Vector2:
	return Vector2(q.x, -q.y)


# The world's turn for a map facing. A map yaw turns a thing's front (-z) to
# the map direction (-sin yaw, -cos yaw), as the authoring code reckons it; the
# world yaw that faces the same way on the ground is PI - yaw.
static func yaw_to_world(yaw: float) -> float:
	return PI - yaw


# --- Coldrun ------------------------------------------------------------------

# Coldrun, the harbour town under the Anvil on the Sundered Bay: built in
# Blender (tools/blender/build_coldrun.py, which writes the models and the
# manifest scripts/zone/zone_town.gd draws them from). These are its places on
# the map, LOCKSTEP by hand with build_coldrun.py's numbers (the manifest
# repeats them; tools/check_town_lockstep.gd compares).
# Where a new character arrives: the market, at the market's level. LOCKSTEP
# with the server's world::STARTER_SPAWN (tools/check_constant_lockstep.gd).
const COLDRUN_ARRIVAL := Vector2(-822, -739)
const COLDRUN_ARRIVAL_LEVEL := 8.0
const COLDRUN_CHARTER_GATE := Vector2(-735, -676)
const COLDRUN_SHORE_GATE := Vector2(-905, -782)
const COLDRUN_WATER_GATE := Vector2(-735, -782)
# The walls, the quay, the mole, the stilts and the basin: nothing is scattered
# or stood by hand here (ZoneFlora, the terrain author's rock report).
const COLDRUN_GROUND := Rect2(-925, -900, 215, 265)


# Whether a map point is in Coldrun's ground (see COLDRUN_GROUND).
static func in_coldrun(p: Vector2) -> bool:
	return COLDRUN_GROUND.has_point(p)

# --- The edge ------------------------------------------------------------------

# The walkable world: one valley the mountains close round. The points are the
# corners of its edge, rounded by basin_outline(). Everything outside is
# mountain: tools/author_terrain.gd raises it, and no scenery is scattered
# there. Scenery reads inside().
const BASINS := [
	{"name": "the valley", "points": [
		Vector2(1290, 790), Vector2(1430, 740), Vector2(1580, 575),
		Vector2(1850, 400), Vector2(1890, 0), Vector2(1865, -420), Vector2(1740, -580),
		# The east arm, the road's way out at its end.
		Vector2(1810, -700), Vector2(1900, -830), Vector2(1900, -975),
		Vector2(1660, -1010), Vector2(1420, -900), Vector2(1220, -940),
		Vector2(900, -960), Vector2(600, -1080), Vector2(530, -1300), Vector2(570, -1600), Vector2(410, -1800),
		# The southern vale, its way out at its foot.
		Vector2(80, -1870), Vector2(-300, -1800), Vector2(-420, -1560), Vector2(-360, -1250), Vector2(-520, -1020),
		# The shore of the Sundered Bay.
		Vector2(-800, -830), Vector2(-1120, -740), Vector2(-1500, -770), Vector2(-1780, -610),
		Vector2(-1900, -280), Vector2(-1900, 260), Vector2(-1770, 580),
		Vector2(-1500, 740), Vector2(-1290, 790),
		# The northern half, past the waist.
		Vector2(-1290, 1010), Vector2(-1330, 1200), Vector2(-1180, 1400), Vector2(-900, 1500), Vector2(-600, 1520),
		Vector2(-330, 1520), Vector2(-170, 1600),
		# The north arm, where the ice dam stood.
		Vector2(-140, 1890), Vector2(140, 1890),
		Vector2(165, 1600), Vector2(330, 1500), Vector2(700, 1470), Vector2(1000, 1450),
		Vector2(1220, 1330), Vector2(1330, 1180), Vector2(1290, 1010), Vector2(1290, 790)]},
]
# Where the roads leave the zone, each against the mountains at the end of an
# arm (ten metres in from the edge, where the face begins): ways to zones that
# do not exist yet, shut for now.
const NORTH_DOOR := Vector2(0, 1880)
const EAST_DOOR := Vector2(1890, -902)
const SOUTH_DOOR := Vector2(98, -1838)

# --- Roads ---------------------------------------------------------------------

# The valley's roads (ValleyLayout.ROADS): from Coldrun's gates to the three
# ways out, the Walk of Names up to the portal and the Shepherd's Loop. Their
# lines are already curves.
const ROADS := ValleyLayout.ROADS

# --- Ground colours (the paint texture) -------------------------------------------

const COLOR_ROAD := Color(0.56, 0.47, 0.34)
const COLOR_COBBLE := Color(0.52, 0.50, 0.47)
const COLOR_FOREST_FLOOR := Color(0.10, 0.17, 0.09)
const COLOR_DRY_GRASS := Color(0.50, 0.48, 0.28)
const COLOR_BONE_DUST := Color(0.60, 0.56, 0.46)
const COLOR_CAMP_DIRT := Color(0.44, 0.37, 0.27)
const COLOR_SICK_GROUND := Color(0.26, 0.26, 0.15)
const COLOR_PLATEAU_STONE := Color(0.45, 0.43, 0.41)
# The mountains outside the edge: bare rock from the foot up.
const COLOR_MOUNTAIN_ROCK := Color(0.40, 0.39, 0.37)
# The Sundered Bay's beach: dry sand, and the sand the water darkens at its edge.
const COLOR_SAND := Color(0.74, 0.66, 0.48)
const COLOR_WET_SAND := Color(0.50, 0.44, 0.32)

# Broad patches of coloured ground. "rect" (Rect2) or "center" + "radius";
# "feather" is how far the edge fades over, "strength" the patch's opacity,
# "mottle" how much noise breaks it up (0 none, 1 a lot).
const GROUND_PATCHES := [
	# Coldrun's paving, seen from further off than its own paved surface is drawn.
	{"name": "Coldrun", "rect": Rect2(-905, -811, 170, 161), "color": COLOR_COBBLE,
		"feather": 3.0, "strength": 0.92, "mottle": 0.3},
]

# --- Places ------------------------------------------------------------------------

# Every named place (ValleyLayout.PLACES): "at" its middle, "radius" how far it
# reaches, "home_of" the creatures that live there ("" for none) and "spawns"
# where the server stands them (its zone_camps.toml, whose `desc` lines begin
# with the place's name; the author's report measures the two against each
# other).
const PLACES := ValleyLayout.PLACES


# A place's middle by name, or INF.
static func place_at(place_name: String) -> Vector2:
	for place: Dictionary in PLACES:
		if place["name"] == place_name:
			return place["at"]
	return Vector2.INF


# What the sea left on the Sundered Bay's beach (docs/design/coast_and_ocean.md,
# slice 4), every piece on dry sand above the waterline (zone_landmarks.gd
# builds them; none stands in the water, where a top would be stood on by a
# swimmer). The wreck itself is a ready-made asset. Upturned boats, [where, map
# facing]; driftwood along the line the tide leaves, [where, map facing,
# length in metres].
const BEACH_BOATS := [
	[Vector2(-1095, -723), 1.75], [Vector2(-1450, -720), 2.4], [Vector2(-1575, -706), 1.2]]
const DRIFTWOOD := [
	[Vector2(-1664.2, -660.7), 1.9, 3.4], [Vector2(-1608.4, -680.8), 2.2, 2.2],
	[Vector2(-1541.4, -735.4), 1.4, 4.1], [Vector2(-1490.3, -744.1), 1.7, 2.6],
	[Vector2(-1419.1, -739.9), 1.3, 3.0], [Vector2(-1368.2, -738.4), 2.0, 2.0],
	[Vector2(-1250.6, -735.6), 1.5, 4.4], [Vector2(-1184.8, -715.9), 1.8, 2.4],
	[Vector2(-1141.1, -721.4), 1.2, 3.2], [Vector2(-1041.6, -734.6), 2.1, 2.8],
	[Vector2(-995.3, -745.4), 1.6, 3.6], [Vector2(-939.8, -769.4), 1.9, 2.3]]
# Bridges (scripts/zone/zone_bridges.gd; docs/design/bridges.md), each where it
# crosses its river.
# Each bridge runs along `toward` (a map direction) through its point. Its deck
# stands `crown_over` metres over the river's surface there, level for
# `crown_half` metres either side of the point, and comes down to the ground in
# even steps to its `ends` (metres along `toward`, the first behind the point),
# never more than a step at a time. A "stone" bridge stands on `arches` (spans
# [from, to] along `toward`; the masonry between two arches is a pier, and a
# pier carries a refuge, a bay off the deck with a cutwater under it, out to
# either side). A "covered" bridge carries a roofed timber `span` [from, to]
# on stone `piers` (their middles), with stone approaches on either side.
const BRIDGES := []

# --- Flora --------------------------------------------------------------------------

# Scatter regions. "rect" or "center" + "radius"; "per_hectare" is the number
# of things per 10,000 square metres; "kinds" weights what grows (the names are
# zone_flora.gd's). A region's "clumping" (0 to 1) thins it by noise, so a wood
# has glades and a plain has stands.
const SCATTER := [
	# (What each kind of ground grows is ZoneGround.KINDS.) Now and then a fallen
	# traveller lies beside a road.
	{"name": "the roadside dead", "per_km": 3.0, "offset": Vector2(1.0, 9.0),
		"kinds": {"skeleton": 1.0}},
]

# Grass (scripts/zone/zone_grass.gd): how many tufts grow on a square metre of
# open ground; what each kind of ground keeps of that is ZoneGround.KINDS'
# business. It grows only where the flora may (none on
# the roads, the town or the mountains) and on no ground steeper
# than the flora's. (0.6 until 2026-11-30, when the user asked for far less;
# the tufts left are a sixth of those there before, in the same places.)
#
# Since the painted undergrowth (2026-12-19) it grows in drifts with open turf
# between: GRASS_PER_M2 is a drift's middle, GRASS_DRIFT the share of open
# ground that has any (by a noise GRASS_DRIFT_WAVE metres a wave), so the
# meadow as a whole keeps about a quarter of a tuft a square metre.
const GRASS_PER_M2 := 1.2
const GRASS_DRIFT := 0.42
const GRASS_DRIFT_WAVE := 34.0

# Nothing is scattered this close to where a home's creatures stand (they want to
# be seen) or to a road's edge. A ready-made asset keeps its own ground clear
# (ZoneAssets.clearing); EXTRA_CLEARINGS are the rest.
const HOME_CLEARING := 15.0
const ROAD_MARGIN := 3.0
const EXTRA_CLEARINGS := [
	# Coldrun's outliers: the shipyard, the sawmill, the keep on the Anvil.
	[Vector2(-952, -800), 32.0], [Vector2(-646, -793), 24.0], [Vector2(-830, -520), 26.0],
]

# --- Water ------------------------------------------------------------------------

# Still water: "center" (a map point), "level" (the height of its surface) and
# "radius" (about where its shore is). The ground file holds its bed; the terrain
# author's report fails when it is open at its edge; scripts/zone/zone_water.gd
# lays the surface over every
# grid cell near it that has ground below the level, and nothing grows under
# it. The server holds the same waters (data/waters.toml, held in step by
# tools/check_water_lockstep.gd) and carries every swimmer by them.
const WATERS := ValleyLayout.LAKES
# A water's surface is looked for this far past its radius (the outline wobbles
# and the blend beyond the shore can dip under the level). The server's
# `water::WATER_REACH`.
const WATER_REACH := 1.9
# How far under the surface a floating body's feet ride: water shallower than
# this is waded, deeper is swum. The server's `water::FLOAT_DRAFT`.
const FLOAT_DRAFT := 1.3


# Rivers (docs/design/rivers_and_currents.md): water along a line whose surface
# falls from its source to the still water it ends in, and whose current
# carries a swimmer down it: the width, and for each point of the line from the source down a map point, the
# level of the surface there and the current mid-stream in metres a second.
# The server holds the same rivers (data/waters.toml, held in step by
# tools/check_water_lockstep.gd).
const RIVERS := ValleyLayout.RIVERS
# A river's water is looked for this many half widths from its line: past its
# banks by more than a grid cell's diagonal, so the edge of its reach lies in
# triangles of bank alone. The server's `water::RIVER_REACH`.
const RIVER_REACH := 2.25

# Seas (docs/design/coast_and_ocean.md): still water over an outline (a polygon
# of map points) instead of a circle, its outline closing past the plate's
# edge, so the sea is open there and nowhere else. "level" is its surface;
# "open_sea" an outline inside which a swimmer is fatigued, the far water before
# the plate's hold. The outline is the [[sea]]'s "bay" (the ground the author
# shapes as beach and sea bed) grown 45 m outward into the land and the
# mountains, so every place inside the outline and outside the bay has ground
# at or above the level, and the water never ends in mid-air at a cliff's foot. The terrain author shapes the coast and the bed from
# data/terrain_features.toml's [[sea]] of the same name; zone_water.gd lays the
# surface and the horizon. The server holds the same seas (data/waters.toml,
# held in step by tools/check_water_lockstep.gd).
#
# The Sundered Bay fills the zone's south-west corner, where the mountains
# stood: its beach along the basin's southern edge from the headland by the war
# camp's vale (east) to the barrow hills' foot (west), the mountains coming down
# to the water as headlands on both sides, open to the plate's south edge and
# its west edge south of the western headland.
const SEAS := [
	{"name": "the Sundered Bay", "level": 0.0,
		"outline": [
			Vector2(-472, -969), Vector2(-695, -790), Vector2(-722, -764), Vector2(-770, -749), Vector2(-1116, -654), Vector2(-1324, -673), Vector2(-1490, -684),
			Vector2(-1709, -563), Vector2(-1804, -746), Vector2(-1835, -995), Vector2(-1855, -1246), Vector2(-1874, -1488),
			Vector2(-1910, -1559), Vector2(-2245, -1611), Vector2(-2245, -2245), Vector2(-652, -2245), Vector2(-675, -1900),
			Vector2(-655, -1602), Vector2(-645, -1304), Vector2(-618, -1121)],
		"open_sea": [
			Vector2(-2200, -1550), Vector2(-1020, -1550), Vector2(-1020, -1750), Vector2(-600, -1750),
			Vector2(-600, -2200), Vector2(-2200, -2200)]},
]


# The level of the water standing over a map point whose ground is `ground`,
# or -INF where the point is dry. Within a river's reach the river decides (its
# mouth shares the level of the water it runs into, and a lake's wide reach
# never claims the channel running into it); the server's `Waters::level_over`.
static func water_level_over(p: Vector2, ground: float) -> float:
	return water_level_in(WATERS, RIVERS, p, ground)


# The same question asked of any waters and rivers, written as WATERS and
# RIVERS are (the zone's own are the questions the game asks;
# tools/check_vehicle_step.gd asks these of a fixture's, so the vehicle step
# is checked through the game's own water).
static func water_level_in(waters: Array, rivers: Array, p: Vector2, ground: float) -> float:
	var at := river_over_in(rivers, p, ground)
	if not at.is_empty():
		return float(at["level"])
	for water in waters:
		if ground < float(water["level"]) and p.distance_to(water["center"]) <= float(water["radius"]) * WATER_REACH:
			return water["level"]
	for sea in SEAS:
		if ground < float(sea["level"]) and in_polygon(sea["outline"], p):
			return sea["level"]
	return -INF


# The sea of that name in SEAS, or an empty Dictionary.
static func sea_named(sea_name: String) -> Dictionary:
	for sea in SEAS:
		if sea["name"] == sea_name:
			return sea
	return {}


# The sea whose outline holds a map point (wet or not), or an empty Dictionary.
static func sea_at(p: Vector2) -> Dictionary:
	for sea in SEAS:
		if in_polygon(sea["outline"], p):
			return sea
	return {}


# Whether a map point is on a sea's shore or in it: inside a sea's outline, wet
# or dry. The outline reaches 45 m past the bay over the beach and the dunes, so
# this is the sand: nothing is planted here (zone_flora.gd, zone_grass.gd) and
# the terrain author paints it.
static func on_shore(p: Vector2) -> bool:
	for sea in SEAS:
		var box := _outline_box(sea)
		if box.has_point(p) and in_polygon(sea["outline"], p):
			return true
	return false


# A sea outline's bounding box, kept once per outline: the shore test runs for
# every tuft of grass near the camera, and most are nowhere near the sea.
static var _boxes: Dictionary = {}


static func _outline_box(sea: Dictionary) -> Rect2:
	var key: String = sea["name"]
	if not _boxes.has(key):
		var pts: Array = sea["outline"]
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		_boxes[key] = box.grow(0.01)
	return _boxes[key]


# Whether a map point is in a sea's open water: inside a sea's outline and its
# open-sea outline (wet or not). The server's `Waters::in_open_sea`.
static func in_open_sea(p: Vector2) -> bool:
	for sea in SEAS:
		if in_polygon(sea["outline"], p) and in_polygon(sea["open_sea"], p):
			return true
	return false


# Whether a point is inside a polygon (even-odd: a ray to +x crosses its edges
# an odd number of times), exactly as the server's `inside_polygon` reads it,
# so the two sides agree on every point of a sea's edge. A point that is not a
# number is outside.
static func in_polygon(poly: Array, p: Vector2) -> bool:
	var inside_now := false
	var n := poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		if (a.y > p.y) != (b.y > p.y):
			var cross := a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x)
			if p.x < cross:
				inside_now = not inside_now
	return inside_now


# Whether a map point is within a river's reach, wet or not: there the river,
# not a lake, decides the water.
static func in_river_reach(p: Vector2) -> bool:
	for river in RIVERS:
		if not river_at(river, p).is_empty():
			return true
	return false


# Where a map point lies against a river's line: the level and the current
# mid-stream at the nearest point of the line, the way the line runs there (a
# unit map vector, source to mouth), how steeply the surface falls there
# (metres down for each metre along; where the nearest point is a point of the
# line, the wedge outside a bend, as steeply as the steeper of the stretches
# that meet there, so a bend in a rapid is part of the rapid), how far the point
# is from the line, and half the river's width. Empty past its reach. The
# server's `River::at`.
static func river_at(river: Dictionary, p: Vector2) -> Dictionary:
	var half := float(river["width"]) * 0.5
	var points: Array = river["points"]
	var best := {}
	var best_i := -1
	var best_t := 0.0
	for i in points.size() - 1:
		var a: Dictionary = points[i]
		var b: Dictionary = points[i + 1]
		var pa: Vector2 = a["at"]
		var ab: Vector2 = (b["at"] as Vector2) - pa
		var t := clampf((p - pa).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var off := p.distance_to(pa + ab * t)
		if off <= half * RIVER_REACH and (best.is_empty() or off < float(best["off"])):
			best = {
				"level": lerpf(float(a["level"]), float(b["level"]), t),
				"speed": lerpf(float(a["speed"]), float(b["speed"]), t),
				"along": ab.normalized(),
				"grade": _grade_of(points, i),
				"off": off,
				"half": half,
			}
			best_i = i
			best_t = t
	# At a point of the line the stretch on its other side meets it too (none
	# past the source or the mouth).
	if not best.is_empty():
		var other := -1
		if best_t <= 0.0:
			other = best_i - 1
		elif best_t >= 1.0 and best_i + 2 < points.size():
			other = best_i + 1
		if other >= 0:
			best["grade"] = maxf(float(best["grade"]), _grade_of(points, other))
	return best


# How steeply stretch `i` of a river's points (point `i` to point `i + 1`)
# falls, metres down for each metre along. The server's `River::grade_of`.
static func _grade_of(points: Array, i: int) -> float:
	var a: Dictionary = points[i]
	var b: Dictionary = points[i + 1]
	return (float(a["level"]) - float(b["level"])) / ((b["at"] as Vector2) - (a["at"] as Vector2)).length()


# The river over a map point whose ground is `ground`: the nearest within reach
# whose level stands over the ground; empty where there is none.
static func river_over(p: Vector2, ground: float) -> Dictionary:
	return river_over_in(RIVERS, p, ground)


static func river_over_in(rivers: Array, p: Vector2, ground: float) -> Dictionary:
	var best := {}
	for river in rivers:
		var at := river_at(river, p)
		if not at.is_empty() and ground < float(at["level"]) \
				and (best.is_empty() or float(at["off"]) < float(best["off"])):
			best = at
	return best


# The current over a map point whose ground is `ground`, a map vector in metres
# a second: a river's speed mid-stream down its line, falling away to nothing
# at its banks; nothing in still water or on dry ground. Only a swimmer is
# carried by it. Past its mouth the line's last stretch carries a swimmer the
# rest of its reach, out into the still water. The server's
# `Waters::current_at`.
static func current_over(p: Vector2, ground: float) -> Vector2:
	return current_in(RIVERS, p, ground)


static func current_in(rivers: Array, p: Vector2, ground: float) -> Vector2:
	var at := river_over_in(rivers, p, ground)
	if at.is_empty() or float(at["off"]) >= float(at["half"]):
		return Vector2.ZERO
	var push := float(at["speed"]) * (1.0 - pow(float(at["off"]) / float(at["half"]), 2.0))
	return (at["along"] as Vector2) * push


# How steeply the water's surface falls over a map point whose ground is
# `ground`: a river's fall along its line, metres down for each metre; nothing
# in still water or on dry ground. What holds a boat at the head of a rapid
# (scripts/vehicle_step.gd). The server's `Waters::grade_at`.
static func water_grade_over(p: Vector2, ground: float) -> float:
	return water_grade_in(RIVERS, p, ground)


static func water_grade_in(rivers: Array, p: Vector2, ground: float) -> float:
	var at := river_over_in(rivers, p, ground)
	return float(at["grade"]) if not at.is_empty() else 0.0


# The height a floating body's feet ride at over a map point whose ground is
# `ground` (the server's `Waters::float_height`): the water's level less
# FLOAT_DRAFT where the water is deeper than that, -INF where it is waded or
# dry.
static func float_height_over(p: Vector2, ground: float) -> float:
	var level := water_level_over(p, ground)
	if level == -INF:
		return -INF
	var floating := level - FLOAT_DRAFT
	return floating if ground < floating else -INF


# --- Things to read -------------------------------------------------------------

# The notice board in Coldrun's market and a signpost wherever a road parts from
# another: each is drawn by zone_town.gd and made readable by zone_readables.gd
# (a right-click opens its text, a dialogue tree in
# data/dialogue_definitions.gd under the same name). "at" is a map point, "yaw"
# the way its face looks (a map yaw), "size" the box a click lands on (wide,
# tall, deep), "label" how high its name floats. A signpost's boards point along
# its road, towards the map point "toward"; "model" is the post drawn and "turn"
# how it is turned so the right picture points that way (ZoneProps.signpost).
const NOTICE_BOARD := Vector2(-831, -745)
# A signpost's click box. Its boards reach 1.2 m from the post (ZoneProps.signpost)
# and each post is turned its own way, so the box is square and covers a board
# at any turn.
const SIGNPOST_BOX := Vector3(2.6, 2.7, 2.6)
const READABLES := [
	{"name": "Notice Board", "at": NOTICE_BOARD, "yaw": 0.0, "size": Vector3(2.7, 2.65, 0.8), "label": 2.9},
	{"name": "Charter Road Signpost", "at": Vector2(-716, -668), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-623, -663), "model": "signpost_town", "turn": PI},
	{"name": "Wool Fork Signpost", "at": Vector2(-262, -716), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-184, -839), "model": "signpost_weathered", "turn": PI * 0.5},
	{"name": "Shepherd's Loop Signpost", "at": Vector2(-566, -478), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-620, -450), "model": "signpost_wild", "turn": 0.0},
	{"name": "Walk of Names Signpost", "at": Vector2(358, 732), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(405, 780), "model": "signpost_wild", "turn": PI * 0.5},
]

# How many times a basin's corners are cut into a curve.
const BASIN_ROUNDING := 3

static var _outlines: Array[PackedVector2Array] = []


# A basin's edge as a closed polygon: its corners rounded (Chaikin's corner
# cutting, its two ends kept, so a side along a straight foot stays straight).
static func basin_outline(basin: Dictionary) -> PackedVector2Array:
	return _cut_corners(PackedVector2Array(basin["points"]), BASIN_ROUNDING)


# Every basin's edge, rounded once and kept.
static func basin_outlines() -> Array[PackedVector2Array]:
	if _outlines.is_empty():
		for basin in BASINS:
			_outlines.append(basin_outline(basin))
	return _outlines


# Whether a point is on the walkable side of the edge.
static func inside(p: Vector2) -> bool:
	for outline in basin_outlines():
		if Geometry2D.is_point_in_polygon(p, outline):
			return true
	return false


# Whether a point and everything within `margin` of it is inside (tested at the
# point and eight points round it, which is enough for scenery).
static func well_inside(p: Vector2, margin: float) -> bool:
	if not inside(p):
		return false
	for i in 8:
		if not inside(p + Vector2.from_angle(i * TAU / 8.0) * margin):
			return false
	return true


static func _cut_corners(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	for pass_no in passes:
		var next := PackedVector2Array()
		next.append(pts[0])
		for i in pts.size() - 1:
			next.append(pts[i].lerp(pts[i + 1], 0.25))
			next.append(pts[i].lerp(pts[i + 1], 0.75))
		next.append(pts[pts.size() - 1])
		pts = next
	return pts


# A road's line (its corners rounded once: the design's points are close enough
# together that this only takes the last kink out of it).
static func road_points(road: Dictionary) -> PackedVector2Array:
	return _cut_corners(PackedVector2Array(road["points"]), 1)


# The distance from a point to the nearest road's centre line, less that road's
# half width: negative on a road.
static func road_clearance(p: Vector2, curves: Array) -> float:
	var best := INF
	for c in curves:
		var pts: PackedVector2Array = c["points"]
		var half: float = c["half_width"]
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var len2 := ab.length_squared()
			var t := 0.0 if len2 == 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t) - half)
	return best


# Every road as {points, half_width}, rounded once: what road_clearance wants.
static func road_curves() -> Array:
	var out: Array = []
	for road in ROADS:
		out.append({"points": road_points(road), "half_width": float(road["width"]) * 0.5})
	return out
