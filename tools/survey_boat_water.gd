extends SceneTree
# Where a boat can go (docs/design/vehicles.md): a survey of the
# zone's waters for one boat kind, read through the client's own copy of the
# rule a boat floats by (scripts/vehicle_step.gd, `afloat_at`), over the
# scene's ground, the layout's waters and rivers and the shipped obstacle file.
#
# For every river it walks the line from the source down, a boat lying along
# it at every STEP metres, and prints each stretch a boat floats on and each
# it does not, with why not: no water, too shallow under its middle, a rapid
# (the surface falls more steeply than a boat rides), its hull over a shoal or
# across a step in the water, or a solid in it (a pier, a bridge too low).
# For every still water it says whether a boat floats at its middle.
#
# It answers "can a rowboat get from the Meeting Pool to the Town Mere" before
# anyone rows it, and names the bridges a boat does not fit under. What it
# cannot see: the server also wants every point under the hull to be water a
# swimmer reaches from the town (its flight map), which the client does not
# hold; inside the zone's two basins that is all the water there is.
#
# Run from the client repo root (map coordinates in what it prints: x east,
# the second number north):
#   godot --headless --path . -s tools/survey_boat_water.gd
#   godot --headless --path . -s tools/survey_boat_water.gd -- rowboat

const Exporter := preload("res://tools/export_terrain.gd")
# How far apart along a river's line a boat is laid, m.
const STEP := 2.0

var _terrain: Dictionary
var _world: VehicleStep.World
var _solids: ZoneObstacles


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind_id: String = args[0] if not args.is_empty() else "rowboat"
	var kind: Dictionary = VehicleDefinitions.kind(kind_id)
	if kind.is_empty() or not VehicleDefinitions.is_boat(kind):
		printerr("'%s' is no boat kind." % kind_id)
		quit(2)
		return
	var solids := ZoneObstacles.load_file()
	if solids == null:
		printerr("The obstacle file does not load.")
		quit(2)
		return
	_solids = solids
	_terrain = Exporter.read_scene("res://scenes/world.tscn")
	if _terrain.has("error"):
		printerr("The world scene does not read: %s" % _terrain["error"])
		quit(2)
		return
	var ground := func(x: float, z: float) -> float:
		return Exporter.ground_at(_terrain, x, z)
	var water := func(x: float, z: float) -> float:
		return ZoneLayout.water_level_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z))
	var current := func(x: float, z: float) -> Vector2:
		return ZoneLayout.to_world_xz(
				ZoneLayout.current_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z)))
	var grade := func(x: float, z: float) -> float:
		return ZoneLayout.water_grade_over(ZoneLayout.to_map_xz(Vector2(x, z)), ground.call(x, z))
	_world = VehicleStep.World.new(ground, water, solids, current, grade)

	print("Where a %s floats (draft %.2f m, %.1f m from its base to its top; a boat rides no surface steeper than %.2f):"
			% [kind["name"], float(kind["draft"]), float(kind["top"]), VehicleStep.BOAT_MAX_GRADE])
	print("")
	for w in ZoneLayout.WATERS:
		var at: Vector2 = ZoneLayout.to_world_xz(w["center"])
		var why := _why_not(kind, Vector3(at.x, 0.0, at.y), 0.0)
		print("%s (level %.1f): %s at its middle" % [w["name"], float(w["level"]), "a boat floats" if why == "" else "no boat (" + why + ")"])
	print("")
	for river in ZoneLayout.RIVERS:
		_survey(kind, river)
	quit(0)


# One river, source to mouth: the stretches a boat lying along the line
# floats on, and the ones it does not.
func _survey(kind: Dictionary, river: Dictionary) -> void:
	var points: Array = river["points"]
	var along := 0.0
	var total := 0.0
	for i in range(points.size() - 1):
		total += (points[i + 1]["at"] as Vector2).distance_to(points[i]["at"])
	print("%s (%.0f m, %d points, falling %.1f m):" % [river["name"], total, points.size(),
			float(points[0]["level"]) - float(points[points.size() - 1]["level"])])
	# Each stretch: [why ("" afloat), from (m along), to, where it began (map)]
	var stretches: Array = []
	var afloat_m := 0.0
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]["at"]
		var b: Vector2 = points[i + 1]["at"]
		var length := a.distance_to(b)
		var d := (b - a) / length
		var world_d := ZoneLayout.to_world_xz(d)
		var yaw := atan2(-world_d.x, -world_d.y)
		var s := 0.0
		while s < length:
			var p := a + d * s
			var wp := ZoneLayout.to_world_xz(p)
			var why := _why_not(kind, Vector3(wp.x, 0.0, wp.y), yaw)
			if stretches.is_empty() or stretches[stretches.size() - 1][0] != why:
				stretches.append([why, along + s, along + s, p])
			# The last sample of a leg stands for what is left of the leg,
			# not a whole step past its end.
			var piece := minf(STEP, length - s)
			stretches[stretches.size() - 1][2] = along + s + piece
			if why == "":
				afloat_m += piece
			s += STEP
		along += length
	for st in stretches:
		var p: Vector2 = st[3]
		print("  %5.0f to %5.0f m  from map (%.0f, %.0f)  %s" % [st[1], minf(st[2], total), p.x, p.y,
				"afloat" if st[0] == "" else "no boat: " + st[0]])
	print("  a boat floats on %.0f of its %.0f m" % [minf(afloat_m, total), total])
	print("")


