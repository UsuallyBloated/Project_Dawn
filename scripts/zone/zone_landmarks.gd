@tool
class_name ZoneLandmarks
extends ZoneDressing

# The zone's set pieces outside the town: what stands at each camp and at the
# places the composition sketches name (the pass, the Sunken Barrow's ward
# stones and door, the Ossuary on its crest, the Wraith Gate's arch, the
# Broken Crypt, the gnolls' and bandits' camps, the graves, the dens). Each
# is built from the prop kit (zone_props.gd) on the ground at its place in
# data/zone_layout.gd, so a set piece follows its SITES entry.
#
# Placeholder shapes (see zone_dressing.gd): they tell a player where they are
# and what lives there, and the mobs themselves are the server's
# (zone_camps.toml). Every solid here stands in a body's way through the
# zone's obstacle data, except what is built with `solid = false`: a dais or
# a flight of steps is a floor the camp's mobs stand on, and the server has no
# floors above the ground yet, so those are drawn and walked through.

# How far a camp's dressing is drawn, and a landmark meant to be seen from
# across the zone (0: always).
const CAMP_RANGE := 1100.0
const FLAME_RANGE := 700.0
const LANDMARK_RANGE := 0.0
# How far the pass's braziers and its two old stones stand either side of the
# road's line, metres.
const PASS_BRAZIER_OFF := 8.0
const PASS_STONE_OFF := 11.0
# Standing on scenery (docs/design/standing_on_scenery.md): a step rises no more
# than this, under the half metre a body steps up (world/obstacles.rs STEP_UP).
const STEP_RISE := 0.45
# How far the Ossuary's dais is set down into its hillside.
const DAIS_SUNK := 5.0

const MOSSY_STONE := Color(0.40, 0.43, 0.37, LowPoly.PAINT_SLAB)
const BONE_STONE := Color(0.80, 0.77, 0.67, LowPoly.PAINT_MASONRY)
const DIRT := Color(0.36, 0.29, 0.20, LowPoly.PAINT_EARTH)
const SICK := Color(0.62, 0.66, 0.26)
const WEB := Color(0.66, 0.68, 0.67, LowPoly.PAINT_SILK)
const WRAITH_LIGHT := Color(0.45, 0.92, 1.0)
const BARROW_LIGHT := Color(0.62, 1.0, 0.38)
# What lies about a gnoll camp (_litter).
const LITTER := ["litter_a", "litter_b", "litter_d", "litter_c"]
const SCATTER := ["scatter_a", "scatter_b", "scatter_c"]


func _build() -> void:
	_build_pass()
	_build_barrow()
	_build_ossuary()
	_build_wraith_gate()
	_build_crypt()
	_build_raider_camp()
	_build_war_camp()
	_build_bandit_outpost()
	_build_bonepile()
	_build_graves()
	_build_dens()
	_build_festering_mound()
	_build_spider_copse()
	_build_doors()
	_build_overlook()
	_build_milestones()
	ZoneBridges.new(self).build_all()
	_build_lookout_tors()
	_build_great_tor()
	_build_beach()


func _site(site_name: String) -> Vector2:
	return ZoneLayout.SITES[site_name]


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


# A point `radius` from `center` at `angle` (0 is east, a quarter turn north).
static func _around(center: Vector2, radius: float, angle: float) -> Vector2:
	return center + Vector2(cos(angle), sin(angle)) * radius


