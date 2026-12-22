class_name VehicleModel
extends Node3D

# The vehicles as models (docs/design/vehicles.md): what a RemoteVehicle draws
# for its kind. Placeholder shapes built in code from Godot's primitive
# meshes, as the zone's scenery is; no collider and no obstacle, so a model
# never changes where anything may go (the server's hull rule decides that,
# and scripts/vehicle_step.gd predicts it). The node's origin is the base of
# the hull, the part that rests on the ground, and the nose points at -Z, as a
# body's does. Each kind is drawn to its row of data/vehicle_definitions.gd:
# a seat is where that row says a rider's feet are.
#
#   "ornithopter"  a gnomish flying machine: brass hull, canvas wings that
#                  beat, a propeller that spins. One seat.
#   "griffon"      a griffon: tawny body, white head and beak, wings that
#                  beat. One rider on its back.
#   "gyrocopter"   a gnomish gyrocopter: a brass tub on skids, two seats in
#                  tandem under a rotor, a tail boom.
#   "rowboat"      a flat-bottomed boat: plank sides drawn in to a stem at
#                  the bow, benches for six, a tiller and a lantern at the
#                  stern, two oars that pull while it is under way. Its base
#                  rides the kind's draft under the water.
#   "airship"      a ship under a gas bag, with a deck to walk about on
#                  (scripts/airship_model.gd).

const KINDS: Array[String] = ["ornithopter", "griffon", "gyrocopter", "rowboat", "airship"]
# How somebody in a seat is drawn where it is not simply sitting: astride a
# griffon ("riding", for a race whose model can), on their feet at a ship's
# wheel ("standing").
const SEAT_POSES := {
	"griffon": {0: "riding"},
	"airship": {0: "standing"},
}

# How fast the wings beat (beats a second) and how far (radians each way), and
# how fast the propeller and the rotors turn (radians a second).
const ORNITHOPTER_BEAT_HZ := 3.0
const GRIFFON_BEAT_HZ := 1.2
const ORNITHOPTER_BEAT_SWING := 0.35
const GRIFFON_BEAT_SWING := 0.6
const PROPELLER_SPIN := 30.0
const ROTOR_SPIN := 14.0
# The top of the griffon's saddle, over its rider's soles.
const GRIFFON_SADDLE := -0.06
const TAIL_ROTOR_SPIN := 40.0
# The rowboat's oars: strokes a second flat out, how far the blades sweep
# fore and aft of the oarlock (radians), how fast they take up the stroke and
# come to rest (a second each way), and the share of the kind's speed under
# which the boat is not being rowed (a river's current alone never reaches
# it, so a boat that only drifts keeps its oars still).
const OAR_STROKE_HZ := 0.7
const OAR_SWEEP := 0.55
const OAR_EASE := 2.0
const OAR_WAY := 0.25
# Where an oar's blade rides, m over the water (under it, when negative): at
# rest, on the pull and on the way back.
const OAR_REST_OVER := 0.2
const OAR_PULL_OVER := -0.12
const OAR_RETURN_OVER := 0.25

const BRASS := Color(0.78, 0.58, 0.26)
const DARK_BRASS := Color(0.45, 0.32, 0.14)
const WOOD := Color(0.42, 0.28, 0.16)
const CANVAS := Color(0.86, 0.80, 0.64)
const TAWNY := Color(0.70, 0.52, 0.30)
const FEATHER_WHITE := Color(0.93, 0.91, 0.86)
const BEAK := Color(0.85, 0.66, 0.18)
const WING_BROWN := Color(0.48, 0.34, 0.20)
const DARK_WOOD := Color(0.29, 0.19, 0.11)
const DECK := Color(0.56, 0.43, 0.27)
const OAR_WOOD := Color(0.66, 0.54, 0.36)
const LANTERN_GLOW := Color(1.0, 0.80, 0.42)

var kind := ""
# How fast the vehicle is going across the ground, as a share of its kind's
# speed (0 at rest, 1 flat out). Whoever draws the vehicle sets it each frame
# (scripts/remote_vehicle.gd); the boat's oars and the airship's screws read it.
var way := 0.0
var _oars: Array[Node3D] = []
var _oar_sides: Array[float] = []
# Where the oars are in their stroke (radians), how far they have taken it
# up (0 at rest, 1 pulling), and the angles a blade is lowered by at rest, in
# the middle of the pull and in the middle of the way back.
var _stroke := 0.0
var _pull := 0.0
var _oar_rest_dip := 0.0
var _oar_pull_dip := 0.0
var _oar_return_dip := 0.0
var _wings: Array[Node3D] = []
var _wing_sides: Array[float] = []
var _propeller: Node3D = null
var _rotor: Node3D = null
var _tail_rotor: Node3D = null
var _airship: AirshipModel = null
var _beat_hz := 1.0
var _beat_swing := 0.0
var _t := 0.0
# The node the parts hang from. The griffon and the ornithopter are modelled
# round their rider's feet, so theirs is lifted to the seat's height.
var _body: Node3D = null

