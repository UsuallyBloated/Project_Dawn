extends SceneTree

# Deck step check: replays the server's own answers through the client's copy
# of the step a body takes on a vehicle's deck. The server moves everyone on a
# deck with `world/decks.rs`; the client takes the same step for its own body
# with scripts/deck_walk.gd. The server's tests keep
# `data/deck_step_fixtures.txt` (the test's own deck and every shipped one, and
# what the step answered for some six hundred cases on them: walked free, held
# or turned at a wall, up a step, off an edge, jumped, rising, falling, landing,
# stopped by an underside, begun inside something), and this builds the same
# decks here, asks the GDScript step the same questions and fails on any answer
# that differs.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_deck_step.gd
#   godot --headless --path . -s tools/check_deck_step.gd -- <path to deck_step_fixtures.txt>
#
# Exit code 1 on any difference, 2 when the fixtures cannot be read, 0 otherwise.

const DEFAULT_FIXTURES := "F:/Projects/server/crates/projectdawn-server/data/deck_step_fixtures.txt"
# How far an answer may differ, metres and metres a second (the two sides do the
# same sums, one in 32-bit floats throughout and one partly in doubles; the
# fixtures keep only cases whose answer does not hang on that).
const TOLERANCE := 0.0005
# How many of each sort of case the file must hold, so an emptied file cannot pass.
const MIN_CASES := {
	"free": 20, "held": 100, "up": 50, "edge": 50, "jump": 40, "rising": 40,
	"falling": 50, "landing": 50, "under": 30, "turned": 50, "inside": 30,
}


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

	var tables := {}
	var table: Dictionary = {}
	var cases: Array = []
	for line in lines:
		if line.begins_with("#"):
			continue
		var t := line.split(" ", false)
		var numbers: Array = []
		for k in range(1, t.size()):
			numbers.append(float(t[k]))
		match t[0]:
			"deck":
				table = {"floor": float(t[2]), "outline": [], "boxes": [], "posts": []}
				tables[t[1]] = table
			"outline":
				for k in numbers.size() / 2:
					(table["outline"] as Array).append([numbers[2 * k], numbers[2 * k + 1]])
			"box":
				(table["boxes"] as Array).append(numbers)
			"post":
				(table["posts"] as Array).append(numbers)
			_:
				cases.append(t)
	var decks := {}
	for id in tables:
		decks[id] = DeckWalk.new(tables[id])

	var counts := {}
	var wrong := 0
	var spent := 0
	for t in cases:
		var said := ""
		if t[0] != "step" or t.size() != 21 or not decks.has(t[1]):
			said = "is a line this check does not know"
		else:
			counts[t[2]] = int(counts.get(t[2], 0)) + 1
			var deck: DeckWalk = decks[t[1]]
			var body := _body(t, 3)
			var want := _body(t, 14)
			var began := Time.get_ticks_usec()
			var jumped := deck.step(body, float(t[9]), float(t[10]), t[11] == "1", float(t[12]))
			spent += Time.get_ticks_usec() - began
			if body.pos.distance_to(want.pos) > TOLERANCE or body.airborne != want.airborne \
					or jumped != (t[20] == "1") \
					or (body.airborne and (absf(body.vy - want.vy) > TOLERANCE or absf(body.from_y - want.from_y) > TOLERANCE)):
				said = "ends at %s airborne=%s vy=%f from=%f jumped=%s" % [body.pos, body.airborne, body.vy, body.from_y, jumped]
		if said != "":
			wrong += 1
			if wrong <= 12:
				print("DIFFERS  %s  (the client's step: %s)" % [" ".join(t), said])

	var fails := wrong
	for sort in MIN_CASES:
		if int(counts.get(sort, 0)) < int(MIN_CASES[sort]):
			print("FAIL  the fixtures hold %d cases of %s (at least %d expected)" % [int(counts.get(sort, 0)), sort, MIN_CASES[sort]])
			fails += 1
	print("%d decks, %d steps replayed, %d differ (%.0f us a step)" % [
		decks.size(), cases.size(), wrong, float(spent) / maxi(cases.size(), 1)])
	quit(1 if fails > 0 else 0)


func _body(t: PackedStringArray, i: int) -> DeckWalk.Body:
	var b := DeckWalk.Body.new()
	b.pos = Vector3(float(t[i]), float(t[i + 1]), float(t[i + 2]))
	b.airborne = t[i + 3] == "1"
	b.vy = float(t[i + 4])
	b.from_y = float(t[i + 5])
	return b
