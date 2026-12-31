@tool
class_name ZoneAssets
extends ZoneDressing

# The ready-made assets of the zone: camps, dens, ruins, the portal, the wreck.
# Each is built about its own middle, its front to the south, wherever it is put
# (`build`): on a PlacedAsset's spot (scripts/zone/placed_asset.gd), every part
# on the ground under it, so an asset fits whatever ground it is set down on.
# Its solids are recorded as it is built and stop a body on both sides through
# the zone's obstacle data (tools/export_obstacles.gd).
#
# Two kinds. A set from the art source (AssetSets) is a list of models, each
# with solids of its own: nothing to write here for a new one. A built one has a
# function here that lays out many small pieces by dice.
#
# To place one: drag its scene from assets/placeable/ into scenes/zone/valley.tscn
# in the editor, or add a row to that scene (docs/reference/placing_assets.md).

# The assets with a function of their own.
const BUILT := {
	"gnoll_raider_camp": "_gnoll_raider_camp", "wagon_wreck": "_wagon_wreck", "gnoll_war_camp": "_gnoll_war_camp",
	"greth_tent": "_greth_tent", "bandit_outpost": "_bandit_outpost", "bone_field": "_bone_field", "graveyard": "_graveyard",
	"rat_warrens": "_rat_warrens", "festering_mound": "_festering_mound", "spider_copse": "_spider_copse", "burrow": "_burrow",
	"pass_stones": "_pass_stones",
}
# The assets that are one den model.
const DENS := ["wolf_rocks", "bat_cave", "sable_crag", "rotfang_stones", "rotfang_lair"]
# The crags (assets/models/scenery/crag), each an asset by its number.
const CRAGS := 6
# How far from its middle a built asset keeps the ground clear of trees and
# grass, metres (`clearing`); 0 leaves them growing in it.
const CLEARINGS := {
	"gnoll_raider_camp": 24.0, "wagon_wreck": 6.0, "gnoll_war_camp": 66.0, "greth_tent": 16.0, "bandit_outpost": 27.0, "bone_field": 6.0,
	"graveyard": 46.0, "rat_warrens": 20.0, "festering_mound": 30.0, "spider_copse": 0.0, "burrow": 15.0, "pass_stones": 0.0,
}
# The light in a sheet (the portal, the barrow's door): [colour, energy, the
# light it throws: energy, reach].
const VEIL := preload("res://assets/materials/gate_veil.gdshader")
const SHEETS := {"wraith_gate": [Color(0.45, 0.92, 1.0), 2.2, 5.0, 46.0], "sunken_barrow": [Color(0.62, 1.0, 0.38), 1.8, 3.2, 26.0]}

# Told apart from another of the same asset (its dice).
var variant := 0
# The asset's size, 1 as made (sets only).
var size := 1.0
# Metres set down into the ground (sets and dens).
var drop := 0.0
var turn := 0.0
var _asset := ""


# Every asset there is, sorted.
static func names() -> PackedStringArray:
	var all := PackedStringArray(BUILT.keys() + DENS + AssetSets.SETS.keys())
	for n in CRAGS:
		all.append("crag_%d" % (n + 1))
	all.sort()
	return all


# How far from its middle an asset keeps the ground clear, at its own size: its
# solids' reach, or what CLEARINGS says for one that is built here.
static func clearing(asset: String) -> float:
	if CLEARINGS.has(asset):
		return CLEARINGS[asset]
	if asset.begins_with("crag_"):
		return SceneryModels.footprint_radius("crag", int(asset.trim_prefix("crag_")))
	var reach := 0.0
	for part: Array in (AssetSets.SETS[asset]["parts"] if AssetSets.SETS.has(asset) else [[asset, 0.0, 0.0, 0.0]]):
		for corners: Array in PieceSolids.SOLIDS.get(part[0], []):
			for i in range(0, corners.size(), 3):
				# The solids are the world's way up (y), the set's plan the map's.
				var at := Vector2(corners[i], -corners[i + 2]).rotated(deg_to_rad(part[3])) + Vector2(part[1], part[2])
				reach = maxf(reach, at.length())
	return reach


# Makes ready to build `asset` at a map point, turned `turned` radians
# counterclockwise on the map; add the node to the tree to build it.
static func of(asset: String, at: Vector2, turned: float, terrain: TerrainMesh, grown: float = 1.0, dice: int = 0) -> ZoneAssets:
	var made := ZoneAssets.new()
	made.name = "Build"
	# Everything in it is placed in the world, not about its parent.
	made.top_level = true
	made._asset = asset
	made.turn = turned
	made.size = grown
	made.variant = dice
	made.frame = Transform2D(turned, at)
	made.frame_turn = turned
	made._terrain = terrain
	return made


