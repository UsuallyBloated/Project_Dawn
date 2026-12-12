@tool
class_name ZoneTown
extends ZoneDressing

# The town, built from the prop kit (zone_props.gd, zone_building.gd): a low
# battlemented wall 100 m across with a gate on each road and the old
# watchtower by the east gate, a small square where a new arrival stands, and
# round it the places the town's people keep, each its own: Thalia's bank
# (east), Sister Maelis' shrine garden and Hadrik's smithy (north), Elara's
# market stall (west), Brom's shop and the inn (south), Aldric's guard post by
# the east street. The bank, the smithy, the shop and the inn are walked into:
# real walls, doorways and rooms (ZoneBuilding). Eighteen closed houses stand
# along the four streets and the lanes behind them, with yards between and a
# lane inside the wall.
# Outside the walls: the fenced farm strips, a barn, and the windmill on the
# south road.
#
# Everything is placed on the MAP (x east, z north; ZoneDressing turns a map
# point into a world one). Nothing is mirrored from quarter to quarter: each
# gate has its own landmark (the watchtower east, the inn's roof south, the
# forge's smoke north, the kitchen gardens west), so a player can tell where
# they are.
#
# Placeholder shapes (see zone_dressing.gd). The walls, the buildings and the
# fences stand in a body's way through the zone's obstacle data, so the gates
# and the doorways are the ways in. The NPCs themselves are nodes in
# world.tscn at the server's positions (npcs.toml), each within the server's
# service range of the arrival point (15 m; a server test holds it); this
# script dresses the ground round them, and SERVICE_SPOTS below is where it
# expects each to stand. The notice board and the signposts are drawn here and
# made readable by zone_readables.gd, both from ZoneLayout.READABLES.
#
# Lamps and windows are lit from dusk to dawn (ZoneDressing.add_night_glow);
# fires burn all day.

const WALL_HEIGHT := 6.5
const WALL_THICK := 2.4
const GATE_OPENING := 9.0
const GATE_CLEAR := 6.0
# From a gate's middle to where its wall starts (half the opening, plus a pier).
const GATE_HALF := 7.9
const TOWER_AT := Vector2(ZoneLayout.TOWN_HALF, 22)
const TOWER_WIDTH := 9.0
const TOWER_HEIGHT := 24.0
# Where each of the town's people stands (map points): the dressing leaves
# these clear. LOCKSTEP by hand with the NPC nodes in world.tscn and the
# server's npcs.toml (tools/check_terrain_lockstep.gd holds those two together).
const SERVICE_SPOTS := {
	"Thalia Mourne": Vector2(11.9, 6.8),
	"Sister Maelis": Vector2(6.6, 11.4),
	"Hadrik": Vector2(-6.6, 11.6),
	"Elara": Vector2(-12.2, 6.0),
	"Brom": Vector2(6.9, -11.9),
	"Aldric the Guard": Vector2(10.9, -5.9),
}
# The closed houses: [middle (map), the way the door faces, width along the
# front, depth]. Each fronts one of the four streets, clear of the line a gate
# is walked through.
const HOUSES := [
	[Vector2(29, 10.5), "s", 9.0, 7.0], [Vector2(24, -10), "n", 10.0, 7.0], [Vector2(36, -10.5), "n", 9.0, 8.0],
	[Vector2(9, 23.5), "w", 9.0, 7.0], [Vector2(9.5, 35.5), "w", 10.0, 7.5],
	[Vector2(-9.5, 26.5), "e", 9.0, 7.0], [Vector2(-10, 38), "e", 8.5, 7.5],
	[Vector2(-9.5, -32), "e", 9.0, 7.0], [Vector2(9.5, -27), "w", 9.0, 7.0],
	[Vector2(-25, 10), "s", 9.0, 7.0], [Vector2(-37, 10.5), "s", 9.0, 8.0], [Vector2(-28.5, -10), "n", 9.0, 7.0],
	# Behind the street fronts, on the lanes: one or two in each quarter.
	[Vector2(22, 27), "s", 9.0, 7.0], [Vector2(30, 38.5), "s", 9.0, 7.0],
	[Vector2(-24, 38.5), "s", 9.0, 7.0],
	[Vector2(-34, -27), "e", 9.0, 7.0], [Vector2(-22.5, -38), "n", 9.0, 7.0],
	[Vector2(19, -38.5), "n", 9.0, 7.0],
]
# The map yaw that turns a front (-z) to each compass point.
const FACING := {"s": 0.0, "n": PI, "w": PI * 0.5, "e": -PI * 0.5}
const LAMP_COLOR := Color(1.0, 0.78, 0.45)
const MILL_BLADE_SPEED := 0.4
# A fence is built in stretches this long, each standing on its own ground, so
# it follows a slope and is a fence all the way along.
const FENCE_STRETCH := 3.0
# The gateway left in each field's fence, on the side nearest the town.
const FIELD_GATEWAY := 4.0