# The yaw that turns a prop's front (-z) from `from` towards `to`.
static func _facing(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return atan2(-d.x, -d.y)


# A campfire with its light and smoke.
func _fire(b: LowPoly, at: Vector2, size: float = 1.0, model: String = "") -> void:
	ZoneProps.campfire(b, stand(at), size, lie(at, 1.2 * size), model)
	# A cook fire is kept low, under its pot.
	var tall := size * (0.6 if model == "cook_pot" else 1.0)
	add_flame(on_ground(at, 0.12), 1.7 * tall, FLAME_RANGE)
	add_flame(on_ground(at + Vector2(0.34, 0.16) * size, 0.1), 1.05 * tall, FLAME_RANGE)
	add_flame(on_ground(at + Vector2(-0.3, -0.2) * size, 0.1), 1.2 * tall, FLAME_RANGE)
	add_light(on_ground(at, 1.2 * size), ZoneProps.FLAME, 2.0 * size, 14.0 * size, true)
	add_smoke(on_ground(at, 1.6 * size), 1.3 * size)


# A ring (or an arc) of palisade stakes round `center`, leaning out a little.
func _palisade(b: LowPoly, center: Vector2, radius: float, from_angle: float, to_angle: float, height: float, rng: RandomNumberGenerator) -> void:
	var count := maxi(2, int(absf(to_angle - from_angle) * radius / 1.5))
	for i in count + 1:
		var a := lerpf(from_angle, to_angle, float(i) / count)
		var at := _around(center, radius + rng.randf_range(-0.25, 0.25), a)
		ZoneProps.stake(b, stand(at, _facing(at, center) + PI), height * rng.randf_range(0.85, 1.12), rng.randf_range(0.05, 0.2))


# A model nothing stops at, laid along the slope at a map point.
func _lay(b: LowPoly, piece: String, p: Vector2, yaw: float) -> void:
	var here := stand(p, yaw)
	b.stand_in(piece, Transform3D(lie(p, 0.8) * here.basis, here.origin))
	b.stand_in_end()


# What the gnolls drop: bones, a hide pegged out, arrows, straw, on the ground
# between `from` and `to` metres of `center`. Its own dice, so nothing that
# stops a body moves by it.
func _litter(b: LowPoly, center: Vector2, from: float, to: float, count: int, seed_value: int) -> void:
	var rng := _rng(seed_value)
	for i in count:
		_lay(b, LITTER[i % LITTER.size()], _around(center, sqrt(rng.randf_range(from * from, to * to)), rng.randf() * TAU), rng.randf() * TAU)


# --- The pass ------------------------------------------------------------

# Four braziers on stone piers at the pass's mouths, and the two old stones
# that mark the way north, either side of the road (the Coldrun's gorge runs
# down the pass's west side, so they keep to the road's verges).
func _build_pass() -> void:
	var b := LowPoly.new(101)
	var glow := LowPoly.new(102)
	var half := PASS_BRAZIER_OFF
	for z in [ZoneLayout.PASS_SOUTH - 6.0, ZoneLayout.PASS_NORTH + 6.0]:
		for sx in [-1.0, 1.0]:
			var at := Vector2(ZoneLayout.PASS_ROAD_X + sx * half, z)
			b.box(stand(at), Vector3(2.0, 4.2, 2.0), ZoneProps.STONE_DARK)
			b.column(stand(at, 0.0, 4.2), 0.5, 0.9, 0.7, 6, Color(0.2, 0.2, 0.22))
			glow.cone(stand(at, 0.0, 4.9), 0.7, 1.7, 5, ZoneProps.FLAME)
			add_light(on_ground(at, 6.0), ZoneProps.FLAME, 3.0, 26.0, true)
	for sx in [-1.0, 1.0]:
		var at := Vector2(ZoneLayout.PASS_ROAD_X + sx * PASS_STONE_OFF, ZoneLayout.PASS_SOUTH - 34.0)
		ZoneProps.standing_stone(b, stand(at, sx * 0.4), 3.0, 11.0, sx * 0.05)
	ZoneProps.signpost(b, stand(Vector2(ZoneLayout.PASS_ROAD_X + 9.0, ZoneLayout.PASS_SOUTH - 46.0), 0.3))
	add_piece(b, "Pass", 2600.0)
	add_glow(glow, "PassFires", 3.0, 2600.0)


# --- The Sunken Barrow ---------------------------------------------------

# The ward stones round the pit's rim, some fallen; the barrow's door in the
# pit's west wall, with the sick light behind it; bones on the pit's floor.
func _build_barrow() -> void:
	var b := LowPoly.new(111)
	var glow := LowPoly.new(112)
	var rng := _rng(111)
	var pit := _site("The Sunken Barrow")
	var stones := 16
	for i in stones:
		var at := _around(pit, 214.0 + rng.randf_range(-6, 6), i * TAU / stones + rng.randf_range(-0.08, 0.08))
		var fallen := i % 4 == 2
		ZoneProps.standing_stone(b, stand(at, rng.randf() * TAU, 0.6 if fallen else 0.0), 2.4, rng.randf_range(7.0, 9.5),
			1.45 if fallen else rng.randf_range(-0.12, 0.22), ZoneProps.STONE_DARK.lightened(0.08))
	add_piece(b, "WardStones", LANDMARK_RANGE)

	var door := LowPoly.new(113)
	var mouth := ZoneLayout.BARROW_MOUTH
	# The door looks east, across the pit's floor.
	var xf := stand(mouth, -PI * 0.5)
	# Big enough to be the thing the eye goes to from the pit's far rim, 300 m off.
	for sx in [-1.0, 1.0]:
		door.box(xf.translated_local(Vector3(sx * 6.4, 0, 0)), Vector3(3.2, 13.0, 4.0), ZoneProps.STONE_DARK)
	door.box(xf.translated_local(Vector3(0, 13.0, 0)), Vector3(19.0, 3.0, 4.8), ZoneProps.STONE_DARK.lightened(0.05))
	door.box(xf.translated_local(Vector3(0, 0, 3.0)), Vector3(10.0, 12.8, 2.0), ZoneProps.SHADOW)
	for i in 9:
		door.blob(xf.translated_local(Vector3(rng.randf_range(-13, 13), rng.randf_range(4, 14), rng.randf_range(6, 16))),
			Vector3(rng.randf_range(5, 9), rng.randf_range(3, 6), rng.randf_range(5, 9)), 0.25, Color(ZoneLayout.COLOR_BARROW_EARTH.lightened(0.1), LowPoly.PAINT_EARTH))
	glow.sheet(xf * Vector3(-4.6, 0.3, 1.8), xf * Vector3(4.6, 0.3, 1.8), xf * Vector3(4.6, 12.2, 1.8), xf * Vector3(-4.6, 12.2, 1.8), BARROW_LIGHT)
	add_light(xf * Vector3(0, 6.0, -6.0), BARROW_LIGHT, 6.0, 60.0)
	for i in 9:
		var at := pit + Vector2(rng.randf_range(-70, 40), rng.randf_range(-55, 55))
		door.blob(stand(at, rng.randf() * TAU, 0.2), Vector3(1.6, 0.5, 1.4), 0.3, ZoneProps.BONE)
		door.cone(stand(at + Vector2(0.4, 0.3), rng.randf() * TAU, 0.3), 0.12, 1.3, 4, ZoneProps.BONE)
	add_piece(door, "BarrowDoor", 1400.0)
	add_glow(glow, "BarrowLight", 2.2, 1400.0)


# --- The Ossuary ---------------------------------------------------------

# Bone-pale spires on the western hills' crest, tall enough to be picked out
# from the town's east road at sunset.
func _build_ossuary() -> void:
	var b := LowPoly.new(121)
	var rng := _rng(121)
	var at := ZoneLayout.OSSUARY_RUIN
	# What stands within the dais stands on its floor, not on the hillside
	# under it (a foot sunk under the floor would stand up through it as a
	# wall nobody sees; tools/check_standables.gd).
	var dais_top := ground(at) + 0.9
	var on_dais := func(p: Vector2) -> float:
		return maxf(0.0, dais_top - ground(p)) if p.distance_to(at) < 30.5 else 0.0
	ZoneProps.spire(b, stand(at), 3.4, 46.0, BONE_STONE)
	var ring := 9
	for i in ring:
		var p := _around(at, 24.0 + rng.randf_range(-3, 3), i * TAU / ring + rng.randf_range(-0.1, 0.1))
		ZoneProps.spire(b, stand(p, rng.randf() * TAU, on_dais.call(p)), rng.randf_range(1.6, 2.5), rng.randf_range(20.0, 36.0), BONE_STONE, i % 3 == 1)
	for i in 3:
		var p := _around(at, 13.0, i * TAU / 3.0 + 0.5)
		ZoneProps.arch(b, stand(p, i * TAU / 3.0 + 0.5, on_dais.call(p)), 9.0, 6.0, 1.6, 1.8, BONE_STONE.darkened(0.06), 7)
	# The dais the spires stand on, a floor (docs/design/standing_on_scenery.md):
	# 0.9 m over the ground at its middle and set down into the hillside, so
	# its west side is level with the slope and walked onto, and its east side
	# is a plinth over the falling ground, a drop.
	b.standable = true
	b.column(stand(at, 0.0, -DAIS_SUNK), 30.0, 29.6, 0.9 + DAIS_SUNK, 12, BONE_STONE.darkened(0.18))
	b.standable = false
	# Fallen stones, those on the dais lying on its floor.
	for i in 12:
		var p := _around(at, rng.randf_range(8, 40), rng.randf() * TAU)
		b.blob(stand(p, rng.randf() * TAU, 0.3 + on_dais.call(p)), Vector3(1.3, 0.9, 1.1) * rng.randf_range(0.7, 1.6), 0.25, BONE_STONE)
	add_piece(b, "Ossuary", LANDMARK_RANGE)


# --- The Wraith Gate -----------------------------------------------------

# The arch on the plateau, its opening filled with cold light and facing the
# cliff, so it is seen from the flats below.
func _build_wraith_gate() -> void:
	var b := LowPoly.new(131)
	var glow := LowPoly.new(132)
	var rng := _rng(131)
	var at := ZoneLayout.WRAITH_GATE_ARCH
	var span := 20.0
	var pier := 26.0
	# The arch runs north to south, so its opening faces west and east.
	var xf := stand(at, PI * 0.5)
	ZoneProps.arch(b, xf, span, pier, 6.0, 7.0, ZoneProps.STONE_DARK, 11)
	# The steps under the arch, a floor (docs/design/standing_on_scenery.md):
	# each rises STEP_RISE, a step a body takes.
	b.standable = true
	for step in 3:
		# Each step stands on the one below (sunk a finger into it) and not on
		# the ground, where three undersides would lie in one plane.
		var foot := 0.0 if step == 0 else STEP_RISE * step - 0.02
		b.box(xf.translated_local(Vector3(0, foot, 0)), Vector3(span + 18.0 - step * 4.0, STEP_RISE * (step + 1) - foot, 16.0 - step * 3.0), ZoneProps.STONE_DARK.lightened(0.04 * step))
	b.standable = false
	for i in 6:
		var p := at + Vector2(rng.randf_range(-34, 34), rng.randf_range(-44, 44))
		if absf(p.y - at.y) < 18.0 and absf(p.x - at.x) < 8.0:
			continue
		ZoneProps.spire(b, stand(p, rng.randf() * TAU), 2.2, rng.randf_range(7.0, 18.0), ZoneProps.STONE_DARK.lightened(0.05), true)
	add_piece(b, "WraithGate", LANDMARK_RANGE)

	# The light: the opening's shape as a fan of triangles.
	var r := span * 0.5
	var lift := 1.8
	glow.sheet(xf * Vector3(-r, lift, 0), xf * Vector3(r, lift, 0), xf * Vector3(r, pier, 0), xf * Vector3(-r, pier, 0), WRAITH_LIGHT)
	var fan := 8
	for i in fan:
		var a0 := PI * i / fan
		var a1 := PI * (i + 1) / fan
		glow.tri(xf * Vector3(0, pier, 0), xf * Vector3(cos(a0) * r, pier + sin(a0) * r, 0), xf * Vector3(cos(a1) * r, pier + sin(a1) * r, 0), WRAITH_LIGHT)
	add_glow(glow, "WraithGateLight", 1.5, LANDMARK_RANGE)
	add_light(on_ground(at, 16.0), WRAITH_LIGHT, 6.0, 70.0)


# --- The Broken Crypt ----------------------------------------------------

# A roofless mausoleum in the wood's bowl: broken walls, toppled columns, a
# sarcophagus with its lid pushed off.
func _build_crypt() -> void:
	var b := LowPoly.new(141)
	var rng := _rng(141)
	var at := ZoneLayout.BROKEN_CRYPT
	var half := Vector2(11.0, 15.0)
	# The walls, as stretches of different heights with gaps between them.
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var c: Vector2 = corners[(side + 1) % 4]
		var pieces := 4
		for i in pieces:
			if rng.randf() < 0.22 or (side == 0 and i == 1):
				continue
			var p0 := at + a.lerp(c, float(i) / pieces)
			var p1 := at + a.lerp(c, float(i + 0.86) / pieces)
			# Drawn backwards round the corners, so the merlons (on a run's
			# left) stand on the outside.
			ZoneProps.wall(b, on_ground(p1), on_ground(p0), rng.randf_range(1.6, 6.5), 1.3, MOSSY_STONE)
		b.column(stand(at + a), 1.1, 0.9, rng.randf_range(4.0, 8.0), 6, MOSSY_STONE.lightened(0.06))
	for i in 6:
		var p := at + Vector2(-6.0 if i % 2 == 0 else 6.0, -9.0 + (i / 2) * 9.0)
		if rng.randf() < 0.4:
			b.column(stand(p, rng.randf() * TAU, 0.5) * Transform3D(Basis(Vector3.RIGHT, 1.5), Vector3.ZERO), 0.7, 0.6, 5.0, 6, ZoneProps.STONE_PALE.darkened(0.15))
		else:
			b.column(stand(p), 0.7, 0.6, rng.randf_range(2.5, 6.0), 6, ZoneProps.STONE_PALE.darkened(0.15))
	b.box(stand(at), Vector3(1.6, 1.1, 3.2), ZoneProps.STONE_DARK)
	b.box(stand(at + Vector2(1.0, 0.4), 0.35, 0.7) * Transform3D(Basis(Vector3(0, 0, 1), -0.5), Vector3.ZERO), Vector3(1.8, 0.25, 3.4), ZoneProps.STONE_DARK.lightened(0.08))
	# The two steps up to the crypt's door, a floor: the lower one STEP_RISE
	# over the ground at its south edge, the upper one STEP_RISE over that
	# (the ground falls to the south, so each is set by the one below it).
	b.standable = true
	var low := at + Vector2(0, -22.0)
	var high := at + Vector2(0, -19.0)
	var low_top := ground(low + Vector2(0, -1.5)) + STEP_RISE * 0.6
	var high_top := low_top + STEP_RISE
	_slab(b, low, Vector2(4.0, 3.0), 0.0, low_top, MOSSY_STONE)
	_slab(b, high, Vector2(4.0, 3.0), 0.0, high_top, MOSSY_STONE.lightened(0.03))
	b.standable = false
	add_piece(b, "BrokenCrypt", 1800.0)


# --- The beach -----------------------------------------------------------

const DRIFTWOOD := Color(0.62, 0.58, 0.51, LowPoly.PAINT_LOG)
const DRIFTWOOD_DARK := Color(0.47, 0.43, 0.37, LowPoly.PAINT_LOG)
const HULL_TAR := Color(0.24, 0.20, 0.17, LowPoly.PAINT_HULL)

# What the sea left on the Sundered Bay's sand (docs/design/coast_and_ocean.md,
# slice 4): a ship's hull on its side, half sunk, its ribs standing out of it
# and its mast broken off beside it; small boats turned over above the tide
# line; driftwood along it. Every piece on dry sand (ZoneLayout.BEACH_WRECK,
# BEACH_BOATS, DRIFTWOOD), every one a solid stood on like any other.
func _build_beach() -> void:
	var b := LowPoly.new(171)
	var rng := _rng(171)
	# The hull lies on its side, its deck to the sea: the planked side it lies
	# on a long low block sunk in the sand, the keel along its top edge, the
	# ribs that are left standing up out of the open side.
	var at: Vector2 = ZoneLayout.BEACH_WRECK
	var hull := stand(at, ZoneLayout.BEACH_WRECK_YAW, -0.45)
	b.box(hull, Vector3(3.1, 1.25, 9.6), HULL_TAR)
	b.box(hull.translated_local(Vector3(-1.2, 1.1, 0.25)), Vector3(0.42, 0.37, 10.3), ZoneProps.TIMBER)
	for i in 6:
		var z := -3.9 + i * 1.55
		var lean := rng.randf_range(-0.22, 0.12)
		var tall := rng.randf_range(1.5, 2.6) * (0.55 if i == 0 or i == 5 else 1.0)
		b.column(hull.translated_local(Vector3(0.95, 0.9, z)) * Transform3D(Basis(Vector3(0, 0, 1), -0.35 + lean), Vector3.ZERO),
			0.13, 0.09, tall, 5, ZoneProps.TIMBER_PALE)
	# The mast, snapped off and lying in the sand towards the water.
	var mast_at: Vector2 = at + Vector2(-5.5, -3.0)
	b.column(stand(mast_at, ZoneLayout.BEACH_WRECK_YAW + 1.1, 0.12) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -3.6)),
		0.24, 0.18, 7.2, 6, ZoneProps.TIMBER)
	add_piece(b, "BeachWreck", 900.0)

	# The boats, turned over: a hull keel up is a long low ridge.
	var boats := LowPoly.new(172)
	for i in ZoneLayout.BEACH_BOATS.size():
		var entry: Array = ZoneLayout.BEACH_BOATS[i]
		var p: Vector2 = entry[0]
		var yaw: float = entry[1]
		var boat := stand(p, yaw, -0.08)
		boats.stand_in("boat_upturned_ash" if i % 2 == 1 else "boat_upturned_tar", boat.translated_local(Vector3(0, 0.04, 0)))
		boats.gable(boat, Vector3(1.5, 0.72, 3.7), HULL_TAR, ZoneProps.TIMBER)
		# An oar beside it.
		var oar := stand(p + Vector2(cos(yaw), -sin(yaw)) * 1.35, yaw + 0.15, -0.02)
		boats.stand_in("boat_oar", oar.scaled_local(Vector3(1.0, 1.0, 1.2)))
		boats.box(oar, Vector3(0.12, 0.07, 2.4), ZoneProps.TIMBER_PALE)
		boats.stand_in_end()
	add_piece(boats, "BeachBoats", 700.0)

	# Driftwood: bleached logs on their sides, a stub of root at one end.
	var drift := LowPoly.new(173)
	for entry in ZoneLayout.DRIFTWOOD:
		var p: Vector2 = entry[0]
		var yaw: float = entry[1]
		var length: float = entry[2]
		var r := rng.randf_range(0.16, 0.27)
		var log_xf := stand(p, yaw, r * 0.55) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -length * 0.5))
		drift.column(log_xf, r, r * 0.7, length, 6, DRIFTWOOD if rng.randf() < 0.6 else DRIFTWOOD_DARK)
		drift.blob(stand(p, yaw, r * 0.9) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -length * 0.5 - r * 0.6)),
			Vector3(r * 1.7, r * 1.4, r * 1.5), 0.3, DRIFTWOOD_DARK)
	add_piece(drift, "Driftwood", 500.0)


# --- The gnolls ----------------------------------------------------------

