class_name RowboatModel
extends Node3D

# The rowboat (docs/design/vehicles.md), as VehicleModel draws the kind
# "rowboat" of data/vehicle_definitions.gd. The boat is the art agent's, the
# blue one moored about Coldrun's harbour (assets/models/pieces), without the
# pair of oars that lies along its thwarts there: here they are on their locks,
# and pull while it is under way. What is added is what a helm needs, cut from
# the boat's own planks: a bench in the stern, a rudder and its tiller, and a
# pole with a ship's lantern, lit at dusk with the town's. The origin is the
# hull's base, which rides the kind's draft under the water, and the bow points
# at -Z. No collider: the server's hull rule decides where it goes.

const BOAT := "rowboat_moored_blue"
const OAR := "boat_oar"
const LANTERN := "wall_lantern_ship"
# The boat's own model floats at its origin with its bow at +Z. It stands a
# little forward of the hull's middle, which puts its thwarts behind the rows of
# seats and leaves the rudder room inside the hull's circles.
const FORWARD := 0.08
# Parts of that model, as the boxes they fill in its own frame: the pair of oars
# lying in it; the bailer, which stands where a rider's feet go, and how far it is
# moved to be out of the way, under the middle thwart; and the after thwart, the
# plank everything added is cut from.
const SHIPPED_OARS := AABB(Vector3(0.22, 0.335, -1.2), Vector3(0.33, 0.065, 2.71))
const BAILER := AABB(Vector3(-0.46, 0.05, 0.38), Vector3(0.30, 0.18, 0.46))
const BAILER_STOWED := Vector3(0.31, 0.0, -0.51)
const THWART := AABB(Vector3(-0.70, 0.285, -1.34), Vector3(1.40, 0.06, 0.26))

# The oars: strokes a second flat out, how far the blades sweep fore and aft of
# the lock (radians), how fast they take up the stroke and come to rest (a
# second each way), and the share of the kind's speed under which the boat is
# not being rowed (a river's current alone never reaches it, so a boat that only
# drifts keeps its oars still).
const STROKE_HZ := 0.7
const SWEEP := 0.55
const EASE := 2.0
const OAR_WAY := 0.25
# Where a blade rides, m over the water (under it, when negative): at rest, on
# the pull and on the way back.
const REST_OVER := 0.2
const PULL_OVER := -0.12
const RETURN_OVER := 0.25
# The top of the gunwale amidships, where the locks stand, over the hull's base;
# how thick an oar is; how much longer than the piece the oars are drawn, how far
# out of the lock their middles are, and how far out their blades'.
const LOCK := Vector3(0.827, 0.755, 0.0)
const OAR_THICK := 0.054
const OAR_LONG := 1.35
const OAR_OUT := 0.95
const BLADE_OUT := 1.91

# The lantern's light after dark: how far it reaches and how bright it is.
const LAMP_RANGE := 5.5
const LAMP_NIGHT := 1.3

# How fast it goes, as a share of its speed (VehicleModel hands it on).
var way := 0.0
# The oars, each a pivot in its lock (what turns it out over the water, and the
# middle of its blade under that), and which side each is on.
var oars: Array[Node3D] = []

var _sides: Array[float] = []
# Each oar about its own length: flat, or its blade squared to the water.
var _looms: Array[Node3D] = []
# Where the oars are in their stroke (radians), how far they have taken it up (0
# at rest, 1 pulling), and how far a blade is lowered at rest, in the middle of
# the pull and in the middle of the way back.
var _stroke := 0.0
var _pull := 0.0
var _rest_dip := 0.0
var _pull_dip := 0.0
var _return_dip := 0.0
var _lamp: OmniLight3D = null
var _clock: Node = null

# The boat without its shipped oars and its bailer, the bailer, and one of the
# boat's planks: cut once.
static var _hull: Mesh = null
static var _bailer: Mesh = null
static var _plank: Mesh = null


