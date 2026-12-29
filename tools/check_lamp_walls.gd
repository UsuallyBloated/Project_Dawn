extends SceneTree

# Lamp check: a lamp's light stays behind the walls it belongs behind
# (scripts/zone/lamp_walls.gd). Builds Coldrun's rooms and their lamps as the
# game does, without drawing anything.
#
#   BOXES    every building's lamps are shut in by its unseen boxes ("<name>__shade",
#            tools/blender/build_coldrun.py): of the ways light sets out from a
#            lamp, no more get out than its doors and windows let through.
#   ROOMS    the rooms the builder wrote (insides.json "rooms") are where they
#            are: every place inside a building that a body must come to is in
#            one (but for its tops and walks, OPEN_AIR), and the streets are in
#            none.
#   NEAREST  the lamps with shadows are the nearest, never more than the budget,
#            and one keeps its shadow until another is well nearer.
#   LET OUT  a room's lamp lights what is out of doors only behind a whole
#            shadow, and with no shadows at all none of them does.
#   BODIES   a body is lit as its room is while it stands in it, whatever it has
#            put on since, and as the street is once it is out.
#   DOORS    a door's leaf stops light past its own edges.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_lamp_walls.gd
#
# Exit code 1 on any failure, 0 otherwise.

# How many ways light is followed from a lamp, and from how many of a building's
# lamps (evenly through its list).
const WAYS := 96
const LAMPS_EACH := 5
# The most of a building's light that may get out: a shut house's, and one's
# that stands open to the air (a forge behind its arches, a tower's head).
const OUT_SHUT := 0.22
const OUT_OPEN := 0.6
# Places in the street: the arrival, the inn's door, the quay, an alley.
const STREETS := [Vector3(-822, 8.9, 739), Vector3(-892, 8.9, 727), Vector3(-800, 3.4, 785), Vector3(-884.3, 8.9, 717)]
# How the builder's names for a building's places in the open begin.
const OPEN_AIR := ["outside", "top", "roof", "walk", "half moon", "over the arch", "gallery"]
const DELTA := 0.05

var _fails := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ZoneInsides.MANIFEST_PATH))
	var world := Node3D.new()
	root.add_child(world)
	var insides := ZoneInsides.new()
	insides.set_meta("quiet", true)
	world.add_child(insides)
	var walls := LampWalls.new()
	world.add_child(walls)
	walls.set_process(false)
	walls.budget = LampWalls.BUDGET
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	_check_boxes(data["insides"], insides)
	_check_rooms(data["insides"])
	_check_nearest()
	_check_let_out(walls, camera)
	_check_bodies(walls, world)
	_check_doors()
	if _fails == 0:
		print("Lamp check: all good.")
	quit(1 if _fails > 0 else 0)


func _check(ok: bool, said: String) -> void:
	print(("ok    " if ok else "FAIL  ") + said)
	if not ok:
		_fails += 1


func _check_boxes(insides: Array, built: ZoneInsides) -> void:
	var worst := 0.0
	var worst_name := ""
	var bad: Array[String] = []
	for inside: Dictionary in insides:
		if not inside["lined"] or (inside["lamps"] as Array).is_empty():
			continue
		var shade := built.get_node_or_null("%s/Shade" % inside["name"]) as MeshInstance3D
		if shade == null or not shade.layers & LampWalls.CASTER:
			bad.append("%s has no boxes" % inside["name"])
			continue
		var faces := shade.mesh.get_faces()
		var lamps: Array = inside["lamps"]
		var out := 0
		var all := 0
		for n in mini(LAMPS_EACH, lamps.size()):
			var l: Array = lamps[n * lamps.size() / mini(LAMPS_EACH, lamps.size())]
			var from := Vector3(l[1][0], l[1][1], l[1][2])
			for k in WAYS:
				all += 1
				if not _stopped(faces, from, _way(k)):
					out += 1
		var share := float(out) / all
		if not inside["open"] and share > worst:
			worst = share
			worst_name = inside["name"]
		if share > (OUT_OPEN if inside["open"] else OUT_SHUT):
			bad.append("%s lets %.0f%% out" % [inside["name"], share * 100.0])
	_check(bad.is_empty(), "BOXES every building keeps its light in (the most let out by a shut house: %.0f%%, %s) %s" % [worst * 100.0, worst_name, ", ".join(bad)])


# The k-th of WAYS directions spread evenly about a point.
static func _way(k: int) -> Vector3:
	var y := 1.0 - 2.0 * (k + 0.5) / WAYS
	var round_ := sqrt(1.0 - y * y)
	var turn := k * PI * (3.0 - sqrt(5.0))
	return Vector3(cos(turn) * round_, y, sin(turn) * round_)


