class_name BodyFloor
extends RefCounted

# The floor under a player's body among the scenery, its width counted, by the
# server's rule (server repo world/terrain.rs `body_floor` and what it asks).
# player.gd asks it every physics frame and the server asks its own every tick:
# where the two disagree the body is pulled about. Nothing is kept here; the
# ground and the scenery come in with each question. A scene with no terrain has
# its ground at 0 and no plate.

# How near its feet a top must be for a body to be standing on it (terrain.rs
# `DECK_EPS`).
const DECK_EPS := 0.02
# How far under a top a body has come down past it: the obstacle file's own
# millimetre.
const PAST_A_TOP := 0.001
# How many tops a body in the air is let down past, at most, on its way to one
# it rests on (obstacles.rs `PLACE_STEPS`).
const LANDING_STEPS := 16


# The ground under a world point.
static func ground_of(terrain: TerrainMesh, x: float, z: float) -> float:
	if terrain == null:
		return 0.0
	return terrain.height_at(x - terrain.global_position.x, z - terrain.global_position.z) \
			+ terrain.global_position.y


# Whether a world point is on the plate: within the terrain mesh's extent, its
# edge included (the server's `Terrain::on_plate`).
static func on_plate(terrain: TerrainMesh, x: float, z: float) -> bool:
	if terrain == null:
		return false
	var extent: float = terrain.grid_size * terrain.cell_size
	var lx := x - terrain.global_position.x + extent * 0.5
	var lz := z - terrain.global_position.z + extent * 0.5
	return lx >= 0.0 and lx <= extent and lz >= 0.0 and lz <= extent


# The floor under a point, for what can come to one no higher than `max_y`: the
# ground, or the top of a piece of scenery (terrain.rs `support`).
static func support(terrain: TerrainMesh, scenery: ZoneObstacles, at: Vector2, max_y: float) -> float:
	var ground := ground_of(terrain, at.x, at.y)
	var top := scenery.stand_top(at, max_y)
	return ground if is_nan(top) else maxf(ground, top)


# The floor of a body over `at` whose feet are at `y`, stepping up `up`: the lowest
# it has room to come down to. That is the one under its middle, or a higher top its
# rim is over where it does not fit beside it: between two crates half a body apart
# there is no floor for it, so it runs from one to the other, and a jump comes down
# on them. `has_room` is asked from each height where a top near it comes into its
# way to the next, and a top within a step of the floor asked for is in nobody's way
# there. And it has room standing there, asked as the next frame will ask it: on its
# way down a top a hair more than a step over the floor is no wall to it
# (`ZoneObstacles.over_floor`'s slack), on its feet there it is one. Where the body
# has room to come down to none of them, the highest.
static func under(terrain: TerrainMesh, scenery: ZoneObstacles, at: Vector2, y: float, up: float) -> float:
	var floor_y := support(terrain, scenery, at, y + up)
	var over := floor_y + ZoneObstacles.STEP_UP
	var rim := scenery.rim_tops(at, ZoneObstacles.BODY_RADIUS, over, y + up)
	if rim.is_empty():
		return floor_y
	# What a push could bring it against stands within a body's width.
	var in_its_way := scenery.rim_tops(at, 2.0 * ZoneObstacles.BODY_RADIUS, over,
			y + ZoneObstacles.OVER_SLACK)
	if _comes_down_to(terrain, scenery, at, y, floor_y, in_its_way):
		return floor_y
	for i in range(rim.size() - 1, -1, -1):
		if _comes_down_to(terrain, scenery, at, y, rim[i], in_its_way):
			return rim[i]
	return rim[0]


# The floor a body over `at` with its feet at `y` comes to, in the air or by a step
# (`under`), which is one it rests on: a top the body would be let down from in its
# next frame (`under`, asked from that top) is no landing and no footing, and it goes
# on past it to where it would be let down to (terrain.rs `landing_floor`, which
# `body_footing` takes too). The two can differ: on its way down a body headed for
# the ground is stopped by the side of a top that one headed for a tread just under
# it steps over, so the tread is where it would come to; standing on the tread it
# has that top a step over its feet, no wall, and room to come down.
static func landing(terrain: TerrainMesh, scenery: ZoneObstacles, at: Vector2, y: float, up: float) -> float:
	var floor_y := under(terrain, scenery, at, y, up)
	# (Lower every time, and there are only so many tops under a rim.)
	for _i in LANDING_STEPS:
		var rests_on := under(terrain, scenery, at, floor_y, DECK_EPS)
		if not (rests_on < floor_y - DECK_EPS):
			break
		floor_y = rests_on
	return floor_y


# Whether a body over `at` has room from `y` all the way down to `to`, past the
# tops in its way (the highest first): from its own height, then from just past
# each, as far as the next; and on its feet at the end of it.
static func _comes_down_to(terrain: TerrainMesh, scenery: ZoneObstacles, at: Vector2, y: float, to: float,
		in_its_way: PackedFloat32Array) -> bool:
	var from := maxf(y, to)
	for top in in_its_way:
		if top <= to + ZoneObstacles.STEP_UP:
			break
		if not has_room(terrain, scenery, at, ZoneObstacles.over_floor(from, to), top, to):
			return false
		from = top - PAST_A_TOP
	return has_room(terrain, scenery, at, ZoneObstacles.over_floor(from, to), to, to) \
			and has_room(terrain, scenery, at, Vector2(to, ZoneObstacles.STEP_UP), to, to)


# Whether a body over `at` filling `span`, on its way to `floor_y`, has room as far
# down as `next` among what stands there, or a push off what its rim is over makes
# it some: on the plate, over ground no higher than that or a step over the floor,
# and with room for its head there.
static func has_room(terrain: TerrainMesh, scenery: ZoneObstacles, at: Vector2, span: Vector2, next: float,
		floor_y: float) -> bool:
	var room := scenery.room_at(at, ZoneObstacles.BODY_RADIUS, span)
	if room == at:
		return true
	if is_nan(room.x) \
			or ground_of(terrain, room.x, room.y) > maxf(next, floor_y + ZoneObstacles.STEP_UP):
		return false
	if on_plate(terrain, at.x, at.y) and not on_plate(terrain, room.x, room.y):
		return false
	return not head_meets(scenery, floor_y, room,
		support(terrain, scenery, room, floor_y + ZoneObstacles.STEP_UP))


# Whether a body with its feet at `from_y` that comes up onto a floor at `to_y`
# over `to` has its head in the underside of something there (terrain.rs
# `head_meets_underside`).
static func head_meets(scenery: ZoneObstacles, from_y: float, to: Vector2, to_y: float) -> bool:
	if to_y <= from_y:
		return false
	var hangs := scenery.ceiling(to, ZoneObstacles.BODY_RADIUS, from_y + ZoneObstacles.BODY_HEIGHT)
	return not is_nan(hangs) and to_y + ZoneObstacles.BODY_HEIGHT > hangs


# How high a body over `at` with its feet at `y` that would rise to `want_y` comes:
# no higher than its head has room for under what hangs over it (terrain.rs
# `rise_to`).
static func rise_to(scenery: ZoneObstacles, at: Vector2, y: float, want_y: float) -> float:
	if scenery == null:
		return want_y
	var hangs := scenery.ceiling(at, ZoneObstacles.BODY_RADIUS, y + ZoneObstacles.BODY_HEIGHT)
	return want_y if is_nan(hangs) else minf(want_y, maxf(hangs - ZoneObstacles.BODY_HEIGHT, y))
