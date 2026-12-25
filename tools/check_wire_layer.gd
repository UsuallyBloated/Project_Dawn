extends SceneTree

# Wire-layer freshness check: does the gdext_net.dll this checkout carries
# have everything Net (and the Test Panel, through Net) reaches for BY NAME? The DLL is gitignored and
# hand-copied into addons/gdext_net/ and builds/, so a clean commit can run
# on a stale wire layer, which then presents as a server bug (CLAUDE.md,
# "Every export is stamped automatically"). Net guards each late addition
# with has_signal / has_method and degrades (a local sky, no /ping) instead
# of failing to load; this prints which of those it would be degrading.
#
# Run from the client repo root, with the DLL built (addons/gdext_net/build.ps1):
#   godot --headless --path . -s tools/check_wire_layer.gd
#
# Exit code 1 when anything is missing, 0 when the DLL carries it all.
# Add a name here whenever Net gains another by-name lookup.

const SIGNALS: Array[String] = ["time_of_day", "kick_retry_after", "entity_replaced", "hunger_update", "player_jumped", "spell_gems",
	"skill_fail", "faction_update", "alignment_update", "breath_update", "utility_skill_snapshot",
	"player_pose", "door_state", "door_states",
	"vehicle_spawn", "vehicle_position", "player_aboard", "passenger_position"]
const METHODS: Array[String] = ["rtt_ms", "packet_loss", "send_dev_despawn_enemies",
	"send_memorize_start", "send_memorize_finish", "send_forget_spell", "send_seed_spell_gems", "send_use_skill",
	"send_stop_song", "send_consider", "send_dev_set_faction", "send_dev_fling", "send_bank_move_item",
	"send_use_door", "send_board", "send_disembark"]
# Signals whose argument count changed: Net's handler takes the new count, so a
# DLL emitting the old one fails at every emit. PD_W0031 gave group_roster the
# members' levels and classes; PD_W0032 gave bank_item_snapshot what the bags
# banked in a vault hold; PD_W0034 gave breath_update the open sea's fatigue flag
# and PD_W0036 took it away again, and gave player_aboard a place on a deck.
const SIGNAL_ARGS: Dictionary = {"group_roster": 7, "bank_item_snapshot": 8, "breath_update": 2, "player_aboard": 5}
# Methods whose argument count grew: Net calls with the new count, so an older
# DLL fails at the call. PD_W0032 gave send_bank_withdraw_item the inner slot
# of a banked bag; PD_W0033 gave send_move the crouch flag (the pose relay);
# PD_W0036 what the body stands on (decks).
const METHOD_ARGS: Dictionary = {"send_bank_withdraw_item": 3, "send_move": 6}


func _init() -> void:
	var client := NetClient.new()
	var missing: Array[String] = []
	for sig in SIGNALS:
		var ok := client.has_signal(sig)
		print("%s  signal %s" % ["OK     " if ok else "MISSING", sig])
		if not ok:
			missing.append("signal " + sig)
	for sig in SIGNAL_ARGS:
		var want: int = SIGNAL_ARGS[sig]
		var got := -1
		for info in client.get_signal_list():
			if info["name"] == sig:
				got = (info["args"] as Array).size()
		var ok := got == want
		print("%s  signal %s takes %d arguments (DLL: %d)" % ["OK     " if ok else "STALE  ", sig, want, got])
		if not ok:
			missing.append("signal %s arguments" % sig)
	for method in METHODS:
		var ok := client.has_method(method)
		print("%s  method %s" % ["OK     " if ok else "MISSING", method])
		if not ok:
			missing.append("method " + method)
	for method in METHOD_ARGS:
		var want: int = METHOD_ARGS[method]
		var got := -1
		for info in client.get_method_list():
			if info["name"] == method:
				got = (info["args"] as Array).size()
		var ok := got == want
		print("%s  method %s takes %d arguments (DLL: %d)" % ["OK     " if ok else "STALE  ", method, want, got])
		if not ok:
			missing.append("method %s arguments" % method)
	if missing.is_empty():
		# Unconnected, the getters must answer 0 rather than error.
		print("rtt_ms() unconnected = %s, packet_loss() unconnected = %s" % [
			str(client.call("rtt_ms")), str(client.call("packet_loss"))])
	client.free()
	if missing.is_empty():
		print("wire layer: complete")
		quit(0)
	else:
		print("wire layer: %d missing; rebuild with addons/gdext_net/build.ps1" % missing.size())
		quit(1)