var _mill_blades: Node3D
# Window panes and lantern glass (lit at night), and fires (always lit): every
# part of the town adds to these three, and each becomes one mesh at the end.
var _panes: LowPoly
var _lanterns: LowPoly
var _fires: LowPoly


func _build() -> void:
	_panes = LowPoly.new(23)
	_lanterns = LowPoly.new(24)
	_fires = LowPoly.new(33)
	_build_walls()
	_build_houses()
	_build_square()
	_build_services()
	_build_inn()
	_build_yards()
	_build_lamps()
	_build_farms()
	_build_mill()
	add_night_glow(_panes, "Windows", 0.1, 1.3, 700.0)
	add_night_glow(_lanterns, "Lanterns", 0.3, 3.2, 700.0)
	add_glow(_fires, "Fires", 2.0, 700.0)


func _process(delta: float) -> void:
	super(delta)
	if _mill_blades != null:
		_mill_blades.rotate_object_local(Vector3(0, 0, 1), delta * MILL_BLADE_SPEED)


# The map yaw that points a thing's own +x from `at` towards `toward`.
static func _arm_towards(at: Vector2, toward: Vector2) -> float:
	var d := (toward - at).normalized()
	return atan2(d.y, -d.x)


# --- The walls -----------------------------------------------------------

func _build_walls() -> void:
	var b := LowPoly.new(11)
	var h := ZoneLayout.TOWN_HALF
	var g := GATE_HALF
	var tower_lo := TOWER_AT.y - TOWER_WIDTH * 0.5
	var tower_hi := TOWER_AT.y + TOWER_WIDTH * 0.5
	# Each run is drawn so its merlons face out (ZoneProps.wall puts them on
	# the run's left): clockwise round the town, as the map shows it.
	var runs := [
		# East wall, north to south, broken by the watchtower and the gate.
		[Vector2(h, h), Vector2(h, tower_hi)], [Vector2(h, tower_lo), Vector2(h, g)], [Vector2(h, -g), Vector2(h, -h)],
		# South wall, east to west.
		[Vector2(h, -h), Vector2(g, -h)], [Vector2(-g, -h), Vector2(-h, -h)],
		# West wall, south to north.
		[Vector2(-h, -h), Vector2(-h, -g)], [Vector2(-h, g), Vector2(-h, h)],
		# North wall, west to east.
		[Vector2(-h, h), Vector2(-g, h)], [Vector2(g, h), Vector2(h, h)],
	]
	for run in runs:
		ZoneProps.wall(b, on_ground(run[0]), on_ground(run[1]), WALL_HEIGHT, WALL_THICK)
	for corner in [Vector2(h, h), Vector2(-h, h), Vector2(-h, -h), Vector2(h, -h)]:
		ZoneProps.tower(b, stand(corner), 7.0, 10.5, 0.0)
	# The gates: the way through runs along the road.
	ZoneProps.gate(b, stand(Vector2(h, 0), PI * 0.5), GATE_OPENING, GATE_CLEAR, 4.2)
	ZoneProps.gate(b, stand(Vector2(-h, 0), PI * 0.5), GATE_OPENING, GATE_CLEAR, 4.2)
	ZoneProps.gate(b, stand(Vector2(0, h)), GATE_OPENING, GATE_CLEAR, 4.2)
	ZoneProps.gate(b, stand(Vector2(0, -h)), GATE_OPENING, GATE_CLEAR, 4.2)
	# The old watchtower, and the banner that is the town's one bright colour.
	ZoneProps.tower(b, stand(TOWER_AT), TOWER_WIDTH, TOWER_HEIGHT, 7.5)
	ZoneProps.banner(b, stand(TOWER_AT, 0.5, TOWER_HEIGHT + 7.2), 5.5, 6.5, 2.6, ZoneProps.BANNER_GREEN)
	for gate_at in [Vector2(h + 2.4, 6.5), Vector2(h + 2.4, -6.5), Vector2(-h - 2.4, 6.5), Vector2(-h - 2.4, -6.5)]:
		ZoneProps.banner(b, stand(gate_at, PI * 0.5, 0.0), 8.6, 1.6, 2.4, ZoneProps.BANNER_GREEN)
	add_piece(b, "Walls")

	# The signposts and the notice board stand where ZoneLayout.READABLES says
	# (zone_readables.gd makes the same places readable). Each sign's long
	# board (its own +x) points out along its road.
	var signs := LowPoly.new(12)
	for entry in ZoneLayout.READABLES:
		var at: Vector2 = entry["at"]
		if at == ZoneLayout.NOTICE_BOARD:
			ZoneProps.notice_board(signs, stand(at, entry["yaw"]))
		else:
			ZoneProps.signpost(signs, stand(at, PI - at.angle()))
	add_piece(signs, "Signposts", 400.0)


# --- The houses ----------------------------------------------------------

