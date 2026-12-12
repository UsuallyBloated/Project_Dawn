@tool
class_name ZoneBuilding
extends RefCounted

# One building a body can walk into: walls with doorways, a roof, a drawn
# floor, inside walls and plain furniture. zone_props.gd's `house` is a closed
# box; this is the other kind, built wall by wall so the zone's obstacle data
# (which takes every solid's own outline) leaves the doorways open and the
# rooms real.
#
# Everything is placed on the MAP (x east, z north, metres), axis-aligned, so
# a building reads off the town plan as it is written: `rect` is its outer
# footprint and every wall, door and table is given by map coordinates. Boxes
# are symmetric, so the map's mirror into the world changes nothing here.
#
# Three builders are fed: `shell` (walls and roof: they stop the chase camera,
# see LowPoly.blocks_camera, unless the walls are too low to hide anything,
# as a garden's are), `fit` (floor and furniture) and, where a caller passes
# one, a glow builder for window panes and fires.
#
# What is and is not solid: a wall, a counter, a table and a bed stand in a
# body's way; a floor, a rug, a table's legs and anything else drawn for the
# eye do not (`solid = false`). Nothing here is stood on: the server knows one
# ground height per spot, so a building has rooms and no upstairs.
#
# Z-fighting (see low_poly.gd): no face here is built flush with another it
# can be seen beside. Walls meet end to face and never overlap; a beam, a
# pane and a shelf's boards stand PROUD of what is behind them; the floor is
# FLOOR_LIFT above the ground and starts under it.

const WALL := 0.4
const PARTITION := 0.3
const DOOR_HEIGHT := 2.4
# A doorway's beam, and the plate over an open front.
const BEAM := 0.28
# How far a beam, a pane or a board stands off the face behind it.
const PROUD := 0.04
# The floor's top above the ground, and how far it starts below it.
const FLOOR_LIFT := 0.05
const FLOOR_SINK := 0.2
# The roof's overhang past the walls.
const EAVE := 0.6
# A tie beam's section, and how far its top sits under the wall top.
const TIE := 0.22
const TIE_DROP := 0.05

var shell: LowPoly
var fit: LowPoly
var x0: float
var z0: float
var x1: float
var z1: float
var wall_h: float
var wall_color: Color
var trim: Color

var _dressing: ZoneDressing


func _init(dressing: ZoneDressing, shell_builder: LowPoly, fit_builder: LowPoly, footprint: Rect2, height: float, color: Color, trim_color: Color = ZoneProps.TIMBER) -> void:
	_dressing = dressing
	shell = shell_builder
	fit = fit_builder
	x0 = footprint.position.x
	z0 = footprint.position.y
	x1 = footprint.end.x
	z1 = footprint.end.y
	wall_h = height
	wall_color = color
	trim = trim_color


# The inside faces of the four walls.
func ix0() -> float:
	return x0 + WALL


func ix1() -> float:
	return x1 - WALL


func iz0() -> float:
	return z0 + WALL


func iz1() -> float:
	return z1 - WALL


# --- Boxes on the map -------------------------------------------------------

# A box over the map rectangle (ax, az) to (bx, bz), from `y_from` to `y_to`
# above the ground at its middle. Nothing is built for a sliver.
func box(b: LowPoly, ax: float, az: float, bx: float, bz: float, y_from: float, y_to: float, color: Color, top: Variant = null) -> void:
	var lo_x := minf(ax, bx)
	var hi_x := maxf(ax, bx)
	var lo_z := minf(az, bz)
	var hi_z := maxf(az, bz)
	if hi_x - lo_x < 0.02 or hi_z - lo_z < 0.02 or y_to - y_from < 0.01:
		return
	var at := _dressing.on_ground(Vector2((lo_x + hi_x) * 0.5, (lo_z + hi_z) * 0.5), y_from)
	b.box(LowPoly.at(at), Vector3(hi_x - lo_x, y_to - y_from, hi_z - lo_z), color, top)


# The same, drawn only: it stands in nobody's way.
func drawn(b: LowPoly, ax: float, az: float, bx: float, bz: float, y_from: float, y_to: float, color: Color, top: Variant = null) -> void:
	var was := b.solid
	b.solid = false
	box(b, ax, az, bx, bz, y_from, y_to, color, top)
	b.solid = was