func said_name() -> String:
	return _asset


func _build() -> void:
	if BUILT.has(_asset):
		call(BUILT[_asset])
	elif _asset in DENS:
		_den(_asset)
	elif AssetSets.SETS.has(_asset):
		_set_of_parts(AssetSets.SETS[_asset])
	elif _asset.begins_with("crag_"):
		_crag(int(_asset.trim_prefix("crag_")))
	else:
		push_error("ZoneAssets: no asset called '%s'" % _asset)


# A crag: the painted scenery model, its near and far meshes and its solids.
func _crag(which: int) -> void:
	var at := Transform3D(Basis(Vector3.UP, frame_turn).scaled(Vector3.ONE * size), on_ground(Vector2.ZERO, -drop))
	for level: Array in [["near", 0.0, 320.0], ["far", 320.0, 2600.0]]:
		var shown := MeshInstance3D.new()
		shown.name = "Crag_%s" % level[0]
		shown.mesh = SceneryModels.dressed("crag", which, level[0], level[1], level[2], Vector2(0.0, 320.0))
		shown.transform = at
		shown.visibility_range_begin = level[1] * 0.85
		shown.visibility_range_end = level[2]
		shown.gi_mode = SceneryModels.LEFT_OUT
		add_child(shown)
	var b := LowPoly.new(1)
	for volume: Array in SceneryModels.volumes("crag", which):
		b.add_solid(at * (volume[0] as PackedVector3Array))
	add_piece(b, _asset)


# A set from the art source: its parts, its sheets of light, its lights.
func _set_of_parts(made: Dictionary) -> void:
	var b := LowPoly.new(1)
	for part: Array in made["parts"]:
		_set_down(b, part[0], Vector2(part[1], part[2]) * size, deg_to_rad(part[3]))
	add_piece(b, _asset)
	var look: Array = SHEETS.get(_asset, [Color.WHITE, 1.0, 2.0, 20.0])
	for corners: Array in made["glows"]:
		var glow := LowPoly.new(2)
		var at: Array[Vector3] = []
		var middle := Vector2.ZERO
		for c: Array in corners:
			middle += Vector2(c[0], c[1]) * size / corners.size()
		var foot := ground(middle)
		for c: Array in corners:
			at.append(ZoneLayout.to_world(frame * (Vector2(c[0], c[1]) * size), foot + float(c[2]) * size))
		glow.sheet(at[0], at[1], at[2], at[3], look[0])
		var veil := ShaderMaterial.new()
		veil.shader = VEIL
		veil.set_shader_parameter("energy", look[1])
		add_glow(glow, _asset + "Light", look[1]).material_override = veil
		add_light(ZoneLayout.to_world(frame * middle, foot + float(corners[2][2]) * 0.45 * size), look[0], look[2], look[3] * size)
	for l: Array in made["lights"]:
		add_light(on_ground(Vector2(l[0], l[1]) * size, float(l[2]) * size), look[0], look[2], look[3] * size)


# One model with solids of its own at a point of the asset, turned `spun`
# radians counterclockwise from how it was made (front to the south).
func _set_down(b: LowPoly, piece: String, p: Vector2, spun: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, spun + frame_turn).scaled(Vector3.ONE * size), on_ground(p, -drop))
	b.stand_in(piece, at)
	b.add_solids(piece, at)
	b.stand_in_end()


# Two carved stones and two braziers either side of a road running through the
# asset's middle, north and south.
func _pass_stones() -> void:
	var b := LowPoly.new(131 + variant)
	for side in [-1.0, 1.0]:
		var which := "a" if side < 0.0 else "b"
		_set_down(b, "pass_stone_" + which, Vector2(side * 7.6, 0), -side * PI * 0.5)
		var fire_at := Vector2(side * 6.4, -5.0)
		_set_down(b, "brazier_" + which, fire_at, 0.0)
		add_flame(on_ground(fire_at, 4.6), 1.3, FLAME_RANGE)
		add_light(on_ground(fire_at, 5.4), ZoneProps.FLAME, 2.0, 16.0, true)
	add_piece(b, "PassStones")


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


# A point `radius` from `center` at `angle` (0 is the asset's east, a quarter turn its north).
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
	var rng := _rng(seed_value + variant)
	for i in count:
		_lay(b, LITTER[i % LITTER.size()], _around(center, sqrt(rng.randf_range(from * from, to * to)), rng.randf() * TAU), rng.randf() * TAU)


