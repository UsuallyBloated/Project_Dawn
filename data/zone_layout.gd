@tool
class_name ZoneLayout
extends RefCounted

# Where things are in the starting zone, apart from the heights
# (data/terrain_features.toml): the roads, the farms, the woods, the stony and
# bony ground, and the sites the set pieces stand on. One home for the map,
# read by three things: tools/author_terrain.gd paints the ground texture from
# it, scripts/zone/zone_flora.gd scatters trees and stones from it, and
# scripts/zone/zone_town.gd and zone_landmarks.gd build the town and the camps'
# dressing on it. Coordinates are map points, Vector2(east, north) in metres,
# from the composition sketches (docs/design/starting_area_comp_sketches.html);
# to_world() says where a map point is in the world.
#
# All of it is scenery: nothing here collides or reaches the server. The
# server's camps are in its zone_camps.toml; the author's report fails when a
# SITES entry has drifted away from the camp it dresses.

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


# The Old Watch: the crossroads at the origin, where the first settlers camped
# round the Coalition's old square tower, and where the town stood until it
# moved down to the harbour (2026-12-17, docs/design/harbour_town_plan.md).
# The four roads still meet there. Its palisade is a ring this far from the
# middle on each road (TOWN_HALF), and its ground stands at TOWN_LEVEL.
const TOWN_HALF := 50.0
# How high the crossroads' ground stands (sea level is 0): it is built on a low
# rise so the Coldrun can run past it lower down (data/terrain_features.toml
# `town_level`, which the terrain author holds equal to this). LOCKSTEP with the
# server's `world::TOWN_LEVEL` (tools/check_constant_lockstep.gd).
const TOWN_LEVEL := 10.0
# Where the four roads meet: each is painted from here out past the palisade.
const SQUARE_EDGE := 10.0
# Each road keeps to its line this far out before it bends.
const GATE_RUNOUT := TOWN_HALF + 14.0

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

# The walkable world: two basins the mountains close round, joined only by the
# pass through the Greywood ridge. Each basin's points are the corners of its
# edge, rounded by basin_outline(); its first and last points are the two sides
# of the pass's mouth, so each closes along the ridge's foot. Everything outside
# both (and off the ridge itself) is mountain: tools/author_terrain.gd raises
# it, and no scenery is scattered there. Scenery reads inside().
const BASINS := [
	{"name": "the town's basin", "points": [
		Vector2(30, 790), Vector2(1180, 790), Vector2(1290, 790), Vector2(1430, 740), Vector2(1580, 575),
		# The Wraith Gate plateau, its east side under the mountains.
		Vector2(1850, 400), Vector2(1890, 0), Vector2(1865, -420), Vector2(1740, -580),
		# The east arm, the road's door at its end.
		Vector2(1810, -700), Vector2(1900, -830), Vector2(1900, -975),
		Vector2(1660, -1010), Vector2(1420, -900), Vector2(1220, -940),
		# The mountains between the east arm and the war camp's vale.
		Vector2(900, -960), Vector2(600, -1080), Vector2(530, -1300), Vector2(570, -1600), Vector2(410, -1800),
		# The war camp's vale, the south door at its foot.
		Vector2(80, -1870), Vector2(-300, -1800), Vector2(-420, -1560), Vector2(-360, -1250), Vector2(-520, -1020),
		Vector2(-800, -830), Vector2(-1120, -740), Vector2(-1500, -770), Vector2(-1780, -610),
		# The barrow hills, running up into the range.
		Vector2(-1900, -280), Vector2(-1900, 260), Vector2(-1770, 580),
		Vector2(-1500, 740), Vector2(-1290, 790), Vector2(-1180, 790), Vector2(-30, 790)]},
	{"name": "the Greywood", "points": [
		Vector2(-30, 1010), Vector2(-1180, 1010), Vector2(-1290, 1010),
		Vector2(-1330, 1200), Vector2(-1180, 1400), Vector2(-900, 1500), Vector2(-600, 1520),
		Vector2(-330, 1520), Vector2(-170, 1600),
		# The north arm, the road's door at its end.
		Vector2(-140, 1890), Vector2(140, 1890),
		Vector2(165, 1600), Vector2(330, 1500), Vector2(700, 1470), Vector2(1000, 1450),
		Vector2(1220, 1330), Vector2(1330, 1180),
		Vector2(1290, 1010), Vector2(1180, 1010), Vector2(30, 1010)]},
]
# Where the roads leave the zone, each against the mountains at the end of an
# arm (ten metres in from the edge, where the face begins): ways to zones that
# do not exist yet, shut for now.
const NORTH_DOOR := Vector2(0, 1880)
const EAST_DOOR := Vector2(1890, -902)
const SOUTH_DOOR := Vector2(98, -1838)
# Where the barrow track stops: a shoulder of the western hills with the
# Sunken Barrow's pit below it and the Ossuary on the crest above.
const OVERLOOK := Vector2(-1370, 250)

# --- Roads ---------------------------------------------------------------------

# Each road's points are its corners; road_points() rounds them into a curve.
# A road passes its camps at a distance (where a traveller sees them from it)
# and never runs into one; the author's report measures each against the camps.
const ROADS := [
	{"name": "the east road", "width": 7.0, "points": [
		# Past the raiders' wagon wreck, south of the Spider Copse, then along
		# under the Wraith Gate cliff and round the plateau's ramp to the door.
		Vector2(SQUARE_EDGE, 0), Vector2(TOWN_HALF, 0), Vector2(GATE_RUNOUT, 0), Vector2(280, 10), Vector2(470, -30), Vector2(680, -150), Vector2(900, -290),
		Vector2(1120, -300), Vector2(1300, -400), Vector2(1390, -640), Vector2(1620, -760), EAST_DOOR]},
	{"name": "the north road", "width": 6.0, "points": [
		# East of Bat Hollow, over the Tarnrun by the Tarn Bridge, through the pass (it is 60 m
		# wide) along its east side above the Coldrun's gorge, then east round
		# the Broken Crypt's bowl and up the arm to the door.
		Vector2(0, SQUARE_EDGE), Vector2(0, TOWN_HALF), Vector2(0, GATE_RUNOUT), Vector2(70, 250), Vector2(100, 430), Vector2(50, 610), Vector2(PASS_ROAD_X, 730), Vector2(PASS_ROAD_X, 770),
		Vector2(PASS_ROAD_X, 1030), Vector2(40, 1046), Vector2(150, 1070), Vector2(265, 1160), Vector2(305, 1260),
		Vector2(245, 1420), Vector2(100, 1540), Vector2(0, 1660), NORTH_DOOR]},
	{"name": "the barrow track", "width": 4.0, "points": [
		# Out by the farm lane, north of the bone fields, up the hills to the overlook.
		Vector2(-SQUARE_EDGE, 0), Vector2(-TOWN_HALF, 0), Vector2(-GATE_RUNOUT, 0), Vector2(-170, -38), Vector2(-260, -50), Vector2(-450, -34), Vector2(-640, 60), Vector2(-800, 200),
		Vector2(-960, 290), Vector2(-1130, 330), Vector2(-1270, 300), OVERLOOK]},
	{"name": "the south road", "width": 5.0, "points": [
		# By the mill, west of Rotfang's rocks, then round the foot of the war
		# camp's shelf (the gnolls look down on it) to the door.
		Vector2(0, -SQUARE_EDGE), Vector2(0, -TOWN_HALF), Vector2(0, -GATE_RUNOUT), Vector2(-30, -250), Vector2(40, -400), Vector2(-70, -560), Vector2(-170, -740),
		Vector2(-170, -880), Vector2(-40, -1050), Vector2(150, -1180), Vector2(310, -1320), Vector2(370, -1500),
		Vector2(310, -1650), Vector2(190, -1740), Vector2(115, -1800), SOUTH_DOOR]},
	{"name": "the harbour road", "width": 6.0, "points": [
		# Off the barrow track past the Barrow Bridge, down the long slope
		# south-west between the boar thicket and the Mere Outflow, to Coldrun's
		# Charter Gate.
		Vector2(-170, -38), Vector2(-195, -125), Vector2(-250, -220), Vector2(-320, -350), Vector2(-405, -470),
		Vector2(-500, -560), Vector2(-600, -625), Vector2(-680, -662), Vector2(-718, -676), COLDRUN_CHARTER_GATE]},
	{"name": "the shore track", "width": 3.5, "points": [
		COLDRUN_SHORE_GATE, Vector2(-918, -782), Vector2(-935, -788), Vector2(-948, -796)]},
	{"name": "the mill track", "width": 3.5, "points": [
		COLDRUN_WATER_GATE, Vector2(-722, -782), Vector2(-690, -778), Vector2(-662, -785)]},
]

# --- Ground colours (the paint texture) -------------------------------------------

const COLOR_ROAD := Color(0.56, 0.47, 0.34)
const COLOR_TOWN_GROUND := Color(0.55, 0.49, 0.39)
const COLOR_COBBLE := Color(0.52, 0.50, 0.47)
const COLOR_FIELD_GOLD := Color(0.66, 0.57, 0.28)
const COLOR_FIELD_GREEN := Color(0.40, 0.49, 0.20)
const COLOR_FURROW := Color(0.38, 0.29, 0.19)
const COLOR_FOREST_FLOOR := Color(0.10, 0.17, 0.09)
const COLOR_DRY_GRASS := Color(0.50, 0.48, 0.28)
const COLOR_BONE_DUST := Color(0.60, 0.56, 0.46)
const COLOR_CAMP_DIRT := Color(0.44, 0.37, 0.27)
const COLOR_SICK_GROUND := Color(0.34, 0.39, 0.20)
const COLOR_BARROW_EARTH := Color(0.27, 0.25, 0.21)
const COLOR_PLATEAU_STONE := Color(0.45, 0.43, 0.41)
# The mountains outside the edge: bare rock from the foot up.
const COLOR_MOUNTAIN_ROCK := Color(0.40, 0.39, 0.37)
# The Sundered Bay's beach: dry sand, and the sand the water darkens at its edge.
const COLOR_SAND := Color(0.74, 0.66, 0.48)
const COLOR_WET_SAND := Color(0.50, 0.44, 0.32)

# The farm strips west of the walls: Rect2(x, z, width, depth), furrows along x.
const FIELDS := [
	{"rect": Rect2(-400, 6, 90, 60), "color": COLOR_FIELD_GOLD},
	{"rect": Rect2(-330, -120, 90, 60), "color": COLOR_FIELD_GREEN},
	{"rect": Rect2(-260, 12, 90, 60), "color": COLOR_FIELD_GREEN},
	{"rect": Rect2(-420, -190, 90, 60), "color": COLOR_FIELD_GOLD},
	{"rect": Rect2(-300, -210, 90, 60), "color": COLOR_FIELD_GOLD},
]

# Broad patches of coloured ground. "rect" (Rect2) or "center" + "radius";
# "feather" is how far the edge fades over, "strength" the patch's opacity,
# "mottle" how much noise breaks it up (0 none, 1 a lot).
const GROUND_PATCHES := [
	{"name": "the Greywood", "rect": Rect2(-1960, 950, 3920, 1010), "color": COLOR_FOREST_FLOOR,
		"feather": 60.0, "strength": 0.96, "mottle": 0.25},
	{"name": "the wood's edge", "rect": Rect2(-1300, 640, 2600, 150), "color": COLOR_FOREST_FLOOR,
		"feather": 70.0, "strength": 0.45, "mottle": 0.8},
	{"name": "the Spider Copse", "center": Vector2(1150, 40), "radius": 230.0, "color": COLOR_FOREST_FLOOR,
		"feather": 80.0, "strength": 0.85, "mottle": 0.4},
	{"name": "the Boar Thicket", "center": Vector2(-420, -340), "radius": 170.0, "color": COLOR_FOREST_FLOOR,
		"feather": 90.0, "strength": 0.5, "mottle": 0.7},
	{"name": "the Gnoll Flats", "rect": Rect2(360, -280, 680, 640), "color": COLOR_DRY_GRASS,
		"feather": 140.0, "strength": 0.8, "mottle": 0.5},
	{"name": "the southern steppe", "rect": Rect2(-700, -1900, 1500, 900), "color": COLOR_DRY_GRASS,
		"feather": 200.0, "strength": 0.6, "mottle": 0.6},
	{"name": "the bone fields", "rect": Rect2(-1220, -250, 380, 440), "color": COLOR_BONE_DUST,
		"feather": 90.0, "strength": 0.75, "mottle": 0.6},
	{"name": "the barrow's pit", "center": Vector2(-1480, -60), "radius": 210.0, "color": COLOR_BARROW_EARTH,
		"feather": 70.0, "strength": 0.85, "mottle": 0.3},
	{"name": "the festering mound", "center": Vector2(640, -620), "radius": 120.0, "color": COLOR_SICK_GROUND,
		"feather": 60.0, "strength": 0.85, "mottle": 0.4},
	{"name": "the plateau", "rect": Rect2(1450, -450, 480, 800), "color": COLOR_PLATEAU_STONE,
		"feather": 30.0, "strength": 0.7, "mottle": 0.5},
	{"name": "the Old Watch", "center": Vector2(0, 0), "radius": 44.0, "color": COLOR_TOWN_GROUND,
		"feather": 16.0, "strength": 0.85, "mottle": 0.3},
	{"name": "the Old Watch's yard", "center": Vector2(0, 0), "radius": 12.0, "color": COLOR_COBBLE,
		"feather": 3.0, "strength": 0.7, "mottle": 0.6},
	# Coldrun's paving, seen from further off than its own paved surface is drawn.
	{"name": "Coldrun", "rect": Rect2(-905, -811, 170, 161), "color": COLOR_COBBLE,
		"feather": 3.0, "strength": 0.92, "mottle": 0.3},
]