# --- The shell ----------------------------------------------------------------

# The four outside walls. `openings` is a list of [side, where, width, kind]:
# side is "n", "s", "e" or "w" (the map's); where is the opening's middle (a
# map x on a north or south wall, a map z on an east or west one); kind is
# "door" (a doorway DOOR_HEIGHT high under a beam), "open" (a shop front, open
# to a plate under the eaves) or "gap" (open to the sky, for a wall with no
# roof over it).
func walls(openings: Array = []) -> void:
	var was := shell.blocks_camera
	shell.blocks_camera = _hides_the_camera()
	# North and south walls run the whole width; east and west stand between them.
	_run("s", x0, x1, openings)
	_run("n", x0, x1, openings)
	_run("w", iz0(), iz1(), openings)
	_run("e", iz0(), iz1(), openings)
	shell.blocks_camera = was


# Whether these walls are tall enough to stop the chase camera. A wall the
# camera sees over (the shrine garden's, a metre high) must not pull it in.
func _hides_the_camera() -> bool:
	return wall_h >= ZoneCameraBlockers.MIN_HEIGHT


func _run(side: String, from: float, to: float, openings: Array) -> void:
	var cuts: Array = []
	for o in openings:
		if o[0] != side:
			continue
		var lo: float = maxf(from, float(o[1]) - float(o[2]) * 0.5)
		var hi: float = minf(to, float(o[1]) + float(o[2]) * 0.5)
		if hi > lo:
			cuts.append([lo, hi, o[3]])
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	var cursor := from
	for cut in cuts:
		_wall(side, cursor, cut[0], 0.0, wall_h, wall_color, 0.0)
		_over(side, cut[0], cut[1], cut[2], from, to)
		cursor = cut[1]
	_wall(side, cursor, to, 0.0, wall_h, wall_color, 0.0)


# What closes an opening above: a doorway's beam and the wall over it, or an
# open front's plate.
func _over(side: String, lo: float, hi: float, kind: String, from: float, to: float) -> void:
	# A beam reaches a little into the wall either side, and stands proud of it.
	var b_lo := maxf(from, lo - 0.15)
	var b_hi := minf(to, hi + 0.15)
	if kind == "door":
		_wall(side, b_lo, b_hi, DOOR_HEIGHT, DOOR_HEIGHT + BEAM, trim, PROUD)
		_wall(side, lo, hi, DOOR_HEIGHT + BEAM, wall_h, wall_color, 0.0)
	elif kind == "open":
		# Its top stops short of the wall top, which it would otherwise share.
		_wall(side, b_lo, b_hi, wall_h - BEAM - TIE_DROP, wall_h - TIE_DROP, trim, PROUD)


# A stretch of one outside wall, from `a` to `c` along it, `grow` thicker than
# the wall on each face.
func _wall(side: String, a: float, c: float, y_from: float, y_to: float, color: Color, grow: float) -> void:
	if c - a < 0.02:
		return
	match side:
		"s":
			box(shell, a, z0 - grow, c, z0 + WALL + grow, y_from, y_to, color)
		"n":
			box(shell, a, z1 - WALL - grow, c, z1 + grow, y_from, y_to, color)
		"w":
			box(shell, x0 - grow, a, x0 + WALL + grow, c, y_from, y_to, color)
		"e":
			box(shell, x1 - WALL - grow, a, x1 + grow, c, y_from, y_to, color)