# How somebody in seat `seat` of the kind `kind_id` is drawn: a pose of the
# pose relay's (PoseCapsule.POSES) or "riding".
static func seat_pose(kind_id: String, seat: int) -> String:
	return SEAT_POSES.get(kind_id, {}).get(seat, "sitting")

# What a kind has over its deck that the camera stops at, besides the deck's
# own walls (scripts/remote_vehicle.gd): [Shape3D, Transform3D] each.
static func camera_shapes(kind_id: String) -> Array:
	return AirshipModel.camera_shapes() if kind_id == "airship" else []

# A model of the vehicle kind `new_kind`; an unknown kind draws the
# ornithopter, so a newer server's vehicle still shows something.
static func build(new_kind: String) -> VehicleModel:
	var m := VehicleModel.new()
	m.kind = new_kind if new_kind in KINDS else "ornithopter"
	m.name = "VehicleModel"
	return m

func _ready() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	match kind:
		"griffon":
			_body.position.y = _helm_height("griffon")
			_build_griffon()
		"gyrocopter":
			_build_gyrocopter()
		"rowboat":
			_build_rowboat()
		"airship":
			_airship = AirshipModel.new()
			_body.add_child(_airship)
		_:
			_body.position.y = _helm_height("ornithopter")
			_build_ornithopter()

func _process(delta: float) -> void:
	_t += delta
	var flap := sin(_t * TAU * _beat_hz) * _beat_swing
	for i in _wings.size():
		_wings[i].rotation.z = flap * _wing_sides[i]
	if _propeller != null:
		_propeller.rotation.z += PROPELLER_SPIN * delta
	if _rotor != null:
		_rotor.rotation.y += ROTOR_SPIN * delta
	if _tail_rotor != null:
		_tail_rotor.rotation.x += TAIL_ROTOR_SPIN * delta
	if not _oars.is_empty():
		_row(delta)
	if _airship != null:
		_airship.way = way

# The oars: at rest they lie level over the water; under way the blades go
# forward in the air and come back through the water, faster the faster the
# boat goes.
func _row(delta: float) -> void:
	var rowing := way >= OAR_WAY
	_pull = move_toward(_pull, 1.0 if rowing else 0.0, OAR_EASE * delta)
	if _pull > 0.0:
		_stroke = fmod(_stroke + TAU * OAR_STROKE_HZ * clampf(way, 0.5, 1.0) * delta, TAU)
	else:
		_stroke = 0.0
	# cos: forward at the catch, aft at the finish. sin: positive on the pull.
	var sweep := cos(_stroke) * OAR_SWEEP * _pull
	var lean := sin(_stroke)
	var stroke_dip := lerpf(_oar_return_dip, _oar_pull_dip, lean * 0.5 + 0.5)
	var dip := lerpf(_oar_rest_dip, stroke_dip, _pull)
	for i in _oars.size():
		_oars[i].rotation.y = sweep * _oar_sides[i]
		_oars[i].rotation.z = -dip * _oar_sides[i]

