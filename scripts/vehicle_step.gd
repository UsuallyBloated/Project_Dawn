class_name VehicleStep
extends RefCounted

# The client's copy of the step a vehicle takes (docs/design/vehicles.md, the
# server's world/vehicles.rs `step_air` and `step_water`), so the vehicle a
# driver sees under them stops where the server will stop it: at a wall, at a
# cliff, under a bridge, on a roof; a boat at the shallows, at a pier, at the
# head of a rapid. The server's answer is the rule; this is the prediction,
# and where the two differ the driver's reconciler (scripts/vehicle_driver.gd)
# brings the vehicle to the server's word.
#
# One thing only the server holds: the flight map (where an air vehicle may
# fly: inside the zone's walls; and which water a swimmer reaches from the
# town, the only water a boat lies on). At the zone's edge the server holds a
# vehicle this copy would let on, and the reconciler holds it there too.
#
# The hull is a few circles in the vehicle's own frame (-z ahead, +x to its
# right), each as tall as the kind's top. It moves whole or not at all: the
# move and the turn together are tried first, then the move along x alone and
# along z alone (it slides along a wall or a bank), then the turn in place,
# then the same moves without the turn, then it holds.
#
# A boat rides with its base the kind's draft under the surface of the water
# its middle is over, wherever every point its hull is read at has water that
# deep and that gentle under it; a river's current carries it.
#
# Held to the server's by tools/check_constant_lockstep.gd (the numbers) and
# tools/check_vehicle_step.gd (the answers: the server's own steps over a
# small scenery, replayed through this file).
# Pure (no nodes, no autoloads): a `World` is whatever answers the three
# questions the step asks.

# A step is tested in pieces no longer than this many of the hull's smallest
# radius, at most this many of them (the server's load check holds every
# kind's fastest tick inside them).
const SWEEP_PIECE := 1.5
const MAX_SWEEP_PIECES := 4
# One server tick, s: the step the server takes (`step_air`), and the unit the
# rise slack below is measured in.
const TICK_SECS := 0.05
# A step may rise onto ground this much higher than its reach, m, in a tick's
# step; a shorter step (a rendered frame's) gets the same share of it, so the
# steepest ground a hull is lifted up is the same whatever the frame rate.
const RISE_SLACK := 0.05
# How far under an underside a hull's top stops, m.
const CEILING_GAP := 0.01
# The highest a vehicle's base may be over the floor under its hull, m, and
# the highest it may be at all.
const MAX_HEIGHT := 120.0
const FLY_CEILING := 1000.0
# Nobody gets off a vehicle whose base is higher than this over its floor, m.
const LAND_HEIGHT := 3.0
# How far the water's level under any part of a boat's hull may be from the
# level under its middle, m, over and above what a navigable surface falls in
# between: a hull rides over a small step in the water and never lies across a
# large one.
const WATER_LEVEL_TOLERANCE := 0.3
# The steepest water a boat lies on, metres the surface falls for each metre
# along: a rapid, a chute or a fall is a wall to a boat.
const BOAT_MAX_GRADE := 0.05


# The world a hull moves through: the ground, the water standing over it (how
# it runs and how steeply it falls, where it is a river) and the solids on it.
class World extends RefCounted:
	var obstacles: ZoneObstacles = null
	var _ground: Callable
	var _water: Callable
	var _current: Callable
	var _grade: Callable

	# `ground` answers (x, z) -> the ground's height; `water` answers
	# (x, z) -> the level of the water over it, -INF where it is dry. A world
	# with rivers also gives `current`, (x, z) -> the current there as a
	# Vector2 of world x and z in metres a second, and `grade`, (x, z) -> how
	# steeply the surface falls there; without them the water is still.
	func _init(ground: Callable, water: Callable, solids: ZoneObstacles = null,
			current: Callable = Callable(), grade: Callable = Callable()) -> void:
		_ground = ground
		_water = water
		obstacles = solids
		_current = current
		_grade = grade

	func ground(x: float, z: float) -> float:
		return _ground.call(x, z)

	func water_level(x: float, z: float) -> float:
		return _water.call(x, z)

	func current(x: float, z: float) -> Vector2:
		return _current.call(x, z) if _current.is_valid() else Vector2.ZERO

	func water_grade(x: float, z: float) -> float:
		return _grade.call(x, z) if _grade.is_valid() else 0.0

	# The floor under (x, z) for a body in the air whose feet are at `y`: the
	# ground, or the top of a standable solid there no higher than the feet.
	# The server's `Terrain::support` asked with no step up.
	func support(x: float, z: float, y: float) -> float:
		var g := ground(x, z)
		if obstacles != null:
			var top := obstacles.stand_top(Vector2(x, z), y)
			if not is_nan(top) and top > g:
				return top
		return g