# --- Sites -------------------------------------------------------------------------

# Where each set piece stands. The camps' names are the first words of the
# server camps' `desc` lines in zone_camps.toml; the author's report measures
# each against its camp's spawns.
const SITES := {
	"Bonepile": Vector2(-1000, -700),
	"Wolf Run": Vector2(-700, -430),
	"Rat Warrens": Vector2(-615, -730),
	"Shallow Graves": Vector2(-560, -470),
	"Gnoll Raider Camp": Vector2(560, 70),
	"Boar Thicket": Vector2(-420, -340),
	"Bat Hollow": Vector2(-130, 540),
	"Sable's roost": Vector2(-180, 640),
	"Bandit Outpost": Vector2(-600, 640),
	"Rotfang's Den": Vector2(60, -800),
	"Festering Mound": Vector2(640, -620),
	"Spider Copse": Vector2(1120, 60),
	"The Crawler's burrow": Vector2(1210, -10),
	"The Broken Crypt": Vector2(20, 1250),
	"Gnoll War Camp": Vector2(20, -1500),
	"Greth's tent": Vector2(40, -1620),
	"The Sunken Barrow": Vector2(-1480, -60),
	"The Undying": Vector2(-1560, -60),
	"Ossuary": Vector2(-1740, 90),
	"Wraith Gate": Vector2(1570, -40),
}

# The worn ground under a camp: [radius, colour]. Wildlife camps have none.
const SITE_GROUND := {
	"Bonepile": [34.0, COLOR_BONE_DUST],
	"Rat Warrens": [30.0, COLOR_CAMP_DIRT],
	"Shallow Graves": [44.0, COLOR_BARROW_EARTH],
	"Gnoll Raider Camp": [40.0, COLOR_CAMP_DIRT],
	"Bandit Outpost": [40.0, COLOR_CAMP_DIRT],
	"Rotfang's Den": [26.0, COLOR_CAMP_DIRT],
	"The Broken Crypt": [70.0, COLOR_PLATEAU_STONE],
	"Gnoll War Camp": [80.0, COLOR_CAMP_DIRT],
	"Greth's tent": [34.0, COLOR_CAMP_DIRT],
	"Ossuary": [70.0, COLOR_BONE_DUST],
	"Wraith Gate": [60.0, COLOR_BARROW_EARTH],
}

# Set pieces that are no camp.
const MILL := Vector2(60, -420)
# The arch stands at the cliff's lip (the cliff is the plateau's west edge, x = 1450),
# so it is seen from the flats below, as the composition sketch has it.
const WRAITH_GATE_ARCH := Vector2(1506, -40)
const BARROW_MOUTH := Vector2(-1612, -60)
const OSSUARY_RUIN := Vector2(-1765, 105)
const BROKEN_CRYPT := Vector2(20, 1262)
const WAGON_WRECK := Vector2(470, -30)

# What the sea left on the Sundered Bay's beach (docs/design/coast_and_ocean.md,
# slice 4), every piece on dry sand above the waterline (zone_landmarks.gd
# builds them; none stands in the water, where a top would be stood on by a
# swimmer). A wreck on its side, its map facing; upturned boats, [where, map
# facing]; driftwood along the line the tide leaves, [where, map facing,
# length in metres].
const BEACH_WRECK := Vector2(-1302, -729)
const BEACH_WRECK_YAW := 0.35
const BEACH_BOATS := [
	[Vector2(-1095, -723), 1.75], [Vector2(-1450, -720), 2.4], [Vector2(-1575, -706), 1.2]]
const DRIFTWOOD := [
	[Vector2(-1664.2, -660.7), 1.9, 3.4], [Vector2(-1608.4, -680.8), 2.2, 2.2],
	[Vector2(-1541.4, -735.4), 1.4, 4.1], [Vector2(-1490.3, -744.1), 1.7, 2.6],
	[Vector2(-1419.1, -739.9), 1.3, 3.0], [Vector2(-1368.2, -738.4), 2.0, 2.0],
	[Vector2(-1250.6, -735.6), 1.5, 4.4], [Vector2(-1184.8, -715.9), 1.8, 2.4],
	[Vector2(-1141.1, -721.4), 1.2, 3.2], [Vector2(-1041.6, -734.6), 2.1, 2.8],
	[Vector2(-995.3, -745.4), 1.6, 3.6], [Vector2(-939.8, -769.4), 1.9, 2.3]]
# Standing on scenery (docs/design/standing_on_scenery.md): two stepped tors
# in the open fields near the town, climbed by a jump, a step and a jump (a
# lookout each: the Shepherd's Tor by the Sheepstones, the Old Men's Tor in
# the western fields).
const LOOKOUT_TORS := [Vector2(226, 292), Vector2(-414, 228)]
# The Great Tor: the lookout tors' stacked stone at a giant's scale, a climb
# of more than a hundred metres in the flats south-east of the town, between
# the Festering Mound and the east road (a prototype for a zone of such rock).
const GREAT_TOR := Vector2(1000, -580)
# Bridges (scripts/zone/zone_bridges.gd), each where it crosses its river (map
# points): the north road over the Tarnrun, a packhorse bridge over the
# Eastrun's lower reach, and the barrow track over the Lower Coldrun.
const TARN_BRIDGE := Vector2(85, 340)
const EASTRUN_BRIDGE := Vector2(1260, 693)
const BARROW_BRIDGE := Vector2(-125, -21)
# Each bridge runs along `toward` (a map direction) through its point. Its deck
# stands `crown_over` metres over the river's surface there, level for
# `crown_half` metres either side of the point, and comes down to the ground in
# even steps to its `ends` (metres along `toward`, the first behind the point),
# never more than a step at a time. A "stone" bridge stands on `arches` (spans
# [from, to] along `toward`; the masonry between two arches is a pier, and a
# pier carries a refuge, a bay off the deck with a cutwater under it, out to
# either side). A "covered" bridge carries a roofed timber `span` [from, to]
# on stone `piers` (their middles), with stone approaches on either side.
const BRIDGES := [
	{"name": "the Tarn Bridge", "kind": "stone", "at": TARN_BRIDGE, "toward": Vector2(30, 180), "width": 7.0,
		"crown_over": 3.0, "crown_half": 9.0, "ends": [-24.0, 28.0],
		"arches": [[-17.0, -12.0], [-9.0, 9.0], [12.0, 17.0]]},
	{"name": "the Eastrun Bridge", "kind": "stone", "at": EASTRUN_BRIDGE, "toward": Vector2(0, 1), "width": 4.5,
		"crown_over": 4.5, "crown_half": 2.5, "ends": [-20.0, 20.0], "arches": [[-11.5, 13.5]]},
	{"name": "the Barrow Bridge", "kind": "covered", "at": BARROW_BRIDGE, "toward": Vector2(-106, -38), "width": 5.0,
		"crown_over": 2.2, "crown_half": 40.0, "ends": [-20.0, 16.0], "span": [-13.0, 7.0], "piers": [-7.0, -1.0]},
]
const GREAT_TOR_CLEARING := 200.0
# The pass through the ridge: its floor's half width and where it runs (east of
# its middle, and north of the town at its two mouths, map values like all here).
const PASS_X := 0.0
const PASS_HALF_WIDTH := 30.0
# The north road's line through the pass: its east side, since the Coldrun's
# gorge takes the west (the pass's dressing stands either side of the road).
const PASS_ROAD_X := 15.0
const PASS_SOUTH := 790.0
const PASS_NORTH := 1010.0

# --- Flora --------------------------------------------------------------------------

# Scatter regions. "rect" or "center" + "radius"; "per_hectare" is the number
# of things per 10,000 square metres; "kinds" weights what grows (the names are
# zone_flora.gd's). A region's "clumping" (0 to 1) thins it by noise, so a wood
# has glades and a plain has stands.
const SCATTER := [
	{"name": "the Greywood", "rect": Rect2(-1920, 965, 3840, 955), "per_hectare": 105.0, "clumping": 0.3,
		"kinds": {"pine": 6.0, "tall_pine": 2.5, "dead_tree": 0.3, "bush": 0.6, "boulder": 0.2}},
	{"name": "the wood's edge", "rect": Rect2(-1300, 640, 2600, 140), "per_hectare": 10.0, "clumping": 0.7,
		"kinds": {"pine": 3.0, "broadleaf": 2.0, "bush": 2.0}},
	{"name": "the Spider Copse", "center": Vector2(1150, 40), "radius": 215.0, "per_hectare": 48.0, "clumping": 0.2,
		"kinds": {"dark_tree": 6.0, "dead_tree": 1.0, "bush": 1.0}},
	{"name": "the Boar Thicket", "center": Vector2(-420, -340), "radius": 155.0, "per_hectare": 70.0, "clumping": 0.5,
		"kinds": {"bush": 7.0, "broadleaf": 1.6, "boulder": 0.3}},
	{"name": "the Gnoll Flats", "rect": Rect2(380, -260, 640, 600), "per_hectare": 13.0, "clumping": 0.6,
		"kinds": {"boulder": 5.0, "scrub": 5.0, "dead_tree": 0.25}},
	{"name": "the bone fields", "rect": Rect2(-1200, -230, 340, 400), "per_hectare": 20.0, "clumping": 0.4,
		"kinds": {"bones": 6.0, "dead_tree": 1.2, "boulder": 0.8}},
	{"name": "the western hills", "center": Vector2(-1550, 0), "radius": 660.0, "per_hectare": 5.0, "clumping": 0.7,
		"kinds": {"boulder": 4.0, "pine": 1.0, "scrub": 2.0, "dead_tree": 0.5}},
	{"name": "the plateau", "rect": Rect2(1470, -430, 440, 760), "per_hectare": 5.0, "clumping": 0.5,
		"kinds": {"boulder": 4.0, "dead_tree": 1.0}},
	{"name": "the southern steppe", "rect": Rect2(-700, -1900, 1500, 900), "per_hectare": 5.0, "clumping": 0.7,
		"kinds": {"scrub": 5.0, "boulder": 2.0, "broadleaf": 0.4}},
	{"name": "the plain", "rect": Rect2(-1920, -1920, 3840, 2880), "per_hectare": 2.4, "clumping": 0.75,
		"kinds": {"broadleaf": 3.0, "bush": 4.0, "boulder": 1.2, "pine": 0.4}},
	# The dead: a few among the bone fields' piles, thick round the undead camps
	# (the camps' own clearings keep their middles bare), and now and then one
	# beside a road. Each region throws its own dice, so none of this moves a
	# tree above.
	{"name": "the bone fields' dead", "rect": Rect2(-1200, -230, 340, 400), "per_hectare": 3.0, "clumping": 0.4,
		"kinds": {"skeleton": 1.0}},
	{"name": "the Bonepile's dead", "center": Vector2(-220, 120), "radius": 75.0, "per_hectare": 14.0,
		"kinds": {"skeleton": 4.0, "bones": 1.0}},
	{"name": "the Sunken Barrow's dead", "center": Vector2(-1480, -60), "radius": 130.0, "per_hectare": 9.0, "clumping": 0.2,
		"kinds": {"skeleton": 4.0, "bones": 1.0}},
	{"name": "the Broken Crypt's dead", "center": Vector2(20, 1250), "radius": 125.0, "per_hectare": 9.0, "clumping": 0.2,
		"kinds": {"skeleton": 4.0, "bones": 1.0}},
	{"name": "the Ossuary's dead", "center": Vector2(-1740, 90), "radius": 130.0, "per_hectare": 9.0, "clumping": 0.2,
		"kinds": {"skeleton": 4.0, "bones": 1.0}},
	{"name": "the roadside dead", "per_km": 3.0, "offset": Vector2(1.0, 9.0),
		"kinds": {"skeleton": 1.0}},
]

# Grass (scripts/zone/zone_grass.gd): how many tufts grow on a square metre of
# open ground, and what each ground patch (GROUND_PATCHES, by name) keeps of
# that: [the share, 0 to 1, and whether it is dry (straw-coloured)]. A patch's
# share fades in over its feather. It grows only where the flora may (none on
# the roads, the fields, the town or the mountains) and on no ground steeper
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
const GRASS_PATCHES := {
	"the Greywood": [0.2, false],
	"the wood's edge": [0.6, false],
	"the Spider Copse": [0.15, false],
	"the Boar Thicket": [0.6, false],
	"the Gnoll Flats": [0.5, true],
	"the southern steppe": [0.7, true],
	"the bone fields": [0.25, true],
	"the barrow's pit": [0.15, false],
	"the festering mound": [0.0, false],
	"the plateau": [0.3, true],
}

# Nothing is scattered this close to a site's middle (the mobs want to be seen)
# or to a road's edge. A site with a set piece wider than that names its own
# clearing in SITE_CLEARINGS; EXTRA_CLEARINGS are the set pieces that are no camp.
const SITE_CLEARING := 26.0
const ROAD_MARGIN := 3.0
const SITE_CLEARINGS := {
	"The Broken Crypt": 60.0,
	"Gnoll War Camp": 78.0,
	"Greth's tent": 30.0,
	"Gnoll Raider Camp": 40.0,
	"Bandit Outpost": 44.0,
	"Ossuary": 60.0,
	"Wraith Gate": 46.0,
	"Shallow Graves": 46.0,
	"The Sunken Barrow": 60.0,
	"Spider Copse": 12.0,
	"The Crawler's burrow": 14.0,
	"Boar Thicket": 8.0,
}
const EXTRA_CLEARINGS := [
	[MILL, 22.0], [WRAITH_GATE_ARCH, 40.0], [BARROW_MOUTH, 30.0], [OSSUARY_RUIN, 50.0],
	[WAGON_WRECK, 10.0], [EAST_DOOR, 26.0], [NORTH_DOOR, 22.0], [SOUTH_DOOR, 22.0], [OVERLOOK, 16.0],
	[EASTRUN_BRIDGE, 26.0], [TARN_BRIDGE, 32.0], [BARROW_BRIDGE, 26.0],
	[LOOKOUT_TORS[0], 24.0], [LOOKOUT_TORS[1], 24.0],
	[GREAT_TOR, GREAT_TOR_CLEARING],
	# Coldrun's outliers: the shipyard, the sawmill, the keep on the Anvil.
	[Vector2(-952, -800), 32.0], [Vector2(-646, -793), 24.0], [Vector2(-830, -520), 26.0],
]
# Nor in the Old Watch's yard and the open ground round its palisade.
const TOWN_CLEARING := 80.0

