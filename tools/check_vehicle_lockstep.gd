extends SceneTree
# Compares the client's VehicleDefinitions (data/vehicle_definitions.gd) with
# the server's data/vehicles.toml: every kind on both sides, in the same
# order, and every number of each (speed, turn rate, top, boarding reach, park
# time, each hull circle, each seat, and all of its deck). The client draws a
# vehicle, seats the bodies aboard it, predicts its driver's step and walks its
# own body about the deck from these numbers, so a kind changed on one side
# alone shows riders beside their seats and pulls a driven vehicle or a walking
# body back every tick. Also holds every deed item
# (data/loot/items/*.tres with a `vehicle_kind`) to a kind in the table.
#
# Exits 0 when they agree, 1 on any drift, 2 when the TOML cannot be read.
# Run headless:
#   godot --headless --path . -s tools/check_vehicle_lockstep.gd -- <path to vehicles.toml>

const DEFAULT_SERVER_TOML := "F:/Projects/server/crates/projectdawn-server/data/vehicles.toml"
const ITEMS_DIR := "res://data/loot/items/"
# Every key a row has, and whether its value is a number (compared to this).
const TOLERANCE := 0.000001
const TEXT_KEYS := ["id", "name", "medium"]
const NUMBER_KEYS := ["speed", "turn_rate", "top", "boarding_reach", "park_secs"]
# Written on a boat's row alone, on both sides or neither.
const OPTIONAL_NUMBER_KEYS := ["draft"]
const LIST_KEYS := ["hull", "seats"]
# A kind people walk about on has a deck, on both sides or neither.
const DECK := "deck"
const DECK_NUMBER_KEYS := ["floor", "capacity"]
const DECK_LIST_KEYS := ["outline", "gangways", "boxes", "posts"]


func _initialize() -> void:
	var toml_path := DEFAULT_SERVER_TOML
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		toml_path = args[0]

	var problems: Array[String] = []
	var server := _parse_vehicles_toml(toml_path, problems)
	if server.is_empty():
		printerr("No vehicles read from %s (wrong path, or the server repo is not checked out there)." % toml_path)
		for p in problems:
			printerr("  " + p)
		quit(2)
		return

	var client: Array = VehicleDefinitions.ALL
	if client.size() != server.size():
		problems.append("the client has %d kinds, the server %d" % [client.size(), server.size()])
	var decks := 0
	for i in mini(client.size(), server.size()):
		var c: Dictionary = client[i]
		var s: Dictionary = server[i]
		var id := String(s.get("id", "?"))
		for key in TEXT_KEYS:
			if String(c.get(key, "")) != String(s.get(key, "")):
				problems.append("%s: %s is %s here, %s on the server" % [id, key, c.get(key), s.get(key)])
		for key in NUMBER_KEYS:
			if not c.has(key) or not s.has(key) or absf(float(c[key]) - float(s[key])) > TOLERANCE:
				problems.append("%s: %s is %s here, %s on the server" % [id, key, c.get(key), s.get(key)])
		for key in OPTIONAL_NUMBER_KEYS:
			if c.has(key) != s.has(key) or (c.has(key) and absf(float(c[key]) - float(s[key])) > TOLERANCE):
				problems.append("%s: %s is %s here, %s on the server" % [id, key, c.get(key), s.get(key)])
		# A boat says how deep it sits, and nothing else does.
		if VehicleDefinitions.is_boat(c) != c.has("draft"):
			problems.append("%s: a boat has a draft and nothing else has one" % id)
		for key in LIST_KEYS:
			var why := _lists_differ(c.get(key), s.get(key))
			if why != "":
				problems.append("%s: %s %s" % [id, key, why])
		if c.has(DECK) != s.has(DECK):
			problems.append("%s: has a deck on one side alone" % id)
		elif c.has(DECK):
			decks += 1
			_compare_decks(id, c[DECK], s[DECK], problems)
		for key in c:
			if not (key in TEXT_KEYS or key in NUMBER_KEYS or key in OPTIONAL_NUMBER_KEYS or key in LIST_KEYS or key == DECK):
				problems.append("%s: the client row has a key the check does not know, %s" % [id, key])
		for key in s:
			if not (key in TEXT_KEYS or key in NUMBER_KEYS or key in OPTIONAL_NUMBER_KEYS or key in LIST_KEYS or key == DECK):
				problems.append("%s: the server row has a key the check does not know, %s" % [id, key])

	# Every deed names a kind this build can draw, and every kind has a deed.
	var deed_kinds: Dictionary = {}
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		problems.append("cannot open %s" % ITEMS_DIR)
	else:
		for entry in dir.get_files():
			# (.res and .remap are what an exported pack holds.)
			var file := entry.trim_suffix(".remap")
			if not (file.ends_with(".tres") or file.ends_with(".res")):
				continue
			var item := load(ITEMS_DIR + file)
			if item == null or not ("vehicle_kind" in item):
				continue
			var kind_id := String(item.get("vehicle_kind"))
			if kind_id == "":
				continue
			deed_kinds[kind_id] = file
			if VehicleDefinitions.kind(kind_id).is_empty():
				problems.append("%s names the vehicle %s, which is not in VehicleDefinitions" % [file, kind_id])
		for k in client:
			if not deed_kinds.has(String(k["id"])):
				problems.append("no deed item summons the %s" % k["id"])

	print("Vehicle lockstep: client %d kinds, server %d, %d with a deck, %d deeds (%s)" % [client.size(), server.size(), decks, deed_kinds.size(), toml_path])
	for p in problems:
		print("  " + p)
	if problems.is_empty():
		print("  no drift")
	quit(1 if not problems.is_empty() else 0)


