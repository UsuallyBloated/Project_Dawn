@tool
class_name ZoneProps
extends RefCounted

# The zone's prop kit: each function adds one recognisable thing (a house, a
# stretch of wall, a tent, a campfire) to a LowPoly builder at a transform.
# zone_town.gd and zone_landmarks.gd place them; nothing here knows where
# anything is. Placeholder shapes, built to be replaced by authored models one
# function at a time: the sizes and colours follow the concept sheets in
# Project_Dawn_Source/concept_art/starting_area.

const STONE_WALL := Color(0.63, 0.58, 0.48, LowPoly.PAINT_MASONRY)
const STONE_DARK := Color(0.44, 0.42, 0.39, LowPoly.PAINT_RUBBLE)
const STONE_PALE := Color(0.70, 0.68, 0.63, LowPoly.PAINT_MASONRY)
const TIMBER := Color(0.34, 0.24, 0.16, LowPoly.PAINT_LOG)
const TIMBER_PALE := Color(0.52, 0.40, 0.27, LowPoly.PAINT_PLANK)
const PLASTER := Color(0.76, 0.70, 0.56, LowPoly.PAINT_PLASTER)
const ROOF_SLATE := Color(0.32, 0.33, 0.37, LowPoly.PAINT_SLATE)
const ROOF_THATCH := Color(0.62, 0.51, 0.30, LowPoly.PAINT_THATCH)
const ROOF_TILE := Color(0.50, 0.28, 0.20, LowPoly.PAINT_TILE)
const HIDE := Color(0.56, 0.43, 0.29, LowPoly.PAINT_HIDE)
const HIDE_DARK := Color(0.38, 0.28, 0.19, LowPoly.PAINT_HIDE)
const BONE := Color(0.86, 0.83, 0.72, LowPoly.PAINT_BONE)
const SHADOW := Color(0.08, 0.07, 0.06)
const BANNER_GREEN := Color(0.18, 0.47, 0.23, LowPoly.PAINT_CLOTH)
const BANNER_RED := Color(0.56, 0.13, 0.11, LowPoly.PAINT_CLOTH)
const CANVAS := Color(0.80, 0.74, 0.60, LowPoly.PAINT_CLOTH)
const FLAME := Color(1.0, 0.62, 0.18)
const FLAME_CORE := Color(1.0, 0.86, 0.45)
const WINDOW_LIT := Color(1.0, 0.74, 0.36)
const IRON := Color(0.2, 0.2, 0.22)
const WATER := Color(0.22, 0.34, 0.42)
const EARTH := Color(0.30, 0.23, 0.16, LowPoly.PAINT_EARTH)
const LEAF := Color(0.26, 0.42, 0.18)

const ROOFS := [ROOF_SLATE, ROOF_THATCH, ROOF_TILE, ROOF_SLATE]


static func _up(xf: Transform3D, y: float) -> Transform3D:
	return xf.translated_local(Vector3(0, y, 0))


static func _off(xf: Transform3D, offset: Vector3, yaw: float = 0.0) -> Transform3D:
	return xf.translated_local(offset) * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)


# --- Buildings -----------------------------------------------------------

# A house `w` wide and `d` deep, its door in the middle of its -z side.
# style 0 is stone, 1 plaster in a timber frame, 2 stone below and plaster
# above. `glow` (if given) takes its lit windows.
static func house(b: LowPoly, xf: Transform3D, w: float, d: float, wall_h: float, roof_h: float, style: int, roof: Color, glow: LowPoly = null) -> void:
	var lower := STONE_WALL if style != 1 else PLASTER
	if style == 2:
		b.box(xf, Vector3(w, wall_h * 0.5, d), STONE_WALL)
		b.box(_up(xf, wall_h * 0.5), Vector3(w + 0.3, wall_h * 0.5, d + 0.3), PLASTER)
	else:
		b.box(xf, Vector3(w, wall_h, d), lower)
	if style != 0:
		# The frame: corner posts and a beam under the eaves.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.box(_off(xf, Vector3(sx * (w * 0.5 + 0.02), 0, sz * (d * 0.5 + 0.02))), Vector3(0.34, wall_h, 0.34), TIMBER)
		b.box(_up(xf, wall_h - 0.3), Vector3(w + 0.36, 0.3, d + 0.36), TIMBER)
	b.gable(_up(xf, wall_h), Vector3(w + 1.2, roof_h, d + 1.2), roof, lower.darkened(0.08))
	b.box(_off(xf, Vector3(w * 0.26, wall_h + roof_h * 0.25, d * 0.18)), Vector3(0.9, roof_h * 0.75 + 0.9, 0.9), STONE_DARK)
	# The door, and a window either side of it.
	b.box(_off(xf, Vector3(0, 0, -d * 0.5 - 0.06)), Vector3(1.25, 2.15, 0.14), TIMBER.darkened(0.2))
	var panes := glow if glow != null else b
	for sx in [-1.0, 1.0]:
		panes.box(_off(xf, Vector3(sx * w * 0.3, 1.25, -d * 0.5 - 0.05)), Vector3(0.8, 0.9, 0.1), WINDOW_LIT if glow != null else SHADOW)


