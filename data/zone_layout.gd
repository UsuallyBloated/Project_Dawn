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


# The town wall's line: a square this far from the origin on each side (100 m
# wall to wall since 2026-11-30; it was 180). LOCKSTEP by hand with the
# server's gate test (`world/obstacles_content.rs`, the wall it walks) and its
# safe area (`data/safe_areas.toml`, which stays inside the walls).
const TOWN_HALF := 50.0
# Where the four streets meet the square: each road is painted from here out
# through its gate, so the street and the road are one line.
const SQUARE_EDGE := 10.0
# Just outside a gate: a road keeps to its gate's line this far out before it
# bends, so the rounding of the first bend does not pull it across a pier.
const GATE_RUNOUT := TOWN_HALF + 14.0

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
		# East of Bat Hollow, straight through the pass (it is 60 m wide), then
		# east round the Broken Crypt's bowl and up the arm to the door.
		Vector2(0, SQUARE_EDGE), Vector2(0, TOWN_HALF), Vector2(0, GATE_RUNOUT), Vector2(70, 250), Vector2(100, 430), Vector2(50, 610), Vector2(0, 730), Vector2(0, 770),
		Vector2(0, 1030), Vector2(40, 1046), Vector2(150, 1070), Vector2(265, 1160), Vector2(305, 1260),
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
	{"name": "the town", "center": Vector2(0, 0), "radius": 76.0, "color": COLOR_TOWN_GROUND,
		"feather": 22.0, "strength": 0.9, "mottle": 0.2},
	{"name": "the square", "center": Vector2(0, 0), "radius": 14.0, "color": COLOR_COBBLE,
		"feather": 3.0, "strength": 0.9, "mottle": 0.5},
]

# --- Sites -------------------------------------------------------------------------

# Where each set piece stands. The camps' names are the first words of the
# server camps' `desc` lines in zone_camps.toml; the author's report measures
# each against its camp's spawns.
const SITES := {
	"Bonepile": Vector2(-220, 120),
	"Wolf Run": Vector2(280, -200),
	"Rat Warrens": Vector2(150, 120),
	"Shallow Graves": Vector2(400, 330),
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
# The pass through the ridge: its floor's half width and where it runs (east of
# its middle, and north of the town at its two mouths, map values like all here).
const PASS_X := 0.0
const PASS_HALF_WIDTH := 30.0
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
const GRASS_PER_M2 := 0.1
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
]
# Nor inside the town's walls, nor on the open ground just outside them (the
# wall's corners are 71 m from the middle).
const TOWN_CLEARING := 110.0

# --- Large rocks -------------------------------------------------------------------

# Crags stood by hand (scripts/zone/zone_flora.gd stands them; the models are
# tools/blender/gen_rocks.py's crag variants, 7 to 19 m high at scale 1). "at"
# is a map point, "yaw" a map turn in degrees, "scale" its size, "sink" extra
# metres into the ground (on a slope, so its low side is not left in the air).
# Each is one solid on both sides: it stops a body, blocks a spell and a mob's
# sight, and is never stood on.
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
	# about 28 m.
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
]

# --- Water ------------------------------------------------------------------------

# Still water. Each entry repeats its [[lake]] in data/terrain_features.toml:
# "center" (a map point), "level" (the height of its surface) and "radius"
# (its shore's, before the outline's wobble). The terrain author digs the bed
# and levels the shore; scripts/zone/zone_water.gd lays the surface over every
# grid cell near it that has ground below the level, and nothing grows under
# it. The server knows the bed only: nobody swims yet.
const WATERS := [
	{"name": "Scar Tarn", "center": Vector2(890, 478), "level": 29.0, "radius": 75.0},
]
# A water's surface is looked for this far past its radius (the outline wobbles
# and the blend beyond the shore can dip under the level). The server's
# `water::WATER_REACH`.
const WATER_REACH := 1.9
# How far under the surface a floating body's feet ride: water shallower than
# this is waded, deeper is swum. The server's `water::FLOAT_DRAFT`.
const FLOAT_DRAFT := 1.3


# The level of the water standing over a map point whose ground is `ground`,
# or -INF where the point is dry.
static func water_level_over(p: Vector2, ground: float) -> float:
	for water in WATERS:
		if ground < float(water["level"]) and p.distance_to(water["center"]) <= float(water["radius"]) * WATER_REACH:
			return water["level"]
	return -INF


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

# The notice board in the square and the signpost outside each gate: each is
# drawn by zone_town.gd and made readable by zone_readables.gd (a right-click
# opens its text, a dialogue tree in data/dialogue_definitions.gd under the
# same name). "at" is a map point, "yaw" the way its face looks (a map yaw),
# "size" the box a click lands on (wide, tall, deep), "label" how high its name
# floats.
const NOTICE_BOARD := Vector2(-6.6, 6.4)
# A signpost's click box. Its boards reach 1.2 m from the post (ZoneProps.signpost)
# and each post is turned its own way, so the box is square and covers a board
# at any turn.
const SIGNPOST_BOX := Vector3(2.6, 2.7, 2.6)
const READABLES := [
	{"name": "Notice Board", "at": NOTICE_BOARD, "yaw": -PI * 0.25, "size": Vector3(2.7, 2.65, 0.8), "label": 2.9},
	{"name": "East Road Signpost", "at": Vector2(TOWN_HALF + 16, 7), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0},
	{"name": "North Road Signpost", "at": Vector2(7, TOWN_HALF + 16), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0},
	{"name": "West Track Signpost", "at": Vector2(-TOWN_HALF - 16, -6), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0},
	{"name": "South Road Signpost", "at": Vector2(-7, -TOWN_HALF - 16), "yaw": 0.0, "size": SIGNPOST_BOX, "label": 3.0},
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
