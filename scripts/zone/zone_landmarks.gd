@tool
class_name ZoneLandmarks
extends ZoneDressing

# What stands along the zone's roads, rivers and shore because of where they
# run: the milestones, the bridges (zone_bridges.gd) and what the sea left on
# the Sundered Bay's beach. Everything that is a place of its own (a camp, a
# den, a ruin) is a ready-made asset instead (zone_assets.gd), stood in
# scenes/zone/valley.tscn.


func _build() -> void:
	_build_milestones()
	ZoneBridges.new(self).build_all()
	_build_beach()


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


# --- The beach -----------------------------------------------------------

const DRIFTWOOD := Color(0.62, 0.58, 0.51, LowPoly.PAINT_LOG)
const DRIFTWOOD_DARK := Color(0.47, 0.43, 0.37, LowPoly.PAINT_LOG)
const HULL_TAR := Color(0.24, 0.20, 0.17, LowPoly.PAINT_HULL)

# What the sea left on the Sundered Bay's sand (docs/design/coast_and_ocean.md,
# slice 4): small boats turned over above the tide line, driftwood along it.
# Every piece on dry sand (ZoneLayout.BEACH_BOATS, DRIFTWOOD), every one a solid
# stood on like any other. (The wreck is a ready-made asset.)
func _build_beach() -> void:
	var rng := _rng(171)
	# The boats, turned over: a hull keel up is a long low ridge.
	var boats := LowPoly.new(172)
	for i in ZoneLayout.BEACH_BOATS.size():
		var entry: Array = ZoneLayout.BEACH_BOATS[i]
		var p: Vector2 = entry[0]
		var yaw: float = entry[1]
		var boat := stand(p, yaw, -0.08)
		boats.stand_in("boat_upturned_ash" if i % 2 == 1 else "boat_upturned_tar", boat.translated_local(Vector3(0, 0.04, 0)))
		boats.gable(boat, Vector3(1.5, 0.72, 3.7), HULL_TAR, ZoneProps.TIMBER)
		# An oar beside it.
		var oar := stand(p + Vector2(cos(yaw), -sin(yaw)) * 1.35, yaw + 0.15, -0.02)
		boats.stand_in("boat_oar", oar.scaled_local(Vector3(1.0, 1.0, 1.2)))
		boats.box(oar, Vector3(0.12, 0.07, 2.4), ZoneProps.TIMBER_PALE)
		boats.stand_in_end()
	add_piece(boats, "BeachBoats", 700.0)

	# Driftwood: bleached logs on their sides, a stub of root at one end.
	var drift := LowPoly.new(173)
	for entry in ZoneLayout.DRIFTWOOD:
		var p: Vector2 = entry[0]
		var yaw: float = entry[1]
		var length: float = entry[2]
		var r := rng.randf_range(0.16, 0.27)
		var log_xf := stand(p, yaw, r * 0.55) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -length * 0.5))
		drift.column(log_xf, r, r * 0.7, length, 6, DRIFTWOOD if rng.randf() < 0.6 else DRIFTWOOD_DARK)
		drift.blob(stand(p, yaw, r * 0.9) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -length * 0.5 - r * 0.6)),
			Vector3(r * 1.7, r * 1.4, r * 1.5), 0.3, DRIFTWOOD_DARK)
	add_piece(drift, "Driftwood", 500.0)


# --- The roads -----------------------------------------------------------


# A stone every MILESTONE_GAP metres along each road, on its right-hand edge.
func _build_milestones() -> void:
	const MILESTONE_GAP := 250.0
	const MILESTONES := ["milestone_one", "milestone_cracked", "milestone_one", "milestone_leaning"]
	var placed := 0
	var b := LowPoly.new(241)
	for road in ZoneLayout.ROADS:
		var pts := ZoneLayout.road_points(road)
		var half: float = float(road["width"]) * 0.5 + 1.2
		var walked := MILESTONE_GAP * 0.5
		for i in pts.size() - 1:
			var a := pts[i]
			var c := pts[i + 1]
			var length := a.distance_to(c)
			while walked < length:
				var along := (c - a) / length
				var p := a + along * walked + Vector2(along.y, -along.x) * half
				if ZoneLayout.well_inside(p, 12.0) and not ZoneLayout.in_coldrun(p) and ZoneLayout.water_level_over(p, ground(p)) == -INF:
					var stone := stand(p, atan2(-along.y, along.x))
					b.stand_in(MILESTONES[placed % MILESTONES.size()], stone)
					b.box(stone, Vector3(0.7, 1.12, 0.5), ZoneProps.STONE_PALE.darkened(0.1))
					b.stand_in_end()
					placed += 1
				walked += MILESTONE_GAP
			walked -= length
	add_piece(b, "Milestones", 500.0)
