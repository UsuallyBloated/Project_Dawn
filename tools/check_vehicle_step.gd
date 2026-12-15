extends SceneTree

# Vehicle step check: replays the server's own answers through the client's
# copy of the step an air vehicle takes. The server moves every vehicle with
# `world/vehicles.rs` (`step_air`); the client predicts the same step with
# scripts/vehicle_step.gd so the vehicle a driver sees under them stops where
# the server stops it. Two copies of one rule in two languages drift unless
# something holds them: the server's tests keep
# `data/vehicle_step_fixtures.txt` (a small scenery of its own: a ground with
# a steep bank, a trench, a lake, a ramp and a plateau with a cliff on each
# side, some ninety solids, five hulls; and what the step answered for 800
# ticks over it and the floor under 150 hulls), and this check builds the
# same scenery here, asks the GDScript step the same questions, and fails on
# any answer that differs.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_vehicle_step.gd
#   godot --headless --path . -s tools/check_vehicle_step.gd -- <path to vehicle_step_fixtures.txt>
#
# Exit code 1 on any difference, 2 when the fixtures cannot be read, 0 otherwise.

const DEFAULT_FIXTURES := "F:/Projects/server/crates/projectdawn-server/data/vehicle_step_fixtures.txt"
# How far an answer may differ: metres, and radians of heading. The two sides
# do the same sums, one in 32-bit floats throughout and one partly in doubles;
# the fixtures keep only cases whose answer does not hang on that.
const TOLERANCE := 0.0005
const TURN_TOLERANCE := 0.001
# How many of each kind the file must hold, so an emptied file cannot pass.
const MIN_CASES := {"step": 700, "floor": 100}


# The fixtures' ground: a plate centred on the origin whose height depends on
# x alone (a line through `heights`, the first at the plate's west edge),
# never under `floor_y`, and `floor_y` off the plate. The server's is a mesh
# of triangles through the same heights; with a height that does not change
# along z, both triangles of a cell lie in the line's plane.
class Ground extends RefCounted:
	var cells := 0
	var cell := 1.0
	var floor_y := 0.0
	var heights := PackedFloat32Array()

	func at(x: float, z: float) -> float:
		var extent := cells * cell
		var lx := x + extent * 0.5
		var lz := z + extent * 0.5
		if not (lx >= 0.0 and lx <= extent and lz >= 0.0 and lz <= extent):
			return floor_y
		var i := mini(int(floor(lx / cell)), cells - 1)
		var u := lx / cell - i
		return maxf(heights[i] + u * (heights[i + 1] - heights[i]), floor_y)


# One still water: `level` over ground lower than it, within `reach` of its
# centre; -INF where it is dry (what VehicleStep.World asks for).
class Water extends RefCounted:
	var level := 0.0
	var center := Vector2.ZERO
	var reach := 0.0


func _initialize() -> void:
	var path := DEFAULT_FIXTURES
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		printerr("Cannot read %s (error %d)." % [path, FileAccess.get_open_error()])
		quit(2)
		return
	var lines := f.get_as_text().replace("\r\n", "\n").split("\n", false)
	f.close()

	var ground := Ground.new()
	var waters: Array[Water] = []
	var floats := PackedFloat32Array()
	var prisms := 0
	var kinds := {}
	var cases: Array = []
	for line in lines:
		if line.begins_with("#"):
			continue
		var t := line.split(" ", false)
		match t[0]:
			"ground":
				ground.cells = int(t[1])
				ground.cell = float(t[2])
				ground.floor_y = float(t[3])
				for k in range(4, t.size()):
					ground.heights.append(float(t[k]))
			"water":
				var w := Water.new()
				w.level = float(t[1])
				w.center = Vector2(float(t[2]), float(t[3]))
				w.reach = float(t[4])
				waters.append(w)
			"prism":
				var corners := PackedVector2Array()
				for k in int(t[5]):
					corners.append(Vector2(float(t[6 + 2 * k]), float(t[7 + 2 * k])))
				floats.append_array(ZoneObstacles.encode_prism(int(t[1]), float(t[2]), float(t[3]), float(t[4]), corners))
				prisms += 1
			"kind":
				var hull: Array = []
				for k in int(t[5]):
					hull.append([float(t[6 + 3 * k]), float(t[7 + 3 * k]), float(t[8 + 3 * k])])
				kinds[t[1]] = {"id": t[1], "speed": float(t[2]), "turn_rate": float(t[3]), "top": float(t[4]), "hull": hull}
			_:
				cases.append(t)
	if ground.cells < 1 or ground.heights.size() != ground.cells + 1:
		printerr("The fixtures' ground does not read: %d cells, %d heights." % [ground.cells, ground.heights.size()])
		quit(2)
		return
	var problem: Array = []
	var obstacles := ZoneObstacles.from_bytes(ZoneObstacles.encode_file(prisms, floats), problem)
	if obstacles == null:
		printerr("The fixtures' scenery does not load: %s" % ", ".join(problem))
		quit(2)
		return
	var water_over := func(x: float, z: float) -> float:
		var g := ground.at(x, z)
		for w in waters:
			if g < w.level and Vector2(x, z).distance_to(w.center) <= w.reach:
				return w.level
		return -INF
	var world := VehicleStep.World.new(ground.at, water_over, obstacles)

	var counts := {"step": 0, "floor": 0}
	var wrong := 0
	for t in cases:
		var what: String = t[0]
		counts[what] = int(counts.get(what, 0)) + 1
		var said := ""
		var kind: Dictionary = kinds.get(t[1], {}) if t.size() > 1 else {}
		if kind.is_empty():
			said = "names a kind the file does not hold"
		elif what == "step":
			var from := Vector3(float(t[2]), float(t[3]), float(t[4]))
			var dir := Vector3(float(t[6]), float(t[7]), float(t[8]))
			var got := VehicleStep.step_air(world, kind, from, float(t[5]), dir, float(t[9]), VehicleStep.TICK_SECS)
			var at: Vector3 = got[0]
			var heading: float = got[1]
			var want := Vector3(float(t[11]), float(t[12]), float(t[13]))
			if at.distance_to(want) > TOLERANCE or absf(VehicleStep.wrap_angle(heading - float(t[14]))) > TURN_TOLERANCE:
				said = "ends at (%f, %f, %f) heading %f" % [at.x, at.y, at.z, heading]
		elif what == "floor":
			var got := VehicleStep.hull_floor(world, kind, Vector3(float(t[2]), float(t[3]), float(t[4])), float(t[5]))
			if absf(got - float(t[7])) > TOLERANCE:
				said = "the floor is %f" % got
		else:
			said = "is a kind of case this check does not know"
		if said != "":
			wrong += 1
			if wrong <= 12:
				print("DIFFERS  %s  (the client's step: %s)" % [" ".join(t), said])

	var fails := wrong
	for what in MIN_CASES:
		if int(counts[what]) < int(MIN_CASES[what]):
			print("FAIL  the fixtures hold %d %s cases (at least %d expected)" % [counts[what], what, MIN_CASES[what]])
			fails += 1
	print("%d prisms, %d kinds; %d steps and %d floors replayed; %d differ" % [
		prisms, kinds.size(), counts["step"], counts["floor"], wrong])
	quit(1 if fails > 0 else 0)