func _build_houses() -> void:
	var b := LowPoly.new(21)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var smoking := 0
	for lot in HOUSES:
		var at: Vector2 = lot[0]
		var w: float = lot[2]
		var d: float = lot[3]
		# A house is never quite square to its street.
		var yaw: float = FACING[lot[1]] + rng.randf_range(-0.06, 0.06)
		var tall := rng.randf() < 0.3
		var wall_h := rng.randf_range(5.6, 6.6) if tall else rng.randf_range(3.3, 4.2)
		var style := 2 if tall else rng.randi_range(0, 1)
		var roof: Color = ZoneProps.ROOFS[rng.randi_range(0, ZoneProps.ROOFS.size() - 1)]
		var xf := stand(at, yaw)
		ZoneProps.house(b, xf, w, d, wall_h, rng.randf_range(2.6, 3.6), style, roof, _panes)
		if rng.randf() < 0.4 and smoking < 4:
			smoking += 1
			add_smoke(xf * Vector3(w * 0.26, wall_h + 4.2, d * 0.18), 1.5)
	add_piece(b, "Houses")


# --- The square ------------------------------------------------------------

func _build_square() -> void:
	var b := LowPoly.new(31)
	# The well, south-east of where a new arrival stands.
	ZoneProps.well(b, stand(Vector2(6.2, -5.8), 0.4))
	# The square itself is kept open (four streets cross it, and every shop
	# front looks onto it): a few barrels by the smithy's corner, no more.
	for at in [Vector2(-2.8, 9.0), Vector2(-1.9, 9.1), Vector2(-2.4, 8.2)]:
		ZoneProps.barrel(b, stand(at))
	add_piece(b, "Square", 420.0)


# --- The places the town's people keep ----------------------------------------

func _build_services() -> void:
	var shell := LowPoly.new(61)
	var fit := LowPoly.new(62)
	_build_bank(shell, fit)
	_build_smithy(shell, fit)
	_build_shop(shell, fit)
	_build_shrine(shell, fit)
	_build_market(fit)
	_build_guard_post(fit)
	add_piece(shell, "Services")
	add_piece(fit, "ServicesFit", 420.0)


# Thalia's bank, east of the square: the stoutest house in town. Its front is
# open to the square under two pillars, the counter across it; the way in is
# round the counter's south end, and the strongroom is behind an inside wall.
func _build_bank(shell: LowPoly, fit: LowPoly) -> void:
	var k := ZoneBuilding.new(self, shell, fit, Rect2(9.6, 3.6, 12.4, 12.0), 4.4, ZoneProps.STONE_WALL, ZoneProps.STONE_DARK)
	k.walls([["w", 6.6, 4.6, "open"]])
	k.roof(3.4, "ew", ZoneProps.ROOF_SLATE)
	k.floor_slab(ZoneProps.STONE_PALE.darkened(0.12))
	k.tie_beams(2)
	for z in [3.95, 9.25]:
		shell.column(stand(Vector2(9.24, z)), 0.34, 0.3, 4.3, 7, ZoneProps.STONE_PALE)
	k.counter(10.6, 5.6, 11.3, 9.2, ZoneProps.TIMBER)
	k.rug(11.6, 5.0, 15.8, 9.6, ZoneProps.BANNER_GREEN.darkened(0.35))
	# The clerks' side: a ledger table and shelves of ledgers.
	k.table(13.0, 12.0, 15.2, 13.2)
	k.bench(13.2, 13.5, 15.0, 13.85)
	k.shelves(10.6, 14.75, 15.6, 15.25, 2.4)
	# The strongroom: chests, more shelves and the vault's door on the east wall.
	k.partition(16.6, k.iz0(), 16.6, k.iz1(), [[12.6, 1.8]])
	k.chest(20.5, 5.0, 21.4, 6.4)
	k.chest(20.5, 7.0, 21.4, 8.4)
	k.chest(17.2, 4.5, 18.6, 5.3)
	k.shelves(17.4, 14.75, 20.8, 15.25, 2.2)
	fit.solid = false
	fit.column(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), on_ground(Vector2(k.ix1() + 0.06, 11.2), 1.55)), 1.15, 1.15, 0.2, 10, ZoneProps.IRON, ZoneProps.IRON.lightened(0.15))
	fit.column(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), on_ground(Vector2(k.ix1() - 0.12, 11.2), 1.55)), 0.22, 0.22, 0.14, 6, ZoneProps.STONE_PALE)
	fit.solid = true
	k.pane(_panes, "n", 13.0, 1.5, 1.1, 1.2)
	k.pane(_panes, "s", 13.4, 1.5, 1.1, 1.2)
	k.pane(_panes, "s", 19.2, 2.5, 0.8, 0.6)
	k.pane(_panes, "e", 8.0, 2.5, 0.8, 0.6)
	# A lamp hung from the first tie beam, always lit: a bank is never dark.
	var lamp := Vector2(13.4, 7.6)
	_fires.box(LowPoly.at(on_ground(lamp, 3.5)), Vector3(0.26, 0.34, 0.26), ZoneProps.FLAME_CORE)
	add_light(on_ground(lamp, 3.3), LAMP_COLOR, 1.3, 10.0)


