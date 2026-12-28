extends DraggablePanel
class_name DebugConsole

# In-game tail of DebugLog: seeded from DebugLog.recent_lines, then fed by
# DebugLog.line_emitted. No file IO; everything is in memory, so it stays
# useful even if DebugLog's file is broken. hud.gd shows and hides it (the
# backtick key, or /console in chat).
#
# A window of the kit (scenes/debug_console.tscn): it drags by its header,
# takes a new size from its edges or the grip in its corner, comes to the
# front on a click and closes on Escape with the HUD's other windows.

const MAX_VISIBLE_LINES := 2000
# Where and how large it first opens, and the least it is dragged down to
# (what it holds can ask for more).
const FIRST_PLACE := Vector2(60.0, 60.0)
const FIRST_SIZE := Vector2(960.0, 540.0)
const SMALLEST := Vector2(420.0, 240.0)
# Within this of the end counts as reading the newest lines: a not quite
# pixel-perfect scroll position still follows the log.
const AT_BOTTOM_PX := 8
# The level's colour, by palette role. A warning keeps one amber whatever
# colour the UI is turned to (the kit's palette has no role for it).
const LEVEL_ROLE := {"ERROR": "warning", "COMBAT": "link"}
const PLAIN_ROLE := "body_text"
const WARN_LEVEL := "WARN"
const WARN_COLOUR := Color("#ffd27a")

@onready var _header: WindowHeader = $Frame/Header
@onready var _scroll: ScrollContainer = $Frame/Body/VBox/Well/Pad/Scroll
@onready var _log_label: RichTextLabel = $Frame/Body/VBox/Well/Pad/Scroll/Log

func _ready() -> void:
	setup(FIRST_PLACE, FIRST_SIZE, SMALLEST)
	_header.close_pressed.connect(func() -> void: visible = false)
	# Seed from whatever DebugLog gathered before the HUD existed.
	for entry in DebugLog.recent_lines:
		_append_line(entry["text"], entry["level"])
	DebugLog.line_emitted.connect(_on_line_emitted)

# Shows or hides it. Opened, it comes to the front like any window and shows
# the newest lines.
func toggle() -> void:
	visible = not visible
	if visible:
		_scroll_to_bottom()

# What the log shows, as plain text, and how many lines it holds (the probes
# read these).
func shown_text() -> String:
	return _log_label.get_parsed_text()

func line_count() -> int:
	# The label ends on an empty paragraph after its last newline.
	return maxi(_log_label.get_paragraph_count() - 1, 0)

func _on_line_emitted(text: String, level: String) -> void:
	# Follow the log only if the reader is already at its end. Scrolled up
	# to read older lines? Stay parked, don't yank the view down.
	var was_at_bottom := _is_at_bottom()
	_append_line(text, level)
	if visible and was_at_bottom:
		_scroll_to_bottom()

func _is_at_bottom() -> bool:
	var bar := _scroll.get_v_scroll_bar()
	return _scroll.scroll_vertical >= int(bar.max_value - bar.page) - AT_BOTTOM_PX

func _append_line(text: String, level: String) -> void:
	_log_label.push_color(_colour_for_level(level))
	_log_label.add_text(text)
	_log_label.pop()
	_log_label.newline()
	# Cap the buffer so the label doesn't grow without end. Each line is one
	# paragraph (and the label ends on an empty one), so trimming by
	# paragraph count is the cleanest knob.
	while _log_label.get_paragraph_count() > MAX_VISIBLE_LINES + 1:
		_log_label.remove_paragraph(0)

func _colour_for_level(level: String) -> Color:
	if level == WARN_LEVEL:
		return WARN_COLOUR
	return UITheme.palette_colour(LEVEL_ROLE.get(level, PLAIN_ROLE))

func _scroll_to_bottom() -> void:
	# Two frames give the label time to lay out the new line before the
	# scroll bar is sent to the end. One frame isn't always enough.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
