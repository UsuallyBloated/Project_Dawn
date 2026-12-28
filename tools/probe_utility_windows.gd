extends SceneTree
# Headless probe for the four windows a player opens now and then: the track
# window, the inspect window, the tradeskill window and the options window.
# With the real HUD on a level 14 Human Cleric and no server it checks:
#   - /track's window lists the living creatures within 60 m of the body,
#     nearest first, each with its level and distance; the dead and the far
#     are left out; a press on a row chooses nothing; it opens on screen;
#   - the inspect window shows at once on a request, takes only the answer
#     about the player it is open on, names each worn piece in its slot in
#     the Character window's order, gives a piece this build has no file for
#     a readable name, and says when the player is gone;
#   - the tradeskill window lists a tradeskill's recipes, shows what the
#     chosen one takes against what is carried, keeps its size from recipe to
#     recipe, and Combine neither makes nor takes anything (crafting is not
#     on the server);
#   - the options window opens on Graphics with four pages; a key button
#     waits for a key, Escape or a reserved key ends the wait and keeps the
#     binding, a key binds it and saves; a change never applied is dropped
#     when the window is opened again; Apply puts a change in force; a click
#     on the window brings it to the front (it used to swallow the window's
#     own input, so it could be neither raised nor dragged);
#   - nothing a tool run saves reaches the player's own settings file.
# What the windows look like is tools/shot_windows.gd --tools.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_utility_windows.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const ITEMS := "res://data/loot/items/"
# A creature as the track window reads one (RemoteEnemy's fields).
const FAKE_CREATURE := """
extends Node3D
var mob_name := ""
var level := 1
var is_dead := false
"""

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

func _window(hud: Node, file: String) -> Control:
	for child in hud.get_children():
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == file:
			return child
	return null

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		root.push_input(ev)

# A press in canvas coordinates (the headless window is 64 px square, so a
# window-space event would land outside every panel).
func _click(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev, true)

func _run() -> void:
	root.size = SCREEN
	var stats = root.get_node("/root/PlayerStats")
	var settings = root.get_node("/root/GameSettings")
	var inventory = root.get_node("/root/Inventory")
	var net = root.get_node("/root/Net")
	var stations = root.get_node("/root/StationManager")
	var own_file: String = settings.SAVE_PATH
	var own_file_time := FileAccess.get_modified_time(own_file)
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)
	stats.character_applied.emit()
	await process_frame
	await process_frame

	await _track(hud)
	await _inspect(hud, net)
	await _tradeskills(hud, inventory, stations)
	await _options(hud, settings)

	_check(String(settings.save_path()) == String(settings.TOOL_SAVE_PATH) and String(settings.TOOL_SAVE_PATH) != own_file,
		"a tool run saves to its own file (%s), not the player's" % settings.save_path())
	_check(FileAccess.get_modified_time(own_file) == own_file_time,
		"the player's own settings file was not written by any of it")

	print("")
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)

# ── Track ────────────────────────────────────────────────────────────────────