# --- Large rocks -------------------------------------------------------------------

# Crags stood by hand (scripts/zone/zone_flora.gd stands them; the models are
# tools/blender/gen_rocks.py's crag variants: 1 a tooth 9 m high at scale 1,
# 2 a spire of 14 m, 3 a slab 15 m long and 5 high, 4 a wall 15 m long and 7
# high, 5 a block of 4.5 m, 6 a leaning tooth of 10 m). "at" is a map point,
# "yaw" a map turn in degrees, "scale" its size, "sink" extra metres into the
# ground (on a slope, so its low side is not left in the air). Each is one
# solid on both sides: it stops a body, blocks a spell and a mob's sight, and
# is never stood on; nothing is scattered inside its footprint. The rows along
# a cliff's foot were suggested by tools/suggest_cliff_rocks.gd, and the
# terrain author's report fails on one that stands on a road, in a camp, in
# the town or in swimming water.
const ROCKS := [
	# The foot of the Long Scar, west to east: where the cliff fades at its
	# ends the crags carry the wall on.
	{"at": Vector2(650, 548), "variant": 5, "yaw": 20.0, "scale": 1.5},
	{"at": Vector2(676, 558), "variant": 1, "yaw": 75.0, "scale": 1.2},
	{"at": Vector2(706, 554), "variant": 3, "yaw": 100.0, "scale": 1.4},
	{"at": Vector2(772, 529), "variant": 1, "yaw": 200.0, "scale": 1.5},
	{"at": Vector2(803, 534), "variant": 5, "yaw": 310.0, "scale": 1.2},
	{"at": Vector2(851, 555), "variant": 2, "yaw": 40.0, "scale": 1.4},
	{"at": Vector2(962, 533), "variant": 6, "yaw": 150.0, "scale": 1.5},
	{"at": Vector2(1012, 539), "variant": 4, "yaw": 95.0, "scale": 1.4},
	{"at": Vector2(1044, 564), "variant": 3, "yaw": 260.0, "scale": 1.3},
	{"at": Vector2(1078, 570), "variant": 5, "yaw": 130.0, "scale": 1.6},
	# On the Scar's lip.
	{"at": Vector2(905, 580), "variant": 4, "yaw": 80.0, "scale": 0.9, "sink": 1.0},
	{"at": Vector2(742, 600), "variant": 6, "yaw": 290.0, "scale": 0.8, "sink": 1.0},
	# By Scar Tarn's south shore.
	{"at": Vector2(850, 396), "variant": 5, "yaw": 60.0, "scale": 1.3},
	{"at": Vector2(940, 402), "variant": 2, "yaw": 215.0, "scale": 1.1},
	{"at": Vector2(952, 410), "variant": 1, "yaw": 15.0, "scale": 0.8},
	# The Meadow Tor: crags standing together west of the tarn, the tallest
	# about 17 m.
	{"at": Vector2(720, 450), "variant": 6, "yaw": 0.0, "scale": 1.7},
	{"at": Vector2(737, 459), "variant": 1, "yaw": 140.0, "scale": 1.4},
	{"at": Vector2(706, 464), "variant": 5, "yaw": 250.0, "scale": 1.5},
	{"at": Vector2(729, 434), "variant": 3, "yaw": 30.0, "scale": 1.2},
	{"at": Vector2(700, 440), "variant": 4, "yaw": 200.0, "scale": 1.0},
	# Round Watch Rock's foot (its causeway, to the north-east, is left clear),
	# and a broken tower on its rim.
	{"at": Vector2(560, 320), "variant": 1, "yaw": 300.0, "scale": 1.4},
	{"at": Vector2(596, 286), "variant": 3, "yaw": 185.0, "scale": 1.4},
	{"at": Vector2(642, 310), "variant": 5, "yaw": 90.0, "scale": 1.5},
	{"at": Vector2(568, 366), "variant": 4, "yaw": 320.0, "scale": 1.2},
	{"at": Vector2(584, 322), "variant": 6, "yaw": 110.0, "scale": 0.7, "sink": 0.5},

	# --- The rest of the zone (2026-12-01) ---

	# The foot and the lip of the Giant's Steps, the lower.
	{"at": Vector2(-1112, 546), "variant": 6, "yaw": 110.0, "scale": 1.2},
	{"at": Vector2(-1082, 525), "variant": 2, "yaw": 210.0, "scale": 1.0},
	{"at": Vector2(-1048, 534), "variant": 1, "yaw": 75.0, "scale": 0.9, "sink": 1.0},
	{"at": Vector2(-1032, 496), "variant": 1, "yaw": 245.0, "scale": 1.5},
	{"at": Vector2(-988, 470), "variant": 2, "yaw": 60.0, "scale": 1.2},
	{"at": Vector2(-964, 448), "variant": 6, "yaw": 330.0, "scale": 1.2},
	{"at": Vector2(-931, 457), "variant": 6, "yaw": 260.0, "scale": 0.8, "sink": 1.0},
	# The foot and the lip of the Giant's Steps, the upper.
	{"at": Vector2(-1097, 639), "variant": 3, "yaw": 200.0, "scale": 1.4},
	{"at": Vector2(-1051, 614), "variant": 1, "yaw": 180.0, "scale": 1.3},
	{"at": Vector2(-1016, 623), "variant": 4, "yaw": 235.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(-1022, 595), "variant": 1, "yaw": 65.0, "scale": 1.1},
	{"at": Vector2(-983, 578), "variant": 4, "yaw": 220.0, "scale": 1.5},
	{"at": Vector2(-943, 547), "variant": 1, "yaw": 110.0, "scale": 1.5},
	{"at": Vector2(-913, 557), "variant": 1, "yaw": 355.0, "scale": 0.8, "sink": 1.0},
	{"at": Vector2(-895, 517), "variant": 3, "yaw": 210.0, "scale": 1.0},
	# Round the foot of the Anvil (its causeway, to the south-west, is left clear).
	{"at": Vector2(-793, -469), "variant": 4, "yaw": 195.0, "scale": 1.2},
	{"at": Vector2(-777, -518), "variant": 5, "yaw": 315.0, "scale": 1.2},
	{"at": Vector2(-788, -567), "variant": 3, "yaw": 325.0, "scale": 1.4},
	{"at": Vector2(-893, -531), "variant": 5, "yaw": 200.0, "scale": 1.5},
	{"at": Vector2(-872, -485), "variant": 5, "yaw": 235.0, "scale": 1.2},
	# The foot and the lip of the Barrow Scar.
	{"at": Vector2(-1197, -606), "variant": 6, "yaw": 135.0, "scale": 1.3},
	{"at": Vector2(-1186, -562), "variant": 4, "yaw": 85.0, "scale": 1.2},
	{"at": Vector2(-1209, -541), "variant": 3, "yaw": 95.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(-1187, -519), "variant": 6, "yaw": 105.0, "scale": 1.5},
	{"at": Vector2(-1176, -489), "variant": 6, "yaw": 185.0, "scale": 1.5},
	{"at": Vector2(-1175, -428), "variant": 5, "yaw": 125.0, "scale": 1.2},
	{"at": Vector2(-1199, -410), "variant": 2, "yaw": 355.0, "scale": 0.9, "sink": 1.0},
	{"at": Vector2(-1166, -370), "variant": 6, "yaw": 110.0, "scale": 1.2},
	# The foot and the lip of the Sour Shelf.
	{"at": Vector2(666, -847), "variant": 4, "yaw": 10.0, "scale": 1.2},
	{"at": Vector2(636, -847), "variant": 6, "yaw": 235.0, "scale": 1.2},
	{"at": Vector2(622, -873), "variant": 6, "yaw": 175.0, "scale": 0.8, "sink": 1.0},
	{"at": Vector2(589, -847), "variant": 6, "yaw": 95.0, "scale": 1.4},
	{"at": Vector2(535, -856), "variant": 2, "yaw": 65.0, "scale": 1.3},
	{"at": Vector2(491, -857), "variant": 1, "yaw": 245.0, "scale": 1.2},
	{"at": Vector2(469, -884), "variant": 6, "yaw": 85.0, "scale": 0.8, "sink": 1.0},
	{"at": Vector2(455, -857), "variant": 1, "yaw": 225.0, "scale": 1.4},
	{"at": Vector2(422, -867), "variant": 4, "yaw": 5.0, "scale": 1.4},
	# The foot and the lip of the Greywood Stair.
	{"at": Vector2(-1039, 1226), "variant": 2, "yaw": 65.0, "scale": 1.0},
	{"at": Vector2(-995, 1237), "variant": 3, "yaw": 165.0, "scale": 1.6},
	{"at": Vector2(-980, 1266), "variant": 4, "yaw": 165.0, "scale": 0.9, "sink": 1.0},
	{"at": Vector2(-935, 1247), "variant": 6, "yaw": 300.0, "scale": 1.4},
	{"at": Vector2(-890, 1264), "variant": 1, "yaw": 45.0, "scale": 1.2},
	{"at": Vector2(-847, 1277), "variant": 3, "yaw": 175.0, "scale": 1.5},
	{"at": Vector2(-834, 1306), "variant": 1, "yaw": 175.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(-810, 1286), "variant": 4, "yaw": 160.0, "scale": 1.2},
	{"at": Vector2(-768, 1287), "variant": 1, "yaw": 290.0, "scale": 1.6},
	# Round the foot of the Crow's Stack (its causeway, to the north, is left clear).
	{"at": Vector2(853, 1276), "variant": 3, "yaw": 245.0, "scale": 1.1},
	{"at": Vector2(828, 1238), "variant": 4, "yaw": 305.0, "scale": 1.2},
	{"at": Vector2(777, 1228), "variant": 5, "yaw": 305.0, "scale": 1.4},
	{"at": Vector2(756, 1259), "variant": 5, "yaw": 25.0, "scale": 1.1},
	{"at": Vector2(759, 1308), "variant": 4, "yaw": 145.0, "scale": 1.5},

	# The foot of the Wraith Gate cliff, north to south (clusters of tall crags,
	# two to three times life, standing out from the face by their own width),
	# and a few on its lip: the wall is 60 m of flat facets without them.
	{"at": Vector2(1441, 335), "variant": 6, "yaw": 120.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1442, 280), "variant": 6, "yaw": 25.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1445, 269), "variant": 2, "yaw": 260.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(1446, 222), "variant": 2, "yaw": 70.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(1436, 208), "variant": 4, "yaw": 200.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(1443, 176), "variant": 1, "yaw": 110.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(1443, 164), "variant": 6, "yaw": 145.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1441, 122), "variant": 1, "yaw": 290.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1441, 73), "variant": 6, "yaw": 330.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(1439, 26), "variant": 4, "yaw": 195.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1442, -21), "variant": 5, "yaw": 275.0, "scale": 2.1, "sink": 1.5},
	{"at": Vector2(1441, -79), "variant": 5, "yaw": 305.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(1437, -92), "variant": 4, "yaw": 185.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(1442, -105), "variant": 6, "yaw": 40.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1443, -129), "variant": 1, "yaw": 90.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(1442, -139), "variant": 6, "yaw": 60.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1442, -180), "variant": 1, "yaw": 230.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1445, -223), "variant": 2, "yaw": 255.0, "scale": 2.7, "sink": 0.5},
	{"at": Vector2(1442, -267), "variant": 1, "yaw": 145.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1438, -277), "variant": 4, "yaw": 155.0, "scale": 2.4, "sink": 2.0},
	{"at": Vector2(1442, -309), "variant": 6, "yaw": 95.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1444, -361), "variant": 2, "yaw": 275.0, "scale": 2.9, "sink": 1.0},
	{"at": Vector2(1441, -371), "variant": 6, "yaw": 305.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1441, -390), "variant": 1, "yaw": 135.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(1445, -414), "variant": 2, "yaw": 325.0, "scale": 2.4, "sink": 0.5},
	{"at": Vector2(1445, -425), "variant": 2, "yaw": 40.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(1461, 207), "variant": 3, "yaw": 265.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(1461, 25), "variant": 6, "yaw": 115.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(1461, -141), "variant": 1, "yaw": 345.0, "scale": 0.7, "sink": 1.0},
	{"at": Vector2(1461, -357), "variant": 3, "yaw": 285.0, "scale": 0.8, "sink": 1.0},

	# The Greywood ridge. Either side of the pass's south mouth (the pass's
	# floor, 30 m either side of the road, is left clear).
	{"at": Vector2(68, 787), "variant": 5, "yaw": 85.0, "scale": 1.2},
	{"at": Vector2(118, 787), "variant": 3, "yaw": 190.0, "scale": 1.6},
	{"at": Vector2(158, 787), "variant": 5, "yaw": 60.0, "scale": 1.1},
	{"at": Vector2(-153, 787), "variant": 2, "yaw": 85.0, "scale": 1.4},
	{"at": Vector2(-113, 787), "variant": 4, "yaw": 185.0, "scale": 1.2},
	{"at": Vector2(-63, 787), "variant": 6, "yaw": 25.0, "scale": 1.5},
	# Either side of the pass's north mouth.
	{"at": Vector2(158, 1013), "variant": 6, "yaw": 355.0, "scale": 1.2},
	{"at": Vector2(108, 1013), "variant": 5, "yaw": 25.0, "scale": 1.5},
	{"at": Vector2(64, 1013), "variant": 6, "yaw": 120.0, "scale": 1.1},
	{"at": Vector2(-75, 1013), "variant": 6, "yaw": 310.0, "scale": 1.5},
	{"at": Vector2(-114, 1013), "variant": 3, "yaw": 335.0, "scale": 1.5},
	{"at": Vector2(-157, 1013), "variant": 5, "yaw": 255.0, "scale": 1.6},
	# Falls of rock along the ridge's south foot, west to east.
	{"at": Vector2(-930, 787), "variant": 3, "yaw": 160.0, "scale": 1.2},
	{"at": Vector2(-892, 787), "variant": 6, "yaw": 280.0, "scale": 1.4},
	{"at": Vector2(-479, 787), "variant": 3, "yaw": 190.0, "scale": 1.0},
	{"at": Vector2(-451, 787), "variant": 1, "yaw": 5.0, "scale": 1.1},
	{"at": Vector2(-411, 787), "variant": 2, "yaw": 335.0, "scale": 1.4},
	{"at": Vector2(409, 787), "variant": 3, "yaw": 160.0, "scale": 1.3},
	{"at": Vector2(450, 787), "variant": 4, "yaw": 155.0, "scale": 1.5},
	{"at": Vector2(490, 787), "variant": 5, "yaw": 50.0, "scale": 1.4},
	{"at": Vector2(883, 787), "variant": 4, "yaw": 175.0, "scale": 1.2},
	{"at": Vector2(925, 787), "variant": 5, "yaw": 290.0, "scale": 1.2},
	{"at": Vector2(959, 787), "variant": 2, "yaw": 235.0, "scale": 1.4},
	# And along its north foot, in the wood.
	{"at": Vector2(686, 1013), "variant": 1, "yaw": 215.0, "scale": 1.4},
	{"at": Vector2(642, 1013), "variant": 4, "yaw": 20.0, "scale": 1.1},
	{"at": Vector2(609, 1013), "variant": 6, "yaw": 70.0, "scale": 1.4},
	{"at": Vector2(-516, 1013), "variant": 2, "yaw": 265.0, "scale": 1.4},
	{"at": Vector2(-549, 1013), "variant": 6, "yaw": 75.0, "scale": 1.2},
	{"at": Vector2(-587, 1013), "variant": 2, "yaw": 295.0, "scale": 1.4},

	# --- Tors and standing stones in the open country ---

	# Near the town, where there are no cliffs (a fall from 16 m kills a level
	# 1): the Sheepstones north-east of the walls, the Boar Stones at the
	# thicket's edge, and the Old Men, three spires in the western fields.
	{"at": Vector2(255, 315), "variant": 1, "yaw": 40.0, "scale": 1.3},
	{"at": Vector2(268, 306), "variant": 5, "yaw": 130.0, "scale": 1.1},
	{"at": Vector2(246, 327), "variant": 6, "yaw": 250.0, "scale": 1.0},
	{"at": Vector2(262, 330), "variant": 3, "yaw": 80.0, "scale": 0.9},
	{"at": Vector2(-255, -430), "variant": 6, "yaw": 300.0, "scale": 1.3},
	{"at": Vector2(-268, -442), "variant": 1, "yaw": 100.0, "scale": 1.0},
	{"at": Vector2(-243, -446), "variant": 4, "yaw": 25.0, "scale": 1.1},
	{"at": Vector2(-440, 250), "variant": 2, "yaw": 0.0, "scale": 1.3},
	{"at": Vector2(-452, 262), "variant": 2, "yaw": 140.0, "scale": 1.0},
	{"at": Vector2(-431, 266), "variant": 6, "yaw": 215.0, "scale": 1.1},
	{"at": Vector2(-446, 240), "variant": 5, "yaw": 70.0, "scale": 1.0},
	# The Gnoll Teeth, on the flats east of the raiders, and lone stones by
	# the east road.
	{"at": Vector2(840, 70), "variant": 2, "yaw": 20.0, "scale": 2.2},
	{"at": Vector2(857, 56), "variant": 1, "yaw": 160.0, "scale": 1.8},
	{"at": Vector2(826, 60), "variant": 6, "yaw": 285.0, "scale": 1.4},
	{"at": Vector2(848, 88), "variant": 5, "yaw": 55.0, "scale": 1.3},
	{"at": Vector2(868, 80), "variant": 3, "yaw": 110.0, "scale": 1.1},
	{"at": Vector2(700, -60), "variant": 6, "yaw": 190.0, "scale": 1.5},
	{"at": Vector2(752, -246), "variant": 2, "yaw": 310.0, "scale": 1.2},
	{"at": Vector2(960, -180), "variant": 1, "yaw": 75.0, "scale": 1.5},
	{"at": Vector2(972, -170), "variant": 5, "yaw": 200.0, "scale": 1.0},
	{"at": Vector2(632, -322), "variant": 3, "yaw": 35.0, "scale": 1.4},
	{"at": Vector2(645, -312), "variant": 6, "yaw": 150.0, "scale": 1.0},
	{"at": Vector2(1180, -420), "variant": 6, "yaw": 240.0, "scale": 1.4},
	{"at": Vector2(1194, -430), "variant": 3, "yaw": 330.0, "scale": 1.1},
	# The old rocks: a crescent behind Rotfang's den.
	{"at": Vector2(120, -850), "variant": 1, "yaw": 200.0, "scale": 1.5},
	{"at": Vector2(140, -825), "variant": 6, "yaw": 20.0, "scale": 1.4},
	{"at": Vector2(105, -870), "variant": 3, "yaw": 290.0, "scale": 1.2},
	{"at": Vector2(150, -800), "variant": 5, "yaw": 115.0, "scale": 1.2},
	{"at": Vector2(5, -740), "variant": 4, "yaw": 60.0, "scale": 1.1},
	# The Teeth: standing stones across the mouth of the war camp's vale,
	# either side of the south road.
	{"at": Vector2(10, -1135), "variant": 2, "yaw": 0.0, "scale": 1.6},
	{"at": Vector2(-45, -1150), "variant": 2, "yaw": 95.0, "scale": 1.3},
	{"at": Vector2(-110, -1160), "variant": 6, "yaw": 180.0, "scale": 1.4},
	{"at": Vector2(-180, -1150), "variant": 2, "yaw": 230.0, "scale": 1.1},
	{"at": Vector2(120, -1105), "variant": 2, "yaw": 45.0, "scale": 1.5},
	{"at": Vector2(175, -1090), "variant": 1, "yaw": 310.0, "scale": 1.3},
	{"at": Vector2(240, -1085), "variant": 2, "yaw": 160.0, "scale": 1.2},
	# The southern steppe.
	{"at": Vector2(-330, -960), "variant": 6, "yaw": 85.0, "scale": 1.5},
	{"at": Vector2(-318, -974), "variant": 5, "yaw": 260.0, "scale": 1.2},
	{"at": Vector2(-344, -972), "variant": 1, "yaw": 140.0, "scale": 1.1},
	{"at": Vector2(420, -1130), "variant": 1, "yaw": 15.0, "scale": 1.4},
	{"at": Vector2(432, -1140), "variant": 3, "yaw": 100.0, "scale": 1.1},
	# The western hills: the Crown on the skyline north of the barrow (its
	# spire about 30 m, the tallest rock in the zone), and a pair on the hills'
	# south flank.
	{"at": Vector2(-1600, 330), "variant": 2, "yaw": 0.0, "scale": 2.3},
	{"at": Vector2(-1616, 344), "variant": 1, "yaw": 120.0, "scale": 2.0},
	{"at": Vector2(-1586, 346), "variant": 6, "yaw": 240.0, "scale": 1.9},
	{"at": Vector2(-1606, 316), "variant": 3, "yaw": 60.0, "scale": 1.2},
	{"at": Vector2(-1560, -420), "variant": 1, "yaw": 330.0, "scale": 1.5},
	{"at": Vector2(-1548, -430), "variant": 5, "yaw": 90.0, "scale": 1.2},
	# The northern meadows, between the roads and the ridge.
	{"at": Vector2(330, 620), "variant": 1, "yaw": 170.0, "scale": 1.4},
	{"at": Vector2(344, 630), "variant": 6, "yaw": 290.0, "scale": 1.1},
	{"at": Vector2(318, 634), "variant": 5, "yaw": 45.0, "scale": 1.1},
	{"at": Vector2(-380, 520), "variant": 2, "yaw": 210.0, "scale": 1.4},
	{"at": Vector2(-392, 530), "variant": 5, "yaw": 320.0, "scale": 1.2},
	# In the Greywood: the Grey Sisters west of the crypt, a tor east of the
	# road, and a pair beside the road up the north arm.
	{"at": Vector2(-360, 1290), "variant": 2, "yaw": 30.0, "scale": 1.8},
	{"at": Vector2(-372, 1302), "variant": 1, "yaw": 150.0, "scale": 1.4},
	{"at": Vector2(-348, 1304), "variant": 6, "yaw": 265.0, "scale": 1.3},
	{"at": Vector2(-366, 1276), "variant": 5, "yaw": 80.0, "scale": 1.1},
	{"at": Vector2(470, 1180), "variant": 1, "yaw": 10.0, "scale": 1.5},
	{"at": Vector2(484, 1192), "variant": 3, "yaw": 125.0, "scale": 1.2},
	{"at": Vector2(458, 1194), "variant": 6, "yaw": 230.0, "scale": 1.3},
	{"at": Vector2(-30, 1700), "variant": 2, "yaw": 300.0, "scale": 1.4},
	{"at": Vector2(-40, 1714), "variant": 6, "yaw": 60.0, "scale": 1.1},

	# --- The mountains' foot at the ends of the roads ---

	# The east arm: a tor north of the road, and rock either side of the door.
	{"at": Vector2(1640, -695), "variant": 1, "yaw": 50.0, "scale": 1.5},
	{"at": Vector2(1655, -705), "variant": 6, "yaw": 190.0, "scale": 1.2},
	{"at": Vector2(1628, -708), "variant": 5, "yaw": 300.0, "scale": 1.2},
	{"at": Vector2(1892, -858), "variant": 1, "yaw": 95.0, "scale": 1.4},
	{"at": Vector2(1882, -944), "variant": 6, "yaw": 275.0, "scale": 1.5},
	{"at": Vector2(1858, -955), "variant": 3, "yaw": 15.0, "scale": 1.2},
	{"at": Vector2(1862, -800), "variant": 5, "yaw": 140.0, "scale": 1.3},
	# The north door.
	{"at": Vector2(-60, 1876), "variant": 1, "yaw": 200.0, "scale": 1.4},
	{"at": Vector2(62, 1875), "variant": 6, "yaw": 340.0, "scale": 1.3},
	{"at": Vector2(-104, 1850), "variant": 3, "yaw": 90.0, "scale": 1.2},
	{"at": Vector2(106, 1846), "variant": 5, "yaw": 250.0, "scale": 1.3},
	{"at": Vector2(-134, 1800), "variant": 4, "yaw": 85.0, "scale": 1.1},
	{"at": Vector2(134, 1795), "variant": 1, "yaw": 15.0, "scale": 1.2},
	# The south door.
	{"at": Vector2(42, -1845), "variant": 1, "yaw": 120.0, "scale": 1.4},
	{"at": Vector2(158, -1842), "variant": 6, "yaw": 30.0, "scale": 1.4},
	{"at": Vector2(-28, -1840), "variant": 5, "yaw": 210.0, "scale": 1.3},
	{"at": Vector2(228, -1832), "variant": 3, "yaw": 175.0, "scale": 1.2},
	# FOOT_BEGIN: clusters of crags all round the mountains' foot, breaking up
	# the cliff that closes the zone. Written by tools/suggest_cliff_rocks.gd
	# (foot mode); run it again rather than editing these rows by hand.
	{"at": Vector2(150, 776), "variant": 3, "yaw": 160.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(184, 783), "variant": 5, "yaw": 165.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(208, 785), "variant": 2, "yaw": 165.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(291, 783), "variant": 6, "yaw": 150.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(303, 783), "variant": 5, "yaw": 265.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(306, 779), "variant": 5, "yaw": 185.0, "scale": 3.2, "sink": 2.0},
	{"at": Vector2(320, 782), "variant": 6, "yaw": 340.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(368, 780), "variant": 5, "yaw": 115.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(473, 775), "variant": 3, "yaw": 165.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(572, 776), "variant": 3, "yaw": 190.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(587, 782), "variant": 1, "yaw": 50.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(597, 781), "variant": 1, "yaw": 295.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(632, 785), "variant": 2, "yaw": 250.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(652, 784), "variant": 1, "yaw": 205.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(722, 779), "variant": 3, "yaw": 200.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(735, 786), "variant": 2, "yaw": 225.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(741, 784), "variant": 6, "yaw": 295.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(745, 781), "variant": 1, "yaw": 125.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(753, 783), "variant": 5, "yaw": 5.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(806, 782), "variant": 5, "yaw": 150.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(826, 777), "variant": 3, "yaw": 180.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(835, 784), "variant": 2, "yaw": 315.0, "scale": 3.2, "sink": 1.0},
	{"at": Vector2(911, 777), "variant": 3, "yaw": 175.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(926, 780), "variant": 5, "yaw": 145.0, "scale": 2.9, "sink": 2.0},
	{"at": Vector2(939, 785), "variant": 2, "yaw": 80.0, "scale": 2.3, "sink": 0.5},
	{"at": Vector2(1034, 782), "variant": 6, "yaw": 295.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1114, 776), "variant": 4, "yaw": 185.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(1126, 784), "variant": 1, "yaw": 145.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1143, 781), "variant": 6, "yaw": 95.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1222, 782), "variant": 1, "yaw": 110.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1242, 775), "variant": 4, "yaw": 165.0, "scale": 2.9, "sink": 3.0},
	{"at": Vector2(1281, 777), "variant": 5, "yaw": 100.0, "scale": 2.4, "sink": 1.5},
	{"at": Vector2(1286, 777), "variant": 6, "yaw": 190.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1295, 775), "variant": 1, "yaw": 75.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1301, 773), "variant": 1, "yaw": 250.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1308, 764), "variant": 3, "yaw": 195.0, "scale": 3.2, "sink": 3.0},
	{"at": Vector2(1340, 762), "variant": 5, "yaw": 85.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(1352, 760), "variant": 1, "yaw": 305.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1359, 760), "variant": 2, "yaw": 45.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(1383, 748), "variant": 1, "yaw": 220.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1473, 682), "variant": 1, "yaw": 170.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(1524, 625), "variant": 1, "yaw": 115.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1531, 619), "variant": 1, "yaw": 50.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1533, 607), "variant": 4, "yaw": 245.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(1537, 604), "variant": 4, "yaw": 220.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(1548, 599), "variant": 4, "yaw": 245.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(1570, 581), "variant": 4, "yaw": 210.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(1569, 577), "variant": 3, "yaw": 220.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(1579, 576), "variant": 6, "yaw": 15.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1588, 573), "variant": 2, "yaw": 225.0, "scale": 2.3, "sink": 0.5},
	{"at": Vector2(1593, 567), "variant": 1, "yaw": 320.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1664, 513), "variant": 1, "yaw": 15.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1728, 470), "variant": 5, "yaw": 140.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1739, 458), "variant": 3, "yaw": 225.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(1809, 384), "variant": 2, "yaw": 160.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(1837, 320), "variant": 5, "yaw": 125.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1841, 311), "variant": 6, "yaw": 65.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1836, 300), "variant": 4, "yaw": 275.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(1847, 292), "variant": 6, "yaw": 170.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(1847, 284), "variant": 1, "yaw": 200.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(1855, 259), "variant": 6, "yaw": 230.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1850, 254), "variant": 3, "yaw": 245.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1851, 245), "variant": 3, "yaw": 270.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(1850, 233), "variant": 3, "yaw": 250.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(1858, 230), "variant": 1, "yaw": 270.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(1859, 200), "variant": 3, "yaw": 285.0, "scale": 2.0, "sink": 2.0},
	{"at": Vector2(1870, 106), "variant": 6, "yaw": 130.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1871, 94), "variant": 6, "yaw": 0.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(1871, 82), "variant": 1, "yaw": 190.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(1866, 74), "variant": 3, "yaw": 255.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(1874, 22), "variant": 6, "yaw": 55.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(1873, 12), "variant": 1, "yaw": 15.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(1876, 1), "variant": 6, "yaw": 155.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(1871, -11), "variant": 3, "yaw": 290.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1871, -100), "variant": 5, "yaw": 260.0, "scale": 3.2, "sink": 2.0},
	{"at": Vector2(1874, -107), "variant": 6, "yaw": 95.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1875, -114), "variant": 1, "yaw": 345.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1874, -127), "variant": 6, "yaw": 70.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1875, -134), "variant": 6, "yaw": 285.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(1872, -223), "variant": 2, "yaw": 355.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(1867, -241), "variant": 5, "yaw": 325.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(1860, -313), "variant": 6, "yaw": 190.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1857, -330), "variant": 6, "yaw": 165.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1856, -341), "variant": 6, "yaw": 30.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1826, -429), "variant": 4, "yaw": 295.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(1830, -441), "variant": 2, "yaw": 335.0, "scale": 2.3, "sink": 0.5},
	{"at": Vector2(1823, -450), "variant": 1, "yaw": 180.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(1821, -450), "variant": 3, "yaw": 270.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(1817, -462), "variant": 1, "yaw": 350.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1799, -491), "variant": 5, "yaw": 200.0, "scale": 2.1, "sink": 1.5},
	{"at": Vector2(1785, -505), "variant": 4, "yaw": 280.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(1750, -567), "variant": 4, "yaw": 275.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(1772, -648), "variant": 1, "yaw": 240.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(1775, -654), "variant": 5, "yaw": 295.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1782, -665), "variant": 6, "yaw": 300.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(1778, -673), "variant": 3, "yaw": 235.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(1815, -722), "variant": 1, "yaw": 330.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1861, -791), "variant": 1, "yaw": 45.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1872, -807), "variant": 1, "yaw": 100.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1875, -813), "variant": 6, "yaw": 255.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1758, -985), "variant": 4, "yaw": 355.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(1740, -989), "variant": 1, "yaw": 25.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1668, -982), "variant": 3, "yaw": 5.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1654, -983), "variant": 5, "yaw": 70.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(1647, -983), "variant": 1, "yaw": 115.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(1637, -977), "variant": 5, "yaw": 320.0, "scale": 3.1, "sink": 2.0},
	{"at": Vector2(1605, -969), "variant": 5, "yaw": 170.0, "scale": 2.9, "sink": 2.0},
	{"at": Vector2(1594, -968), "variant": 5, "yaw": 155.0, "scale": 2.1, "sink": 1.5},
	{"at": Vector2(1588, -966), "variant": 1, "yaw": 110.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1581, -962), "variant": 5, "yaw": 315.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1577, -962), "variant": 5, "yaw": 220.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(1530, -946), "variant": 2, "yaw": 285.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(1475, -920), "variant": 5, "yaw": 20.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1466, -919), "variant": 1, "yaw": 335.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(1456, -914), "variant": 4, "yaw": 15.0, "scale": 2.0, "sink": 2.0},
	{"at": Vector2(1449, -916), "variant": 1, "yaw": 250.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1438, -915), "variant": 1, "yaw": 340.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1354, -909), "variant": 5, "yaw": 45.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(1344, -908), "variant": 1, "yaw": 70.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1338, -904), "variant": 4, "yaw": 5.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(1331, -910), "variant": 5, "yaw": 190.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(1325, -910), "variant": 5, "yaw": 240.0, "scale": 2.3, "sink": 1.5},
	{"at": Vector2(1260, -924), "variant": 6, "yaw": 250.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1258, -922), "variant": 1, "yaw": 150.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1250, -924), "variant": 5, "yaw": 65.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(1237, -923), "variant": 5, "yaw": 115.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1229, -924), "variant": 4, "yaw": 340.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(1144, -931), "variant": 4, "yaw": 15.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(1138, -936), "variant": 6, "yaw": 235.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1128, -936), "variant": 1, "yaw": 355.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1116, -937), "variant": 6, "yaw": 50.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1063, -943), "variant": 1, "yaw": 210.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(1003, -947), "variant": 6, "yaw": 325.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(981, -946), "variant": 3, "yaw": 15.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(944, -959), "variant": 2, "yaw": 95.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(929, -958), "variant": 1, "yaw": 35.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(844, -980), "variant": 1, "yaw": 15.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(832, -987), "variant": 2, "yaw": 220.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(826, -985), "variant": 1, "yaw": 340.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(816, -988), "variant": 6, "yaw": 140.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(726, -1018), "variant": 5, "yaw": 325.0, "scale": 3.1, "sink": 2.0},
	{"at": Vector2(716, -1027), "variant": 6, "yaw": 350.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(655, -1063), "variant": 5, "yaw": 20.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(646, -1067), "variant": 5, "yaw": 95.0, "scale": 2.3, "sink": 1.5},
	{"at": Vector2(640, -1074), "variant": 5, "yaw": 165.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(632, -1075), "variant": 5, "yaw": 35.0, "scale": 3.1, "sink": 2.0},
	{"at": Vector2(629, -1084), "variant": 6, "yaw": 195.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(603, -1111), "variant": 2, "yaw": 285.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(587, -1116), "variant": 4, "yaw": 320.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(584, -1130), "variant": 6, "yaw": 95.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(550, -1222), "variant": 6, "yaw": 145.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(543, -1237), "variant": 3, "yaw": 295.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(546, -1245), "variant": 2, "yaw": 105.0, "scale": 2.4, "sink": 0.5},
	{"at": Vector2(529, -1333), "variant": 3, "yaw": 290.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(535, -1342), "variant": 6, "yaw": 75.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(535, -1348), "variant": 1, "yaw": 75.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(538, -1357), "variant": 2, "yaw": 0.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(533, -1367), "variant": 4, "yaw": 285.0, "scale": 1.9, "sink": 1.5},
	{"at": Vector2(540, -1451), "variant": 3, "yaw": 270.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(543, -1454), "variant": 1, "yaw": 115.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(545, -1469), "variant": 1, "yaw": 320.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(539, -1475), "variant": 3, "yaw": 270.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(545, -1481), "variant": 1, "yaw": 60.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(538, -1534), "variant": 3, "yaw": 260.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(543, -1541), "variant": 4, "yaw": 265.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(542, -1557), "variant": 3, "yaw": 290.0, "scale": 1.6, "sink": 1.5},
	{"at": Vector2(529, -1605), "variant": 4, "yaw": 290.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(525, -1622), "variant": 5, "yaw": 70.0, "scale": 2.4, "sink": 1.5},
	{"at": Vector2(521, -1637), "variant": 5, "yaw": 25.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(476, -1705), "variant": 1, "yaw": 125.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(468, -1709), "variant": 5, "yaw": 330.0, "scale": 3.2, "sink": 2.0},
	{"at": Vector2(459, -1717), "variant": 3, "yaw": 305.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(456, -1729), "variant": 2, "yaw": 275.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(432, -1746), "variant": 5, "yaw": 160.0, "scale": 2.1, "sink": 1.5},
	{"at": Vector2(417, -1752), "variant": 3, "yaw": 330.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(412, -1762), "variant": 1, "yaw": 110.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(329, -1801), "variant": 4, "yaw": 335.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(322, -1805), "variant": 5, "yaw": 285.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(320, -1802), "variant": 4, "yaw": 325.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(308, -1810), "variant": 1, "yaw": 200.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(304, -1814), "variant": 6, "yaw": 305.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(256, -1826), "variant": 1, "yaw": 140.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(250, -1823), "variant": 4, "yaw": 350.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(239, -1831), "variant": 2, "yaw": 30.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(227, -1831), "variant": 6, "yaw": 300.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(188, -1834), "variant": 3, "yaw": 325.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-16, -1840), "variant": 5, "yaw": 95.0, "scale": 2.3, "sink": 1.5},
	{"at": Vector2(-25, -1838), "variant": 3, "yaw": 25.0, "scale": 1.6, "sink": 1.5},
	{"at": Vector2(-34, -1836), "variant": 3, "yaw": 25.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-41, -1840), "variant": 1, "yaw": 330.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-51, -1836), "variant": 5, "yaw": 0.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(-96, -1832), "variant": 2, "yaw": 200.0, "scale": 2.6, "sink": 0.5},
	{"at": Vector2(-172, -1815), "variant": 2, "yaw": 105.0, "scale": 3.1, "sink": 1.0},
	{"at": Vector2(-180, -1808), "variant": 4, "yaw": 35.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-195, -1805), "variant": 1, "yaw": 75.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(-237, -1785), "variant": 5, "yaw": 70.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(-250, -1773), "variant": 3, "yaw": 50.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(-295, -1751), "variant": 5, "yaw": 5.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-306, -1742), "variant": 1, "yaw": 180.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-350, -1674), "variant": 4, "yaw": 75.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-372, -1609), "variant": 4, "yaw": 60.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(-379, -1598), "variant": 4, "yaw": 70.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-385, -1587), "variant": 1, "yaw": 245.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(-384, -1529), "variant": 4, "yaw": 110.0, "scale": 3.2, "sink": 3.0},
	{"at": Vector2(-395, -1517), "variant": 2, "yaw": 70.0, "scale": 2.7, "sink": 0.5},
	{"at": Vector2(-389, -1511), "variant": 4, "yaw": 80.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-394, -1500), "variant": 2, "yaw": 195.0, "scale": 3.1, "sink": 1.0},
	{"at": Vector2(-388, -1493), "variant": 4, "yaw": 85.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(-378, -1408), "variant": 4, "yaw": 90.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-380, -1396), "variant": 6, "yaw": 330.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-376, -1391), "variant": 4, "yaw": 80.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-374, -1376), "variant": 3, "yaw": 110.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-374, -1307), "variant": 1, "yaw": 80.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(-378, -1290), "variant": 2, "yaw": 105.0, "scale": 2.7, "sink": 0.5},
	{"at": Vector2(-370, -1276), "variant": 4, "yaw": 90.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(-391, -1218), "variant": 1, "yaw": 90.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-399, -1197), "variant": 5, "yaw": 160.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-413, -1162), "variant": 5, "yaw": 250.0, "scale": 2.3, "sink": 1.5},
	{"at": Vector2(-420, -1147), "variant": 4, "yaw": 60.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-430, -1138), "variant": 5, "yaw": 290.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-453, -1106), "variant": 6, "yaw": 5.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-462, -1096), "variant": 6, "yaw": 270.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-468, -1086), "variant": 6, "yaw": 140.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(-487, -1061), "variant": 5, "yaw": 315.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-489, -1060), "variant": 5, "yaw": 205.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(-500, -1046), "variant": 3, "yaw": 70.0, "scale": 2.0, "sink": 2.0},
	{"at": Vector2(-504, -1042), "variant": 3, "yaw": 55.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-1734, -611), "variant": 2, "yaw": 170.0, "scale": 2.2, "sink": 0.5},
	{"at": Vector2(-1736, -597), "variant": 4, "yaw": 40.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(-1745, -586), "variant": 3, "yaw": 35.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(-1779, -551), "variant": 1, "yaw": 75.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(-1775, -544), "variant": 4, "yaw": 65.0, "scale": 2.9, "sink": 3.0},
	{"at": Vector2(-1783, -537), "variant": 3, "yaw": 60.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(-1791, -536), "variant": 1, "yaw": 285.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-1795, -525), "variant": 6, "yaw": 335.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(-1805, -499), "variant": 3, "yaw": 45.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(-1849, -389), "variant": 1, "yaw": 175.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-1852, -376), "variant": 3, "yaw": 75.0, "scale": 1.6, "sink": 1.5},
	{"at": Vector2(-1859, -367), "variant": 2, "yaw": 345.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(-1873, -279), "variant": 1, "yaw": 75.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-1874, -266), "variant": 6, "yaw": 190.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(-1871, -256), "variant": 3, "yaw": 65.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(-1885, -189), "variant": 6, "yaw": 290.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(-1887, -171), "variant": 1, "yaw": 185.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(-1892, -96), "variant": 1, "yaw": 105.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-1884, -78), "variant": 3, "yaw": 100.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-1894, -67), "variant": 6, "yaw": 250.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-1894, 25), "variant": 6, "yaw": 25.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-1892, 35), "variant": 5, "yaw": 190.0, "scale": 2.0, "sink": 1.5},
	{"at": Vector2(-1895, 46), "variant": 2, "yaw": 230.0, "scale": 1.9, "sink": 0.5},
	{"at": Vector2(-1889, 60), "variant": 3, "yaw": 115.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-1890, 86), "variant": 6, "yaw": 165.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-1889, 99), "variant": 1, "yaw": 215.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-1890, 113), "variant": 1, "yaw": 95.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-1880, 203), "variant": 1, "yaw": 230.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-1882, 215), "variant": 2, "yaw": 160.0, "scale": 1.7, "sink": 0.5},
	{"at": Vector2(-1871, 222), "variant": 4, "yaw": 120.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(-1872, 263), "variant": 6, "yaw": 230.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-1855, 332), "variant": 6, "yaw": 140.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-1846, 341), "variant": 3, "yaw": 120.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-1853, 351), "variant": 2, "yaw": 200.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(-1844, 358), "variant": 3, "yaw": 130.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(-1814, 443), "variant": 3, "yaw": 100.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-1786, 491), "variant": 3, "yaw": 105.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(-1734, 567), "variant": 4, "yaw": 140.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(-1721, 582), "variant": 1, "yaw": 40.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(-1645, 644), "variant": 6, "yaw": 80.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(-1638, 652), "variant": 2, "yaw": 240.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(-1628, 654), "variant": 1, "yaw": 355.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(-1622, 659), "variant": 6, "yaw": 200.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-1619, 663), "variant": 2, "yaw": 190.0, "scale": 3.0, "sink": 1.0},
	{"at": Vector2(-1554, 696), "variant": 1, "yaw": 320.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(-1533, 706), "variant": 6, "yaw": 15.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(-1479, 732), "variant": 1, "yaw": 80.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(-1418, 745), "variant": 4, "yaw": 185.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(-1407, 753), "variant": 5, "yaw": 275.0, "scale": 2.4, "sink": 1.5},
	{"at": Vector2(-1397, 755), "variant": 5, "yaw": 250.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-1343, 771), "variant": 2, "yaw": 345.0, "scale": 3.0, "sink": 1.0},
	{"at": Vector2(-1283, 775), "variant": 3, "yaw": 165.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(-1189, 779), "variant": 4, "yaw": 185.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-1176, 777), "variant": 4, "yaw": 165.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-1168, 780), "variant": 3, "yaw": 160.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-1155, 776), "variant": 4, "yaw": 200.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(-1110, 784), "variant": 6, "yaw": 10.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-1094, 779), "variant": 3, "yaw": 175.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-1085, 778), "variant": 3, "yaw": 195.0, "scale": 2.4, "sink": 2.0},
	{"at": Vector2(-1008, 782), "variant": 6, "yaw": 295.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-986, 781), "variant": 6, "yaw": 210.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(-921, 781), "variant": 5, "yaw": 280.0, "scale": 2.5, "sink": 1.5},
	{"at": Vector2(-818, 784), "variant": 2, "yaw": 115.0, "scale": 2.9, "sink": 1.0},
	{"at": Vector2(-808, 779), "variant": 3, "yaw": 195.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-798, 775), "variant": 4, "yaw": 190.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-797, 784), "variant": 6, "yaw": 35.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-786, 780), "variant": 4, "yaw": 180.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-725, 777), "variant": 4, "yaw": 155.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-713, 782), "variant": 1, "yaw": 140.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-705, 781), "variant": 1, "yaw": 25.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(-622, 780), "variant": 4, "yaw": 180.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-614, 780), "variant": 4, "yaw": 165.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-598, 786), "variant": 2, "yaw": 40.0, "scale": 1.6, "sink": 0.5},
	{"at": Vector2(-588, 785), "variant": 2, "yaw": 230.0, "scale": 2.7, "sink": 0.5},
	{"at": Vector2(-516, 783), "variant": 5, "yaw": 250.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-416, 777), "variant": 4, "yaw": 160.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-391, 783), "variant": 6, "yaw": 105.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-334, 781), "variant": 3, "yaw": 190.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(-326, 784), "variant": 6, "yaw": 165.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-308, 785), "variant": 2, "yaw": 150.0, "scale": 2.7, "sink": 0.5},
	{"at": Vector2(-252, 783), "variant": 6, "yaw": 160.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(-241, 785), "variant": 2, "yaw": 90.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(-233, 777), "variant": 3, "yaw": 175.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-226, 780), "variant": 4, "yaw": 165.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-184, 1025), "variant": 3, "yaw": 20.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-191, 1021), "variant": 5, "yaw": 160.0, "scale": 3.2, "sink": 2.0},
	{"at": Vector2(-204, 1020), "variant": 5, "yaw": 265.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(-250, 1019), "variant": 1, "yaw": 265.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(-263, 1025), "variant": 4, "yaw": 10.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-267, 1018), "variant": 6, "yaw": 255.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-275, 1017), "variant": 6, "yaw": 110.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(-287, 1017), "variant": 6, "yaw": 265.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(-368, 1016), "variant": 1, "yaw": 295.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-390, 1022), "variant": 4, "yaw": 360.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-494, 1026), "variant": 4, "yaw": 0.0, "scale": 3.2, "sink": 3.0},
	{"at": Vector2(-516, 1016), "variant": 1, "yaw": 80.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-609, 1021), "variant": 4, "yaw": 15.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(-620, 1019), "variant": 3, "yaw": 355.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(-626, 1018), "variant": 6, "yaw": 340.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-640, 1018), "variant": 1, "yaw": 190.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-709, 1018), "variant": 1, "yaw": 225.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-833, 1014), "variant": 2, "yaw": 245.0, "scale": 1.7, "sink": 0.5},
	{"at": Vector2(-950, 1022), "variant": 3, "yaw": 360.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(-970, 1026), "variant": 4, "yaw": 5.0, "scale": 3.2, "sink": 3.0},
	{"at": Vector2(-976, 1018), "variant": 1, "yaw": 125.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-1018, 1017), "variant": 6, "yaw": 100.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(-1040, 1015), "variant": 2, "yaw": 100.0, "scale": 2.6, "sink": 0.5},
	{"at": Vector2(-1106, 1019), "variant": 1, "yaw": 205.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(-1117, 1019), "variant": 1, "yaw": 305.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(-1131, 1016), "variant": 6, "yaw": 225.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-1157, 1016), "variant": 6, "yaw": 340.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-1224, 1019), "variant": 4, "yaw": 5.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(-1281, 1044), "variant": 1, "yaw": 335.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-1289, 1056), "variant": 2, "yaw": 235.0, "scale": 2.4, "sink": 0.5},
	{"at": Vector2(-1290, 1073), "variant": 5, "yaw": 30.0, "scale": 3.0, "sink": 2.0},
	{"at": Vector2(-1307, 1115), "variant": 2, "yaw": 10.0, "scale": 2.1, "sink": 0.5},
	{"at": Vector2(-1304, 1118), "variant": 1, "yaw": 325.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(-1307, 1127), "variant": 6, "yaw": 130.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-1301, 1137), "variant": 3, "yaw": 85.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-1299, 1141), "variant": 4, "yaw": 100.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(-1305, 1182), "variant": 2, "yaw": 290.0, "scale": 3.0, "sink": 1.0},
	{"at": Vector2(-1270, 1256), "variant": 4, "yaw": 130.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(-1204, 1350), "variant": 2, "yaw": 225.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(-1188, 1361), "variant": 6, "yaw": 245.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-1128, 1397), "variant": 3, "yaw": 160.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-1056, 1428), "variant": 3, "yaw": 175.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(-1039, 1441), "variant": 1, "yaw": 145.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(-1010, 1454), "variant": 1, "yaw": 95.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(-996, 1457), "variant": 6, "yaw": 170.0, "scale": 2.6, "sink": 1.0},
	{"at": Vector2(-988, 1459), "variant": 5, "yaw": 110.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-978, 1463), "variant": 1, "yaw": 340.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-919, 1478), "variant": 1, "yaw": 50.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(-914, 1481), "variant": 6, "yaw": 35.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-900, 1477), "variant": 3, "yaw": 165.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(-892, 1484), "variant": 1, "yaw": 225.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(-887, 1486), "variant": 2, "yaw": 140.0, "scale": 3.2, "sink": 1.0},
	{"at": Vector2(-809, 1495), "variant": 4, "yaw": 175.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-784, 1497), "variant": 3, "yaw": 190.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(-753, 1505), "variant": 2, "yaw": 320.0, "scale": 2.6, "sink": 0.5},
	{"at": Vector2(-741, 1497), "variant": 4, "yaw": 180.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(-727, 1505), "variant": 6, "yaw": 110.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(-725, 1499), "variant": 3, "yaw": 175.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-695, 1507), "variant": 1, "yaw": 345.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-672, 1510), "variant": 2, "yaw": 245.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(-619, 1507), "variant": 3, "yaw": 190.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(-506, 1507), "variant": 3, "yaw": 165.0, "scale": 2.5, "sink": 2.5},
	{"at": Vector2(-493, 1510), "variant": 5, "yaw": 205.0, "scale": 3.0, "sink": 2.0},
	{"at": Vector2(-425, 1513), "variant": 1, "yaw": 335.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(-414, 1506), "variant": 4, "yaw": 190.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(-399, 1516), "variant": 6, "yaw": 220.0, "scale": 1.9, "sink": 1.0},
	{"at": Vector2(-305, 1527), "variant": 4, "yaw": 180.0, "scale": 2.1, "sink": 2.0},
	{"at": Vector2(-217, 1565), "variant": 4, "yaw": 120.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(-212, 1570), "variant": 4, "yaw": 110.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(-207, 1582), "variant": 1, "yaw": 335.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(-202, 1581), "variant": 3, "yaw": 115.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(-201, 1592), "variant": 2, "yaw": 150.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(-161, 1667), "variant": 6, "yaw": 125.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(-159, 1679), "variant": 1, "yaw": 205.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(-156, 1689), "variant": 6, "yaw": 30.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(-157, 1695), "variant": 1, "yaw": 195.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(-155, 1698), "variant": 5, "yaw": 165.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(-144, 1761), "variant": 4, "yaw": 105.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(-143, 1779), "variant": 6, "yaw": 90.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(116, 1831), "variant": 1, "yaw": 315.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(119, 1826), "variant": 4, "yaw": 250.0, "scale": 1.8, "sink": 1.5},
	{"at": Vector2(120, 1814), "variant": 4, "yaw": 250.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(128, 1812), "variant": 5, "yaw": 180.0, "scale": 2.1, "sink": 1.5},
	{"at": Vector2(131, 1807), "variant": 6, "yaw": 275.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(145, 1761), "variant": 6, "yaw": 325.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(147, 1751), "variant": 2, "yaw": 5.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(141, 1736), "variant": 4, "yaw": 255.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(169, 1644), "variant": 2, "yaw": 25.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(169, 1636), "variant": 1, "yaw": 125.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(173, 1627), "variant": 1, "yaw": 215.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(174, 1626), "variant": 6, "yaw": 85.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(174, 1610), "variant": 4, "yaw": 230.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(220, 1551), "variant": 4, "yaw": 205.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(235, 1540), "variant": 3, "yaw": 205.0, "scale": 3.1, "sink": 3.0},
	{"at": Vector2(250, 1541), "variant": 6, "yaw": 315.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(318, 1513), "variant": 6, "yaw": 355.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(407, 1489), "variant": 6, "yaw": 65.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(424, 1483), "variant": 3, "yaw": 190.0, "scale": 2.4, "sink": 2.5},
	{"at": Vector2(438, 1479), "variant": 4, "yaw": 195.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(501, 1479), "variant": 6, "yaw": 215.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(520, 1476), "variant": 6, "yaw": 190.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(599, 1469), "variant": 5, "yaw": 210.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(608, 1472), "variant": 6, "yaw": 270.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(618, 1471), "variant": 6, "yaw": 110.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(630, 1464), "variant": 4, "yaw": 205.0, "scale": 2.4, "sink": 2.0},
	{"at": Vector2(664, 1463), "variant": 5, "yaw": 275.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(674, 1461), "variant": 4, "yaw": 195.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(687, 1463), "variant": 6, "yaw": 145.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(746, 1458), "variant": 6, "yaw": 40.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(763, 1458), "variant": 5, "yaw": 30.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(779, 1450), "variant": 3, "yaw": 165.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(834, 1453), "variant": 6, "yaw": 255.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(848, 1455), "variant": 2, "yaw": 70.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(861, 1450), "variant": 5, "yaw": 210.0, "scale": 2.7, "sink": 1.5},
	{"at": Vector2(935, 1438), "variant": 4, "yaw": 210.0, "scale": 2.4, "sink": 2.0},
	{"at": Vector2(953, 1437), "variant": 4, "yaw": 180.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(960, 1438), "variant": 1, "yaw": 165.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(1052, 1406), "variant": 3, "yaw": 225.0, "scale": 1.9, "sink": 2.0},
	{"at": Vector2(1062, 1408), "variant": 2, "yaw": 175.0, "scale": 2.1, "sink": 0.5},
	{"at": Vector2(1064, 1405), "variant": 1, "yaw": 120.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(1073, 1400), "variant": 6, "yaw": 215.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(1082, 1395), "variant": 5, "yaw": 85.0, "scale": 2.2, "sink": 1.5},
	{"at": Vector2(1109, 1382), "variant": 5, "yaw": 195.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1157, 1355), "variant": 1, "yaw": 160.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(1163, 1346), "variant": 5, "yaw": 95.0, "scale": 2.9, "sink": 2.0},
	{"at": Vector2(1169, 1341), "variant": 3, "yaw": 230.0, "scale": 2.0, "sink": 2.0},
	{"at": Vector2(1174, 1333), "variant": 4, "yaw": 220.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(1187, 1330), "variant": 1, "yaw": 335.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(1237, 1290), "variant": 6, "yaw": 85.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1243, 1279), "variant": 6, "yaw": 295.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(1252, 1270), "variant": 6, "yaw": 45.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1255, 1262), "variant": 4, "yaw": 215.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1285, 1229), "variant": 1, "yaw": 195.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(1297, 1206), "variant": 6, "yaw": 335.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(1306, 1172), "variant": 1, "yaw": 300.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(1305, 1163), "variant": 1, "yaw": 210.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1307, 1160), "variant": 6, "yaw": 200.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1309, 1147), "variant": 6, "yaw": 170.0, "scale": 1.8, "sink": 1.0},
	{"at": Vector2(1298, 1086), "variant": 1, "yaw": 230.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(1291, 1078), "variant": 3, "yaw": 270.0, "scale": 2.6, "sink": 2.5},
	{"at": Vector2(1296, 1073), "variant": 6, "yaw": 140.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(1291, 1064), "variant": 6, "yaw": 20.0, "scale": 3.0, "sink": 1.5},
	{"at": Vector2(1292, 1059), "variant": 2, "yaw": 165.0, "scale": 2.8, "sink": 1.0},
	{"at": Vector2(1266, 1035), "variant": 3, "yaw": 300.0, "scale": 2.7, "sink": 2.5},
	{"at": Vector2(1255, 1018), "variant": 2, "yaw": 160.0, "scale": 2.0, "sink": 0.5},
	{"at": Vector2(1169, 1019), "variant": 1, "yaw": 255.0, "scale": 3.1, "sink": 1.5},
	{"at": Vector2(1159, 1016), "variant": 6, "yaw": 255.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(1149, 1018), "variant": 1, "yaw": 150.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(1141, 1019), "variant": 5, "yaw": 230.0, "scale": 2.4, "sink": 1.5},
	{"at": Vector2(1108, 1018), "variant": 1, "yaw": 215.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(1088, 1021), "variant": 3, "yaw": 355.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(1018, 1015), "variant": 2, "yaw": 275.0, "scale": 2.3, "sink": 0.5},
	{"at": Vector2(1007, 1016), "variant": 6, "yaw": 105.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(994, 1017), "variant": 6, "yaw": 150.0, "scale": 2.1, "sink": 1.0},
	{"at": Vector2(927, 1024), "variant": 3, "yaw": 340.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(919, 1018), "variant": 1, "yaw": 265.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(900, 1017), "variant": 6, "yaw": 30.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(856, 1025), "variant": 3, "yaw": 350.0, "scale": 2.9, "sink": 3.0},
	{"at": Vector2(849, 1017), "variant": 1, "yaw": 35.0, "scale": 2.3, "sink": 1.0},
	{"at": Vector2(843, 1021), "variant": 4, "yaw": 355.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(836, 1016), "variant": 1, "yaw": 110.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(830, 1014), "variant": 2, "yaw": 295.0, "scale": 1.8, "sink": 0.5},
	{"at": Vector2(782, 1018), "variant": 6, "yaw": 280.0, "scale": 2.5, "sink": 1.0},
	{"at": Vector2(770, 1016), "variant": 1, "yaw": 0.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(760, 1025), "variant": 4, "yaw": 345.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(753, 1019), "variant": 1, "yaw": 100.0, "scale": 3.2, "sink": 1.5},
	{"at": Vector2(750, 1019), "variant": 4, "yaw": 10.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(664, 1019), "variant": 5, "yaw": 285.0, "scale": 2.6, "sink": 1.5},
	{"at": Vector2(657, 1020), "variant": 5, "yaw": 75.0, "scale": 2.8, "sink": 1.5},
	{"at": Vector2(648, 1017), "variant": 1, "yaw": 85.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(643, 1019), "variant": 1, "yaw": 150.0, "scale": 2.9, "sink": 1.5},
	{"at": Vector2(630, 1021), "variant": 4, "yaw": 20.0, "scale": 2.2, "sink": 2.0},
	{"at": Vector2(584, 1024), "variant": 4, "yaw": 340.0, "scale": 2.8, "sink": 2.5},
	{"at": Vector2(558, 1025), "variant": 4, "yaw": 10.0, "scale": 2.9, "sink": 2.5},
	{"at": Vector2(502, 1017), "variant": 1, "yaw": 65.0, "scale": 2.2, "sink": 1.0},
	{"at": Vector2(493, 1016), "variant": 6, "yaw": 300.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(483, 1025), "variant": 4, "yaw": 0.0, "scale": 3.0, "sink": 3.0},
	{"at": Vector2(469, 1016), "variant": 1, "yaw": 260.0, "scale": 1.7, "sink": 1.0},
	{"at": Vector2(374, 1016), "variant": 6, "yaw": 360.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(371, 1017), "variant": 5, "yaw": 65.0, "scale": 1.6, "sink": 1.0},
	{"at": Vector2(363, 1022), "variant": 4, "yaw": 0.0, "scale": 2.3, "sink": 2.0},
	{"at": Vector2(351, 1015), "variant": 2, "yaw": 340.0, "scale": 2.5, "sink": 0.5},
	{"at": Vector2(350, 1015), "variant": 2, "yaw": 310.0, "scale": 2.4, "sink": 0.5},
	{"at": Vector2(255, 1020), "variant": 3, "yaw": 10.0, "scale": 1.7, "sink": 1.5},
	{"at": Vector2(250, 1017), "variant": 6, "yaw": 265.0, "scale": 2.4, "sink": 1.0},
	{"at": Vector2(237, 1017), "variant": 1, "yaw": 220.0, "scale": 2.0, "sink": 1.0},
	{"at": Vector2(228, 1021), "variant": 3, "yaw": 15.0, "scale": 2.2, "sink": 2.0},
	# FOOT_END
]