# The roof: a gable over the whole footprint, its ridge running "ns" or "ew",
# and the two triangles of wall that close the ends under it.
func roof(roof_h: float, ridge: String, color: Color) -> void:
	var was := shell.blocks_camera
	shell.blocks_camera = true
	var w := x1 - x0
	var d := z1 - z0
	var mid := Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)
	var ends := wall_color.darkened(0.08)
	if ridge == "ns":
		shell.gable(LowPoly.at(_dressing.on_ground(mid, wall_h)), Vector3(w + 2.0 * EAVE, roof_h, d + 2.0 * EAVE), color, ends)
		for zc in [z0 + WALL * 0.5, z1 - WALL * 0.5]:
			shell.gable(LowPoly.at(_dressing.on_ground(Vector2(mid.x, zc), wall_h)), Vector3(w + 2.0 * EAVE - 0.1, roof_h - 0.08, WALL), wall_color)
	else:
		# A gable's ridge lies along its own z: a quarter turn lays it east-west.
		shell.gable(LowPoly.at(_dressing.on_ground(mid, wall_h), PI * 0.5), Vector3(d + 2.0 * EAVE, roof_h, w + 2.0 * EAVE), color, ends)
		for xc in [x0 + WALL * 0.5, x1 - WALL * 0.5]:
			shell.gable(LowPoly.at(_dressing.on_ground(Vector2(xc, mid.y), wall_h), PI * 0.5), Vector3(d + 2.0 * EAVE - 0.1, roof_h - 0.08, WALL), wall_color)
	shell.blocks_camera = was


# Tie beams across the shorter span, `count` of them, drawn only.
func tie_beams(count: int) -> void:
	var across_x := (x1 - x0) <= (z1 - z0)
	# A finger under an open front's plate, whose end it runs into.
	var top := wall_h - TIE_DROP - 0.03
	for i in count:
		var t := (i + 1.0) / (count + 1.0)
		if across_x:
			var z := lerpf(iz0(), iz1(), t)
			drawn(fit, ix0() - 0.05, z - TIE * 0.5, ix1() + 0.05, z + TIE * 0.5, top - TIE, top, trim)
		else:
			var x := lerpf(ix0(), ix1(), t)
			drawn(fit, x - TIE * 0.5, iz0() - 0.05, x + TIE * 0.5, iz1() + 0.05, top - TIE, top, trim)


# The floor: drawn, never solid, its edges tucked under the walls.
func floor_slab(color: Color) -> void:
	drawn(fit, x0 + WALL * 0.5, z0 + WALL * 0.5, x1 - WALL * 0.5, z1 - WALL * 0.5, -FLOOR_SINK, FLOOR_LIFT, color, color.lightened(0.05))


# An inside wall along a line of the map from (ax, az) to (bx, bz), which
# must run north-south or east-west. `doors` is a list of [where, width]:
# where is the doorway's middle along the wall (a map z on a north-south wall,
# a map x on an east-west one).
func partition(ax: float, az: float, bx: float, bz: float, doors: Array = [], color: Variant = null) -> void:
	var was := shell.blocks_camera
	shell.blocks_camera = _hides_the_camera()
	var c: Color = color if color != null else wall_color.lightened(0.04)
	var along_z := absf(bx - ax) < 0.01
	var from := minf(az, bz) if along_z else minf(ax, bx)
	var to := maxf(az, bz) if along_z else maxf(ax, bx)
	var line := ax if along_z else az
	var cuts: Array = []
	for door in doors:
		cuts.append([float(door[0]) - float(door[1]) * 0.5, float(door[0]) + float(door[1]) * 0.5])
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	var cursor := from
	for cut in cuts:
		_inner(along_z, line, cursor, cut[0], 0.0, wall_h, c, 0.0)
		_inner(along_z, line, maxf(from, cut[0] - 0.12), minf(to, cut[1] + 0.12), DOOR_HEIGHT, DOOR_HEIGHT + BEAM, trim, PROUD)
		_inner(along_z, line, cut[0], cut[1], DOOR_HEIGHT + BEAM, wall_h, c, 0.0)
		cursor = cut[1]
	_inner(along_z, line, cursor, to, 0.0, wall_h, c, 0.0)
	shell.blocks_camera = was


func _inner(along_z: bool, line: float, a: float, c: float, y_from: float, y_to: float, color: Color, grow: float) -> void:
	if c - a < 0.02:
		return
	var half := PARTITION * 0.5 + grow
	if along_z:
		box(shell, line - half, a, line + half, c, y_from, y_to, color)
	else:
		box(shell, a, line - half, c, line + half, y_from, y_to, color)


