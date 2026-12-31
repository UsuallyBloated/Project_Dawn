extends DraggablePanel

# Vendor window: buy from a merchant's stock, or sell what is in your bags.
# Server-authoritative (BuyItem / SellItem intents; the server prices, charges
# and fans the deltas; this window describes the request, never the outcome).
# The Sell list walks the base slots and the bags, and leads with the item in
# hand, which sells from the cursor.
#
# The frame is scenes/vendor_window.tscn: the merchant's name, the Buy and
# Sell tabs, one list of rows (a picture, a name, the price of one), what the
# chosen row is, and a line to deal on: how many, what that comes to, and the
# button. This script fills the list and the detail and sends the intents.

enum Mode { BUY, SELL }

const TABS := ["Buy", "Sell"]
const VISIBLE_ROWS := 6
# The least width of everything under the header.
const BODY_WIDTH := 404.0
const HINT_BUY := "Choose something to buy."
const HINT_SELL := "Choose something of yours to sell."
const NOTHING_TO_SELL := "You carry nothing this merchant would buy."
const IN_HAND := "In hand: "
# What a thing with no price is marked: a vehicle's deed, until the game's
# prices are set.
const FREE := "Free"

var _mode: Mode = Mode.BUY
var _vendor_name: String = ""
var _vendor_type: String = ""
var _stock: Array[String] = []          # item_name strings for BUY
var _sell_items: Array = []             # inventory slots for SELL
var _selected_index: int = -1
var _qty: int = 1

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _keeper: Label = $Frame/Body/VBox/Keeper
@onready var _tabs: TabRow = $Frame/Body/VBox/Mode
@onready var _list: UIRowList = $Frame/Body/VBox/List
@onready var _item_name: Label = $Frame/Body/VBox/Detail/Pad/VBox/ItemName
@onready var _about: Label = $Frame/Body/VBox/Detail/Pad/VBox/About/Text
@onready var _qty_spin: SpinBox = $Frame/Body/VBox/Deal/Qty
@onready var _total: Label = $Frame/Body/VBox/Deal/Total
@onready var _action_btn: Button = $Frame/Body/VBox/Deal/Action
@onready var _coins: CoinRow = $Frame/Body/VBox/Purse/Coins
@onready var _result_lbl: Label = $Frame/Body/VBox/Result

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	_tabs.set_tabs(PackedStringArray(TABS))
	_tabs.tab_chosen.connect(func(index: int) -> void: _set_mode(index as Mode))
	_list.set_visible_rows(VISIBLE_ROWS)
	_list.row_chosen.connect(_on_row_chosen)
	_qty_spin.value_changed.connect(_on_qty_changed)
	_action_btn.pressed.connect(_on_action_pressed)
	_coins.show_coins(PlayerStats.platinum, PlayerStats.gold, PlayerStats.silver, PlayerStats.copper)
	PlayerStats.coins_changed.connect(_on_coins_changed)
	Inventory.inventory_changed.connect(_on_inventory_changed)
	VendorManager.vendor_closed.connect(func() -> void: visible = false)
	_set_mode(Mode.BUY)
	fit_content(_frame)
	centre_when_first_shown()

func open_for(vname: String, vtype: String) -> void:
	_vendor_name = vname
	_vendor_type = vtype
	_keeper.text = "%s  /  %s" % [vname, vtype] if vtype != "" else vname
	_stock.clear()
	var def: Dictionary = VendorDefinitions.ALL.get(vtype, {})
	for iname in def.get("stock", []):
		_stock.append(iname)
	_set_mode(Mode.BUY)
	visible = true

# ── The list ─────────────────────────────────────────────────────────────────

func _set_mode(m: Mode) -> void:
	_mode = m
	_tabs.current = int(m)
	_action_btn.text = TABS[int(m)]
	_result_lbl.text = ""
	_choose(-1)
	_populate_list()

func _populate_list() -> void:
	var entries := []
	var kept := {}
	if _mode == Mode.BUY:
		var purse := PlayerStats.total_copper()
		for iname in _stock:
			var item := _load_item(iname)
			if item == null:
				entries.append({"text": iname, "dimmed": true})
				continue
			entries.append({
				"text": item.item_name,
				"picture": _picture(item),
				"right": _asking_text(item.vendor_price),
				# Too dear for even one: still listed, drawn faint.
				"dimmed": item.vendor_price > purse,
			})
	else:
		# The rows are made again whenever what is carried changes, and a
		# stack is known by where it lies, not by its row: the chosen one is
		# found again below (lifting an item into the hand puts it on the
		# first row and moves every other row down one).
		if _selected_index >= 0 and _selected_index < _sell_items.size():
			kept = _sell_items[_selected_index]
		_collect_sell_items()
		for slot: Dictionary in _sell_items:
			var item: ItemData = slot["item"]
			var label := item.item_name
			if slot["location"] == NetProtocol.INV_LOCATION_CURSOR:
				label = IN_HAND + label
			if slot["count"] > 1:
				label += " (%d)" % slot["count"]
			@warning_ignore("integer_division")
			entries.append({"text": label, "picture": _picture(item), "right": _price_text(item.vendor_price / 2)})
	_list.set_rows(entries)
	if not kept.is_empty():
		var now := _sell_index_of(kept)
		if now < 0:
			# Sold, moved or lifted: nothing is chosen, never the stack that
			# took its row (Sell would have sold that one).
			_choose(-1)
		else:
			_selected_index = now
			_list.selected = now
			_refresh_detail()
		return
	# A sale takes its row away: what was chosen is no longer there.
	if _selected_index >= entries.size() or _list.selected != _selected_index:
		_choose(-1)
	else:
		_refresh_detail()