# --- Water ------------------------------------------------------------------------

# Still water. Each entry repeats its [[lake]] in data/terrain_features.toml:
# "center" (a map point), "level" (the height of its surface) and "radius"
# (its shore's, before the outline's wobble). The terrain author digs the bed
# and levels the shore; scripts/zone/zone_water.gd lays the surface over every
# grid cell near it that has ground below the level, and nothing grows under
# it. The server holds the same waters (data/waters.toml, held in step by
# tools/check_water_lockstep.gd) and carries every swimmer by them.
const WATERS := [
	{"name": "Scar Tarn", "center": Vector2(890, 478), "level": 19.0, "radius": 75.0},
	{"name": "Coldrun Mere", "center": Vector2(1160, 732), "level": 22.5, "radius": 32.0},
	{"name": "the Meeting Pool", "center": Vector2(-60, 350), "level": 6.0, "radius": 30.0},
	{"name": "the Town Mere", "center": Vector2(-110, -275), "level": 4.0, "radius": 45.0},
]
# A water's surface is looked for this far past its radius (the outline wobbles
# and the blend beyond the shore can dip under the level). The server's
# `water::WATER_REACH`.
const WATER_REACH := 1.9
# How far under the surface a floating body's feet ride: water shallower than
# this is waded, deeper is swum. The server's `water::FLOAT_DRAFT`.
const FLOAT_DRAFT := 1.3


