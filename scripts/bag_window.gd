extends DraggablePanel
class_name BagWindow

# The window on one carried bag: a grid of its inner slots, read from the
# Inventory mirror, every click a MoveItem through the server's cursor slot.
# VaultBagWindow is the same grid on a bag resting in a bank vault; it
# replaces what the cells read (_contents) and what a click asks (_on_slot_input).

const COLS := 4

var bag_index: int = -1

var _slot_cells: Array[UISlot] = []
var _tooltip: PanelContainer = null
var _tooltip_label: Label = null

func init_bag(p_bag_index: int) -> void:
	bag_index = p_bag_index
	_build_ui(Inventory.base_slots[bag_index]["item"].item_name, Inventory.bag_contents[bag_index].size())
	Inventory.inventory_changed.connect(_refresh)
	_refresh()

# The bag's inner slots, null or {item, count} each; empty when the bag is
# gone. The one place the cells read from.
func _contents() -> Array:
	if Inventory.base_slots[bag_index] == null or Inventory.bag_contents[bag_index] == null:
		return []
	return Inventory.bag_contents[bag_index]

func _build_ui(title_text: String, num_slots: int) -> void:
	theme_type_variation = &"WindowPanel"

	var frame := VBoxContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("separation", 6)
	frame.offset_left = FRAME_INSET; frame.offset_top = FRAME_INSET
	frame.offset_right = -FRAME_INSET; frame.offset_bottom = -FRAME_INSET
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	var header := WindowHeader.new()
	header.title = title_text
	header.close_pressed.connect(func(): visible = false)
	frame.add_child(header)

	var body := MarginContainer.new()
	body.add_theme_constant_override("margin_left", int(BODY_INSET))
	body.add_theme_constant_override("margin_right", int(BODY_INSET))
	body.add_theme_constant_override("margin_top", 2)
	body.add_theme_constant_override("margin_bottom", int(BODY_INSET))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(body)

	var grid := GridContainer.new()
	grid.columns = mini(num_slots, COLS)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(grid)

	for i in num_slots:
		var cell := UISlot.new()
		cell.mouse_entered.connect(_on_slot_hover.bind(i))
		cell.mouse_exited.connect(func(): _tooltip.visible = false)
		cell.gui_input.connect(_on_slot_input.bind(i))
		grid.add_child(cell)
		_slot_cells.append(cell)

	# No Stack All here. It lives once, in the main inventory window: the action
	# is inventory-wide rather than per-bag, so a copy in each open bag window
	# offered a choice that did not exist. Destroying is the inventory window's
	# trash cell, with the item held.

	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	fit_content(frame)

func _refresh() -> void:
	var slots: Array = _contents()
	if slots.is_empty():
		return
	for i in _slot_cells.size():
		_slot_cells[i].show_stack(slots[i] if i < slots.size() else null)

func _on_slot_hover(index: int) -> void:
	var slots: Array = _contents()
	var slot = slots[index] if index < slots.size() else null
	if slot == null:
		_tooltip.visible = false
		return
	var item: ItemData = slot["item"]
	var lines := [item.item_name, item.description]
	_append_stat_lines(item, lines)
	_tooltip_label.text = "\n".join(lines)
	show_tooltip_beside(_tooltip, _slot_cells[index])

func _on_slot_input(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return

	if event.button_index == MOUSE_BUTTON_RIGHT:
		if Inventory.cursor_slot != null:
			return
		var slot = Inventory.get_slot(bag_index, index)
		if slot == null:
			return
		# Banker slice 2 — with the bank open, right-click quick-transfers the
		# whole stack into the selected vault instead of use/equip/open.
		if BankerManager.bank_is_open:
			Net.broadcast_bank_store_item(NetProtocol.inv_location_bag(bag_index), index, BankerManager.deposit_to_shared)
			get_viewport().set_input_as_handled()
			return
		var item: ItemData = slot["item"]
		if item.is_mount:
			# Track 22.C — mount whistle (MountManager refuses until the
			# server has a mount model).
			MountManager.summon(item)
			get_viewport().set_input_as_handled()
		elif item.type == ItemData.Type.CONSUMABLE:
			_use_consumable(item, index)
			get_viewport().set_input_as_handled()
		elif item.type != ItemData.Type.MISC:
			# Track 15.1 — routes through Net.broadcast_equip_item.
			Equipment.request_equip_from(NetProtocol.inv_location_bag(bag_index), index, item)
			get_viewport().set_input_as_handled()
		return

	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	# PD_W0027 — a server-cursor item places into the clicked inner slot
	# (same law as the base cells).
	if Inventory.cursor_slot != null:
		Net.broadcast_move_item(NetProtocol.INV_LOCATION_CURSOR, 0, NetProtocol.inv_location_bag(bag_index), index)
		get_viewport().set_input_as_handled()
		return

	var slot = Inventory.get_slot(bag_index, index)
	if slot == null:
		return
	# PD_W0027 slice 1.5 — every lift goes through the real cursor.
	Net.broadcast_move_item(NetProtocol.inv_location_bag(bag_index), index, NetProtocol.INV_LOCATION_CURSOR, 0)
	_tooltip.visible = false
	get_viewport().set_input_as_handled()

func _use_consumable(item: ItemData, index: int) -> void:
	# Track 15.2 — server-authoritative consumable use. Mirrors the
	# inventory_window arm; see the comment there for the full
	# rationale. The server narrates a hand-eat.
	if item.is_food or item.is_drink:
		Net.hand_eat_requested.emit(item.is_food, item.is_drink)
		Net.broadcast_use_consumable(NetProtocol.inv_location_bag(bag_index), index)
	elif item.heal_on_use > 0.0 or item.mp_on_use > 0.0:
		Net.broadcast_use_consumable(NetProtocol.inv_location_bag(bag_index), index)
		CombatLog.add_line("You use %s." % item.item_name, CombatLog.MsgType.INFO)
	else:
		CombatLog.add_line("You can't use %s that way." % item.item_name, CombatLog.MsgType.INFO)