# The raiders' camp by the east road: hide tents round a fire, a skull totem,
# a line of stakes on the town's side, and the wagon they took.
func _build_raider_camp() -> void:
	var b := LowPoly.new(151)
	var rng := _rng(151)
	var at := _site("Gnoll Raider Camp")
	var tents := 0
	for offset in [Vector2(-10, 7), Vector2(9, 9), Vector2(-3, -11), Vector2(12, -5)]:
		var p: Vector2 = at + offset
		ZoneProps.tent(b, stand(p, _facing(p, at)), rng.randf_range(2.6, 3.4), rng.randf_range(3.4, 4.2), ZoneProps.HIDE, ZoneProps.TENTS[tents % 3], lie(p, 3.0))
		tents += 1
	_fire(b, at)
	_lay(b, "spit", at, 0.5)
	_litter(b, at, 4.0, 13.0, 9, 154)
	ZoneProps.totem(b, stand(at + Vector2(4.5, 3.0), 0.4), 4.6, 0.0)
	ZoneProps.totem(b, stand(at + Vector2(-14, -5), 1.9), 3.6)
	_palisade(b, at, 21.0, PI * 0.7, PI * 1.3, 2.6, rng)
	for i in 5:
		var p := at + Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7))
		if p.distance_to(at) < 2.5:
			continue
		if i % 2 == 0:
			ZoneProps.barrel(b, stand(p))
		else:
			ZoneProps.crate(b, stand(p, rng.randf() * TAU))
	for i in 3:
		var log_at := stand(at + Vector2(-2.6 + i * 2.4, 2.8), 0.3 + i, 0.25)
		# The log lies along its transform's z; the model was made along x.
		b.stand_in("log_seat", log_at.translated_local(Vector3(0, -0.22, 0.9)).rotated_local(Vector3.UP, PI * 0.5))
		b.column(log_at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.22, 0.2, 1.8, 5, ZoneProps.TIMBER)
		b.stand_in_end()
	add_piece(b, "GnollRaiderCamp", CAMP_RANGE)

	# The wagon, on its side by the road.
	var w := LowPoly.new(153)
	var wagon := stand(ZoneLayout.WAGON_WRECK, 0.7) * Transform3D(Basis(Vector3(0, 0, 1), 0.38), Vector3(0, 0.4, 0))
	w.stand_in("wagon_wreck", wagon.translated_local(Vector3(0, 0.45, 0)))
	w.box(wagon, Vector3(2.0, 0.9, 4.0), ZoneProps.TIMBER_PALE)
	# The pole leaves the bed part way up its end, not along its underside
	# (which the two would share where they overlap).
	w.box(wagon.translated_local(Vector3(0, 0.3, 3.0)), Vector3(0.14, 0.14, 2.4), ZoneProps.TIMBER)
	for wheel in [Vector3(1.15, 0.3, -1.3), Vector3(1.15, 0.3, 1.3)]:
		w.column(wagon.translated_local(wheel) * Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3.ZERO), 0.75, 0.75, 0.16, 8, ZoneProps.TIMBER)
	var loose := stand(ZoneLayout.WAGON_WRECK + Vector2(2.6, -1.2), 0.2, 0.08) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	w.stand_in("wagon_wheel", loose)
	w.column(loose, 0.75, 0.75, 0.16, 8, ZoneProps.TIMBER)
	w.stand_in_end()
	_lay(w, "litter_c", ZoneLayout.WAGON_WRECK + Vector2(-2.2, -2.6), 0.8)
	_lay(w, "litter_d", ZoneLayout.WAGON_WRECK + Vector2(0.6, 3.6), 2.1)
	ZoneProps.barrel(w, stand(ZoneLayout.WAGON_WRECK + Vector2(-2.4, 1.6)))
	ZoneProps.crate(w, stand(ZoneLayout.WAGON_WRECK + Vector2(-1.2, 2.9), 0.5))
	ZoneProps.crate(w, stand(ZoneLayout.WAGON_WRECK + Vector2(-3.0, -0.6), 1.1), 0.8)
	add_piece(w, "WagonWreck", 700.0)


# The war camp on its shelf: a stake wall with a gate to the north, tents
# and totems round a great fire, lookouts at the gate; and Greth's tent in
# its own ring behind.
func _build_war_camp() -> void:
	var b := LowPoly.new(161)
	var rng := _rng(161)
	var at := _site("Gnoll War Camp")
	# The gate is the gap at the ring's north (a quarter turn).
	_palisade(b, at, 62.0, PI * 0.5 + 0.11, PI * 2.5 - 0.11, 4.2, rng)
	for sx in [-1.0, 1.0]:
		var gate_at := _around(at, 62.0, PI * 0.5 + sx * 0.13)
		ZoneProps.lookout(b, stand(gate_at + Vector2(sx * 3.0, -4.0)), 6.0, "lookout")
		ZoneProps.war_banner(b, stand(gate_at, PI * 0.5), 7.5, 2.2, 3.4)
	for i in 9:
		var p := _around(at, rng.randf_range(24, 46), i * TAU / 9.0 + rng.randf_range(-0.15, 0.15))
		ZoneProps.tent(b, stand(p, _facing(p, at)), rng.randf_range(2.8, 3.8), rng.randf_range(3.6, 4.6), ZoneProps.HIDE if i % 3 != 0 else ZoneProps.HIDE_DARK, ZoneProps.TENTS[i % 3], lie(p, 3.2))
	_fire(b, at, 1.8)
	_litter(b, at, 5.0, 44.0, 26, 164)
	for i in 4:
		var p := _around(at, 9.0, i * TAU / 4.0 + 0.6)
		ZoneProps.totem(b, stand(p, _facing(p, at)), rng.randf_range(4.2, 5.6))
	for i in 10:
		var p := _around(at, rng.randf_range(12, 50), rng.randf() * TAU)
		if i % 3 == 0:
			ZoneProps.barrel(b, stand(p))
		else:
			ZoneProps.crate(b, stand(p, rng.randf() * TAU), rng.randf_range(0.8, 1.2))
	add_piece(b, "GnollWarCamp", 2600.0)

	var g := LowPoly.new(163)
	var greth := _site("Greth's tent")
	ZoneProps.tent(g, stand(greth + Vector2(0, -7), _facing(greth + Vector2(0, -7), greth)), 6.0, 7.5, ZoneProps.HIDE_DARK, ZoneProps.GREAT_TENT, lie(greth + Vector2(0, -7), 5.5))
	_palisade(g, greth, 17.0, PI * 0.5 + 0.5, PI * 2.5 - 0.5, 3.6, rng)
	for sx in [-1.0, 1.0]:
		ZoneProps.totem(g, stand(greth + Vector2(sx * 6.0, 2.0), 0.0), 5.6)
		ZoneProps.war_banner(g, stand(greth + Vector2(sx * 9.0, -3.0), PI * 0.5), 6.5, 2.0, 3.0)
	_fire(g, greth + Vector2(0, 4.0), 1.2)
	_litter(g, greth + Vector2(0, 4.0), 3.0, 11.0, 7, 165)
	add_piece(g, "GrethsTent", 1600.0)


# --- The bandits ---------------------------------------------------------

# The outpost on its knoll: a watchtower, a palisade towards the roads, two
# lean-tos and canvas tents round a fire, what was stolen, and the black flag.
# The palisade stands in runs with gaps a man goes through, so a chase is not
# walled in or out.
const PALE_STEP := 0.39
const PALE_GAP := 4
const PALE_GAPS_AT := [13, 48, 71, 109, 128, 164]


func _build_bandit_outpost() -> void:
	var b := LowPoly.new(171)
	var rng := _rng(171)
	var at := _site("Bandit Outpost")
	ZoneProps.lookout(b, stand(at + Vector2(6, -8)), 7.5, "watch_tower")
	var radius := 24.0
	for i in int(PI * radius / PALE_STEP):
		if PALE_GAPS_AT.any(func(g: int) -> bool: return i >= g and i < g + PALE_GAP):
			continue
		var p := _around(at, radius, -PI * 0.85 + i * PALE_STEP / radius)
		ZoneProps.pale(b, stand(p, _facing(p, at)), 3.4 * rng.randf_range(0.93, 1.08))
	ZoneProps.shed(b, stand(at + Vector2(-11, 6), 0.4), 5.0, 3.6, 2.2, 1.4, ZoneProps.ROOF_THATCH, "lean_to_a")
	ZoneProps.shed(b, stand(at + Vector2(10, 9), -0.7), 5.0, 3.6, 2.2, 1.4, ZoneProps.ROOF_THATCH, "lean_to_b")
	var tents := [Vector2(-6, -10), Vector2(-14, -3)]
	for i in tents.size():
		var p: Vector2 = at + tents[i]
		ZoneProps.tent(b, stand(p, _facing(p, at)), 2.6, 3.2, ZoneProps.CANVAS, ZoneProps.CANVAS_TENTS[i], lie(p, 2.4))
	_fire(b, at, 1.0, "cook_pot")
	var flag := stand(at + Vector2(9, -11), 0.3)
	b.stand_in("black_flag", flag)
	ZoneProps.banner(b, flag, 9.5, 2.4, 3.0, ZoneProps.TIMBER)
	var loot := stand(at + Vector2(-3.4, 4.6), 0.5)
	b.stand_in("loot_pile", loot)
	b.box(loot, Vector3(1.5, 0.95, 1.1), ZoneProps.TIMBER)
	var box := stand(at + Vector2(-1.7, 5.2), -0.3)
	b.stand_in("strongbox", box)
	b.box(box, Vector3(0.8, 0.5, 0.5), ZoneProps.TIMBER)
	var table := stand(at + Vector2(3.2, 2.6), 1.0)
	b.stand_in("card_table", table)
	b.column(table, 0.43, 0.43, 0.9, 8, ZoneProps.TIMBER)
	b.stand_in_end()
	for i in 6:
		_lay(b, SCATTER[i % SCATTER.size()], _around(at, rng.randf_range(4.0, 15.0), rng.randf() * TAU), rng.randf() * TAU)
	for spot in [[Vector2(7.6, 5.6), true], [Vector2(8.9, 4.9), false], [Vector2(-8.4, 2.6), true], [Vector2(5.1, -5.2), false]]:
		if spot[1]:
			ZoneProps.crate(b, stand(at + spot[0], rng.randf() * TAU))
		else:
			ZoneProps.barrel(b, stand(at + spot[0]))
	add_piece(b, "BanditOutpost", 1600.0)


const BONE_MOUNDS := ["bone_mound_a", "bone_mound_b", "bone_mound_c"]

# --- The restless dead ---------------------------------------------------

# The Bonepile: heaps of bone with ribs standing out of them.
func _build_bonepile() -> void:
	var b := LowPoly.new(181)
	var rng := _rng(181)
	var at := _site("Bonepile")
	var mounds := 0
	for offset in [Vector2(0, 0), Vector2(-14, 12), Vector2(10, 18), Vector2(8, -16), Vector2(-18, -6), Vector2(3, -62)]:
		var p: Vector2 = at + offset
		var s := rng.randf_range(0.8, 1.5)
		var heap := stand(p, rng.randf() * TAU, 0.3 * s)
		b.stand_in(BONE_MOUNDS[mounds % BONE_MOUNDS.size()], heap.translated_local(Vector3(0, -0.3 * s, 0)).scaled_local(Vector3.ONE * s))
		mounds += 1
		b.blob(heap, Vector3(3.2, 1.3, 2.8) * s, 0.3, ZoneProps.BONE.darkened(0.08))
		for i in 6:
			var r := p + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)) * s
			var spike := stand(r, rng.randf() * TAU, 0.4) * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.6, 0.6)), Vector3.ZERO)
			var tall := rng.randf_range(1.4, 2.6) * s
			b.stand_in("bone_spike_a" if i % 2 == 0 else "bone_spike_b", spike.scaled_local(Vector3(1.0, tall / 2.0, 1.0)))
			b.cone(spike, 0.14, tall, 4, ZoneProps.BONE)
		var skull := stand(p + Vector2(3.3, 1.4) * s, rng.randf() * TAU, 0.5)
		b.stand_in("skull_beast", skull.translated_local(Vector3(0, -0.5, 0)))
		b.blob(skull, Vector3(0.4, 0.38, 0.46), 0.12, ZoneProps.BONE)
		b.stand_in_end()
	add_piece(b, "Bonepile", CAMP_RANGE)


