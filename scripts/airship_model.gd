class_name AirshipModel
extends Node3D

# The airship (docs/design/vehicles.md, slice 1c): a ship's hull slung under a
# gas bag, two screws at her quarters. Built in code with the zone's own
# builder and paints (LowPoly) and the art agent's small pieces, until the art
# agent makes her whole.
#
# What stands on her deck is drawn from the deck's own table
# (VehicleDefinitions, the row's `deck`), each box and post where that says it
# is, so what is seen is what stops a body, and a deck changed in the table is
# changed here. LOOKS says what each of them is, in the table's order. The
# rest (the hull, the rails, the rigging, the bag) nobody can reach: the deck's
# edge holds everyone.
#
# The node's origin is the base of the hull and the bow points at -Z, as every
# vehicle's does. Everything lies inside the kind's hull circles and under its
# top, so what is drawn never goes through a wall the hull was held at.
#
# Z-fighting: LowPoly's rule holds here too (tools/check_vehicle_zfight.gd).

const HULL := Color(0.40, 0.26, 0.16, LowPoly.PAINT_HULL)
const HULL_DARK := Color(0.27, 0.18, 0.12, LowPoly.PAINT_HULL)
const TRIM := Color(0.13, 0.33, 0.34, LowPoly.PAINT_PLANK)
const GILT := Color(0.80, 0.62, 0.28)
const BRASS := Color(0.71, 0.53, 0.26)
const DECK := Color(0.68, 0.56, 0.40, LowPoly.PAINT_PLANK)
const RAIL := Color(0.45, 0.30, 0.18, LowPoly.PAINT_LOG)
const WALL := Color(0.58, 0.43, 0.29, LowPoly.PAINT_PLANK)
const ROOF := Color(0.27, 0.35, 0.36, LowPoly.PAINT_PLANK)
const ROPE := Color(0.62, 0.52, 0.36)
const CUSHION := Color(0.60, 0.20, 0.16, LowPoly.PAINT_CLOTH)
const PAPER := Color(0.88, 0.81, 0.64)
const BAG := Color(0.86, 0.78, 0.62, LowPoly.PAINT_CLOTH)
const BAG_BAND := Color(0.66, 0.24, 0.17, LowPoly.PAINT_CLOTH)
const STRAP := Color(0.33, 0.22, 0.14, LowPoly.PAINT_HIDE)

# What each of the deck's boxes is, in the table's order, and each post.
const LOOKS: Array[String] = [
	"stern_deck", "step", "wheel", "bench", "wall", "wall", "wall", "wall", "wall", "wall", "roof",
	"bench", "table", "bench", "bench", "crate", "crates"]
const POSTS: Array[String] = ["mast", "barrel", "barrel"]

# The hull's cross-sections, from the stern to the bow: how far aft, how far
# out it is at the deck's edge and at the bilge, and how high its bilge and
# its keel are. Its planks stand this far outside the deck's outline.
const PLANKING := 0.09
const SECTIONS := [
	[7.62, 1.9, 1.35, 0.95, 0.42], [5.5, 2.3, 1.8, 0.80, 0.14], [1.3, 2.3, 1.95, 0.72, 0.06],
	[-3.0, 2.3, 1.85, 0.74, 0.06], [-5.8, 1.6, 1.05, 0.86, 0.12], [-7.52, 0.6, 0.30, 1.02, 0.42]]
const STEM := Vector3(0.0, 1.55, -8.15)
const STEM_FOOT := Vector3(0.0, 0.62, -7.72)

# The bag: its middle over the hull's base, its half length, width and height.
const BAG_AT := 9.75
const BAG_LONG := 10.4
const BAG_WIDE := 2.95
const BAG_HIGH := 2.6
const BAG_SIDES := 14
# Where its straps go round it: the rigging hangs from them.
const STRAPS := [-6.0, -2.4, 1.2, 4.8]
const RAIL_HIGH := 0.95

# Where a screw is (the other is across from it), how far its blades reach, and
# how fast it turns, radians a second: idling, and flat out.
const SCREW_AT := Vector3(2.58, 3.55, 7.0)
const BLADE := 0.6
const SCREW_IDLE := 2.5
const SCREW_FAST := 26.0
# How far the wheel is put over when the ship turns as hard as she can, and how
# fast it gets there (a second).
const WHEEL_OVER := 2.2
const WHEEL_EASE := 3.0
# The lights aboard after dark: [where, how far it reaches].
const LIGHTS := [[Vector3(0.0, 3.3, 0.9), 5.0], [Vector3(0.0, 4.2, -3.4), 8.0], [Vector3(0.0, 4.3, 6.4), 7.0]]
const LIGHT_NIGHT := 1.6
const LIGHT_COLOUR := Color(1.0, 0.74, 0.42)

# How fast she goes, as a share of her speed (VehicleModel hands it on).
var way := 0.0

