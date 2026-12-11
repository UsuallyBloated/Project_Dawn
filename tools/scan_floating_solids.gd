extends SceneTree
# Scan: every solid the obstacle bake does not make a wall (no WALK flag)
# although a body standing under it would run into it, as the bake decides it
# (ZoneObstacleBake.floor_under, stands_in_way). The bake makes a solid stop a
# body only when its underside is within WALK_REACH of the floor it rests on,
# so a solid hanging between that and a body's height is walked through: a
# lantern, a sill, a loft's edge. On a standable top that is a fault, and
# check_standables.gd's ON rule fails it; over the ground it is the bake's
# rule, and this lists them to look at. Prints each one with its piece, place and
# heights, in two lists: on a floor (a standable top under it) and over the
# ground (its underside under a body's head).
#
# Run from the client repo root:
#   godot --headless --path . -s tools/scan_floating_solids.gd

const Export := preload("res://tools/export_obstacles.gd")
const GRID := 0.25

var _floors: Array = []


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var world := Export.build_world(root)
	await process_frame
	_floors = ZoneObstacleBake.standable_floors(world)
	var terrain := world.get_node("TerrainMesh") as TerrainMesh
	var on_floor: Array[String] = []
	var over_ground: Array[String] = []
	var checked := 0
	for dressing_name in ZoneObstacleBake.DRESSING_NODES:
		var node := world.get_node(dressing_name) as ZoneDressing
		var xf := node.global_transform
		for v in node.volumes():
			if v.size() > 2 and v[2]:
				continue
			checked += 1
			var pts: PackedVector3Array = xf * (v[0] as PackedVector3Array)
			var r := _judge(pts, terrain)
			if r.is_empty():
				continue
			var line := "%s %s  base %.2f top %.2f ground %.2f%s  %s" % [
				dressing_name, _piece_at(node, r["mid3"]), r["base"], r["top"], r["ground"],
				"" if is_nan(r["floor"]) else "  floor %.2f" % r["floor"],
				"map %s" % ZoneLayout.to_map_xz(r["mid"]).round()]
			if not is_nan(r["floor"]):
				on_floor.append(line)
			else:
				over_ground.append(line)
	# Planted things: only a crown over a floor counts (a crown over the ground
	# is walked under on purpose, zone_obstacle_bake.gd flora_groups).
	var flora := world.get_node("Flora") as ZoneFlora
	var kinds := flora.placed_kinds()
	var transforms := flora.placed_transforms()
	var groups_of := {}
	var planted := 0
	for i in kinds.size():
		var kind := kinds[i]
		if not groups_of.has(kind):
			groups_of[kind] = ZoneObstacleBake.flora_groups(ZoneFlora.kind_volumes(kind), ZoneFlora.bake_mode(kind))
		for group in groups_of[kind]:
			planted += 1
			var r := _judge(transforms[i] * (group[0] as PackedVector3Array), terrain)
			if not r.is_empty() and not is_nan(r["floor"]):
				on_floor.append("Flora %s  base %.2f top %.2f ground %.2f  floor %.2f  map %s" % [
					kind, r["base"], r["top"], r["ground"], r["floor"], ZoneLayout.to_map_xz(r["mid"]).round()])
	print("%d solids of the town and the landmarks and %d planted checked" % [checked, planted])
	print("ON A FLOOR (a standable top under it, the solid not a wall): %d" % on_floor.size())
	for l in on_floor:
		print("  " + l)
	print("OVER THE GROUND (its underside under a body's head, not a wall): %d" % over_ground.size())
	for l in over_ground:
		print("  " + l)
	quit()


# Empty when the solid is a wall, or no body under it meets it; else its
# heights and the highest floor where a body would walk through it.
func _judge(pts: PackedVector3Array, terrain: TerrainMesh) -> Dictionary:
	var base := INF
	var top := -INF
	var flat := PackedVector2Array()
	for p in pts:
		base = minf(base, p.y)
		top = maxf(top, p.y)
		flat.append(Vector2(p.x, p.z))
	var hull := ZoneObstacleBake.convex_hull(flat)
	if hull.size() < 3 or ZoneObstacleBake.area(hull) < ZoneObstacleBake.MIN_AREA:
		return {}
	var mid := Vector2.ZERO
	for c in hull:
		mid += c
	mid /= hull.size()
	var origin := terrain.global_position
	var ground := origin.y + terrain.height_at(mid.x - origin.x, mid.y - origin.z)
	if ZoneObstacleBake.stands_in_way(base, top, ZoneObstacleBake.floor_under(hull, base, ground, _floors)):
		return {}
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in hull:
		lo = lo.min(c)
		hi = hi.max(c)
	var span := Rect2(lo, hi - lo)
	var near: Array = []
	for f in _floors:
		if span.intersects(f[2]):
			near.append(f)
	var floor_hit := NAN
	var ground_hit := false
	var x := lo.x
	while x <= hi.x:
		var z := lo.y
		while z <= hi.y:
			var q := Vector2(x, z)
			if Geometry2D.is_point_in_polygon(q, hull):
				var g := origin.y + terrain.height_at(q.x - origin.x, q.y - origin.z)
				if _meets(base, top, g):
					ground_hit = true
				for f in near:
					var f_top: float = f[1]
					if _meets(base, top, f_top) and (f[2] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, f[0]) and (is_nan(floor_hit) or f_top > floor_hit):
						floor_hit = f_top
			z += GRID
		x += GRID
	if is_nan(floor_hit) and not ground_hit:
		return {}
	return {"base": base, "top": top, "ground": ground, "floor": floor_hit, "mid": mid,
		"mid3": Vector3(mid.x, (base + top) * 0.5, mid.y)}


# Whether a body standing on a floor at `f` runs into a solid from `base` to
# `top`: its underside under the head, its top over a step.
func _meets(base: float, top: float, f: float) -> bool:
	return base < f + ZoneObstacles.BODY_HEIGHT and top > f + ZoneObstacles.STEP_UP


func _piece_at(node: Node, p: Vector3) -> String:
	var best := "?"
	var best_size := INF
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box := mi.global_transform * mi.mesh.get_aabb()
		if box.grow(0.05).has_point(p) and box.get_volume() < best_size:
			best_size = box.get_volume()
			best = mi.name
	return best