# Shallow Graves: leaning markers, a low broken wall, a lych gate.
func _build_graves() -> void:
	var b := LowPoly.new(191)
	var rng := _rng(191)
	var at := _site("Shallow Graves")
	for i in 30:
		var p := _around(at, rng.randf_range(5, 40), rng.randf() * TAU)
		ZoneProps.grave(b, stand(p, rng.randf_range(-0.3, 0.3)), rng.randf_range(-0.3, 0.3))
	var corners := [Vector2(-44, -44), Vector2(44, -44), Vector2(44, 44), Vector2(-44, 44)]
	for side in 4:
		for i in 5:
			if rng.randf() < 0.35 or (side == 0 and i == 2):
				continue
			var a: Vector2 = at + (corners[side] as Vector2).lerp(corners[(side + 1) % 4], i / 5.0)
			var c: Vector2 = at + (corners[side] as Vector2).lerp(corners[(side + 1) % 4], (i + 0.8) / 5.0)
			var run := LowPoly.at((on_ground(a) + on_ground(c)) * 0.5, ZoneLayout.yaw_to_world(atan2(-(c.y - a.y), c.x - a.x)))
			var size := Vector3(a.distance_to(c), rng.randf_range(0.6, 1.3), 0.7)
			var low := size.y < 0.9
			b.stand_in("grave_wall_low" if low else "grave_wall_high", run.scaled_local(Vector3(size.x / 14.0, size.y / (0.65 if low else 1.2), 1.0)))
			b.box(run, size, MOSSY_STONE)
	var gate := at + Vector2(0, -44)
	b.stand_in("lych_gate", stand(gate))
	for sx in [-1.0, 1.0]:
		b.box(stand(gate + Vector2(sx * 2.2, 0)), Vector3(0.4, 3.4, 0.4), ZoneProps.TIMBER)
	b.gable(stand(gate, PI * 0.5, 3.4), Vector3(2.2, 0.9, 5.6), ZoneProps.ROOF_SLATE)
	b.stand_in_end()
	add_piece(b, "ShallowGraves", CAMP_RANGE)


# --- Dens ----------------------------------------------------------------

# The beasts' places, one model each, made to the ground it stands on: the
# rats' burrows, the wolves' pile and the bats' hill (both walked into), Sable's
# crag, the old stones round Rotfang's den and his lair behind them.
const DENS := {
	"rat_warrens": ["Rat Warrens", Vector2.ZERO], "wolf_rocks": ["Wolf Run", Vector2.ZERO],
	"bat_cave": ["Bat Hollow", Vector2.ZERO], "sable_crag": ["Sable's roost", Vector2.ZERO],
	"rotfang_stones": ["Rotfang's Den", Vector2.ZERO], "rotfang_lair": ["Rotfang's Den", Vector2(-12, -36)],
}

const RAT_SACKS := [
	["sack_grain", Vector2(-4.4, 16.6), 0.4], ["sack_open", Vector2(-1.9, 14.9), 2.0], ["basket_herring", Vector2(-7.2, 17.4), 1.0],
]


func _build_dens() -> void:
	var b := LowPoly.new(201)
	for piece: String in DENS:
		var at := Transform3D(Basis.IDENTITY, on_ground(_site(DENS[piece][0]) + DENS[piece][1]))
		b.stand_in(piece, at)
		b.add_solids(piece, at)
	b.stand_in_end()
	var rats := _site("Rat Warrens")
	ZoneProps.crate(b, stand(rats + Vector2(-3, 16), 0.9), 0.9)
	ZoneProps.barrel(b, stand(rats + Vector2(-8.5, 15.5)), 0.9)
	# What the rats have dragged home from the quays.
	for sack in RAT_SACKS:
		_lay(b, sack[0], rats + (sack[1] as Vector2), sack[2])
	add_piece(b, "Dens", 1500.0)


# A spot round `center` where nothing is yet and no beast stands: at least
# `apart` metres from everything in `taken`, which it joins. INF if none is found.
func _free_spot(rng: RandomNumberGenerator, center: Vector2, from: float, to: float, apart: float, taken: Array[Vector2]) -> Vector2:
	for _try in 24:
		var p := _around(center, rng.randf_range(from, to), rng.randf() * TAU)
		if taken.all(func(q: Vector2) -> bool: return q.distance_to(p) >= apart):
			taken.append(p)
			return p
	return Vector2.INF


# A model with solids of its own, upright at a map point.
func _stand_piece(b: LowPoly, piece: String, p: Vector2, yaw: float) -> void:
	var at := stand(p, yaw)
	b.stand_in(piece, at)
	b.add_solids(piece, at)
	b.stand_in_end()


# The Festering Mound: the plague's dead, buried in haste and not staying down.
# The great swelling has split on the side the roads see; lesser ones, the
# carts that brought them, warning posts and drowned trees stand about it.
# MOUND_BEASTS: where the server stands its zombies, kept clear.
const MOUND_BEASTS := [Vector2(-9, 10), Vector2(27, 22), Vector2(-18, -32)]
const MOUND_HEART := Vector2(4, -3)
const MOUND_SEEN_FROM := Vector2(0, -250)


func _build_festering_mound() -> void:
	var b := LowPoly.new(211)
	var rng := _rng(211)
	var at := _site("Festering Mound")
	var heart := at + MOUND_HEART
	var wound := _facing(heart, MOUND_SEEN_FROM)
	_stand_piece(b, "mound_heart", heart, wound + PI)
	var taken: Array[Vector2] = []
	for beast: Vector2 in MOUND_BEASTS:
		taken.append(at + beast)
	# What the wound lets out, and the cart that came last, before it.
	var before := (MOUND_SEEN_FROM - heart).normalized()
	var aside := Vector2(-before.y, before.x)
	_lay(b, "seep_a", heart + before * 7.6, 0.6)
	_lay(b, "seep_b", heart + before * 10.2 + aside * 1.6, 1.4)
	_stand_piece(b, "plague_cart", heart + before * 9.0 + aside * 5.5, wound + 2.0)
	_stand_piece(b, "plague_post", heart + before * 13.0 - aside * 4.0, wound + PI)
	for i in 8:
		taken.append(heart + before * i * 2.0)
	for row in [["swelling_", ["a", "b", "c"], 7, 11.0, 33.0], ["dead_tree_", ["sick"], 5, 13.0, 36.0], ["plague_", ["post", "cart", "post"], 3, 14.0, 32.0]]:
		for i in row[2]:
			var p := _free_spot(rng, heart, row[3], row[4], 5.0, taken)
			if p != Vector2.INF:
				_stand_piece(b, row[0] + row[1][i % row[1].size()], p, rng.randf() * TAU)
	for i in 9:
		_lay(b, ["seep_b", "seep_c", "seep_a"][i % 3], _around(heart, rng.randf_range(10.0, 34.0), rng.randf() * TAU), rng.randf() * TAU)
	add_piece(b, "FesteringMound", CAMP_RANGE)
	add_light(on_ground(heart + before * 7.0, 2.4), BARROW_LIGHT, 0.9, 16.0)


# The Spider Copse: what the spiders caught standing wrapped among the trees,
# great webs between dead poles, funnels in the grass; and the Crawler's
# burrow, a pit ringed with stones, open to the south.
const COPSE_BEASTS := [Vector2(-12, 26), Vector2(12, 2), Vector2(0, -28)]
const COCOONS := ["cocoon_a", "cocoon_c", "cocoon_b", "cocoon_d"]


func _build_spider_copse() -> void:
	var b := LowPoly.new(221)
	var rng := _rng(221)
	var at := _site("Spider Copse")
	var burrow := _site("The Crawler's burrow")
	var taken: Array[Vector2] = []
	for beast: Vector2 in COPSE_BEASTS:
		taken.append(at + beast)
	for i in 7:
		var p := _free_spot(rng, at, 8.0, 62.0, 9.0, taken)
		if p != Vector2.INF:
			_stand_piece(b, "web_great_a" if i % 2 == 0 else "web_great_b", p, rng.randf() * TAU)
	for i in 20:
		var p := _free_spot(rng, at, 6.0, 60.0, 4.5, taken)
		if p != Vector2.INF:
			_cocoon(b, COCOONS[i % COCOONS.size()], p, rng)
	for i in 9:
		var p := _free_spot(rng, at, 6.0, 66.0, 4.5, taken)
		if p != Vector2.INF:
			_lay(b, "web_drape", p, rng.randf() * TAU)
	_stand_piece(b, "burrow", burrow, 0.0)
	var round_it: Array[Vector2] = [burrow + Vector2(0, -9), burrow + Vector2(0, -12)]
	for i in 6:
		var p := _free_spot(rng, burrow, 9.0, 13.0, 3.5, round_it)
		if p == Vector2.INF:
			continue
		if i % 3 == 2:
			_cocoon(b, "cocoon_c", p, rng)
			continue
		var sacs := stand(p, rng.randf() * TAU)
		b.stand_in("egg_sacs_a" if i % 2 == 0 else "egg_sacs_b", sacs)
		b.column(sacs, 0.65, 0.5, 1.1, 8, WEB)
		b.stand_in_end()
	add_piece(b, "SpiderCopse", CAMP_RANGE)


func _cocoon(b: LowPoly, piece: String, p: Vector2, rng: RandomNumberGenerator) -> void:
	var xf := stand(p, rng.randf() * TAU)
	var s := rng.randf_range(0.85, 1.1)
	b.stand_in(piece, xf.scaled_local(Vector3.ONE * s))
	b.column(xf, 0.42 * s, 0.34 * s, 2.0 * s, 7, WEB)
	b.stand_in_end()


# --- The roads -----------------------------------------------------------