# Hadrik's smithy, north of the square: open to it along its front, the forge
# against the back wall, and a store room behind an inside wall.
func _build_smithy(shell: LowPoly, fit: LowPoly) -> void:
	var k := ZoneBuilding.new(self, shell, fit, Rect2(-15.6, 9.6, 11.9, 8.8), 3.6, ZoneProps.STONE_DARK.lightened(0.18), ZoneProps.TIMBER)
	k.walls([["s", -6.75, 4.9, "open"]])
	k.roof(3.0, "ew", ZoneProps.ROOF_SLATE)
	k.floor_slab(ZoneProps.STONE_DARK.lightened(0.05))
	k.tie_beams(2)
	k.partition(-10.4, k.iz0(), -10.4, k.iz1(), [[14.6, 1.6]])
	# The forge: its fire, its chimney and its smoke.
	k.hearth(_fires, "n", -6.6, 2.8, 8.2)
	add_light(on_ground(Vector2(-6.6, 16.6), 1.3), ZoneProps.FLAME, 2.2, 13.0, true)
	add_smoke(on_ground(Vector2(-6.6, 17.4), 8.4), 1.7)
	ZoneProps.anvil(fit, stand(Vector2(-8.3, 12.7), 0.3))
	ZoneProps.trough(fit, stand(Vector2(-4.85, 14.6)))
	k.table(-5.6, 10.3, -4.5, 11.9)
	ZoneProps.weapon_rack(fit, stand(Vector2(-9.75, 12.0), PI * 0.5))
	# The store: coal, ore, a workbench.
	k.table(-12.6, 16.5, -10.9, 17.7)
	k.shelves(-15.25, 10.8, -14.8, 13.6, 2.0)
	for at in [Vector2(-14.3, 16.9), Vector2(-13.4, 17.2), Vector2(-14.4, 15.9)]:
		ZoneProps.barrel(fit, stand(at))
	ZoneProps.crate(fit, stand(Vector2(-11.4, 10.8), 0.2), 1.0)
	ZoneProps.crate(fit, stand(Vector2(-12.5, 10.7), 0.5), 0.8)
	k.pane(_panes, "w", 13.2, 1.5, 1.0, 1.0)
	k.pane(_panes, "n", -13.0, 1.5, 1.0, 1.0)
	k.pane(_panes, "s", -12.4, 1.5, 1.0, 1.0)
	k.pane(_panes, "e", 14.2, 1.5, 1.0, 1.0)


# Brom's shop, south of the square: his counter across the open front, the
# shop behind it and a store room at the back, where the cellar's hatch is.
func _build_shop(shell: LowPoly, fit: LowPoly) -> void:
	var k := ZoneBuilding.new(self, shell, fit, Rect2(3.7, -19.6, 11.9, 10.0), 3.8, ZoneProps.PLASTER, ZoneProps.TIMBER)
	k.walls([["n", 6.7, 4.6, "open"], ["e", -17.4, 1.4, "door"]])
	k.roof(3.2, "ns", ZoneProps.ROOF_THATCH)
	k.floor_slab(ZoneProps.TIMBER_PALE.darkened(0.12))
	k.tie_beams(2)
	k.counter(5.7, -11.3, 9.3, -10.6)
	k.partition(k.ix0(), -15.3, k.ix1(), -15.3, [[12.6, 1.5]])
	# The shop: shelves, barrels, a table of the day's baking.
	k.shelves(14.75, -14.4, 15.25, -11.0, 2.2)
	k.shelves(5.0, -15.2, 9.6, -14.75, 2.0)
	k.table(10.6, -13.6, 12.2, -12.5)
	for at in [Vector2(10.4, -10.9), Vector2(11.4, -10.8), Vector2(12.4, -11.0)]:
		ZoneProps.barrel(fit, stand(at))
	# The store: sacks and barrels, and the hatch down to the cellar.
	k.drawn(fit, 5.0, -18.6, 6.6, -17.0, ZoneBuilding.FLOOR_LIFT, ZoneBuilding.FLOOR_LIFT + 0.06, ZoneProps.TIMBER)
	k.drawn(fit, 5.6, -17.95, 6.0, -17.65, ZoneBuilding.FLOOR_LIFT + 0.06, ZoneBuilding.FLOOR_LIFT + 0.1, ZoneProps.IRON)
	k.shelves(8.0, -19.25, 11.4, -18.8, 2.0)
	for at in [Vector2(7.4, -16.2), Vector2(8.4, -16.0), Vector2(12.3, -18.6), Vector2(13.3, -18.7)]:
		ZoneProps.barrel(fit, stand(at))
	ZoneProps.crate(fit, stand(Vector2(4.8, -16.1), 0.3), 1.0)
	k.pane(_panes, "e", -12.6, 1.5, 1.1, 1.1)
	k.pane(_panes, "w", -13.0, 1.5, 1.1, 1.1)
	k.pane(_panes, "w", -17.6, 1.5, 0.9, 0.9)
	k.pane(_panes, "s", 6.0, 1.5, 1.0, 1.0)
	k.pane(_panes, "s", 12.6, 1.5, 1.0, 1.0)
	var lamp := Vector2(8.2, -13.0)
	_fires.box(LowPoly.at(on_ground(lamp, 3.0)), Vector3(0.24, 0.3, 0.24), ZoneProps.FLAME_CORE)
	add_light(on_ground(lamp, 2.8), LAMP_COLOR, 1.1, 9.0)