# A stretch of battlemented wall from `a` to `c` (both on the ground),
# `height` tall and `thick` through, its merlons on its left-hand edge.
static func wall(b: LowPoly, a: Vector3, c: Vector3, height: float, thick: float, color: Color = STONE_WALL) -> void:
	var along := c - a
	var length := Vector2(along.x, along.z).length()
	if length < 0.01:
		return
	var yaw := atan2(-along.z, along.x)
	var xf := LowPoly.at((a + c) * 0.5, yaw)
	b.upright = true
	if is_equal_approx(color.a, LowPoly.PAINT_LOG):
		color.a = LowPoly.PAINT_PLANK
	b.box(xf, Vector3(length, height, thick), color, color.lightened(0.1))
	var merlons := maxi(1, int(length / 3.2))
	for i in merlons:
		var x := -length * 0.5 + (i + 0.5) * length / merlons
		b.box(_off(xf, Vector3(x, height, -thick * 0.32)), Vector3(1.5, 0.95, thick * 0.36), color.darkened(0.04))
	b.upright = false


# A square tower `w` wide: a shaft, a wider belt at its head, battlements, and
# a pointed roof `roof_h` high (0 for an open top).
static func tower(b: LowPoly, xf: Transform3D, w: float, height: float, roof_h: float, roof: Color = ROOF_SLATE, color: Color = STONE_WALL) -> void:
	# The shaft stops a little under the belt's top: the belt covers it, and
	# the two tops would otherwise lie in one plane.
	b.box(xf, Vector3(w, height - 0.05, w), color)
	b.box(_up(xf, height - 1.6), Vector3(w + 0.9, 1.6, w + 0.9), color.darkened(0.06))
	for i in 4:
		var side := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		for k in [-1.0, 0.0, 1.0]:
			b.box(xf * side * LowPoly.at(Vector3(k * w * 0.36, height, w * 0.5 + 0.2)), Vector3(w * 0.2, 1.0, 0.5), color)
	# Arrow slits.
	for i in 4:
		var side := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		b.box(xf * side * LowPoly.at(Vector3(0, height * 0.55, w * 0.5 + 0.03)), Vector3(0.35, 1.5, 0.08), SHADOW)
	if roof_h > 0.0:
		b.column(_off(_up(xf, height + 0.2), Vector3.ZERO, PI * 0.25), w * 0.74, 0.0, roof_h, 4, roof)


# A gatehouse across a wall: two piers and a lintel over an opening `opening`
# wide and `clear` high, the way through along its z. Its doors stand open.
static func gate(b: LowPoly, xf: Transform3D, opening: float, clear: float, depth: float) -> void:
	var pier_w := 3.4
	var top := clear + 3.0
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * (opening + pier_w) * 0.5, 0, 0)), Vector3(pier_w, top + 1.2, depth), STONE_WALL)
		for k in [-0.3, 0.3]:
			b.box(_off(xf, Vector3(sx * (opening + pier_w) * 0.5 + k * pier_w, top + 1.2, -depth * 0.3)), Vector3(0.9, 0.9, depth * 0.3), STONE_WALL)
		# The arch's shoulders, so the opening reads as an arch.
		var inner: float = sx * opening * 0.5
		b.tri(xf * Vector3(inner, clear - 2.2, -depth * 0.5 - 0.02), xf * Vector3(inner, clear, -depth * 0.5 - 0.02),
			xf * Vector3(inner - sx * 2.2, clear, -depth * 0.5 - 0.02), STONE_WALL.darkened(0.12))
		b.tri(xf * Vector3(inner, clear - 2.2, depth * 0.5 + 0.02), xf * Vector3(inner, clear, depth * 0.5 + 0.02),
			xf * Vector3(inner - sx * 2.2, clear, depth * 0.5 + 0.02), STONE_WALL.darkened(0.12))
		# A door leaf, swung open against the pier.
		b.box(_off(xf, Vector3(sx * (opening * 0.5 - 0.12), 0, -depth * 0.5 - opening * 0.24), PI * 0.5), Vector3(opening * 0.48, clear - 0.4, 0.22), TIMBER)
	# The lintel reaches into both piers, so it is thinner than they are: set
	# back from their faces, it shares none with them.
	b.box(_up(xf, clear), Vector3(opening + 0.2, top - clear, depth - 0.12), STONE_WALL.darkened(0.04))
	for k in [-0.33, 0.0, 0.33]:
		b.box(_off(xf, Vector3(k * opening, top, -depth * 0.3)), Vector3(1.4, 0.9, depth * 0.3), STONE_WALL)