# A window: a pane through an outside wall, proud of both its faces, added to
# `panes` (a glow builder: lit at night). `where` is its middle along the wall.
func pane(panes: LowPoly, side: String, where: float, sill: float, width: float, height: float) -> void:
	var lo := where - width * 0.5
	var hi := where + width * 0.5
	var c := ZoneProps.WINDOW_LIT
	match side:
		"s":
			box(panes, lo, z0 - PROUD, hi, z0 + WALL + PROUD, sill, sill + height, c)
		"n":
			box(panes, lo, z1 - WALL - PROUD, hi, z1 + PROUD, sill, sill + height, c)
		"w":
			box(panes, x0 - PROUD, lo, x0 + WALL + PROUD, hi, sill, sill + height, c)
		"e":
			box(panes, x1 - WALL - PROUD, lo, x1 + PROUD, hi, sill, sill + height, c)


# A timber post from the ground to the wall top (the corner of an open front).
func post(x: float, z: float, size: float = 0.3) -> void:
	box(shell, x - size * 0.5, z - size * 0.5, x + size * 0.5, z + size * 0.5, 0.0, wall_h - TIE_DROP, trim)


# --- Furniture ----------------------------------------------------------------

# A counter over a map rectangle: a body's height to lean on, a wider top.
func counter(ax: float, az: float, bx: float, bz: float, color: Color = ZoneProps.TIMBER_PALE) -> void:
	box(fit, ax, az, bx, bz, 0.0, 1.0, color)
	var lo := Vector2(minf(ax, bx), minf(az, bz)) - Vector2(0.06, 0.06)
	var hi := Vector2(maxf(ax, bx), maxf(az, bz)) + Vector2(0.06, 0.06)
	drawn(fit, lo.x, lo.y, hi.x, hi.y, 1.0, 1.07, trim, trim.lightened(0.12))


# A table over a map rectangle: the top is what stands in the way.
func table(ax: float, az: float, bx: float, bz: float, color: Color = ZoneProps.TIMBER_PALE) -> void:
	box(fit, ax, az, bx, bz, 0.70, 0.78, color, color.lightened(0.08))
	var lo := Vector2(minf(ax, bx), minf(az, bz)) + Vector2(0.1, 0.1)
	var hi := Vector2(maxf(ax, bx), maxf(az, bz)) - Vector2(0.1, 0.1)
	for leg in [Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(lo.x, hi.y)]:
		drawn(fit, leg.x - 0.05, leg.y - 0.05, leg.x + 0.05, leg.y + 0.05, 0.0, 0.70, trim)


# A bench over a map rectangle (its long side is its seat).
func bench(ax: float, az: float, bx: float, bz: float) -> void:
	box(fit, ax, az, bx, bz, 0.38, 0.45, ZoneProps.TIMBER_PALE)
	var lo := Vector2(minf(ax, bx), minf(az, bz))
	var hi := Vector2(maxf(ax, bx), maxf(az, bz))
	if hi.x - lo.x >= hi.y - lo.y:
		for x in [lo.x + 0.2, hi.x - 0.2]:
			drawn(fit, x - 0.04, lo.y + 0.03, x + 0.04, hi.y - 0.03, 0.0, 0.38, trim)
	else:
		for z in [lo.y + 0.2, hi.y - 0.2]:
			drawn(fit, lo.x + 0.03, z - 0.04, hi.x - 0.03, z + 0.04, 0.0, 0.38, trim)


# A bed over a map rectangle, its pillow at the `head` end ("n", "s", "e", "w").
func bed(ax: float, az: float, bx: float, bz: float, head: String, blanket: Color) -> void:
	var lo := Vector2(minf(ax, bx), minf(az, bz))
	var hi := Vector2(maxf(ax, bx), maxf(az, bz))
	box(fit, lo.x, lo.y, hi.x, hi.y, 0.0, 0.36, trim)
	drawn(fit, lo.x + 0.06, lo.y + 0.06, hi.x - 0.06, hi.y - 0.06, 0.36, 0.5, blanket)
	var p_lo := lo + Vector2(0.14, 0.14)
	var p_hi := hi - Vector2(0.14, 0.14)
	match head:
		"n":
			p_lo.y = hi.y - 0.55
		"s":
			p_hi.y = lo.y + 0.55
		"e":
			p_lo.x = hi.x - 0.55
		"w":
			p_hi.x = lo.x + 0.55
	drawn(fit, p_lo.x, p_lo.y, p_hi.x, p_hi.y, 0.5, 0.62, ZoneProps.CANVAS)