# Where a road meets the mountains the way on is shut, each door in its own
# way: a rockslide across the east road with a cart under it, great fallen
# trees across the north road, and the gnolls' own barricade of sharpened
# stakes across the south road, below their camp.
func _build_doors() -> void:
	var b := LowPoly.new(231)
	var rng := _rng(231)
	var east := ZoneLayout.EAST_DOOR
	for i in 16:
		var p := east + Vector2(rng.randf_range(-12, 6), rng.randf_range(-13, 13))
		var s := rng.randf_range(1.6, 4.6)
		b.blob(stand(p, rng.randf() * TAU, s * 0.5), Vector3(1.2, 0.9, 1.1) * s, 0.3, ZoneProps.STONE_DARK.lightened(0.06))
	b.box(stand(east + Vector2(-15, -2), 0.5) * Transform3D(Basis(Vector3(0, 0, 1), 0.25), Vector3(0, 0.3, 0)), Vector3(1.9, 0.8, 3.6), ZoneProps.TIMBER_PALE)
	ZoneProps.signpost(b, stand(east + Vector2(-22, 5), 2.2), "signpost_wild")
	var north := ZoneLayout.NORTH_DOOR
	for i in 4:
		var p := north + Vector2(rng.randf_range(-9, 9), rng.randf_range(-8, 1))
		b.column(stand(p, rng.randf() * TAU, 1.0) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.1, 0.1)), Vector3.ZERO), 1.0, 0.7, rng.randf_range(12, 20), 6, ZoneProps.TIMBER.darkened(0.15))
	for i in 7:
		var p := north + Vector2(rng.randf_range(-12, 12), rng.randf_range(-6, 4))
		var s := rng.randf_range(1.2, 3.4)
		b.blob(stand(p, rng.randf() * TAU, s * 0.5), Vector3(1.2, 0.9, 1.1) * s, 0.3, ZoneProps.STONE_DARK)
	ZoneProps.signpost(b, stand(north + Vector2(5, -16), 0.4))
	var south := ZoneLayout.SOUTH_DOOR
	# Two rows of stakes leaning up the road, a few boulders rolled in behind.
	for row in 2:
		for i in 13:
			var p := south + Vector2((i - 6) * 1.7 + rng.randf_range(-0.3, 0.3), 5.0 - row * 2.4 + rng.randf_range(-0.4, 0.4))
			ZoneProps.stake(b, stand(p, PI + rng.randf_range(-0.2, 0.2)), rng.randf_range(2.6, 3.8), 0.55)
	for i in 6:
		var p := south + Vector2(rng.randf_range(-11, 11), rng.randf_range(-7, 0))
		var s := rng.randf_range(1.4, 3.2)
		b.blob(stand(p, rng.randf() * TAU, s * 0.5), Vector3(1.2, 0.9, 1.1) * s, 0.3, ZoneProps.STONE_DARK)
	ZoneProps.totem(b, stand(south + Vector2(-13, 9), 0.3), 5.0)
	ZoneProps.totem(b, stand(south + Vector2(13, 8), -0.3), 4.4)
	add_piece(b, "Doors", 1500.0)


# The end of the barrow track: a ring of low waystones on the hill's shoulder
# and one tall marker, with the barrow's pit below and the Ossuary above.
func _build_overlook() -> void:
	var b := LowPoly.new(236)
	var rng := _rng(236)
	var at := ZoneLayout.OVERLOOK
	for i in 7:
		var angle := i * TAU / 7.0 + rng.randf_range(-0.15, 0.15)
		var p := at + Vector2.from_angle(angle) * rng.randf_range(6.5, 8.0)
		ZoneProps.standing_stone(b, stand(p, rng.randf() * TAU), rng.randf_range(0.7, 1.1), rng.randf_range(1.1, 1.9), rng.randf_range(-0.12, 0.12), ZoneProps.STONE_PALE.darkened(0.12))
	ZoneProps.standing_stone(b, stand(at + Vector2(-3.0, -1.5), 0.6), 1.3, 4.6, 0.06)
	ZoneProps.signpost(b, stand(at + Vector2(6.0, 3.0), 2.6), "signpost_wild")
	add_piece(b, "Overlook", 900.0)


# Two stepped tors, lookouts in the open fields near the town
# (docs/design/standing_on_scenery.md): eleven tiers of weathered stone, each
# rising a jump or a step over the one below (TOR_TIERS), each set well off the
# middle of the one below on a turning heading, so the climb winds round the
# tor. A tier is an angular flat-topped block with straight sides (the obstacle
# bake makes a solid its outline from above and its highest point, so a lumpy
# top would be a floor in the air) and its top edge chiselled a little, with a
# smaller block shouldered against it a hand's breadth lower (TOR_LEDGE), so no
# tier reads as a disc. Weathered spires stand on the upper tiers for a broken
# skyline. Round the foot, tall slabs leaning away, boulders and scree a body
# walks through. The first tier's top is set from the highest
# ground under the tor, so it is a jump from its high side.
const TOR_TIERS := [
	# [radius on the map, rise over the floor below it]
	# (a jump's rise plus TOR_LEDGE stays within check_standables.gd's JUMP_REACH)
	[10.5, 0.8], [9.5, STEP_RISE], [8.6, 0.85], [7.7, STEP_RISE], [6.8, 0.85], [6.0, STEP_RISE],
	[5.2, 0.85], [4.4, STEP_RISE], [3.6, 0.85], [2.9, STEP_RISE], [2.2, 0.85]]
# How far each tier's middle sits off the one below, and how far the heading
# it sits off on turns from one tier to the next.
const TOR_SHIFT := 1.2
const TOR_TURN := 2.1
# The chiselled band round a tier's top edge.
const TOR_BEVEL := 0.12
# How far under its tier's top the shouldered block's top sits.
const TOR_LEDGE := 0.12
# How far a tier's outline can reach from its middle, as a share of its radius
# (`_rock_outline`: 1.08 at most, stretched 1.3 at most).
const TOR_REACH := 1.41
const TOR_STONE := Color(0.50, 0.49, 0.45, LowPoly.PAINT_ROCK)
# The spires (`_tor_spires`): the first tier that carries one (counted from 0,
# so the third), how often a tier carries two, and how deep a spire is rooted
# under its tier's top.
const TOR_SPIRE_FROM := 2
const TOR_SPIRE_PAIR := 0.35
const TOR_SPIRE_ROOT := 0.25
# How far a spire's foot bulges past its radius at most (an uneven foot).
const TOR_SPIRE_BULGE := 1.15
# How far inside its tier's outline a spire's middle stands at least.
const TOR_SPIRE_INSET := 0.2
# The gap a spire leaves between itself and every tier and shoulder above it: a
# body's width and a little, so the ledge round each tier stays a way round.
const TOR_SPIRE_PASSAGE := 0.9


func _build_lookout_tors() -> void:
	var b := LowPoly.new(261)
	var rng := _rng(261)
	var n := 0
	for at in ZoneLayout.LOOKOUT_TORS:
		var reach: float = TOR_TIERS[0][0] + 0.5
		var high := -INF
		var low := INF
		for i in 7:
			for j in 7:
				var q: Vector2 = at + Vector2(i - 3, j - 3) * (reach / 3.0)
				if q.distance_to(at) > reach:
					continue
				var g := ground(q)
				high = maxf(high, g)
				low = minf(low, g)
		var mid: Vector2 = at
		var heading := rng.randf() * TAU
		var floor_y := high
		var outlines: Array[PackedVector2Array] = []
		var shoulders: Array[PackedVector2Array] = []
		var floors: Array[float] = []
		b.standable = true
		var k := 0
		for tier in TOR_TIERS:
			if k > 0:
				mid += Vector2.from_angle(heading) * TOR_SHIFT
				heading += TOR_TURN
			floor_y += float(tier[1])
			var radius := float(tier[0])
			var color := TOR_STONE.darkened(0.025 * k + rng.randf_range(-0.03, 0.03))
			var outline := _rock_outline(rng, mid, radius)
			_rock_tier(b, outline, low - 1.0 - 0.1 * k, floor_y, color, rng)
			var shoulder := mid + Vector2.from_angle(rng.randf() * TAU) * radius * 0.75
			var shoulder_outline := _rock_outline(rng, shoulder, radius * 0.5)
			_rock_tier(b, shoulder_outline, low - 1.05 - 0.1 * k, floor_y - TOR_LEDGE, color.darkened(0.05), rng)
			outlines.append(outline)
			shoulders.append(shoulder_outline)
			floors.append(floor_y)
			k += 1
		b.standable = false
		_tor_spires(b, _rng(262 + n), at, low - 1.0, outlines, shoulders, floors)
		_tor_dressing(b, rng, at, float(TOR_TIERS[0][0]), heading + n)
		n += 1
	add_piece(b, "LookoutTors", 900.0)


