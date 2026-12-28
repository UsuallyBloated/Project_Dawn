extends SceneTree

# Constant lockstep check: compares single values the client and the server
# each hold for the same rule (the day length, carry weight, the spell bar,
# Bard song timing, res sickness, run speed, the global cooldown, the client
# version the server will let log in) and prints where they disagree. The server decides each rule; the client copy draws it
# (a sky, a weight bar, a gem count, a countdown), so a value that moves on one
# side alone shows the player something the server is not doing.
#
# Run from the client repo root:
#   godot --headless --path . -s tools/check_constant_lockstep.gd
#   godot --headless --path . -s tools/check_constant_lockstep.gd -- <server crate src dir>
#
# The server's constants are read from its Rust source: `const NAME: T = value;`
# on one line, where value is a number, a string, `Duration::from_secs(n)` /
# `from_millis(n)` (read as seconds), or arithmetic over numbers and other
# constants in the same file. The client's are the scripts' own constants.
#
# It reports:
#   DRIFT     the two values differ (or, for a "client longer" pair, the
#             client's is shorter, which would let it run ahead of the server).
#   MISSING   a constant this check expects is gone from one side (renamed or
#             removed: update PAIRS below along with it).
#
# Exit code 1 on either, 2 when the server source cannot be read, 0 otherwise.

const DEFAULT_SERVER_SRC := "F:/Projects/server/crates/projectdawn-server/src"

