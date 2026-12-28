class_name TabRow
extends Container
# A row of tabs, each the same width, across whatever holds the row: the
# kit's tab plates, the chosen one lit. One for every place the UI offers a
# choice of views or of one-of-a-few (a window's pages through TabPages, the
# bank's deposit target), so every such choice looks and behaves the same.
# The owner calls set_tabs() and listens for tab_chosen.

signal tab_chosen(index: int)

const HEIGHT := 38.0
const GAP := 4.0
const TAB := &"PageTab"
const TAB_ACTIVE := &"PageTabActive"

var current: int = 0:
	set(value):
		current = value
		_restyle()

var _buttons: Array[Button] = []

func _init() -> void:
	custom_minimum_size = Vector2(0.0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# The tabs, left to right. `current` keeps its place where it still names one.
func set_tabs(titles: PackedStringArray) -> void:
	for b in _buttons:
		remove_child(b)
		b.queue_free()
	_buttons.clear()
	for i in titles.size():
		var b := Button.new()
		b.text = titles[i]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_pressed.bind(i))
		add_child(b)
		_buttons.append(b)
	current = clampi(current, 0, maxi(titles.size() - 1, 0))
	update_minimum_size()
	queue_sort()

func tab_count() -> int:
	return _buttons.size()

func _on_pressed(index: int) -> void:
	if index == current:
		return
	current = index
	tab_chosen.emit(index)

func _restyle() -> void:
	for i in _buttons.size():
		_buttons[i].theme_type_variation = TAB_ACTIVE if i == current else TAB

# Every tab as wide as the widest needs, so no label is ever cut short.
func _get_minimum_size() -> Vector2:
	var widest := 0.0
	for b in _buttons:
		widest = maxf(widest, b.get_combined_minimum_size().x)
	var n := _buttons.size()
	return Vector2(widest * n + GAP * maxi(n - 1, 0), HEIGHT)

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or _buttons.is_empty():
		return
	var n := _buttons.size()
	var each := (size.x - GAP * (n - 1)) / n
	for i in n:
		var left := roundf(i * (each + GAP))
		var right := roundf(i * (each + GAP) + each)
		fit_child_in_rect(_buttons[i], Rect2(left, 0.0, right - left, size.y))