var _screws: Array[Node3D] = []
var _wheel: Node3D = null
var _pennant: Node3D = null
var _lights: Array[OmniLight3D] = []
var _clock: Node = null
var _heading := NAN
var _t := 0.0
# Tools only: every part drawn, [its name, its builder, the node it hangs from],
# for the z-fighting check.
var parts: Array = []


# What the camera stops at besides the deck's own walls: the bag, so nobody
# looks at the deck from inside it.
static func camera_shapes() -> Array:
	var bag := CapsuleShape3D.new()
	bag.radius = BAG_HIGH
	bag.height = BAG_LONG * 1.8
	return [[bag, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, BAG_AT, 0.0))]]


func _ready() -> void:
	var kind := VehicleDefinitions.kind("airship")
	var deck := VehicleDefinitions.deck_of(kind)
	_clock = get_node_or_null("/root/TimeOfDay")
	_build_hull(deck)
	_build_rails(deck)
	_build_deck(kind, deck)
	_build_bag()
	_build_screws()
	for l in LIGHTS:
		var lamp := OmniLight3D.new()
		lamp.position = l[0]
		lamp.omni_range = l[1]
		lamp.light_color = LIGHT_COLOUR
		lamp.light_energy = 0.0
		lamp.visible = false
		# (It lights no rooms through the roofs she flies over.)
		lamp.light_cull_mask &= ~ZoneInsides.LAYER
		ZoneMist.add_lamp(lamp)
		add_child(lamp)
		_lights.append(lamp)


func _process(delta: float) -> void:
	_t += delta
	var spin := (SCREW_IDLE + (SCREW_FAST - SCREW_IDLE) * way) * delta
	for i in _screws.size():
		_screws[i].rotation.z += spin * (1.0 if i == 0 else -1.0)
	_turn_wheel(delta)
	_pennant.rotation.y = sin(_t * 2.1) * 0.22 * (0.4 + way)
	var night := 0.0
	if _clock != null and _clock.has_method("night_factor"):
		night = clampf(_clock.night_factor(), 0.0, 1.0)
	for lamp in _lights:
		lamp.visible = night > 0.02
		lamp.light_energy = LIGHT_NIGHT * night


# The wheel goes over as the ship comes round, by as much as she is turning.
func _turn_wheel(delta: float) -> void:
	var heading := global_rotation.y
	var turning := 0.0
	if not is_nan(_heading) and delta > 0.0:
		var hard := float(VehicleDefinitions.kind("airship")["turn_rate"])
		turning = clampf(wrapf(heading - _heading, -PI, PI) / delta / hard, -1.0, 1.0)
	_heading = heading
	_wheel.rotation.z = lerpf(_wheel.rotation.z, turning * WHEEL_OVER, 1.0 - exp(-WHEEL_EASE * delta))


# ── Building ──────────────────────────────────────────────────────────────────

# What a builder built, hung from `under` (the ship, when there is none).
func _finish(b: LowPoly, part: String, under: Node3D = null) -> void:
	var parent := under if under != null else self as Node3D
	parent.add_child(b.instance(part))
	parts.append([part, b, parent])


func _piece(piece: String, at: Transform3D) -> void:
	var mi := PieceModels.instance(piece)
	if mi != null:
		mi.transform = at
		add_child(mi)


