extends SceneTree
# Headless probe for the five windows that are read more than used: the spell
# book, the quest journal, a body's loot, the trade window and the dialogue
# window. With the real HUD on a level 14 Human Cleric and no server it
# checks:
#   - the book has a tab for each kind the class has and opens on Spells
#     whichever list was filled first; a press reads a spell, and standing
#     never stages one; a tab the player clicks is kept when the lists
#     change; a press on a skill picks it up and a second puts it down;
#   - the journal lists the quests taken, and choosing one shows it;
#   - the loot window lists what the body holds, with the count on a stack;
#   - the trade window shows what the server says each side offers, who has
#     accepted, and closes when the server closes the trade;
#   - the dialogue window shows a tree's page with its responses numbered,
#     and a response moves to its page.
# What a window looks like and whether a text fits are tools/shot_windows.gd
# and tools/shot_dialogue.gd (a headless run cannot measure text).
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_reading_windows.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const LOOT_SCENE := "res://scenes/loot_window.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const ITEMS := "res://data/loot/items/"
# A body's bag as the loot window reads it (RemoteLootBag's fields).
const FAKE_BAG := """
extends Node
signal items_changed
var items: Array = []
var coin_platinum := 0
var coin_gold := 0
var coin_silver := 14
var coin_copper := 62
var bag_id := 9001
var creature_name := "Gnoll Raider"
func has_coins() -> bool:
	return true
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

func _item(file: String) -> Resource:
	return load(ITEMS + file)

func _run() -> void:
	root.size = SCREEN
	var stats = root.get_node("/root/PlayerStats")
	var spells = root.get_node("/root/Spells")
	var memorize = root.get_node("/root/Memorize")
	var hotkeys = root.get_node("/root/SocialHotkeys")
	var quests = root.get_node("/root/QuestManager")
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)
	stats.character_applied.emit()
	await process_frame
	await process_frame

	# ── The spell book ──────────────────────────────────────────────────────
	var book := _window(hud, "spell_book.gd")
	_check(book != null, "the HUD has a spell book")
	if book != null:
		book.visible = true
		await process_frame
		var kinds: PackedStringArray = book.shown_kinds()
		_check(kinds == PackedStringArray(["Spells", "Skills"]),
			"a Cleric's book has a Spells tab and a Skills tab (%s)" % ", ".join(kinds))
		_check(book.row_count() == spells.available.size() and String(book.row_cost(0)).ends_with("MP"),
			"the book opens on Spells, one row a spell (%d rows of %d spells, the first costs \"%s\")" % [
				book.row_count(), spells.available.size(), book.row_cost(0)])
		var first: String = book.row_text(0)
		book.press_row(0)
		_check(first != "" and book.shown_entry() == first, "a press on a row reads it (\"%s\")" % book.shown_entry())
		_check(String(book.shown_numbers()).begins_with("Mana "), "the spell's numbers lead with its mana (\"%s\")" % book.shown_numbers())
		_check(memorize.candidate == null and book.shown_hint() == "Sit down to memorize a spell.",
			"standing, a press stages nothing and the hint says to sit (\"%s\")" % book.shown_hint())
		# The player's own click on the Skills tab, then the lists changing
		# under the book (a level, a rank): the tab stays where it was put.
		book.get_node("Frame/Body/VBox/Mode").tab_chosen.emit(1)
		_check(String(book.row_cost(0)).ends_with("ST"), "the Skills tab lists skills (the first costs \"%s\")" % book.row_cost(0))
		spells.spells_changed.emit()
		_check(String(book.row_cost(0)).ends_with("ST"), "a tab the player clicked is kept when the spell list changes")
		var skill: String = book.row_text(0)
		book.press_row(0)
		_check(hotkeys.carried_skill != null and hotkeys.carried_skill.skill_name == skill
				and book.shown_hint() == "Now click a hotbar slot.",
			"a press on a skill picks it up for the hotbar (\"%s\", hint \"%s\")" % [skill, book.shown_hint()])
		book.press_row(0)
		_check(hotkeys.carried_skill == null, "a second press puts the skill down")

		# What is staged stays lit through a change of tab and a rebuild: a
		# click on its row puts it down, so it has to be seen to be staged.
		var tabs: Node = book.get_node("Frame/Body/VBox/Mode")
		tabs.tab_chosen.emit(0)
		var staged: SpellData = spells.available[1]
		memorize.set_candidate(staged)
		tabs.tab_chosen.emit(1)
		_check(book.chosen_row() == -1, "on the Skills tab a staged spell lights no row")
		tabs.tab_chosen.emit(0)
		_check(book.chosen_row() == 1 and book.shown_entry() == staged.spell_name and book.shown_hint() == "Now click a gem on the spell bar.",
			"back on Spells the staged spell's row is lit and read (row %d, \"%s\")" % [book.chosen_row(), book.shown_entry()])
		spells.spells_changed.emit()
		_check(book.chosen_row() == 1, "and stays lit when the spell list changes (row %d)" % book.chosen_row())
		memorize.clear()

		# The hint follows the player sitting down and standing up.
		var body: Node = (load("res://scenes/player.tscn") as PackedScene).instantiate()
		root.add_child(body)
		await process_frame
		book.visible = false
		book.visible = true
		body.set("state", body.PlayerState.SITTING)
		body.emit_signal("state_changed", body.PlayerState.SITTING)
		_check(book.shown_hint() == "Click a spell, then a gem on the spell bar, to memorize it.",
			"with the player seated the hint says what to click (\"%s\")" % book.shown_hint())
		body.set("state", body.PlayerState.STANDING)
		body.emit_signal("state_changed", body.PlayerState.STANDING)
		_check(book.shown_hint() == "Sit down to memorize a spell.",
			"and when the player stands it says to sit again (\"%s\")" % book.shown_hint())
		body.queue_free()
		await process_frame
		book.visible = false

	# ── The quest journal ───────────────────────────────────────────────────
	var journal := _window(hud, "quest_journal.gd")
	_check(journal != null, "the HUD has a quest journal")
	if journal != null:
		var defs: Dictionary = (load("res://data/quest_definitions.gd") as Script).get_script_constant_map()["ALL"]
		var taken: Array = []
		for id: String in defs:
			if taken.size() >= 2:
				break
			if quests.add_quest(defs[id], true):
				taken.append(defs[id])
		journal.visible = true
		await process_frame
		_check(journal.row_count() == taken.size() and journal.row_text(0) == String(taken[0]["name"]),
			"the journal lists the quests taken (%d rows, the first \"%s\")" % [journal.row_count(), journal.row_text(0)])
		_check(journal.shown_title() == "", "nothing is shown until a quest is chosen")
		journal.choose_row(1)
		_check(journal.shown_title() == String(taken[1]["name"]) and journal.shown_description() != "",
			"choosing a quest shows it (\"%s\")" % journal.shown_title())
		journal.visible = false

	# ── A body's loot ───────────────────────────────────────────────────────
	var script := GDScript.new()
	script.source_code = FAKE_BAG
	script.reload()
	var bag := Node.new()
	bag.set_script(script)
	bag.set("items", [
		{"item": _item("gnoll_tooth.tres"), "count": 2},
		{"item": _item("iron_short_sword.tres"), "count": 1},
	])
	root.add_child(bag)
	var loot = load(LOOT_SCENE).instantiate()
	loot.set("bag", bag)
	hud.add_child(loot)
	for i in 3:
		await process_frame
	_check(loot.row_count() == 2 and loot.row_text(0) == "Gnoll Tooth x2" and loot.row_text(1) == "Iron Short Sword",
		"the loot window lists what the body holds (\"%s\", \"%s\")" % [loot.row_text(0), loot.row_text(1)])
	bag.set("items", [{"item": _item("iron_short_sword.tres"), "count": 1}])
	bag.emit_signal("items_changed")
	_check(loot.row_count() == 1 and loot.row_text(0) == "Iron Short Sword", "and follows the bag when the server takes a stack out")
	# The stack chosen for Take is known by what it is, not by its row.
	bag.set("items", [
		{"item": _item("gnoll_tooth.tres"), "count": 2},
		{"item": _item("iron_short_sword.tres"), "count": 1},
		{"item": _item("bread_loaf.tres"), "count": 4},
	])
	bag.emit_signal("items_changed")
	loot.choose_row(1)
	bag.set("items", [
		{"item": _item("iron_short_sword.tres"), "count": 1},
		{"item": _item("bread_loaf.tres"), "count": 4},
	])
	bag.emit_signal("items_changed")
	_check(loot.chosen_row() == 0 and loot.take_is_offered(),
		"the chosen stack stays chosen when a stack above it is taken (row %d)" % loot.chosen_row())
	bag.set("items", [{"item": _item("bread_loaf.tres"), "count": 4}])
	bag.emit_signal("items_changed")
	_check(loot.chosen_row() == -1 and not loot.take_is_offered(),
		"and once it is taken nothing is chosen: Take never falls to the stack that took its row (row %d)" % loot.chosen_row())
	bag.queue_free()
	await process_frame
	await process_frame
	_check(not is_instance_valid(loot) or loot.is_queued_for_deletion(), "the window goes with its bag")

	# ── The trade window ────────────────────────────────────────────────────
	var trade := _window(hud, "trade_window.gd")
	_check(trade != null, "the HUD has a trade window")
	if trade != null:
		_check(not trade.visible, "the trade window is shut until the server opens a trade")
		trade._on_trade_opened(7, "Orm")
		trade._on_offer_update(true, PackedStringArray([ITEMS + "bread_loaf.tres"]), PackedInt32Array([6]), 0, 1, 20, 0)
		trade._on_offer_update(false, PackedStringArray([ITEMS + "iron_short_sword.tres"]), PackedInt32Array([1]), 0, 0, 0, 0)
		trade._on_accept_state(false, true)
		await process_frame
		var mine: PackedStringArray = trade.shown_offer(true)
		var theirs: PackedStringArray = trade.shown_offer(false)
		_check(trade.visible and mine.size() == 8 and mine[0] == "Bread Loaf" and mine[1] == "",
			"it shows what the server says is offered (mine: \"%s\")" % mine[0])
		_check(theirs[0] == "Iron Short Sword", "and what the partner offers (\"%s\")" % theirs[0])
		_check(trade.shown_accepted(false) and not trade.shown_accepted(true), "each side says whether it has accepted")
		trade._on_trade_closed(false, "")
		_check(not trade.visible, "it shuts when the server closes the trade")

	# ── The dialogue window ─────────────────────────────────────────────────
	var talk := _window(hud, "dialogue_window.gd")
	_check(talk != null, "the HUD has a dialogue window")
	if talk != null:
		var trees: Dictionary = (load("res://data/dialogue_definitions.gd") as Script).get_script_constant_map()["ALL"]
		var board: Dictionary = trees["Notice Board"]
		talk.open_for("Notice Board")
		await process_frame
		_check(talk.visible and talk.shown_text() == String(board["root"]["text"]), "a tree opens on its first page")
		var said: PackedStringArray = talk.shown_responses()
		var numbered := said.size() > 0
		for i in said.size():
			numbered = numbered and said[i].begins_with("%d.  " % (i + 1))
		_check(numbered, "its responses are numbered from 1 (%d of them, the first \"%s\")" % [said.size(), said[0] if said.size() > 0 else ""])
		var first_resp: Dictionary = board["root"]["responses"][0]
		var goes: String = first_resp.get("goto", "")
		(talk.get_node("Frame/Body/VBox/Responses").get_child(0) as Button).pressed.emit()
		await process_frame
		_check(goes != "" and talk.shown_text() == String(board[goes]["text"]), "a response moves to its page (\"%s\")" % goes)
		talk.visible = false

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