# The zone as the game holds it: the terrain mesh's ground, the layout's
# waters and the shared obstacle file. A null terrain is a floor at 0.
static func zone_world(terrain: TerrainMesh, solids: ZoneObstacles) -> World:
	var ground := func(x: float, z: float) -> float:
		if terrain == null:
			return 0.0
		return terrain.height_at(x - terrain.global_position.x, z - terrain.global_position.z) \
				+ terrain.global_position.y
	var water := func(x: float, z: float) -> float:
		if terrain == null:
			return -INF
		return ZoneLayout.water_level_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z))
	var current := func(x: float, z: float) -> Vector2:
		if terrain == null:
			return Vector2.ZERO
		return ZoneLayout.to_world_xz(
				ZoneLayout.current_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z)))
	var grade := func(x: float, z: float) -> float:
		if terrain == null:
			return 0.0
		return ZoneLayout.water_grade_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z))
	return World.new(ground, water, solids, current, grade)


# An angle wrapped into [-PI, PI), as the server keeps a heading.
static func wrap_angle(a: float) -> float:
	return fposmod(a + PI, TAU) - PI


static func _min_radius(kind: Dictionary) -> float:
	var r := INF
	for c in kind["hull"]:
		r = minf(r, float(c[2]))
	return r


static func _max_offset(kind: Dictionary) -> float:
	var far := 0.0
	for c in kind["hull"]:
		far = maxf(far, Vector2(c[0], c[1]).length())
	return far


# Whether turning moves any part of the hull (a single circle on the middle
# turns in place).
static func _turn_sweeps(kind: Dictionary) -> bool:
	for c in kind["hull"]:
		if float(c[0]) != 0.0 or float(c[1]) != 0.0:
			return true
	return false


# The feet heights of the body-height pieces a hull with its base at `base`
# is tested over, stacked to the kind's top (the last ending exactly there).
static func span_feet(kind: Dictionary, base: float) -> PackedFloat32Array:
	var top := float(kind["top"])
	var n := maxi(int(ceil(top / ZoneObstacles.BODY_HEIGHT)), 1)
	var out := PackedFloat32Array()
	for k in n:
		out.append(minf(base + k * ZoneObstacles.BODY_HEIGHT, base + top - ZoneObstacles.BODY_HEIGHT))
	return out


# The floor under a point of an air vehicle whose base is at `y`: the ground,
# a standable top under it, or the surface of the water there.
static func air_floor(world: World, x: float, z: float, y: float) -> float:
	return maxf(world.support(x, z, y), world.water_level(x, z))


# The floor under the whole hull: the highest floor under the middle and four
# rim points of each of its circles.
static func hull_floor(world: World, kind: Dictionary, pos: Vector3, yaw: float) -> float:
	var floor_y := -INF
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		var r := float(c[2])
		floor_y = maxf(floor_y, air_floor(world, at.x, at.y, pos.y))
		floor_y = maxf(floor_y, air_floor(world, at.x + r, at.y, pos.y))
		floor_y = maxf(floor_y, air_floor(world, at.x - r, at.y, pos.y))
		floor_y = maxf(floor_y, air_floor(world, at.x, at.y + r, pos.y))
		floor_y = maxf(floor_y, air_floor(world, at.x, at.y - r, pos.y))
	return floor_y


# Whether no solid stands in the hull: every circle, from its base to the
# kind's top.
static func hull_clear_of_solids(world: World, kind: Dictionary, pos: Vector3, yaw: float) -> bool:
	if world.obstacles == null:
		return true
	var feet := span_feet(kind, pos.y)
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		for f in feet:
			if not world.obstacles.is_free_at(at, float(c[2]), Vector2(f, 0.0)):
				return false
	return true


# The floor at a point with nothing that stands on the ground counted: the
# ground or, over water, the surface. The server's `open_floor`.
static func _open_floor(world: World, x: float, z: float) -> float:
	return maxf(world.ground(x, z), world.water_level(x, z))


