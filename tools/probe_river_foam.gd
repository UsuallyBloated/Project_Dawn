extends SceneTree
# Headless probe for foam on the rivers (scripts/zone/zone_water.gd foam_spots,
# assets/materials/water.gdshader). Foam is derived from ZoneLayout.RIVERS
# alone: a spot at the foot of every steep reach and one at every mouth, handed
# to every water surface's material. The probe asks:
#   - the Eastrun has exactly its two spots: the foot of its chute and its mouth;
#   - a run of steep reaches foams once, at its foot, and the zone's spots fit
#     the shader;
#   - the weight is strong where the chute lands and at the mouth, and nothing
#     in the middle of a lake no river runs into, on Coldrun Mere away from the
#     mouth, or in the calm reaches upstream; never outside 0 to 1;
#   - the world as loaded hands every surface (the lakes too) the same spots.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_river_foam.gd

const WORLD_SCENE := "res://scenes/world.tscn"

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _weight_at_map(p: Vector2) -> float:
	return ZoneWater.foam_weight(ZoneLayout.to_world_xz(p))


func _run() -> void:
	var river: Dictionary = ZoneLayout.RIVERS.filter(func(r): return r["name"] == "the Eastrun")[0]
	var points: Array = river["points"]
	var spots := ZoneWater.foam_spots()
	var own := 0
	for spot in spots:
		for pt in points:
			if (spot["at"] as Vector2).distance_to(ZoneLayout.to_world_xz(pt["at"])) < 0.01:
				own += 1
	_check(own == 2, "the Eastrun has two foam spots, its chute's foot and its mouth (%d)" % own)
	_check(spots.size() <= ZoneWater.FOAM_SPOTS, "the zone's %d spots fit the shader's %d" % [spots.size(), ZoneWater.FOAM_SPOTS])
	# One spot per run of steep reaches (at its foot) and one per mouth, never
	# one per reach: the Coldrun's rapids are many steep reaches in a row.
	var expected := 0
	var steep_reaches := 0
	for r in ZoneLayout.RIVERS:
		var pts: Array = r["points"]
		expected += 1
		for i in pts.size() - 1:
			var run := (pts[i + 1]["at"] as Vector2).distance_to(pts[i]["at"])
			var drop := float(pts[i]["level"]) - float(pts[i + 1]["level"])
			var steep := drop / run > ZoneWater.FOAM_STEEP_GRADE
			steep_reaches += 1 if steep else 0
			var next_steep := false
			if i + 2 < pts.size():
				var run2 := (pts[i + 2]["at"] as Vector2).distance_to(pts[i + 1]["at"])
				next_steep = (float(pts[i + 1]["level"]) - float(pts[i + 2]["level"])) / run2 > ZoneWater.FOAM_STEEP_GRADE
			if steep and not next_steep:
				expected += 1
	_check(spots.size() == expected and steep_reaches > expected,
		"one spot per run of rapids and per mouth: %d spots for %d steep reaches" % [spots.size(), steep_reaches])

	# The chute lands at point 7; the mouth is the last point.
	var foot: Vector2 = points[7]["at"]
	var mouth: Vector2 = points[points.size() - 1]["at"]
	var w_foot := _weight_at_map(foot)
	var w_mouth := _weight_at_map(mouth)
	_check(w_foot > 0.9, "strong foam where the chute lands (%.2f)" % w_foot)
	_check(w_mouth > 0.5, "foam at the mouth (%.2f)" % w_mouth)
	# Downstream of the foot, into the pool, it fades over its reach.
	var down: Vector2 = (mouth - foot).normalized()
	var w_pool := _weight_at_map(foot + down * 10.0)
	_check(w_pool > 0.2 and w_pool < w_foot, "fading into the pool 10 m on (%.2f)" % w_pool)
	# Behind the lip it reaches only a few metres up the chute.
	var up: Vector2 = (points[6]["at"] - foot).normalized()
	_check(_weight_at_map(foot + up * 10.0) == 0.0, "nothing 10 m back up the chute")

	for i in [2, 3, 4]:
		var w := _weight_at_map(points[i]["at"])
		_check(w == 0.0, "no foam in the calm reach at point %d (%.2f)" % [i, w])
	for water in ZoneLayout.WATERS:
		var fed := false
		for r in ZoneLayout.RIVERS:
			var mouth_at: Vector2 = r["points"][r["points"].size() - 1]["at"]
			fed = fed or mouth_at.distance_to(water["center"]) < float(water["radius"]) * 0.5
		if fed:
			continue
		var w := _weight_at_map(water["center"])
		_check(w == 0.0, "no foam in the middle of %s (%.2f)" % [water["name"], w])
	# Coldrun Mere's far shore, away from the mouth.
	var mere: Dictionary = ZoneLayout.WATERS.filter(func(w): return w["name"] == "Coldrun Mere")[0]
	var far: Vector2 = mere["center"] + (mere["center"] - mouth).normalized() * float(mere["radius"]) * 0.8
	_check(_weight_at_map(far) == 0.0, "no foam on the mere's far side")

	# Never outside 0 to 1, over a grid round the lower river.
	var lo := 1.0
	var hi := 0.0
	for gx in range(1100, 1300, 2):
		for gy in range(650, 780, 2):
			var w := _weight_at_map(Vector2(gx, gy))
			lo = minf(lo, w)
			hi = maxf(hi, w)
	_check(lo >= 0.0 and hi <= 1.0, "the weight stays within 0 and 1 (%.2f to %.2f)" % [lo, hi])

	# The world as loaded: every surface carries the spots.
	var world: Node = (load(WORLD_SCENE) as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var water := world.get_node_or_null("Water") as ZoneWater
	_check(water != null and water.surfaces.size() >= 3, "the world has its water surfaces")
	if water != null:
		for water_name in water.surfaces:
			var material := (water.surfaces[water_name] as MeshInstance3D).material_override as ShaderMaterial
			var count: int = material.get_shader_parameter(&"foam_count")
			var where: PackedVector4Array = material.get_shader_parameter(&"foam_spot")
			var ok := count == spots.size() and where.size() == ZoneWater.FOAM_SPOTS
			if ok:
				for k in count:
					var at: Vector2 = spots[k]["at"]
					ok = ok and Vector2(where[k].x, where[k].y).is_equal_approx(at)
			_check(ok, "%s carries the foam spots" % water_name)
	world.queue_free()
	await process_frame

	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