# Rivers (docs/design/rivers_and_currents.md): water along a line whose surface
# falls from its source to the still water it ends in, and whose current
# carries a swimmer down it. Each entry repeats its [[river]] in
# data/terrain_features.toml (the terrain author digs the bed from it): the
# width, and for each point of the line from the source down a map point, the
# level of the surface there and the current mid-stream in metres a second.
# The server holds the same rivers (data/waters.toml, held in step by
# tools/check_water_lockstep.gd).
const RIVERS := [
	{"name": "the Eastrun", "width": 24.0, "points": [
		{"at": Vector2(1530, 590), "level": 32.6, "speed": 1.2},
		{"at": Vector2(1490, 625), "level": 31.6, "speed": 1.1},
		{"at": Vector2(1445, 662), "level": 30.8, "speed": 1.0},
		{"at": Vector2(1395, 688), "level": 29.2, "speed": 0.9},
		{"at": Vector2(1335, 698), "level": 28.4, "speed": 0.8},
		{"at": Vector2(1280, 694), "level": 27.6, "speed": 0.8},
		{"at": Vector2(1240, 692), "level": 26.6, "speed": 1.0},
		{"at": Vector2(1213, 704), "level": 23.4, "speed": 1.2},
		{"at": Vector2(1180, 718), "level": 22.5, "speed": 0.8},
	]},
	{"name": "the Coldrun", "width": 24.0, "points": [
		{"at": Vector2(-70, 1830), "level": 100.4, "speed": 0.5},
		{"at": Vector2(-72.8, 1793.4), "level": 96.0, "speed": 1.1},
		{"at": Vector2(-75.6, 1756.9), "level": 94.7, "speed": 0.7},
		{"at": Vector2(-81.3, 1718.1), "level": 93.4, "speed": 0.7},
		{"at": Vector2(-88.8, 1689.4), "level": 90.9, "speed": 0.9},
		{"at": Vector2(-98.8, 1662.5), "level": 84.2, "speed": 1.2},
		{"at": Vector2(-111.3, 1637.5), "level": 78.1, "speed": 1.2},
		{"at": Vector2(-126.9, 1612.5), "level": 73.1, "speed": 1.2},
		{"at": Vector2(-145.6, 1587.5), "level": 66.6, "speed": 1.2},
		{"at": Vector2(-167.5, 1562.5), "level": 59.9, "speed": 1.2},
		{"at": Vector2(-192.5, 1537.5), "level": 55.7, "speed": 1.1},
		{"at": Vector2(-215, 1511.3), "level": 51.3, "speed": 1.1},
		{"at": Vector2(-235, 1483.8), "level": 48.8, "speed": 0.9},
		{"at": Vector2(-252.5, 1455), "level": 45.7, "speed": 1.0},
		{"at": Vector2(-267.5, 1425), "level": 41.7, "speed": 1.1},
		{"at": Vector2(-278.1, 1394.4), "level": 39.0, "speed": 0.9},
		{"at": Vector2(-284.4, 1363.1), "level": 36.2, "speed": 0.9},
		{"at": Vector2(-286.3, 1331.3), "level": 34.9, "speed": 0.7},
		{"at": Vector2(-283.8, 1298.8), "level": 34.6, "speed": 0.5},
		{"at": Vector2(-278.1, 1266.9), "level": 34.3, "speed": 0.6},
		{"at": Vector2(-269.4, 1235.6), "level": 34.1, "speed": 0.5},
		{"at": Vector2(-257.5, 1205), "level": 33.9, "speed": 0.5},
		{"at": Vector2(-242.5, 1175), "level": 33.6, "speed": 0.5},
		{"at": Vector2(-225, 1148.1), "level": 33.4, "speed": 0.5},
		{"at": Vector2(-205, 1124.4), "level": 33.2, "speed": 0.5},
		{"at": Vector2(-182.5, 1103.8), "level": 33.0, "speed": 0.5},
		{"at": Vector2(-157.5, 1086.3), "level": 32.8, "speed": 0.5},
		{"at": Vector2(-132.4, 1070.6), "level": 32.6, "speed": 0.5},
		{"at": Vector2(-107.1, 1056.9), "level": 32.4, "speed": 0.5},
		{"at": Vector2(-81.8, 1045), "level": 32.2, "speed": 0.5},
		{"at": Vector2(-56.3, 1035), "level": 32.0, "speed": 0.5},
		{"at": Vector2(-37.1, 1013.1), "level": 31.8, "speed": 0.5},
		{"at": Vector2(-24.4, 979.4), "level": 31.6, "speed": 0.5},
		{"at": Vector2(-18, 933.8), "level": 31.3, "speed": 0.5},
		{"at": Vector2(-18, 905), "level": 31.1, "speed": 0.5},
		{"at": Vector2(-18, 876.3), "level": 30.9, "speed": 0.5},
		{"at": Vector2(-17.9, 828.8), "level": 30.6, "speed": 0.5},
		{"at": Vector2(-17.6, 791.3), "level": 30.3, "speed": 0.5},
		{"at": Vector2(-17.3, 763.8), "level": 30.1, "speed": 0.5},
		{"at": Vector2(-16.8, 746.3), "level": 30.0, "speed": 0.5},
		{"at": Vector2(-16, 728.1), "level": 29.9, "speed": 0.5},
		{"at": Vector2(-15, 709.4), "level": 29.8, "speed": 0.5},
		{"at": Vector2(-13.8, 690), "level": 29.6, "speed": 0.5},
		{"at": Vector2(-12.3, 670), "level": 29.5, "speed": 0.5},
		{"at": Vector2(-11.1, 650), "level": 29.3, "speed": 0.5},
		{"at": Vector2(-10.4, 630), "level": 29.2, "speed": 0.5},
		{"at": Vector2(-10, 610), "level": 29.1, "speed": 0.5},
		{"at": Vector2(-10, 590), "level": 28.9, "speed": 0.5},
		{"at": Vector2(-10.9, 570), "level": 28.8, "speed": 0.5},
		{"at": Vector2(-12.8, 550), "level": 26.2, "speed": 1.1},
		{"at": Vector2(-15.6, 530), "level": 23.6, "speed": 1.2},
		{"at": Vector2(-19.4, 510), "level": 21.3, "speed": 1.1},
		{"at": Vector2(-23.8, 490.6), "level": 19.2, "speed": 1.0},
		{"at": Vector2(-28.8, 471.9), "level": 17.1, "speed": 1.0},
		{"at": Vector2(-34.4, 453.8), "level": 15.2, "speed": 1.0},
		{"at": Vector2(-40.6, 436.3), "level": 13.1, "speed": 1.0},
		{"at": Vector2(-45.9, 419.4), "level": 11.1, "speed": 1.1},
		{"at": Vector2(-50.3, 403.1), "level": 9.6, "speed": 1.0},
		{"at": Vector2(-54.4, 383.8), "level": 6.0, "speed": 1.2},
		{"at": Vector2(-60, 350), "level": 6.0, "speed": 0.5},
	]},
	{"name": "the Merebeck", "width": 20.0, "points": [
		{"at": Vector2(1150, 712), "level": 22.5, "speed": 0.5},
		{"at": Vector2(1147.2, 677.1), "level": 22.4, "speed": 0.5},
		{"at": Vector2(1145.3, 657.9), "level": 22.3, "speed": 0.5},
		{"at": Vector2(1143.4, 642.6), "level": 22.2, "speed": 0.5},
		{"at": Vector2(1141.3, 627.5), "level": 22.2, "speed": 0.5},
		{"at": Vector2(1138.8, 612.5), "level": 22.2, "speed": 0.5},
		{"at": Vector2(1135.6, 598.1), "level": 22.1, "speed": 0.5},
		{"at": Vector2(1131.9, 584.4), "level": 22.1, "speed": 0.5},
		{"at": Vector2(1127.5, 571.3), "level": 22.1, "speed": 0.5},
		{"at": Vector2(1122.5, 558.8), "level": 22.0, "speed": 0.5},
		{"at": Vector2(1115.9, 547.5), "level": 22.0, "speed": 0.5},
		{"at": Vector2(1107.8, 537.5), "level": 21.9, "speed": 0.5},
		{"at": Vector2(1098.1, 528.8), "level": 21.9, "speed": 0.5},
		{"at": Vector2(1086.9, 521.3), "level": 21.9, "speed": 0.5},
		{"at": Vector2(1074.1, 514.5), "level": 21.8, "speed": 0.5},
		{"at": Vector2(1059.7, 508.5), "level": 21.8, "speed": 0.5},
		{"at": Vector2(1043.8, 503.3), "level": 21.8, "speed": 0.5},
		{"at": Vector2(1026.3, 498.8), "level": 21.7, "speed": 0.5},
		{"at": Vector2(1008.8, 494.9), "level": 21.7, "speed": 0.5},
		{"at": Vector2(991.3, 491.8), "level": 21.6, "speed": 0.5},
		{"at": Vector2(969.4, 488.9), "level": 19.0, "speed": 1.1},
		{"at": Vector2(930, 485), "level": 19.0, "speed": 0.5},
	]},
	{"name": "the Tarnrun", "width": 20.0, "points": [
		{"at": Vector2(830, 468), "level": 19.0, "speed": 0.5},
		{"at": Vector2(804.7, 452.3), "level": 18.9, "speed": 0.5},
		{"at": Vector2(790.3, 443.5), "level": 18.8, "speed": 0.5},
		{"at": Vector2(778.4, 436.5), "level": 18.7, "speed": 0.5},
		{"at": Vector2(766.3, 429.5), "level": 18.7, "speed": 0.5},
		{"at": Vector2(753.8, 422.5), "level": 18.6, "speed": 0.5},
		{"at": Vector2(739.7, 416.6), "level": 18.5, "speed": 0.5},
		{"at": Vector2(724.1, 411.9), "level": 18.4, "speed": 0.5},
		{"at": Vector2(706.9, 408.3), "level": 18.4, "speed": 0.5},
		{"at": Vector2(688.1, 405.8), "level": 18.3, "speed": 0.5},
		{"at": Vector2(669.1, 404), "level": 18.2, "speed": 0.5},
		{"at": Vector2(649.7, 403), "level": 18.1, "speed": 0.5},
		{"at": Vector2(630, 402.8), "level": 18.0, "speed": 0.5},
		{"at": Vector2(610, 403.3), "level": 17.9, "speed": 0.5},
		{"at": Vector2(591.3, 403.9), "level": 17.8, "speed": 0.5},
		{"at": Vector2(573.8, 404.6), "level": 17.7, "speed": 0.5},
		{"at": Vector2(557.5, 405.5), "level": 17.7, "speed": 0.5},
		{"at": Vector2(542.5, 406.5), "level": 17.6, "speed": 0.5},
		{"at": Vector2(525, 407.4), "level": 17.5, "speed": 0.5},
		{"at": Vector2(505, 408.1), "level": 17.4, "speed": 0.5},
		{"at": Vector2(482.5, 408.8), "level": 17.3, "speed": 0.5},
		{"at": Vector2(457.5, 409.3), "level": 17.2, "speed": 0.5},
		{"at": Vector2(433.1, 408.4), "level": 17.1, "speed": 0.5},
		{"at": Vector2(409.4, 406.1), "level": 17.0, "speed": 0.5},
		{"at": Vector2(386.3, 402.5), "level": 16.6, "speed": 0.6},
		{"at": Vector2(363.8, 397.5), "level": 14.7, "speed": 0.9},
		{"at": Vector2(340.6, 391.9), "level": 13.4, "speed": 0.8},
		{"at": Vector2(316.9, 385.6), "level": 11.5, "speed": 0.9},
		{"at": Vector2(292.5, 378.8), "level": 9.5, "speed": 0.9},
		{"at": Vector2(267.5, 371.3), "level": 8.6, "speed": 0.7},
		{"at": Vector2(242.5, 364.4), "level": 7.7, "speed": 0.7},
		{"at": Vector2(217.5, 358.1), "level": 7.6, "speed": 0.5},
		{"at": Vector2(192.5, 352.5), "level": 7.5, "speed": 0.5},
		{"at": Vector2(167.5, 347.5), "level": 7.4, "speed": 0.5},
		{"at": Vector2(143.1, 343.8), "level": 7.3, "speed": 0.5},
		{"at": Vector2(119.4, 341.3), "level": 7.2, "speed": 0.5},
		{"at": Vector2(96.3, 340), "level": 6.5, "speed": 0.7},
		{"at": Vector2(73.8, 340), "level": 6.1, "speed": 0.6},
		{"at": Vector2(50.6, 340.6), "level": 6.1, "speed": 0.5},
		{"at": Vector2(26.9, 341.9), "level": 6.1, "speed": 0.5},
		{"at": Vector2(-3.8, 344.4), "level": 6.1, "speed": 0.5},
		{"at": Vector2(-31.9, 347.2), "level": 6.1, "speed": 0.5},
		{"at": Vector2(-60, 350), "level": 6.0, "speed": 0.5},
	]},
	{"name": "the Lower Coldrun", "width": 20.0, "points": [
		{"at": Vector2(-60, 350), "level": 6.0, "speed": 0.5},
		{"at": Vector2(-74.1, 319.1), "level": 5.0, "speed": 0.6},
		{"at": Vector2(-88.1, 288.1), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-101.6, 253.1), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-109.7, 224.4), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-115.6, 195), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-119.4, 165), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-122.2, 135), "level": 5.0, "speed": 0.5},
		{"at": Vector2(-124.1, 105), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-125, 75), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-125, 45), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-124.4, 16.3), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-123.1, -11.3), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-121.3, -37.5), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-118.8, -62.5), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-116.6, -86.3), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-114.7, -108.8), "level": 4.9, "speed": 0.5},
		{"at": Vector2(-113.1, -130), "level": 4.8, "speed": 0.5},
		{"at": Vector2(-111.9, -150), "level": 4.8, "speed": 0.5},
		{"at": Vector2(-110.9, -170.9), "level": 4.8, "speed": 0.5},
		{"at": Vector2(-110.3, -192.8), "level": 4.8, "speed": 0.5},
		{"at": Vector2(-110, -221.6), "level": 4.1, "speed": 0.6},
		{"at": Vector2(-110, -248.3), "level": 4.1, "speed": 0.5},
		{"at": Vector2(-110, -275), "level": 4.0, "speed": 0.5},
	]},
	{"name": "the Mere Outflow", "width": 20.0, "points": [
		{"at": Vector2(-110, -275), "level": 4.0, "speed": 0.5},
		{"at": Vector2(-140, -335), "level": 3.8, "speed": 0.5},
		{"at": Vector2(-170, -395), "level": 3.6, "speed": 0.5},
		{"at": Vector2(-195, -460), "level": 3.4, "speed": 0.5},
		{"at": Vector2(-240, -515), "level": 3.1, "speed": 0.5},
		{"at": Vector2(-300, -565), "level": 2.8, "speed": 0.5},
		{"at": Vector2(-365, -615), "level": 2.5, "speed": 0.5},
		{"at": Vector2(-430, -665), "level": 2.1, "speed": 0.5},
		{"at": Vector2(-500, -715), "level": 1.7, "speed": 0.5},
		{"at": Vector2(-565, -765), "level": 1.2, "speed": 0.6},
		{"at": Vector2(-630, -815), "level": 0.7, "speed": 0.6},
		{"at": Vector2(-695, -865), "level": 0.3, "speed": 0.5},
		{"at": Vector2(-760, -915), "level": 0.0, "speed": 0.5},
	]},
]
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