# A banner on a pole: the pole's foot at the transform, the cloth streaming
# along +x from its head.
static func banner(b: LowPoly, xf: Transform3D, pole: float, length: float, drop: float, color: Color) -> void:
	b.column(xf, 0.09, 0.06, pole, 4, TIMBER)
	var top := pole - 0.15
	var steps := 3
	for i in steps:
		var x0 := length * i / steps
		var x1 := length * (i + 1) / steps
		var sag0 := 0.25 * sin(i * 1.3)
		var sag1 := 0.25 * sin((i + 1) * 1.3)
		var taper := 1.0 - 0.35 * float(i + 1) / steps
		var taper0 := 1.0 - 0.35 * float(i) / steps
		b.sheet(xf * Vector3(x0, top, sag0), xf * Vector3(x1, top, sag1),
			xf * Vector3(x1, top - drop * taper, sag1), xf * Vector3(x0, top - drop * taper0, sag0), color)


# An open-sided shed: four posts under a gabled roof (`model`: drawn as that).
static func shed(b: LowPoly, xf: Transform3D, w: float, d: float, post_h: float, roof_h: float, roof: Color, model: String = "") -> void:
	if model != "":
		b.stand_in(model, xf)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.box(_off(xf, Vector3(sx * w * 0.45, 0, sz * d * 0.45)), Vector3(0.3, post_h, 0.3), TIMBER)
	b.gable(_up(xf, post_h), Vector3(w + 0.8, roof_h, d + 0.8), roof, TIMBER_PALE)
	if model != "":
		b.stand_in_end()


# A market stall: a table, four poles and a striped awning sloping to the front (-z).
static func stall(b: LowPoly, xf: Transform3D, w: float, d: float, awning: Color) -> void:
	b.box(_off(xf, Vector3(0, 0, 0)), Vector3(w, 0.95, d * 0.5), TIMBER_PALE, TIMBER_PALE.lightened(0.1))
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * w * 0.5, 0, d * 0.45)), Vector3(0.14, 2.9, 0.14), TIMBER)
		b.box(_off(xf, Vector3(sx * w * 0.5, 0, -d * 0.45)), Vector3(0.14, 2.3, 0.14), TIMBER)
	var stripes := 4
	for i in stripes:
		var x0 := -w * 0.55 + w * 1.1 * i / stripes
		var x1 := -w * 0.55 + w * 1.1 * (i + 1) / stripes
		b.sheet(xf * Vector3(x0, 2.95, d * 0.5), xf * Vector3(x1, 2.95, d * 0.5),
			xf * Vector3(x1, 2.3, -d * 0.6), xf * Vector3(x0, 2.3, -d * 0.6), awning if i % 2 == 0 else CANVAS)


# --- Small things --------------------------------------------------------

# The models' own sizes against the solids they stand in for (a barrel 1.0 m
# tall and 0.88 across, a crate 0.8 tall), so a body stands on what is drawn.
const BARREL_FIT := Vector3(1.1, 1.11, 1.1)
const CRATE_FIT := Vector3(1.0, 0.93, 1.0)
const BARRELS := ["barrel_grey", "barrel_water", "barrel_ale"]
const CRATES := ["crate_plain", "crate_strapped", "crate_plain", "crate_broken"]


# One of `names`, the same one at the same spot on every client.
static func _one_of(names: Array, xf: Transform3D) -> String:
	return names[posmod(roundi(xf.origin.x * 7.0) * 31 + roundi(xf.origin.z * 7.0) * 17, names.size())]


static func barrel(b: LowPoly, xf: Transform3D, s: float = 1.0) -> void:
	b.stand_in(_one_of(BARRELS, xf), xf.scaled_local(BARREL_FIT * s))
	b.column(xf, 0.38 * s, 0.44 * s, 0.5 * s, 7, TIMBER_PALE)
	b.column(_up(xf, 0.5 * s), 0.44 * s, 0.36 * s, 0.5 * s, 7, TIMBER_PALE, TIMBER)
	b.stand_in_end()


