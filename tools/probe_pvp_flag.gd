extends SceneTree
# Headless probe for the client's own copy of /pvp (Net.is_local_pvp_on), with
# no server. It decides what the client casts and swings at and how other
# players' pets are coloured, and it follows the server's words: /pvp stays on
# for ten seconds after it is asked off, and the client used to call it off at
# once and refuse to cast back at whoever struck in them (2026-12-31). It checks:
#   - asking changes nothing by itself; "PvP override: on" and "PvP override:
#     off" do, and "off in 10 seconds" does not;
#   - the listeners are told once for each change;
#   - nobody but the server can say it: a player who says, shouts or tells the
#     same words changes nothing;
#   - every new session begins with it off, as the server's does;
#   - the two lines are the server's own (read from its source, where that is
#     checked out beside this repository or named after --).
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_pvp_flag.gd [-- <server repo>]

const SERVER := "../server"
const SAYS_ON := "crates/projectdawn-server/src/world/handlers.rs"
const SAYS_OFF := "crates/projectdawn-server/src/world/tick/pvp.rs"

var _fails := 0
var _told: Array = []

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var net = root.get_node("/root/Net")
	net.pvp_toggled.connect(func(on: bool) -> void: _told.append(on))
	var system: int = net.CHAT_CHANNEL_SYSTEM
	var says := func(line: String) -> void: net._on_chat_message("", system, line, "")

	_check(not net.is_local_pvp_on(), "it begins off")
	net._state = net.State.CONNECTED_APP
	net.broadcast_pvp_toggle(true)
	_check(not net.is_local_pvp_on() and _told.is_empty(), "asking changes nothing by itself")
	says.call("PvP override: on")
	says.call("PvP override: on")
	_check(net.is_local_pvp_on() and _told == [true], "on when the server says so, told once %s" % [_told])
	says.call("PvP override: off in 10 seconds")
	_check(net.is_local_pvp_on(), "still on in the ten seconds")
	for channel in [0, 1, 2, 3]:
		net._on_chat_message("Slyly", channel, "PvP override: off", "")
	_check(net.is_local_pvp_on() and _told == [true], "another player's word for it is no word at all")
	says.call("PvP override: off")
	_check(not net.is_local_pvp_on() and _told == [true, false], "off when the server says so %s" % [_told])

	says.call("PvP override: on")
	net._on_connect_ok(1, "Orm", "Human", "Warrior", 1, false)
	_check(not net.is_local_pvp_on() and _told == [true, false, true, false], "a new session begins with it off %s" % [_told])
	net._stop_heartbeat()

	var args := OS.get_cmdline_user_args()
	var server: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://").path_join(SERVER)
	if FileAccess.file_exists(server.path_join(SAYS_ON)):
		var handlers := FileAccess.get_file_as_string(server.path_join(SAYS_ON))
		var pvp := FileAccess.get_file_as_string(server.path_join(SAYS_OFF))
		_check(handlers.contains("\"%s\"" % net.PVP_ON_LINE), "the server says \"%s\"" % net.PVP_ON_LINE)
		_check(handlers.contains("\"%s\"" % net.PVP_OFF_LINE), "and \"%s\"" % net.PVP_OFF_LINE)
		_check(pvp == "" or pvp.contains("\"%s\"" % net.PVP_OFF_LINE), "and says it again when the time is up")
	else:
		print("       (no server repository at %s: its lines were not read)" % server)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
