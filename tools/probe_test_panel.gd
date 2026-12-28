extends SceneTree
# Headless probe for the GM Test Panel, with the real panel and no server. The
# panel was a strip of folding sections; it is a window of the kit now, a tab
# per section. It checks:
#   - the panel is one window on the Rime Iron frame with the pages Self,
#     Items, World, Combat and Factions, Self showing, and it first stands at
#     the right of the screen, wholly on it;
#   - every button the panel had is still there, by its words, on its page,
#     and the four that take something away are marked;
#   - a tab shows its own page and no other, and the window keeps its size;
#   - the item list holds every registry item with its picture and kind, shows
#     whole rows, and the search narrows it (the first row chosen each time);
#   - with no world connection a server-routed button says so once, says
#     nothing was asked, and sends nothing;
#   - connected, Give Selected Item and a right click on a row ask the server
#     for that item at the quantity set, a left click only chooses, the
#     loadout buttons ask for their items, and the chat says what was asked
#     and never that it was granted;
#   - the clock's presets, slider and Pause Cycle drive TimeOfDay, and the two
#     drop-downs name the mobs they spawn;
#   - a faction row follows the server's standing, and moving its slider
#     changes the number beside it and not the standing;
#   - the close button hides the panel and says how to bring it back.
# What it looks like is tools/shot_windows.gd --gm.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_test_panel.gd

const PANEL_SCRIPT := "res://scripts/test_panel.gd"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const NOT_CONNECTED := "TestPanel: not connected to the world server."
const PAGES := ["Self", "Items", "World", "Combat", "Factions"]
# Every button of the panel but the Factions page's (one Set a faction).
const BUTTONS := {
	"Self": ["Full Heal", "Trigger Death", "Fling 5 m", "Fling 20 m", "10", "25", "50", "100", "Land",
		"Obstacle Outlines", "Grant 250 XP", "Level Up", "1,000 Copper", "1p 5g 5s", "Clear Money",
		"Add Test Quest", "Complete Test Quest"],
	"Items": ["Give Selected Item", "Bow", "Proc Weapon", "Bags", "Food & Drink", "Crafting Materials"],
	"World": ["Dawn", "Noon", "Dusk", "Night", "Spawn Normal", "Spawn Named", "Despawn All Enemies"],
	"Combat": ["Take 20 dmg", "Hit Target (20)", "Miss Target", "Evade Target"],
}
# The ones that take something away: [page, words].
const GRAVE := [["Self", "Trigger Death"], ["Self", "Clear Money"], ["World", "Despawn All Enemies"],
	["Combat", "Take 20 dmg"]]
# Server-routed buttons pressed with no connection: [page, words].
const OFFLINE_PRESSES := [["Items", "Give Selected Item"], ["Items", "Bow"], ["Items", "Food & Drink"],
	["Items", "Crafting Materials"], ["Self", "1,000 Copper"], ["Self", "Fling 5 m"], ["Self", "10"],
	["World", "Spawn Normal"], ["World", "Despawn All Enemies"], ["Factions", "Set"]]
const ITEM_ROWS_SHOWN := 4

var _fails := 0
var _window
var _lines: PackedStringArray = []
var _gm_lines: PackedStringArray = []

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _on_line(text: String, _type: int) -> void:
	_lines.append(text)

func _on_gm_line(line: String) -> void:
	_gm_lines.append(line)

# Presses a button by its words; what the chat and the wire heard since is in
# _lines and _gm_lines.
func _press(page: String, words: String) -> void:
	_lines.clear()
	_gm_lines.clear()
	var b: Button = _window.button(page, words)
	if b == null:
		_check(false, "the %s page has a \"%s\" button to press" % [page, words])
		return
	b.pressed.emit()

func _asked_lines() -> int:
	var count := 0
	for line in _lines:
		if line.begins_with("Asked the server") or line.begins_with("Crafting materials"):
			count += 1
	return count

func _said_granted() -> bool:
	for line in _lines:
		if "ranted" in line:
			return true
	return false