# Why no boat of `kind` lies at `pos` heading `yaw`, or "" when one does.
func _why_not(kind: Dictionary, pos: Vector3, yaw: float) -> String:
	if not VehicleStep.afloat_at(_world, kind, pos, yaw).is_empty():
		return ""
	var level := _world.water_level(pos.x, pos.z)
	if level == -INF:
		return "no water"
	var draft := float(kind["draft"])
	var depth := level - _world.ground(pos.x, pos.z)
	if depth < draft:
		return "too shallow (%.2f m under its middle)" % depth
	var fall := _world.water_grade(pos.x, pos.z)
	if fall > VehicleStep.BOAT_MAX_GRADE:
		return "a rapid (the surface falls %.2f)" % fall
	if VehicleStep.water_under(_world, kind, pos, yaw) == -INF:
		# Which of the hull's points it is, and what is wrong there.
		var worst := ""
		for c in kind["hull"]:
			var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
			var r := float(c[2])
			for s: Vector2 in [at, Vector2(at.x + r, at.y), Vector2(at.x - r, at.y), Vector2(at.x, at.y + r), Vector2(at.x, at.y - r)]:
				var here := _world.water_level(s.x, s.y)
				if here == -INF:
					worst = "its hull over dry ground"
				elif here - _world.ground(s.x, s.y) < draft and worst == "":
					worst = "its hull over a shoal (%.2f m of water)" % (here - _world.ground(s.x, s.y))
				elif _world.water_grade(s.x, s.y) > VehicleStep.BOAT_MAX_GRADE and worst == "":
					worst = "its hull on a rapid (the surface falls %.2f)" % _world.water_grade(s.x, s.y)
				elif absf(here - level) > VehicleStep.WATER_LEVEL_TOLERANCE \
						+ VehicleStep.BOAT_MAX_GRADE * s.distance_to(Vector2(pos.x, pos.z)) and worst == "":
					worst = "its hull across a step in the water (%.2f m)" % absf(here - level)
		return worst if worst != "" else "its hull not on one stretch of water"
	return _what_is_in_it(kind, Vector3(pos.x, level - draft, pos.z), yaw, level)


# What stands in a boat's hull riding at `pos`: how many solids, and how the
# nearest to the water lies against it (standing in the water, or hanging
# over it with its underside so far over the surface; a boat needs its top's
# height over the water clear).
func _what_is_in_it(kind: Dictionary, pos: Vector3, yaw: float, level: float) -> String:
	var needs := float(kind["top"]) - float(kind["draft"])
	var found := {}
	for c in kind["hull"]:
		var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
		var r := float(c[2])
		for f in VehicleStep.span_feet(kind, pos.y):
			for i in _solids.walk_near_span(at, r, Vector2(f, 0.0)):
				if _solids._blocks(i, at, r - ZoneObstacles.FREE_SLACK):
					found[i] = true
	if found.is_empty():
		# Nothing in the hull: then a solid under the water that a swimmer at
		# the surface could not pass over (a boat goes nowhere a swimmer
		# could not).
		var sunken := {}
		var feet := level - ZoneLayout.FLOAT_DRAFT
		for c in kind["hull"]:
			var at := VehicleDefinitions.to_world(pos, yaw, c[0], c[1])
			var r := float(c[2])
			for i in _solids.walk_near_span(at, r, Vector2(feet, 0.0)):
				if _solids._blocks(i, at, r - ZoneObstacles.FREE_SLACK):
					sunken[i] = true
		if not sunken.is_empty():
			var highest := -INF
			for i in sunken:
				highest = maxf(highest, _solids.top_of(i))
			return "%d solid(s) under the water a swimmer could not pass over, the highest %.2f m under the surface" \
				% [sunken.size(), level - highest]
		return "a solid in its hull"
	var standing := 0
	var lowest_over := INF
	for i in found:
		var under: float = _solids.base_of(i) - level
		if under <= 0.0:
			standing += 1
		else:
			lowest_over = minf(lowest_over, under)
	if standing > 0:
		return "%d solid(s) in its hull, %d standing in the water (a pier, a rock, a bank's masonry)" % [found.size(), standing]
	return "%d solid(s) over it, the lowest %.2f m over the water (a boat needs %.2f m clear)" % [found.size(), lowest_over, needs]