static func crate(b: LowPoly, xf: Transform3D, s: float = 1.0) -> void:
	b.stand_in(_one_of(CRATES, xf), xf.scaled_local(CRATE_FIT * s))
	b.box(xf, Vector3(0.9, 0.8, 0.9) * s, TIMBER_PALE)
	b.stand_in_end()


# A signpost: a post and two boards pointing different ways, the long one along
# +x and the short one along +z. What is painted on them is the model's:
# signpost_town an anchor and a tower, signpost_weathered a pine and a skull,
# signpost_wild mountains and a barred gate. `turn` turns the model on the post,
# to point the right picture down the road.
static func signpost(b: LowPoly, xf: Transform3D, model: String = "signpost_weathered", turn: float = 0.0) -> void:
	b.stand_in(model, xf.rotated_local(Vector3.UP, turn))
	b.box(xf, Vector3(0.18, 2.6, 0.18), TIMBER)
	b.box(_off(xf, Vector3(0.55, 2.0, 0), 0.0), Vector3(1.3, 0.34, 0.08), TIMBER_PALE)
	b.box(_off(xf, Vector3(-0.2, 1.5, 0.5), PI * 0.5), Vector3(1.2, 0.3, 0.08), TIMBER_PALE)
	b.stand_in_end()


# A standing stone `w` wide and `h` tall, leaning `lean` radians.
static func standing_stone(b: LowPoly, xf: Transform3D, w: float, h: float, lean: float = 0.0, color: Color = STONE_DARK) -> void:
	b.column(xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO), w * 0.62, w * 0.36, h, 5, LowPoly.as_rock(color))


const HEADSTONES := ["headstone_a", "headstone_b", "headstone_c", "headstone_d", "headstone_e", "headstone_f"]
const GRAVE_EARTHS := ["grave_earth_a", "grave_earth_b", "grave_earth_a", "grave_earth_c", "grave_earth_d"]


# A grave marker, leaning a little.
static func grave(b: LowPoly, xf: Transform3D, lean: float) -> void:
	var stone := xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO)
	# The models face +z, this grave lies towards -z.
	b.stand_in(_one_of(HEADSTONES, xf), stone.rotated_local(Vector3.UP, PI))
	b.box(stone, Vector3(0.75, 1.15, 0.2), STONE_DARK.lightened(0.1))
	var earth := _off(xf, Vector3(0, 0, -1.1))
	b.stand_in(_one_of(GRAVE_EARTHS, earth), earth.rotated_local(Vector3.UP, PI))
	b.box(earth, Vector3(0.9, 0.18, 1.9), Color(0.30, 0.25, 0.20))
	b.stand_in_end()


# A fence of posts and two rails from `a` to `c` (both on the ground). A
# stretch that carries on from another leaves out its `first_post`: the other
# stretch's last post stands there already, and two posts in one place are
# every face drawn twice.
static func fence(b: LowPoly, a: Vector3, c: Vector3, first_post: bool = true) -> void:
	var along := c - a
	var length := Vector2(along.x, along.z).length()
	if length < 0.5:
		return
	var posts := maxi(2, int(length / 3.0) + 1)
	for i in posts:
		if i == 0 and not first_post:
			continue
		b.box(LowPoly.at(a.lerp(c, float(i) / (posts - 1))), Vector3(0.14, 1.15, 0.14), TIMBER_PALE)
	var yaw := atan2(-along.z, along.x)
	for y in [0.45, 0.9]:
		b.box(LowPoly.at((a + c) * 0.5 + Vector3(0, y, 0), yaw), Vector3(length, 0.09, 0.07), TIMBER_PALE)


# --- Camps ---------------------------------------------------------------

# The gnolls' own things, as their models were made (metres): a model is drawn
# at the size its solid asks for over this.
const TENTS := ["tent_a", "tent_b", "tent_c"]
const TENT_MADE := Vector2(3.2, 4.0)
const CANVAS_TENTS := ["canvas_tent_a", "canvas_tent_b"]
const CANVAS_TENT_MADE := Vector2(2.6, 3.2)
const PALES := ["pale_a", "pale_b", "pale_c", "pale_a", "pale_d", "pale_b", "pale_c", "pale_e"]
const PALE_MADE := 3.6
const PALE_RADIUS := 0.19
const GREAT_TENT := "greth_tent"
const GREAT_TENT_MADE := Vector2(6.0, 7.5)
const STAKES := ["stake_a", "stake_b", "stake_c", "stake_a", "stake_d", "stake_f", "stake_b", "stake_e"]
const STAKE_MADE := 3.6
const LOOKOUT_MADE := {"lookout": 6.0, "watch_tower": 7.5}
const WAR_BANNER_MADE := 7.5
# A totem's height is to the middle of its skull.
const TOTEM_TALL_MADE := 5.0
const TOTEM_SHORT_MADE := 3.9
# A fire bigger than this is the war camp's great one.
const GREAT_FIRE := 1.5