# Relations: "eq" the two must match; "client_longer" the client's may be
# longer (a client-side wait set a little past the server's, so an honest
# player is never refused) but never shorter; "magnitude" the two match
# ignoring sign (the client's gravity points down, the server's is a rate).
const PAIRS := [
	# server file,         server constant,           client script,                     client constant,          relation
	# The cut-over lever: the oldest client the server lets log in, and what
	# this client says it is. Equal, so neither can be raised alone: a server
	# raised alone refuses the export, a client raised alone refuses nobody.
	["config.rs",           "MIN_CLIENT_VERSION",      "res://scripts/net/protocol.gd",    "CLIENT_VERSION",         "eq"],
	# Coldrun's market terrace: the server's starter spawn stands on it, where
	# the client puts the body before the server's first Position.
	["world/mod.rs",        "ARRIVAL_LEVEL",           "res://data/zone_layout.gd",        "COLDRUN_ARRIVAL_LEVEL",  "eq"],
	["world/clock.rs",      "DAY_LENGTH_SECS",         "res://autoloads/time_of_day.gd",   "DAY_DURATION",           "eq"],
	["world/clock.rs",      "NIGHT_START_HOUR",        "res://autoloads/time_of_day.gd",   "NIGHT_START_HOUR",       "eq"],
	["world/clock.rs",      "NIGHT_END_HOUR",          "res://autoloads/time_of_day.gd",   "NIGHT_END_HOUR",         "eq"],
	["world/hunger.rs",     "HUNGRY_AT_SECS",          "res://scripts/hud_hunger_panel.gd", "HUNGRY_AT_SECS",        "eq"],
	["world/encumbrance.rs", "COIN_WEIGHT",            "res://autoloads/encumbrance.gd",   "COIN_WEIGHT",            "eq"],
	["world/encumbrance.rs", "BASE_CAPACITY",          "res://autoloads/encumbrance.gd",   "BASE_CAPACITY",          "eq"],
	["world/encumbrance.rs", "CAPACITY_PER_STR",       "res://autoloads/encumbrance.gd",   "CAPACITY_PER_STR",       "eq"],
	["world/encumbrance.rs", "SPEED_PENALTY_RATE",     "res://autoloads/encumbrance.gd",   "SPEED_PENALTY_RATE",     "eq"],
	["world/encumbrance.rs", "MIN_SPEED_MULT",         "res://autoloads/encumbrance.gd",   "MIN_SPEED_MULT",         "eq"],
	["world/encumbrance.rs", "OVERLOADED_RATIO",       "res://autoloads/encumbrance.gd",   "OVERLOADED_RATIO",       "eq"],
	["world/spell_gems.rs", "GEM_COUNT",               "res://autoloads/spell_bar.gd",     "SLOT_COUNT",             "eq"],
	["world/spell_gems.rs", "MIN_GEMS",                "res://autoloads/spell_bar.gd",     "MIN_SLOTS",              "eq"],
	["world/spell_gems.rs", "LEVELS_PER_EXTRA_GEM",    "res://autoloads/spell_bar.gd",     "SLOTS_PER_LEVEL_TIER",   "eq"],
	["world/spell_gems.rs", "MEMORIZE_SECS",           "res://autoloads/memorize.gd",      "MEMORIZE_CAST_TIME",     "eq"],
	["world/handlers.rs",   "MAX_CHAT_CHARS",          "res://scripts/chat_channel.gd",    "MAX_CHARS",              "eq"],
	["world/mod.rs",        "SONG_PULSE_SECS",         "res://autoloads/bard_songs.gd",    "PULSE_INTERVAL",         "eq"],
	["world/mod.rs",        "SONG_LINGER_SECS",        "res://autoloads/bard_songs.gd",    "LINGER",                 "eq"],
	["world/mod.rs",        "SONG_SCALE_AT_LEARN",     "res://autoloads/bard_songs.gd",    "SCALE_AT_LEARN",         "eq"],
	["world/mod.rs",        "SONG_FULL_AT_LEVEL",      "res://autoloads/bard_songs.gd",    "FULL_AT_LEVEL",          "eq"],
	["world/buffs.rs",      "RES_SICKNESS_NAME",       "res://autoloads/buff_manager.gd",  "RES_SICKNESS_NAME",      "eq"],
	["world/buffs.rs",      "RES_SICKNESS_CUT_AT_1",   "res://autoloads/buff_manager.gd",  "RES_SICKNESS_CUT_AT_1",  "eq"],
	["world/buffs.rs",      "RES_SICKNESS_CUT_AT_60",  "res://autoloads/buff_manager.gd",  "RES_SICKNESS_CUT_AT_60", "eq"],
	["world/mod.rs",        "RUN_SPEED",               "res://scripts/player.gd",          "SPEED",                  "eq"],
	["world/mod.rs",        "SNARE_SPEED_FLOOR",       "res://autoloads/buff_manager.gd",  "SNARE_SPEED_FLOOR",      "eq"],
	["world/fall.rs",       "GRAVITY",                 "res://scripts/player.gd",          "GRAVITY",                "magnitude"],
	["world/fall.rs",       "FLOOR_MAX_ANGLE_DEG",     "res://scripts/player.gd",          "FLOOR_MAX_ANGLE_DEG",    "eq"],
	["world/fall.rs",       "FLOOR_SNAP_LENGTH",       "res://scripts/player.gd",          "FLOOR_SNAP_LENGTH",      "eq"],
	["world/water.rs",      "FLOAT_DRAFT",             "res://data/zone_layout.gd",        "FLOAT_DRAFT",            "eq"],
	["world/water.rs",      "WATER_REACH",             "res://data/zone_layout.gd",        "WATER_REACH",            "eq"],
	["world/water.rs",      "RIVER_REACH",             "res://data/zone_layout.gd",        "RIVER_REACH",            "eq"],
	["world/water.rs",      "MAX_CURRENT",             "res://tools/author_terrain.gd",    "RIVER_MAX_CURRENT",      "eq"],
	["world/water.rs",      "RIVER_MAX_GRADE",         "res://tools/author_terrain.gd",    "RIVER_MAX_GRADE",        "eq"],
	["world/water.rs",      "SWIM_SPEED_SHARE",        "res://data/utility_skill_definitions.gd", "SWIM_SPEED_SHARE", "eq"],
	["world/water.rs",      "SWIM_SPEED_SHARE_MASTER", "res://data/utility_skill_definitions.gd", "SWIM_SPEED_SHARE_MASTER", "eq"],
	["world/water.rs",      "SWIM_SKILL_MAX",          "res://data/utility_skill_definitions.gd", "SWIM_SKILL_MAX", "eq"],
	["world/skills.rs",     "SWIM_CAP_PER_LEVEL",      "res://data/utility_skill_definitions.gd", "SWIM_CAP_PER_LEVEL", "eq"],
	["world/skills.rs",     "SWIM_CAP_BASE",           "res://data/utility_skill_definitions.gd", "SWIM_CAP_BASE", "eq"],
	["world/skills.rs",     "KELVARATH_SWIM_START",    "res://data/utility_skill_definitions.gd", "KELVARATH_SWIM_START", "eq"],
	["world/skills.rs",     "TROLL_SWIM_START",        "res://data/utility_skill_definitions.gd", "TROLL_SWIM_START", "eq"],
	["world/tick/movement.rs", "SWIM_ENTER_SLACK",     "res://scripts/player.gd",          "SWIM_ENTER_SLACK",       "eq"],
	["world/terrain.rs",    "SLOPE_LIMIT_DEG",         "res://scripts/player.gd",          "SWIM_BANK_LIMIT_DEG",    "eq"],
	["world/terrain.rs",    "DECK_EPS",                "res://scripts/body_floor.gd",      "DECK_EPS",               "eq"],
	["world/terrain.rs",    "PAST_A_TOP",              "res://scripts/body_floor.gd",      "PAST_A_TOP",             "eq"],
	["world/obstacles.rs",  "PLACE_STEPS",             "res://scripts/body_floor.gd",      "LANDING_STEPS",          "eq"],
	["world/mod.rs",        "DEFAULT_FLY_SPEED",       "res://scripts/player.gd",          "DEFAULT_FLY_SPEED",      "eq"],
	["world/mod.rs",        "MIN_FLY_SPEED",           "res://scripts/player.gd",          "MIN_FLY_SPEED",          "eq"],
	["world/mod.rs",        "MAX_FLY_SPEED",           "res://scripts/player.gd",          "MAX_FLY_SPEED",          "eq"],
	["world/mod.rs",        "FLY_BOOST",               "res://scripts/player.gd",          "FLY_BOOST",              "eq"],
	["world/mod.rs",        "FLY_CEILING",             "res://scripts/player.gd",          "FLY_CEILING",            "eq"],
	# Vehicles: the step the helm predicts (scripts/vehicle_step.gd mirrors
	# world/vehicles.rs `step_air`), and the ids and seats both sides name.
	["world/mod.rs",        "TICK_DT",                 "res://scripts/vehicle_step.gd",    "TICK_SECS",              "eq"],
	["world/mod.rs",        "STALE_MOVE_THRESHOLD",    "res://scripts/vehicle_driver.gd",  "STALE_MOVE_SECS",        "eq"],
	["world/mod.rs",        "VEHICLE_MAX_HEIGHT",      "res://scripts/vehicle_step.gd",    "MAX_HEIGHT",             "eq"],
	["world/mod.rs",        "VEHICLE_LAND_HEIGHT",     "res://scripts/vehicle_step.gd",    "LAND_HEIGHT",            "eq"],
	["world/mod.rs",        "FLY_CEILING",             "res://scripts/vehicle_step.gd",    "FLY_CEILING",            "eq"],
	["world/vehicles.rs",   "SWEEP_PIECE",             "res://scripts/vehicle_step.gd",    "SWEEP_PIECE",            "eq"],
	["world/vehicles.rs",   "MAX_SWEEP_PIECES",        "res://scripts/vehicle_step.gd",    "MAX_SWEEP_PIECES",       "eq"],
	["world/vehicles.rs",   "RISE_SLACK",              "res://scripts/vehicle_step.gd",    "RISE_SLACK",             "eq"],
	["world/vehicles.rs",   "CEILING_GAP",             "res://scripts/vehicle_step.gd",    "CEILING_GAP",            "eq"],
	["world/vehicles.rs",   "WATER_LEVEL_TOLERANCE",   "res://scripts/vehicle_step.gd",    "WATER_LEVEL_TOLERANCE",  "eq"],
	["world/vehicles.rs",   "BOAT_MAX_GRADE",          "res://scripts/vehicle_step.gd",    "BOAT_MAX_GRADE",         "eq"],
	["world/vehicles.rs",   "HELM",                    "res://data/vehicle_definitions.gd", "HELM",                  "eq"],
	["../../protocol/src/world.rs", "VEHICLE_ID_BASE", "res://data/vehicle_definitions.gd", "ID_BASE",               "eq"],
	["../../protocol/src/world.rs", "ANY_SEAT",        "res://data/vehicle_definitions.gd", "ANY_SEAT",              "eq"],
	["../../protocol/src/world.rs", "ON_DECK",         "res://data/vehicle_definitions.gd", "ON_DECK",               "eq"],
	# Decks: a body's step on one (scripts/deck_walk.gd mirrors world/decks.rs).
	["world/decks.rs",      "SEAT_REACH",              "res://data/vehicle_definitions.gd", "SEAT_REACH",            "eq"],
	["world/decks.rs",      "WALL_THICK",              "res://scripts/deck_walk.gd",       "WALL_THICK",             "eq"],
	["world/decks.rs",      "WALL_UNDER",              "res://scripts/deck_walk.gd",       "WALL_UNDER",             "eq"],
	["world/decks.rs",      "WALL_OVER",               "res://scripts/deck_walk.gd",       "WALL_OVER",              "eq"],
	["world/decks.rs",      "LEVEL_EPS",               "res://scripts/deck_walk.gd",       "LEVEL_EPS",              "eq"],
	["world/fall.rs",       "GRAVITY",                 "res://scripts/deck_walk.gd",       "GRAVITY",                "eq"],
	["world/fall.rs",       "JUMP_SPEED",              "res://scripts/deck_walk.gd",       "JUMP_SPEED",             "eq"],
	["world/fall.rs",       "FLOOR_MAX_ANGLE_DEG",     "res://scripts/deck_walk.gd",       "FLOOR_MAX_ANGLE_DEG",    "eq"],
	["world/fall.rs",       "FLOOR_SNAP_LENGTH",       "res://scripts/deck_walk.gd",       "FLOOR_SNAP_LENGTH",      "eq"],
	["world/fall.rs",       "SAFE_DROP",               "res://scripts/deck_walk.gd",       "SAFE_DROP",              "eq"],
	["../../protocol/src/world.rs", "PET_ID_BASE",     "res://autoloads/remote_pet_manager.gd", "PET_ID_BASE",       "eq"],
	["world/mod.rs",        "GLOBAL_COOLDOWN",         "res://autoloads/spells.gd",        "GLOBAL_COOLDOWN_SECS",   "client_longer"],
	["world/terrain.rs",    "LOS_HEIGHT",              "res://autoloads/spells.gd",        "LOS_HEIGHT",             "eq"],
	["world/terrain.rs",    "LOS_HEIGHT",              "res://tools/export_terrain.gd",    "LOS_HEIGHT",             "eq"],
	["world/terrain.rs",    "LOS_TOLERANCE",           "res://tools/export_terrain.gd",    "LOS_TOLERANCE",          "eq"],
	["world/obstacles.rs",  "VERSION",                 "res://scripts/zone/zone_obstacles.gd", "VERSION",            "eq"],
	["world/obstacles.rs",  "BODY_RADIUS",             "res://scripts/zone/zone_obstacles.gd", "BODY_RADIUS",        "eq"],
	["world/obstacles.rs",  "BODY_HEIGHT",             "res://scripts/zone/zone_obstacles.gd", "BODY_HEIGHT",        "eq"],
	["world/obstacles.rs",  "STEP_UP",                 "res://scripts/zone/zone_obstacles.gd", "STEP_UP",            "eq"],
	["world/obstacles.rs",  "FLAG_STAND",              "res://scripts/zone/zone_obstacles.gd", "FLAG_STAND",         "eq"],
	["world/fall.rs",       "JUMP_SPEED",              "res://scripts/player.gd",          "JUMP_VELOCITY",          "eq"],
	["world/obstacles.rs",  "CELL",                    "res://scripts/zone/zone_obstacles.gd", "CELL",               "eq"],
	["world/obstacles.rs",  "SUBSTEP",                 "res://scripts/zone/zone_obstacles.gd", "SUBSTEP",            "eq"],
	["world/obstacles.rs",  "PIECE_STRETCH",           "res://scripts/zone/zone_obstacles.gd", "PIECE_STRETCH",      "eq"],
	["world/obstacles.rs",  "PASSES",                  "res://scripts/zone/zone_obstacles.gd", "PASSES",             "eq"],
	["world/obstacles.rs",  "CLEAR_PASSES",            "res://scripts/zone/zone_obstacles.gd", "CLEAR_PASSES",       "eq"],
	["world/obstacles.rs",  "CLEAR_RING_STEP",         "res://scripts/zone/zone_obstacles.gd", "CLEAR_RING_STEP",    "eq"],
	["world/obstacles.rs",  "CLEAR_RINGS",             "res://scripts/zone/zone_obstacles.gd", "CLEAR_RINGS",        "eq"],
	["world/obstacles.rs",  "ESCAPE_REACH",            "res://scripts/zone/zone_obstacles.gd", "ESCAPE_REACH",       "eq"],
	["world/obstacles.rs",  "ESCAPE_NEED",             "res://scripts/zone/zone_obstacles.gd", "ESCAPE_NEED",        "eq"],
	["world/obstacles.rs",  "ESCAPE_CELL",             "res://scripts/zone/zone_obstacles.gd", "ESCAPE_CELL",        "eq"],
	["world/obstacles.rs",  "FREE_SLACK",              "res://scripts/zone/zone_obstacles.gd", "FREE_SLACK",         "eq"],
	["world/obstacles.rs",  "DEFLECT_EPS",             "res://scripts/zone/zone_obstacles.gd", "DEFLECT_EPS",        "eq"],
	["world/obstacles.rs",  "WEDGE_REACH",             "res://scripts/zone/zone_obstacles.gd", "WEDGE_REACH",        "eq"],
	["world/obstacles.rs",  "WEDGE_RING_STEP",         "res://scripts/zone/zone_obstacles.gd", "WEDGE_RING_STEP",    "eq"],
	["world/obstacles.rs",  "WEDGE_RING_GROWTH",       "res://scripts/zone/zone_obstacles.gd", "WEDGE_RING_GROWTH",  "eq"],
	["world/obstacles.rs",  "OVER_SLACK",              "res://scripts/zone/zone_obstacles.gd", "OVER_SLACK",         "eq"],
	["world/obstacles.rs",  "FLAG_DOOR",               "res://scripts/zone/zone_obstacles.gd", "FLAG_DOOR",          "eq"],
	# How near a door is worked from: the client says "too far away" itself
	# where the server would.
	["world/doors.rs",      "DOOR_REACH",              "res://scripts/zone/zone_doors.gd", "REACH",                  "eq"],
	["world/doors.rs",      "DOOR_REACH_UP",           "res://scripts/zone/zone_doors.gd", "REACH_UP",               "eq"],
	["world/skills.rs",     "MAX_LEVEL",               "res://data/weapon_skill_definitions.gd",  "MAX_LEVEL",      "eq"],
	["world/skills.rs",     "MAX_LEVEL",               "res://data/armor_skill_definitions.gd",   "MAX_LEVEL",      "eq"],
	["world/skills.rs",     "MAX_LEVEL",               "res://data/casting_skill_definitions.gd", "MAX_LEVEL",      "eq"],
]

