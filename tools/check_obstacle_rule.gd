extends SceneTree

# Obstacle rule check: replays the server's own answers through the client's
# copy of the rule. The server moves every body past the zone's trees, rocks
# and walls with `world/obstacles.rs`; the client predicts the same step with
# scripts/zone/zone_obstacles.gd so the body it draws stops where the server
# stops it. Two copies of one rule in two languages drift unless something
# holds them: the server's tests write `data/obstacle_rule_fixtures.txt` (a
# small scenery of its own, every other door in it open, and what the rule
# answered for 600 steps, 150
# placements and 400 sight lines over it; and, for standing on scenery, 400
# steps of a body with its feet at a height, 150 more of one wedged between
# blocks or on a stair, 150 floors under a point and 150 ceilings over a body;
# whether a body put at each of 150 places could walk away; of 150 bodies in the
# air each, where one has room and which tops are under its rim; and the floor of
# 207 bodies, their width counted, seven of them beside a top that stands within
# half a millimetre of a step; and where 140 bodies in the air land, forty of them
# beside a stair with a wall at its corner, where a body falls on past the tread
# it first comes down to; and the footing of thirty more that step off that
# stair's side, each of them past a tread too), and this check builds the same
# scenery here,
# asks the GDScript rule the same questions, and fails on any answer that differs.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_obstacle_rule.gd
#   godot --headless --path . -s tools/check_obstacle_rule.gd -- <path to obstacle_rule_fixtures.txt>
#
# Exit code 1 on any difference, 2 when the fixtures cannot be read, 0 otherwise.