# A hide tent: a cone of stitched skins on crossed poles, its mouth facing -z.
# `model` draws the gnolls' own tent in its place ("" for a plain one), turned
# by `lie` to the ground's slope.
static func tent(b: LowPoly, xf: Transform3D, radius: float, height: float, color: Color = HIDE, model: String = "", lie: Basis = Basis.IDENTITY) -> void:
	if model != "":
		var made := TENT_MADE
		if model == GREAT_TENT:
			made = GREAT_TENT_MADE
		elif model in CANVAS_TENTS:
			made = CANVAS_TENT_MADE
		b.stand_in(model, Transform3D(lie * xf.basis, xf.origin).scaled_local(Vector3(radius / made.x, height / made.y, radius / made.x)))
	b.column(xf, radius, 0.12, height, 7, color)
	# The mouth, and a patch of darker hide.
	b.tri(xf * Vector3(-radius * 0.34, 0.02, -radius * 0.93), xf * Vector3(radius * 0.34, 0.02, -radius * 0.93),
		xf * Vector3(0, height * 0.52, -radius * 0.5), SHADOW)
	b.tri(xf * Vector3(radius * 0.72, 0.3, radius * 0.72), xf * Vector3(radius * 0.2, 0.3, radius * 1.0),
		xf * Vector3(radius * 0.3, height * 0.5, radius * 0.48), HIDE_DARK)
	for k in 3:
		b.column(xf * LowPoly.leaning(Vector3(0, height * 0.82, 0), k * TAU / 3.0 + 0.4, 0.38), 0.05, 0.03, height * 0.36, 3, TIMBER)
	if model != "":
		b.stand_in_end()


# A campfire's ring of stones and crossed logs (its flames: ZoneDressing.add_flame).
static func campfire(b: LowPoly, xf: Transform3D, s: float = 1.0, lie: Basis = Basis.IDENTITY, model: String = "") -> void:
	var drawn := Transform3D(lie * xf.basis, xf.origin)
	if model != "":
		b.stand_in(model, drawn.scaled_local(Vector3.ONE * s))
	elif s >= GREAT_FIRE:
		b.stand_in("fire_great", drawn.scaled_local(Vector3.ONE * (s / 1.8)))
	else:
		b.stand_in("fire_ring", drawn.scaled_local(Vector3.ONE * s))
	for i in 7:
		var a := i * TAU / 7.0
		b.blob(_off(xf, Vector3(cos(a) * 0.95 * s, 0.12, sin(a) * 0.95 * s)), Vector3(0.26, 0.2, 0.26) * s, 0.25, STONE_DARK)
	for i in 3:
		b.column(xf * LowPoly.leaning(Vector3(0, 0.1, 0), i * TAU / 3.0, 1.15), 0.1 * s, 0.08 * s, 0.95 * s, 4, TIMBER.darkened(0.3))
	b.stand_in_end()


# A skull totem: a pole, a horned skull, a crossbar hung with red feathers.
# `turn`: which way the skull looks, from the transform's back.
static func totem(b: LowPoly, xf: Transform3D, height: float, turn: float = PI) -> void:
	var drawn := xf.rotated_local(Vector3.UP, turn)
	if height > 4.3:
		b.stand_in("totem_tall", drawn.scaled_local(Vector3.ONE * ((height + 0.2) / TOTEM_TALL_MADE)))
	else:
		b.stand_in("totem_short", drawn.scaled_local(Vector3.ONE * ((height + 0.2) / TOTEM_SHORT_MADE)))
	b.column(xf, 0.14, 0.09, height, 5, TIMBER)
	b.blob(_up(xf, height + 0.2), Vector3(0.42, 0.46, 0.5), 0.12, BONE)
	for sx in [-1.0, 1.0]:
		b.cone(xf * LowPoly.leaning(Vector3(sx * 0.3, height + 0.35, 0), sx * PI * 0.5, 0.9), 0.1, 0.85, 4, BONE)
		b.sheet(xf * Vector3(sx * 0.75, height - 0.55, 0), xf * Vector3(sx * 0.95, height - 0.55, 0.05),
			xf * Vector3(sx * 0.9, height - 1.3, 0.1), xf * Vector3(sx * 0.72, height - 1.2, 0.0), BANNER_RED)
	b.box(_off(_up(xf, height - 0.6), Vector3.ZERO), Vector3(1.9, 0.1, 0.1), TIMBER)
	b.column(xf * LowPoly.leaning(Vector3(0.2, 0, 0.2), 0.8, 1.2), 0.05, 0.04, 1.2, 3, BONE)
	b.stand_in_end()