# Sister Maelis' shrine: a walled garden open to the square, the shrine stone
# under a slate canopy at its back.
func _build_shrine(shell: LowPoly, fit: LowPoly) -> void:
	var k := ZoneBuilding.new(self, shell, fit, Rect2(3.9, 9.2, 5.5, 6.2), 1.05, ZoneProps.STONE_WALL)
	# Open to the square across the south, and no wall of its own along the
	# bank's.
	k.walls([["s", 6.65, 3.4, "gap"], ["e", 12.3, 20.0, "gap"]])
	# The shrine stone on its step, facing the way in: a pale slab under a
	# darker cap, a shadowed niche (it stands a finger proud of the slab's
	# face and reaches into it, so the two share no plane) and a candle on the
	# ledge below.
	var stone := stand(Vector2(6.65, 13.8))
	fit.box(stone, Vector3(2.2, 0.4, 1.8), ZoneProps.STONE_DARK)
	fit.box(stone.translated_local(Vector3(0, 0.4, 0)), Vector3(1.2, 2.3, 0.5), ZoneProps.STONE_PALE)
	fit.box(stone.translated_local(Vector3(0, 2.7, 0)), Vector3(1.36, 0.16, 0.66), ZoneProps.STONE_DARK)
	fit.box(stone.translated_local(Vector3(0, 1.4, -0.245)), Vector3(0.5, 0.8, 0.05), ZoneProps.SHADOW)
	fit.box(stone.translated_local(Vector3(0, 1.3, -0.33)), Vector3(0.42, 0.05, 0.16), ZoneProps.STONE_DARK)
	_fires.box(stone.translated_local(Vector3(0, 1.35, -0.33)), Vector3(0.08, 0.2, 0.08), ZoneProps.FLAME_CORE)
	ZoneProps.shed(fit, stand(Vector2(6.65, 13.4)), 3.8, 3.0, 3.1, 1.3, ZoneProps.ROOF_SLATE)
	k.bench(4.5, 10.3, 4.9, 12.4)
	ZoneProps.garden_bed(fit, stand(Vector2(8.55, 10.9)), 1.1, 2.2)


# Elara's market stall, west of the square: she stands behind it, her stock
# round her.
func _build_market(fit: LowPoly) -> void:
	ZoneProps.stall(fit, stand(Vector2(-10.8, 6.2), FACING["e"]), 3.6, 2.6, ZoneProps.BANNER_GREEN.lerp(ZoneProps.CANVAS, 0.35))
	ZoneProps.barrel(fit, stand(Vector2(-13.7, 8.0)))
	ZoneProps.barrel(fit, stand(Vector2(-14.5, 7.4)))
	ZoneProps.crate(fit, stand(Vector2(-13.8, 4.5), 0.2))
	ZoneProps.crate(fit, stand(Vector2(-13.7, 4.6), 0.5, 0.8), 0.7)
	ZoneProps.crate(fit, stand(Vector2(-12.7, 4.3), 0.9), 0.8)
	ZoneProps.cart(fit, stand(Vector2(-14.6, 5.9), 0.2))


# Aldric's guard post, by the street to the east gate: a lean-to against the
# shop's wall, the Watch's brazier and banner.
func _build_guard_post(fit: LowPoly) -> void:
	ZoneProps.shed(fit, stand(Vector2(12.9, -8.1), FACING["n"]), 4.2, 2.4, 2.7, 1.1, ZoneProps.ROOF_THATCH)
	ZoneProps.weapon_rack(fit, stand(Vector2(13.4, -8.4)))
	var brazier := Vector2(10.2, -4.4)
	fit.column(stand(brazier), 0.16, 0.34, 1.2, 5, ZoneProps.IRON)
	_fires.cone(stand(brazier, 0.0, 1.2), 0.3, 0.8, 5, ZoneProps.FLAME)
	add_light(on_ground(brazier, 1.8), ZoneProps.FLAME, 1.4, 9.0, true)
	ZoneProps.banner(fit, stand(Vector2(14.8, -4.4), PI * 0.5), 4.4, 1.5, 2.0, ZoneProps.BANNER_GREEN)


# --- The inn -----------------------------------------------------------------