# How high the helm's seat is over the hull's base, from the kind's row.
static func _helm_height(kind_id: String) -> float:
	return VehicleDefinitions.seat_local(VehicleDefinitions.kind(kind_id), VehicleDefinitions.HELM).y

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
	_body.add_child(_propeller)
	for a in [0.0, PI / 2.0]:
		var blade := MeshInstance3D.new()
		# (Short enough to clear the ground when the machine rests on it, and
		# one blade a hair ahead of the other, so they never share a plane.)
		blade.mesh = _box(Vector3(1.1, 0.12, 0.04))
		blade.material_override = _material(WOOD)
		blade.rotation.z = a
		blade.position.z = -0.045 if a > 0.0 else 0.0
		_propeller.add_child(blade)
	# The tail: a boom, a fin and a tailplane.
	var boom := _part(_cylinder(0.1, 0.06, 1.2), DARK_BRASS, Vector3(0.0, -0.4, 1.85))
	boom.rotation.x = PI / 2.0
	_part(_box(Vector3(0.06, 0.55, 0.45)), CANVAS, Vector3(0.0, -0.15, 2.35))
	_part(_box(Vector3(1.2, 0.05, 0.4)), CANVAS, Vector3(0.0, -0.4, 2.35))
	# What it rests on: two wheels on an axle under the hull and a skid under
	# the tail, down to the hull's base (the ground, when it is parked).
	var ground := -_helm_height("ornithopter")
	var hub := ground + 0.15
	var axle := _part(_cylinder(0.03, 0.03, 0.9), DARK_BRASS, Vector3(0.0, hub, -0.3))
	axle.rotation.z = PI / 2.0
	for side in [-1.0, 1.0]:
		var wheel := _part(_cylinder(0.14, 0.14, 0.07), WOOD, Vector3(side * 0.42, hub, -0.3))
		wheel.rotation.z = PI / 2.0
		_part(_box(Vector3(0.05, -0.68 - hub, 0.05)), DARK_BRASS,
			Vector3(side * 0.2, (hub - 0.68) * 0.5, -0.3))
	_part(_box(Vector3(0.04, -0.46 - ground - 0.01, 0.04)), DARK_BRASS,
		Vector3(0.0, (ground + 0.01 - 0.46) * 0.5, 2.3))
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
	# The saddle on its back: its top is where a riding body's is (the Gnome's
	# notes, `ride_seat`: a hand under the soles).
	_part(_box(Vector3(0.42, 0.14, 0.55)), WOOD, Vector3(0.0, GRIFFON_SADDLE - 0.07, 0.02))
	_part(_box(Vector3(0.36, 0.12, 0.08)), DARK_WOOD, Vector3(0.0, GRIFFON_SADDLE + 0.04, 0.3))
	# Four legs hanging under it, and a tail.
	for x in [-0.28, 0.28]:
		for z in [-0.35, 0.75]:
			_part(_cylinder(0.07, 0.05, 0.6), TAWNY, Vector3(x, -1.05, z))
	var tail := _part(_cylinder(0.04, 0.1, 1.0), TAWNY, Vector3(0.0, -0.55, 1.55))
	tail.rotation.x = PI / 2.0 - 0.4
	# Feathered wings that beat slowly.
	for side in [-1.0, 1.0]:
		_wing(side, Vector3(side * 0.35, -0.3, -0.1), Vector3(2.6, 0.06, 1.1), WING_BROWN, TAWNY)

# ── The gyrocopter ────────────────────────────────────────────────────────────

# Built up from the hull's base: skids on the ground, the tub's floor at the
# seats' height, the rotor under the kind's top.
func _build_gyrocopter() -> void:
	var seat_y := _helm_height("gyrocopter")
	var top := float(VehicleDefinitions.kind("gyrocopter")["top"])
	# Two skids and the struts that carry the tub.
	for side in [-1.0, 1.0]:
		_part(_box(Vector3(0.08, 0.08, 2.7)), DARK_BRASS, Vector3(side * 0.55, 0.04, 0.05))
		for z in [-0.8, 0.9]:
			_part(_cylinder(0.035, 0.035, seat_y - 0.26), DARK_BRASS,
				Vector3(side * 0.5, 0.08 + (seat_y - 0.26) * 0.5, z))
	# The tub: its top is the floor the two riders' feet are on.
	_part(_box(Vector3(1.0, 0.2, 2.5)), BRASS, Vector3(0.0, seat_y - 0.1, 0.05))
	for side in [-1.0, 1.0]:
		_part(_box(Vector3(0.05, 0.32, 2.3)), DARK_BRASS, Vector3(side * 0.53, seat_y + 0.16, 0.05))
	# A blunt nose and a windscreen frame in front of the pilot.
	var nose := _part(_cylinder(0.12, 0.4, 0.5), DARK_BRASS, Vector3(0.0, seat_y + 0.12, -1.42))
	nose.rotation.x = -PI / 2.0
	_part(_box(Vector3(0.9, 0.45, 0.04)), CANVAS, Vector3(0.0, seat_y + 0.55, -1.12))
	# A seat back behind each rider (the pilot ahead, the passenger behind).
	for seat_z in [-0.6, 0.6]:
		_part(_box(Vector3(0.62, 0.62, 0.06)), WOOD, Vector3(0.0, seat_y + 0.33, seat_z + 0.36))
	# The mast between the seats and the rotor on top of it.
	var mast_base := seat_y + 0.02
	var rotor_y := top - 0.12
	_part(_cylinder(0.05, 0.07, rotor_y - mast_base), DARK_BRASS,
		Vector3(0.0, mast_base + (rotor_y - mast_base) * 0.5, 0.02))
	_rotor = Node3D.new()
	_rotor.position = Vector3(0.0, rotor_y, 0.02)
	_body.add_child(_rotor)
	for a in [0.0, PI / 2.0]:
		var blade := MeshInstance3D.new()
		blade.mesh = _box(Vector3(3.3, 0.035, 0.2))
		blade.material_override = _material(WOOD)
		blade.rotation.y = a
		# (One blade a hair over the other, so they never share a plane.)
		blade.position.y = 0.02 if a > 0.0 else 0.0
		_rotor.add_child(blade)
	_part(_cylinder(0.11, 0.11, 0.1), BRASS, Vector3(0.0, rotor_y - 0.07, 0.02))
	# The tail: a boom, a fin, and a small rotor on its side.
	var boom := _part(_cylinder(0.05, 0.09, 1.3), DARK_BRASS, Vector3(0.0, seat_y + 0.2, 1.9))
	boom.rotation.x = PI / 2.0
	_part(_box(Vector3(0.05, 0.6, 0.42)), CANVAS, Vector3(0.0, seat_y + 0.42, 2.45))
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.09, seat_y + 0.3, 2.5)
	_body.add_child(_tail_rotor)
	var fan := MeshInstance3D.new()
	fan.mesh = _box(Vector3(0.03, 0.5, 0.07))
	fan.material_override = _material(WOOD)
	_tail_rotor.add_child(fan)