# One sharpened stake of a palisade.
static func stake(b: LowPoly, xf: Transform3D, height: float, lean: float = 0.0) -> void:
	b.stand_in(_one_of(STAKES, xf), (xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO)).scaled_local(Vector3(1.0, height / STAKE_MADE, 1.0)))
	b.column(xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO), 0.2, 0.17, height - 0.6, 5, TIMBER)
	b.cone(xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO) * LowPoly.at(Vector3(0, height - 0.6, 0)), 0.17, 0.6, 5, TIMBER_PALE)
	b.stand_in_end()


# One post of the bandits' palisade, side by side with the next.
static func pale(b: LowPoly, xf: Transform3D, height: float) -> void:
	b.stand_in(_one_of(PALES, xf), xf.scaled_local(Vector3(1.0, height / PALE_MADE, 1.0)))
	b.column(xf, PALE_RADIUS, PALE_RADIUS, height, 6, TIMBER)
	b.stand_in_end()


# A lookout: four legs, a railed platform and a small roof. `model` draws the
# gnolls' own or the bandits' in its place.
static func lookout(b: LowPoly, xf: Transform3D, height: float, model: String = "") -> void:
	if model != "":
		b.stand_in(model, xf.scaled_local(Vector3(1.0, height / float(LOOKOUT_MADE[model]), 1.0)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.column(xf * LowPoly.leaning(Vector3(sx * 1.5, 0, sz * 1.5), atan2(-sz, sx), 0.0), 0.14, 0.12, height, 4, TIMBER)
	b.box(_up(xf, height), Vector3(3.6, 0.2, 3.6), TIMBER_PALE)
	for i in 4:
		# Two rails run the full width and the other two stand between them, so
		# no two cross at a corner.
		var side := Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		b.box(xf * side * LowPoly.at(Vector3(0, height + 0.9, 1.75)), Vector3(3.6 if i % 2 == 0 else 3.4, 0.1, 0.1), TIMBER)
	b.column(_off(_up(xf, height + 2.2), Vector3.ZERO, PI * 0.25), 2.9, 0.0, 1.5, 4, ROOF_THATCH)
	# The roof's posts start inside the platform's thickness, not on its
	# underside, which they would share.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.box(_off(xf, Vector3(sx * 1.6, height + 0.1, sz * 1.6)), Vector3(0.12, 2.2, 0.12), TIMBER)
	# The ladder.
	b.box(xf * LowPoly.leaning(Vector3(0, 0, -1.9), 0.0, 0.16), Vector3(0.7, height + 0.2, 0.08), TIMBER_PALE)
	if model != "":
		b.stand_in_end()


# The gnolls' war banner on its pole, its face to +z and -z.
static func war_banner(b: LowPoly, xf: Transform3D, pole: float, length: float, drop: float) -> void:
	b.stand_in("war_banner", xf.rotated_local(Vector3.UP, PI * 0.5).scaled_local(Vector3.ONE * (pole / WAR_BANNER_MADE)))
	banner(b, xf, pole, length, drop, BANNER_RED)
	b.stand_in_end()


# --- Ruins ---------------------------------------------------------------

# A stone arch across x: two piers `span` apart (inside), `pier_h` to the
# spring of a round arch, `thick` in section and `depth` through.
static func arch(b: LowPoly, xf: Transform3D, span: float, pier_h: float, thick: float, depth: float, color: Color, stones: int = 9) -> void:
	var r := span * 0.5
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * (r + thick * 0.5), 0, 0)), Vector3(thick, pier_h, depth), color)
		b.box(_off(xf, Vector3(sx * (r + thick * 0.5), 0, 0)), Vector3(thick * 1.3, pier_h * 0.08, depth * 1.2), color.darkened(0.08))
	var seg := PI * (r + thick * 0.5) / stones * 1.12
	for i in stones:
		var a := PI * (i + 0.5) / stones
		var base := Vector3(cos(a) * r, pier_h + sin(a) * r, 0)
		# Each stone overlaps its neighbours along the curve, so no two
		# neighbours (nor a stone and its pier) are as deep as each other:
		# their faces would lie in one plane where they overlap.
		b.box(xf * Transform3D(Basis(Vector3(0, 0, 1), a - PI * 0.5), base), Vector3(seg, thick, depth * (0.95 if i % 2 == 0 else 0.9)), color.darkened(0.03 * (i % 2)))