# The raiders' camp by the east road: hide tents round a fire, a skull totem,
# a line of stakes on the town's side, and the wagon they took.
func _gnoll_raider_camp() -> void:
	var b := LowPoly.new(151 + variant)
	var rng := _rng(151 + variant)
	var at := Vector2.ZERO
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


# A wagon the gnolls took, on its side.
func _wagon_wreck() -> void:
	var w := LowPoly.new(153 + variant)
	var wagon := stand(Vector2.ZERO, 0.7) * Transform3D(Basis(Vector3(0, 0, 1), 0.38), Vector3(0, 0.4, 0))
	w.stand_in("wagon_wreck", wagon.translated_local(Vector3(0, 0.45, 0)))
	w.box(wagon, Vector3(2.0, 0.9, 4.0), ZoneProps.TIMBER_PALE)
	# The pole leaves the bed part way up its end, not along its underside
	# (which the two would share where they overlap).
	w.box(wagon.translated_local(Vector3(0, 0.3, 3.0)), Vector3(0.14, 0.14, 2.4), ZoneProps.TIMBER)
	for wheel in [Vector3(1.15, 0.3, -1.3), Vector3(1.15, 0.3, 1.3)]:
		w.column(wagon.translated_local(wheel) * Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3.ZERO), 0.75, 0.75, 0.16, 8, ZoneProps.TIMBER)
	var loose := stand(Vector2(2.6, -1.2), 0.2, 0.08) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	w.stand_in("wagon_wheel", loose)
	w.column(loose, 0.75, 0.75, 0.16, 8, ZoneProps.TIMBER)
	w.stand_in_end()
	_lay(w, "litter_c", Vector2(-2.2, -2.6), 0.8)
	_lay(w, "litter_d", Vector2(0.6, 3.6), 2.1)
	ZoneProps.barrel(w, stand(Vector2(-2.4, 1.6)))
	ZoneProps.crate(w, stand(Vector2(-1.2, 2.9), 0.5))
	ZoneProps.crate(w, stand(Vector2(-3.0, -0.6), 1.1), 0.8)
	add_piece(w, "WagonWreck", 700.0)


# The war camp on its shelf: a stake wall with a gate to the north, tents
# and totems round a great fire, lookouts at the gate; and Greth's tent in
# its own ring behind.
func _gnoll_war_camp() -> void:
	var b := LowPoly.new(161 + variant)
	var rng := _rng(161 + variant)
	var at := Vector2.ZERO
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


# The chief's tent in a ring of stakes, a fire and his banners before it.
func _greth_tent() -> void:
	var g := LowPoly.new(163 + variant)
	var rng := _rng(163 + variant)
	var greth := Vector2.ZERO
	ZoneProps.tent(g, stand(greth + Vector2(0, -7), _facing(greth + Vector2(0, -7), greth)), 6.0, 7.5, ZoneProps.HIDE_DARK, ZoneProps.GREAT_TENT, lie(greth + Vector2(0, -7), 5.5))
	_palisade(g, greth, 17.0, PI * 0.5 + 0.5, PI * 2.5 - 0.5, 3.6, rng)
	for sx in [-1.0, 1.0]:
		ZoneProps.totem(g, stand(greth + Vector2(sx * 6.0, 2.0), 0.0), 5.6)
		ZoneProps.war_banner(g, stand(greth + Vector2(sx * 9.0, -3.0), PI * 0.5), 6.5, 2.0, 3.0)
	_fire(g, greth + Vector2(0, 4.0), 1.2)
	_litter(g, greth + Vector2(0, 4.0), 3.0, 11.0, 7, 165)
	add_piece(g, "GrethsTent", 1600.0)


# The outpost on its knoll: a watchtower, a palisade towards the roads, two
# lean-tos and canvas tents round a fire, what was stolen, and the black flag.
# The palisade stands in runs with gaps a man goes through, so a chase is not
# walled in or out.
const PALE_STEP := 0.39


const PALE_GAP := 4


const PALE_GAPS_AT := [13, 48, 71, 109, 128, 164]


func _bandit_outpost() -> void:
	var b := LowPoly.new(171 + variant)
	var rng := _rng(171 + variant)
	var at := Vector2.ZERO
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


# The Bonepile: heaps of bone with ribs standing out of them.
func _bone_field() -> void:
	var b := LowPoly.new(181 + variant)
	var rng := _rng(181 + variant)
	var at := Vector2.ZERO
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
func _graveyard() -> void:
	var b := LowPoly.new(191 + variant)
	var rng := _rng(191 + variant)
	var at := Vector2.ZERO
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
			var run := LowPoly.at((on_ground(a) + on_ground(c)) * 0.5, ZoneLayout.yaw_to_world(atan2(-(c.y - a.y), c.x - a.x)) + turn)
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