# Where a stack that was listed is listed now: the same item in the same
# place, or -1 when it is no longer there.
func _sell_index_of(stack: Dictionary) -> int:
	for i in _sell_items.size():
		var entry: Dictionary = _sell_items[i]
		if entry["location"] == stack["location"] and entry["slot_idx"] == stack["slot_idx"] and entry["item"] == stack["item"]:
			return i
	return -1

# Whether a merchant gives anything for this: it pays half the price, rounded
# down, and turns away what that leaves nothing for.
func _fetches(item: ItemData) -> bool:
	return item.vendor_price > 1

# What can be sold, each with where it lies, so the server is told the very
# slot: the item in hand first (it sells from the cursor), then the base slots
# and the bags in order. An item the merchant would not take is left off.
func _collect_sell_items() -> void:
	_sell_items.clear()
	if Inventory.cursor_slot != null and _fetches(Inventory.cursor_slot["item"]):
		_sell_items.append({
			"item": Inventory.cursor_slot["item"],
			"count": Inventory.cursor_slot["count"],
			"location": NetProtocol.INV_LOCATION_CURSOR,
			"slot_idx": 0,
		})
	for i in Inventory.BASE_SLOT_COUNT:
		var base_slot = Inventory.base_slots[i]
		if base_slot != null and _fetches(base_slot["item"]):
			_sell_items.append({
				"item": base_slot["item"],
				"count": base_slot["count"],
				"location": NetProtocol.INV_LOCATION_BASE,
				"slot_idx": i,
			})
		if Inventory.bag_contents[i] == null:
			continue
		for j in Inventory.bag_contents[i].size():
			var bag_slot = Inventory.bag_contents[i][j]
			if bag_slot != null and _fetches(bag_slot["item"]):
				_sell_items.append({
					"item": bag_slot["item"],
					"count": bag_slot["count"],
					"location": NetProtocol.inv_location_bag(i),
					"slot_idx": j,
				})

# What a row of the list says, and how many rows there are (the probes read
# these).
func row_text(index: int) -> String:
	var r := _list.row(index)
	return r.shown_text() if r != null else ""

func row_price(index: int) -> String:
	var r := _list.row(index)
	return r.shown_right() if r != null else ""

func row_count() -> int:
	return _list.row_count()

# Choose a row as a click on it does (the probes call this).
func choose_row(index: int) -> void:
	_list.selected = index
	_on_row_chosen(index)
	_list.reveal(index)

func _on_row_chosen(index: int) -> void:
	_result_lbl.text = ""
	_choose(index)

func _choose(index: int) -> void:
	_selected_index = index
	if _list.selected != index:
		_list.selected = index
	_qty = 1
	_qty_spin.set_value_no_signal(1.0)
	_refresh_detail()

# ── The chosen row ───────────────────────────────────────────────────────────

# The chosen row's item, the price of one and the most that can be dealt in
# at once; an empty Dictionary with nothing chosen.
func _chosen() -> Dictionary:
	if _selected_index < 0:
		return {}
	if _mode == Mode.BUY:
		if _selected_index >= _stock.size():
			return {}
		var item := _load_item(_stock[_selected_index])
		if item == null:
			return {}
		return {"item": item, "price": item.vendor_price, "most": maxi(item.stack_size, 1)}
	if _selected_index >= _sell_items.size():
		return {}
	var slot: Dictionary = _sell_items[_selected_index]
	var sold: ItemData = slot["item"]
	@warning_ignore("integer_division")
	return {"item": sold, "price": sold.vendor_price / 2, "most": int(slot["count"])}

