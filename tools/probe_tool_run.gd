extends SceneTree
# Headless probe for the rule that a tool run never writes the player's
# files. Every check, probe and screenshot loads the game's own autoloads in
# the game's own user:// folder; before this rule each of them started the
# player's debug.log over, and one that filled a hotbar slot or memorized a
# spell left that in the files every new character on the machine is seeded
# from. It checks:
#   - this run knows it is a tool run, and a write meant for a player file
#     goes to a scratch file beside it;
#   - the debug log this run writes is the scratch one;
#   - saving the settings, the hotbar and its socials, and the spell bar
#     each leaves the player's own file byte for byte as it was, and writes
#     the scratch one.
# (That the game itself writes the player's files cannot be seen from a tool
# run: the rule turns on the main loop having a script, which the game's
# has not.)
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_tool_run.gd

const TOOL_RUN := "res://scripts/tool_run.gd"
const WATCHDOG_SECS := 30.0
const SETTINGS := "user://settings.cfg"
const HOTBAR := "user://social_hotkeys.json"
const SPELL_BAR := "user://spell_bar.json"

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()

func _run() -> void:
	var tool_run: Script = load(TOOL_RUN)
	_check(tool_run.is_one(), "a run started with a script of its own knows it is a tool run")
	_check(tool_run.path("user://settings.cfg") == "user://settings_tool_run.cfg",
		"a write meant for a player file goes to a scratch file beside it (%s)" % tool_run.path("user://settings.cfg"))
	_check(tool_run.path("user://social_hotkeys_c12.json") == "user://social_hotkeys_c12_tool_run.json",
		"a character's own file included (%s)" % tool_run.path("user://social_hotkeys_c12.json"))

	var log: Node = root.get_node("/root/DebugLog")
	_check(String(log.log_path()) == "user://debug_tool_run.log" and String(log.log_path()) != String(log.LOG_PATH),
		"the debug log this run writes is the scratch one (%s)" % log.log_path())

	# Each save is held to its own file, read straight before and straight
	# after, so a game running beside this probe cannot be mistaken for it.
	var settings: Node = root.get_node("/root/GameSettings")
	var was := _bytes(SETTINGS)
	settings.save_settings()
	_check(_bytes(SETTINGS) == was and FileAccess.file_exists("user://settings_tool_run.cfg"),
		"saving the settings leaves the player's file as it was and writes the scratch one")

	var hotkeys: Node = root.get_node("/root/SocialHotkeys")
	was = _bytes(HOTBAR)
	var made: String = hotkeys.library_add("Probe", ["/say probe"])
	hotkeys.set_slot_social_ref(0, made)
	hotkeys._save()
	_check(_bytes(HOTBAR) == was, "saving the hotbar and its socials leaves the player's file as it was")
	_check(_bytes("user://social_hotkeys_tool_run.json").get_string_from_utf8().contains("/say probe"),
		"and the scratch file holds what was saved")
	hotkeys.clear_slot(0)
	hotkeys.library_delete(made)

	var spell_bar: Node = root.get_node("/root/SpellBar")
	was = _bytes(SPELL_BAR)
	spell_bar._save()
	_check(_bytes(SPELL_BAR) == was and FileAccess.file_exists("user://spell_bar_tool_run.json"),
		"saving the spell bar leaves the player's file as it was and writes the scratch one")

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
