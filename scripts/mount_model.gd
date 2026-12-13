class_name MountModel
extends Node3D

# The flying mounts as models (player flight, docs/design/player_flight.md):
# drawn under a rider, the player's own body or another player's, while the
# server says they ride. Placeholder shapes built in code from Godot's
# primitive meshes, as the zone's scenery is; no collider and no obstacle, so a
# model never changes where a body may go (the server's mount_step decides
# that). The rider's feet are the node's origin and the nose points at -Z, the
# body's forward.
#
#   "ornithopter"  a gnomish flying machine: brass hull, canvas wings that
#                  beat, a propeller that spins.
#   "griffon"      a griffon: tawny body, white head and beak, wings that beat.

const KINDS: Array[String] = ["ornithopter", "griffon"]

# How fast the wings beat (beats a second) and how far (radians each way), and
# how fast the propeller turns (radians a second).
const ORNITHOPTER_BEAT_HZ := 3.0
const GRIFFON_BEAT_HZ := 1.2
const ORNITHOPTER_BEAT_SWING := 0.35
const GRIFFON_BEAT_SWING := 0.6
const PROPELLER_SPIN := 30.0

const BRASS := Color(0.78, 0.58, 0.26)
const DARK_BRASS := Color(0.45, 0.32, 0.14)
const WOOD := Color(0.42, 0.28, 0.16)
const CANVAS := Color(0.86, 0.80, 0.64)
const TAWNY := Color(0.70, 0.52, 0.30)
const FEATHER_WHITE := Color(0.93, 0.91, 0.86)
const BEAK := Color(0.85, 0.66, 0.18)
const WING_BROWN := Color(0.48, 0.34, 0.20)

var kind := ""
var _wings: Array[Node3D] = []
var _wing_sides: Array[float] = []
var _propeller: Node3D = null
var _beat_hz := 1.0
var _beat_swing := 0.0
var _t := 0.0

# A mount model of `kind`; an unknown kind draws the ornithopter, so a newer
# server's mount still shows something.
static func build(new_kind: String) -> MountModel:
	var m := MountModel.new()
	m.kind = new_kind if new_kind in KINDS else "ornithopter"
	m.name = "MountModel"
	return m

func _ready() -> void:
	if kind == "griffon":
		_build_griffon()
	else:
		_build_ornithopter()

func _process(delta: float) -> void:
	_t += delta
	var flap := sin(_t * TAU * _beat_hz) * _beat_swing
	for i in _wings.size():
		_wings[i].rotation.z = flap * _wing_sides[i]
	if _propeller != null:
		_propeller.rotation.z += PROPELLER_SPIN * delta

# ── The ornithopter ───────────────────────────────────────────────────────────

func _build_ornithopter() -> void:
	_beat_hz = ORNITHOPTER_BEAT_HZ
	_beat_swing = ORNITHOPTER_BEAT_SWING
	# The hull: a brass cylinder lying along Z under the rider, a seat on top.
	var hull := _part(_cylinder(0.32, 0.26, 2.4), BRASS, Vector3(0.0, -0.45, 0.1))
	hull.rotation.x = PI / 2.0
	_part(_box(Vector3(0.5, 0.12, 0.6)), WOOD, Vector3(0.0, -0.12, 0.2))
	_part(_box(Vector3(0.5, 0.5, 0.08)), WOOD, Vector3(0.0, 0.12, 0.52))
	# The nose cone and the propeller in front of it.
	var nose := _part(_cylinder(0.0, 0.26, 0.45), DARK_BRASS, Vector3(0.0, -0.45, -1.32))
	nose.rotation.x = -PI / 2.0
	_propeller = Node3D.new()
	_propeller.position = Vector3(0.0, -0.45, -1.58)
	add_child(_propeller)
	for a in [0.0, PI / 2.0]:
		var blade := MeshInstance3D.new()
		blade.mesh = _box(Vector3(1.3, 0.12, 0.04))
		blade.material_override = _material(WOOD)
		blade.rotation.z = a
		_propeller.add_child(blade)
	# The tail: a boom, a fin and a tailplane.
	var boom := _part(_cylinder(0.1, 0.06, 1.2), DARK_BRASS, Vector3(0.0, -0.4, 1.85))
	boom.rotation.x = PI / 2.0
	_part(_box(Vector3(0.06, 0.55, 0.45)), CANVAS, Vector3(0.0, -0.15, 2.35))
	_part(_box(Vector3(1.2, 0.05, 0.4)), CANVAS, Vector3(0.0, -0.4, 2.35))
	# Two pairs of beating canvas wings on brass spars.
	for side in [-1.0, 1.0]:
		for z in [-0.35, 0.55]:
			_wing(side, Vector3(side * 0.3, -0.3, z), Vector3(2.0, 0.05, 0.7), CANVAS, DARK_BRASS)

# ── The griffon ───────────────────────────────────────────────────────────────

func _build_griffon() -> void:
	_beat_hz = GRIFFON_BEAT_HZ
	_beat_swing = GRIFFON_BEAT_SWING
	# The body: a stretched sphere under the rider.
	var body := _part(_sphere(0.5), TAWNY, Vector3(0.0, -0.55, 0.2))
	body.scale = Vector3(0.9, 0.85, 2.0)
	# The neck and the white head with its beak, forward and up.
	var neck := _part(_cylinder(0.18, 0.26, 0.7), FEATHER_WHITE, Vector3(0.0, -0.15, -0.85))
	neck.rotation.x = -0.7
	_part(_sphere(0.28), FEATHER_WHITE, Vector3(0.0, 0.18, -1.15))
	var beak := _part(_cylinder(0.0, 0.1, 0.32), BEAK, Vector3(0.0, 0.12, -1.47))
	beak.rotation.x = -PI / 2.0 - 0.3
	# Four legs hanging under it, and a tail.
	for x in [-0.28, 0.28]:
		for z in [-0.35, 0.75]:
			_part(_cylinder(0.07, 0.05, 0.6), TAWNY, Vector3(x, -1.05, z))
	var tail := _part(_cylinder(0.04, 0.1, 1.0), TAWNY, Vector3(0.0, -0.55, 1.55))
	tail.rotation.x = PI / 2.0 - 0.4
	# Feathered wings that beat slowly.
	for side in [-1.0, 1.0]:
		_wing(side, Vector3(side * 0.35, -0.3, -0.1), Vector3(2.6, 0.06, 1.1), WING_BROWN, TAWNY)

# ── Parts ─────────────────────────────────────────────────────────────────────

# One wing: a pivot at the root (which the beat turns about Z), the wing laid
# out from it to the `side` (-1 left, +1 right), a spar along its front edge.
func _wing(side: float, root: Vector3, size: Vector3, skin: Color, spar: Color) -> void:
	var pivot := Node3D.new()
	pivot.position = root
	add_child(pivot)
	var sheet := MeshInstance3D.new()
	sheet.mesh = _box(size)
	sheet.material_override = _material(skin)
	sheet.position = Vector3(side * size.x * 0.5, 0.0, 0.0)
	pivot.add_child(sheet)
	var edge := MeshInstance3D.new()
	edge.mesh = _box(Vector3(size.x, 0.08, 0.08))
	edge.material_override = _material(spar)
	edge.position = Vector3(side * size.x * 0.5, 0.03, -size.z * 0.5)
	pivot.add_child(edge)
	_wings.append(pivot)
	_wing_sides.append(side)

func _part(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(color)
	mi.position = pos
	add_child(mi)
	return mi

static func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 10
	c.rings = 1
	return c

static func _sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s