func _track(hud: Node) -> void:
	var track := _window(hud, "track_window.gd")
	_check(track != null, "the HUD has a track window")
	if track == null:
		return
	var me := Node3D.new()
	me.add_to_group("player")
	root.add_child(me)
	var script := GDScript.new()
	script.source_code = FAKE_CREATURE
	script.reload()
	var made: Array = []
	# Name, level, metres off, dead: stood in no order, to be listed by distance.
	for row in [["Giant Spider", 7, 31.0, false], ["Wild Boar", 3, 9.0, false], ["Old Bones", 4, 20.0, true],
			["Cave Bat", 6, 75.0, false], ["Plague Rat", 1, 14.2, false]]:
		var c := Node3D.new()
		c.set_script(script)
		c.set("mob_name", row[0])
		c.set("level", row[1])
		c.set("is_dead", row[3])
		c.add_to_group("enemies")
		root.add_child(c)
		c.global_position = Vector3(float(row[2]), 0.0, 0.0)
		made.append(c)

	_check(not track.visible, "the track window starts closed")
	track.toggle()
	await process_frame
	await process_frame
	_check(track.visible, "/track's toggle opens it")
	var names := PackedStringArray()
	for i in track.row_count():
		names.append(track.row_text(i))
	_check(names == PackedStringArray(["Wild Boar", "Plague Rat", "Giant Spider"]),
		"it lists the living within 60 m, nearest first: no dead one, no far one (%s)" % ", ".join(names))
	_check(track.row_level(0) == "Level 3" and track.row_distance(0) == "9 m",
		"a row gives the level and the distance (\"%s\", \"%s\")" % [track.row_level(0), track.row_distance(0)])
	_check(track.row_distance(1) == "14 m", "a distance is a whole number of metres (\"%s\")" % track.row_distance(1))
	_check(track.shown_hint() == "3 within 60 m, nearest first.", "the line under the list counts them (\"%s\")" % track.shown_hint())
	var list = track.get_node("Frame/Body/VBox/List")
	list.row(0).pressed.emit(MOUSE_BUTTON_LEFT)
	_check(list.selected == -1, "a press on a row chooses nothing: the list is only read")
	var rect: Rect2 = track.get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(rect) and rect.end.x > SCREEN.x - 60.0,
		"it first opens against the screen's right edge, wholly on screen (%s)" % rect)

	# The boar walks off and the rat dies: the list follows at its next read.
	made[1].global_position = Vector3(80.0, 0.0, 0.0)
	made[4].set("is_dead", true)
	track.call("_process", 2.1)
	_check(track.row_count() == 1 and track.row_text(0) == "Giant Spider",
		"the list is read again as time passes (%d row, \"%s\")" % [track.row_count(), track.row_text(0)])
	made[0].set("is_dead", true)
	track.call("_process", 2.1)
	_check(track.row_count() == 0 and track.shown_hint() == "Nothing within 60 m.",
		"with nothing near it says so (\"%s\")" % track.shown_hint())
	track.toggle()
	_check(not track.visible, "/track again closes it")
	for c in made:
		c.free()
	me.free()

# ── Inspect ──────────────────────────────────────────────────────────────────

