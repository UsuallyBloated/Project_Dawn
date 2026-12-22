extends "res://tools/check_zone_zfight.gd"

# Z-fighting check for the vehicles built with the zone's builder (the airship,
# scripts/airship_model.gd): the same search as the zone's, over one model
# standing by itself, its wheel and its screws at rest. Two faces drawn in one
# plane flicker; the header of check_zone_zfight.gd says what is reported and
# low_poly.gd's what to do about it.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_vehicle_zfight.gd [-- --list] [--solids]
#
# Exit code 1 on any hit, 2 when a model recorded no faces, 0 otherwise.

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
	if _tris.is_empty():
		printerr("No faces recorded: is LowPoly.record_faces read by the builders?")
		quit(2)
		return
	_find_flush()
	_report(0)


# Nothing but the ship is there to cover a place, and she flies: her underside
# is looked at from below.
func _covered(p: Vector3, skip_a: int, skip_b: int) -> bool:
	return _inside_a_solid(p, skip_a, skip_b)


func _ground_under(_at: Vector3) -> float:
	return -INF