# The notice board in Coldrun's market, the signpost outside the Charter Gate,
# and the signposts at the Old Watch: each is drawn by zone_town.gd and made
# readable by zone_readables.gd (a right-click opens its text, a dialogue tree
# in data/dialogue_definitions.gd under the same name). "at" is a map point,
# "yaw" the way its face looks (a map yaw), "size" the box a click lands on
# (wide, tall, deep), "label" how high its name floats. A signpost's boards
# point along its road, towards the map point "toward"; "model" is the post drawn
# and "turn" how it is turned so the right picture points that way (ZoneProps
# .signpost): mountains west to the barrow's hills, a pine north to the wood, a
# barred gate east to the Wraith Gate, a skull south to the gnolls, and at
# Coldrun's gate the anchor back into the town.
const NOTICE_BOARD := Vector2(-831, -745)
# A signpost's click box. Its boards reach 1.2 m from the post (ZoneProps.signpost)
# and each post is turned its own way, so the box is square and covers a board
# at any turn.
const SIGNPOST_BOX := Vector3(2.6, 2.7, 2.6)
const READABLES := [
	{"name": "Notice Board", "at": NOTICE_BOARD, "yaw": 0.0, "size": Vector3(2.7, 2.65, 0.8), "label": 2.9},
	{"name": "Harbour Road Signpost", "at": Vector2(-716, -668), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-600, -625), "model": "signpost_town", "turn": PI},
	{"name": "East Road Signpost", "at": Vector2(TOWN_HALF + 16, 7), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(200, 14), "model": "signpost_wild", "turn": PI * 0.5},
	{"name": "North Road Signpost", "at": Vector2(7, TOWN_HALF + 16), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(14, 200), "model": "signpost_weathered", "turn": 0.0},
	{"name": "West Track Signpost", "at": Vector2(-TOWN_HALF - 16, -6), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-200, -12), "model": "signpost_wild", "turn": 0.0},
	{"name": "South Road Signpost", "at": Vector2(-7, -TOWN_HALF - 16), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0,
		"toward": Vector2(-14, -200), "model": "signpost_weathered", "turn": PI * 0.5},
]