const DEFAULT_FIXTURES := "F:/Projects/server/crates/projectdawn-server/data/obstacle_rule_fixtures.txt"
# How far a position may differ, metres. The two sides do the same sums, one
# in 32-bit floats throughout and one partly in doubles; the fixtures keep
# only cases whose answer does not hang on that.
const TOLERANCE := 0.0005
# How many of each kind the file must hold, so an emptied file cannot pass.
const MIN_CASES := {"step": 500, "clear": 100, "sight": 300, "stepat": 450, "top": 100, "ceiling": 100, "leave": 100, "room": 100, "rim": 100, "floor": 150, "landing": 170}
# How many of the landings must come down past the floor the body first comes down
# to: the cases the landing rule is there for (the server writes forty in the air
# and thirty by a step, a footing).
const MIN_LANDINGS_PAST := 70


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

	var floats := PackedFloat32Array()
	var prisms := 0
	var doors: Array = []
	var cases: Array = []
	for line in lines:
		if line.begins_with("#"):
			continue
		var t := line.split(" ", false)
		if t[0] == "prism":
			var corners := PackedVector2Array()
			for k in int(t[5]):
				corners.append(Vector2(float(t[6 + 2 * k]), float(t[7 + 2 * k])))
			floats.append_array(ZoneObstacles.encode_prism(int(t[1]), float(t[2]), float(t[3]), float(t[4]), corners))
			prisms += 1
		elif t[0] == "door":
			doors.append(t)
		else:
			cases.append(t)
	var problem: Array = []
	var obstacles := ZoneObstacles.from_bytes(ZoneObstacles.encode_file(prisms, floats), problem)
	if obstacles == null:
		printerr("The fixtures' scenery does not load: %s" % ", ".join(problem))
		quit(2)
		return

	var ways := {"1": 0, "0": 0}
	for t in doors:
		obstacles.set_open(int(t[1]), t[2] == "1")
		ways[t[2]] = int(ways.get(t[2], 0)) + 1
	var counts := {}
	for kind in MIN_CASES:
		counts[kind] = 0
	var wrong := 0
	# The landings that are lower than the floor the body first comes down to: the
	# ones the landing rule changes.
	var falls_past := 0
	for t in cases:
		var kind: String = t[0]
		counts[kind] = int(counts.get(kind, 0)) + 1
		var said := ""
		match kind:
			"step":
				var got := obstacles.resolve(Vector2(float(t[1]), float(t[2])), Vector2(float(t[3]), float(t[4])), float(t[5]))
				var want := Vector2(float(t[7]), float(t[8]))
				if got.distance_to(want) > TOLERANCE or obstacles.last_deflected != (t[9] == "1"):
					said = "ends at (%f, %f) deflected=%s" % [got.x, got.y, obstacles.last_deflected]
			"clear":
				var got := obstacles.clear_of(Vector2(float(t[1]), float(t[2])), float(t[3]))
				if got.distance_to(Vector2(float(t[5]), float(t[6]))) > TOLERANCE:
					said = "is put at (%f, %f)" % [got.x, got.y]
			"stepat":
				var span := Vector2(float(t[6]), float(t[7]))
				var got := obstacles.resolve_at(Vector2(float(t[1]), float(t[2])), Vector2(float(t[3]), float(t[4])), float(t[5]), span)
				var want := Vector2(float(t[9]), float(t[10]))
				if got.distance_to(want) > TOLERANCE or obstacles.last_deflected != (t[11] == "1"):
					said = "ends at (%f, %f) deflected=%s" % [got.x, got.y, obstacles.last_deflected]
			"top":
				var got := obstacles.stand_top(Vector2(float(t[1]), float(t[2])), float(t[3]))
				if not _same_height(got, t[5]):
					said = "the floor is %s" % got
			"ceiling":
				var got := obstacles.ceiling(Vector2(float(t[1]), float(t[2])), float(t[3]), float(t[4]))
				if not _same_height(got, t[6]):
					said = "the ceiling is %s" % got
			"leave":
				var leaves := obstacles.can_leave_at(Vector2(float(t[1]), float(t[2])), float(t[3]), Vector2(float(t[4]), float(t[5])))
				if leaves != (t[7] == "1"):
					said = "leaves=%s" % leaves
			"room":
				var got := obstacles.room_at(Vector2(float(t[1]), float(t[2])), float(t[3]), Vector2(float(t[4]), float(t[5])))
				if is_nan(got.x) != (t[7] == "none") or (not is_nan(got.x)
						and got.distance_to(Vector2(float(t[7]), float(t[8]))) > TOLERANCE):
					said = "has room at (%f, %f)" % [got.x, got.y]
			"rim":
				var got := obstacles.rim_tops(Vector2(float(t[1]), float(t[2])), float(t[3]), float(t[4]), float(t[5]))
				var want := PackedFloat32Array()
				for top in t.slice(7):
					if top != "none":
						want.append(float(top))
				if got != want:
					said = "tops %s" % got
			"floor":
				var got := BodyFloor.under(null, obstacles, Vector2(float(t[1]), float(t[2])), float(t[3]), float(t[4]))
				if not _same_height(got, t[6]):
					said = "its floor is %s" % got
			"landing":
				var over := Vector2(float(t[1]), float(t[2]))
				var got := BodyFloor.landing(null, obstacles, over, float(t[3]), float(t[4]))
				if not _same_height(got, t[6]):
					said = "it lands on %s" % got
				elif got < BodyFloor.under(null, obstacles, over, float(t[3]), float(t[4])):
					falls_past += 1
			"sight":
				var blocked := obstacles.sight_blocked(Vector3(float(t[1]), float(t[2]), float(t[3])), Vector3(float(t[4]), float(t[5]), float(t[6])))
				if blocked != (t[8] == "1"):
					said = "blocked=%s" % blocked
			_:
				said = "is a kind of case this check does not know"
		if said != "":
			wrong += 1
			if wrong <= 12:
				print("DIFFERS  %s  (the client's rule: %s)" % [" ".join(t), said])

	var fails := wrong
	if doors.size() != obstacles.door_count() or int(ways["1"]) < 2 or int(ways["0"]) < 2:
		print("FAIL  the fixtures set %d doors (%s) and the scenery has %d (every one, and at least two each way)" % [
			doors.size(), ways, obstacles.door_count()])
		fails += 1
	if falls_past < MIN_LANDINGS_PAST:
		print("FAIL  %d of the landings come down past their first floor (at least %d expected)" % [falls_past, MIN_LANDINGS_PAST])
		fails += 1
	for kind in MIN_CASES:
		if int(counts[kind]) < int(MIN_CASES[kind]):
			print("FAIL  the fixtures hold %d %s cases (at least %d expected)" % [counts[kind], kind, MIN_CASES[kind]])
			fails += 1
	print("%d prisms, %d doors; %d steps, %d placements, %d sight lines, %d steps at a height, %d floors, %d ceilings, %d ways out, %d rooms, %d rims, %d bodies' floors, %d landings (%d past the first floor) replayed; %d differ" % [
		prisms, doors.size(), counts["step"], counts["clear"], counts["sight"], counts["stepat"], counts["top"], counts["ceiling"], counts["leave"], counts["room"], counts["rim"], counts["floor"], counts["landing"], falls_past, wrong])
	quit(1 if fails > 0 else 0)


# Whether a height the client's rule gives (NAN for none) is the server's
# answer as the file writes it ("none", or a number).
func _same_height(got: float, want: String) -> bool:
	if want == "none":
		return is_nan(got)
	return not is_nan(got) and absf(got - float(want)) <= TOLERANCE
