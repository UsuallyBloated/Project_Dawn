extends SceneTree
# Headless probe for the vault in the cursor grammar (PD_W0032; user,
# 2026-11-06 and 11-09: lift from the vault, swap on an occupied cell, full
# bags in the bank). The client holds no vault state of its own: it mirrors
# the server's snapshot and decides only WHICH request a click is. So this
# checks the mirror (a banked bag and what it holds), the click rules (an
# empty hand lifts, a held stack is placed into the cell clicked, a right
# click opens a banked bag or quick-withdraws), the refusals said before
# anything is sent (a bag into a banked bag, NO DROP into the shared vault,
# loose or inside a held bag), the window on a banked bag, and that the bank
# being open no longer stops a carried bag from opening. On the old code a
# click on a vault cell with an empty hand did nothing, a held bag was refused
# by every vault, and a held stack went to whichever slot the server chose.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_vault_grammar.gd

const BREAD := "res://data/loot/items/bread_loaf.tres"
const POTION := "res://data/loot/items/minor_healing_potion.tres"
const POUCH := "res://data/loot/items/small_pouch.tres"
const SWORD := "res://data/loot/items/iron_short_sword.tres"
const SHIRT := "res://data/loot/items/ragged_shirt.tres"   # NO DROP

var _fails: int = 0

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1