# The inn, south-west of the square: a common room with a hearth and a bar,
# three bedrooms down the west side, a kitchen and a back passage. Its front
# door is on the square, a side door on the south street, a back door on the
# yard.
func _build_inn() -> void:
	var shell := LowPoly.new(71)
	var fit := LowPoly.new(72)
	var k := ZoneBuilding.new(self, shell, fit, Rect2(-19.6, -23.6, 15.9, 14.0), 4.2, ZoneProps.PLASTER, ZoneProps.TIMBER)
	k.walls([["n", -8.4, 2.0, "door"], ["e", -11.3, 1.5, "door"], ["s", -13.1, 1.4, "door"]])
	k.roof(4.0, "ew", ZoneProps.ROOF_TILE)
	k.floor_slab(ZoneProps.TIMBER_PALE.darkened(0.18))
	k.tie_beams(3)
	# The bedrooms' wall, and the walls between them.
	k.partition(-14.6, k.iz0(), -14.6, k.iz1(), [[-12.1, 1.3], [-16.6, 1.3], [-21.1, 1.3]])
	k.partition(k.ix0(), -14.35, -14.75, -14.35)
	k.partition(k.ix0(), -18.85, -14.75, -18.85)
	# The kitchen and the back passage, south of the common room.
	k.partition(-14.45, -18.65, k.ix1(), -18.65, [[-13.2, 1.4]])
	k.partition(-11.65, k.iz0(), -11.65, -18.8, [[-20.6, 1.3]])

	# The common room: the hearth on the street wall, the bar, three tables.
	k.hearth(_fires, "e", -15.2, 2.4, 9.6)
	add_light(on_ground(Vector2(-5.4, -15.2), 1.2), ZoneProps.FLAME, 1.8, 12.0, true)
	add_smoke(on_ground(Vector2(-4.6, -15.2), 9.8), 1.7)
	k.rug(-7.2, -16.3, -5.3, -14.1, ZoneProps.BANNER_RED.darkened(0.35))
	k.counter(-11.0, -17.6, -6.2, -16.9)
	for x in [-10.2, -9.0, -7.8]:
		ZoneProps.barrel(fit, stand(Vector2(x, -18.05)))
	k.table(-13.4, -13.4, -11.6, -12.2)
	k.bench(-13.4, -14.0, -11.6, -13.65)
	k.bench(-13.4, -11.95, -11.6, -11.6)
	k.table(-9.6, -14.6, -7.8, -13.4)
	k.bench(-9.6, -15.2, -7.8, -14.85)
	k.bench(-9.6, -13.15, -7.8, -12.8)
	k.table(-13.2, -16.6, -11.8, -15.5)
	k.bench(-13.2, -15.25, -11.8, -14.9)

	# The bedrooms.
	var blankets := [ZoneProps.BANNER_GREEN.darkened(0.2), ZoneProps.BANNER_RED.darkened(0.25), Color(0.28, 0.33, 0.5)]
	var room_north := [-10.0, -14.5, -19.0]
	for i in 3:
		var n: float = room_north[i]
		k.bed(-19.1, n - 1.15, -17.1, n - 0.12, "w", blankets[i])
		k.chest(-16.6, n - 0.75, -15.6, n - 0.15)
		k.rug(-18.6, n - 3.3, -16.2, n - 1.7, blankets[i].darkened(0.25))
		# A candle on the chest's lid.
		_fires.box(LowPoly.at(on_ground(Vector2(-16.1, n - 0.45), 0.66)), Vector3(0.07, 0.18, 0.07), ZoneProps.FLAME_CORE)
	# One light for the three rooms' candles: a light with no shadow passes
	# the walls between them, so it stands where the three meet.
	add_light(on_ground(Vector2(-16.6, -16.6), 2.4), LAMP_COLOR, 0.9, 9.0)

	# The kitchen: its own hearth, a table, shelves. The back passage is kept
	# clear: four doors open onto it.
	k.hearth(_fires, "s", -7.0, 2.2, 9.0)
	k.table(-9.8, -21.3, -8.2, -20.3)
	k.shelves(-4.6, -22.6, -4.05, -20.2, 2.0)

	k.pane(_panes, "n", -12.4, 1.5, 1.2, 1.2)
	k.pane(_panes, "n", -5.4, 1.5, 1.2, 1.2)
	for z in [-12.1, -16.6, -21.1]:
		k.pane(_panes, "w", z, 1.5, 1.0, 1.0)
	k.pane(_panes, "s", -17.2, 1.5, 1.0, 1.0)
	k.pane(_panes, "s", -10.2, 1.5, 1.0, 1.0)
	k.pane(_panes, "e", -18.0, 1.5, 0.9, 1.0)
	k.pane(_panes, "e", -21.4, 1.5, 0.9, 1.0)
	# The sign over the square, by the door.
	ZoneProps.hanging_sign(fit, stand(Vector2(-6.4, -9.58), FACING["n"], 3.5), ZoneProps.BANNER_RED)
	add_piece(shell, "Inn")
	add_piece(fit, "InnFit", 420.0)

	# Its tables on the square's west side.
	var garden := LowPoly.new(73)
	var g := ZoneBuilding.new(self, garden, garden, Rect2(-15.4, -9.2, 5.8, 5.5), 1.0, ZoneProps.TIMBER)
	g.table(-13.8, -7.2, -12.0, -6.1)
	g.bench(-13.8, -7.8, -12.0, -7.45)
	g.bench(-13.8, -5.85, -12.0, -5.5)
	ZoneProps.barrel(garden, stand(Vector2(-10.6, -8.6)))
	ZoneProps.barrel(garden, stand(Vector2(-11.5, -8.8)))
	add_piece(garden, "InnGarden", 420.0)


