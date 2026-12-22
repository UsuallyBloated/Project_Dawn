class_name InventoryPanel
extends VBoxContainer

# The inventory, as the right-hand column of the Character window: the eight
# base slots, the purse, Stack all and the trash can. (It was a window of its
# own until 2026-12-22; character, equipment and inventory are one window
# now, as they were in EverQuest and as the owner asked.) Every move goes
# through the server's cursor slot (PD_W0027): a left-click lifts a stack into
# the hand or places the held one, and the server's InventoryDelta repaints
# both ends. Nothing here mutates the inventory locally.
#
# The window this column is part of hands itself over once (attach): a slot's
# tooltip is that window's, a bag opens beside it, and closing it closes the
# bags.

var _base_cells: Array[UISlot] = []   # BASE_SLOT_COUNT slots
var _bag_windows: Array = []          # BASE_SLOT_COUNT BagWindow or null
var _window: DraggablePanel = null
var _tooltip: PanelContainer = null
var _tooltip_label: Label = null
var _trash_cell: UISlot = null
const DESTROY_TITLE := "Destroy Item"
const DESTROY_ONE := "Destroy %s?"
const DESTROY_STACK := "Destroy %d x %s?"
const DESTROY_NOTE := "It is gone for good."
const DESTROY_YES := "Destroy"
const DESTROY_NO := "Keep"
# How far from the window's edge a bag opens, and how far each bag steps down
# from the slot before it, so two open bags do not lie exactly on each other.
const BAG_GAP := 8.0
const BAG_STEP := 12.0
@onready var _grid: GridContainer = $Grid
@onready var _coins: CoinRow = $Coins
@onready var _stack_btn: Button = $StackBtn
@onready var _trash_row: HBoxContainer = $TrashRow

# The frame is scenes/inventory_panel.tscn (the caption, the slot grid, the
# purse, then Stack all and the trash can); this script fills the grid and
# the trash slot.
func _ready() -> void:
	_bag_windows.resize(Inventory.BASE_SLOT_COUNT)
	_bag_windows.fill(null)
	_build_ui()
	Inventory.inventory_changed.connect(_refresh_all)
	PlayerStats.coins_changed.connect(_coins.show_coins)
	_refresh_all()

# The window this column is part of, and that window's tooltip. The window
# calls this once, when it is ready.
func attach(window: DraggablePanel, tooltip: PanelContainer, tooltip_label: Label) -> void:
	_window = window
	_tooltip = tooltip
	_tooltip_label = tooltip_label
	window.visibility_changed.connect(_on_window_visibility_changed)

func _hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.visible = false

func _build_ui() -> void:
	_stack_btn.pressed.connect(Inventory.stack_all)
	_coins.stack_vertically()
	for i in Inventory.BASE_SLOT_COUNT:
		var cell := UISlot.new()
		cell.mouse_entered.connect(_on_cell_hover.bind(i))
		cell.mouse_exited.connect(_hide_tooltip)
		cell.gui_input.connect(_on_cell_input.bind(i))
		_grid.add_child(cell)
		_base_cells.append(cell)
	# The purse: raw per-tier stacks, never the reduced form.
	_coins.show_coins(PlayerStats.platinum, PlayerStats.gold, PlayerStats.silver, PlayerStats.copper)
	# Trash (destroy) sits at the foot of the column. The Drop cell that used to sit
	# beside it is gone (2026-08-28): dropping is clicking the world while
	# holding, which is where a player reaches for it anyway.
	_trash_cell = UISlot.new()
	_trash_cell.show_entry(UITheme.kit_texture("trash"))
	_trash_cell.tooltip_text = "Click here while holding an item to destroy it"
	_trash_cell.gui_input.connect(_on_trash_input)
	_trash_row.add_child(_trash_cell)

# A base slot's cell, the trash can's, and the window open on a slot's bag
# (null when it has none); the probes read these.
func base_cell(index: int) -> UISlot:
	return _base_cells[index]

func trash_cell() -> UISlot:
	return _trash_cell

func bag_window(index: int) -> BagWindow:
	return _bag_windows[index]

# ── Refresh ───────────────────────────────────────────────────────────────────

func _refresh_all() -> void:
	_close_orphaned_bag_windows()
	for i in Inventory.BASE_SLOT_COUNT:
		_refresh_cell(i)

