extends DraggablePanel
class_name TrackWindow

# What is alive within TRACK_RANGE, nearest first: each creature's name, its
# level and how far off it is, read again every REFRESH_INTERVAL while the
# window is open. Opened and closed by /track. It shows only what the client
# has already been told is near (the bodies in the "enemies" group), so it
# asks the server nothing.
#
# The frame is scenes/track_window.tscn; this script fills the list. The rows
# are only read: nothing in the list is chosen, and a drag on it moves the
# window.

const TRACK_RANGE := 60.0
const REFRESH_INTERVAL := 2.0
const VISIBLE_ROWS := 8
const BODY_WIDTH := 330.0
# The level's column, wide enough for "Level 60".
const LEVEL_WIDTH := 72.0
# Where the window first opens: in from the screen's right edge, down from
# its top (clear of the target frame at the top's middle).
const OPEN_INSET := Vector2(24.0, 150.0)

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _list: UIRowList = $Frame/Body/VBox/List
@onready var _hint: Label = $Frame/Body/VBox/Hint
var _timer: float = 0.0
var _placed := false

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	_list.reading = true
	_list.set_visible_rows(VISIBLE_ROWS)
	_refresh()
	fit_content(_frame)

func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer >= REFRESH_INTERVAL:
		_timer = 0.0
		_refresh()

# The living creatures in range of `from`, nearest first: {name, level, dist}.
func creatures_near(from: Vector3) -> Array:
	var found: Array = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var dist: float = from.distance_to(enemy.global_position)
		if dist <= TRACK_RANGE:
			found.append({"name": enemy.mob_name, "level": enemy.level, "dist": dist})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dist"] < b["dist"])
	return found

func _refresh() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var found: Array = creatures_near(player.global_position) if player != null else []
	var entries: Array = []
	for c: Dictionary in found:
		entries.append({
			"text": String(c["name"]),
			"mid": "Level %d" % int(c["level"]),
			"mid_width": LEVEL_WIDTH,
			"right": "%d m" % int(round(float(c["dist"]))),
		})
	_list.set_rows(entries)
	if entries.is_empty():
		_hint.text = "Nothing within %d m." % int(TRACK_RANGE)
	else:
		_hint.text = "%d within %d m, nearest first." % [entries.size(), int(TRACK_RANGE)]

# What the list says (the probes read these).
func row_count() -> int:
	return _list.row_count()

func row_text(index: int) -> String:
	var r := _list.row(index)
	return r.shown_text() if r != null else ""

func row_level(index: int) -> String:
	var r := _list.row(index)
	return r.shown_mid() if r != null else ""

func row_distance(index: int) -> String:
	var r := _list.row(index)
	return r.shown_right() if r != null else ""

func shown_hint() -> String:
	return _hint.text

func toggle() -> void:
	visible = not visible
	if not visible:
		return
	# Read at once, not at the next tick of the timer.
	_timer = 0.0
	_refresh()
	if not _placed:
		_placed = true
		position = Vector2(get_viewport_rect().size.x - size.x - OPEN_INSET.x, OPEN_INSET.y).round()
