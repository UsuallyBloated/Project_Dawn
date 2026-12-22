extends SceneTree
# Checks that a player is never shown experience as a number (the owner's
# rule, 2026-12-22). The bars say how far along the level is, and the chat
# says only that it moved: "You gained experience.", "You gained party
# experience." for a kill made in a group, "You lost experience." for a death.
#
# On the real HUD with the Character window open, it feeds the client the
# server's own XpGained message with numbers found nowhere else (alone,
# grouped, a quest's reward while grouped, a death's loss) and checks:
#   - the chat line each time, word for word, and only one;
#   - both bars (player frame, Character window) follow the server's numbers;
#   - the floating text over the player, with its option on, is "+XP";
#   - no label, button, rich text, tooltip or 3D label anywhere holds the
#     amount, the total, what the level needs, what is left, or the percent.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/check_experience_unnumbered.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
# What the level needs, the same in every message of the check.
const NEXT := 547019
const FLOATING := "+XP"

var _fails := 0
var _texts_seen := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the check did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

# Every text a player could read under `node`, with where it is.
func _texts(node: Node, out: Array) -> void:
	for property in ["text", "tooltip_text", "placeholder_text", "title"]:
		var value = node.get(property)
		if value is String and value != "":
			out.append([String(node.get_path()), property, value])
	# Hidden pages and closed windows count too: they are only not open yet.
	for child in node.get_children(true):
		_texts(child, out)

# What would give the experience away: the numbers as printed, with or
# without thousands separators, and the share of the level as a percent.
func _giveaways(amount: int, current: int) -> Array[String]:
	var share := 100.0 * current / NEXT
	return [str(absi(amount)), str(current), str(NEXT), str(NEXT - current),
		"%d%%" % int(floor(share)), "%d%%" % int(round(share)), "%.1f%%" % share]

func _unnumbered(step: String, amount: int, current: int) -> void:
	var found: Array = []
	_texts(root, found)
	_texts_seen = found.size()
	var shown: Array[String] = []
	for entry in found:
		var plain: String = (entry[2] as String).replace(",", "").replace(" ", "")
		for giveaway in _giveaways(amount, current):
			if plain.contains(giveaway):
				shown.append("%s %s says \"%s\"" % [entry[0], entry[1], entry[2]])
				break
	_check(shown.is_empty(), "%s: none of the %d texts on screen gives a number away%s" % [
		step, found.size(), "" if shown.is_empty() else ": " + "; ".join(shown)])

func _bars_under(node: Node, out: Array) -> void:
	if node is ProgressBar and node.name == "XPBar":
		out.append(node)
	for child in node.get_children():
		_bars_under(child, out)

func _run() -> void:
	root.size = SCREEN
	var net = root.get_node("/root/Net")
	var stats = root.get_node("/root/PlayerStats")
	var group = root.get_node("/root/GroupManager")
	var settings = root.get_node("/root/GameSettings")
	var log = root.get_node("/root/CombatLog")
	var lines: Array[String] = []
	log.line_added.connect(func(text: String, _type: int) -> void: lines.append(text))
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)

	# A world with a player in it, for the floating text to rise from.
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var body := Node3D.new()
	body.add_to_group("player")
	world.add_child(body)
	settings.floating_text_enabled = true
	settings.floating_text_xp = true

	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var open := InputEventAction.new()
	open.action = "toggle_character"
	open.pressed = true
	root.push_input(open)
	await process_frame
	await process_frame

	var bars: Array = []
	_bars_under(hud, bars)
	_check(bars.size() == 2, "the player frame and the Character window each have an experience bar (%d)" % bars.size())
	_check(bars.all(func(b: ProgressBar) -> bool: return not b.show_percentage), "and neither prints a percent on itself")

	# The walk below sees what is on the screen: the health's own numbers.
	var seen: Array = []
	_texts(root, seen)
	var health := "%d / %d" % [int(stats.hp), int(stats.max_hp)]
	_check(seen.filter(func(e: Array) -> bool: return e[2] == health).size() >= 2,
		"the health reads \"%s\" in both, so the texts are being read" % health)

	var steps := [
		["alone", 157313, 251617, false, false, "You gained experience."],
		["in a group", 61487, 313104, true, false, "You gained party experience."],
		["a quest's reward in a group", 98219, 411323, true, true, "You gained experience."],
		["a kill after the quest, in the group", 20333, 431656, true, false, "You gained party experience."],
		["a death", -42829, 388827, false, false, "You lost experience."],
	]
	for step in steps:
		group.in_group = step[3]
		if step[4]:
			stats.note_next_xp_source("quest")
		lines.clear()
		for old in world.get_children():
			if old is Label3D:
				old.free()
		net._on_xp_gained(step[1], step[2], NEXT)
		await process_frame
		_check(lines == ([step[5]] as Array[String]), "%s: the chat says \"%s\" and nothing else (%s)" % [step[0], step[5], ", ".join(lines)])
		_check(bars.all(func(b: ProgressBar) -> bool: return int(b.value) == step[2] and int(b.max_value) == NEXT),
			"%s: both bars stand where the server says" % step[0])
		var floating: Array[String] = []
		for label in world.get_children():
			if label is Label3D:
				floating.append(label.text)
		var wanted: Array[String] = []
		if step[1] > 0:
			wanted.append(FLOATING)
		_check(floating == wanted, "%s: the floating text is %s (%s)" % [step[0], "\"+XP\"" if step[1] > 0 else "nothing", ", ".join(floating)])
		_unnumbered(step[0], step[1], step[2])
	group.in_group = false

	print("%s" % ("All good: experience is a bar and a sentence, never a number." if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)