# A piece of a step, at the height the step began at: the ground and the water
# under every circle no higher than the hull can climb in this step (a cliff
# is climbed, not flown into, and so is the wall where a lower water meets a
# higher one), and no solid in it.
static func _passable(world: World, kind: Dictionary, pos: Vector3, yaw: float, reach: float) -> bool:
	var feet := span_feet(kind, pos.y)
	var tick_reach := float(kind["speed"]) * TICK_SECS
	var limit := pos.y + reach + RISE_SLACK * (reach / tick_reach if tick_reach > 0.0 else 1.0)
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		var r := float(c[2])
		if _open_floor(world, at.x, at.y) > limit \
				or _open_floor(world, at.x + r, at.y) > limit \
				or _open_floor(world, at.x - r, at.y) > limit \
				or _open_floor(world, at.x, at.y + r) > limit \
				or _open_floor(world, at.x, at.y - r) > limit:
			return false
		if world.obstacles != null:
			for f in feet:
				if not world.obstacles.is_free_at(at, r, Vector2(f, 0.0)):
					return false
	return true


# One candidate of a step: the hull moved by (dx, dz) and turned by `turn`,
# then raised or lowered by `rise`. An empty array when any part of the hull
# would meet a solid or a cliff on the way, or find no room between the floor
# and what hangs over it where it ends; else [position, heading].
static func _try_pose(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		dx: float, dz: float, turn: float, rise: float, reach: float) -> Array:
	if dx != 0.0 or dz != 0.0 or turn != 0.0:
		var travel := sqrt(dx * dx + dz * dz) + _max_offset(kind) * absf(turn)
		var pieces := clampi(int(ceil(travel / (SWEEP_PIECE * _min_radius(kind)))), 1, MAX_SWEEP_PIECES)
		for k in range(1, pieces + 1):
			var f := float(k) / float(pieces)
			var piece := Vector3(from.x + dx * f, from.y, from.z + dz * f)
			if not _passable(world, kind, piece, wrap_angle(from_yaw + turn * f), reach):
				return []
	var end := Vector3(from.x + dx, from.y, from.z + dz)
	var end_yaw := wrap_angle(from_yaw + turn)
	# The room where it ends: the floor under the hull, and the highest its
	# base may be (under its ceiling over that floor, which comes down at most
	# a reach a step when the ground falls away; under the zone's; and under
	# anything overhead by the kind's top and a hair).
	var floor_y := hull_floor(world, kind, end, end_yaw)
	var top := minf(maxf(floor_y + MAX_HEIGHT, from.y - reach), FLY_CEILING)
	var kind_top := float(kind["top"])
	if world.obstacles != null:
		for c in kind["hull"]:
			var at := VehicleDefinitions.to_world(end, end_yaw, c[0], c[1])
			var under := world.obstacles.ceiling(at, float(c[2]), from.y + kind_top - CEILING_GAP)
			if not is_nan(under):
				top = minf(top, under - kind_top - CEILING_GAP)
	# A floor that would lift the hull's top into an underside is no step.
	if floor_y > top:
		return []
	var y := maxf(minf(from.y + rise, top), floor_y)
	# Coming down, the hull may meet the side of something that stands under
	# its rim and under none of the points its floor was read at: then it
	# keeps its height.
	if y < from.y and not hull_clear_of_solids(world, kind, Vector3(end.x, y, end.z), end_yaw):
		y = from.y
	return [Vector3(end.x, y, end.z), end_yaw]


# A step of an air vehicle from `from` heading `from_yaw`: moved by `move`
# (its x and z across the ground, its y the rise), turned by `turn`, in a step
# whose reach (the furthest the kind flies in this much time) is `reach`.
# Returns [position, heading]: where the hull may be, the whole of it or
# nothing of it moved.
static func step(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		move: Vector3, turn: float, reach: float) -> Array:
	var moves: Array[Vector2] = [Vector2(move.x, move.z), Vector2(move.x, 0.0), Vector2(0.0, move.z), Vector2.ZERO]
	var turns: Array[float] = [turn]
	if turn != 0.0 and _turn_sweeps(kind):
		turns.append(0.0)
	for t in turns:
		for i in moves.size():
			# A move with one axis at zero is tried once.
			if moves.slice(0, i).has(moves[i]):
				continue
			var got := _try_pose(world, kind, from, from_yaw, moves[i].x, moves[i].y, t, move.y, reach)
			if not got.is_empty():
				return got
	return [from, from_yaw]