# How many times a basin's corners are cut into a curve.
const BASIN_ROUNDING := 3

static var _outlines: Array[PackedVector2Array] = []


# A basin's edge as a closed polygon: its corners rounded (Chaikin's corner
# cutting, its two ends kept, so the side along the ridge's foot stays straight).
static func basin_outline(basin: Dictionary) -> PackedVector2Array:
	return _cut_corners(PackedVector2Array(basin["points"]), BASIN_ROUNDING)


# Every basin's edge, rounded once and kept.
static func basin_outlines() -> Array[PackedVector2Array]:
	if _outlines.is_empty():
		for basin in BASINS:
			_outlines.append(basin_outline(basin))
	return _outlines


# Whether a point is on the walkable side of the edge: in a basin, or in the
# pass between them. (The ridge's crest is neither; nothing stands there.)
static func inside(p: Vector2) -> bool:
	if absf(p.x - PASS_X) <= PASS_HALF_WIDTH and p.y >= PASS_SOUTH and p.y <= PASS_NORTH:
		return true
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


# A road's corners rounded into a curve (Chaikin's corner cutting, twice), its
# two ends kept where they are.
static func road_points(road: Dictionary) -> PackedVector2Array:
	return _cut_corners(PackedVector2Array(road["points"]), 2)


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
