class_name TabPages
extends Container
# A window's pages: a TabRow across the top and, under it, the page of the tab
# chosen. Every child of this node is a page, and its tab reads the page's
# name (a scene names its pages "Coins", "Items"; `tab_title` metadata
# overrides it). The box is as large as its largest page whichever one is
# showing, so a window fitted to it never changes size when a tab is pressed.

signal tab_changed(index: int)

# Between the tabs and the page.
const GAP := 10.0

var current: int = 0:
	set(value):
		current = value
		_show_current()

var _row: TabRow
var _pages: Array[Control] = []
var _rebuild_queued := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = TabRow.new()
	_row.tab_chosen.connect(_on_tab_chosen)
	add_child(_row, false, Node.INTERNAL_MODE_FRONT)
	child_order_changed.connect(_queue_rebuild)

func _ready() -> void:
	_rebuild()

func page_count() -> int:
	return _pages.size()

func current_page() -> Control:
	return _pages[current] if current >= 0 and current < _pages.size() else null

# Pages come and go (a window built in code adds them one by one): the tabs
# are made again once, after the last of them.
func _queue_rebuild() -> void:
	if _rebuild_queued or not is_inside_tree():
		return
	_rebuild_queued = true
	_rebuild.call_deferred()

func _rebuild() -> void:
	_rebuild_queued = false
	_pages.clear()
	var titles := PackedStringArray()
	for child in get_children():
		if child is Control:
			_pages.append(child)
			titles.append(String(child.get_meta("tab_title", child.name)))
	_row.set_tabs(titles)
	current = clampi(current, 0, maxi(_pages.size() - 1, 0))
	update_minimum_size()
	queue_sort()

func _on_tab_chosen(index: int) -> void:
	current = index
	tab_changed.emit(index)

func _show_current() -> void:
	if _row != null and _row.current != current:
		_row.current = current
	for i in _pages.size():
		_pages[i].visible = i == current

# The tabs' width or the widest page's, and the tallest page under the tabs:
# hidden pages count, so the box never changes size with the tab.
func _get_minimum_size() -> Vector2:
	var page := Vector2.ZERO
	for p in _pages:
		page = page.max(p.get_combined_minimum_size())
	var row := _row.get_combined_minimum_size() if _row != null else Vector2.ZERO
	return Vector2(maxf(row.x, page.x), row.y + GAP + page.y)

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or _row == null:
		return
	fit_child_in_rect(_row, Rect2(0.0, 0.0, size.x, TabRow.HEIGHT))
	var top := TabRow.HEIGHT + GAP
	for p in _pages:
		fit_child_in_rect(p, Rect2(0.0, top, size.x, maxf(size.y - top, 0.0)))