# A convex outline of six corners round `mid` (map), `radius` give or take a
# fifth, longer one way than the other. Convex because the bake
# takes a solid's outline as the hull of its corners: a notch would be floor
# in the air.
func _rock_outline(rng: RandomNumberGenerator, mid: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var stretch := rng.randf_range(1.0, 1.3)
	var turn := rng.randf() * TAU
	for i in 6:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 6.0
		var r := radius * rng.randf_range(0.8, 1.08)
		var v := Vector2(cos(a) * r * stretch, sin(a) * r).rotated(turn)
		pts.append(mid + v)
	return ZoneObstacleBake.convex_hull(pts)


# Stone spires on the upper tiers, for a broken skyline: on each tier from
# TOR_SPIRE_FROM up to the one under the top, a weathered pillar (now and then
# two) rooted in the tier's top at its outer rim, on the side away from the tier
# above, so the ledge the climb crosses stays open; tools/check_tor_climb.gd
# walks the climb with them in place. Their own random stream, so the tiers'
# shapes do not move with them. Each a solid nobody stands on, rooted to `root`
# (under the ground) like the tiers.
func _tor_spires(b: LowPoly, rng: RandomNumberGenerator, at: Vector2, root: float, outlines: Array[PackedVector2Array], shoulders: Array[PackedVector2Array], floors: Array[float]) -> void:
	for k in range(TOR_SPIRE_FROM, outlines.size() - 1):
		var count := 2 if rng.randf() < TOR_SPIRE_PAIR else 1
		var placed: Array[Vector2] = []
		for s in count:
			var r := rng.randf_range(0.6, 0.95) * (0.75 if s > 0 else 1.0)
			var keep_off: Array = []
			for j in range(k + 1, outlines.size()):
				keep_off.append(outlines[j])
				keep_off.append(shoulders[j])
			var spot := _spire_spot(rng, r * TOR_SPIRE_BULGE, outlines[k], keep_off, placed)
			if is_nan(spot.x):
				continue
			placed.append(spot)
			var tall := (rng.randf_range(2.4, 3.4) + 0.15 * k) * (0.7 if s > 0 else 1.0)
			var away := (spot - at).normalized()
			var lean := (away + Vector2.from_angle(rng.randf() * TAU) * 0.5).normalized() * tall * rng.randf_range(0.03, 0.08)
			var color := TOR_STONE.darkened(0.04 + 0.02 * k + rng.randf_range(-0.03, 0.03))
			_spire(b, rng, spot, root, floors[k], tall, r, lean, color)


# One spire: a weathered pillar of six uneven sides from `foot_y` (a tier's
# top) up `tall`, about `r` round at its foot and half that at its head, the
# head moved `lean` on the map and broken off on a slant; and under it a root of
# the same sides down to `root_y`, inside the tor: a spire standing against a
# tier's edge shows its root down the rock face below it, not a gap. (The bake
# makes it a wall from the tier it rests on either way, ZoneObstacleBake
# floor_under.)
func _spire(b: LowPoly, rng: RandomNumberGenerator, spot: Vector2, root_y: float, foot_y: float, tall: float, r: float, lean: Vector2, color: Color) -> void:
	const SIDES := 6
	var yaw := rng.randf() * TAU
	var slant := Vector2.from_angle(rng.randf() * TAU) * tall * rng.randf_range(0.08, 0.16)
	var waist := rng.randf_range(0.6, 0.75)
	var crown := rng.randf_range(0.38, 0.55)
	var root: Array[Vector3] = []
	var foot: Array[Vector3] = []
	var mid: Array[Vector3] = []
	var head: Array[Vector3] = []
	for i in SIDES:
		var d := Vector2.from_angle(yaw + TAU * (i + rng.randf_range(-0.2, 0.2)) / SIDES)
		var bulge := rng.randf_range(0.85, TOR_SPIRE_BULGE)
		root.append(ZoneLayout.to_world(spot + d * r * 0.9, root_y))
		foot.append(ZoneLayout.to_world(spot + d * r * bulge, foot_y - TOR_SPIRE_ROOT))
		var m := spot + lean * 0.5 + d * r * waist * rng.randf_range(0.9, 1.1)
		mid.append(ZoneLayout.to_world(m, foot_y + tall * 0.55))
		var h := spot + lean + d * r * crown * rng.randf_range(0.85, 1.15)
		# The broken top: a slanted cut, lower on one side.
		head.append(ZoneLayout.to_world(h, foot_y + tall + (d * r * crown).dot(slant.normalized()) * slant.length() / maxf(r * crown, 0.01)))
	var cap := Vector3.ZERO
	for v in head:
		cap += v
	cap /= SIDES
	var low_inside := ZoneLayout.to_world(spot, (root_y + foot_y) * 0.5)
	var high_inside := ZoneLayout.to_world(spot + lean * 0.5, foot_y + tall * 0.5)
	b.solid_begin()
	for i in SIDES:
		var j := (i + 1) % SIDES
		var shade := color.darkened(rng.randf_range(0.0, 0.16))
		b.outward_quad(root[i], root[j], foot[j], foot[i], low_inside, shade)
		b.outward_quad(foot[i], foot[j], mid[j], mid[i], high_inside, shade)
		b.outward_quad(mid[i], mid[j], head[j], head[i], high_inside, shade.lightened(0.04))
		b.outward_tri(head[i], head[j], cap, high_inside, color.lightened(0.1))
	b.solid_end(0.8)


# A spot for a spire of radius `r` on the top `outline`: its middle inside it
# by TOR_SPIRE_INSET (so a spire may stand against the tier's edge, its root
# showing down the side), clear of each of `keep_off` (every tier above and
# its shoulder, the next tier first) by TOR_SPIRE_PASSAGE, and clear of the spires `placed`;
# of a few tries, the one furthest from the tier above. NAN when none will do.
func _spire_spot(rng: RandomNumberGenerator, r: float, outline: PackedVector2Array, keep_off: Array, placed: Array[Vector2]) -> Vector2:
	var above: PackedVector2Array = keep_off[0]
	var above_mid := Vector2.ZERO
	for p in above:
		above_mid += p
	above_mid /= above.size()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in outline:
		lo = lo.min(p)
		hi = hi.max(p)
	var best := Vector2(NAN, NAN)
	var best_d := -INF
	for i in 400:
		var q := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if _inside_by(outline, q) < TOR_SPIRE_INSET:
			continue
		var clear := true
		for other in keep_off:
			if _inside_by(other, q) > -(r + TOR_SPIRE_PASSAGE):
				clear = false
		for p in placed:
			if p.distance_to(q) < 2.0 * r + 0.3:
				clear = false
		if not clear:
			continue
		var d := q.distance_to(above_mid)
		if d > best_d:
			best_d = d
			best = q
	return best


# How far `q` is inside the convex `outline` (negative: outside it by that much).
static func _inside_by(outline: PackedVector2Array, q: Vector2) -> float:
	var n := outline.size()
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	mid /= n
	var inside := INF
	for i in n:
		var a := outline[i]
		var e := outline[(i + 1) % n] - a
		var normal := Vector2(e.y, -e.x).normalized()
		if (mid - a).dot(normal) < 0.0:
			normal = -normal
		inside = minf(inside, (q - a).dot(normal))
	return inside


# One tier: `outline` (map) stood from `y_from` to `y_to` (world heights),
# straight sides, a flat top whose edge is cut back by TOR_BEVEL. Each side its
# own shade, the top lighter.
func _rock_tier(b: LowPoly, outline: PackedVector2Array, y_from: float, y_to: float, color: Color, rng: RandomNumberGenerator) -> void:
	var count := outline.size()
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	mid /= count
	var bottom: Array[Vector3] = []
	var edge: Array[Vector3] = []
	var top: Array[Vector3] = []
	for p in outline:
		bottom.append(ZoneLayout.to_world(p, y_from))
		edge.append(ZoneLayout.to_world(p, y_to - TOR_BEVEL))
		var inset := p + (mid - p).normalized() * TOR_BEVEL
		top.append(ZoneLayout.to_world(inset, y_to))
	var centre := ZoneLayout.to_world(mid, y_to)
	var inside := ZoneLayout.to_world(mid, (y_from + y_to) * 0.5)
	b.solid_begin()
	for i in count:
		var j := (i + 1) % count
		var shade := color.darkened(rng.randf_range(0.0, 0.16))
		b.outward_quad(bottom[i], bottom[j], edge[j], edge[i], inside, shade)
		b.outward_quad(edge[i], edge[j], top[j], top[i], inside, shade.lightened(0.05))
		b.outward_tri(top[i], top[j], centre, inside, color.lightened(0.08))
	b.solid_end(1.0)


# Round a tor's foot: three tall slabs leaning out from it on headings well
# apart, a few boulders, and scree a body walks through. Each slab and boulder
# stands clear of the first tier's outline, so it is no solid inside a floor
# (check_standables.gd HIDDEN).
func _tor_dressing(b: LowPoly, rng: RandomNumberGenerator, at: Vector2, radius: float, heading: float) -> void:
	for i in 3:
		var a := heading + i * TAU / 3.0 + rng.randf_range(-0.3, 0.3)
		# Past the first tier's widest reach by more than the slab's own depth.
		var p := at + Vector2.from_angle(a) * (radius * TOR_REACH + 3.0 + rng.randf_range(0.0, 1.0))
		var tall := rng.randf_range(4.0, 6.5)
		var foot := ZoneLayout.to_world(p, ground(p) - 0.3)
		var out := foot - ZoneLayout.to_world(at, foot.y)
		out = out.normalized()
		var tilt := rng.randf_range(0.12, 0.25)
		var up := (Vector3.UP * cos(tilt) + out * sin(tilt)).normalized()
		var side := up.cross(out).normalized()
		var lean := Transform3D(Basis(side, up, side.cross(up)), foot)
		b.blob(lean * Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), Vector3(1.7, tall * 0.5, 0.8) * rng.randf_range(0.9, 1.1), 0.15, TOR_STONE.darkened(0.12))
	for i in 4:
		var a := heading + PI / 3.0 + i * TAU / 4.0 + rng.randf_range(-0.4, 0.4)
		var p := at + Vector2.from_angle(a) * (radius * TOR_REACH + 2.8 + rng.randf_range(0.0, 1.5))
		var s := rng.randf_range(1.2, 2.2)
		b.blob(stand(p, rng.randf() * TAU, s * 0.35), Vector3(1.1, 0.8, 1.0) * s * 0.5, 0.25, TOR_STONE.darkened(rng.randf_range(0.05, 0.18)))
	b.solid = false
	for i in 26:
		var a := rng.randf() * TAU
		var p := at + Vector2.from_angle(a) * (radius * rng.randf_range(1.0, TOR_REACH) + rng.randf_range(0.2, 2.0))
		var s := rng.randf_range(0.12, 0.3)
		b.blob(stand(p, rng.randf() * TAU, s * 0.3), Vector3(1.2, 0.7, 1.0) * s, 0.3, TOR_STONE.darkened(rng.randf_range(0.0, 0.2)))
	b.solid = true


# A flat-topped block on the map: `size` across (map x and z), from `y_from`
# to `y_to` (world heights), turned `yaw` radians on the map.
func _slab(b: LowPoly, at: Vector2, size: Vector2, y_from: float, y_to: float, color: Color, yaw: float = 0.0) -> void:
	var xf := LowPoly.at(ZoneLayout.to_world(at, y_from), ZoneLayout.yaw_to_world(yaw))
	b.box(xf, Vector3(size.x, y_to - y_from, size.y), color)


# A stone every MILESTONE_GAP metres along each road, on its right-hand edge.
func _build_milestones() -> void:
	const MILESTONE_GAP := 250.0
	const MILESTONES := ["milestone_one", "milestone_cracked", "milestone_one", "milestone_leaning"]
	var placed := 0
	var b := LowPoly.new(241)
	for road in ZoneLayout.ROADS:
		var pts := ZoneLayout.road_points(road)
		var half: float = float(road["width"]) * 0.5 + 1.2
		var walked := MILESTONE_GAP * 0.5
		for i in pts.size() - 1:
			var a := pts[i]
			var c := pts[i + 1]
			var length := a.distance_to(c)
			while walked < length:
				var along := (c - a) / length
				var p := a + along * walked + Vector2(along.y, -along.x) * half
				if ZoneLayout.well_inside(p, 12.0) and p.length() > ZoneLayout.TOWN_HALF + 20.0:
					var stone := stand(p, atan2(-along.y, along.x))
					b.stand_in(MILESTONES[placed % MILESTONES.size()], stone)
					b.box(stone, Vector3(0.7, 1.12, 0.5), ZoneProps.STONE_PALE.darkened(0.1))
					b.stand_in_end()
					placed += 1
				walked += MILESTONE_GAP
			walked -= length
	add_piece(b, "Milestones", 500.0)


# --- The Great Tor --------------------------------------------------------------

# The lookout tors' stacked stone at a giant's scale (ZoneLayout.GREAT_TOR): the
# same eleven tiers (TOR_TIERS), GREAT_TOR_WIDE times as broad and GREAT_TOR_TALL
# times as high, so each tier is a cliff too tall to jump. The ways up are
# stairs of tor-sized blocks laid against each cliff, a jump or a step from one
# block to the next (GREAT_TOR_STAIR_RISES), several to a cliff on different
# sides, so there is more than one route to the top; spires many times a body's
# height stand on the upper tiers. Every tier, shoulder and step is a solid stood
# on, rooted in what it rests on.
const GREAT_TOR_WIDE := 11.0
# The stairs, found by tools/author_great_tor.gd (see great_tor_search_stairs).
const GreatTorStairsData := preload("res://data/great_tor_stairs.gd")
const GREAT_TOR_TALL := 16.0
# Corners per tier outline (more than the small tor's six, so a cliff a hundred
# metres long is broken into facets).
const GREAT_TOR_CORNERS := 11
# How far a shoulder's top sits under its tier's: a step down onto it.
const GREAT_TOR_SHOULDER_DROP := 0.35
# The rises of a stair, in turn: a step, then a jump (scaled down to fit the
# cliff, never up).
const GREAT_TOR_STAIR_RISES := [0.45, 0.82]
# A stair block's length along the cliff and its depth out from it, give or take.
const GREAT_TOR_STEP_LONG := 2.4
const GREAT_TOR_STEP_DEEP := 2.7
# The crack between a stair block and the cliff it climbs.
const GREAT_TOR_STEP_GAP := 0.06
# The widest gap left between one stair block and the next, and how far
# apart their middles may be, as a share of the stair's spacing (a stair
# turning a corner parts its blocks).
const GREAT_TOR_STEP_APART := 0.3
const GREAT_TOR_STEP_TURN := 1.2
# How far each tier's middle sits off the one below, as a share of the small
# tor's TOR_SHIFT at this breadth (less, so every tier keeps a ledge all round
# the one above it for a stair to stand on), and how much a tier's long axis
# turns from the tor's own. The heading the tiers step off along turns by
# GREAT_TOR_TURN (a slow spiral, so the tor leans: sheer on one side, stepped
# on the other), and each tier's rise is its TOR_TIERS rise give or take
# GREAT_TOR_RISE_JITTER.
const GREAT_TOR_SHIFT := 0.9
const GREAT_TOR_TWIST := 0.45
const GREAT_TOR_TURN := Vector2(0.35, 1.2)
# The summit's shift off the tier below, as a share of the others'.
const GREAT_TOR_SUMMIT_SHIFT := 0.35
const GREAT_TOR_RISE_JITTER := 0.25
# The height of a band of stone in a cliff, give or take (each its own shade).
const GREAT_TOR_BAND := Vector2(2.5, 6.0)
# Stairs up each cliff: from the ground, then up each tier in turn.
const GREAT_TOR_ROUTES := [3, 3, 2, 2, 2, 2, 2, 2, 2, 1, 1]
# Stairs up one cliff keep this far apart at least.
const GREAT_TOR_ROUTE_APART := 60.0


