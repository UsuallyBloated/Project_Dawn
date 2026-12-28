class_name SocialWindow
extends DraggablePanel
# The socials (macros): the character's library of them at the left, the one
# being written at the right (the six letters its button wears, and up to
# five lines). Opened from a hotbar slot's right-click menu, either to look
# after the library or to choose a social for that slot.
#
# A social's lines run exactly as if typed into the chat line, one after the
# other; %t becomes the target's name and %n the character's own. Nothing
# here runs anything: SocialHotkeys owns the library and the slots, and this
# window reads and edits it.
#
# This was one of the engine's own pop-up windows, in the engine's grey with
# text down to 10 px, and its help named a command (/attack) the game does
# not have. In choose mode the only way to put a social on the slot was a
# double click nothing mentioned; there is a button for it now.

# The HUD holds one; the hotbar finds it by GROUP.
const GROUP := "social_window"
const LINE_COUNT := 5
const VISIBLE_ROWS := 6
const BODY_WIDTH := 640.0
const LINE_NUMBER_WIDTH := 18.0
const UNNAMED := "(unnamed)"
const DEFAULT_LABEL := "Macro"
const HELP := "Each line runs as if typed in the chat line. %t is your target's name, %n is your own."
const LIMIT := "up to %d letters"
const SAID_LIBRARY := "Choose a social to change it, or make a new one."
const SAID_CHOOSE := "Choose a social for slot %d, or make a new one."
const SAID_NEW := "A new social: give it a label and its lines, then Save."
const SAID_SAVED := "Saved. Every slot that holds this social uses the new lines."
const SAID_CHANGING := "Change %s here, then Save."
const SAID_CHOSEN := "%s is chosen: put it on slot %d, or change it first."
const ASSIGN := "Put on Slot %d"
# The button when the hotbar has been turned to another page since: the slot
# meant is the one on the page the window was opened from.
const ASSIGN_ON_PAGE := "Put on Slot %d, Page %d"
# A row shows this much of a social's first line. The whole line (up to 250
# letters) made the row, the list and then the window as wide as the line,
# which pushed Save and the close button off the screen.
const PREVIEW_CHARS := 26
const PREVIEW_MORE := "..."
const DELETE_TITLE := "Delete Social"
const DELETE_ASK := "Delete %s?"
const DELETE_NOTE := "It comes off every slot that holds it."
const DELETE_YES := "Delete"
const DELETE_NO := "Keep"

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _said: Label = $Frame/Body/VBox/Said
@onready var _list: UIRowList = $Frame/Body/VBox/Columns/Library/List
@onready var _empty: Label = $Frame/Body/VBox/Columns/Library/Empty
@onready var _new_btn: Button = $Frame/Body/VBox/Columns/Library/Buttons/NewBtn
@onready var _delete_btn: Button = $Frame/Body/VBox/Columns/Library/Buttons/DeleteBtn
@onready var _label: LineEdit = $Frame/Body/VBox/Columns/Editor/LabelRow/Label
@onready var _limit: Label = $Frame/Body/VBox/Columns/Editor/LabelRow/Limit
@onready var _lines_box: VBoxContainer = $Frame/Body/VBox/Columns/Editor/Lines
@onready var _help: Label = $Frame/Body/VBox/Columns/Editor/Help
@onready var _assign_btn: Button = $Frame/Body/VBox/Buttons/AssignBtn
@onready var _save_btn: Button = $Frame/Body/VBox/Buttons/SaveBtn

var _lines: Array[LineEdit] = []
# The library entry in the editor ("" for one not saved yet).
var _editing_id := ""
# Choosing for a slot (-1: only looking after the library), and the hotbar
# page that slot is on: the page showing when the window was opened, which
# the player can turn while it is up.
var _slot := -1
var _bank := 0

