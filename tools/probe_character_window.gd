extends SceneTree
# Headless probe for the Character window (scripts/character_window.gd), the
# one window that took the place of the character sheet and the paperdoll.
# With the real HUD on a level 14 Human Cleric it checks:
#   - there is one Character window and no paperdoll window, and the key that
#     opened the paperdoll is gone while C still opens this one;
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

	# Everything inside the frame, on each page.
	var pages: Control = window.get_node("Frame/Body/VBox/Pages")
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

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