func _ready() -> void:
	_clock = get_node_or_null("/root/TimeOfDay")
	var kind := VehicleDefinitions.kind("rowboat")
	var draft := float(kind["draft"])
	_cut_boat()
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = _hull
	hull.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, draft, -FORWARD))
	add_child(hull)
	var bailer := MeshInstance3D.new()
	bailer.name = "Bailer"
	bailer.mesh = _bailer
	bailer.position = BAILER_STOWED
	hull.add_child(bailer)
	_build_stern(float(kind["top"]))
	_build_oars(draft)


func _process(delta: float) -> void:
	row(delta)
	var night := 0.0
	if _clock != null and _clock.has_method("night_factor"):
		night = clampf(_clock.night_factor(), 0.0, 1.0)
	_lamp.visible = night > 0.02
	_lamp.light_energy = LAMP_NIGHT * night


# The oars: at rest they lie level over the water; under way the blades go
# forward flat through the air and come back squared through the water, faster
# the faster the boat goes.
func row(delta: float) -> void:
	var rowing := way >= OAR_WAY
	_pull = move_toward(_pull, 1.0 if rowing else 0.0, EASE * delta)
	if _pull > 0.0:
		_stroke = fmod(_stroke + TAU * STROKE_HZ * clampf(way, 0.5, 1.0) * delta, TAU)
	else:
		_stroke = 0.0
	# cos: forward at the catch, aft at the finish. sin: positive on the pull.
	var sweep := cos(_stroke) * SWEEP * _pull
	var pulling := sin(_stroke) * 0.5 + 0.5
	var dip := lerpf(_rest_dip, lerpf(_return_dip, _pull_dip, pulling), _pull)
	var squared := smoothstep(0.3, 0.7, pulling) * _pull
	for i in oars.size():
		oars[i].rotation.y = sweep * _sides[i]
		oars[i].rotation.z = -dip * _sides[i]
		_looms[i].rotation.z = squared * PI * 0.5


# ── Building ──────────────────────────────────────────────────────────────────

# The stern: a bench for the helm, against the transom; the rudder hung behind it
# and its tiller over the top, put a little to starboard, beside whoever has the
# helm and not through them; and in the bench's corner a pole with the lantern
# hanging over the helm, as tall as the kind is taken to be under a bridge.
func _build_stern(top: float) -> void:
	_add_plank(Vector3(0.77, 0.05, 0.26), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.615, 2.37)))
	var upright := Basis(Vector3.BACK, PI * 0.5)
	var lengthways := Basis(Vector3.UP, PI * 0.5)
	var hinge := Vector3(0.0, 0.0, 2.636)
	var over := Basis(Vector3.UP, -0.24)
	_add_plank(Vector3(0.92, 0.04, 0.15), Transform3D(over * upright, hinge + over * Vector3(0.0, 0.51, 0.075)))
	_add_plank(Vector3(0.70, 0.045, 0.07), Transform3D(over * lengthways, hinge + over * Vector3(0.0, 0.935, -0.23)))
	var pole := Vector3(-0.31, 0.0, 2.40)
	var foot := 0.6
	_add_plank(Vector3(top - 0.02 - foot, 0.05, 0.05), Transform3D(upright, Vector3(pole.x, (top - 0.02 + foot) * 0.5, pole.z)))
	var small := 0.7
	var hung := Vector3(pole.x, top - 0.55, pole.z - 0.02)
	var lantern := PieceModels.instance(LANTERN)
	if lantern != null:
		lantern.transform = Transform3D(Basis.from_scale(Vector3.ONE * small), hung)
		add_child(lantern)
	_lamp = OmniLight3D.new()
	_lamp.position = hung + Vector3(0.0, 0.25, -0.55) * small
	_lamp.omni_range = LAMP_RANGE
	_lamp.light_color = AirshipModel.LIGHT_COLOUR
	_lamp.light_energy = 0.0
	_lamp.visible = false
	# (It lights no rooms through the walls of the quay.)
	_lamp.light_cull_mask &= ~ZoneInsides.LAYER
	ZoneMist.add_lamp(_lamp)
	add_child(_lamp)