func _inspect(hud: Node, net: Node) -> void:
	var inspect := _window(hud, "inspect_window.gd")
	_check(inspect != null, "the HUD has an inspect window")
	if inspect == null:
		return
	var equipment = root.get_node("/root/Equipment")
	var slots: Array = equipment.SLOTS
	inspect.open_for(7, "Bob")
	await process_frame
	_check(inspect.visible and inspect.shown_name() == "Bob" and inspect.shown_state() == "Looking...",
		"a request shows the window at once, before any answer (\"%s\", \"%s\")" % [inspect.shown_name(), inspect.shown_state()])
	var empties := 0
	for slot: String in slots:
		if inspect.shown_piece(slot) == "Empty" and inspect.slot_cell(slot) != null and inspect.slot_cell(slot).shows_mark():
			empties += 1
	_check(empties == slots.size(), "all %d slots stand empty, each wearing its mark (%d do)" % [slots.size(), empties])

	# An answer about somebody else (an earlier request) is not this window's.
	net.world_inspect_result.emit(9, "Mallory", PackedInt32Array([0]), PackedStringArray([ITEMS + "bent_dagger.tres"]))
	_check(inspect.shown_name() == "Bob" and inspect.shown_piece("weapon") == "Empty",
		"an answer about another player is dropped")

	# The answer: the wire's slot numbers (Equipment.SLOTS' order), a piece
	# this build has no file for, and a slot number that does not exist.
	net.world_inspect_result.emit(7, "Bob",
		PackedInt32Array([0, 2, 5, 8, 9, 42]),
		PackedStringArray([ITEMS + "bonecrushers_war_axe.tres", ITEMS + "iron_chain_coif.tres",
			ITEMS + "scouts_leather_boots.tres", ITEMS + "moon_charm_of_the_deep.tres",
			ITEMS + "arrow_bundle.tres", ITEMS + "bent_dagger.tres"]))
	await process_frame
	_check(inspect.shown_state() == "Worn equipment", "the answer is shown (\"%s\")" % inspect.shown_state())
	_check(inspect.shown_piece("weapon") == "Bonecrusher's War Axe" and inspect.shown_piece("head") == "Iron Chain Coif"
			and inspect.shown_piece("feet") == "Scout's Leather Boots" and inspect.shown_piece("ammo") == "Arrow Bundle",
		"each piece is named in its own slot (main hand \"%s\", head \"%s\", feet \"%s\", ammunition \"%s\")" % [
			inspect.shown_piece("weapon"), inspect.shown_piece("head"), inspect.shown_piece("feet"), inspect.shown_piece("ammo")])
	_check(inspect.slot_cell("weapon").has_picture() and not inspect.slot_cell("weapon").shows_mark(),
		"a worn piece's slot shows its picture in place of the mark")
	_check(inspect.shown_piece("offhand") == "Empty" and inspect.slot_cell("offhand").shows_mark(),
		"a slot with nothing in it stays empty")
	_check(inspect.shown_piece("neck") == "Moon Charm Of The Deep",
		"a piece this build has no file for is named from its path, not shown as one (\"%s\")" % inspect.shown_piece("neck"))
	_check(String(inspect.slot_tooltip_text("weapon")).begins_with("Bonecrusher's War Axe")
			and inspect.slot_tooltip_text("offhand") == "Off hand (empty)",
		"a slot's tooltip is the piece's, or says which slot is empty (\"%s\")" % inspect.slot_tooltip_text("offhand"))

	# The layout is the Character window's: the same slots in the same order.
	var character := _window(hud, "character_window.gd")
	var same := character != null
	if same:
		for column in ["Left", "Right"]:
			var theirs := inspect.get_node("Frame/Body/VBox/Worn/" + column)
			var ours := character.get_node("Frame/Body/Cols/VBox/Worn/" + column)
			same = same and theirs.get_child_count() == ours.get_child_count() and theirs.get_child_count() == 5
	_check(same and inspect.slot_cell("head") != null and character.slot_cell("head") != null,
		"it lays the ten slots out as the Character window does, five a side")

	# Gone: the server's answer for a player no longer in the world.
	net.world_inspect_result.emit(7, "", PackedInt32Array(), PackedStringArray())
	_check(inspect.shown_state() == "Not in the world." and inspect.shown_piece("weapon") == "Empty",
		"a player who has gone is said to be gone, with nothing worn shown (\"%s\")" % inspect.shown_state())
	inspect.visible = false

# ── Tradeskills ──────────────────────────────────────────────────────────────