# Bag windows are keyed by BASE SLOT INDEX, not by the bag item. Now that a bag
# can actually be picked up and rearranged (it never could before, since
# left-click opened it instead), a window can outlive the bag that opened it and
# sit there showing the contents of a slot that no longer holds a bag. Close any
# window whose slot is no longer a bag.
func _close_orphaned_bag_windows() -> void:
	for i in _bag_windows.size():
		var win = _bag_windows[i]
		if win == null:
			continue
		var slot = Inventory.base_slots[i]
		if slot == null or slot["item"].type != ItemData.Type.BAG:
			win.queue_free()
			_bag_windows[i] = null

func _refresh_cell(index: int) -> void:
	var cell: UISlot = _base_cells[index]
	var slot = Inventory.base_slots[index]
	cell.show_stack(slot)
	# A bag shows no slot-count number (capacity is static, so stamping it
	# on every bag is permanent clutter; the tooltip says "N slot bag"), and
	# an open one is lit.
	var is_bag: bool = slot != null and slot["item"].type == ItemData.Type.BAG
	if is_bag:
		cell.set_count(0)
	cell.set_selected(is_bag and _bag_windows[index] != null and _bag_windows[index].visible)

# ── Input ─────────────────────────────────────────────────────────────────────

func _on_cell_hover(index: int) -> void:
	var slot = Inventory.base_slots[index]
	if slot == null or _window == null:
		_hide_tooltip()
		return
	_tooltip_label.text = _window.item_tooltip_text(slot["item"])
	_window.show_tooltip_beside(_tooltip, _base_cells[index])