# A lock on each gunwale amidships (a block and two pins) and an oar in it.
func _build_oars(draft: float) -> void:
	var lengthways := Basis(Vector3.UP, PI * 0.5)
	var upright := Basis(Vector3.BACK, PI * 0.5)
	var block := 0.05
	var pivot_y := LOCK.y - 0.01 + block + OAR_THICK * 0.5
	var over := pivot_y - draft
	_rest_dip = asin(clampf((over - REST_OVER) / BLADE_OUT, -1.0, 1.0))
	_pull_dip = asin(clampf((over - PULL_OVER) / BLADE_OUT, -1.0, 1.0))
	_return_dip = asin(clampf((over - RETURN_OVER) / BLADE_OUT, -1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var lock := Vector3(side * LOCK.x, LOCK.y - 0.01 + block * 0.5, LOCK.z)
		_add_plank(Vector3(0.18, block, 0.06), Transform3D(lengthways, lock))
		for z in [-0.055, 0.055]:
			_add_plank(Vector3(0.12, 0.026, 0.026), Transform3D(upright, lock + Vector3(0.0, 0.055, z)))
		var pivot := Node3D.new()
		pivot.position = Vector3(lock.x, pivot_y, lock.z)
		pivot.rotation.z = -_rest_dip * side
		add_child(pivot)
		# (The piece lies along z with its blade at +z: turned out over the side.)
		var loom := Node3D.new()
		loom.position.x = side * OAR_OUT
		loom.rotation.y = side * PI * 0.5
		pivot.add_child(loom)
		var oar := PieceModels.instance(OAR)
		if oar != null:
			oar.scale.z = OAR_LONG
			oar.position.y = -OAR_THICK * 0.5
			loom.add_child(oar)
		var blade := Node3D.new()
		blade.name = "Blade"
		blade.position.x = side * BLADE_OUT
		pivot.add_child(blade)
		oars.append(pivot)
		_looms.append(loom)
		_sides.append(side)


# A plank of the boat's, `size` along its length, through its thickness and
# across it, its middle at `at`.
func _add_plank(size: Vector3, at: Transform3D) -> void:
	if _plank == null:
		return
	var box := _plank.get_aabb()
	var grown := size / box.size
	var mi := MeshInstance3D.new()
	mi.mesh = _plank
	mi.transform = at * Transform3D(Basis.from_scale(grown), -box.get_center() * grown)
	add_child(mi)


static func _cut_boat() -> void:
	if _hull != null:
		return
	var boat := PieceModels.mesh(BOAT)
	if boat == null:
		return
	# (Read once: the arrays come back from the graphics card.)
	var arrays := boat.surface_get_arrays(0)
	var paint := boat.surface_get_material(0)
	_hull = _cut(arrays, paint, [SHIPPED_OARS, BAILER], false)
	_bailer = _cut(arrays, paint, [BAILER], true)
	_plank = _cut(arrays, paint, [THWART], true)


# The triangles of a surface that lie wholly inside one of `boxes` (or, when not
# `inside`, all the others), as a mesh wearing `paint`.
static func _cut(arrays: Array, paint: Material, boxes: Array[AABB], inside: bool) -> ArrayMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.set_material(paint)
	for t in range(0, corners.size() - 2, 3):
		var within := false
		for box in boxes:
			within = within or (box.has_point(points[corners[t]]) and box.has_point(points[corners[t + 1]])
				and box.has_point(points[corners[t + 2]]))
		if within != inside:
			continue
		for k in 3:
			var c := corners[t + k]
			b.set_normal(normals[c])
			b.set_uv(uvs[c])
			b.add_vertex(points[c])
	b.index()
	return b.commit()
