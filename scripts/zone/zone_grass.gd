class_name ZoneGrass
extends Node3D

# The zone's undergrowth: grass, flowers, ferns and mushrooms (painted models,
# SceneryModels) grown only round the camera, a CELL-metre square at a time,
# and faded out by distance. A square grows the same tufts every time (its own dice, seeded by
# where it is), so every client sees the same grass and a square dropped and
# grown again comes back as it was. The grass never touches ZoneFlora's dice,
# so no tree moves for it.
#
# Where it grows and how thick is data/zone_layout.gd's (GRASS_PER_M2,
# GRASS_PATCHES); it keeps off the ground the flora keeps off
# (ZoneFlora.is_blocked). Drawn only: grass blocks nothing, hides no body worth
# hiding, and is not in the obstacle data. Nothing grows while there is no
# camera (headless tools call grow_cell themselves).

const CELL := 32.0
# Tufts fade out towards this distance from the camera (metres; the last eighth
# of it, scenery.gdshaderinc's LOD_FADE).
const RANGE := 60.0
# A square is grown when its middle comes within RANGE plus this of the
# camera, and dropped past RANGE plus DROP_MARGIN (so standing on a square's
# edge does not grow and drop it over and over).
const GROW_MARGIN := 24.0
const DROP_MARGIN := 40.0
# Working out where a square's tufts go is 10 to 30 ms of arithmetic, so it is
# done a slice at a time: this long a frame, and longer while many squares wait
# (the first seconds in the world, or a port). Not on a worker thread: the
# layout's constant tables are not safe to read from two threads at once (a
# read-only Dictionary hands out one shared scratch value).
const SLICE_USEC := 1500
const BUSY_SLICE_USEC := 5000
const BUSY_FROM := 10
# The throws made between two looks at the clock.
const THROWS_A_LOOK := 24
# A square draws at most this many different plants.
const VARIANTS_PER_CELL := 10
# What grows on each kind of ground: [the model, its variant, its share of the
# throws]. Grass 1 to 3 is meadow grass, 4 goes to seed, 5 clover, 6 daisies,
# 7 buttercups and cornflowers, 8 straw, 9 sedge.
const MEADOW := [["grass", 1, 3.0], ["grass", 2, 4.0], ["grass", 3, 2.5], ["grass", 5, 1.5], ["grass", 4, 0.7]]
const FLOWERS := [["grass", 6, 2.0], ["grass", 7, 1.6], ["grass", 2, 2.0], ["grass", 5, 1.0]]
const DRY := [["grass", 8, 4.0], ["grass", 4, 1.2], ["grass", 9, 0.8], ["grass", 1, 1.0]]
const WOOD := [["fern", 1, 2.2], ["fern", 2, 1.2], ["mushrooms", 1, 0.5], ["grass", 5, 1.6], ["grass", 1, 1.0]]
# Plants drawn in another tone than they were painted in.
const TINTS := {"grass:8": Color(0.60, 0.68, 0.58), "grass:4": Color(0.74, 0.80, 0.70),
	"fern:1": Color(0.62, 0.50, 0.42), "fern:2": Color(0.56, 0.47, 0.40)}
# Under the trees everything stands in their shade.
const WOOD_SHADE := 0.62
# How dry the ground must be before straw grows on it, and to grow nothing else.
const STRAW_FROM := 0.15
const STRAW_FULL := 0.85
# The ground patches that are a wood's floor (ZoneLayout.GROUND_PATCHES).
const WOODS := ["the Greywood", "the Spider Copse"]
# Flowers come in drifts: where this noise (metres a wave) runs over FLOWER_FROM.
const FLOWER_WAVE := 26.0
const FLOWER_FROM := 0.60
const SCALE := Vector2(0.8, 1.35)
const SINK := 0.02
# The ground follows the terrain shader (assets/materials/terrain.gdshader):
# grass-green low, tan by TINT_TOP metres up (its tint_top), so the grass dries
# as it climbs and keeps HIGH_SHARE of itself at the top; where a slope turns
# to rock (the cosine of its angle from ROCK_FROM down to ROCK_FULL, the
# shader's numbers) it thins to nothing.
const TINT_TOP := 110.0
const HIGH_SHARE := 0.5
const ROCK_FROM := 0.80
const ROCK_FULL := 0.60
# A camp's worn ground (ZoneLayout.SITE_GROUND) keeps this much grass, fading
# in over this share of its radius.
const WORN_SHARE := 0.08
const WORN_FEATHER := 0.3

