extends SceneTree
# Headless probe for the Character window (scripts/character_window.gd), the
# one window that took the place of the character sheet, the paperdoll and
# the inventory. With the real HUD on a level 14 Human Cleric it checks:
#   - there is one Character window and no paperdoll window, and the key that
#     opened the paperdoll is gone while C still opens this one;
#   - the inventory is a column of this window and the only one, and the key
#     that opened the inventory window (I) opens and closes this one;
#   - the name row says who the character is;
#   - all ten equipment slots are there, an empty one wears its mark and a
#     worn one its item (with the arrows' count on the quiver), and the
#     tooltip says which;
#   - a left click on a slot with something in the hand asks Equipment to
#     wear it there (seen by Equipment's own refusal of a sword for a Cleric);
#   - the Stats page shows what PlayerStats, Equipment and Encumbrance hold;
#   - the Skills page has a row for every skill the class trains and none for
#     one it does not, and a row follows its tracker;
#   - the Factions page leads with the alignment and lists what the server
#     has told of, by name;
#   - the inventory column shows what is carried and the purse as a column,
#     and the mouse over an item shows the window's tooltip for it;
#   - a right click on a bag opens it beside the window and lights its slot,
#     closing the window closes the bag, and with the window at the screen's
#     right edge a bag opens to its left, on the screen;
#   - everything the window holds lies inside its frame.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_character_window.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const CLUB := "res://data/loot/items/trainees_club.tres"
const SWORD := "res://data/loot/items/iron_short_sword.tres"
const ARROWS := "res://data/loot/items/arrow_bundle.tres"
const VEST := "res://data/loot/items/iron_chain_vest.tres"
const BREAD := "res://data/loot/items/bread_loaf.tres"
const POUCH := "res://data/loot/items/small_pouch.tres"
# The frame's own inset in the window (DraggablePanel.FRAME_INSET).
const FRAME_INSET := 15.0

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

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		root.push_input(ev)

# A press in canvas coordinates (the headless window is 64 px square, so a
# window-space event would land outside every panel).
func _click(p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev, true)