static func _stopped(faces: PackedVector3Array, from: Vector3, way: Vector3) -> bool:
	for i in range(0, faces.size(), 3):
		if Geometry3D.ray_intersects_triangle(from, way, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _check_rooms(insides: Array) -> void:
	var lost: Array[String] = []
	var count := 0
	for inside: Dictionary in insides:
		if (inside["rooms"] as Array).is_empty():
			if inside["lined"]:
				lost.append("%s has no rooms" % inside["name"])
			continue
		for s: Array in inside["spots"]:
			if OPEN_AIR.any(func(named: String) -> bool: return (s[0] as String).begins_with(named)):
				continue
			count += 1
			if not LampWalls.in_a_room(Vector3(s[1][0], s[1][1] + LampWalls.WAIST, s[1][2])):
				lost.append("%s %s" % [inside["name"], s[0]])
	_check(lost.is_empty(), "ROOMS %d places in the buildings are in a room %s" % [count, ", ".join(lost)])
	var out := STREETS.filter(func(p: Vector3) -> bool: return LampWalls.in_a_room(p))
	_check(out.is_empty(), "ROOMS the streets are out of doors %s" % str(out))


func _check_nearest() -> void:
	var eye := Vector3(-892.5, 9.5, 719.0)
	var near := LampWalls.nearest(eye, {})
	var furthest := 0.0
	for light: OmniLight3D in near:
		furthest = maxf(furthest, light.global_position.distance_to(eye))
	var passed := 0
	for light in LampWalls._lamps:
		if not near.has(light) and light.global_position.distance_to(eye) < furthest - 0.001:
			passed += 1
	_check(near.size() == LampWalls.BUDGET and passed == 0, "NEAREST %d lamps in the inn, none nearer passed over (%d)" % [near.size(), passed])
	_check(LampWalls.nearest(eye, {}, 0).is_empty(), "NEAREST a budget of none is none")
	var step := LampWalls.nearest(eye + Vector3(0.15, 0, 0), near)
	var changed := step.keys().filter(func(l: OmniLight3D) -> bool: return not near.has(l)).size()
	_check(changed == 0, "NEAREST a hand's breadth changes nothing (%d)" % changed)


func _check_let_out(walls: LampWalls, camera: Camera3D) -> void:
	var early := 0
	var leaks := 0
	var most := 0
	for at: Vector3 in [Vector3(-892.5, 9.5, 719.0), Vector3(-840.0, 9.5, 730.0), Vector3(-892.5, 9.5, 719.0)]:
		camera.global_position = at
		for k in 40:
			walls._process(DELTA)
			var lit := 0
			for light in LampWalls._lamps:
				lit += int(light.shadow_enabled)
				if light.has_meta(LampWalls.ROOM) and light.light_cull_mask != ZoneInsides.LAYER:
					early += int(light.shadow_opacity < 1.0)
					leaks += int(not light.shadow_enabled)
			most = maxi(most, lit)
	var let_out := LampWalls._lamps.filter(func(l: OmniLight3D) -> bool: return l.has_meta(LampWalls.ROOM) and l.light_cull_mask == LampWalls.EVERYTHING).size()
	_check(early == 0 and leaks == 0, "LET OUT no room's lamp shines out without a whole shadow (%d early, %d with none)" % [early, leaks])
	_check(let_out == LampWalls.BUDGET, "LET OUT the nearest do, once theirs are whole (%d)" % let_out)
	_check(most <= LampWalls.BUDGET * 2, "LET OUT no more than those coming and those going have shadows at once (%d)" % most)
	walls.budget = 0
	for k in 40:
		walls._process(DELTA)
	var left := LampWalls._lamps.filter(func(l: OmniLight3D) -> bool: return l.shadow_enabled or (l.has_meta(LampWalls.ROOM) and l.light_cull_mask != ZoneInsides.LAYER)).size()
	_check(left == 0, "LET OUT with no shadows no room's lamp lights the street (%d)" % left)
	walls.budget = LampWalls.BUDGET


func _check_bodies(walls: LampWalls, world: Node3D) -> void:
	var body := Node3D.new()
	body.add_to_group("remote_players")
	var drawn := MeshInstance3D.new()
	body.add_child(drawn)
	var faint := MeshInstance3D.new()
	faint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(faint)
	world.add_child(body)
	body.global_position = STREETS[1] - Vector3.UP * LampWalls.WAIST
	walls._look_indoors()
	_check(drawn.layers == LampWalls.OUTDOORS, "BODIES one in the street is lit as the street is")
	body.global_position = Vector3(-892.5, 8.16, 720.5)
	walls._look_indoors()
	var put_on := MeshInstance3D.new()
	drawn.add_child(put_on)
	walls._look_indoors()
	_check(drawn.layers == ZoneInsides.LAYER and put_on.layers == ZoneInsides.LAYER, "BODIES one in the inn is lit as its room is, with what it put on there")
	_check(drawn.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "BODIES one indoors makes no lamp draw its shadow afresh")
	body.global_position = STREETS[1] - Vector3.UP * LampWalls.WAIST
	walls._look_indoors()
	_check(drawn.layers == LampWalls.OUTDOORS and put_on.layers == LampWalls.OUTDOORS, "BODIES and out again")
	_check(drawn.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and faint.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "BODIES each of its meshes throws the shadow it did before")
	body.free()
	walls._look_indoors()


# (Loaded, never named: a leaf's script knows the autoloads, which are not there
# yet when this one is read.)
func _check_doors() -> void:
	var leaf: Node3D = load("res://scripts/zone/door_leaf.gd").new()
	var size := Vector3(1.08, 2.07, 0.07)
	leaf.setup(0, size, 0.0, 1.5, null, [])
	var stop := leaf.get_node_or_null("LightStop") as MeshInstance3D
	var ok := stop != null and stop.layers == LampWalls.CASTER and stop.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if ok:
		var board := stop.mesh.get_aabb().size
		ok = board.x > size.x and board.y > size.y and board.z < size.z
	_check(ok, "DOORS a leaf stops light past its edges, and is not in its own shadow")
	leaf.free()
