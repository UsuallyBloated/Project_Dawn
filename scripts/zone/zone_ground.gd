@tool
class_name ZoneGround
extends RefCounted

# What kind of ground lies where in the valley: one kind for every 10 m point
# of the plate (data/valley/kinds.bin, made by tools/import_valley.py from the
# art agent's areas). The trees (zone_flora.gd), the grass (zone_grass.gd) and
# the ground's paint (tools/author_terrain.gd) all read it, so a wood's floor,
# its trees and its thin grass always lie in the same place.

const PATH := "res://data/valley/kinds.bin"
const SIDE := 401
const CELL := 10.0
const HALF := 2000.0

# LOCKSTEP by hand with tools/import_valley.py KINDS: the row number is the
# byte in the file. "paint" and "strength" are the ground's colour (none:
# bare turf) and "surface" what it is made of (the share of each of
# assets/materials/terrain.gdshader's surfaces: dirt, forest floor, dry grass;
# scree, sand, tilled field); "grass" [the share of the turf's grass it keeps, how dry]; "grows"
# what is scattered on it, so many things a hectare, "clumping" as in
# ZoneLayout.SCATTER; "wood" a wood's floor.
const KINDS := [
	{"name": "plain", "grass": [1.0, 0.0], "per_hectare": 2.0, "clumping": 0.7, "grows": {"broadleaf": 1.0, "bush": 3.0, "boulder": 0.6}},
	{"name": "meadow", "grass": [1.0, 0.0], "per_hectare": 2.6, "clumping": 0.7, "grows": {"broadleaf": 2.4, "bush": 3.0, "boulder": 0.3}},
	{"name": "pinewood", "paint": ZoneLayout.COLOR_FOREST_FLOOR, "strength": 0.94, "surface": [Color(0, 1, 0), Color(0, 0, 0)], "grass": [0.2, 0.0], "wood": true,
		"per_hectare": 92.0, "clumping": 0.25, "grows": {"pine": 6.0, "tall_pine": 2.5, "dead_tree": 0.25, "bush": 0.6, "boulder": 0.3}},
	{"name": "dark_wood", "paint": ZoneLayout.COLOR_FOREST_FLOOR, "strength": 0.96, "surface": [Color(0, 1, 0), Color(0, 0, 0)], "grass": [0.12, 0.0], "wood": true,
		"per_hectare": 62.0, "clumping": 0.2, "grows": {"dark_tree": 4.0, "tall_pine": 2.0, "dead_tree": 1.0, "bush": 0.8, "boulder": 0.4}},
	{"name": "birch_scrub", "paint": ZoneLayout.COLOR_FOREST_FLOOR, "strength": 0.35, "surface": [Color(0.25, 0.75, 0), Color(0, 0, 0)], "grass": [0.7, 0.1],
		"per_hectare": 34.0, "clumping": 0.45, "grows": {"broadleaf": 4.0, "bush": 5.0, "scrub": 1.0, "boulder": 0.5}},
	{"name": "heath", "paint": Color(0.41, 0.42, 0.24), "strength": 0.55, "surface": [Color(0.1, 0.2, 0.7), Color(0, 0, 0)], "grass": [0.75, 0.35],
		"per_hectare": 9.0, "clumping": 0.55, "grows": {"scrub": 5.0, "bush": 2.0, "boulder": 1.2, "pine": 0.5}},
	{"name": "dry_steppe", "paint": ZoneLayout.COLOR_DRY_GRASS, "strength": 0.7, "surface": [Color(0, 0, 1), Color(0, 0, 0)], "grass": [0.7, 1.0],
		"per_hectare": 5.0, "clumping": 0.65, "grows": {"scrub": 5.0, "boulder": 2.0}},
	{"name": "gravel", "paint": Color(0.60, 0.59, 0.56), "strength": 0.9, "surface": [Color(0, 0, 0), Color(1, 0, 0)], "grass": [0.05, 0.6],
		"per_hectare": 13.0, "clumping": 0.5, "grows": {"boulder": 6.0, "scrub": 1.6, "dead_tree": 0.3}},
	{"name": "bare_rock", "paint": ZoneLayout.COLOR_PLATEAU_STONE, "strength": 0.85, "surface": [Color(0, 0, 0), Color(1, 0, 0)], "grass": [0.12, 0.4],
		"per_hectare": 5.0, "clumping": 0.55, "grows": {"boulder": 4.0, "scrub": 1.2, "pine": 0.5}},
	{"name": "bog", "paint": Color(0.24, 0.25, 0.16), "strength": 0.8, "surface": [Color(0.55, 0.45, 0), Color(0, 0, 0)], "grass": [0.6, 0.5],
		"per_hectare": 9.0, "clumping": 0.5, "grows": {"dead_tree": 2.0, "bush": 3.0, "scrub": 2.0}},
	{"name": "bone_ground", "paint": ZoneLayout.COLOR_BONE_DUST, "strength": 0.72, "surface": [Color(0.35, 0, 0), Color(0.65, 0, 0)], "grass": [0.2, 0.8],
		"per_hectare": 26.0, "clumping": 0.3, "grows": {"bones": 4.0, "skeleton": 4.4, "dead_tree": 0.8, "boulder": 0.6}},
	{"name": "sick_ground", "paint": ZoneLayout.COLOR_SICK_GROUND, "strength": 0.88, "surface": [Color(0.3, 0.7, 0), Color(0, 0, 0)], "grass": [0.0, 0.0],
		"per_hectare": 9.0, "clumping": 0.2, "grows": {"dead_tree": 2.0, "skeleton": 2.0}},
	{"name": "trodden", "paint": ZoneLayout.COLOR_CAMP_DIRT, "strength": 0.72, "surface": [Color(1, 0, 0), Color(0, 0, 0)], "grass": [0.08, 0.3], "per_hectare": 0.0, "clumping": 0.0, "grows": {}},
	{"name": "old_paving", "paint": ZoneLayout.COLOR_COBBLE, "strength": 0.6, "surface": [Color(0, 0, 0), Color(1, 0, 0)], "grass": [0.25, 0.3], "per_hectare": 0.0, "clumping": 0.0, "grows": {}},
]
# How far the border between two kinds wanders from the grid's straight lines
# (metres, and its wave), so no edge shows its ten-metre steps.
const WANDER := 7.0
const WANDER_WAVE := 34.0