# ── The rowboat ───────────────────────────────────────────────────────────────

# Built up from the hull's base, which rides the kind's draft under the
# water: a solid bottom whose top is the boards the riders' feet are on,
# plank sides drawn in to a stem at the bow, a transom at the stern. Sized to
# lie inside the kind's hull circles (5.6 m long, 2 m in the beam) with room
# for a seated body at each of its six seats.
func _build_rowboat() -> void:
	var row: Dictionary = VehicleDefinitions.kind("rowboat")
	var floor_y := _helm_height("rowboat")
	var top := float(row["top"])
	var water_y := float(row["draft"])
	# Where the sides are (the middle of a plank), where they begin to draw
	# in toward the bow, where they meet the stem, and where the stern is.
	var side_x := 0.84
	var taper_z := -1.5
	var stem := Vector2(0.10, -2.64)
	var stern_z := 2.45
	var plank_low := 0.05
	var plank_high := 0.85
	var plank_mid := (plank_low + plank_high) * 0.5
	var plank_tall := plank_high - plank_low
	# The bottom: a slab under the straight part, and a wedge under the bow
	# whose edges run with the bow's planks. The wedge is a finger lower and
	# shallower than the slab, and the slab reaches a little into it, so no
	# two of their faces lie in one plane.
	var slab_front := taper_z - 0.02
	_part(_box(Vector3(1.64, floor_y, stern_z - slab_front)), DECK,
		Vector3(0.0, floor_y * 0.5, (stern_z + slab_front) * 0.5))
	var wedge_half := 0.82
	var wedge_long := wedge_half * (taper_z - stem.y) / (side_x - stem.x)
	var wedge := PrismMesh.new()
	wedge.size = Vector3(wedge_half * 2.0, wedge_long, floor_y - 0.02)
	var bow_floor := _part(wedge, DECK, Vector3(0.0, floor_y * 0.5, taper_z - wedge_long * 0.5))
	bow_floor.rotation.x = -PI / 2.0
	# The sides: a plank each along the straight part, a plank each from
	# there to the stem, and a cap along the top of every one. The bow's
	# planks are a hair shorter and its caps a hair lower than the straight
	# part's, so none of them share a plane where they meet.
	var straight := stern_z - 0.01 - slab_front
	var bow_long := Vector2(side_x - stem.x, taper_z - stem.y).length()
	var bow_turn := atan2(side_x - stem.x, taper_z - stem.y)
	for side in [-1.0, 1.0]:
		var mid_z := (stern_z - 0.01 + slab_front) * 0.5
		_part(_box(Vector3(0.07, plank_tall, straight)), WOOD, Vector3(side * side_x, plank_mid, mid_z))
		_part(_box(Vector3(0.12, 0.05, straight)), DARK_WOOD, Vector3(side * side_x, plank_high + 0.015, mid_z))
		var bow_at := Vector3(side * (side_x + stem.x) * 0.5, plank_mid, (taper_z + stem.y) * 0.5)
		var bow_plank := _part(_box(Vector3(0.07, plank_tall - 0.01, bow_long)), WOOD, bow_at)
		bow_plank.rotation.y = side * bow_turn
		var bow_cap := _part(_box(Vector3(0.12, 0.05, bow_long)), DARK_WOOD,
			Vector3(bow_at.x, plank_high + 0.01, bow_at.z))
		bow_cap.rotation.y = side * bow_turn
	# The stem post the bow's planks run into, and the transom across the stern.
	_part(_box(Vector3(0.34, 0.98, 0.2)), DARK_WOOD, Vector3(0.0, 0.49, -2.69))
	_part(_box(Vector3(1.76, 0.84, 0.07)), WOOD, Vector3(0.0, 0.44, stern_z))
	# A bench behind each row of seats: the bow's, the two pairs', the helm's.
	for bench_z in [-1.38, -0.08, 1.12]:
		_part(_box(Vector3(1.68, 0.07, 0.24)), DARK_WOOD, Vector3(0.0, floor_y + 0.27, bench_z))
	_part(_box(Vector3(1.68, 0.07, 0.13)), DARK_WOOD, Vector3(0.0, floor_y + 0.27, 2.355))
	# The tiller over the transom and the rudder behind it (above the hull's
	# base, so it never reaches deeper than the hull does).
	_part(_box(Vector3(0.05, 0.05, 0.62)), DARK_WOOD, Vector3(0.0, 0.93, 2.3))
	_part(_box(Vector3(0.04, 0.9, 0.26)), DARK_WOOD, Vector3(0.0, 0.47, 2.6))
	# A lantern on a pole stepped in the stern bench's corner, its cap just
	# under the kind's top: as tall as the boat is taken to be under a bridge.
	# (The pole runs a little into the bench and into the glass.)
	var cap_top := top - 0.02
	var pole_low := floor_y + 0.25
	var pole_high := cap_top - 0.24
	_part(_cylinder(0.025, 0.03, pole_high - pole_low), DARK_BRASS,
		Vector3(-0.7, (pole_high + pole_low) * 0.5, 2.36))
	var glass := _part(_box(Vector3(0.16, 0.2, 0.16)), LANTERN_GLOW, Vector3(-0.7, cap_top - 0.16, 2.36))
	var glow := _material(LANTERN_GLOW)
	glow.emission_enabled = true
	glow.emission = LANTERN_GLOW
	glow.emission_energy_multiplier = 1.5
	glass.material_override = glow
	_part(_cylinder(0.0, 0.13, 0.07), DARK_BRASS, Vector3(-0.7, cap_top - 0.035, 2.36))
	# The oars, on a block each amidships between the two pairs of seats.
	var lock_y := plank_high + 0.065
	var pivot_y := lock_y + 0.055
	var blade_out := 2.1
	_oar_rest_dip = asin(clampf((pivot_y - water_y - OAR_REST_OVER) / blade_out, -1.0, 1.0))
	_oar_pull_dip = asin(clampf((pivot_y - water_y - OAR_PULL_OVER) / blade_out, -1.0, 1.0))
	_oar_return_dip = asin(clampf((pivot_y - water_y - OAR_RETURN_OVER) / blade_out, -1.0, 1.0))
	for side in [-1.0, 1.0]:
		_part(_box(Vector3(0.1, 0.06, 0.12)), DARK_BRASS, Vector3(side * side_x, lock_y, 0.0))
		var pivot := Node3D.new()
		pivot.position = Vector3(side * (side_x + 0.02), pivot_y, 0.0)
		pivot.rotation.z = -_oar_rest_dip * side
		_body.add_child(pivot)
		var shaft := MeshInstance3D.new()
		shaft.mesh = _cylinder(0.025, 0.025, 2.5)
		shaft.material_override = _material(OAR_WOOD)
		shaft.rotation.z = PI / 2.0
		shaft.position = Vector3(side * 0.85, 0.0, 0.0)
		pivot.add_child(shaft)
		var blade := MeshInstance3D.new()
		blade.mesh = _box(Vector3(0.55, 0.16, 0.03))
		blade.material_override = _material(OAR_WOOD)
		blade.position = Vector3(side * blade_out, 0.0, 0.0)
		pivot.add_child(blade)
		_oars.append(pivot)
		_oar_sides.append(side)

# ── Parts ─────────────────────────────────────────────────────────────────────

# One wing: a pivot at the root (which the beat turns about Z), the wing laid
# out from it to the `side` (-1 left, +1 right), a spar along its front edge.
func _wing(side: float, root: Vector3, size: Vector3, skin: Color, spar: Color) -> void:
	var pivot := Node3D.new()
	pivot.position = root
	_body.add_child(pivot)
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
	_body.add_child(mi)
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
