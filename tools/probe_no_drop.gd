extends SceneTree
# Headless probe for NO DROP (2026-11-03): the starting kit's seven items load
# NO DROP and worth nothing, the tooltip leads with the tag, and the client
# refuses a NO DROP item for the ground, a trade offer and the shared vault
# before anything is sent (Inventory.refuse_no_drop), while an ordinary item
# and the character's own vault are let through. The server refuses again
# whatever a client sends. And the vehicles' deeds (2026-12-30): free until the
# game's prices are set, NO DROP while they are free, and marked "Free" by the
# merchant, whose button works with an empty purse. Every row of every merchant
# is a real item with its price, and the Sell list offers nothing a merchant
# would turn away. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_no_drop.gd

const KIT := [
	"res://data/loot/items/ragged_shirt.tres",
	"res://data/loot/items/ragged_pants.tres",
	"res://data/loot/items/trainees_sword.tres",
	"res://data/loot/items/trainees_knife.tres",
	"res://data/loot/items/trainees_club.tres",
	"res://data/loot/items/trainees_spear.tres",
	"res://data/loot/items/trainees_staff.tres",
]
const BREAD := "res://data/loot/items/bread_loaf.tres"
const DEEDS := [
	"res://data/loot/items/griffon_feather.tres",
	"res://data/loot/items/clockwork_ornithopter_key.tres",
	"res://data/loot/items/gyrocopter_key.tres",
	"res://data/loot/items/rowboat_oar.tres",
	"res://data/loot/items/airship_bell.tres",
]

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
	for path in KIT:
		var item := load(path) as ItemData
		_check(item != null and item.no_drop and item.vendor_price == 0,
			"%s is NO DROP and worth nothing" % path.get_file())

	var staff := load("res://data/loot/items/trainees_staff.tres") as ItemData
	var bread := load(BREAD) as ItemData
	var lines: Array = []
	var panel := DraggablePanel.new()
	panel._append_stat_lines(staff, lines)
	_check(not lines.is_empty() and lines[0] == "NO DROP", "the tooltip leads with NO DROP (%s)" % [lines])
	panel.free()

	inv.base_slots[0] = {"item": staff, "count": 1}
	inv.base_slots[1] = {"item": bread, "count": 1}
	_check(inv.item_at("base", 0) == staff, "item_at finds the staff in base 0")
	_check(inv.refuse_no_drop("base", 0), "the staff is refused")
	_check(not inv.refuse_no_drop("base", 1), "the bread is let through")
	_check(not inv.refuse_no_drop("base", 2), "an empty slot is let through")

	var saved_bag: Variant = inv.bag_contents[5]
	inv.bag_contents[5] = [null, {"item": staff, "count": 1}]
	_check(inv.item_at("bag_5", 1) == staff, "item_at finds the staff inside a bag")
	_check(inv.refuse_no_drop("bag_5", 1), "the staff in a bag is refused")
	_check(not inv.refuse_no_drop("bag_5", 0) and not inv.refuse_no_drop("bag_6", 0),
		"an empty bag cell and a slot with no bag are let through")
	inv.bag_contents[5] = saved_bag

	inv.cursor_slot = {"item": staff, "count": 1}
	_check(inv.refuse_no_drop("cursor", 0), "a held staff is refused")
	# The drop question is the HUD's modal prompt; one stands in here.
	var prompt = load("res://scenes/modal_prompt.tscn").instantiate()
	root.add_child(prompt)
	await process_frame
	inv.request_ground_drop()
	_check(not prompt.is_asking(), "no drop question opens for a held NO DROP item")
	inv.cursor_slot = {"item": bread, "count": 3}
	inv.request_ground_drop()
	_check(prompt.is_asking() and bread.item_name in prompt.question().shown_text(),
		"an ordinary held item does open the drop question (%s)" % prompt.question().shown_text())
	prompt.withdraw()
	inv.cursor_slot = null

	for path in DEEDS:
		var deed := load(path) as ItemData
		_check(deed != null and deed.vehicle_kind != "" and deed.vendor_price == 0 and deed.no_drop,
			"%s is free and NO DROP" % path.get_file())
	await _the_merchants_list()

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)

# A deed reads "Free" in the merchant's list and in the deal line, and can be
# asked for with an empty purse; something with a price reads its price and
# cannot. What the player offers for nothing is not called free.
func _the_merchants_list() -> void:
	var stats = root.get_node("/root/PlayerStats")
	var purse := [stats.platinum, stats.gold, stats.silver, stats.copper]
	stats.platinum = 0
	stats.gold = 0
	stats.silver = 0
	stats.copper = 0
	var vendor = load("res://scenes/vendor_window.tscn").instantiate()
	root.add_child(vendor)
	await process_frame
	vendor.open_for("Elara", "General Merchant")
	var stock: Array = VendorDefinitions.ALL["General Merchant"]["stock"]
	var feather := stock.find("Griffon Feather")
	var bread := stock.find("Bread Loaf")
	_check(feather >= 0 and vendor.row_price(feather) == "Free", "the feather's row reads Free (%s)" % vendor.row_price(feather))
	vendor.choose_row(feather)
	_check(vendor.shown_total() == "Free" and not vendor._action_btn.disabled,
		"and it can be asked for with an empty purse (%s)" % vendor.shown_total())
	_check(bread >= 0 and vendor.row_price(bread) != "Free" and vendor.row_price(bread) != "0c",
		"bread has its price (%s)" % vendor.row_price(bread))
	vendor.choose_row(bread)
	_check(vendor._action_btn.disabled, "and cannot be had with an empty purse")
	_check(vendor._price_text(0) == "0c", "a price of nothing is called free only by the merchant")

	# The Hunter's Shortbow could not be bought from the day it went on sale
	# until 2026-12-30: its file has no apostrophe and the window looked for one.
	for vtype: String in VendorDefinitions.ALL:
		vendor.open_for("Somebody", vtype)
		var names: Array = VendorDefinitions.ALL[vtype]["stock"]
		for i in names.size():
			vendor.choose_row(i)
			if vendor.shown_item() != names[i] or vendor.row_price(i) == "":
				_check(false, "%s: the row \"%s\" is a real item" % [vtype, names[i]])
		_check(vendor.row_count() == names.size(), "%s: %d rows, each a real item with its price" % [vtype, names.size()])

	# A merchant pays half, rounded down: one copper's worth fetches nothing.
	var inv = root.get_node("/root/Inventory")
	var kept := [inv.base_slots[0], inv.base_slots[1]]
	inv.base_slots[0] = {"item": load("res://data/loot/items/stale_bread.tres"), "count": 1}
	inv.base_slots[1] = {"item": load(BREAD), "count": 1}
	vendor._set_mode(1)
	_check(vendor.row_count() == 1 and vendor.row_text(0) == "Bread Loaf",
		"stale bread is not offered for sale, a loaf is (%d rows)" % vendor.row_count())
	inv.base_slots[0] = kept[0]
	inv.base_slots[1] = kept[1]
	vendor.queue_free()
	stats.platinum = purse[0]
	stats.gold = purse[1]
	stats.silver = purse[2]
	stats.copper = purse[3]
