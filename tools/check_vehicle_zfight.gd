extends "res://tools/check_zone_zfight.gd"

# Z-fighting check for the vehicles that are more than a few plain shapes: the
# airship (scripts/airship_model.gd) and the rowboat (scripts/rowboat_model.gd).
# The same search as the zone's, over each model standing by itself, its wheel,
# its screws and its oars at rest. Two faces drawn in one plane flicker; the
# header of check_zone_zfight.gd says what is reported and low_poly.gd's what to
# do about it.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_vehicle_zfight.gd [-- --list] [--solids]
#
# Exit code 1 on any hit, 2 when a model recorded no faces, 0 otherwise.

# How far from the ship the boat stands, clear of her.
const BOAT_AWAY := 60.0


func _run() -> void:
	LowPoly.record_faces = true
	var ship := AirshipModel.new()
	root.add_child(ship)
	await process_frame
	ship.set_process(false)
	for part in ship.parts:
		var xf: Transform3D = (part[2] as Node3D).global_transform
		for f in (part[1] as LowPoly).faces():
			_add_primitive("airship/%s" % part[0], xf * (f[0] as PackedVector3Array), f[1])
	var airship_faces := _tris.size()
	var boat := RowboatModel.new()
	root.add_child(boat)
	boat.position.x = BOAT_AWAY
	await process_frame
	boat.set_process(false)
	for mi: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		# (The boat's own planks are bent, so it is taken as sheets; what is cut
		# from them for the stern and the locks is boxes.)
		_add_primitive("rowboat/%s" % mi.name, mi.global_transform * mi.mesh.get_faces(), mi.mesh == RowboatModel._plank)
	if airship_faces == 0 or _tris.size() == airship_faces:
		printerr("No faces recorded: is LowPoly.record_faces read by the builders?")
		quit(2)
		return
	_find_flush()
	_report(0)


# Nothing but the model itself is there to cover a place, and the ship flies: her
# underside is looked at from below.
func _covered(p: Vector3, skip_a: int, skip_b: int) -> bool:
	return _inside_a_solid(p, skip_a, skip_b)


func _ground_under(_at: Vector3) -> float:
	return -INF