func _ready() -> void:
	add_to_group(GROUP)
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_help.text = HELP
	_label.max_length = SocialHotkeys.MAX_LABEL_LENGTH
	_limit.text = LIMIT % SocialHotkeys.MAX_LABEL_LENGTH
	for i in LINE_COUNT:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := Label.new()
		number.text = str(i + 1)
		number.theme_type_variation = &"DimLabel"
		number.custom_minimum_size.x = LINE_NUMBER_WIDTH
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(number)
		var line := LineEdit.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.max_length = ChatChannel.MAX_CHARS
		line.placeholder_text = "/say Hello, %t!" if i == 0 else ""
		row.add_child(line)
		_lines_box.add_child(row)
		_lines.append(line)
	_list.set_visible_rows(VISIBLE_ROWS)
	_empty.custom_minimum_size.y = _list.custom_minimum_size.y
	_list.row_chosen.connect(_on_row_chosen)
	_list.row_pressed.connect(_on_row_pressed)
	_header.close_pressed.connect(func() -> void: visible = false)
	_new_btn.pressed.connect(_on_new)
	_delete_btn.pressed.connect(_on_delete)
	_save_btn.pressed.connect(_on_save)
	_assign_btn.pressed.connect(_on_assign)
	SocialHotkeys.library_changed.connect(_refresh_list)
	SocialHotkeys.bank_changed.connect(func(_bank_idx: int) -> void: _show_assign_label())
	fit_content(_frame)
	centre_when_first_shown()

# The HUD's window, or null where there is no HUD (a tool run).
static func find(tree: SceneTree) -> SocialWindow:
	return tree.get_first_node_in_group(GROUP) as SocialWindow

# Opens to look after the library.
func open_library() -> void:
	_open(-1)

# Opens to choose a social for a hotbar slot (0-based).
func open_for_slot(slot: int) -> void:
	_open(slot)

func _open(slot: int) -> void:
	_slot = slot
	_bank = SocialHotkeys.current_bank
	_editing_id = ""
	_assign_btn.visible = slot >= 0
	_show_assign_label()
	_clear_editor()
	_refresh_list()
	_show_said()
	visible = true
	raise_to_front()

func _show_assign_label() -> void:
	if _slot < 0:
		return
	if SocialHotkeys.current_bank == _bank:
		_assign_btn.text = ASSIGN % (_slot + 1)
	else:
		_assign_btn.text = ASSIGN_ON_PAGE % [_slot + 1, _bank + 1]

# The line under the title: what the window is for, or which social is in
# the editor.
func _show_said() -> void:
	if _editing_id == "":
		_said.text = (SAID_CHOOSE % (_slot + 1)) if _slot >= 0 else SAID_LIBRARY
		return
	var shown := String(SocialHotkeys.library_get(_editing_id).get("label", ""))
	if shown == "":
		shown = UNNAMED
	_said.text = (SAID_CHOSEN % [shown, _slot + 1]) if _slot >= 0 else (SAID_CHANGING % shown)

func _refresh_list() -> void:
	var rows: Array = []
	var chosen := -1
	var entries: Array = SocialHotkeys.library_list()
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var lines: Array = entry["lines"]
		rows.append({
			"text": String(entry["label"]) if String(entry["label"]) != "" else UNNAMED,
			"note": _first_line(lines),
		})
		if entry["id"] == _editing_id:
			chosen = i
	_list.set_rows(rows)
	_list.selected = chosen
	_list.visible = not rows.is_empty()
	_empty.visible = rows.is_empty()
	if chosen < 0:
		_editing_id = ""
	_delete_btn.disabled = _editing_id == ""
	_assign_btn.disabled = _editing_id == ""

# The first line a social has anything on, for its row: its start, when it
# is long.
func _first_line(lines: Array) -> String:
	for line: String in lines:
		var shown := line.strip_edges()
		if shown == "":
			continue
		if shown.length() > PREVIEW_CHARS:
			return shown.left(PREVIEW_CHARS).strip_edges() + PREVIEW_MORE
		return shown
	return ""

func _on_row_chosen(index: int) -> void:
	var entries: Array = SocialHotkeys.library_list()
	if index < 0 or index >= entries.size():
		return
	var entry: Dictionary = entries[index]
	_editing_id = entry["id"]
	_label.text = entry["label"]
	var lines: Array = entry["lines"]
	for i in LINE_COUNT:
		_lines[i].text = lines[i] if i < lines.size() else ""
	_delete_btn.disabled = false
	_assign_btn.disabled = false
	_show_said()