# The transform of a straight thing from one point to another: up its length,
# which is what LowPoly's solids stand along.
static func _span(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


# The transform of a level thing lying from one point to another: its length
# along z, its middle halfway.
static func _lying(from: Vector3, to: Vector3) -> Transform3D:
	return LowPoly.at((from + to) * 0.5, atan2(to.x - from.x, to.z - from.z))


func _rope(b: LowPoly, from: Vector3, to: Vector3, thick := 0.035) -> void:
	b.box(_span(from, to), Vector3(thick, from.distance_to(to), thick), ROPE)


# A level slab with these corners (x, z), its top at `top`.
func _slab(b: LowPoly, corners: PackedVector2Array, base: float, top: float, color: Color, along := Vector3.BACK) -> void:
	var mid := Vector3.ZERO
	for c in corners:
		mid += Vector3(c.x, 0.0, c.y) / corners.size()
	mid.y = (base + top) * 0.5
	b.solid_begin(along)
	var n := corners.size()
	for k in n:
		var p := corners[k]
		var q := corners[(k + 1) % n]
		b.outward_quad(Vector3(p.x, base, p.y), Vector3(q.x, base, q.y), Vector3(q.x, top, q.y), Vector3(p.x, top, p.y), mid, color.darkened(0.12))
		if k > 0 and k < n - 1:
			var o := corners[0]
			b.outward_tri(Vector3(o.x, top, o.y), Vector3(p.x, top, p.y), Vector3(q.x, top, q.y), mid, color)
			b.outward_tri(Vector3(o.x, base, o.y), Vector3(p.x, base, p.y), Vector3(q.x, base, q.y), mid, color.darkened(0.25))
	b.solid_end()


# One of the deck's boxes, drawn whole (less `inset` a side and `short` off its
# top).
func _whole(b: LowPoly, box: Array, color: Color, inset := 0.0, short := 0.0) -> void:
	b.box(LowPoly.at(Vector3((box[0] + box[2]) * 0.5, box[4], (box[1] + box[3]) * 0.5)),
		Vector3(box[2] - box[0] - inset * 2.0, box[5] - box[4] - short, box[3] - box[1] - inset * 2.0), color)


# The hull under the deck: a run of planked sections from the transom to the
# stem, a keel, two skids she lies on, a painted strake under the rail.
func _build_hull(deck: Dictionary) -> void:
	var b := LowPoly.new(401)
	var floor_y := float(deck["floor"])
	var edge := floor_y - 0.07
	var ribs: Array = []
	for s in SECTIONS:
		var w: float = s[1] + PLANKING
		ribs.append([Vector3(w, edge, s[0]), Vector3(s[2], s[3], s[0]), Vector3(0.1, s[4], s[0])])
	for i in ribs.size() - 1:
		_hull_section(b, ribs[i], ribs[i + 1])
	# The bow: the last section drawn in to the stem.
	var last: Array = ribs[-1]
	var inside := Vector3(0.0, 1.0, SECTIONS[-1][0] - 0.1)
	b.solid_begin(Vector3.BACK)
	for side in [1.0, -1.0]:
		var top := _across(last[0], side)
		var bilge := _across(last[1], side)
		var keel := _across(last[2], side)
		b.outward_quad(top, bilge, STEM_FOOT, STEM, inside, HULL)
		b.outward_tri(bilge, keel, STEM_FOOT, inside, HULL_DARK)
	b.outward_tri(last[0], _across(last[0], -1.0), STEM, inside, HULL_DARK)
	b.solid_end()
	# The strake: a painted plank along each side under the rail, a gilt line on it.
	for i in ribs.size() - 1:
		for side in [1.0, -1.0]:
			var from: Vector3 = _across(ribs[i][0], side) + Vector3(side * 0.035, -0.30, 0.0)
			var to: Vector3 = _across(ribs[i + 1][0], side) + Vector3(side * 0.035, -0.30, 0.0)
			# (Every other length a hair smaller, so where two overlap at a
			# joint no two faces share a plane.)
			var less := 0.006 * (i % 2)
			b.box(_lying(from, to).translated(Vector3(0.0, less * 0.5, 0.0)), Vector3(0.10 - less, 0.27 - less, from.distance_to(to) + 0.02), TRIM)
			b.box(_lying(from + Vector3(side * 0.03, 0.10 + less * 0.5, 0.0), to + Vector3(side * 0.03, 0.10 + less * 0.5, 0.0)),
				Vector3(0.10 - less, 0.045 - less, from.distance_to(to) + 0.03), GILT)
	# The stem, the keel, the skids, the rudder.
	b.box(_span(Vector3(0.0, 0.42, -7.70), Vector3(0.0, 2.05, -8.26)), Vector3(0.17, 1.72, 0.2), HULL_DARK)
	b.box(LowPoly.at(Vector3(0.0, 0.0, -0.3)), Vector3(0.18, 0.16, 13.4), HULL_DARK)
	for side in [1.0, -1.0]:
		b.box(LowPoly.at(Vector3(side * 1.05, 0.0, 0.6)), Vector3(0.16, 0.13, 7.4), HULL_DARK)
		for z in [-2.4, 0.6, 3.6]:
			b.box(LowPoly.at(Vector3(side * 1.05, 0.1, z)), Vector3(0.11, 0.36, 0.3), HULL_DARK)
	b.box(LowPoly.at(Vector3(0.0, 0.35, 8.13)), Vector3(0.1, 1.75, 0.8), TRIM)
	b.box(LowPoly.at(Vector3(0.0, 1.95, 7.95)), Vector3(0.13, 0.1, 0.62), HULL_DARK)
	# The transom's carved board, over the stern windows.
	b.box(LowPoly.at(Vector3(0.0, 2.36, 7.66)), Vector3(3.2, 0.16, 0.1), GILT)
	# The bowsprit.
	b.column(_span(Vector3(0.0, 1.72, -7.35), Vector3(0.0, 2.85, -10.0)), 0.13, 0.07, 2.88, 6, RAIL)
	b.column(_span(Vector3(0.0, 2.83, -9.95), Vector3(0.0, 2.92, -10.16)), 0.1, 0.03, 0.22, 6, BRASS)
	_finish(b, "Hull")


static func _across(p: Vector3, side: float) -> Vector3:
	return Vector3(p.x * side, p.y, p.z)


# One length of the hull between two sections: a solid of its own.
func _hull_section(b: LowPoly, aft: Array, fore: Array) -> void:
	var inside := Vector3(0.0, 0.9, (aft[0].z + fore[0].z) * 0.5)
	b.solid_begin(Vector3.BACK)
	for side in [1.0, -1.0]:
		b.outward_quad(_across(aft[0], side), _across(fore[0], side), _across(fore[1], side), _across(aft[1], side), inside, HULL)
		b.outward_quad(_across(aft[1], side), _across(fore[1], side), _across(fore[2], side), _across(aft[2], side), inside, HULL_DARK)
	b.outward_quad(aft[2], fore[2], _across(fore[2], -1.0), _across(aft[2], -1.0), inside, HULL_DARK)
	b.outward_quad(aft[0], fore[0], _across(fore[0], -1.0), _across(aft[0], -1.0), inside, HULL_DARK)
	for end in [aft, fore]:
		b.outward_quad(end[0], end[1], _across(end[1], -1.0), _across(end[0], -1.0), inside, HULL_DARK)
		b.outward_quad(end[1], end[2], _across(end[2], -1.0), _across(end[1], -1.0), inside, HULL_DARK)
	b.solid_end()


# The rail round the deck: a post at each corner and along the way, a cap and a
# line under it. A gap at each gangway, a rope across it and a ladder down.
func _build_rails(deck: Dictionary) -> void:
	var b := LowPoly.new(402)
	var main := float(deck["floor"])
	var high := float(deck["boxes"][0][5])
	var steps_up := float(deck["boxes"][0][1])
	var gate := Vector2(deck["gangways"][0][1] - 0.7, deck["gangways"][0][1] + 0.7)
	for side in [1.0, -1.0]:
		var bow := Vector2(0.6 * side, -7.5)
		var cheek := Vector2(1.6 * side, -5.8)
		var fore := Vector2(2.3 * side, -3.0)
		var waist := Vector2(2.3 * side, gate.x)
		var abaft := Vector2(2.3 * side, gate.y)
		var brk := Vector2(2.3 * side, steps_up)
		var quarter := Vector2(2.3 * side, 5.5)
		var stern := Vector2(1.9 * side, 7.5)
		_rail(b, [bow, cheek, fore, waist], main)
		_rail(b, [abaft, brk], main, false)   # its last post is the one above
		_rail(b, [brk, quarter, stern], high)
		# The gangway: a slack rope across, and a ladder down the side.
		var sag := Vector3(2.3 * side, main + 0.62, (gate.x + gate.y) * 0.5)
		_rope(b, Vector3(2.3 * side, main + 0.82, gate.x), sag)
		_rope(b, sag, Vector3(2.3 * side, main + 0.82, gate.y))
		for z in [gate.x + 0.38, gate.y - 0.38]:
			_rope(b, Vector3(2.50 * side, main + 0.02, z), Vector3(2.86 * side, 0.06, z), 0.045)
		for i in 5:
			var y := main - 0.22 - i * 0.29
			var out := lerpf(2.86, 2.50, (y - 0.06) / (main - 0.04))
			b.box(LowPoly.at(Vector3(out * side, y, (gate.x + gate.y) * 0.5)), Vector3(0.13, 0.05, 0.84), RAIL)
	_rail(b, [Vector2(0.6, -7.5), Vector2(-0.6, -7.5)], main - 0.012, false, false)
	_rail(b, [Vector2(1.9, 7.5), Vector2(-1.9, 7.5)], high - 0.012, false, false)
	_finish(b, "Rails")


# A rail along `path`, with a post at each corner of it (at its last and its
# first unless another rail's stands there).
func _rail(b: LowPoly, path: Array, y: float, last_post := true, first_post := true) -> void:
	for i in path.size():
		var p: Vector2 = path[i]
		# (Each post a hair taller than the caps that meet at it, so the caps'
		# tops never share a plane where they cross.)
		if (first_post or i > 0) and (last_post or i < path.size() - 1):
			b.box(LowPoly.at(Vector3(p.x, y - 0.06, p.y)), Vector3(0.13, RAIL_HIGH + 0.15, 0.13), RAIL)
			b.box(LowPoly.at(Vector3(p.x, y + RAIL_HIGH + 0.07, p.y)), Vector3(0.09, 0.07, 0.09), BRASS)
		if i == 0:
			continue
		var from := Vector3(path[i - 1].x, y, path[i - 1].y)
		var to := Vector3(p.x, y, p.y)
		var long := from.distance_to(to)
		b.box(_lying(from, to).translated(Vector3(0.0, RAIL_HIGH - 0.03, 0.0)), Vector3(0.15, 0.065, long), RAIL)
		b.box(_lying(from, to).translated(Vector3(0.0, RAIL_HIGH * 0.52, 0.0)), Vector3(0.05, 0.05, long), RAIL)
		var between := int(long / 1.1)
		for k in between:
			var at := from.lerp(to, (k + 1.0) / (between + 1.0))
			b.box(LowPoly.at(at - Vector3(0.0, 0.05, 0.0), atan2(to.x - from.x, to.z - from.z)), Vector3(0.075, RAIL_HIGH + 0.03, 0.075), RAIL)


# The deck, and everything on it.
func _build_deck(kind: Dictionary, deck: Dictionary) -> void:
	var b := LowPoly.new(403)
	var main := float(deck["floor"])
	var outline := PackedVector2Array()
	for c in deck["outline"]:
		outline.append(Vector2(c[0], c[1]))
	_slab(b, outline, main - 0.09, main, DECK)
	var boxes: Array = deck["boxes"]
	if boxes.size() != LOOKS.size() or (deck["posts"] as Array).size() != POSTS.size():
		push_error("AirshipModel: the deck has changed; say in LOOKS and POSTS what is on it")
	for i in mini(boxes.size(), LOOKS.size()):
		_thing(b, LOOKS[i], boxes[i], outline)
	for i in mini((deck["posts"] as Array).size(), POSTS.size()):
		_post(b, POSTS[i], deck["posts"][i], main)
	# A cushion where each seat is, so a bench says how many it is for.
	for n in range(1, VehicleDefinitions.seat_count(kind)):
		var at := VehicleDefinitions.seat_local(kind, n)
		b.box(LowPoly.at(at - Vector3(0.0, 0.03, 0.0)), Vector3(0.52, 0.065, 0.36), CUSHION)
	_piece("coil_round", LowPoly.at(Vector3(-1.05, main, -6.0), 0.6))
	_piece("coil_long", LowPoly.at(Vector3(1.75, main, 0.9), 0.2))
	_piece("folded_canvas", LowPoly.at(Vector3(0.45, main, -6.35), 0.4))
	_finish(b, "Deck")


func _thing(b: LowPoly, look: String, box: Array, outline: PackedVector2Array) -> void:
	var mid := Vector3((box[0] + box[2]) * 0.5, box[4], (box[1] + box[3]) * 0.5)
	match look:
		"stern_deck":
			# The outline's own shape from its front edge aft: the box in the
			# table goes past the rail, where nobody can be.
			var part := PackedVector2Array()
			for c in outline:
				if c.y > box[1]:
					part.append(c)
			part.insert(3, Vector2(-box[2], box[1]))
			part.insert(4, Vector2(box[2], box[1]))
			var house := PackedVector2Array()
			for c in part:
				house.append(Vector2(c.x + signf(c.x) * PLANKING * 0.7, c.y + (0.05 if c.y > 7.0 else 0.0)))
			_slab(b, house, box[4] - 0.05, box[5] - 0.08, WALL, Vector3.UP)
			_slab(b, part, box[5] - 0.09, box[5], DECK)
			# A nosing along its edge, and the captain's door under it.
			b.box(LowPoly.at(Vector3(0.0, box[5] - 0.105, box[1] - 0.02)), Vector3(4.5, 0.07, 0.1), TRIM)
			for side in [1.0, -1.0]:
				_window(b, Vector3(side * 1.55, box[4] + 0.42, box[1]), PI, Vector2(0.46, 0.4))
			for x in [-1.05, 0.0, 1.05]:
				_window(b, Vector3(x, 1.72, box[3] + 0.05), 0.0, Vector2(0.62, 0.5))
		"step":
			_whole(b, box, WALL, 0.03, 0.05)
			b.box(LowPoly.at(Vector3(mid.x, box[5] - 0.05, mid.z)), Vector3(box[2] - box[0], 0.05, box[3] - box[1]), DECK)
		"wheel":
			_build_wheel(b, box)
		"bench":
			_whole(b, box, WALL, 0.035, 0.06)
			b.box(LowPoly.at(Vector3(mid.x, box[5] - 0.06, mid.z)), Vector3(box[2] - box[0], 0.06, box[3] - box[1]), DECK)
		"wall":
			b.upright = true
			_whole(b, box, WALL)
			b.upright = false
			_dress_wall(b, box)
		"roof":
			_whole(b, box, ROOF)
			b.box(LowPoly.at(Vector3(mid.x, box[5] - 0.02, mid.z)), Vector3(1.5, 0.14, 2.3), ROOF.darkened(0.15))
			b.column(LowPoly.at(Vector3(-0.72, box[5] - 0.05, -0.9)), 0.09, 0.09, 0.72, 8, BRASS)
			b.column(LowPoly.at(Vector3(-0.72, box[5] + 0.7, -0.9)), 0.15, 0.02, 0.16, 8, BRASS.darkened(0.2))
		"table":
			b.box(LowPoly.at(Vector3(mid.x, box[5] - 0.07, mid.z)), Vector3(box[2] - box[0], 0.07, box[3] - box[1]), DECK)
			for x in [box[0] + 0.07, box[2] - 0.07]:
				for z in [box[1] + 0.07, box[3] - 0.07]:
					b.box(LowPoly.at(Vector3(x, box[4], z)), Vector3(0.08, box[5] - box[4] - 0.05, 0.08), RAIL)
			b.box(LowPoly.at(Vector3(mid.x - 0.03, box[5], mid.z + 0.05), 0.12), Vector3(0.46, 0.015, 0.62), PAPER)
			b.column(LowPoly.at(Vector3(mid.x + 0.14, box[5] + 0.01, mid.z - 0.33)), 0.07, 0.07, 0.05, 8, BRASS)
		"crate":
			_piece("crate_strapped", _filled(box, Vector3(0.9, 0.86, 0.9), 1, 0))
		"crates":
			_piece("crate_plain", _filled(box, Vector3(0.9, 0.86, 0.9), 2, 0))
			_piece("crate_compact", _filled(box, Vector3(0.9, 0.86, 0.9), 2, 1))


# A piece `size` big made to fill one of `count` equal parts of a box, stood one
# on the other.
func _filled(box: Array, size: Vector3, count: int, which: int) -> Transform3D:
	var tall := (float(box[5]) - float(box[4])) / count
	var to := Vector3(box[2] - box[0], tall, box[3] - box[1]) / size
	return Transform3D(Basis.from_scale(to),
		Vector3((box[0] + box[2]) * 0.5, box[4] + tall * which, (box[1] + box[3]) * 0.5))


func _post(b: LowPoly, look: String, post: Array, main: float) -> void:
	var at := Vector3(post[0], post[3], post[1])
	var r := float(post[2])
	var tall := float(post[4]) - float(post[3])
	match look:
		"mast":
			b.column(LowPoly.at(at), r, r * 0.8, tall, 8, RAIL)
			b.column(LowPoly.at(at), r + 0.09, r + 0.05, 0.16, 8, BRASS)
			b.column(LowPoly.at(Vector3(at.x, main + 2.15, at.z)), r + 0.05, r + 0.05, 0.1, 8, BRASS)
			_piece("wall_lantern_ship", LowPoly.at(Vector3(at.x, main + 2.0, at.z - r + 0.02)))
		"barrel":
			_piece("barrel_ale" if r > 0.32 else "barrel_grey",
				Transform3D(Basis.from_scale(Vector3(r / 0.4, tall / 0.9, r / 0.4)), at))


# The cabin's walls: a window in each long one, both faces of it; its door's two
# leaves folded back outside; a lantern in it.
func _dress_wall(b: LowPoly, box: Array) -> void:
	var wide: float = box[2] - box[0]
	var long: float = box[3] - box[1]
	if long > wide:
		var out := signf(box[0] + box[2])
		for z in [-0.35, 1.0]:
			_window(b, Vector3(box[2] if out > 0.0 else box[0], 2.75, z), out * PI * 0.5, Vector2(0.55, 0.55))
			_window(b, Vector3(box[0] if out > 0.0 else box[2], 2.75, z), -out * PI * 0.5, Vector2(0.55, 0.55))
	elif wide > 2.0:
		# The forward one: a window looking ahead, and the lantern on its inside.
		_window(b, Vector3(0.0, 2.85, box[1]), PI, Vector2(0.9, 0.5))
		_piece("wall_lantern_ship", LowPoly.at(Vector3(0.0, 3.2, box[3] - 0.0), PI))
	elif box[4] < 2.0:
		# Beside the door: its leaf, folded back against the wall.
		var x: float = (box[0] + box[2]) * 0.5
		b.box(LowPoly.at(Vector3(x, box[4] + 0.03, box[3] + 0.045)), Vector3(0.52, 2.05, 0.05), TRIM)
		b.box(LowPoly.at(Vector3(x - signf(x) * 0.18, box[4] + 1.0, box[3] + 0.085)), Vector3(0.05, 0.12, 0.05), BRASS)


# A window on a wall, looking along `yaw` (0 is astern): a frame standing a
# little out of it, and leaded glass that lights at dusk with the town's.
func _window(b: LowPoly, at: Vector3, yaw: float, size: Vector2) -> void:
	var xf := LowPoly.at(at, yaw)
	var thick := 0.06
	for x in [-0.5, 0.5]:
		b.box(xf * LowPoly.at(Vector3(x * size.x, -0.03, 0.0)), Vector3(0.07, size.y + 0.06, thick), TRIM)
	for y in [-0.035, size.y - 0.035]:
		b.box(xf * LowPoly.at(Vector3(0.0, y, 0.0)), Vector3(size.x + 0.12, 0.07, thick + 0.02), TRIM)
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	pane.mesh = quad
	pane.material_override = PieceModels.glass()
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.transform = xf * LowPoly.at(Vector3(0.0, size.y * 0.5, 0.018))
	add_child(pane)


# The wheel on its pedestal, turned toward the helm behind it.
func _build_wheel(b: LowPoly, box: Array) -> void:
	var x: float = (box[0] + box[2]) * 0.5
	var z: float = (box[1] + box[3]) * 0.5
	b.box(LowPoly.at(Vector3(x, box[4], z)), Vector3(0.42, 0.1, 0.34), HULL_DARK)
	b.box(LowPoly.at(Vector3(x, box[4] + 0.06, z)), Vector3(0.24, 0.78, 0.18), RAIL)
	b.box(LowPoly.at(Vector3(x, box[4] + 0.82, z)), Vector3(0.32, 0.07, 0.26), BRASS)
	_wheel = Node3D.new()
	_wheel.position = Vector3(x, box[4] + 0.72, z + 0.17)
	add_child(_wheel)
	var w := LowPoly.new(405)
	var rim := 0.36
	var sides := 10
	for i in sides:
		var a := TAU * i / sides
		var c := TAU * (i + 1) / sides
		var from := Vector3(cos(a), sin(a), 0.0) * rim
		var to := Vector3(cos(c), sin(c), 0.0) * rim
		w.box(_span(from, to), Vector3(0.06, from.distance_to(to), 0.05 if i % 2 == 0 else 0.056), RAIL)
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(cos(a), sin(a), 0.0)
		w.box(_span(out * 0.03, out * (rim + 0.13)), Vector3(0.035, rim + 0.1, 0.035 + 0.002 * (i % 4)), RAIL.lightened(0.1))
	w.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.05)), 0.075, 0.075, 0.1, 8, BRASS)
	_finish(w, "Wheel", _wheel)