# A tall thin spire, snapped off at a slant if `broken`.
static func spire(b: LowPoly, xf: Transform3D, radius: float, height: float, color: Color, broken: bool = false) -> void:
	color = LowPoly.as_rock(color)
	if broken:
		b.column(xf, radius, radius * 0.55, height, 6, color, color.darkened(0.25))
	else:
		b.column(xf, radius, radius * 0.5, height * 0.62, 6, color)
		b.column(_up(xf, height * 0.62), radius * 0.5, 0.0, height * 0.38, 6, color.lightened(0.04))


# --- The town's furniture --------------------------------------------------

# A lamp post `height` tall: a post, an arm along +x and a lantern under its
# end, whose panes are the town's lit glass. Returns where the light is.
# The model's arm reaches along -z; this lamp's reaches along +x.
static func lamp_post(b: LowPoly, xf: Transform3D, height: float = 3.4) -> Vector3:
	b.stand_in("lamp_post_iron", xf.rotated_local(Vector3.UP, -PI * 0.5).scaled_local(Vector3.ONE * height / 3.4))
	b.box(xf, Vector3(0.16, height, 0.16), TIMBER)
	b.box(_off(xf, Vector3(0.38, height - 0.32, 0)), Vector3(0.9, 0.1, 0.1), TIMBER)
	var hang := Vector3(0.72, height - 0.78, 0)
	# A cap over the glass and a plate under it, both wider than it is.
	b.column(_off(xf, hang + Vector3(0, 0.36, 0), PI * 0.25), 0.2, 0.04, 0.16, 4, IRON)
	b.box(_off(xf, hang + Vector3(0, -0.06, 0)), Vector3(0.3, 0.06, 0.3), IRON)
	b.stand_in_end()
	return xf * (Vector3(0.5, 2.9, 0) * height / 3.4)


# A notice board facing -z: two posts, a board between them under a little
# roof, and the notices pinned to it (each sunk a little into the board and
# standing proud of it, none over another).
static func notice_board(b: LowPoly, xf: Transform3D) -> void:
	b.stand_in("notice_board", xf)
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * 1.05, 0, 0)), Vector3(0.16, 2.3, 0.16), TIMBER)
	b.box(_off(xf, Vector3(0, 0.85, 0)), Vector3(1.94, 1.25, 0.08), TIMBER_PALE)
	b.gable(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 2.3, 0)), Vector3(0.7, 0.3, 2.6), ROOF_THATCH)
	var notices := [
		[-0.62, 1.42, 0.5, 0.56, CANVAS], [0.0, 1.5, 0.44, 0.5, CANVAS.lightened(0.12)], [0.58, 1.36, 0.52, 0.62, CANVAS.darkened(0.08)],
		[-0.56, 0.95, 0.42, 0.36, CANVAS.darkened(0.14)], [0.02, 0.98, 0.5, 0.4, CANVAS], [0.6, 0.94, 0.4, 0.32, CANVAS.lightened(0.08)],
	]
	for n in notices:
		b.box(_off(xf, Vector3(n[0], n[1], -0.048)), Vector3(n[2], n[3], 0.03), n[4])
	# A red seal on the Watch's bill.
	b.box(_off(xf, Vector3(-0.62, 1.48, -0.062)), Vector3(0.1, 0.1, 0.02), BANNER_RED)
	b.stand_in_end()


# The well: a stone ring, two posts and a small roof over the winch.
static func well(b: LowPoly, xf: Transform3D) -> void:
	b.column(xf, 1.4, 1.4, 0.9, 8, STONE_DARK, SHADOW)
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * 1.3, 0, 0)), Vector3(0.18, 2.6, 0.18), TIMBER)
	b.gable(_up(xf, 2.6), Vector3(3.4, 0.9, 2.0), ROOF_THATCH)
	b.column(xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(1.2, 2.2, 0)), 0.09, 0.09, 2.4, 5, TIMBER_PALE)


# A handcart, its shafts along -z.
static func cart(b: LowPoly, xf: Transform3D) -> void:
	b.box(_off(xf, Vector3(0, 0.6, 0)), Vector3(1.3, 0.12, 2.2), TIMBER_PALE)
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * 0.62, 0.72, 0)), Vector3(0.06, 0.4, 2.2), TIMBER)
		# A wheel: a short column on its side, outside the bed.
		b.column(xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(sx * 0.78 + 0.05, 0.55, 0.2)), 0.55, 0.55, 0.1, 9, TIMBER)
		b.box(xf * LowPoly.leaning(Vector3(sx * 0.5, 0.62, -1.1), 0.0, -1.35), Vector3(0.07, 1.5, 0.07), TIMBER)
	b.box(_off(xf, Vector3(0, 0.72, 1.07)), Vector3(1.18, 0.4, 0.06), TIMBER)