func _refresh_detail() -> void:
	var chosen := _chosen()
	_qty_spin.editable = not chosen.is_empty()
	if chosen.is_empty():
		_item_name.text = ""
		if _mode == Mode.SELL and _sell_items.is_empty():
			_about.text = NOTHING_TO_SELL
		else:
			_about.text = HINT_BUY if _mode == Mode.BUY else HINT_SELL
		_item_name.visible = false
		_qty_spin.max_value = 1.0
		_total.text = ""
		_action_btn.disabled = true
		return
	var item: ItemData = chosen["item"]
	_item_name.visible = true
	_item_name.text = item.item_name
	var lines: Array = []
	if item.description != "":
		lines.append(item.description)
	_append_stat_lines(item, lines)
	_about.text = "\n".join(lines)
	_qty_spin.max_value = float(chosen["most"])
	_qty = clampi(_qty, 1, int(chosen["most"]))
	_qty_spin.set_value_no_signal(float(_qty))
	_refresh_total()

func _refresh_total() -> void:
	var chosen := _chosen()
	if chosen.is_empty():
		return
	var total: int = int(chosen["price"]) * _qty
	_total.text = _asking_text(total) if _mode == Mode.BUY else _price_text(total)
	# The server refuses a purchase the purse cannot cover; so does the button.
	_action_btn.disabled = _mode == Mode.BUY and PlayerStats.total_copper() < total

func _on_qty_changed(value: float) -> void:
	_qty = int(value)
	_refresh_total()

# What the detail pane, the total and the result line say (the probes read
# these).
func shown_item() -> String:
	return _item_name.text if _item_name.visible else ""

func shown_total() -> String:
	return _total.text

func shown_result() -> String:
	return _result_lbl.text

# ── Transactions ─────────────────────────────────────────────────────────────

func _on_action_pressed() -> void:
	if _mode == Mode.BUY:
		_do_buy()
	else:
		_do_sell()

func _do_buy() -> void:
	var chosen := _chosen()
	if chosen.is_empty():
		return
	var item: ItemData = chosen["item"]
	if PlayerStats.total_copper() < item.vendor_price * _qty:
		_set_result("You don't have enough coins.", false)
		return
	# vendor_id is informational for now; 0 is fine.
	Net.broadcast_buy_item(0, item.item_name, _qty)
	# Describe what was REQUESTED, never what happened. The server validates
	# the coins, the bag space and the item, and the outcome is its to report:
	# a refusal arrives as a chat line, and a success shows up as the items
	# and the coin actually changing. (A 2026-08-24 playtest saw "Only 7 fit
	# in your bags." in chat beside a success line printed from here.)
	_set_result("Asked the merchant for %s%s." % [item.item_name, " x%d" % _qty if _qty > 1 else ""], true)
	_qty = 1
	_refresh_detail()

func _do_sell() -> void:
	if _selected_index < 0 or _selected_index >= _sell_items.size():
		return
	var slot: Dictionary = _sell_items[_selected_index]
	var item: ItemData = slot["item"]
	var actual_qty := mini(_qty, slot["count"])
	# The server computes the price (half the vendor price) itself and fans
	# the coin and the inventory change; the entry carries the very slot.
	var location: String = slot.get("location", NetProtocol.INV_LOCATION_BASE)
	var slot_idx: int = slot.get("slot_idx", 0)
	Net.broadcast_sell_item(location, slot_idx, actual_qty)
	# The same rule as buying: say what was offered, not what it fetched.
	_set_result("Offered %s%s to the merchant." % [item.item_name, " x%d" % actual_qty if actual_qty > 1 else ""], true)
	_choose(-1)

func _set_result(msg: String, ok: bool) -> void:
	_result_lbl.text = msg
	_result_lbl.add_theme_color_override("font_color", UITheme.palette_colour("good" if ok else "warning"))

# ── Helpers ──────────────────────────────────────────────────────────────────

# An item's file is its name in small letters, with underscores for the spaces
# and no apostrophe: hunters_shortbow.tres.
func _load_item(item_name: String) -> ItemData:
	var file := item_name.to_lower().replace("'", "").replace(" ", "_")
	var path := "res://data/loot/items/%s.tres" % file
	return load(path) as ItemData if ResourceLoader.exists(path) else null

func _picture(item: ItemData) -> Texture2D:
	return item.icon if item.icon != null else Icons.item(item.item_name)

# What the merchant asks for something: its price, or that it is free.
func _asking_text(amount_copper: int) -> String:
	return FREE if amount_copper == 0 else _price_text(amount_copper)

# Price tags: vendor_price is a copper amount; show it reduced ("2s 50c").
func _price_text(amount_copper: int) -> String:
	var t := Currency.from_copper(amount_copper)
	return Currency.format_coins(t[0], t[1], t[2], t[3])

func _on_coins_changed(platinum: int, gold: int, silver: int, copper: int) -> void:
	_coins.show_coins(platinum, gold, silver, copper)
	if _mode == Mode.BUY:
		# What can be afforded has changed: the faint rows and the button.
		_populate_list()

func _on_inventory_changed() -> void:
	if visible and _mode == Mode.SELL:
		_populate_list()
