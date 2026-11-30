extends SceneTree
# Headless probe for the held-item bank and vendor interactions (2026-10-30,
# PD_W0029). A click on a vault cell while holding asks the server to place
# the held stack in THAT cell of that vault (since PD_W0032, the cursor
# grammar; a held bag goes too, with its contents) and asks nothing with an
# empty hand on an empty cell; tools/probe_vault_grammar.gd has the vault's
# rules in full. The vendor window's SELL list leads with the item in hand,
# labelled as such and sold from the cursor, lists nothing extra with an empty
# hand or a held item the merchant would not take, and selling it describes
# the request. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_held_item_bank_vendor.gd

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

func _run() -> void:
	var inv = root.get_node("/root/Inventory")
	var net = root.get_node("/root/Net")
	var log = root.get_node("/root/CombatLog")
	# Online: the windows send through Net (which stays quiet off the wire).
	net._char_id = 7
	var lines: Array[String] = []
	log.line_added.connect(func(text: String, _type: int) -> void: lines.append(text))
	var bread: ItemData = load("res://data/loot/items/bread_loaf.tres")
	var pouch: ItemData = load("res://data/loot/items/small_pouch.tres")
	var conjured: ItemData = load("res://data/loot/items/conjured_bread.tres")

	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	await process_frame

	# ── The bank ────────────────────────────────────────────────────────────
	var bank = load("res://scenes/bank_window.tscn").instantiate()
	hud.add_child(bank)
	await process_frame
	var banker = root.get_node("/root/BankerManager")
	# Every placement asked of the server, as [shared, vault slot].
	var asked: Array = []
	banker.vault_move_requested.connect(func(shared: bool, slot: int, _inner: int, to_cursor: bool) -> void:
		if not to_cursor:
			asked.append([shared, slot]))
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true

	inv.cursor_slot = null
	bank._on_vault_cell_input(left, false, 0)
	_check(asked.is_empty(), "an empty hand on an empty cell asks nothing")
	inv.cursor_slot = {"item": bread, "count": 3}
	bank._on_vault_cell_input(left, false, 4)
	bank._on_vault_cell_input(left, true, 1)
	_check(asked == [[false, 4], [true, 1]], "held loaves are placed in the cell clicked, of the vault clicked (%s)" % [asked])
	inv.cursor_slot = {"item": pouch, "count": 1}
	bank._on_vault_cell_input(left, false, 2)
	_check(asked.size() == 3 and asked[2] == [false, 2], "a held bag goes into the vault too")
	_check(not lines.has("Bags can't go in the bank vault."), "with no refusal (%s)" % [lines])
	bank._on_vault_cell_input(right, false, 0)
	_check(asked.size() == 3, "a right click asks no placement")
	inv.cursor_slot = null

	# ── The merchant ────────────────────────────────────────────────────────
	var vendor = load("res://scenes/vendor_window.tscn").instantiate()
	hud.add_child(vendor)
	await process_frame
	vendor.open_for("Brom", "no_such_vendor_type")
	for i in inv.BASE_SLOT_COUNT:
		inv.base_slots[i] = null
		inv.bag_contents[i] = null
	inv.base_slots[2] = {"item": bread, "count": 5}

	inv.cursor_slot = null
	vendor._set_mode(vendor.Mode.SELL)
	_check(vendor._sell_items.size() == 1 and vendor._sell_items[0]["location"] == "base",
		"with an empty hand the list is the bags alone (%d entries)" % vendor._sell_items.size())

	inv.cursor_slot = {"item": bread, "count": 3}
	vendor._populate_list()
	_check(vendor._sell_items.size() == 2, "the held loaves join the list (%d entries)" % vendor._sell_items.size())
	var first = vendor._sell_items[0]
	_check(first["location"] == NetProtocol.INV_LOCATION_CURSOR and first["slot_idx"] == 0 and first["count"] == 3,
		"and head it, from the cursor (%s)" % [first])
	_check(vendor._list_btns[0].text == "In hand: Bread Loaf (3)", "labelled as in hand (%s)" % vendor._list_btns[0].text)
	_check(vendor._sell_items[1]["location"] == "base", "the bags follow")

	vendor._on_list_btn_pressed(0)
	vendor._do_sell()
	_check(vendor._result_lbl.text == "Offered Bread Loaf to the merchant.",
		"selling the held entry describes the request (%s)" % vendor._result_lbl.text)

	inv.cursor_slot = {"item": conjured, "count": 4}
	vendor._populate_list()
	_check(vendor._sell_items.size() == 1 and vendor._sell_items[0]["location"] == "base",
		"a held item with no vendor value is left off the list")

	inv.cursor_slot = null
	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