func _run() -> void:
	root.size = SCREEN
	var net: Node = root.get_node("/root/Net")
	var log: Node = root.get_node("/root/CombatLog")
	var registry: Node = root.get_node("/root/ItemRegistry")
	var tod: Node = root.get_node("/root/TimeOfDay")
	var alignment: Node = root.get_node("/root/Alignment")
	log.line_added.connect(_on_line)
	net.gm_line_sent.connect(_on_gm_line)

	var panel: CanvasLayer = (load(PANEL_SCRIPT) as GDScript).new()
	root.add_child(panel)
	await _frames(5)
	_window = panel.call("window")

	# ── One window, on the frame, on the screen ──────────────────────────
	var windows := 0
	for child in panel.get_children():
		if child is DraggablePanel:
			windows += 1
	_check(windows == 1 and _window is DraggablePanel, "the panel is one window (%d found)" % windows)
	_check(_window.get_node_or_null("Frame") != null, "the window is built on the Rime Iron frame")
	_check(Array(_window.page_names()) == PAGES, "the pages are %s (%s)" % [", ".join(PAGES), ", ".join(_window.page_names())])
	_check(_window.shown_page() == "Self", "the Self page shows first (%s)" % _window.shown_page())
	var rect: Rect2 = _window.get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(rect), "the window first stands wholly on the screen (%s)" % rect)
	_check(is_equal_approx(rect.end.x, SCREEN.x - float(panel.RIGHT_ROOM)) and is_equal_approx(rect.position.y, float(panel.TOP_ROOM)),
		"it stands at the right, clear of the spell bar and the clock (%s)" % rect.position)

	# ── Every button, by its words ───────────────────────────────────────
	for page: String in BUTTONS:
		var found: PackedStringArray = []
		for b: Button in _window.buttons(page):
			found.append(b.text)
		_check(Array(found) == BUTTONS[page], "the %s page's buttons are as listed (%s)" % [page, ", ".join(found)])
	var sets := 0
	for b: Button in _window.buttons("Factions"):
		if b.text == "Set":
			sets += 1
	_check(sets == FactionDefinitions.ALL.size() and sets == _window.buttons("Factions").size(),
		"the Factions page has one Set a faction and nothing else to press (%d of %d)" % [sets, FactionDefinitions.ALL.size()])
	var warning: Color = UITheme.palette_colour("warning")
	for pair: Array in GRAVE:
		var grave: Button = _window.button(pair[0], pair[1])
		_check(grave != null and grave.get_theme_color("font_color").is_equal_approx(warning),
			"\"%s\" is marked as taking something away" % pair[1])
	var plain: Button = _window.button("Self", "Full Heal")
	_check(plain != null and not plain.get_theme_color("font_color").is_equal_approx(warning), "\"Full Heal\" is not")

	# ── The tabs ─────────────────────────────────────────────────────────
	var size_before: Vector2 = _window.size
	var pages: Node = _window.get_node("Frame/Body/VBox/Pages")
	for page_name: String in PAGES:
		_window.show_page(page_name)
		await _frames(2)
		var showing: PackedStringArray = []
		for page in pages.get_children():
			if (page as Control).visible:
				showing.append(String(page.name))
		_check(Array(showing) == [page_name] and _window.shown_page() == page_name,
			"the %s tab shows its own page and no other (%s)" % [page_name, ", ".join(showing)])
		_check(_window.size.is_equal_approx(size_before), "the window keeps its size on the %s page (%s)" % [page_name, _window.size])

	# ── The item list ────────────────────────────────────────────────────
	_window.show_page("Items")
	await _frames(2)
	var list: UIRowList = panel.get("_item_list")
	var filter: LineEdit = panel.get("_item_filter")
	var quantity: SpinBox = panel.get("_item_qty")
	var all_items: Array = registry.all_items()
	_check(list.row_count() == all_items.size() and all_items.size() > 100,
		"the list holds every registry item (%d of %d)" % [list.row_count(), all_items.size()])
	_check(list.selected == 0, "the first item is chosen")
	var first: UIRow = list.row(0)
	_check(first.shown_text() == all_items[0].item_name and first.has_picture() and first.shown_mid() != "",
		"a row shows the item's name, picture and kind (%s, %s)" % [first.shown_text(), first.shown_mid()])
	var whole := ITEM_ROWS_SHOWN * UIRow.HEIGHT + (ITEM_ROWS_SHOWN - 1) * UIRowList.GAP
	_check(is_equal_approx(list.size.y, whole), "the list shows %d whole rows (%d px of %d)" % [ITEM_ROWS_SHOWN, int(list.size.y), int(whole)])
	filter.text = "bread"
	filter.text_changed.emit("bread")
	var narrowed := list.row_count()
	var all_match := narrowed > 0
	for i in narrowed:
		if not ("bread" in list.row(i).shown_text().to_lower()):
			all_match = false
	_check(all_match and narrowed < all_items.size(), "the search narrows the list to the names that hold it (%d rows)" % narrowed)
	_check(list.selected == 0, "the first of them is chosen")
	filter.text = "zzzz"
	filter.text_changed.emit("zzzz")
	_check(list.row_count() == 0 and list.selected == -1, "a search nothing matches leaves no rows and nothing chosen")
	_press("Items", "Give Selected Item")
	_check(Array(_lines) == ["Select an item first."] and _gm_lines.is_empty(), "Give with nothing chosen says so and sends nothing (%s)" % ", ".join(_lines))
	filter.text = ""
	filter.text_changed.emit("")
	_check(list.row_count() == all_items.size() and list.selected == 0, "an empty search shows every item again")

	# ── No world connection: said once, nothing asked, nothing sent ──────
	for pair: Array in OFFLINE_PRESSES:
		_window.show_page(pair[0])
		_press(pair[0], pair[1])
		_check(Array(_lines) == [NOT_CONNECTED] and _gm_lines.is_empty(),
			"offline, \"%s\" says it is not connected, once, and sends nothing (%s)" % [pair[1], " | ".join(_lines)])

	# ── Connected: the server is asked, and the chat says what was asked ──
	net.set("_state", net.State.CONNECTED_APP)
	_window.show_page("Items")
	quantity.value = 3
	list.selected = 2
	var third: String = all_items[2].item_name
	_press("Items", "Give Selected Item")
	_check(Array(_gm_lines) == ["give %s 3" % third], "Give Selected Item asks the server for the chosen item, three of it (%s)" % ", ".join(_gm_lines))
	_check(Array(_lines) == ["Asked the server for 3x %s." % third], "the chat says what was asked (%s)" % ", ".join(_lines))
	_lines.clear()
	_gm_lines.clear()
	list.row(1).pressed.emit(MOUSE_BUTTON_LEFT)
	_check(list.selected == 1 and _gm_lines.is_empty() and _lines.is_empty(), "a left click on a row chooses it and asks for nothing")
	list.row(4).pressed.emit(MOUSE_BUTTON_RIGHT)
	var fifth: String = all_items[4].item_name
	_check(Array(_gm_lines) == ["give %s 3" % fifth], "a right click on a row asks for that item (%s)" % ", ".join(_gm_lines))
	_check(list.selected == 1, "and leaves the chosen row as it was")
	quantity.value = 1
	var loadouts := {
		"Bow": [["res://data/loot/items/hunters_shortbow.tres", 1]],
		"Proc Weapon": [["res://data/loot/items/flamebrand.tres", 1]],
		"Bags": [["res://data/loot/items/small_pouch.tres", 2]],
		"Food & Drink": [["res://data/loot/items/bread_loaf.tres", 5], ["res://data/loot/items/water_flask.tres", 5]],
	}
	for words: String in loadouts:
		var want_gm: Array = []
		var want_said: Array = []
		for entry: Array in loadouts[words]:
			var item_name: String = load(entry[0]).item_name
			want_gm.append("give %s %d" % [item_name, entry[1]])
			want_said.append("Asked the server for %dx %s." % [entry[1], item_name])
		_press("Items", words)
		_check(Array(_gm_lines) == want_gm and Array(_lines) == want_said,
			"\"%s\" asks for %s and says so (%s)" % [words, ", ".join(want_gm), " | ".join(_lines)])
	_press("Items", "Crafting Materials")
	var stacks := _gm_lines.size()
	_check(stacks > 30 and Array(_lines) == ["Crafting materials: asked the server for %d stacks." % stacks],
		"\"Crafting Materials\" asks for every stack and says how many (%d: %s)" % [stacks, " | ".join(_lines)])
	_check(not _said_granted(), "no line says anything was granted")
	net.set("_state", net.State.DISCONNECTED)

	# ── The clock and the spawns ─────────────────────────────────────────
	_window.show_page("World")
	await _frames(2)
	var was_paused: bool = tod.paused
	var was_time: float = tod.time_of_day
	var slider: HSlider = panel.get("_time_slider")
	var time_label: Label = panel.get("_time_label")
	var pause: CheckBox = null
	for row in pages.get_node("World").get_children():
		for c in row.get_children():
			if c is CheckBox:
				pause = c
	_check(pause != null and pause.text == "Pause Cycle", "the World page has a Pause Cycle tick")
	if pause != null:
		pause.button_pressed = true
		_check(tod.paused, "ticking it holds the sky still")
	_press("World", "Noon")
	_check(is_equal_approx(tod.time_of_day, 0.5) and is_equal_approx(slider.value, 12.0) and time_label.text == "12:00",
		"Noon sets the clock, the slider and the time shown (%s)" % time_label.text)
	slider.value = 18.5
	_check(is_equal_approx(tod.time_of_day, 18.5 / 24.0) and time_label.text == "18:30", "the slider sets the hour (%s)" % time_label.text)
	if pause != null:
		pause.button_pressed = false
		_check(not tod.paused, "unticking it lets the sky run")
	tod.paused = was_paused
	tod.time_of_day = was_time
	var mobs: OptionButton = panel.get("_normal_mob_opt")
	var mob_names: Array = []
	for i in mobs.item_count:
		mob_names.append(mobs.get_item_text(i))
	var want_mobs: Array = []
	for mob: Dictionary in panel.NORMAL_MOBS:
		want_mobs.append(mob["name"])
	_check(mob_names == want_mobs, "the Mob drop-down names the camp mobs (%s)" % ", ".join(mob_names))
	var named: OptionButton = panel.get("_named_mob_opt")
	var named_ok := named.item_count == NamedMobDefinitions.ALL.size()
	var keys: Array = NamedMobDefinitions.ALL.keys()
	for i in mini(named.item_count, keys.size()):
		if named.get_item_text(i) != String(NamedMobDefinitions.ALL[keys[i]].get("display_name", keys[i])):
			named_ok = false
	_check(named_ok, "the Named drop-down names every named mob as the game names it (%d)" % named.item_count)

	# ── A faction row follows the server ─────────────────────────────────
	_window.show_page("Factions")
	await _frames(2)
	var rows_ok := true
	for f: Dictionary in FactionDefinitions.ALL:
		if not panel.get("_faction_labels").has(f["id"]):
			rows_ok = false
	_check(rows_ok, "every faction has a row")
	var faction: Dictionary = FactionDefinitions.ALL[0]
	var id: String = faction["id"]
	var standing: Label = panel.get("_faction_labels")[id]
	var f_slider: HSlider = panel.get("_faction_sliders")[id]
	var number: Label = panel.get("_faction_numbers")[id]
	alignment.faction_changed.emit(id, faction["name"], -760.0, 0)
	_check(standing.text == "-760 (Scowls)" and is_equal_approx(f_slider.value, -760.0) and number.text == "-760",
		"the server's standing moves the line, the slider and the number (%s, %s)" % [standing.text, number.text])
	f_slider.value = 500.0
	_check(number.text == "500" and standing.text == "-760 (Scowls)",
		"moving the slider changes the number beside it and not the standing (%s, %s)" % [number.text, standing.text])
	alignment.faction_changed.emit(id, faction["name"], 120.0, 5)
	_check(standing.text == "120 (Amiable)" and is_equal_approx(f_slider.value, 120.0) and number.text == "120",
		"the next standing from the server takes the slider back (%s)" % standing.text)

	# ── The close button ─────────────────────────────────────────────────
	var close: Button = null
	for c in _window.get_node("Frame/Header").get_children():
		if c is Button and (c as Button).theme_type_variation == &"CloseButton":
			close = c
	_check(close != null and close.visible, "the window has a close button")
	var stood: Vector2 = _window.position
	_lines.clear()
	if close != null:
		close.pressed.emit()
	_check(not panel.visible and Array(_lines) == [String(panel.SAID_HIDDEN)], "it hides the panel and says how to bring it back (%s)" % ", ".join(_lines))
	panel.visible = true
	await _frames(2)
	_check(_window.position.is_equal_approx(stood), "shown again, the window stands where it was")

	print("")
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