# One server tick of an air vehicle, as the server takes it (`step_air`):
# along `dir` (the driver's direction in the world, its length at most 1, the
# vertical its own) at the kind's speed, its heading following `want_yaw` (the
# driver's facing) at the kind's turn rate. Returns [position, heading].
static func step_air(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		dir: Vector3, want_yaw: float, dt: float) -> Array:
	if not (is_finite(dir.x) and is_finite(dir.y) and is_finite(dir.z)):
		dir = Vector3.ZERO
	dir = dir.limit_length(1.0)
	dt = maxf(dt, 0.0) if is_finite(dt) else 0.0
	var reach := float(kind["speed"]) * dt
	return step(world, kind, from, from_yaw, dir * reach, turn_toward(kind, from_yaw, want_yaw, dt), reach)


# The level of water a boat of `kind` may lie on at (x, z), or -INF: at least
# the kind's draft deep, its surface falling no more steeply than
# BOAT_MAX_GRADE. (The server also asks that a swimmer reaches the water from
# the town; this copy holds no map of that.)
static func _navigable(world: World, kind: Dictionary, x: float, z: float) -> float:
	var level := world.water_level(x, z)
	if level == -INF:
		return -INF
	if not (level - world.ground(x, z) >= float(kind["draft"]) and world.water_grade(x, z) <= BOAT_MAX_GRADE):
		return -INF
	return level


# The water a boat's hull lies on at `pos` heading `yaw` (the height is not
# read), when all of it does: the level under its middle, or -INF. Every point
# the hull is read at (its middle, and the middle and four rim points of each
# of its circles) is over navigable water, and the level under each is the
# level under the middle, give or take WATER_LEVEL_TOLERANCE and the most a
# navigable surface falls over the distance between them. The server's
# `water_under`.
static func water_under(world: World, kind: Dictionary, pos: Vector3, yaw: float) -> float:
	if not (is_finite(pos.x) and is_finite(pos.z) and is_finite(yaw)):
		return -INF
	var middle := _navigable(world, kind, pos.x, pos.z)
	if middle == -INF:
		return -INF
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		var r := float(c[2])
		for s: Vector2 in [at, Vector2(at.x + r, at.y), Vector2(at.x - r, at.y), Vector2(at.x, at.y + r), Vector2(at.x, at.y - r)]:
			var level := _navigable(world, kind, s.x, s.y)
			if level == -INF:
				return -INF
			var far := Vector2(s.x - pos.x, s.y - pos.z).length()
			if not (absf(level - middle) <= WATER_LEVEL_TOLERANCE + BOAT_MAX_GRADE * far):
				return -INF
	return middle


# Where a boat rides at `pos`'s place heading `yaw`, when it may be there:
# [position], its base the kind's draft under the surface of the water its
# hull lies on, no solid in it from its base to its top, and none in the way
# of a swimmer at the surface there (a boat goes nowhere a swimmer could
# not); an empty array where no boat lies. The server's `afloat_at`.
static func afloat_at(world: World, kind: Dictionary, pos: Vector3, yaw: float) -> Array:
	var level := water_under(world, kind, pos, yaw)
	if level == -INF:
		return []
	var riding := Vector3(pos.x, level - float(kind["draft"]), pos.z)
	if not hull_clear_of_solids(world, kind, riding, yaw):
		return []
	if not _clear_for_a_swimmer(world, kind, riding, yaw, level):
		return []
	return [riding]


# Whether nothing a swimmer at the surface meets (its feet FLOAT_DRAFT under
# `level`, in the air) stands in any of the hull's circles. The server's
# `clear_for_a_swimmer`.
static func _clear_for_a_swimmer(world: World, kind: Dictionary, pos: Vector3, yaw: float,
		level: float) -> bool:
	if world.obstacles == null:
		return true
	var feet := level - ZoneLayout.FLOAT_DRAFT
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		if not world.obstacles.is_free_at(at, float(c[2]), Vector2(feet, 0.0)):
			return false
	return true