# A second press on the chosen social, when choosing for a slot, puts it on.
var _last_pressed := -1
var _last_pressed_ms := 0
const DOUBLE_CLICK_MS := 400

func _on_row_pressed(index: int, button: MouseButton) -> void:
	if button != MOUSE_BUTTON_LEFT or _slot < 0:
		return
	var now := Time.get_ticks_msec()
	if index == _last_pressed and now - _last_pressed_ms <= DOUBLE_CLICK_MS:
		_last_pressed = -1
		_on_assign()
		return
	_last_pressed = index
	_last_pressed_ms = now

func _on_new() -> void:
	_editing_id = ""
	_clear_editor()
	_list.selected = -1
	_delete_btn.disabled = true
	_assign_btn.disabled = true
	_said.text = SAID_NEW
	_label.grab_focus()

func _on_save() -> void:
	var label := _label.text.strip_edges()
	if label == "":
		label = DEFAULT_LABEL
	var lines: Array = []
	for line in _lines:
		lines.append(line.text)
	if _editing_id == "":
		# A new social. Made while choosing for a slot, it goes straight on
		# the slot: that is what it was made for.
		_editing_id = SocialHotkeys.library_add(label, lines)
		if _slot >= 0:
			_put_on_slot()
			return
	else:
		SocialHotkeys.library_edit(_editing_id, label, lines)
	_refresh_list()
	_said.text = SAID_SAVED

# Puts the chosen social on the slot this was opened for, and closes. What
# is in the fields goes with it: the button sits beside Save, and a change
# typed and not yet saved used to be thrown away without a word.
func _on_assign() -> void:
	if _slot < 0 or _editing_id == "":
		return
	var label := _label.text.strip_edges()
	var lines: Array = []
	for line in _lines:
		lines.append(line.text)
	SocialHotkeys.library_edit(_editing_id, label if label != "" else DEFAULT_LABEL, lines)
	_put_on_slot()

func _put_on_slot() -> void:
	SocialHotkeys.set_slot_social_ref(_slot, _editing_id, _bank)
	visible = false

# Deleting a social takes it off every slot that holds it, so it asks first.
func _on_delete() -> void:
	if _editing_id == "":
		return
	var entry: Dictionary = SocialHotkeys.library_get(_editing_id)
	var shown := String(entry.get("label", ""))
	var prompt := ModalPrompt.find(get_tree())
	if prompt == null:
		_delete_now(_editing_id)
		return
	prompt.ask(DELETE_TITLE, DELETE_ASK % (shown if shown != "" else UNNAMED), DELETE_YES, DELETE_NO,
		_delete_now.bind(_editing_id), Callable(), DELETE_NOTE)

func _delete_now(id: String) -> void:
	# Asked before the delete: the library's own change signal refreshes the
	# list, which already forgets an entry that is gone.
	var was_in_editor := id == _editing_id
	SocialHotkeys.library_delete(id)
	if was_in_editor:
		_editing_id = ""
		_clear_editor()
	_refresh_list()
	_show_said()

func _clear_editor() -> void:
	_label.text = ""
	for line in _lines:
		line.text = ""

# What the window shows (the probes read these).
func shown_said() -> String:
	return _said.text

func shown_rows() -> PackedStringArray:
	var names := PackedStringArray()
	for i in _list.row_count():
		names.append(_list.row(i).shown_text())
	return names

func library_list() -> UIRowList:
	return _list

func label_field() -> LineEdit:
	return _label

func line_fields() -> Array[LineEdit]:
	return _lines

func shown_help() -> String:
	return _help.text

func assign_button() -> Button:
	return _assign_btn

func delete_button() -> Button:
	return _delete_btn

func press_new() -> void:
	_on_new()

func press_save() -> void:
	_on_save()

func press_delete() -> void:
	_on_delete()

func press_assign() -> void:
	_on_assign()