@export var terrain_path := NodePath("../TerrainMesh")
@export var flora_path := NodePath("../Flora")

static var _drifts: FastNoiseLite
static var _thickness: FastNoiseLite

var _terrain: TerrainMesh
var _flora: ZoneFlora
# The squares grown, by cell: the node holding their MultiMeshes.
var _grown: Dictionary = {}
var _camera_cell := Vector2i(1 << 30, 0)
var _queue: Array[Vector2i] = []
# The square being worked out (_begin), or empty.
var _job: Dictionary = {}


func _ready() -> void:
	_terrain = get_node_or_null(terrain_path) as TerrainMesh
	_flora = get_node_or_null(flora_path) as ZoneFlora


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _terrain == null or _flora == null:
		return
	var at := camera.global_position - _terrain.global_position
	var cell := Vector2i(int(floor(at.x / CELL)), int(floor(at.z / CELL)))
	if cell != _camera_cell:
		_camera_cell = cell
		_replan(Vector2(at.x, at.z))
	var until := Time.get_ticks_usec() + (BUSY_SLICE_USEC if _queue.size() >= BUSY_FROM else SLICE_USEC)
	while Time.get_ticks_usec() < until:
		if _job.is_empty():
			if _queue.is_empty():
				return
			var next: Vector2i = _queue.pop_front()
			if _grown.has(next):
				continue
			_job = _begin(next)
		if not _work(_job, THROWS_A_LOOK):
			continue
		var done: Vector2i = _job["cell"]
		# The camera may have left while it grew.
		if not _grown.has(done) and _middle(done).distance_to(Vector2(at.x, at.z)) <= RANGE + DROP_MARGIN:
			_add(done, _hang(_job))
		_job = {}
		return


# Whether every square round the camera has grown (the zone camera waits for it).
func settled() -> bool:
	return _queue.is_empty() and _job.is_empty()


# What to grow and drop for a camera at `at` (world x, z under the terrain).
func _replan(at: Vector2) -> void:
	for cell in _grown.keys():
		if _middle(cell).distance_to(at) > RANGE + DROP_MARGIN:
			(_grown[cell] as Node).queue_free()
			_grown.erase(cell)
	_queue.clear()
	var reach := int(ceil((RANGE + GROW_MARGIN) / CELL))
	var wanted: Array = []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := _camera_cell + Vector2i(dx, dz)
			var d := _middle(cell).distance_to(at)
			if d <= RANGE + GROW_MARGIN and not _grown.has(cell):
				wanted.append([d, cell])
	wanted.sort_custom(func(a, b): return a[0] < b[0])
	for w in wanted:
		_queue.append(w[1])


func _middle(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL, (cell.y + 0.5) * CELL)


func _add(cell: Vector2i, square: Node3D) -> void:
	_grown[cell] = square
	add_child(square)


# One square's grass: a node at the square's middle holding a MultiMesh per
# variant, in a fixed order. Empty (no children) where nothing grows. Its meta
# "tufts" is where every tuft stands (world positions), for
# tools/check_zone_scenery.gd: a MultiMesh cannot be read back headless.
func grow_cell(cell: Vector2i) -> Node3D:
	var job := _begin(cell)
	_work(job, job["left"])
	return _hang(job)