# --- Yards ---------------------------------------------------------------------

# What stands behind the houses, a different thing in each quarter: the
# Watch's drill yard under the tower, kitchen gardens, the stable and its
# paddock, the inn's yard.
func _build_yards() -> void:
	var b := LowPoly.new(81)
	# North-east: the drill yard.
	for at in [Vector2(38, 24), Vector2(41, 28), Vector2(36.5, 30)]:
		ZoneProps.training_post(b, stand(at, at.x))
	ZoneProps.weapon_rack(b, stand(Vector2(42.5, 21.5), 0.2))
	# (No two bales touch: stacked ones of one height would share their tops.)
	for at in [Vector2(42, 33), Vector2(43.7, 33.3), Vector2(42.6, 34.7)]:
		ZoneProps.hay_bale(b, stand(at, at.y))
	# North-west: kitchen gardens, a woodpile.
	ZoneProps.garden_bed(b, stand(Vector2(-30, 27)), 7.0, 3.2)
	ZoneProps.garden_bed(b, stand(Vector2(-30, 32)), 7.0, 3.2)
	ZoneProps.garden_bed(b, stand(Vector2(-39, 30), 0.1), 3.6, 8.0)
	ZoneProps.woodpile(b, stand(Vector2(-22, 23.5), 0.3))
	ZoneProps.shed(b, stand(Vector2(-38, 41), FACING["s"]), 5.0, 3.4, 2.4, 1.4, ZoneProps.ROOF_THATCH)
	# South-east: the stable and its paddock.
	ZoneProps.shed(b, stand(Vector2(33, -28), FACING["n"]), 10.0, 6.0, 2.8, 2.0, ZoneProps.ROOF_THATCH)
	ZoneProps.trough(b, stand(Vector2(31, -32.3), PI * 0.5))
	for at in [Vector2(35.4, -27), Vector2(37.1, -27.4), Vector2(36.2, -29.0)]:
		ZoneProps.hay_bale(b, stand(at, at.x))
	ZoneProps.cart(b, stand(Vector2(23.5, -23), 0.5))
	var paddock := Rect2(26, -45, 17, 11)
	var corners := [paddock.position, Vector2(paddock.end.x, paddock.position.y), paddock.end, Vector2(paddock.position.x, paddock.end.y)]
	for i in 4:
		# The gateway is in the side nearest the stable (the north one).
		_fence_run(b, corners[i], corners[(i + 1) % 4], FIELD_GATEWAY if i == 2 else 0.0, true)
	# South-west: the inn's yard, and somebody's washing.
	ZoneProps.woodpile(b, stand(Vector2(-17.6, -24.6)))
	ZoneProps.barrel(b, stand(Vector2(-11.4, -24.5)))
	ZoneProps.cart(b, stand(Vector2(-26, -29.5), 2.2))
	for x in [-39.0, -33.0]:
		b.box(stand(Vector2(x, -36)), Vector3(0.12, 2.2, 0.12), ZoneProps.TIMBER)
	var line := 2.05
	for i in 3:
		var x0 := -38.4 + i * 1.9
		b.sheet(on_ground(Vector2(x0, -36), line), on_ground(Vector2(x0 + 1.4, -36), line),
			on_ground(Vector2(x0 + 1.4, -36.06), line - 1.3), on_ground(Vector2(x0, -36.04), line - 1.3),
			[ZoneProps.CANVAS, ZoneProps.BANNER_GREEN.lerp(ZoneProps.CANVAS, 0.5), ZoneProps.CANVAS.darkened(0.1)][i])
	add_piece(b, "Yards", 420.0)


# --- Lamps -----------------------------------------------------------------------

# Lamp posts: four round the square and one inside each gate carry a light;
# the ones along the streets only glow. All are dark by day.
func _build_lamps() -> void:
	var b := LowPoly.new(91)
	var h := ZoneLayout.TOWN_HALF
	var lit := [
		Vector2(4.6, 8.4), Vector2(8.4, -4.6), Vector2(-4.6, -8.4), Vector2(-8.4, 4.6),
		Vector2(h - 5.5, -5.6), Vector2(-h + 5.5, 5.6), Vector2(5.6, h - 5.5), Vector2(-5.6, -h + 5.5),
	]
	var unlit := [Vector2(27, 5.3), Vector2(-30, -5.3), Vector2(5.3, -21.1), Vector2(-5.3, 20.2)]
	for at in lit + unlit:
		# The arm reaches towards the street the lamp stands beside.
		var over := Vector2(at.x, 0.0) if absf(at.y) < absf(at.x) else Vector2(0.0, at.y)
		if at.length() < 12.0:
			over = Vector2.ZERO
		var lantern := ZoneProps.lamp_post(b, _lanterns, stand(at, _arm_towards(at, over)))
		if lit.has(at):
			add_night_light(lantern, LAMP_COLOR, 1.7, 11.0)
	add_piece(b, "LampPosts", 420.0)


# --- Outside the walls -----------------------------------------------------