# The beasts' places, one model each, made to the ground it stands on: the
# rats' burrows, the wolves' pile and the bats' hill (both walked into), Sable's
# crag, the old stones round Rotfang's den and his lair behind them.
const RAT_SACKS := [
	["sack_grain", Vector2(-4.4, 16.6), 0.4], ["sack_open", Vector2(-1.9, 14.9), 2.0], ["basket_herring", Vector2(-7.2, 17.4), 1.0],
]


# A den: one model made to the ground it stands on, with solids of its own.
func _den(piece: String) -> void:
	var b := LowPoly.new(201 + variant)
	_set_down(b, piece, Vector2.ZERO, 0.0)
	add_piece(b, piece)


# The rats' burrows and what they have dragged home from the quays.
func _rat_warrens() -> void:
	_den("rat_warrens")
	var b := LowPoly.new(202 + variant)
	ZoneProps.crate(b, stand(Vector2(-3, 16), 0.9), 0.9)
	ZoneProps.barrel(b, stand(Vector2(-8.5, 15.5)), 0.9)
	for sack in RAT_SACKS:
		_lay(b, sack[0], sack[1], sack[2])
	add_piece(b, "RatPile", 500.0)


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


func _festering_mound() -> void:
	var b := LowPoly.new(211 + variant)
	var rng := _rng(211 + variant)
	var at := Vector2.ZERO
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
	add_light(on_ground(heart + before * 7.0, 2.4), SHEETS["sunken_barrow"][0], 0.9, 16.0)


# The Spider Copse: what the spiders caught standing wrapped among the trees,
# great webs between dead poles, funnels in the grass; and the Crawler's
# burrow, a pit ringed with stones, open to the south.
const COPSE_BEASTS := [Vector2(-12, 26), Vector2(12, 2), Vector2(0, -28)]


const COCOONS := ["cocoon_a", "cocoon_c", "cocoon_b", "cocoon_d"]


func _spider_copse() -> void:
	var b := LowPoly.new(221 + variant)
	var rng := _rng(221 + variant)
	var at := Vector2.ZERO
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
	add_piece(b, "SpiderCopse", CAMP_RANGE)


# The Crawler's hole, its eggs about it; it opens to the south.
func _burrow() -> void:
	var b := LowPoly.new(222 + variant)
	var rng := _rng(222 + variant)
	_stand_piece(b, "burrow", Vector2.ZERO, PI)
	var round_it: Array[Vector2] = [Vector2(0, -9), Vector2(0, -12)]
	for i in 6:
		var p := _free_spot(rng, Vector2.ZERO, 9.0, 13.0, 3.5, round_it)
		if p == Vector2.INF:
			continue
		if i % 3 == 2:
			_cocoon(b, "cocoon_c", p, rng)
			continue
		var sacs := stand(p, rng.randf() * TAU)
		b.stand_in("egg_sacs_a" if i % 2 == 0 else "egg_sacs_b", sacs)
		b.column(sacs, 0.65, 0.5, 1.1, 8, WEB)
		b.stand_in_end()
	add_piece(b, "Burrow", CAMP_RANGE)


func _cocoon(b: LowPoly, piece: String, p: Vector2, rng: RandomNumberGenerator) -> void:
	var xf := stand(p, rng.randf() * TAU)
	var s := rng.randf_range(0.85, 1.1)
	b.stand_in(piece, xf.scaled_local(Vector3.ONE * s))
	b.column(xf, 0.42 * s, 0.34 * s, 2.0 * s, 7, WEB)
	b.stand_in_end()


# What lies about a gnoll camp (_litter).
const LITTER := ["litter_a", "litter_b", "litter_d", "litter_c"]


const SCATTER := ["scatter_a", "scatter_b", "scatter_c"]


const SICK := Color(0.62, 0.66, 0.26)


const WEB := Color(0.66, 0.68, 0.67, LowPoly.PAINT_SILK)


const DIRT := Color(0.36, 0.29, 0.20, LowPoly.PAINT_EARTH)


const MOSSY_STONE := Color(0.40, 0.43, 0.37, LowPoly.PAINT_SLAB)


# How far a camp's dressing is drawn, and a landmark meant to be seen from
# across the zone (0: always).
const CAMP_RANGE := 1100.0


const FLAME_RANGE := 700.0