const FLOAT_TOLERANCE := 0.000001

var _rust_cache := {}

func _initialize() -> void:
	var src := DEFAULT_SERVER_SRC
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		src = args[0]
	if not DirAccess.dir_exists_absolute(src):
		printerr("Server source not found at %s (pass the crate's src dir after --)." % src)
		quit(2)
		return

	var problems: Array[String] = []
	for p in PAIRS:
		var consts := _rust_consts(src.path_join(p[0]))
		var label := "%s %s / %s %s" % [p[0], p[1], p[2].get_file(), p[3]]
		if not consts.has(p[1]):
			problems.append("MISSING  server %s has no %s" % [p[0], p[1]])
			continue
		var script: Script = load(p[2])
		var client_consts: Dictionary = script.get_script_constant_map() if script != null else {}
		if not client_consts.has(p[3]):
			problems.append("MISSING  client %s has no %s" % [p[2], p[3]])
			continue
		var server_v = consts[p[1]]
		var client_v = client_consts[p[3]]
		if not _relation_holds(server_v, client_v, p[4]):
			problems.append("DRIFT    %s: server %s, client %s%s" % [label, str(server_v), str(client_v),
				" (the client's may be longer, never shorter)" if p[4] == "client_longer" else ""])

	print("Pairs checked: %d" % PAIRS.size())
	if problems.is_empty():
		print("Constants in lockstep.")
		quit(0)
		return
	for line in problems:
		print(line)
	print("%d problem(s)." % problems.size())
	quit(1)