func _build_farms() -> void:
	var b := LowPoly.new(41)
	for field in ZoneLayout.FIELDS:
		var r: Rect2 = (field["rect"] as Rect2).grow(2.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		# The side whose middle is nearest the town gets the gateway.
		var gate_side := 0
		for i in 4:
			var mid: Vector2 = (corners[i] + corners[(i + 1) % 4]) * 0.5
			var best: Vector2 = (corners[gate_side] + corners[(gate_side + 1) % 4]) * 0.5
			if mid.length_squared() < best.length_squared():
				gate_side = i
		for i in 4:
			_fence_run(b, corners[i], corners[(i + 1) % 4], FIELD_GATEWAY if i == gate_side else 0.0, true)
		# A stook of sheaves at one corner.
		b.cone(stand(r.position + Vector2(5, 5)), 1.6, 2.6, 6, ZoneProps.ROOF_THATCH)
		b.cone(stand(r.end - Vector2(6, 4)), 1.3, 2.2, 6, ZoneProps.ROOF_THATCH)
	# A scarecrow in the first strip.
	var crow := stand((ZoneLayout.FIELDS[0]["rect"] as Rect2).get_center(), 0.6)
	b.box(crow, Vector3(0.12, 2.2, 0.12), ZoneProps.TIMBER)
	b.box(crow.translated_local(Vector3(0, 1.5, 0)), Vector3(1.8, 0.1, 0.1), ZoneProps.TIMBER)
	b.blob(crow.translated_local(Vector3(0, 2.35, 0)), Vector3(0.28, 0.3, 0.28), 0.15, ZoneProps.CANVAS)
	b.sheet(crow * Vector3(-0.8, 1.55, 0.02), crow * Vector3(0.8, 1.55, 0.02), crow * Vector3(0.5, 0.7, 0.05), crow * Vector3(-0.5, 0.7, 0.05), ZoneProps.HIDE_DARK)
	add_piece(b, "Farms", 700.0)

	var barn := LowPoly.new(42)
	ZoneProps.house(barn, stand(Vector2(-205, -82), -PI * 0.5), 14.0, 9.0, 5.0, 4.4, 1, ZoneProps.ROOF_THATCH)
	ZoneProps.shed(barn, stand(Vector2(-192, -100)), 7.0, 5.0, 2.6, 1.8, ZoneProps.ROOF_THATCH)
	add_piece(barn, "Barn", 2500.0)


# A fence from `a` to `c` (map points) in stretches that each stand on their
# own ground, with a gap `gateway` metres wide in its middle (0 for none).
func _fence_run(b: LowPoly, a: Vector2, c: Vector2, gateway: float, joined: bool = false) -> void:
	var length := a.distance_to(c)
	var stretches := maxi(1, int(round(length / FENCE_STRETCH)))
	# A stretch that follows another shares its first post with it; `joined`
	# says another run ends where this one starts (a side of a fence built
	# all the way round).
	var follows := joined
	for k in stretches:
		var from := float(k) / stretches
		var to := float(k + 1) / stretches
		if gateway > 0.0 and (to * length) > (length - gateway) * 0.5 and (from * length) < (length + gateway) * 0.5:
			follows = false
			continue
		ZoneProps.fence(b, on_ground(a.lerp(c, from)), on_ground(a.lerp(c, to)), not follows)
		follows = true


func _build_mill() -> void:
	var at := ZoneLayout.MILL
	var b := LowPoly.new(51)
	var base := stand(at)
	b.column(base, 3.6, 2.5, 11.0, 8, ZoneProps.PLASTER.darkened(0.05))
	b.column(base, 3.9, 3.7, 1.6, 8, ZoneProps.STONE_DARK)
	b.cone(base.translated_local(Vector3(0, 11.0, 0)), 3.1, 3.4, 8, ZoneProps.ROOF_THATCH.darkened(0.15))
	b.box(base.translated_local(Vector3(0, 0, 3.55)), Vector3(1.3, 2.2, 0.2), ZoneProps.TIMBER)
	add_piece(b, "Mill", 3000.0)

	# The sails: four latticed arms round a hub, facing the road to the west.
	var sails := LowPoly.new(52)
	sails.column(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.5)), 0.35, 0.3, 1.4, 6, ZoneProps.TIMBER)
	for i in 4:
		var arm := Transform3D(Basis(Vector3(0, 0, 1), i * PI * 0.5), Vector3.ZERO)
		sails.box(arm * LowPoly.at(Vector3(0, 0.3, 0.4)), Vector3(0.22, 8.2, 0.16), ZoneProps.TIMBER)
		sails.sheet(arm * Vector3(0.15, 1.6, 0.42), arm * Vector3(1.9, 1.6, 0.42), arm * Vector3(1.9, 8.2, 0.42), arm * Vector3(0.15, 8.2, 0.42), ZoneProps.CANVAS)
	_mill_blades = sails.instance("MillSails", 3000.0)
	_mill_blades.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), on_ground(at, 10.6) + Vector3(-3.4, 0, 0))
	add_child(_mill_blades)