# Turf grows in patches over the open gravel and the bare rock (rows of KINDS):
# where a noise TURF_WAVE metres broad is high, the ground is plain turf, its
# paint and its grass with it. [from, full], the noise 0 to 1. What is scattered
# (kind_at) stays the gravel's, so no rock or tree moves with a patch.
const PLAIN := 0
const GRAVEL := 7
const BARE_ROCK := 8
const TURF_WAVE := 90.0
const TURF_ON_GRAVEL := Vector2(0.44, 0.60)
const TURF_ON_ROCK := Vector2(0.52, 0.68)

static var _grid := PackedByteArray()
static var _wander: FastNoiseLite
static var _turf: FastNoiseLite


static func _ready_grid() -> bool:
	if _grid.is_empty():
		_wander = FastNoiseLite.new()
		_wander.seed = 1847
		_wander.frequency = 1.0 / WANDER_WAVE
		_turf = FastNoiseLite.new()
		_turf.seed = 1848
		_turf.frequency = 1.0 / TURF_WAVE
		_turf.fractal_octaves = 4
		_grid = FileAccess.get_file_as_bytes(PATH)
		if _grid.size() != SIDE * SIDE:
			push_error("ZoneGround: %s is not %d x %d points" % [PATH, SIDE, SIDE])
			_grid.resize(SIDE * SIDE)
	return true


# The kind (a row of KINDS) at a map point.
static func kind_at(p: Vector2) -> int:
	_ready_grid()
	var q := p + Vector2(_wander.get_noise_2d(p.x, p.y), _wander.get_noise_2d(p.y + 517.0, p.x)) * WANDER * 2.0
	var j := clampi(roundi((q.x + HALF) / CELL), 0, SIDE - 1)
	var i := clampi(roundi((HALF - q.y) / CELL), 0, SIDE - 1)
	return _grid[i * SIDE + j]


# How much of each kind lies about a map point: [kind, share] for the four
# points round it and the turf that has grown over them, the shares adding to 1.
static func mix_at(p: Vector2) -> Array:
	_ready_grid()
	var q := p + Vector2(_wander.get_noise_2d(p.x, p.y), _wander.get_noise_2d(p.y + 517.0, p.x)) * WANDER * 2.0
	var u := clampf((q.x + HALF) / CELL, 0.0, SIDE - 1.001)
	var v := clampf((HALF - q.y) / CELL, 0.0, SIDE - 1.001)
	var j := int(u)
	var i := int(v)
	var s := u - j
	var t := v - i
	var at := i * SIDE + j
	var out := [[_grid[at], (1.0 - s) * (1.0 - t)], [_grid[at + 1], s * (1.0 - t)], [_grid[at + SIDE], (1.0 - s) * t], [_grid[at + SIDE + 1], s * t]]
	var turf := _turf.get_noise_2d(p.x, p.y) * 0.5 + 0.5
	var grown := 0.0
	for m: Array in out:
		if m[0] == GRAVEL or m[0] == BARE_ROCK:
			var span := TURF_ON_GRAVEL if m[0] == GRAVEL else TURF_ON_ROCK
			var over: float = m[1] * smoothstep(span.x, span.y, turf)
			m[1] -= over
			grown += over
	if grown > 0.0:
		out.append([PLAIN, grown])
	return out


# How much grass a map point keeps (x, 0 to 1) and how dry it is (y).
static func grass_at(p: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for m: Array in mix_at(p):
		var rule: Array = KINDS[m[0]]["grass"]
		out += Vector2(rule[0], rule[1]) * float(m[1])
	return out


static func in_wood(p: Vector2) -> bool:
	return KINDS[kind_at(p)].get("wood", false)


# Every grid point of a kind, as map points.
static func points_of(kind: int) -> PackedVector2Array:
	_ready_grid()
	var out := PackedVector2Array()
	for at in _grid.size():
		if _grid[at] == kind:
			out.append(Vector2((at % SIDE) * CELL - HALF, HALF - (at / SIDE) * CELL))
	return out