func _on_cell_input(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return

	if event.button_index == MOUSE_BUTTON_RIGHT:
		if Inventory.cursor_slot != null:
			return
		var slot = Inventory.base_slots[index]
		if slot == null:
			return
		var item: ItemData = slot["item"]
		# Banker slice 2 — with the bank open, right-click quick-transfers the
		# whole stack into the selected vault instead of use/equip. A bag still
		# opens (PD_W0032): what is in it is what there is to deposit, and the
		# bag itself goes into the vault by hand, with its contents.
		if BankerManager.bank_is_open and item.type != ItemData.Type.BAG:
			Net.broadcast_bank_store_item(NetProtocol.INV_LOCATION_BASE, index, BankerManager.deposit_to_shared)
			get_viewport().set_input_as_handled()
			return
		if item.is_mount:
			# A mount: a vehicle's deed goes to the server, a ground one
			# refuses (MountManager).
			MountManager.summon(item, NetProtocol.INV_LOCATION_BASE, index)
		elif item.type == ItemData.Type.BAG:
			_toggle_bag(index)
		elif item.type == ItemData.Type.CONSUMABLE:
			_use_consumable(item, index)
		elif item.type != ItemData.Type.MISC:
			# Track 15.1 — Equipment.request_equip_from routes through
			# Net.broadcast_equip_item (server fans InventoryDelta +
			# apply_remote_equip).
			Equipment.request_equip_from(NetProtocol.INV_LOCATION_BASE, index, item)
		get_viewport().set_input_as_handled()
		return

	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	# PD_W0027 — an item held on the SERVER cursor places: one MoveItem, and
	# the deltas repaint both ends (empty → move, same item → capped merge,
	# different item → swap onto the cursor).
	if Inventory.cursor_slot != null:
		Net.broadcast_move_item(NetProtocol.INV_LOCATION_CURSOR, 0, NetProtocol.INV_LOCATION_BASE, index)
		get_viewport().set_input_as_handled()
		return

	var slot = Inventory.base_slots[index]
	if slot == null:
		return
	# A bag is lifted by left-click like any other item, and OPENED by
	# right-click (inventory_interaction_grammar.md §3). A full bag lifts WITH
	# its contents: the server re-keys them onto the cursor (2026-09-27).
	# Every lift goes through the real cursor (PD_W0027 slice 1.5): one
	# MoveItem into the hand, and the server's delta puts the item on the mouse.
	Net.broadcast_move_item(NetProtocol.INV_LOCATION_BASE, index, NetProtocol.INV_LOCATION_CURSOR, 0)
	_hide_tooltip()
	get_viewport().set_input_as_handled()

# ── Bag open/close ────────────────────────────────────────────────────────────

func _toggle_bag(base_index: int) -> void:
	if _bag_windows[base_index] == null:
		_open_bag(base_index)
	else:
		_bag_windows[base_index].visible = not _bag_windows[base_index].visible
		_refresh_cell(base_index)

func _open_bag(base_index: int) -> void:
	# A bag is a window of its own, so it lives beside the Character window
	# under the HUD, not under it: a bag can then come to the front over the
	# bank or the book (picking follows tree order).
	if _window == null:
		return
	var win := BagWindow.new()
	_window.get_parent().add_child(win)
	_window.tree_exiting.connect(win.queue_free)   # a bag never outlives the inventory it reads
	win.init_bag(base_index)
	win.position = _bag_place(win.size, base_index)
	win.visibility_changed.connect(func(): _refresh_cell(base_index))
	_bag_windows[base_index] = win
	_refresh_cell(base_index)

# Where a bag opens: beside the window, to its right, or to its left where
# the screen ends, and never off the screen. (The window is wide and may
# stand at either edge; a bag that opened past the screen's edge was a right
# click that seemed to do nothing.)
func _bag_place(bag_size: Vector2, base_index: int) -> Vector2:
	var screen: Vector2 = _window.get_viewport_rect().size
	var at: Rect2 = _window.get_global_rect()
	var place := Vector2(at.end.x + BAG_GAP, at.position.y + base_index * BAG_STEP)
	if place.x + bag_size.x > screen.x:
		place.x = at.position.x - bag_size.x - BAG_GAP
	place.x = clampf(place.x, 0.0, maxf(screen.x - bag_size.x, 0.0))
	place.y = clampf(place.y, 0.0, maxf(screen.y - bag_size.y, 0.0))
	return place

# Closing the window closes the bags opened from it.
func _on_window_visibility_changed() -> void:
	if not _window.visible:
		for win in _bag_windows:
			if win != null:
				win.visible = false

# A left press on the trash cell while holding an item (the full-bags escape
# hatch). It is the cell's own press, so the engine has already decided the
# cell is what the mouse is on: a window lying over the cell, or a question
# already up, takes the click instead. (This used to test the cell's
# rectangle from the window's _input, which fired for a click on anything
# drawn over the cell and swallowed it.)
func _on_trash_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if Inventory.cursor_slot == null:
		return
	_show_delete_confirm()
	_trash_cell.accept_event()

# The trash cell's question, asked through the HUD's modal prompt: the screen
# dims until it is answered, and Keep (or Escape) leaves the item in hand.
# It is about the stack in hand as it is now (Inventory.ask_about_held).
func _show_delete_confirm() -> void:
	if Inventory.cursor_slot == null:
		return
	var del_item: ItemData = Inventory.cursor_slot["item"]
	var del_count: int = Inventory.cursor_slot["count"]
	var text := (DESTROY_STACK % [del_count, del_item.item_name]) if del_count > 1 \
		else (DESTROY_ONE % del_item.item_name)
	Inventory.ask_about_held(DESTROY_TITLE, text, DESTROY_YES, DESTROY_NO, DESTROY_NOTE, _confirm_trash_delete)

# Track 15.1 — trash cell confirm: DestroyItem on the held stack, and the
# server's cursor delta clears the hand.
func _confirm_trash_delete() -> void:
	if Inventory.cursor_slot == null:
		return
	# Full-bags-move: the server refuses destroying a held bag with contents
	# (they would orphan); mirror the refusal instead of letting the confirm be
	# a no-op.
	if Inventory.cursor_holds_full_bag():
		CombatLog.add_line("Empty the bag before destroying it.", CombatLog.MsgType.INFO)
		return
	Net.broadcast_destroy_item(NetProtocol.INV_LOCATION_CURSOR, 0, Inventory.cursor_slot["count"])

# ── Consumable use (base slot items) ─────────────────────────────────────────

func _use_consumable(item: ItemData, index: int) -> void:
	# Track 15.2 — server-authoritative consumable use. Server
	# validates the item, decrements the stack, fans InventoryDelta,
	# applies the heal / food / drink effect via the buff pipeline,
	# and fans HealthUpdate / ManaUpdate / BuffSnapshot. The combat
	# log line still fires locally for snappy feedback; gate the
	# broadcast on client-side data so a non-consumable doesn't
	# round-trip just to be rejected.
	# Food and water the EQ way: the server says "You eat a X." when it
	# takes the item, or refuses with EQ's line when you are full, so no
	# line is printed here (it would double or contradict the server's).
	if item.is_food or item.is_drink:
		Net.hand_eat_requested.emit(item.is_food, item.is_drink)
		Net.broadcast_use_consumable(NetProtocol.INV_LOCATION_BASE, index)
	elif item.heal_on_use > 0.0 or item.mp_on_use > 0.0:
		Net.broadcast_use_consumable(NetProtocol.INV_LOCATION_BASE, index)
		CombatLog.add_line("You use %s." % item.item_name, CombatLog.MsgType.INFO)
	else:
		CombatLog.add_line("You can't use %s that way." % item.item_name, CombatLog.MsgType.INFO)