# A stack of split logs along x.
static func woodpile(b: LowPoly, xf: Transform3D, length: float = 2.0) -> void:
	var r := 0.17
	for row in 3:
		for k in 4 - row:
			var z := (k - (3 - row) * 0.5) * r * 2.05
			b.column(xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(length * 0.5, r + row * r * 1.78, z)), r, r, length, 6, TIMBER_PALE.darkened(0.06 * row))


# A pell: the post a guard practises cuts on.
static func training_post(b: LowPoly, xf: Transform3D) -> void:
	b.column(xf, 0.15, 0.13, 1.9, 6, TIMBER)
	b.box(_off(xf, Vector3(0, 1.25, 0)), Vector3(1.3, 0.1, 0.1), TIMBER)
	b.blob(_up(xf, 2.05), Vector3(0.24, 0.26, 0.24), 0.12, ROOF_THATCH)


# An anvil on its block.
static func anvil(b: LowPoly, xf: Transform3D) -> void:
	b.column(xf, 0.32, 0.28, 0.5, 7, TIMBER)
	b.box(_up(xf, 0.5), Vector3(0.78, 0.2, 0.26), IRON)
	b.box(_off(xf, Vector3(0.1, 0.7, 0)), Vector3(0.5, 0.1, 0.34), IRON.lightened(0.1))


# A trough of water, long along z.
static func trough(b: LowPoly, xf: Transform3D, length: float = 1.8) -> void:
	b.box(xf, Vector3(0.7, 0.5, length), TIMBER)
	var was := b.solid
	b.solid = false
	b.box(_up(xf, 0.5), Vector3(0.56, 0.03, length - 0.14), WATER)
	b.solid = was


# A rack of spears along x.
static func weapon_rack(b: LowPoly, xf: Transform3D) -> void:
	for sx in [-1.0, 1.0]:
		b.box(_off(xf, Vector3(sx * 0.8, 0, 0)), Vector3(0.1, 1.3, 0.1), TIMBER)
	b.box(_off(xf, Vector3(0, 1.1, 0)), Vector3(1.8, 0.08, 0.08), TIMBER_PALE)
	b.box(_off(xf, Vector3(0, 0.25, 0)), Vector3(1.8, 0.08, 0.08), TIMBER_PALE)
	for k in 4:
		var x := -0.6 + k * 0.4
		b.column(xf * LowPoly.leaning(Vector3(x, 0.02, 0.22), PI, 0.1), 0.03, 0.03, 2.2, 4, TIMBER_PALE)
		b.cone(xf * LowPoly.leaning(Vector3(x, 0.02, 0.22), PI, 0.1) * LowPoly.at(Vector3(0, 2.2, 0)), 0.07, 0.3, 4, IRON.lightened(0.25))


static func hay_bale(b: LowPoly, xf: Transform3D, s: float = 1.0) -> void:
	b.box(xf, Vector3(1.2, 0.75, 0.8) * s, ROOF_THATCH)


# A kitchen garden bed `w` by `d`: turned earth and rows of green, drawn only
# (it starts under the ground and ends above it, so it shares no face with it).
static func garden_bed(b: LowPoly, xf: Transform3D, w: float, d: float) -> void:
	var was := b.solid
	b.solid = false
	b.box(_up(xf, -0.1), Vector3(w, 0.2, d), EARTH)
	var rows := maxi(1, int(d / 0.8))
	for r in rows:
		var z := -d * 0.5 + (r + 0.5) * d / rows
		var plants := maxi(2, int(w / 0.7))
		for k in plants:
			var x := -w * 0.5 + (k + 0.5) * w / plants
			b.blob(_off(xf, Vector3(x, 0.24, z)), Vector3(0.2, 0.18, 0.2), 0.2, LEAF)
	b.solid = was


# A sign hung from a bracket on a wall: the bracket reaches out along -z from
# the transform (which is on the wall's face, at the bracket's height).
static func hanging_sign(b: LowPoly, xf: Transform3D, color: Color) -> void:
	b.box(_off(xf, Vector3(0, 0, -0.55)), Vector3(0.08, 0.08, 1.2), IRON)
	b.box(_off(xf, Vector3(0, -0.85, -0.7)), Vector3(0.06, 0.7, 0.8), color)
	b.box(_off(xf, Vector3(0, -0.15, -0.7)), Vector3(0.03, 0.15, 0.03), IRON)