func _relation_holds(server_v, client_v, relation: String) -> bool:
	if server_v is String or client_v is String:
		return str(server_v) == str(client_v) and relation == "eq"
	var s := float(server_v)
	var c := float(client_v)
	match relation:
		"eq":
			return absf(s - c) <= FLOAT_TOLERANCE
		"client_longer":
			return c >= s - FLOAT_TOLERANCE
		"magnitude":
			return absf(absf(s) - absf(c)) <= FLOAT_TOLERANCE
	return false

# Every one-line `const NAME: T = value;` in a Rust file, evaluated. A value
# that cannot be read (a struct literal, a table) is skipped; a pair naming it
# then reports MISSING, which is the honest answer.
func _rust_consts(path: String) -> Dictionary:
	if _rust_cache.has(path):
		return _rust_cache[path]
	var out := {}
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.new()
	re.compile("(?m)^\\s*(?:pub(?:\\([a-z]+\\))?\\s+)?const\\s+([A-Z][A-Z0-9_]*)\\s*:\\s*[^=]+=\\s*([^;]+);")
	for m in re.search_all(text):
		var v = _eval_rust(m.get_string(2).strip_edges(), out)
		if v != null:
			out[m.get_string(1)] = v
	_rust_cache[path] = out
	return out

func _eval_rust(expr: String, known: Dictionary):
	if expr.begins_with("\"") and expr.ends_with("\"") and expr.length() >= 2:
		return expr.substr(1, expr.length() - 2)
	var digits := RegEx.new()
	digits.compile("(\\d)_(\\d)")
	while digits.search(expr) != null:
		expr = digits.sub(expr, "$1$2", true)
	var dur := RegEx.new()
	dur.compile("Duration::from_(secs|millis)\\(\\s*([0-9.]+)\\s*\\)")
	var dm := dur.search(expr)
	if dm != null:
		var n := float(dm.get_string(2))
		return n / 1000.0 if dm.get_string(1) == "millis" else n
	# Plain arithmetic over numbers and earlier constants of the same file.
	var names: Array[String] = []
	var values: Array = []
	for k in known:
		if known[k] is float or known[k] is int:
			names.append(k)
			values.append(known[k])
	var e := Expression.new()
	if e.parse(expr, PackedStringArray(names)) != OK:
		return null
	var v = e.execute(values, null, false)
	if e.has_execute_failed() or not (v is float or v is int):
		return null
	return v