func _build_great_tor() -> void:
	var plan := great_tor_plan()
	var mains: Array[PackedVector2Array] = plan["mains"]
	var shoulders: Array[PackedVector2Array] = plan["shoulders"]
	var tops: Array[float] = plan["tops"]
	var low: float = plan["low"]
	var rng: RandomNumberGenerator = plan["rng"]
	var stairs := great_tor_stairs_from_data()
	var b := LowPoly.new(271)
	b.standable = true
	for t in mains.size():
		var color := TOR_STONE.darkened(0.02 * t + rng.randf_range(-0.03, 0.03))
		_great_tier(b, mains[t], low - 1.0 - 0.1 * t, tops[t], color, rng)
		_great_tier(b, shoulders[t], low - 1.05 - 0.1 * t, tops[t] - GREAT_TOR_SHOULDER_DROP, color.darkened(0.05), rng)
	var keep_off_steps: Array = []
	for stair in stairs:
		var land: Vector2 = stair["land"]
		keep_off_steps.append(PackedVector2Array([land + Vector2(-3, -3), land + Vector2(3, -3), land + Vector2(3, 3), land + Vector2(-3, 3)]))
		for step in stair["steps"]:
			_rock_tier(b, step[0], step[1], step[2], TOR_STONE.darkened(rng.randf_range(0.0, 0.14)), rng)
			keep_off_steps.append(step[0])
	b.standable = false
	_great_spires(b, _rng(273), low - 1.0, mains, shoulders, tops, keep_off_steps)
	_great_tor_foot(b, rng, mains[0], shoulders[0])
	add_piece(b, "GreatTor", 3500.0)


# The Great Tor's tiers: each tier's outline and its shoulder's (map), each
# top (world height), the lowest ground under it, and the random stream the
# tiers were drawn from (the build goes on drawing its colours from it).
func great_tor_plan() -> Dictionary:
	var at: Vector2 = ZoneLayout.GREAT_TOR
	var rng := _rng(271)
	var mains: Array[PackedVector2Array] = []
	var shoulders: Array[PackedVector2Array] = []
	var tops: Array[float] = []
	var mid := at
	var heading := rng.randf() * TAU
	var high := -INF
	var low := INF
	var reach := float(TOR_TIERS[0][0]) * GREAT_TOR_WIDE * TOR_REACH
	for i in 15:
		for j in 15:
			var q: Vector2 = at + Vector2(i - 7, j - 7) * (reach / 7.0)
			if q.distance_to(at) > reach:
				continue
			high = maxf(high, ground(q))
			low = minf(low, ground(q))
	var floor_y := high
	var axis := rng.randf() * TAU
	var k := 0
	for tier in TOR_TIERS:
		if k > 0:
			# The summit sits nearer the middle of the tier below, so a ledge
			# runs all round it for the last stair.
			var last := k == TOR_TIERS.size() - 1
			mid += Vector2.from_angle(heading) * TOR_SHIFT * GREAT_TOR_WIDE * GREAT_TOR_SHIFT * (GREAT_TOR_SUMMIT_SHIFT if last else 1.0)
			heading += rng.randf_range(GREAT_TOR_TURN.x, GREAT_TOR_TURN.y)
		floor_y += float(tier[1]) * GREAT_TOR_TALL * rng.randf_range(1.0 - GREAT_TOR_RISE_JITTER, 1.0 + GREAT_TOR_RISE_JITTER)
		var radius := float(tier[0]) * GREAT_TOR_WIDE
		mains.append(_great_outline(rng, mid, radius, axis + rng.randf_range(-GREAT_TOR_TWIST, GREAT_TOR_TWIST)))
		var shoulder := mid + Vector2.from_angle(rng.randf() * TAU) * radius * 0.75
		shoulders.append(_great_outline(rng, shoulder, radius * 0.5, rng.randf() * TAU))
		tops.append(floor_y)
		k += 1
	return {"mains": mains, "shoulders": shoulders, "tops": tops, "low": low, "rng": rng}


# The search for the Great Tor's stairs (`_great_stair` for each route up each
# cliff). Seconds of work, so it is not run at load: tools/author_great_tor.gd
# runs it and writes data/great_tor_stairs.gd, which the build reads, and
# tools/check_great_tor_stairs.gd fails when the file is not what it gives.
func great_tor_search_stairs(plan: Dictionary) -> Array:
	var mains: Array[PackedVector2Array] = plan["mains"]
	var stairs: Array = []
	var srng := _rng(272)
	for t in mains.size():
		for r in GREAT_TOR_ROUTES[t]:
			var stair := _great_stair(srng, t, mains, plan["shoulders"], plan["tops"], stairs, plan["low"])
			if not stair.is_empty():
				stairs.append(stair)
	return stairs


# The stairs as data/great_tor_stairs.gd holds them, in `_great_stair`'s shape.
static func great_tor_stairs_from_data() -> Array:
	var out: Array = []
	for row in GreatTorStairsData.STAIRS:
		var steps: Array = []
		for step in row[3]:
			var outline := PackedVector2Array()
			var flat: Array = step[2]
			for i in range(0, flat.size(), 2):
				outline.append(Vector2(flat[i], flat[i + 1]))
			steps.append([outline, float(step[0]), float(step[1])])
		out.append({"tier": int(row[0]), "head": Vector2(row[1][0], row[1][1]), "land": Vector2(row[2][0], row[2][1]), "steps": steps})
	return out


# One of the Great Tor's tiers: `_rock_tier`'s block, its cliffs banded,
# each band of each face its own shade (strata), so a cliff tens of metres
# long and high reads as stone.
func _great_tier(b: LowPoly, outline: PackedVector2Array, y_from: float, y_to: float, color: Color, rng: RandomNumberGenerator) -> void:
	var count := outline.size()
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	mid /= count
	var cuts: Array[float] = [y_from]
	var y := y_to - TOR_BEVEL - rng.randf_range(GREAT_TOR_BAND.x, GREAT_TOR_BAND.y)
	var upper: Array[float] = []
	while y > y_from + 1.0:
		upper.push_front(y)
		y -= rng.randf_range(GREAT_TOR_BAND.x, GREAT_TOR_BAND.y)
	cuts.append_array(upper)
	cuts.append(y_to - TOR_BEVEL)
	var inside := ZoneLayout.to_world(mid, (y_from + y_to) * 0.5)
	b.solid_begin()
	for i in count:
		var j := (i + 1) % count
		var p := outline[i]
		var q := outline[j]
		for c in cuts.size() - 1:
			var shade := color.darkened(rng.randf_range(-0.04, 0.16))
			b.outward_quad(ZoneLayout.to_world(p, cuts[c]), ZoneLayout.to_world(q, cuts[c]), ZoneLayout.to_world(q, cuts[c + 1]), ZoneLayout.to_world(p, cuts[c + 1]), inside, shade)
		var pi := p + (mid - p).normalized() * TOR_BEVEL
		var qi := q + (mid - q).normalized() * TOR_BEVEL
		var edge := color.darkened(rng.randf_range(0.0, 0.1)).lightened(0.05)
		b.outward_quad(ZoneLayout.to_world(p, y_to - TOR_BEVEL), ZoneLayout.to_world(q, y_to - TOR_BEVEL), ZoneLayout.to_world(qi, y_to), ZoneLayout.to_world(pi, y_to), inside, edge)
		b.outward_tri(ZoneLayout.to_world(pi, y_to), ZoneLayout.to_world(qi, y_to), ZoneLayout.to_world(mid, y_to), inside, color.lightened(0.08))
	b.solid_end(1.0)


# Round the Great Tor's foot: fallen blocks, some leaning on the first cliff
# (clear of its outline by a crack, so no solid is inside a floor), and
# scree a body walks through.
func _great_tor_foot(b: LowPoly, rng: RandomNumberGenerator, outline: PackedVector2Array, shoulder: PackedVector2Array) -> void:
	var centre := Vector2.ZERO
	for p in outline:
		centre += p
	centre /= outline.size()
	var placed := 0
	for attempt in 400:
		if placed >= 22:
			break
		var a := rng.randf() * TAU
		var dir := Vector2.from_angle(a)
		# Out from the middle to the first cliff, then a little further.
		var r := 1.0
		while _inside_by(outline, centre + dir * r) > 0.0 or _inside_by(shoulder, centre + dir * r) > 0.0:
			r += 1.0
		var size := rng.randf_range(2.5, 7.0)
		var p := centre + dir * (r + size * 1.3 + rng.randf_range(0.5, 14.0))
		if not ZoneLayout.inside(p):
			continue
		b.blob(stand(p, rng.randf() * TAU, size * 0.25), Vector3(1.2, 0.75, 1.0) * size, 0.25, TOR_STONE.darkened(rng.randf_range(0.04, 0.2)))
		placed += 1
	b.solid = false
	for i in 120:
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var r := 1.0
		while _inside_by(outline, centre + dir * r) > 0.0 or _inside_by(shoulder, centre + dir * r) > 0.0:
			r += 1.0
		var p := centre + dir * (r + rng.randf_range(0.5, 22.0))
		var s := rng.randf_range(0.2, 0.7)
		b.blob(stand(p, rng.randf() * TAU, s * 0.3), Vector3(1.2, 0.7, 1.0) * s, 0.3, TOR_STONE.darkened(rng.randf_range(0.0, 0.2)))
	b.solid = true