# The start of a square's work: its dice, the patches that reach it, how many
# throws are left, and what has grown so far ("plants": a plant, "model:variant",
# to its MultiMesh buffer; "tufts").
func _begin(cell: Vector2i) -> Dictionary:
	_make_noises()
	var mid := _middle(cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("grass %d,%d" % [cell.x, cell.y])
	return {"cell": cell, "rng": rng, "patches": _patches_near(mid),
		"origin": Vector3(mid.x, _terrain.height_at(mid.x, mid.y), mid.y),
		"left": int(CELL * CELL * ZoneLayout.GRASS_PER_M2),
		"plants": {}, "tufts": PackedVector3Array()}


# Makes up to `throws` more of a square's throws; true when none are left.
func _work(job: Dictionary, throws: int) -> bool:
	var cell: Vector2i = job["cell"]
	var rng: RandomNumberGenerator = job["rng"]
	var patches: Array = job["patches"]
	var origin: Vector3 = job["origin"]
	var by_plant: Dictionary = job["plants"]
	var tufts: PackedVector3Array = job["tufts"]
	var count := mini(throws, job["left"])
	job["left"] -= count
	for i in count:
		# Every throw first, as the flora does, so a change of rule thins the
		# grass without moving the rest.
		var w := Vector2(cell.x * CELL + rng.randf() * CELL, cell.y * CELL + rng.randf() * CELL)
		var keep := rng.randf()
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(SCALE.x, SCALE.y)
		var tint := rng.randf_range(0.82, 1.1)
		var p := ZoneLayout.to_map_xz(w)
		var share := _share(p, patches)
		# Thick in the middle of a drift, thin and low at its edge, none
		# between drifts.
		var drift := _drift(w)
		share.x *= drift
		# The patch and the drift alone already say no: skip reading the ground.
		if keep >= share.x:
			continue
		s *= lerpf(0.6, 1.08, drift)
		var slope := _terrain.slope_at(w.x, w.y)
		if slope > ZoneFlora.MAX_SLOPE or _flora.is_blocked(p):
			continue
		var ground := _terrain.height_at(w.x, w.y)
		if ZoneLayout.water_level_over(p, ground) > -INF or ZoneLayout.on_shore(p):
			continue
		var high := clampf(ground / TINT_TOP, 0.0, 1.0)
		var rock := smoothstep(ROCK_FROM, ROCK_FULL, 1.0 / sqrt(1.0 + slope * slope))
		if keep >= share.x * lerpf(1.0, HIGH_SHARE, high) * (1.0 - rock):
			continue
		share.y = maxf(share.y, high)
		var y := ground - SINK * s
		var wood := _in_wood(p)
		var plant := _pick(pick, w, share.y, wood)
		if not by_plant.has(plant):
			by_plant[plant] = PackedFloat32Array()
		var colour: Color = TINTS.get(plant, Color.WHITE) * (tint * (WOOD_SHADE if wood else 1.0))
		var c := cos(yaw) * s
		var n := sin(yaw) * s
		# A MultiMesh's own layout: the transform's three rows, then the custom
		# colour (foliage.gdshader's tint). Appended where it lies: a cast or a
		# variable of the array's own type would be a copy.
		by_plant[plant].append_array(PackedFloat32Array([
			c, 0.0, n, w.x - origin.x,
			0.0, s, 0.0, y - origin.y,
			-n, 0.0, c, w.y - origin.z,
			colour.r, colour.g, colour.b, 1.0]))
		tufts.append(_terrain.position + Vector3(w.x, y, w.y))
	job["tufts"] = tufts
	return job["left"] <= 0


# A finished square as nodes.
func _hang(plan: Dictionary) -> Node3D:
	var square := Node3D.new()
	square.name = "Grass_%d_%d" % [plan["cell"].x, plan["cell"].y]
	square.position = _terrain.position + (plan["origin"] as Vector3)
	var plants: Array = plan["plants"].keys()
	plants.sort()
	for plant in plants:
		var buffer: PackedFloat32Array = plan["plants"][plant]
		var model: String = plant.get_slice(":", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = SceneryModels.dressed(model, int(plant.get_slice(":", 1)), "near", 0.0, RANGE, Vector2.ZERO)
		mm.instance_count = buffer.size() / 16
		mm.buffer = buffer
		var mmi := MultiMeshInstance3D.new()
		mmi.name = plant.replace(":", "_")
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = RANGE + CELL
		square.add_child(mmi)
	square.set_meta("tufts", plan["tufts"])
	return square


# The two noises.
static func _make_noises() -> void:
	if _drifts != null:
		return
	_thickness = FastNoiseLite.new()
	_thickness.seed = 1847
	_thickness.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_thickness.fractal_octaves = 3
	_thickness.frequency = 1.0 / ZoneLayout.GRASS_DRIFT_WAVE
	_drifts = FastNoiseLite.new()
	_drifts.seed = 6007
	_drifts.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_drifts.frequency = 1.0 / FLOWER_WAVE


# Which plant a throw (0 to 1) grows at a world spot: by the ground there, how
# dry it is (0 to 1), and the drifts the flowers come in.
static func _pick(throw: float, w: Vector2, dry: float, wood: bool) -> String:
	var kinds := MEADOW
	# The throw's own last digits say whether a half dry spot grows straw.
	if wood:
		kinds = WOOD
	elif fposmod(throw * 97.0, 1.0) < smoothstep(STRAW_FROM, STRAW_FULL, dry):
		kinds = DRY
	elif _drifts.get_noise_2d(w.x, w.y) * 0.5 + 0.5 > FLOWER_FROM:
		kinds = FLOWERS
	var total := 0.0
	for k in kinds:
		total += k[2]
	var left := throw * total
	for k in kinds:
		left -= k[2]
		if left <= 0.0:
			return "%s:%d" % [k[0], k[1]]
	return "%s:%d" % [kinds[0][0], kinds[0][1]]


# How thick the grass stands at a world spot, 0 (open turf) to 1 (the middle of
# a drift).
static func _drift(w: Vector2) -> float:
	# The noise is symmetric about 0 and mostly within 0.45 of it.
	var n := _thickness.get_noise_2d(w.x, w.y) / 0.9 + 0.5
	return smoothstep(1.0 - ZoneLayout.GRASS_DRIFT, 1.0 - ZoneLayout.GRASS_DRIFT + 0.22, n)


static func _in_wood(p: Vector2) -> bool:
	for patch in ZoneLayout.GROUND_PATCHES:
		if patch["name"] not in WOODS:
			continue
		if patch.has("rect") and (patch["rect"] as Rect2).has_point(p):
			return true
		if patch.has("center") and p.distance_to(patch["center"]) < float(patch["radius"]):
			return true
	return false


# The grass patches that may reach a square whose middle is `mid` (world x, z),
# and the camps' worn ground: each as [the patch (a rect, or a center and a
# radius), its share, whether it is dry, its feather].
func _patches_near(mid: Vector2) -> Array:
	var p := ZoneLayout.to_map_xz(mid)
	var reach := CELL * 0.75
	var out: Array = []
	for patch in ZoneLayout.GROUND_PATCHES:
		var rule = ZoneLayout.GRASS_PATCHES.get(patch["name"])
		if rule == null:
			continue
		var feather: float = patch["feather"]
		if patch.has("rect"):
			if not (patch["rect"] as Rect2).grow(reach).has_point(p):
				continue
		elif p.distance_to(patch["center"]) > float(patch["radius"]) + reach:
			continue
		out.append([patch, float(rule[0]), bool(rule[1]), feather])
	for site_name in ZoneLayout.SITE_GROUND:
		var at: Vector2 = ZoneLayout.SITES[site_name]
		var radius: float = ZoneLayout.SITE_GROUND[site_name][0]
		if p.distance_to(at) <= radius + reach:
			out.append([{"center": at, "radius": radius}, WORN_SHARE, false, radius * WORN_FEATHER])
	return out


# How much grass a map point keeps (x, 0 to 1) and how dry it is (y).
static func _share(p: Vector2, patches: Array) -> Vector2:
	var share := 1.0
	var dry := 0.0
	for entry in patches:
		var patch: Dictionary = entry[0]
		var inside: float
		if patch.has("rect"):
			var r: Rect2 = patch["rect"]
			inside = minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))
		else:
			inside = float(patch["radius"]) - p.distance_to(patch["center"])
		if inside <= 0.0:
			continue
		var w := clampf(inside / maxf(entry[3], 0.001), 0.0, 1.0)
		share = lerpf(share, entry[1], w)
		if entry[2]:
			dry = maxf(dry, w)
	return Vector2(share, dry)
