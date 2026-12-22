class_name ChatSettingsWindow
extends DraggablePanel
# One chat window's settings, in one window: its name, what it shows (a tick
# per kind of line, in three columns) and how it looks (how solid the window
# and its text are, the text's size, the channel its line starts on). Opened
# from a chat window's right-click menu.
#
# These were three of the engine's pop-up dialogs (Rename, Filters, Display),
# each in the engine's grey with captions down to 13 px. Like the Options
# window, nothing changes until Apply, and what was not applied is dropped
# when the window is next opened.
#
# It holds no chat state: it reads the chat window it is opened on, and
# Apply hands what it shows to whoever listens (the HUD passes it to
# ChatWindowManager, which changes the window and saves the layout). The HUD
# owns it, so it stacks, raises and closes on Escape as every window does.

signal applied(window_id: int, settings: Dictionary)

const BODY_WIDTH := 560.0
const CAPTION_WIDTH := 150.0
const SAID_APPLIED := "Applied."
const NAME_NEEDED := "The window needs a name."

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _name: LineEdit = $Frame/Body/VBox/NameRow/Name
@onready var _pages: TabPages = $Frame/Body/VBox/Pages
@onready var _groups: HBoxContainer = $Frame/Body/VBox/Pages/Shows/Groups
@onready var _look: VBoxContainer = $Frame/Body/VBox/Pages/Look
@onready var _all_btn: Button = $Frame/Body/VBox/Pages/Shows/AllRow/AllBtn
@onready var _none_btn: Button = $Frame/Body/VBox/Pages/Shows/AllRow/NoneBtn
@onready var _said: Label = $Frame/Body/VBox/Buttons/Said
@onready var _apply_btn: Button = $Frame/Body/VBox/Buttons/ApplyBtn

var _window_id := 0
# The chat window's name when the settings opened, and what the name field
# showed for it (a name from an older layout can be longer than the field
# takes): a field left alone renames nothing.
var _opened_name := ""
var _shown_name := ""
var _ticks := {}            # filter key -> CheckBox
var _window_alpha: HSlider
var _text_alpha: HSlider
var _text_size: SpinBox
var _channel: OptionButton

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	_all_btn.pressed.connect(_tick_all.bind(true))
	_none_btn.pressed.connect(_tick_all.bind(false))
	_apply_btn.pressed.connect(_on_apply)
	_name.text_submitted.connect(func(_text: String) -> void: _on_apply())
	_name.text_changed.connect(func(_text: String) -> void: _on_changed())
	_build_look()
	for control: Range in [_window_alpha, _text_alpha, _text_size]:
		control.value_changed.connect(func(_value: float) -> void: _on_changed())
	_channel.item_selected.connect(func(_index: int) -> void: _on_changed())
	fit_content(_frame)
	centre_when_first_shown()

# The kinds of line a window can show, as columns of ticks:
# [[column name, [[filter key, its words], ...]], ...].
func set_filter_groups(groups: Array) -> void:
	for child in _groups.get_children():
		child.queue_free()
	_ticks.clear()
	for group: Array in groups:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_groups.add_child(column)
		var head := Label.new()
		head.text = String(group[0])
		head.theme_type_variation = &"TitleLabel"
		column.add_child(head)
		for entry: Array in group[1]:
			var tick := SettingsRows.checkbox(column, String(entry[1]))
			tick.toggled.connect(func(_on: bool) -> void: _on_changed())
			_ticks[String(entry[0])] = tick

func _build_look() -> void:
	_window_alpha = SettingsRows.slider(_look, "Window", 0.0, 100.0, 1.0, SettingsRows.percent_of_hundred, CAPTION_WIDTH)[0]
	_text_alpha = SettingsRows.slider(_look, "Text", float(ChatWindow.FONT_ALPHA_MIN), 100.0, 1.0, SettingsRows.percent_of_hundred, CAPTION_WIDTH)[0]
	var size_row := SettingsRows.row(_look, "Text size", CAPTION_WIDTH)
	_text_size = SpinBox.new()
	_text_size.min_value = ChatWindow.FONT_SIZE_MIN
	_text_size.max_value = ChatWindow.FONT_SIZE_MAX
	_text_size.step = 1
	size_row.add_child(_text_size)
	var channels := PackedStringArray()
	for key: String in ChatWindow.CHANNEL_KEYS:
		channels.append(String(ChatWindow.CHANNEL_LABELS.get(key, key)))
	_channel = SettingsRows.choice(_look, "Line starts on", channels, CAPTION_WIDTH)

# Opens on a chat window, showing what is in force on it.
func open_for(window: ChatWindow) -> void:
	_window_id = window.window_id
	_opened_name = window.window_name
	_name.text = window.window_name
	_shown_name = _name.text
	for key: String in _ticks:
		(_ticks[key] as CheckBox).button_pressed = bool(window.filters.get(key, true))
	_window_alpha.value = window.bg_alpha
	_text_alpha.value = window.font_alpha
	_text_size.value = window.font_size
	var at := ChatWindow.CHANNEL_KEYS.find(window.default_channel)
	_channel.selected = at if at >= 0 else 0
	_said.text = ""
	visible = true
	raise_to_front()

func _tick_all(on: bool) -> void:
	for tick: CheckBox in _ticks.values():
		tick.button_pressed = on

# Something was changed since the last Apply: "Applied." no longer holds.
func _on_changed() -> void:
	_said.text = ""

func _on_apply() -> void:
	# A number typed into the size box is taken only when its field is left
	# or Enter is pressed, and Apply takes no focus: take it now. Only while
	# it is being typed: the box's text trails a value set any other way by
	# a frame, and taking it then would put the old number back.
	if _text_size.get_line_edit().is_editing():
		_text_size.apply()
	var new_name := _opened_name if _name.text == _shown_name else _name.text.strip_edges()
	if new_name == "":
		_said.text = NAME_NEEDED
		return
	var filters := {}
	for key: String in _ticks:
		filters[key] = (_ticks[key] as CheckBox).button_pressed
	var at := _channel.selected
	applied.emit(_window_id, {
		"name": new_name,
		"filters": filters,
		"bg_alpha": int(_window_alpha.value),
		"font_alpha": int(_text_alpha.value),
		"font_size": int(_text_size.value),
		"default_channel": ChatWindow.CHANNEL_KEYS[at] if at >= 0 and at < ChatWindow.CHANNEL_KEYS.size() else "",
	})
	_opened_name = new_name
	_shown_name = _name.text
	_said.text = SAID_APPLIED

# The chat window these settings were opened on has gone: so do they.
func close_if_for(window_id: int) -> void:
	if visible and window_id == _window_id:
		visible = false

# What the window shows (the probes read these).
func shown_window_id() -> int:
	return _window_id if visible else 0

func shown_name() -> String:
	return _name.text

func name_field() -> LineEdit:
	return _name

func tick(key: String) -> CheckBox:
	return _ticks.get(key)

func look_controls() -> Dictionary:
	return {"window": _window_alpha, "text": _text_alpha, "size": _text_size, "channel": _channel}

func shown_pages() -> PackedStringArray:
	var names := PackedStringArray()
	for page in _pages.get_children():
		names.append(String(page.name))
	return names

# Shows a page by its place, as a click on its tab does.
func show_page(index: int) -> void:
	_pages.current = index

func shown_said() -> String:
	return _said.text

func press_apply() -> void:
	_on_apply()