# How wide the bag is `along` its length (-1 at the nose, 1 at the tail), as a
# share of its widest: blunt ahead, drawn out astern.
static func _girth(along: float) -> float:
	var t := absf(along)
	return pow(maxf(1.0 - pow(t, 2.8), 0.0), 0.55) if along < 0.0 else pow(maxf(1.0 - pow(t, 2.1), 0.0), 0.72)


static func _on_bag(along: float, a: float, proud := 0.0) -> Vector3:
	var g := _girth(along)
	return Vector3(cos(a) * (BAG_WIDE * g + proud), BAG_AT + sin(a) * (BAG_HIGH * g + proud), along * BAG_LONG)


func _build_bag() -> void:
	var b := LowPoly.new(404)
	b.jitter = 0.02
	var rings: Array[float] = [-1.0, -0.97, -0.88, -0.72, -0.48, -0.2, 0.08, 0.34, 0.58, 0.78, 0.92, 1.0]
	var inside := Vector3(0.0, BAG_AT, 0.0)
	b.solid_begin(Vector3.BACK)
	for i in rings.size() - 1:
		for s in BAG_SIDES:
			var a0 := TAU * (s + 0.5) / BAG_SIDES
			var a1 := TAU * (s + 1.5) / BAG_SIDES
			# A red band round the nose and the tail, and one gore in two a
			# shade darker.
			var cloth := BAG_BAND if i == 2 or i == rings.size() - 4 else BAG
			if s % 2 == 1:
				cloth = cloth.darkened(0.07)
			var p := _on_bag(rings[i], a0)
			var q := _on_bag(rings[i], a1)
			var r := _on_bag(rings[i + 1], a1)
			var t := _on_bag(rings[i + 1], a0)
			if i == 0:
				b.outward_tri(p, r, t, inside, cloth)
			elif i == rings.size() - 2:
				b.outward_tri(p, q, r, inside, cloth)
			else:
				b.outward_quad(p, q, r, t, inside, cloth)
	b.solid_end()
	# The straps round it, and what hangs from them: the spar the mast carries,
	# and the ropes to the rail.
	for z in STRAPS:
		for s in BAG_SIDES:
			var a0 := TAU * (s + 0.5) / BAG_SIDES
			var a1 := TAU * (s + 1.5) / BAG_SIDES
			var from := _on_bag(z / BAG_LONG, a0, 0.02)
			var to := _on_bag(z / BAG_LONG, a1, 0.02)
			b.box(_span(from, to), Vector3(0.07, from.distance_to(to), 0.22), STRAP)
	b.box(LowPoly.at(Vector3(0.0, 6.98, -0.3)), Vector3(0.18, 0.2, 13.6), RAIL)
	for z in [-7.0, 6.4]:
		_rope(b, Vector3(0.0, 7.1, z), Vector3(0.0, BAG_AT - BAG_HIGH * _girth(z / BAG_LONG) + 0.05, z), 0.06)
	for z in STRAPS:
		for side in [1.0, -1.0]:
			var hook := _on_bag(z / BAG_LONG, -0.42, 0.02)
			hook.x *= side
			var rail_y: float = (2.5 if z > 4.3 else 1.6) + RAIL_HIGH
			var rail_x := 2.3 if z > -3.0 else lerpf(1.6, 2.3, (z + 5.8) / 2.8)
			_rope(b, hook, Vector3(rail_x * side, rail_y, z - 0.5))
			_rope(b, hook, Vector3(rail_x * side, rail_y, z + 0.5))
	_rope(b, Vector3(0.0, 2.86, -10.0), Vector3(0.0, 7.05, -7.0), 0.045)
	# The fins, and a pennant astern of them.
	_fin(b, Vector3(0.0, BAG_AT + 0.9, 6.9), Vector3(0.0, BAG_AT + 0.35, 10.0), Vector3.UP * 1.75, BAG_BAND)
	_fin(b, Vector3(0.0, BAG_AT - 0.9, 6.9), Vector3(0.0, BAG_AT - 0.35, 10.0), Vector3.DOWN * 1.75, BAG_BAND)
	for side in [1.0, -1.0]:
		_fin(b, Vector3(side * 1.0, BAG_AT, 6.9), Vector3(side * 0.4, BAG_AT, 10.0), Vector3(side * 1.55, 0.0, 0.0), BAG)
	_finish(b, "Bag")
	_pennant = Node3D.new()
	_pennant.position = Vector3(0.0, 4.55, 7.5)
	add_child(_pennant)
	var p := LowPoly.new(406)
	p.sheet(Vector3(0.0, 0.36, 0.03), Vector3(0.0, 0.0, 0.03), Vector3(0.0, 0.13, 1.35), Vector3(0.0, 0.23, 1.35), BAG_BAND)
	_finish(p, "Pennant", _pennant)
	var pole := LowPoly.new(407)
	pole.column(LowPoly.at(Vector3(0.0, 3.4, 7.5)), 0.035, 0.03, 1.6, 6, RAIL)
	pole.column(LowPoly.at(Vector3(0.0, 4.98, 7.5)), 0.055, 0.02, 0.1, 6, BRASS)
	_finish(pole, "Pole")


