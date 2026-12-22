extends DraggablePanel

# The base inventory window. Every move goes through the server's cursor slot
# (PD_W0027): a left-click lifts a stack into the hand or places the held one,
# and the server's InventoryDelta repaints both ends. Nothing here mutates the
# inventory locally.

var _base_cells: Array[UISlot] = []   # BASE_SLOT_COUNT slots
var _bag_windows: Array = []          # BASE_SLOT_COUNT BagWindow or null
var _tooltip: PanelContainer = null
var _tooltip_label: Label = null
var _trash_cell: UISlot = null
var _delete_dialog: ConfirmationDialog = null
@onready var _frame: VBoxContainer = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _grid: GridContainer = $Frame/Body/VBox/Grid
@onready var _coins: CoinRow = $Frame/Body/VBox/Coins
@onready var _bottom_row: HBoxContainer = $Frame/Body/VBox/BottomRow
@onready var _stack_btn: Button = $Frame/Body/VBox/BottomRow/StackBtn

# The frame is scenes/inventory_window.tscn (the title rail, the slot grid,
# the purse, then Stack all and the trash); this script fills the grid, the
# trash slot and the tooltip.
func _ready() -> void:
	_bag_windows.resize(Inventory.BASE_SLOT_COUNT)
	_bag_windows.fill(null)
	_build_ui()
	Inventory.inventory_changed.connect(_refresh_all)
	PlayerStats.coins_changed.connect(_coins.show_coins)
	visibility_changed.connect(_on_visibility_changed)
	_refresh_all()
	# Center the window on the viewport at startup. Waits one frame so the
	# size from _build_ui has settled. DraggablePanel lets the player move
	# it from there.
	await get_tree().process_frame
	var vp_size := get_viewport_rect().size
	position = ((vp_size - size) * 0.5).round()

func _build_ui() -> void:
	_stack_btn.pressed.connect(Inventory.stack_all)
	_header.close_pressed.connect(func(): visible = false)
	for i in Inventory.BASE_SLOT_COUNT:
		var cell := UISlot.new()
		cell.mouse_entered.connect(_on_cell_hover.bind(i))
		cell.mouse_exited.connect(func(): _tooltip.visible = false)
		cell.gui_input.connect(_on_cell_input.bind(i))
		_grid.add_child(cell)
		_base_cells.append(cell)
	# The purse: raw per-tier stacks, never the reduced form.
	_coins.show_coins(PlayerStats.platinum, PlayerStats.gold, PlayerStats.silver, PlayerStats.copper)
	# Trash (destroy) sits on the bottom row. The Drop cell that used to sit
	# beside it is gone (2026-08-28): dropping is clicking the world while
	# holding, which is where a player reaches for it anyway.
	_trash_cell = UISlot.new()
	_trash_cell.show_entry(UITheme.kit_texture("trash"))
	_trash_cell.tooltip_text = "Click here while holding an item to destroy it"
	_bottom_row.add_child(_trash_cell)
	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	fit_content(_frame)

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
	if slot == null:
		_tooltip.visible = false
		return
	var item: ItemData = slot["item"]
	var lines: Array[String] = [item.item_name]
	if item.type == ItemData.Type.BAG:
		lines.append("%d slot bag" % item.bag_num_slots)
	if item.description != "":
		lines.append(item.description)
	_append_stat_lines(item, lines)
	_tooltip_label.text = "\n".join(lines)
	show_tooltip_beside(_tooltip, _base_cells[index])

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
			# Track 22.C — mount whistle (MountManager refuses until the
			# server has a mount model).
			MountManager.summon(item)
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
	_tooltip.visible = false
	get_viewport().set_input_as_handled()

# ── Bag open/close ────────────────────────────────────────────────────────────

func _toggle_bag(base_index: int) -> void:
	if _bag_windows[base_index] == null:
		_open_bag(base_index)
	else:
		_bag_windows[base_index].visible = not _bag_windows[base_index].visible
		_refresh_cell(base_index)

func _open_bag(base_index: int) -> void:
	# A bag is a window of its own, so it lives beside this one under the HUD,
	# not under it: a bag can then come to the front over the bank or the book,
	# and its destroy confirm with it (picking follows tree order).
	var win := BagWindow.new()
	get_parent().add_child(win)
	tree_exiting.connect(win.queue_free)   # a bag never outlives the inventory it reads
	win.init_bag(base_index)
	win.position = global_position + Vector2(size.x + 8, base_index * 12)
	win.visibility_changed.connect(func(): _refresh_cell(base_index))
	_bag_windows[base_index] = win
	_refresh_cell(base_index)

func _on_visibility_changed() -> void:
	if not visible:
		for win in _bag_windows:
			if win != null:
				win.visible = false

func _input(event: InputEvent) -> void:
	super._input(event)
	# PD_W0027 — a held server-cursor item can reach the Trash cell (the
	# full-bags escape hatch).
	if not visible or Inventory.cursor_slot == null:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var mp := get_viewport().get_mouse_position()
	for win in _bag_windows:
		if win != null and win.visible and win.get_global_rect().has_point(mp):
			return
	for cell in _base_cells:
		if cell.get_global_rect().has_point(mp):
			return
	# Track 16.0 bug 3 — Node-level _input fires before paperdoll's
	# Control-level _gui_input, which equips from the hand.
	var paperdoll := _find_paperdoll_window()
	if paperdoll != null and paperdoll.visible and paperdoll.get_global_rect().has_point(mp):
		return
	if _trash_cell != null and _trash_cell.get_global_rect().has_point(mp):
		_show_delete_confirm()
		get_viewport().set_input_as_handled()
	# A world click while holding is a ground drop (Inventory.request_ground_drop
	# via player.gd), so anything else falls through untouched.

func _find_paperdoll_window() -> Control:
	var root: Node = get_tree().current_scene
	if root == null:
		return null
	return _scan_for_paperdoll(root)

func _scan_for_paperdoll(node: Node) -> Control:
	var s: Script = node.get_script() as Script
	if s != null and s.resource_path.ends_with("paperdoll_window.gd"):
		return node as Control
	for c in node.get_children():
		var found: Control = _scan_for_paperdoll(c)
		if found != null:
			return found
	return null

func _show_delete_confirm() -> void:
	if _delete_dialog == null:
		_delete_dialog = ConfirmationDialog.new()
		_delete_dialog.title = "Delete Item"
		# Track 15.1 — route through DestroyItem on the wire.
		_delete_dialog.confirmed.connect(_confirm_trash_delete)
		_delete_dialog.visibility_changed.connect(func():
			if not _delete_dialog.visible:
				Inventory.note_modal_closed())
		add_child(_delete_dialog)
	var del_item: ItemData = Inventory.cursor_slot["item"]
	var del_count: int = Inventory.cursor_slot["count"]
	if del_count > 1:
		_delete_dialog.dialog_text = "Delete %d × %s?" % [del_count, del_item.item_name]
	else:
		_delete_dialog.dialog_text = "Delete %s?" % del_item.item_name
	_delete_dialog.popup_centered()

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