# A convex outline of up to GREAT_TOR_CORNERS corners round `mid` (map),
# `radius` give or take, longer along `turn` than across it.
func _great_outline(rng: RandomNumberGenerator, mid: Vector2, radius: float, turn: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var stretch := rng.randf_range(1.1, 1.25)
	for i in GREAT_TOR_CORNERS:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / GREAT_TOR_CORNERS
		var r := radius * rng.randf_range(0.86, 1.06)
		pts.append(mid + Vector2(cos(a) * r * stretch, sin(a) * r).rotated(turn))
	return ZoneObstacleBake.convex_hull(pts)


# One stair up the cliff of tier `t` (from the ground for t = 0, else from the
# top of tier t - 1): a run of blocks laid along the cliff's foot, following it
# round its corners, the highest a jump under the tier's top. Of a few hundred
# tries, the first that stands wholly on the floor below, clear of every tier
# above it, with room to stand at its foot and its head, and far from the
# stairs already laid up this cliff.
# {"tier", "head", "land", "steps": [[outline, from, to], ...]}, or empty when
# none will do.
func _great_stair(rng: RandomNumberGenerator, t: int, mains: Array[PackedVector2Array], shoulders: Array[PackedVector2Array], tops: Array[float], stairs: Array, low: float) -> Dictionary:
	var upper := mains[t]
	var centre := Vector2.ZERO
	for p in upper:
		centre += p
	centre /= upper.size()
	var climb_to := tops[t]
	for attempt in 600:
		# Past half the tries, a steeper stair of shorter blocks, jumps all
		# the way, for a cliff whose ledge is too short for the usual one.
		var tight := attempt >= 300
		var spacing := GREAT_TOR_STEP_LONG * (0.8 if tight else 1.0)
		var pattern: Array = [GREAT_TOR_STAIR_RISES[1]] if tight else GREAT_TOR_STAIR_RISES
		var e := rng.randi() % upper.size()
		var side_long := upper[e].distance_to(upper[(e + 1) % upper.size()])
		if side_long < 2.0 * GREAT_TOR_STEP_LONG:
			continue
		var head_pos := rng.randf_range(GREAT_TOR_STEP_LONG, side_long - GREAT_TOR_STEP_LONG)
		# Down the stair is round the outline one way or the other.
		var down := 1 if rng.randf() < 0.5 else -1
		var head_at := _outline_walk(upper, centre, e, head_pos, 0.0, down)
		var head: Vector2 = head_at[0]
		var head_out: Vector2 = head_at[2]
		var foot_off := GREAT_TOR_STEP_GAP + GREAT_TOR_STEP_DEEP * 0.5
		var base_y := tops[t - 1] if t > 0 else ground(head + head_out * foot_off)
		if t == 0:
			# From the ground: twice over, the second time read at the foot the
			# first count of blocks puts it at.
			for _pass in 2:
				var count := _great_rises(climb_to, base_y, pattern).size() - 1
				var at_foot := _outline_walk(upper, centre, e, head_pos, (count + 0.7) * spacing, down, foot_off)
				base_y = ground(at_foot[0] + at_foot[2] * foot_off)
		var rises := _great_rises(climb_to, base_y, pattern)
		var n := rises.size() - 1
		var ok := true
		var y := climb_to
		var outlines: Array[PackedVector2Array] = []
		var levels: Array[float] = []
		for s in n:
			y -= float(rises[n - s])
			var long := spacing * rng.randf_range(0.88, 1.0) - 0.05
			var deep := GREAT_TOR_STEP_DEEP * rng.randf_range(0.85, 1.2)
			var at := _outline_walk(upper, centre, e, head_pos, s * spacing, down, foot_off)
			var back: Vector2 = at[0]
			var along: Vector2 = at[1]
			var out: Vector2 = at[2]
			var near := back + out * GREAT_TOR_STEP_GAP
			var quad := PackedVector2Array([
				near + along * (long * 0.5), near - along * (long * 0.5),
				near - along * (long * 0.5) + out * deep + Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)),
				near + along * (long * 0.5) + out * deep + Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))])
			quad = ZoneObstacleBake.convex_hull(quad)
			if not _great_step_fits(quad, t, mains, shoulders, stairs, 0.3):
				ok = false
				break
			# Clear of this stair's own blocks (round a corner, two can meet).
			for own in outlines:
				for q in quad:
					if _inside_by(own, q) > 0.0:
						ok = false
			if t == 0:
				for q in quad:
					if ground(q) > y - 0.15:
						ok = false
			# Beside it along a side, not touching at a corner only: round a
			# sharp corner the two part in a wedge a short jump cannot cross.
			if not outlines.is_empty() and (_outline_gap(outlines[-1], quad) > GREAT_TOR_STEP_APART
					or _outline_middle(outlines[-1]).distance_to(_outline_middle(quad)) > spacing * GREAT_TOR_STEP_TURN):
				ok = false
			if not ok:
				break
			outlines.append(quad)
			levels.append(y)
		if not ok:
			continue
		# The foot: room beside the lowest block on the floor below.
		var foot_at := _outline_walk(upper, centre, e, head_pos, (n + 0.7) * spacing, down, foot_off)
		var foot: Vector2 = foot_at[0] + foot_at[2] * foot_off
		if not _great_step_fits(PackedVector2Array([foot]), t, mains, shoulders, stairs, 0.9):
			continue
		if t == 0 and levels[-1] - ground(foot) > float(GREAT_TOR_STAIR_RISES[1]) + 0.03:
			continue
		# The landing: the top of tier t just inside its cliff, clear of every tier above.
		var land := head - head_out * 1.5
		var clear := true
		for j in range(t + 1, mains.size()):
			if _inside_by(mains[j], land) > -1.2 or _inside_by(shoulders[j], land) > -1.2:
				clear = false
		if not clear or _inside_by(upper, land) < 1.0:
			continue
		# Far from the stairs already laid up this cliff.
		for other in stairs:
			if other["tier"] == t and other["head"].distance_to(head) < GREAT_TOR_ROUTE_APART:
				clear = false
		if not clear:
			continue
		var steps: Array = []
		for s in outlines.size():
			var root := (tops[t - 1] - GREAT_TOR_SHOULDER_DROP - 0.5) if t > 0 else (low - 1.0)
			steps.append([outlines[s], root, levels[s]])
		return {"tier": t, "head": head, "land": land, "steps": steps}
	return {}


static func _outline_middle(outline: PackedVector2Array) -> Vector2:
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	return mid / outline.size()


# The gap between two convex outlines that do not overlap (map metres): the
# nearest a corner of either comes to a side of the other.
static func _outline_gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var gap := INF
	for pair in [[a, b], [b, a]]:
		var from: PackedVector2Array = pair[0]
		var to: PackedVector2Array = pair[1]
		for p in from:
			for i in to.size():
				var q := Geometry2D.get_closest_point_to_segment(p, to[i], to[(i + 1) % to.size()])
				gap = minf(gap, p.distance_to(q))
	return gap


# A point on the convex `outline` (map), found by starting `pos` metres along
# its side `e` (from corner e toward corner e + 1) and walking `distance`
# metres round it, toward higher corners for `way` 1 and lower for -1. A
# corner is turned as an arc `round_r` long per radian: the point stays on the
# corner while the direction turns, so a block laid there `round_r` out from
# the cliff keeps its spacing from the one before as a stair turns.
# [the point, the side's direction there (the way walked), its outward normal].
static func _outline_walk(outline: PackedVector2Array, centre: Vector2, e: int, pos: float, distance: float, way: int, round_r: float = 0.0) -> Array:
	var n := outline.size()
	var side := e
	var at := pos
	var left := distance
	for guard in 4 * n:
		var a := outline[side]
		var c := outline[(side + 1) % n]
		var long := a.distance_to(c)
		var along := (c - a) / long
		var room := (long - at) if way > 0 else at
		if left <= room:
			at += left * way
			return [a + along * at, along * way, _outward(along, a, centre)]
		left -= room
		var next := (side + 1) % n if way > 0 else (side - 1 + n) % n
		var corner := c if way > 0 else a
		var next_along := (outline[(next + 1) % n] - outline[next]).normalized()
		var turn := absf((along * way).angle_to(next_along * way))
		var arc := round_r * turn
		if left <= arc and arc > 0.0:
			var dir := (along * way).rotated((along * way).angle_to(next_along * way) * left / arc)
			return [corner, dir, _outward(dir, corner, centre)]
		left -= arc
		side = next
		at = 0.0 if way > 0 else outline[side].distance_to(outline[(side + 1) % n])
	return [outline[e], Vector2.RIGHT, Vector2.UP]


# The normal to `dir` pointing away from `centre`, at the point `at`.
static func _outward(dir: Vector2, at: Vector2, centre: Vector2) -> Vector2:
	var out := Vector2(dir.y, -dir.x)
	if (at - centre).dot(out) < 0.0:
		out = -out
	return out.normalized()


# The rises of a stair from `base_y` (the floor at its foot) up to
# `climb_to`, the last a jump onto the tier's top: `pattern`'s rises in
# turn, scaled down to fit.
func _great_rises(climb_to: float, base_y: float, pattern: Array) -> Array:
	var drop := climb_to - base_y
	var pattern_sum := 0.0
	var rises: Array = []
	var i := 0
	while pattern_sum < drop:
		var r := float(pattern[i % pattern.size()])
		rises.append(r)
		pattern_sum += r
		i += 1
	var scale := drop / pattern_sum
	for j in rises.size():
		rises[j] = float(rises[j]) * scale
	return rises


# Whether a stair block's outline (map) stands on the floor of tier t - 1,
# its top or its shoulder (or on the ground for t = 0), by `margin` at least,
# and clear of every tier from t up and of every stair already laid by
# `margin`. Its corners, the middles of its sides and its middle are tried.
func _great_step_fits(outline: PackedVector2Array, t: int, mains: Array[PackedVector2Array], shoulders: Array[PackedVector2Array], stairs: Array, margin: float) -> bool:
	var points := PackedVector2Array(outline)
	if outline.size() > 2:
		var centre := Vector2.ZERO
		for i in outline.size():
			centre += outline[i]
			points.append((outline[i] + outline[(i + 1) % outline.size()]) * 0.5)
		points.append(centre / outline.size())
	for q in points:
		if t > 0 and _inside_by(mains[t - 1], q) < margin and _inside_by(shoulders[t - 1], q) < margin:
			return false
		for j in range(t, mains.size()):
			if _inside_by(mains[j], q) > -GREAT_TOR_STEP_GAP * 0.5 or _inside_by(shoulders[j], q) > -margin:
				return false
		if t == 0 and not ZoneLayout.inside(q):
			return false
		for other in stairs:
			for step in other["steps"]:
				if _inside_by(step[0], q) > -margin:
					return false
	return true


# Spires on the Great Tor's tiers from the third up: pillars tens of metres
# high, rooted at the tor's foot, clear of every tier above and every stair.
func _great_spires(b: LowPoly, rng: RandomNumberGenerator, root: float, mains: Array[PackedVector2Array], shoulders: Array[PackedVector2Array], tops: Array[float], keep_steps: Array) -> void:
	for k in range(2, mains.size()):
		var count := 3 if k < 6 else 2
		var placed: Array[Vector2] = []
		for s in count:
			var r := rng.randf_range(3.5, 7.0) * (0.7 if s > 0 else 1.0)
			var keep_off: Array = []
			for j in range(k + 1, mains.size()):
				keep_off.append(mains[j])
				keep_off.append(shoulders[j])
			if keep_off.is_empty():
				keep_off.append(PackedVector2Array([mains[k][0]]))
			for step in keep_steps:
				keep_off.append(step)
			var spot := _great_spire_spot(rng, r * TOR_SPIRE_BULGE, mains[k], keep_off, placed)
			if is_nan(spot.x):
				continue
			placed.append(spot)
			var tall := rng.randf_range(22.0, 44.0) * (0.65 if s > 0 else 1.0)
			var lean := Vector2.from_angle(rng.randf() * TAU) * tall * rng.randf_range(0.02, 0.06)
			var color := TOR_STONE.darkened(0.04 + 0.015 * k + rng.randf_range(-0.03, 0.03))
			_spire(b, rng, spot, root, tops[k], tall, r, lean, color)


# A spot for a spire of radius `r` on the top `outline`, a few metres in from
# its edge, clear of each of `keep_off` by a body's way round, and of the
# spires `placed`. NAN when none will do.
func _great_spire_spot(rng: RandomNumberGenerator, r: float, outline: PackedVector2Array, keep_off: Array, placed: Array[Vector2]) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in outline:
		lo = lo.min(p)
		hi = hi.max(p)
	for i in 400:
		var q := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		var inside := _inside_by(outline, q)
		if inside < r + 1.0 or inside > r + 12.0:
			continue
		var clear := true
		for other in keep_off:
			if other.size() >= 3 and _inside_by(other, q) > -(r + 3.0):
				clear = false
				break
		for p in placed:
			if p.distance_to(q) < 2.0 * r + 6.0:
				clear = false
		if clear:
			return q
	return Vector2(NAN, NAN)