func _compare_decks(id: String, c: Dictionary, s: Dictionary, problems: Array[String]) -> void:
	for key in DECK_NUMBER_KEYS:
		if not c.has(key) or not s.has(key) or absf(float(c[key]) - float(s[key])) > TOLERANCE:
			problems.append("%s: its deck's %s is %s here, %s on the server" % [id, key, c.get(key), s.get(key)])
	for key in DECK_LIST_KEYS:
		var why := _lists_differ(c.get(key, []), s.get(key, []))
		if why != "":
			problems.append("%s: its deck's %s %s" % [id, key, why])
	for row in [c, s]:
		for key in row:
			if not (key in DECK_NUMBER_KEYS or key in DECK_LIST_KEYS):
				problems.append("%s: its deck has a key the check does not know, %s" % [id, key])


# "" when two lists of number lists agree, else what differs.
func _lists_differ(a: Variant, b: Variant) -> String:
	if not (a is Array and b is Array):
		return "is missing on one side"
	var la: Array = a
	var lb: Array = b
	if la.size() != lb.size():
		return "has %d entries here, %d on the server" % [la.size(), lb.size()]
	for i in la.size():
		var ra: Array = la[i]
		var rb: Array = lb[i]
		if ra.size() != rb.size():
			return "entry %d has %d numbers here, %d on the server" % [i, ra.size(), rb.size()]
		for k in ra.size():
			if absf(float(ra[k]) - float(rb[k])) > TOLERANCE:
				return "entry %d is %s here, %s on the server" % [i, ra, rb]
	return ""


# Just enough TOML for vehicles.toml: the `key = value` lines of each
# `[[vehicle]]` block and of the `[vehicle.deck]` under it, a value being a
# quoted string, a number, or an array of number arrays, which may run over
# several lines with a comment on each. Rows in file order.
func _parse_vehicles_toml(path: String, problems: Array[String]) -> Array:
	var out: Array = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		problems.append("cannot open the file (error %d)" % FileAccess.get_open_error())
		return out
	var row: Dictionary = {}
	while not f.eof_reached():
		var line := _bare(f.get_line())
		if line == "":
			continue
		if line == "[[vehicle]]":
			row = {}
			out.append(row)
			continue
		if line == "[vehicle.deck]" and not out.is_empty():
			row = {}
			(out[-1] as Dictionary)[DECK] = row
			continue
		if line.begins_with("[") or out.is_empty():
			problems.append("cannot read the line %s" % line)
			continue
		var eq := line.find("=")
		if eq < 0:
			continue
		var key := line.substr(0, eq).strip_edges()
		var value := line.substr(eq + 1).strip_edges()
		if value.begins_with("\""):
			row[key] = value.trim_prefix("\"").trim_suffix("\"")
		elif value.begins_with("["):
			while value.count("[") > value.count("]") and not f.eof_reached():
				value += _bare(f.get_line())
			# (TOML allows a comma after the last entry; JSON does not.)
			var parsed: Variant = JSON.parse_string(value.replace(",]", "]"))
			if parsed == null:
				problems.append("%s: cannot read %s" % [key, value])
			else:
				row[key] = parsed
		elif value.is_valid_float():
			row[key] = value.to_float()
		else:
			problems.append("%s: cannot read %s" % [key, value])
	return out


# A line without its comment. (No text in the file holds a #.)
func _bare(line: String) -> String:
	var at := line.find("#")
	return (line if at < 0 else line.left(at)).strip_edges()