func _tradeskills(hud: Node, inventory: Node, stations: Node) -> void:
	var craft := _window(hud, "crafting_window.gd")
	_check(craft != null, "the HUD has a tradeskill window")
	if craft == null:
		return
	craft.visible = true
	await process_frame
	await process_frame
	var skills: PackedStringArray = craft.shown_tradeskills()
	_check(skills.has("Smelting"), "it offers the tradeskills open to the character (%d, Smelting among them)" % skills.size())
	var picker: OptionButton = craft.get_node("Frame/Body/VBox/SkillRow/Tradeskill")
	var at := skills.find("Smelting")
	picker.select(at)
	picker.item_selected.emit(at)
	await process_frame
	# Read off the script, not named: a class that uses autoloads cannot be
	# named in a tool run with -s.
	var recipes: Dictionary = (load("res://data/recipe_definitions.gd") as Script).get_script_constant_map()["ALL"]
	var smelting: Array = recipes["Smelting"]
	_check(craft.recipe_count() == smelting.size() and craft.recipe_text(0) == String(smelting[0]["name"]),
		"one row a recipe (%d rows of %d, the first \"%s\")" % [craft.recipe_count(), smelting.size(), craft.recipe_text(0)])
	_check(craft.recipe_note(0) == "Trivial at 40" and craft.recipe_note(1) == "Skill 50, trivial at 90",
		"a row says the skill a recipe wants (\"%s\", \"%s\")" % [craft.recipe_note(0), craft.recipe_note(1)])
	_check(craft.shown_skill() == "0 / 200", "the skill and its cap show beside the picker (\"%s\")" % craft.shown_skill())
	_check(not craft.can_combine() and craft.shown_recipe() == "",
		"with no recipe chosen there is nothing to combine and no page")

	craft.choose_recipe(0)
	await process_frame
	_check(craft.shown_recipe() == "Copper Ingot" and craft.can_combine(), "choosing a recipe shows its page (\"%s\")" % craft.shown_recipe())
	_check(craft.shown_parts() == PackedStringArray(["Copper Ore: 0 / 2", "Coal: 0 / 1"]),
		"the page lists what it takes against what is carried (%s)" % ", ".join(craft.shown_parts()))
	_check(craft.shown_where() == "Made at a forge: none is near.", "and where it is made (\"%s\")" % craft.shown_where())
	var size_one: Vector2 = craft.size

	# Carrying the ore: the row follows the bags.
	inventory.base_slots[0] = {"item": load(ITEMS + "copper_ore.tres"), "count": 5}
	inventory.inventory_changed.emit()
	await process_frame
	_check(craft.shown_parts()[0] == "Copper Ore: 2 / 2", "a row follows the bags (\"%s\")" % craft.shown_parts()[0])
	stations.register_nearby("forge")
	craft.choose_recipe(0)
	_check(craft.shown_where() == "Made at the forge beside you.", "a station beside the character is seen (\"%s\")" % craft.shown_where())
	stations.unregister_nearby("forge")

	# Combine is an intent the client refuses today: nothing made, nothing taken.
	craft.press_combine()
	var carried := 0
	for stack in inventory.all_slots():
		carried += int(stack["count"])
	_check(craft.shown_result() == "Crafting isn't available online yet." and carried == 5,
		"Combine says crafting is not online and takes nothing (\"%s\", %d ore still carried)" % [craft.shown_result(), carried])

	# A recipe with a tool, and the longest recipe: the window keeps its size.
	craft.choose_recipe(2)
	await process_frame
	_check(craft.shown_parts() == PackedStringArray(["Metal Bits: 0 / 3", "Smithing Hammer: 0 / 1"]),
		"a tool is listed after the ingredients (%s)" % ", ".join(craft.shown_parts()))
	at = skills.find("Brewing")
	if at >= 0:
		picker.select(at)
		picker.item_selected.emit(at)
		await process_frame
		craft.choose_recipe(0)
		await process_frame
		await process_frame
		_check(craft.shown_parts().size() == 5 and craft.size == size_one,
			"a recipe of five parts scrolls in its page: the window keeps its size (%s, was %s)" % [craft.size, size_one])
	inventory.base_slots[0] = null
	inventory.inventory_changed.emit()
	craft.visible = false

# ── Options ──────────────────────────────────────────────────────────────────

