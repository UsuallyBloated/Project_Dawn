extends DraggablePanel
class_name InspectWindow

# What another player is wearing, read only: their name and the ten equipment
# slots, laid out as on the Character window (Paperdoll has the order), each
# with the piece's name beside it and its tooltip under the mouse. Opened by
# /inspect or a right-click on a player; filled when the server answers
# (`Net.world_inspect_result`). Only what is worn is public: nothing in bags.
#
# The frame is scenes/inspect_window.tscn; this script builds the slots and
# fills them.

const STATE_WAITING := "Looking..."
const STATE_SHOWN := "Worn equipment"
const STATE_GONE := "Not in the world."
const EMPTY := "Empty"
const NO_NAME := "-"
# Between a slot and the words beside it.
const SLOT_GAP := 10
# The least width kept for a piece's name when no item can be measured.
const NAME_WIDTH_FLOOR := 180.0

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _name: Label = $Frame/Body/VBox/NameRow/Name
@onready var _state: Label = $Frame/Body/VBox/NameRow/State
@onready var _left: VBoxContainer = $Frame/Body/VBox/Worn/Left
@onready var _right: VBoxContainer = $Frame/Body/VBox/Worn/Right

var _cells: Dictionary = {}    # slot id -> UISlot
var _labels: Dictionary = {}   # slot id -> Label (the piece's name)
var _worn: Dictionary = {}     # slot id -> ItemData
var _tooltip: PanelContainer
var _tooltip_label: Label
var _current_target_char_id: int = 0

func _ready() -> void:
	_header.close_pressed.connect(func() -> void: visible = false)
	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	_build_slots()
	Net.world_inspect_result.connect(_on_inspect_result)
	fit_content(_frame)
	centre_when_first_shown()

# One entry per slot: the slot, and beside it what the slot is and what is in
# it. The right-hand column is the left's mirror, so the slots stand at the
# window's two edges with the words between them.
func _build_slots() -> void:
	var name_width := _widest_item_name()
	for pair in [[_left, Paperdoll.LEFT, false], [_right, Paperdoll.RIGHT, true]]:
		for slot: String in pair[1]:
			var mirrored: bool = pair[2]
			var entry := HBoxContainer.new()
			entry.add_theme_constant_override("separation", SLOT_GAP)
			entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
			(pair[0] as VBoxContainer).add_child(entry)

			var cell := UISlot.new()
			cell.set_empty_mark(slot)
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.mouse_entered.connect(_on_slot_hover.bind(slot))
			cell.mouse_exited.connect(func() -> void: _tooltip.visible = false)

			var words := VBoxContainer.new()
			words.add_theme_constant_override("separation", -2)
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words.custom_minimum_size.x = name_width
			words.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var caption := Label.new()
			caption.theme_type_variation = &"DimLabel"
			caption.add_theme_font_size_override("font_size", 14)
			caption.text = Paperdoll.title(slot)
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			words.add_child(caption)
			var piece := Label.new()
			piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
			words.add_child(piece)
			if mirrored:
				caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				piece.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				entry.add_child(words)
				entry.add_child(cell)
			else:
				entry.add_child(cell)
				entry.add_child(words)
			_cells[slot] = cell
			_labels[slot] = piece
	_clear_slots()

# How wide the longest name of anything wearable is drawn, so the window is
# the same size whoever is looked at.
func _widest_item_name() -> float:
	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	var widest := NAME_WIDTH_FLOOR
	for item: ItemData in ItemRegistry.all_items():
		if item.type in Paperdoll.WORN_TYPES:
			widest = maxf(widest, font.get_string_size(item.item_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return ceilf(widest)

func open_for(target_char_id: int, target_name: String) -> void:
	# Shown at once, before the server answers, so the click is seen to work.
	_current_target_char_id = target_char_id
	_name.text = target_name if target_name != "" else NO_NAME
	_state.text = STATE_WAITING
	_clear_slots()
	visible = true

func _on_inspect_result(
	target_char_id: int,
	target_name: String,
	slot_keys: PackedInt32Array,
	item_paths: PackedStringArray,
) -> void:
	# Only the answer about the player this window is open on counts: one
	# for an earlier request is dropped.
	if target_char_id != _current_target_char_id:
		return
	_clear_slots()
	if target_name == "" and slot_keys.is_empty():
		_state.text = STATE_GONE
		return
	_name.text = target_name
	_state.text = STATE_SHOWN
	for i in slot_keys.size():
		var index: int = slot_keys[i]
		if index < 0 or index >= Equipment.SLOTS.size():
			continue
		var path: String = item_paths[i] if i < item_paths.size() else ""
		_show_piece(String(Equipment.SLOTS[index]), path)

func _show_piece(slot: String, path: String) -> void:
	var cell: UISlot = _cells.get(slot)
	var label: Label = _labels.get(slot)
	if cell == null or label == null or path == "":
		return
	var item: ItemData = load(path) as ItemData if ResourceLoader.exists(path) else null
	if item == null or item.item_name == "":
		# A piece this build has no file for: named from the path it came as.
		cell.show_entry(null, "?")
		label.text = path.get_file().get_basename().capitalize()
	else:
		_worn[slot] = item
		cell.show_stack({"item": item, "count": 1})
		label.text = item.item_name
	label.theme_type_variation = &""

func _clear_slots() -> void:
	_worn.clear()
	_tooltip.visible = false
	for slot: String in _cells:
		(_cells[slot] as UISlot).show_stack(null)
		var label: Label = _labels[slot]
		label.text = EMPTY
		label.theme_type_variation = &"DimLabel"

func _on_slot_hover(slot: String) -> void:
	_tooltip_label.text = slot_tooltip_text(slot)
	show_tooltip_beside(_tooltip, _cells[slot])

# What the window says (the probes read these).
func shown_name() -> String:
	return _name.text

func shown_state() -> String:
	return _state.text

func shown_piece(slot: String) -> String:
	var label: Label = _labels.get(slot)
	return label.text if label != null else ""

func slot_cell(slot: String) -> UISlot:
	return _cells.get(slot)

# What a slot's tooltip says: the piece's, or which slot stands empty.
func slot_tooltip_text(slot: String) -> String:
	var item: ItemData = _worn.get(slot)
	return item_tooltip_text(item) if item != null else "%s (empty)" % Paperdoll.title(slot)
