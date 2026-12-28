class_name WindowHeader
extends Control
# The head of a window: the kit's title rail (its rune on the left, three
# strokes on the right), the title on it, and the close button at its end.
# One for every window, so every title sits on the same rail and every close
# button is the same size in the same corner. A scene puts one at the top of
# its window and sets `title`; a window built in code calls WindowHeader.new().
# Presses on the rail fall through to the window, which drags by them.

signal close_pressed

const HEIGHT := 45.0
const CLOSE_SIZE := 32.0
# The kit: the rail is inset 15 px in the window and the close icon sits 20 px
# from the window's top and right, so 5 px inside the rail's own corner.
const CLOSE_INSET := 5.0

@export var title: String = "":
	set(value):
		title = value
		if _title != null:
			_title.text = value.to_upper()
			update_minimum_size()
@export var closable: bool = true:
	set(value):
		closable = value
		if _close != null:
			_close.visible = value

var _rail: PanelContainer
var _title: Label
var _close: Button

func _init() -> void:
	custom_minimum_size = Vector2(0.0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS

	_rail = PanelContainer.new()
	_rail.theme_type_variation = &"TitleBar"
	_rail.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rail.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_rail)

	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.text = title.to_upper()
	_rail.add_child(_title)

	_close = Button.new()
	_close.theme_type_variation = &"CloseButton"
	_close.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_close.focus_mode = Control.FOCUS_NONE
	_close.tooltip_text = "Close"
	_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_close.offset_left = -CLOSE_SIZE - CLOSE_INSET
	_close.offset_right = -CLOSE_INSET
	_close.offset_top = CLOSE_INSET
	_close.offset_bottom = CLOSE_INSET + CLOSE_SIZE
	_close.visible = closable
	_close.pressed.connect(func(): close_pressed.emit())
	add_child(_close)

# As wide as the rail needs for its rune, the whole title and its strokes: a
# title is never cut short, the window is that much wider instead.
func _get_minimum_size() -> Vector2:
	return Vector2(_rail.get_combined_minimum_size().x, HEIGHT) if _rail != null else Vector2(0.0, HEIGHT)