# One candidate of a boat's step: the hull moved by (dx, dz) and turned by
# `turn`. An empty array when at any piece of the way, or where it ends, the
# hull would not be afloat, or when a piece rides a step in the water from
# the piece before it; else [position, heading], riding on the water there.
# The server's `try_water_pose`.
static func _try_water_pose(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		dx: float, dz: float, turn: float) -> Array:
	var flat := sqrt(dx * dx + dz * dz)
	var travel := flat + _max_offset(kind) * absf(turn)
	var pieces := clampi(int(ceil(travel / (SWEEP_PIECE * _min_radius(kind)))), 1, MAX_SWEEP_PIECES)
	# No piece rides a step in the water from the piece before it (the first:
	# from where the hull began): the points a hull is read at leave room
	# between two pieces for a wall of water to stand unseen.
	var most := WATER_LEVEL_TOLERANCE + BOAT_MAX_GRADE * (flat / float(pieces))
	var rode := from.y
	var riding: Array = []
	var heading := from_yaw
	for k in range(1, pieces + 1):
		var f := float(k) / float(pieces)
		heading = wrap_angle(from_yaw + turn * f)
		riding = afloat_at(world, kind, Vector3(from.x + dx * f, from.y, from.z + dz * f), heading)
		if riding.is_empty():
			return []
		var now: float = (riding[0] as Vector3).y
		if not (absf(now - rode) <= most):
			return []
		rode = now
	return [riding[0], heading]


# A step of a boat from `from` heading `from_yaw`: moved across the water by
# `move` (world x and z: the pull and the current together), turned by `turn`.
# Returns [position, heading]: the whole hull moved or nothing of it, by the
# order `step` tries.
static func step_boat(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		move: Vector2, turn: float) -> Array:
	var moves: Array[Vector2] = [move, Vector2(move.x, 0.0), Vector2(0.0, move.y), Vector2.ZERO]
	var turns: Array[float] = [turn]
	if turn != 0.0 and _turn_sweeps(kind):
		turns.append(0.0)
	for t in turns:
		for i in moves.size():
			if moves.slice(0, i).has(moves[i]):
				continue
			var got := _try_water_pose(world, kind, from, from_yaw, moves[i].x, moves[i].y, t)
			if not got.is_empty():
				return got
	return [from, from_yaw]


# One server tick of a boat, as the server takes it (`step_water`): along
# `dir` (the driver's direction in the world, its length at most 1; a boat has
# no up or down, so the vertical is not read) at the kind's speed, carried by
# the river's current where its middle is, its heading following `want_yaw`
# at the kind's turn rate. Returns [position, heading].
static func step_water(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		dir: Vector3, want_yaw: float, dt: float) -> Array:
	var flat := Vector3.ZERO
	if is_finite(dir.x) and is_finite(dir.z):
		flat = Vector3(dir.x, 0.0, dir.z).limit_length(1.0)
	dt = maxf(dt, 0.0) if is_finite(dt) else 0.0
	var reach := float(kind["speed"]) * dt
	var flow := world.current(from.x, from.z)
	var move := Vector2(flat.x * reach + flow.x * dt, flat.z * reach + flow.y * dt)
	return step_boat(world, kind, from, from_yaw, move, turn_toward(kind, from_yaw, want_yaw, dt))


# One server tick of a vehicle of any kind: the step its medium takes (the
# server's `step`).
static func step_tick(world: World, kind: Dictionary, from: Vector3, from_yaw: float,
		dir: Vector3, want_yaw: float, dt: float) -> Array:
	if VehicleDefinitions.is_boat(kind):
		return step_water(world, kind, from, from_yaw, dir, want_yaw, dt)
	return step_air(world, kind, from, from_yaw, dir, want_yaw, dt)


# How far a kind's heading turns toward `want_yaw` in `dt` seconds: the
# shortest way round, at most its turn rate.
static func turn_toward(kind: Dictionary, yaw: float, want_yaw: float, dt: float) -> float:
	if not is_finite(want_yaw):
		return 0.0
	var most := float(kind["turn_rate"]) * dt
	return clampf(wrap_angle(want_yaw - yaw), -most, most)


# How high a vehicle's base is over the floor under its hull: what the server
# asks before it lets anyone off (`LAND_HEIGHT`).
static func height_over_floor(world: World, kind: Dictionary, pos: Vector3, yaw: float) -> float:
	return pos.y - hull_floor(world, kind, pos, yaw)
