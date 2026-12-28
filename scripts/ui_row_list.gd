class_name UIRowList
extends ScrollContainer
# A list of UIRows that scrolls: every other row striped, one row chosen at a
# time. The owner hands it the rows as plain data (set_rows), listens for a
# press, and never builds a row or keeps the chosen one itself. Its height is
# a number of rows (set_visible_rows), so a window fitted to it keeps its size
# however many rows the list holds; room for the scroll bar is always kept,
# so rows never change width when it appears.

# A left press on a row: it is now the chosen row.
signal row_chosen(index: int)
# Any press on a row, with its button (a right click or a second left click
# acts on a row in most windows).
signal row_pressed(index: int, button: MouseButton)
# The mouse is over a row; -1 when it leaves the list's rows.
signal row_hovered(index: int)
# Enter on the chosen row, in a list that takes the keyboard.
signal row_activated(index: int)

const GAP := 2.0

# The chosen row, or -1.
var selected: int = -1:
	set(value):
		selected = value
		for i in _rows.size():
			_rows[i].set_selected(i == selected)

# A list that is only read (what is nearby): shorter rows that take no
# presses, so nothing in it is chosen and a drag on it moves the window. Set
# before the first rows are.
var reading := false

# The keyboard chooses too: Up and Down move the chosen row, Enter is
# row_activated. For a list outside the world (the launcher's characters);
# in the world the arrow keys are the player's, so it is off unless asked for.
var keyboard := false:
	set(value):
		keyboard = value
		focus_mode = Control.FOCUS_ALL if keyboard else Control.FOCUS_NONE

var _box: VBoxContainer
var _rows: Array[UIRow] = []

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", int(GAP))
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_box)

# The list's height, in rows; more rows than this scroll.
func set_visible_rows(count: int) -> void:
	var each := UIRow.READING_HEIGHT if reading else UIRow.HEIGHT
	custom_minimum_size.y = count * each + maxi(count - 1, 0) * GAP

# The rows, top to bottom. Each is a Dictionary: "text" (the name), and any of
# "picture" (Texture2D), "right" (the word at the right), "mid" (a quieter
# word left of it, "mid_width" wide at least), "note" (a second line),
# "dimmed" (bool), "color" (the name's colour). Rows are reused, so
# the list keeps its scroll place; the chosen row stays chosen while it still
# exists.
func set_rows(entries: Array) -> void:
	while _rows.size() > entries.size():
		var gone: UIRow = _rows.pop_back()
		_box.remove_child(gone)
		gone.queue_free()
	while _rows.size() < entries.size():
		var index := _rows.size()
		var made := UIRow.new()
		if reading:
			made.set_reading()
		made.pressed.connect(_on_row_pressed.bind(index))
		made.mouse_entered.connect(func(): row_hovered.emit(index))
		made.mouse_exited.connect(func(): row_hovered.emit(-1))
		_box.add_child(made)
		_rows.append(made)
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var r := _rows[i]
		r.show_row(entry.get("picture"), String(entry.get("text", "")), String(entry.get("right", "")), String(entry.get("note", "")))
		r.set_mid(String(entry.get("mid", "")), float(entry.get("mid_width", 0.0)))
		r.set_striped(i % 2 == 1)
		r.set_dimmed(bool(entry.get("dimmed", false)))
		r.set_text_color(entry.get("color", Color.TRANSPARENT))
	if selected >= entries.size():
		selected = -1
	else:
		selected = selected

# Scroll so a row can be seen (one chosen by code, not by a click on it).
func reveal(index: int) -> void:
	var r := row(index)
	if r != null:
		ensure_control_visible(r)

func row_count() -> int:
	return _rows.size()

func row(index: int) -> UIRow:
	return _rows[index] if index >= 0 and index < _rows.size() else null

func _gui_input(event: InputEvent) -> void:
	if not keyboard or reading or _rows.is_empty():
		return
	if event.is_action_pressed("ui_accept"):
		if selected >= 0:
			row_activated.emit(selected)
		accept_event()
		return
	var step := 0
	if event.is_action_pressed("ui_down", true):
		step = 1
	elif event.is_action_pressed("ui_up", true):
		step = -1
	if step == 0:
		return
	var next := clampi(selected + step, 0, _rows.size() - 1)
	if next != selected:
		selected = next
		row_chosen.emit(next)
		reveal(next)
	accept_event()

func _on_row_pressed(button: MouseButton, index: int) -> void:
	if reading:
		return
	if keyboard:
		grab_focus()
	if button == MOUSE_BUTTON_LEFT and index != selected:
		selected = index
		row_chosen.emit(index)
	row_pressed.emit(index, button)