# The mouse to a place in canvas coordinates, so the control there is told
# the mouse is on it (and the one it left, that it has gone).
func _mouse_to(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	Input.parse_input_event(mv)
	Input.flush_buffered_events()
	root.push_input(mv, true)

func _scripts_under(node: Node, file: String, found: Array) -> void:
	var s := node.get_script() as Script
	if s != null and s.resource_path.ends_with(file):
		found.append(node)
	for c in node.get_children():
		_scripts_under(c, file, found)

func _run() -> void:
	root.size = SCREEN
	var stats = root.get_node("/root/PlayerStats")
	var equipment = root.get_node("/root/Equipment")
	var inventory = root.get_node("/root/Inventory")
	var alignment = root.get_node("/root/Alignment")
	var weapon_skills = root.get_node("/root/WeaponSkills")
	var log = root.get_node("/root/CombatLog")
	var lines: Array[String] = []
	log.line_added.connect(func(text: String, _type: int) -> void: lines.append(text))
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)

	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame

	# One window, and the old one gone.
	var found: Array = []
	_scripts_under(hud, "character_window.gd", found)
	_check(found.size() == 1, "the HUD has one Character window (%d)" % found.size())
	if found.is_empty():
		quit(1)
		return
	var window: Control = found[0]
	var old: Array = []
	_scripts_under(hud, "paperdoll_window.gd", old)
	_check(old.is_empty() and not InputMap.has_action("toggle_paperdoll"), "there is no paperdoll window and no key for one")
	_check(not window.visible, "it starts closed")
	_key(KEY_C)
	await process_frame
	_check(window.visible, "C opens it")
	await process_frame
	await process_frame

	# One window for the character and what they carry: the key that opened
	# the inventory window opens and closes this one.
	var panels: Array = []
	_scripts_under(hud, "inventory_panel.gd", panels)
	_check(panels.size() == 1 and panels[0] == window.inventory() and window.is_ancestor_of(panels[0]),
		"the inventory is a column of this window, and the only one in the HUD (%d)" % panels.size())
	_key(KEY_I)
	await process_frame
	_check(not window.visible, "I closes the window")
	_key(KEY_I)
	await process_frame
	_check(window.visible, "and I opens it")
	await process_frame
	await process_frame
	await process_frame

	# Who.
	_check(window.shown_name() == "Sigrid", "the name row leads with the name (%s)" % window.shown_name())
	_check(window.shown_who() == "Human Cleric  /  Lv. 14", "and says race, class and level (%s)" % window.shown_who())

	# Equipment.
	var cells := 0
	var marked := 0
	for slot: String in equipment.SLOTS:
		var cell = window.slot_cell(slot)
		if cell != null:
			cells += 1
			if cell.shows_mark() and not cell.has_picture():
				marked += 1
	_check(cells == equipment.SLOTS.size(), "every equipment slot has a cell (%d of %d)" % [cells, equipment.SLOTS.size()])
	_check(marked == cells, "an empty slot wears its mark (%d of %d)" % [marked, cells])
	_check(window.slot_tooltip_text("head") == "Head (empty)", "an empty slot's tooltip names it (%s)" % window.slot_tooltip_text("head"))
	var club: ItemData = load(CLUB)
	var arrows: ItemData = load(ARROWS)
	equipment.apply_remote_equip(equipment.SLOTS.find("weapon"), club, 1)
	equipment.apply_remote_equip(equipment.SLOTS.find("ammo"), arrows, 17)
	await process_frame
	var weapon_cell = window.slot_cell("weapon")
	_check(weapon_cell.has_picture() and not weapon_cell.shows_mark(), "a worn piece shows its picture in place of the mark")
	_check(window.slot_cell("ammo").shown_count() == "17", "the quiver shows its arrows (%s)" % window.slot_cell("ammo").shown_count())
	var tip: String = window.slot_tooltip_text("weapon")
	_check(tip.begins_with(club.item_name) and tip.ends_with("Right-click to unequip"), "a worn piece's tooltip is the item's, with how to take it off")
	equipment.apply_remote_unequip(equipment.SLOTS.find("ammo"))
	await process_frame
	_check(window.slot_cell("ammo").shows_mark(), "taken off, the slot wears its mark again")

	# A click with something in the hand goes to Equipment, which refuses a
	# sword for a Cleric before anything is sent.
	var sword: ItemData = load(SWORD)
	inventory.cursor_slot = {"item": sword, "count": 1}
	lines.clear()
	var at: Vector2 = weapon_cell.get_global_rect().get_center()
	_click(at)
	await process_frame
	_check(lines.size() == 1 and lines[0].contains("cannot wield"), "a click with a held item asks Equipment to wear it there (%s)" % ", ".join(lines))
	inventory.cursor_slot = null

	# Stats.
	_check(window.shown_stat("strength") == str(stats.strength) and window.shown_stat("wisdom") == str(stats.wisdom),
		"the Stats page shows the character's own numbers (STR %s, WIS %s)" % [window.shown_stat("strength"), window.shown_stat("wisdom")])
	_check(window.shown_stat("armor") == str(equipment.get_armor_class()), "the armor is what is worn (%s)" % window.shown_stat("armor"))
	# Armor is each worn piece scaled by its armor skill, so it follows the
	# skill: a rise used to show on the Skills page and not in this number.
	var armor_skills = root.get_node("/root/ArmorSkills")
	equipment.apply_remote_equip(equipment.SLOTS.find("chest"), load(VEST), 1)
	await process_frame
	armor_skills.apply_remote_score("chain", 0)
	var unskilled: String = window.shown_stat("armor")
	armor_skills.apply_remote_score("chain", armor_skills.get_cap("chain"))
	_check(window.shown_stat("armor") == str(equipment.get_armor_class()) and window.shown_stat("armor") != unskilled,
		"the armor follows the armor skill as it rises (%s unskilled, %s at the cap)" % [unskilled, window.shown_stat("armor")])
	equipment.apply_remote_unequip(equipment.SLOTS.find("chest"))
	await process_frame
	@warning_ignore("integer_division")
	var bonus: int = stats.strength / 5
	_check(window.shown_stat("attack") == "%d - %d" % [club.weapon_damage_min + bonus, club.weapon_damage_max + bonus],
		"the attack is the weapon's range and the Strength bonus (%s)" % window.shown_stat("attack"))
	var encumbrance = root.get_node("/root/Encumbrance")
	_check(window.shown_stat("weight") == "%.1f / %.1f" % [encumbrance.total_weight, encumbrance.capacity], "the weight is carried over capacity (%s)" % window.shown_stat("weight"))

	# Skills: group 0 is the weapon skills.
	var trained := ""
	var untrained := ""
	for skill: String in WeaponSkillDefinitions.ALL:
		if weapon_skills.get_cap(skill) > 0 and trained == "":
			trained = skill
		elif weapon_skills.get_cap(skill) == 0 and untrained == "":
			untrained = skill
	_check(trained != "" and untrained != "", "a Cleric trains some weapon skills and not others (%s, not %s)" % [trained, untrained])
	if trained != "" and untrained != "":
		var cap: int = weapon_skills.get_cap(trained)
		weapon_skills.apply_remote_snapshot({trained: cap / 2})
		await process_frame
		var row = window.skill_row(0, trained)
		_check(row.visible and row.shown_right() == "%d / %d" % [cap / 2, cap], "a trained skill's row shows score and cap (%s)" % row.shown_right())
		_check(absf(row.shown_bar() - float(cap / 2) / cap) < 0.01, "and a bar of how far along it is (%.2f)" % row.shown_bar())
		_check(not window.skill_row(0, untrained).visible, "a skill the class never trains has no row")

	# Factions.
	var before: Array = window.shown_factions()
	_check(before.size() == 1 and before[0][0] == "Alignment" and before[0][1] == alignment.alignment_tier,
		"the Factions page leads with the alignment (%s)" % str(before))
	alignment._on_server_faction("watch", "The Watch", 140.0, 5)
	alignment._on_server_faction("gnolls", "Gnoll Clans", -640.0, 1)
	await process_frame
	var after: Array = window.shown_factions()
	_check(after.size() == 3 and after[1] == ["Gnoll Clans", "Threatening"] and after[2] == ["The Watch", "Amiable"],
		"then every faction the server told of, by name, with its regard (%s)" % str(after))

	# The inventory column: what is carried, and the purse.
	var inv = window.inventory()
	var bread: ItemData = load(BREAD)
	var pouch: ItemData = load(POUCH)
	inventory.base_slots[0] = {"item": bread, "count": 3}
	inventory.base_slots[5] = {"item": pouch, "count": 1}
	inventory.bag_contents[5] = [null, {"item": bread, "count": 2}, null, null]
	inventory.inventory_changed.emit()
	await process_frame
	# (Untyped: a -s script that names a class which uses the autoloads fails
	# to compile before they exist.)
	var bread_cell = inv.base_cell(0)
	var bag_cell = inv.base_cell(5)
	_check(bread_cell.shown_name() == bread.item_name and bread_cell.shown_count() == "3",
		"a carried stack shows in its slot with its count (%s, %s)" % [bread_cell.shown_name(), bread_cell.shown_count()])
	_check(inv.base_cell(1).shown_name() == "" and not inv.base_cell(1).has_picture(), "an empty slot shows nothing")
	_check(bag_cell.shown_name() == pouch.item_name and bag_cell.shown_count() == "", "a bag shows as itself, with no count")
	stats.apply_remote_coins(2, 34, 16, 82)
	await process_frame
	var purse = inv.get_node("Coins")
	_check(purse.shown("platinum") == 2 and purse.shown("gold") == 34 and purse.shown("silver") == 16 and purse.shown("copper") == 82,
		"the purse shows each stack of coin as carried")
	var stacked: bool = purse.vertical
	for i in range(1, purse.get_child_count()):
		var above: Control = purse.get_child(i - 1)
		var below: Control = purse.get_child(i)
		if below.global_position.y < above.get_global_rect().end.y or absf(below.global_position.x - above.global_position.x) > 0.5:
			stacked = false
	_check(stacked, "as a column, one coin under another")

	# The mouse over a carried item shows the window's own tooltip for it.
	var item_tip: Control = window.get("_tooltip")
	var item_tip_label: Label = window.get("_tooltip_label")
	var screen_rect := Rect2(Vector2.ZERO, Vector2(SCREEN))
	_mouse_to(bread_cell.get_global_rect().get_center())
	await process_frame
	_check(item_tip.visible and item_tip_label.text.begins_with(bread.item_name),
		"the mouse over a carried item shows its tooltip (%s)" % item_tip_label.text.get_slice("\n", 0))
	_check(item_tip.visible and screen_rect.encloses(item_tip.get_global_rect()), "wholly on the screen (%s)" % item_tip.get_global_rect())
	_mouse_to(window.get_global_rect().position - Vector2(30.0, 30.0))
	await process_frame
	_check(not item_tip.visible, "and it goes when the mouse leaves the slot")

	# A bag opens beside the window; closing the window closes it.
	_click(bag_cell.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await process_frame
	await process_frame
	var bag = inv.bag_window(5)
	_check(bag != null and bag.visible, "a right click on a bag opens its window")
	if bag != null:
		var bag_rect: Rect2 = bag.get_global_rect()
		_check(bag.get_parent() == window.get_parent(), "a window of its own, beside this one under the HUD")
		_check(screen_rect.encloses(bag_rect) and bag_rect.position.x >= window.get_global_rect().end.x,
			"to the window's right, on the screen (%s)" % bag_rect)
		_check(bag_cell.get("_selected") == true, "and the bag's slot is lit while it is open")
		_key(KEY_I)
		await process_frame
		_check(not window.visible and not bag.visible, "closing the window closes the bag opened from it")
		_key(KEY_C)
		await process_frame
		await process_frame
		_check(window.visible and not bag.visible and bag_cell.get("_selected") == false,
			"the window back, the bag stays closed and its slot is unlit")
		_click(bag_cell.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		await process_frame
		_check(bag.visible and bag_cell.get("_selected") == true, "a second right click opens it again")
		_click(bag_cell.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		await process_frame
		_check(not bag.visible, "and a third closes it")

	# With the window at the screen's right edge there is no room to its
	# right: a bag opens to its left, still on the screen.
	inventory.base_slots[6] = {"item": pouch, "count": 1}
	inventory.bag_contents[6] = [null, null, null, null]
	inventory.inventory_changed.emit()
	window.position = Vector2(SCREEN.x - window.size.x, 120.0)
	await process_frame
	_click(inv.base_cell(6).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await process_frame
	await process_frame
	var left_bag = inv.bag_window(6)
	_check(left_bag != null and left_bag.visible and screen_rect.encloses(left_bag.get_global_rect())
			and left_bag.get_global_rect().end.x <= window.get_global_rect().position.x,
		"with the window at the screen's right edge a bag opens to its left, on the screen (%s)"
			% (left_bag.get_global_rect() if left_bag != null else Rect2()))
	# A bag too large for either side of the window is still kept on the
	# screen (a long-named bag at a large UI scale).
	var huge := Vector2(1500.0, 1000.0)
	var huge_at: Vector2 = inv._bag_place(huge, 0)
	_check(screen_rect.encloses(Rect2(huge_at, huge)), "a bag with room on neither side is still placed on the screen (%s)" % huge_at)
	# The slot emptied, its bag's window goes.
	inventory.base_slots[6] = null
	inventory.bag_contents[6] = null
	inventory.inventory_changed.emit()
	await process_frame
	_check(inv.bag_window(6) == null, "a bag's window goes when its slot no longer holds the bag")
	window.centre_on_screen()
	await process_frame

	# Everything inside the frame, on each page.
	var pages: Control = window.get_node("Frame/Body/Cols/VBox/Pages")
	var inside := true
	var worst := ""
	for page in pages.page_count():
		pages.current = page
		await process_frame
		await process_frame
		var frame: Control = window.get_node("Frame")
		var needs: Vector2 = frame.get_combined_minimum_size() + Vector2.ONE * FRAME_INSET * 2.0
		if needs.x > window.size.x + 0.5 or needs.y > window.size.y + 0.5:
			inside = false
			worst = "page %d needs %s, the window is %s" % [page, needs, window.size]
	_check(inside, "the window is as big as what it holds, on every page%s" % ("" if inside else ": " + worst))
	var rect: Rect2 = window.get_global_rect()
	var stray := 0
	for slot: String in equipment.SLOTS:
		if not rect.encloses(window.slot_cell(slot).get_global_rect()):
			stray += 1
	_check(stray == 0, "every equipment slot lies inside the window (%d outside)" % stray)
	rect = window.get_global_rect()
	var carried: Array[Control] = [inv.trash_cell(), inv.get_node("StackBtn"), inv.get_node("Coins")]
	for i in inventory.BASE_SLOT_COUNT:
		carried.append(inv.base_cell(i))
	var outside := 0
	for piece in carried:
		if not rect.encloses(piece.get_global_rect()):
			outside += 1
	_check(outside == 0, "the eight slots, the purse, Stack all and the trash can lie inside it too (%d outside)" % outside)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
