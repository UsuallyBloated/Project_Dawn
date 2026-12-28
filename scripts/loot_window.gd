class_name LootWindow
extends DraggablePanel

# What a body or a bag on the ground holds, and the taking of it. Duck-typed:
# a LootBag OR a Corpse. Both expose `items`, `coin_*` + `has_coins()`,
# `bag_id` (the loot target's id) and an `items_changed` signal, so this
# window drives either without caring which. Set by the opener
# (Loot.show_window) before the window joins the tree.
#
# The frame is scenes/loot_window.tscn: whose it is, the coins (shown, not
# taken by themselves: the server credits them with the first item or Take
# all), a list of rows, and the two buttons. A right click on a row takes it,
# as a right click uses anything; a left click chooses it for the Take
# button. Every taking is an intent: the server decides (range, loot rights,
# bag space) and sends the bag again, which redraws the rows.

const VISIBLE_ROWS := 5
const BODY_WIDTH := 340.0
const RARITY_ROLE := {
	ItemData.Rarity.UNCOMMON: Color(0.3, 0.9, 0.3),
	ItemData.Rarity.RARE: Color(0.35, 0.6, 1.0),
	ItemData.Rarity.EPIC: Color(0.75, 0.4, 1.0),
}
# Where the window opens, from the middle of the screen: up and to the left,
# clear of the body being looted.
const OPEN_OFFSET := Vector2(-80.0, -60.0)

var bag
# The stack chosen for the Take button, known by what it is and how many,
# never by its row: the server sends the bag again whenever anyone takes from
# it, and every row under a taken one moves up.
var _chosen_item: ItemData = null
var _chosen_count := 0
@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _whose: Label = $Frame/Body/VBox/Whose
@onready var _purse: Control = $Frame/Body/VBox/Purse
@onready var _coins: CoinRow = $Frame/Body/VBox/Purse/Coins
@onready var _list: UIRowList = $Frame/Body/VBox/List
@onready var _take_btn: Button = $Frame/Body/VBox/Buttons/TakeBtn
@onready var _take_all_btn: Button = $Frame/Body/VBox/Buttons/TakeAllBtn

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	bag.tree_exiting.connect(queue_free)
	# The server sends a fresh snapshot of the bag every time a slot is
	# claimed; the manager updates bag.items and emits this.
	bag.items_changed.connect(refresh)
	_header.close_pressed.connect(func() -> void: visible = false)
	_list.set_visible_rows(VISIBLE_ROWS)
	_list.row_chosen.connect(_on_row_chosen)
	_list.row_pressed.connect(_on_row_pressed)
	_take_btn.pressed.connect(func() -> void: _take(_list.selected))
	_take_all_btn.pressed.connect(_take_all)
	refresh()
	fit_content(_frame)
	await get_tree().process_frame
	position = (get_viewport_rect().size - size) * 0.5 + OPEN_OFFSET

func refresh() -> void:
	if not is_instance_valid(bag):
		queue_free()
		return
	var whose := String(bag.get("creature_name")) if bag.get("creature_name") != null else ""
	_whose.text = whose if whose != "" else "Remains"
	_purse.visible = bag.has_coins()
	if bag.has_coins():
		_coins.show_coins(bag.coin_platinum, bag.coin_gold, bag.coin_silver, bag.coin_copper)
	var entries := []
	for entry: Dictionary in bag.items:
		var item: ItemData = entry["item"]
		var count: int = entry["count"]
		entries.append({
			"text": item.item_name + (" x%d" % count if count > 1 else ""),
			"picture": item.icon if item.icon != null else Icons.item(item.item_name),
			"color": RARITY_ROLE.get(item.rarity, Color.TRANSPARENT),
		})
	_list.set_rows(entries)
	# The chosen stack is found again; once it is taken nothing is chosen
	# (the row that moved into its place is a different stack).
	_list.selected = _row_of_chosen()
	if _list.selected < 0:
		_chosen_item = null
	_take_btn.disabled = _list.selected < 0
	_take_all_btn.disabled = entries.is_empty() and not bag.has_coins()

# What a row says and how many there are (the probes read these).
func row_text(index: int) -> String:
	var r := _list.row(index)
	return r.shown_text() if r != null else ""

func row_count() -> int:
	return _list.row_count()

# The row chosen now, or -1 (the probes read this).
func chosen_row() -> int:
	return _list.selected

# Choose a row as a left click on it does (the probes call this).
func choose_row(index: int) -> void:
	_list.selected = index
	_on_row_chosen(index)

func take_is_offered() -> bool:
	return not _take_btn.disabled

func _on_row_chosen(index: int) -> void:
	if index < 0 or index >= bag.items.size():
		_chosen_item = null
	else:
		_chosen_item = bag.items[index]["item"]
		_chosen_count = int(bag.items[index]["count"])
	_take_btn.disabled = _chosen_item == null

# The row the chosen stack lies on now: its own row while that still holds
# it, else the first row that does, else -1.
func _row_of_chosen() -> int:
	if _chosen_item == null:
		return -1
	var at := _list.selected
	if at >= 0 and at < bag.items.size() and _is_chosen(bag.items[at]):
		return at
	for i in bag.items.size():
		if _is_chosen(bag.items[i]):
			return i
	return -1

func _is_chosen(entry: Dictionary) -> bool:
	var item: ItemData = entry["item"]
	var same := item == _chosen_item \
		or (item.resource_path != "" and item.resource_path == _chosen_item.resource_path)
	return same and int(entry["count"]) == _chosen_count

func _on_row_pressed(index: int, button: MouseButton) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_take(index)

# Send the intent and let the server arbitrate. It replies with a private
# LootGranted (the chat line), an InventoryDelta (the item) and a fresh
# snapshot of the bag, which comes back here as items_changed.
func _take(slot_idx: int) -> void:
	if not is_instance_valid(bag):
		queue_free()
		return
	if slot_idx < 0 or slot_idx >= bag.items.size():
		return
	Net.broadcast_loot_item(bag.bag_id, slot_idx)

func _take_all() -> void:
	if not is_instance_valid(bag):
		queue_free()
		return
	Net.broadcast_loot_all(bag.bag_id)
