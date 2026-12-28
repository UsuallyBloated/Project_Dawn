class_name TestPanelWindow
extends DraggablePanel
# The GM Test Panel's window: a page of tools per kind (the tabs), each page
# rows of a caption and what belongs to it. It lays things out and reports a
# press of its close button; scripts/test_panel.gd, which owns it, knows what
# every button does.
#
# The panel used to be a strip 240 px wide of hand-made tan boxes with text
# down to 10 px, its six sections folding and scrolling in a 480 px window.
# It is a window of the kit now: a tab per section, nothing to scroll.

signal close_pressed

const BODY_WIDTH := 430.0
# Every row's caption has this much room, so the rows' controls start in one
# column.
const CAPTION_WIDTH := 78.0
const CAPTION_FONT_SIZE := 15
const ROW_GAP := 6

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _pages: TabPages = $Frame/Body/VBox/Pages

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: close_pressed.emit())
	fit_content(_frame)

# A row on a page: its caption at the left ("" for none), and the box its
# buttons and controls go in.
func add_row(page_name: String, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption_label(caption, CAPTION_WIDTH))
	_page(page_name).add_child(row)
	return row

# Quiet words of a row: its caption, or a number beside a slider.
func caption_label(text: String, width: float = 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"DimLabel"
	label.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	label.custom_minimum_size.x = width
	return label

# A button in a row; a row's buttons share its width. `grave` marks one that
# takes something away (a death, the wallet, every mob in view).
func add_button(row: HBoxContainer, text: String, action: Callable, grave: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"SmallButton"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if grave:
		for colour in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(colour, UITheme.palette_colour("warning"))
	button.pressed.connect(action)
	row.add_child(button)
	return button

# A control across a page's whole width (a search field, a list).
func add_wide(page_name: String, control: Control) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page(page_name).add_child(control)

# A line of quiet words across a page. One line, never wrapped: a page that
# is not showing is measured without being laid out, where a line that wraps
# comes out one word wide and many lines tall.
func add_note(page_name: String, text: String) -> Label:
	var label := caption_label(text)
	_page(page_name).add_child(label)
	return label

func _page(page_name: String) -> VBoxContainer:
	return _pages.get_node(page_name) as VBoxContainer

# What the window shows (the probes read these).
func page_names() -> PackedStringArray:
	var names := PackedStringArray()
	for page in _pages.get_children():
		names.append(String(page.name))
	return names

func shown_page() -> String:
	var page := _pages.current_page()
	return String(page.name) if page != null else ""

# Shows a page by its name, as a click on its tab does.
func show_page(page_name: String) -> void:
	var at := page_names().find(page_name)
	if at >= 0:
		_pages.current = at

# Every button on a page, in reading order (the rows' buttons, not a
# drop-down or a tick).
func buttons(page_name: String) -> Array[Button]:
	var found: Array[Button] = []
	_collect_buttons(_page(page_name), found)
	return found

func _collect_buttons(node: Node, found: Array[Button]) -> void:
	for child in node.get_children():
		if child is Button and not (child is OptionButton) and not (child is CheckBox):
			found.append(child)
		_collect_buttons(child, found)

# The button on a page that reads `text`, or null.
func button(page_name: String, text: String) -> Button:
	for b in buttons(page_name):
		if b.text == text:
			return b
	return null