func _options(hud: Node, settings: Node) -> void:
	var options := _window(hud, "options_screen.gd")
	_check(options != null, "the HUD has an options window")
	if options == null:
		return
	options.visible = true
	await process_frame
	await process_frame
	_check(options.shown_pages() == PackedStringArray(["Graphics", "Audio", "Interface", "Keybinds"]) and options.shown_page() == "Graphics",
		"four pages, opened on Graphics (%s; on \"%s\")" % [", ".join(options.shown_pages()), options.shown_page()])
	var actions: Array = settings.REBINDABLE_ACTIONS
	var shown := 0
	for action: Dictionary in actions:
		var key: int = settings.keybinds.get(action["id"], KEY_NONE)
		if options.key_text(action["id"]) == OS.get_keycode_string(key):
			shown += 1
	_check(shown == actions.size(), "every action has a button showing its key (%d of %d)" % [shown, actions.size()])

	# Waiting for a key.
	options.show_page(3)
	await process_frame
	var sit: Button = options.key_button("toggle_sit")
	var jump: Button = options.key_button("jump")
	var sit_key: int = settings.keybinds["toggle_sit"]
	var jump_key: int = settings.keybinds["jump"]
	sit.button_pressed = true
	_check(options.is_listening() and sit.text == "Press a key", "a press on a key button waits for a key (\"%s\")" % sit.text)
	_key(KEY_ESCAPE)
	_check(not options.is_listening() and options.visible and not sit.button_pressed
			and settings.keybinds["toggle_sit"] == sit_key and sit.text == OS.get_keycode_string(sit_key),
		"Escape ends the wait, keeps the key and leaves the window open (\"%s\")" % sit.text)
	sit.button_pressed = true
	_key(KEY_ENTER)
	_check(not options.is_listening() and settings.keybinds["toggle_sit"] == sit_key,
		"a reserved key (Enter) is not bound: the wait ends and the key stays")
	sit.button_pressed = true
	jump.button_pressed = true
	_check(options.is_listening() and not sit.button_pressed and sit.text == OS.get_keycode_string(sit_key) and jump.text == "Press a key",
		"a press on another button moves the wait to it")
	_key(KEY_H)
	var bound := false
	for ev in InputMap.action_get_events("jump"):
		bound = bound or (ev is InputEventKey and (ev as InputEventKey).keycode == KEY_H)
	_check(not options.is_listening() and settings.keybinds["jump"] == KEY_H and bound and jump.text == "H" and not jump.button_pressed,
		"a key binds the action at once (jump on \"%s\")" % jump.text)
	var saved := ConfigFile.new()
	var read := saved.load(settings.save_path())
	_check(read == OK and int(saved.get_value("keybinds", "jump", KEY_NONE)) == KEY_H,
		"and is saved then, without Apply")
	# A press anywhere else ends the wait: the next key typed is not a
	# binding (it used to be taken, bound and saved, wherever it was typed).
	var jump_now: int = settings.keybinds["jump"]
	sit.button_pressed = true
	_click(options.get_global_rect().position + Vector2(options.size.x * 0.5, 30.0))
	_check(not options.is_listening() and not sit.button_pressed and sit.text == OS.get_keycode_string(sit_key),
		"a press anywhere else on the UI ends the wait (\"%s\")" % sit.text)
	# (A key no action and no window is on, so the press does nothing else.)
	_key(KEY_PAUSE)
	_check(settings.keybinds["toggle_sit"] == sit_key and settings.keybinds["jump"] == jump_now,
		"and the next key typed binds nothing")
	sit.button_pressed = true
	options.show_page(0)
	_check(not options.is_listening(), "a change of page ends a wait")
	options.show_page(3)
	sit.button_pressed = true
	options.visible = false
	_check(not options.is_listening(), "closing the window ends a wait")
	settings.keybinds["jump"] = jump_key
	settings.apply_keybinds()

	# A change never applied is not kept; Apply puts one in force.
	options.visible = true
	await process_frame
	var slider: HSlider = options.ui_scale_slider()
	var scale_was: float = settings.ui_scale
	var other := 1.25 if not is_equal_approx(scale_was, 1.25) else 1.0
	slider.value = other
	_check(options.shown_ui_scale() == "%d%%" % int(round(other * 100.0)), "the UI scale's number follows its slider (\"%s\")" % options.shown_ui_scale())
	options.visible = false
	options.visible = true
	_check(is_equal_approx(slider.value, scale_was) and is_equal_approx(settings.ui_scale, scale_was),
		"a change never applied is gone when the window is opened again")
	slider.value = other
	options.press_apply()
	_check(is_equal_approx(settings.ui_scale, other) and is_equal_approx(root.content_scale_factor, settings.game_ui_scale()),
		"Apply puts it in force (UI scale %.2f)" % settings.ui_scale)
	settings.ui_scale = scale_was
	settings.apply_ui_scale()
	options.visible = false
	await process_frame

	# A click on the window brings it to the front of one opened after it.
	options.visible = true
	await process_frame
	await process_frame
	options.position = Vector2(100.0, 100.0)
	var journal := _window(hud, "quest_journal.gd")
	journal.visible = true
	await process_frame
	await process_frame
	journal.position = Vector2(options.position.x + options.size.x + 40.0, 100.0)
	await process_frame
	var behind := options.get_index() < journal.get_index()
	_click(options.global_position + Vector2(options.size.x * 0.5, 36.0))
	await process_frame
	await process_frame
	_check(behind and options.get_index() > journal.get_index(),
		"a click on the options window brings it in front of a window opened after it")
	journal.visible = false
	options.visible = false
