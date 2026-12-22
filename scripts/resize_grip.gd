class_name ResizeGrip
extends TextureRect
# The kit's grip: three strokes at the end of a window's bottom row that say
# the window can be made larger or smaller, and the handle to do it by. It
# sits in the window's own layout and sizes the DraggablePanel it is in from
# its bottom right corner; the window's edges size it too.

const GLYPH := &"resize_grip"
const GLYPH_TYPE := &"Glyph"

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	size_flags_vertical = Control.SIZE_SHRINK_END
	tooltip_text = "Drag to resize"

func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_THEME_CHANGED:
		texture = get_theme_icon(GLYPH, GLYPH_TYPE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var window := _window()
		if window != null:
			window.resize_from_corner()
			accept_event()

# The window this grip is in.
func _window() -> DraggablePanel:
	var above := get_parent()
	while above != null and not (above is DraggablePanel):
		above = above.get_parent()
	return above as DraggablePanel