# A fin: a thin board from its root (`fore` to `aft`, along the bag) out by
# `reach`, its tip shorter and swept back.
func _fin(b: LowPoly, fore: Vector3, aft: Vector3, reach: Vector3, color: Color) -> void:
	var half := reach.cross(Vector3.BACK).normalized() * 0.05
	var tip_fore := fore + reach + Vector3(0.0, 0.0, 1.9)
	var tip_aft := aft + reach * 0.85
	var inside := (fore + aft + tip_fore + tip_aft) * 0.25
	b.solid_begin(Vector3.BACK)
	b.outward_quad(fore + half, aft + half, tip_aft + half, tip_fore + half, inside, color)
	b.outward_quad(fore - half, aft - half, tip_aft - half, tip_fore - half, inside, color)
	var round_it: Array[Vector3] = [fore, aft, tip_aft, tip_fore]
	for i in 4:
		var p: Vector3 = round_it[i]
		var q: Vector3 = round_it[(i + 1) % 4]
		b.outward_quad(p + half, q + half, q - half, p - half, inside, color.darkened(0.2))
	b.solid_end()


# The screws: an engine on an outrigger at each quarter, its blades behind it.
func _build_screws() -> void:
	var b := LowPoly.new(408)
	for side in [1.0, -1.0]:
		var at := Vector3(SCREW_AT.x * side, SCREW_AT.y, SCREW_AT.z)
		b.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at - Vector3(0.0, 0.0, 0.55)), 0.17, 0.2, 0.85, 10, BRASS)
		b.column(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at - Vector3(0.0, 0.0, 0.54)), 0.17, 0.05, 0.2, 10, BRASS.darkened(0.25))
		_strut(b, Vector3(2.06 * side, 2.62, at.z - 0.35), at + Vector3(0.0, -0.08, -0.35))
		_strut(b, Vector3(2.04 * side, 3.42, at.z - 0.1), at + Vector3(0.0, 0.06, -0.1))
		_strut(b, Vector3(2.1 * side, 3.42, at.z - 0.62), at + Vector3(0.0, 0.04, -0.42))
		var screw := Node3D.new()
		screw.position = at + Vector3(0.0, 0.0, 0.34)
		add_child(screw)
		var s := LowPoly.new(409)
		s.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.04)), 0.09, 0.05, 0.16, 8, BRASS)
		for i in 4:
			var a := TAU * i / 4.0
			var out := Vector3(cos(a), sin(a), 0.0)
			var blade := _span(out * 0.05, out * BLADE)
			s.box(blade.rotated_local(Vector3.UP, 0.5), Vector3(0.035, BLADE - 0.05, 0.17), RAIL)
		_finish(s, "Screw", screw)
		_screws.append(screw)
	_finish(b, "Engines")


func _strut(b: LowPoly, from: Vector3, to: Vector3) -> void:
	b.column(_span(from, to), 0.04, 0.04, from.distance_to(to), 6, HULL_DARK)