# The autoloads join the tree after _initialize, so the checks run on the
# first frame.
func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _click(button: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev

func _run() -> void:
	var inv = root.get_node("/root/Inventory")
	var net = root.get_node("/root/Net")
	var banker = root.get_node("/root/BankerManager")
	var log = root.get_node("/root/CombatLog")
	net._char_id = 7
	var lines: Array[String] = []
	log.line_added.connect(func(text: String, _type: int) -> void: lines.append(text))
	# Every request a click sends, as [kind, shared, vault slot, inner slot, to_cursor].
	var asked: Array = []
	banker.vault_move_requested.connect(func(shared: bool, slot: int, inner: int, to_cursor: bool) -> void:
		asked.append(["move", shared, slot, inner, to_cursor]))
	banker.vault_withdraw_requested.connect(func(shared: bool, slot: int, inner: int) -> void:
		asked.append(["withdraw", shared, slot, inner]))
	var bread: ItemData = load(BREAD)
	var pouch: ItemData = load(POUCH)
	var sword: ItemData = load(SWORD)
	var shirt: ItemData = load(SHIRT)
	_check(shirt.no_drop, "the test's NO DROP item is NO DROP")

	# ── The mirror ──────────────────────────────────────────────────────────
	# Personal vault: bread in slot 0, a pouch in slot 2 holding potions and
	# bread, and one row for a bag that is not there.
	banker._on_bank_item_snapshot(false,
		PackedInt32Array([0, 2]), PackedStringArray([BREAD, POUCH]), PackedInt32Array([7, 1]),
		PackedInt32Array([2, 2, 5]), PackedInt32Array([0, 3, 0]),
		PackedStringArray([POTION, BREAD, BREAD]), PackedInt32Array([2, 4, 9]))
	_check(banker.vault_cell(false, 0)["count"] == 7, "the vault's own slot is mirrored")
	var inner: Array = banker.get_vault_bag(false, 2)
	_check(inner.size() == pouch.bag_num_slots, "a banked bag has its slots (%d)" % inner.size())
	_check(inner[0] != null and inner[0]["item"].resource_path == POTION and inner[0]["count"] == 2
		and inner[3] != null and inner[3]["count"] == 4 and inner[1] == null,
		"and what it holds, in its slots")
	_check(banker.vault_cell(false, 2, 3)["item"].resource_path == BREAD, "an inner cell reads through vault_cell")
	_check(banker.get_vault_bag(false, 5).is_empty() and banker.get_vault_bag(false, 0).is_empty(),
		"a slot with no bag has no inner slots (the stray row is dropped)")
	_check(banker.vault_cell(false, 2, 9) == null and banker.vault_cell(false, 99) == null,
		"a cell that does not exist reads as empty")

	# ── The click rules ─────────────────────────────────────────────────────
	inv.cursor_slot = null
	inv.cursor_bag_contents = []
	_check(not banker.click_cell(false, 1) and asked.is_empty(), "an empty hand on an empty cell asks nothing")
	_check(banker.click_cell(false, 0) and asked[-1] == ["move", false, 0, -1, true],
		"an empty hand on a filled cell lifts it (%s)" % [asked])
	_check(banker.click_cell(false, 2, 3) and asked[-1] == ["move", false, 2, 3, true],
		"and lifts from inside a banked bag")
	inv.cursor_slot = {"item": sword, "count": 1}
	_check(banker.click_cell(false, 1) and asked[-1] == ["move", false, 1, -1, false],
		"a held stack is placed into the empty cell clicked")
	_check(banker.click_cell(false, 0) and asked[-1] == ["move", false, 0, -1, false],
		"and onto a filled one (the server merges or swaps)")
	_check(banker.click_cell(false, 2, 1) and asked[-1] == ["move", false, 2, 1, false],
		"and into a banked bag's inner slot")

	# A held bag goes into a vault slot, never into a banked bag.
	var n := asked.size()
	inv.cursor_slot = {"item": pouch, "count": 1}
	inv.cursor_bag_contents = [null, {"item": bread, "count": 2}, null, null]
	_check(banker.click_cell(false, 4) and asked[-1] == ["move", false, 4, -1, false],
		"a held bag with things in it goes into a vault slot")
	n = asked.size()
	_check(not banker.click_cell(false, 2, 1) and asked.size() == n, "but not into a banked bag")
	_check(lines.has("A bag cannot go inside a bag."), "with the server's line (%s)" % [lines])

	# NO DROP and the shared vault.
	inv.cursor_slot = {"item": shirt, "count": 1}
	inv.cursor_bag_contents = []
	lines.clear()
	n = asked.size()
	_check(not banker.click_cell(true, 0) and asked.size() == n, "NO DROP is not placed in the shared vault")
	_check(lines.has(inv.NO_DROP_REFUSAL), "with the NO DROP line (%s)" % [lines])
	_check(banker.click_cell(false, 5) and asked[-1] == ["move", false, 5, -1, false], "its own vault takes it")
	inv.cursor_slot = {"item": pouch, "count": 1}
	inv.cursor_bag_contents = [null, null, {"item": shirt, "count": 1}, null]
	lines.clear()
	n = asked.size()
	_check(not banker.click_cell(true, 0) and asked.size() == n and lines.has(inv.NO_DROP_REFUSAL),
		"nor a bag carrying NO DROP")
	_check(banker.click_cell(false, 5), "which its own vault takes too")
	inv.cursor_bag_contents = [null, {"item": bread, "count": 2}, null, null]
	_check(banker.click_cell(true, 0) and asked[-1] == ["move", true, 0, -1, false],
		"a bag of ordinary things goes into the shared vault")

	# The quick withdraw.
	inv.cursor_slot = null
	inv.cursor_bag_contents = []
	n = asked.size()
	_check(banker.quick_withdraw(false, 0) and asked[-1] == ["withdraw", false, 0, -1], "a stack is quick-withdrawn")
	_check(banker.quick_withdraw(false, 2, 0) and asked[-1] == ["withdraw", false, 2, 0], "and one from inside a banked bag")
	n = asked.size()
	_check(not banker.quick_withdraw(false, 2) and not banker.quick_withdraw(false, 1) and asked.size() == n,
		"a bag is not (it leaves by hand), nor an empty cell")

	# ── The bank window ─────────────────────────────────────────────────────
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	var bank = load("res://scenes/bank_window.tscn").instantiate()
	hud.add_child(bank)
	await process_frame
	bank.open_for("Thalia Mourne")
	await process_frame
	_check(banker.bank_is_open, "the bank is open")
	var bag_tip: String = bank.vault_tooltip_text(false, 2)
	_check(bag_tip.begins_with(pouch.item_name) and bag_tip.contains("Right-click to open"),
		"a banked bag's tooltip names it and says how to open it (%s)" % bag_tip.replace("\n", " / "))
	var stack_tip: String = bank.vault_tooltip_text(false, 0)
	_check(stack_tip.begins_with(bread.item_name) and stack_tip.contains("Right-click to withdraw"),
		"a stack's names it and says how to withdraw it (%s)" % stack_tip.replace("\n", " / "))
	_check(bank.vault_tooltip_text(false, 1) == "", "an empty slot has no tooltip")
	var bag_cell: UISlot = bank._personal_cells[2]
	var stack_cell: UISlot = bank._personal_cells[0]
	_check(bag_cell.has_picture() and bag_cell.shown_count() == "", "a banked bag is drawn with its picture and no number")
	_check(stack_cell.has_picture() and stack_cell.shown_count() == "7", "a banked stack with its picture and its count (%s)" % stack_cell.shown_count())

	n = asked.size()
	bank._on_vault_cell_input(_click(MOUSE_BUTTON_LEFT), false, 0)
	_check(asked.size() == n + 1 and asked[-1] == ["move", false, 0, -1, true], "a left click on a cell lifts it")
	bank._on_vault_cell_input(_click(MOUSE_BUTTON_RIGHT), false, 0)
	_check(asked[-1] == ["withdraw", false, 0, -1], "a right click on a stack withdraws it")
	n = asked.size()
	bank._on_vault_cell_input(_click(MOUSE_BUTTON_RIGHT), false, 2)
	await process_frame
	var bag_win = bank._bag_windows.get([false, 2])
	_check(asked.size() == n and bag_win != null and bag_win.visible, "a right click on a banked bag opens it and asks nothing")
	_check(bag_win is DraggablePanel and bag_win.get_parent() == hud and bag_win.z_index == 0,
		"its window is a window of its own beside the bank's")
	_check(bag_win._slot_cells.size() == pouch.bag_num_slots, "with a cell for each of the bag's slots")
	var first: UISlot = bag_win._slot_cells[0]
	_check(first.shown_name() == "Minor Healing Potion" and first.shown_count() == "2",
		"showing what the bag holds (%s x%s)" % [first.shown_name(), first.shown_count()])

	# Clicks inside the banked bag.
	bag_win._on_slot_input(_click(MOUSE_BUTTON_LEFT), 0)
	_check(asked[-1] == ["move", false, 2, 0, true], "a left click inside it lifts")
	bag_win._on_slot_input(_click(MOUSE_BUTTON_RIGHT), 3)
	_check(asked[-1] == ["withdraw", false, 2, 3], "a right click inside it withdraws")
	inv.cursor_slot = {"item": sword, "count": 1}
	bag_win._on_slot_input(_click(MOUSE_BUTTON_LEFT), 1)
	_check(asked[-1] == ["move", false, 2, 1, false], "and a held stack is placed inside it")
	bag_win._on_slot_input(_click(MOUSE_BUTTON_RIGHT), 3)
	_check(asked[-1] == ["withdraw", false, 2, 3], "a right click inside it still withdraws while holding")
	bank._on_vault_cell_input(_click(MOUSE_BUTTON_RIGHT), false, 0)
	_check(asked[-1] == ["withdraw", false, 0, -1], "as one on a vault stack does")
	inv.cursor_slot = null

	# The window follows the server: new contents repaint, and it closes when
	# its slot no longer holds a bag, or with the bank.
	banker._on_bank_item_snapshot(false,
		PackedInt32Array([2]), PackedStringArray([POUCH]), PackedInt32Array([1]),
		PackedInt32Array([2]), PackedInt32Array([0]), PackedStringArray([BREAD]), PackedInt32Array([11]))
	_check(first.shown_name() == "Bread Loaf" and first.shown_count() == "11",
		"a new snapshot repaints the bag (%s x%s)" % [first.shown_name(), first.shown_count()])
	bank.visible = false
	_check(not bag_win.visible and not banker.bank_is_open, "closing the bank closes its bag windows")
	bank.visible = true
	bank._on_vault_cell_input(_click(MOUSE_BUTTON_RIGHT), false, 2)
	_check(bag_win.visible, "and the bag opens again")
	banker._on_bank_item_snapshot(false,
		PackedInt32Array([2]), PackedStringArray([BREAD]), PackedInt32Array([3]),
		PackedInt32Array(), PackedInt32Array(), PackedStringArray(), PackedInt32Array())
	await process_frame
	_check(not bank._bag_windows.has([false, 2]) and not is_instance_valid(bag_win),
		"the window goes when its slot no longer holds a bag")
	_check(banker.get_vault_bag(false, 2).is_empty(), "and the mirror forgets the bag's contents")

	# ── A carried bag still opens with the bank open ────────────────────────
	# The inventory is a column of the Character window.
	var char_win = load("res://scenes/character_window.tscn").instantiate()
	hud.add_child(char_win)
	var inv_win = char_win.inventory()
	await process_frame
	await process_frame
	for i in inv.BASE_SLOT_COUNT:
		inv.base_slots[i] = null
		inv.bag_contents[i] = null
	inv.base_slots[1] = {"item": pouch, "count": 1}
	inv.bag_contents[1] = [null, null, null, null]
	inv.inventory_changed.emit()
	_check(banker.bank_is_open, "the bank is still open")
	inv_win._on_cell_input(_click(MOUSE_BUTTON_RIGHT), 1)
	await process_frame
	var carried = inv_win._bag_windows[1]
	_check(carried != null and carried.visible and carried.get_script().resource_path.get_file() == "bag_window.gd",
		"a right click on a carried bag opens it, bank or no bank")

	inv.base_slots[1] = null
	inv.bag_contents[1] = null
	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
