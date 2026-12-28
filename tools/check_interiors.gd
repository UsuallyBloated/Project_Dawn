extends SceneTree

# Interiors check: Coldrun's doors and rooms (docs/design/interiors_and_doors.md)
# are written by tools/blender/build_coldrun.py into several files that must
# agree, and with the zone's obstacle data, which the server compiles in:
#
#   DOORS    every door the town's manifest hangs (coldrun.json "doors") stands
#            in exactly one of the obstacle file's doors, and the other way
#            round: a leaf that is drawn and stops nobody, or a doorway shut
#            for good with nothing hung in it to open. Its leaves have models
#            (doors.glb).
#   ROOMS    every building with rooms (insides.json) has them drawn
#            (insides_<part>.glb; an open hall's walls are the building's own),
#            everything that stands in them has a model (indoors.glb, or the art
#            agent's), and every lamp is of a kind the game knows
#            (ZoneInsides.LAMPS).
#   OPEN     what lies open to the air (tools/blender/open_air.py marks it: the
#            fish hall's tables, the forge behind its arches, the towers' heads)
#            is drawn from as far off as it is seen, and nothing else is.
#   REACH    a door is opened from where a body stands: there is room for one
#            before it and behind it.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_interiors.gd
#
# Exit code 1 on any failure, 2 when a file cannot be read, 0 otherwise.

const LEAVES_PATH := "res://assets/models/town/doors.glb"
# How far a hung door's middle may lie from the obstacle door it stands in.
const DOOR_AT := 0.1
# How far off a doorway's middle a body is looked for on either side, and how
# far along it.
const BESIDE := [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.4]
const ALONG := [0.0, 0.15, -0.15, 0.3, -0.3, 0.45, -0.45]

var _fails := 0


func _init() -> void:
	var town := ZoneTown.manifest()
	var solids := ZoneObstacles.load_file()
	var rooms: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZoneInsides.MANIFEST_PATH))
	if town.is_empty() or solids == null or not (rooms is Dictionary):
		printerr("The town's manifest, its rooms or the obstacle file cannot be read.")
		quit(2)
		return
	_check_doors(town.get("doors", []), solids)
	_check_rooms(rooms["insides"])
	_check_open(rooms["insides"])
	if _fails == 0:
		print("Interiors in lockstep.")
	else:
		print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


func _fail(what: String) -> void:
	_fails += 1
	print("FAIL  ", what)


func _names(path: String) -> Dictionary:
	var out := {}
	var packed := load(path) as PackedScene
	if packed == null:
		_fail("%s cannot be loaded" % path)
		return out
	var root_node := packed.instantiate()
	for n in root_node.find_children("*", "MeshInstance3D", true, false):
		out[String(n.name)] = true
	root_node.free()
	return out


func _check_doors(doors: Array, solids: ZoneObstacles) -> void:
	var leaves := _names(LEAVES_PATH)
	var hung := {}
	for door: Dictionary in doors:
		var at := ZoneTown._vec3(door["at"])
		var found := -1
		for id in solids.door_count():
			if solids.door_middle(id).distance_to(at) <= DOOR_AT:
				if found >= 0:
					_fail("DOORS the door at %s stands in two of the obstacle file's (%d, %d)" % [at, found, id])
				found = id
		if found < 0:
			_fail("DOORS the door hung at %s stands in none of the obstacle file's (export the obstacles again)" % at)
			continue
		if hung.has(found):
			_fail("DOORS two doors are hung in the obstacle file's door %d, at %s" % [found, at])
		hung[found] = true
		for leaf: Dictionary in door["leaves"]:
			if not leaves.has(leaf["model"]):
				_fail("DOORS the door at %s has no model for its leaf %s" % [at, leaf["model"]])
		if not _is_reached(solids, found):
			_fail("REACH the door at %s has no room for a body on both its sides" % at)
	for id in solids.door_count():
		if not hung.has(id):
			_fail("DOORS the obstacle file's door %d at %s has nothing hung in it" % [id, solids.door_middle(id)])
	print("%d doors hung in the obstacle file's %d, %d models of leaves" % [doors.size(), solids.door_count(), leaves.size()])