# A set of shelves over a map rectangle, `height` tall: a carcass, and boards
# that stand proud of it.
func shelves(ax: float, az: float, bx: float, bz: float, height: float) -> void:
	var lo := Vector2(minf(ax, bx), minf(az, bz))
	var hi := Vector2(maxf(ax, bx), maxf(az, bz))
	box(fit, lo.x, lo.y, hi.x, hi.y, 0.0, height, trim.darkened(0.15))
	var boards := maxi(2, int(height / 0.55))
	for i in boards:
		var y := 0.35 + (height - 0.5) * i / maxf(1.0, boards - 1.0)
		drawn(fit, lo.x - PROUD, lo.y - PROUD, hi.x + PROUD, hi.y + PROUD, y, y + 0.05, ZoneProps.TIMBER_PALE)


# A chest over a map rectangle.
func chest(ax: float, az: float, bx: float, bz: float) -> void:
	box(fit, ax, az, bx, bz, 0.0, 0.55, ZoneProps.TIMBER)
	var lo := Vector2(minf(ax, bx), minf(az, bz)) - Vector2(0.03, 0.03)
	var hi := Vector2(maxf(ax, bx), maxf(az, bz)) + Vector2(0.03, 0.03)
	drawn(fit, lo.x, lo.y, hi.x, hi.y, 0.55, 0.66, ZoneProps.IRON)


# A rug: drawn on the floor, a finger's width proud of it.
func rug(ax: float, az: float, bx: float, bz: float, color: Color) -> void:
	drawn(fit, ax, az, bx, bz, FLOOR_LIFT, FLOOR_LIFT + 0.025, color, color.lightened(0.05))


# A hearth against the inside of a wall: two stone cheeks round an open
# mouth, a mantel, and a chimney breast that goes up through the roof to
# `top`; its fire goes into `fire` (a glow builder). `where` is the middle of
# the mouth along the wall, `side` the wall it stands on.
func hearth(fire: LowPoly, side: String, where: float, width: float, top: float) -> void:
	var depth := 0.9
	var cheek := 0.35
	var lo := where - width * 0.5
	var hi := where + width * 0.5
	var stone := ZoneProps.STONE_DARK
	var r := _on_wall(side, lo, lo + cheek, 0.0, depth)
	box(fit, r[0], r[1], r[2], r[3], 0.0, 1.5, stone)
	r = _on_wall(side, hi - cheek, hi, 0.0, depth)
	box(fit, r[0], r[1], r[2], r[3], 0.0, 1.5, stone)
	# The hearthstone, and the fire on it.
	r = _on_wall(side, lo + cheek, hi - cheek, 0.05, depth - 0.05)
	drawn(fit, r[0], r[1], r[2], r[3], 0.0, 0.18, stone.darkened(0.2))
	r = _on_wall(side, lo + cheek + 0.15, hi - cheek - 0.15, 0.2, depth - 0.25)
	box(fire, r[0], r[1], r[2], r[3], 0.18, 0.62, ZoneProps.FLAME)
	# The mantel is wider than the cheeks and the breast narrower; both reach
	# into the wall behind, so neither shares a face with it.
	r = _on_wall(side, lo - 0.06, hi + 0.06, -0.1, depth + 0.06)
	drawn(fit, r[0], r[1], r[2], r[3], 1.5, 1.72, stone.lightened(0.08))
	r = _on_wall(side, lo + 0.18, hi - 0.18, -0.1, depth - 0.18)
	drawn(fit, r[0], r[1], r[2], r[3], 1.72, top, stone)


# A map rectangle against the inside of a wall: from `a_lo` to `a_hi` along
# it, and from `d_lo` to `d_hi` into the room from its inside face (a negative
# depth reaches into the wall). Returns [ax, az, bx, bz].
func _on_wall(side: String, a_lo: float, a_hi: float, d_lo: float, d_hi: float) -> Array:
	match side:
		"n":
			return [a_lo, iz1() - d_hi, a_hi, iz1() - d_lo]
		"s":
			return [a_lo, iz0() + d_lo, a_hi, iz0() + d_hi]
		"e":
			return [ix1() - d_hi, a_lo, ix1() - d_lo, a_hi]
		_:
			return [ix0() + d_lo, a_lo, ix0() + d_hi, a_hi]