# Whether a body can stand before a doorway and behind it, its feet no more
# than a step off the sill.
func _is_reached(solids: ZoneObstacles, id: int) -> bool:
	var corners := solids.corners_of(solids.door_prism(id))
	var mid := solids.door_middle(id)
	var way := Vector2.ZERO
	var longest := 0.0
	for i in corners.size():
		var side := corners[(i + 1) % corners.size()] - corners[i]
		if side.length() > longest:
			longest = side.length()
			way = side.normalized().orthogonal()
	var middle := Vector2(mid.x, mid.z)
	for s: float in [-1.0, 1.0]:
		if not _has_room(solids, middle, way * s, mid.y):
			return false
	return true


func _has_room(solids: ZoneObstacles, middle: Vector2, way: Vector2, sill: float) -> bool:
	for d: float in BESIDE:
		for u: float in ALONG:
			var p := middle + way * d + way.orthogonal() * u
			var laid := solids.stand_top(p, sill + ZoneObstacles.STEP_UP)
			var feet := maxf(sill - ZoneObstacles.STEP_UP, laid if not is_nan(laid) else -INF)
			if solids.is_free_at(p, ZoneObstacles.BODY_RADIUS, Vector2(feet, ZoneObstacles.STEP_UP)):
				return true
	return false


func _check_rooms(insides: Array) -> void:
	var models := _names(ZoneInsides.MODELS_PATH)
	var drawn := {}
	var pieces := 0
	var lamps := 0
	var missing := {}
	for inside: Dictionary in insides:
		var part: String = inside["part"]
		if not drawn.has(part):
			drawn[part] = _names(ZoneInsides.SHELLS_PATH % part)
		var named: String = inside["name"]
		if inside["lined"] and not (drawn[part] as Dictionary).has(named):
			_fail("ROOMS %s's rooms are not in %s" % [named, ZoneInsides.SHELLS_PATH % part])
		for p: Array in inside["pieces"]:
			pieces += 1
			if not models.has(p[0]) and not missing.has(p[0]) and PieceModels.mesh(p[0]) == null:
				missing[p[0]] = true
				_fail("ROOMS there is no model of %s, which stands in %s" % [p[0], named])
		for l: Array in inside["lamps"]:
			lamps += 1
			if not ZoneInsides.LAMPS.has(l[0]):
				_fail("ROOMS %s has a lamp of a kind the game does not know: %s" % [named, l[0]])
	print("%d buildings with rooms, %d things in them, %d lamps" % [insides.size(), pieces, lamps])
	if insides.is_empty():
		_fail("ROOMS no building has any")


func _check_open(insides: Array) -> void:
	var game := ZoneInsides.new()
	var models := ZoneInsides.meshes_of(ZoneInsides.MODELS_PATH)
	var shells := {}
	var open: Array[String] = []
	var far := 0
	for inside: Dictionary in insides:
		var part: String = inside["part"]
		if not shells.has(part):
			shells[part] = ZoneInsides.meshes_of(ZoneInsides.SHELLS_PATH % part)
		var marked: int = inside["pieces"].reduce(func(n: int, p: Array) -> int: return n + int(p.size() > 2), 0)
		if inside["open"] or marked > 0:
			open.append(inside["name"])
		if not inside["lined"] and marked < inside["pieces"].size():
			_fail("OPEN %s has no walls, and %d of the %d things in it are not marked" % [inside["name"], inside["pieces"].size() - marked, inside["pieces"].size()])
		# As the game draws it: the rooms' mesh and its shade, and the pieces.
		var house := game._build(inside, shells[part], models)
		var from_afar := 0
		for n in house.find_children("*", "MeshInstance3D", true, false):
			if n.name in ["Rooms", "Shade"]:
				if ((n as MeshInstance3D).visibility_range_end == ZoneInsides.OPEN_RANGE) != inside["open"]:
					_fail("OPEN the rooms of %s are drawn from %.0f m" % [inside["name"], n.visibility_range_end])
			elif (n as MeshInstance3D).visibility_range_end == ZoneInsides.OPEN_RANGE:
				from_afar += 1
		if from_afar != marked:
			_fail("OPEN %d things in %s are marked and %d are drawn from afar" % [marked, inside["name"], from_afar])
		far += from_afar
		house.free()
	game.free()
	for named: String in ["fish_hall", "smithy", "tower_axis"]:
		if not named in open:
			_fail("OPEN %s lies open to the air and is not marked" % named)
	print("%d buildings lie open to the air somewhere, %d things in them" % [open.size(), far])
