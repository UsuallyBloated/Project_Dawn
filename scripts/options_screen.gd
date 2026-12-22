extends DraggablePanel

# The Options window: four pages (Graphics, Audio, Interface, Keybinds) over
# Report a Bug, Quit Game and Apply. Graphics, Audio and Interface take
# effect, and are saved, when Apply is pressed; a page shows what is in force
# each time the window opens, so a change never applied is not kept. A key is
# bound the moment it is pressed, and saved then.
#
# The frame is scenes/options_screen.tscn; this script fills the pages.

const BUG_REPORT_URL := "https://discord.gg/xpAv5Ra4aT"

const _AUDIO_CHANNELS := [
	{id = "master", label = "Master Volume"},
	{id = "music",  label = "Music Volume"},
	{id = "sfx",    label = "SFX Volume"},
	{id = "ui",     label = "UI Volume"},
]

# The least width of everything under the header.
const BODY_WIDTH := 560.0
# A setting's name, at the left of its row.
const CAPTION_WIDTH := 200.0
# The number at the right of a slider ("100%").
const VALUE_WIDTH := 56.0
# How tall the Keybinds page is; its rows scroll.
const KEYBINDS_HEIGHT := 372.0
const KEY_BUTTON_SIZE := Vector2(160.0, 34.0)
const SUB_OPTION_INDENT := 30
const LISTENING := "Press a key"
const UNBOUND := "Unbound"

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _pages: TabPages = $Frame/Body/VBox/Pages
@onready var _graphics: VBoxContainer = $Frame/Body/VBox/Pages/Graphics
@onready var _audio: VBoxContainer = $Frame/Body/VBox/Pages/Audio
@onready var _interface: VBoxContainer = $Frame/Body/VBox/Pages/Interface
@onready var _keybinds_scroll: ScrollContainer = $Frame/Body/VBox/Pages/Keybinds
@onready var _keybinds: VBoxContainer = $Frame/Body/VBox/Pages/Keybinds/List
@onready var _bug_btn: Button = $Frame/Body/VBox/Buttons/BugBtn
@onready var _quit_btn: Button = $Frame/Body/VBox/Buttons/QuitBtn
@onready var _apply_btn: Button = $Frame/Body/VBox/Buttons/ApplyBtn

# Graphics controls
var _win_mode_btn: OptionButton
var _res_btn: OptionButton
var _vsync_btn: OptionButton
var _ui_scale_slider: HSlider = null
var _ui_scale_label: Label = null

# Audio controls
var _audio_rows: Dictionary = {}  # id -> {slider: HSlider, pct: Label}

# Keybind controls
var _keybind_btns: Dictionary = {}   # action_id -> Button
var _listening_action: String = ""
var _listening_btn: Button = null

# Interface controls
var _ft_master_cb: CheckBox = null
var _ft_damage_cb: CheckBox = null
var _ft_heals_cb:  CheckBox = null
var _ft_misses_cb: CheckBox = null
var _ui_color_btn: ColorPickerButton = null
var _ft_xp_cb:     CheckBox = null

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_keybinds_scroll.custom_minimum_size.y = KEYBINDS_HEIGHT
	_build_graphics_tab()
	_build_audio_tab()
	_build_interface_tab()
	_build_keybinds_tab()
	_header.close_pressed.connect(func() -> void: visible = false)
	_bug_btn.pressed.connect(_on_report_bug_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_apply_btn.pressed.connect(_on_apply)
	visibility_changed.connect(_on_visibility_changed)
	_load_from_settings()
	fit_content(_frame)
	centre_when_first_shown()

# Opened: the pages show what is in force. Closed, however it was closed: a
# key being waited for is no longer waited for.
func _on_visibility_changed() -> void:
	if visible:
		_load_from_settings()
	else:
		_cancel_listening()

func _on_quit_pressed() -> void:
	Net.leave_session()
	get_tree().quit()

func _on_report_bug_pressed() -> void:
	OS.shell_open(BUG_REPORT_URL)

# ── Graphics ─────────────────────────────────────────────────────────────────

func _build_graphics_tab() -> void:
	_win_mode_btn = _add_choice_row(_graphics, "Window Mode", ["Windowed", "Fullscreen", "Borderless"])
	var sizes := PackedStringArray()
	for r: Vector2i in GameSettings.RESOLUTIONS:
		sizes.append("%d x %d" % [r.x, r.y])
	_res_btn = _add_choice_row(_graphics, "Resolution", sizes)
	_vsync_btn = _add_choice_row(_graphics, "VSync", ["Disabled", "Enabled", "Adaptive"])
	var scale_row := _add_slider_row(_graphics, "UI Scale", 0.75, 1.50, 0.05)
	_ui_scale_slider = scale_row[0]
	_ui_scale_label = scale_row[1]

# ── Audio ────────────────────────────────────────────────────────────────────

func _build_audio_tab() -> void:
	for ch: Dictionary in _AUDIO_CHANNELS:
		var row_data := _add_slider_row(_audio, ch.label, 0.0, 1.0, 0.01)
		_audio_rows[ch.id] = {slider = row_data[0], pct = row_data[1]}

# ── Interface ────────────────────────────────────────────────────────────────

func _build_interface_tab() -> void:
	_ft_master_cb = _add_checkbox(_interface, "Floating Combat Text")

	# What the floating text shows, each its own tick, set in under the
	# master tick and greyed while it is off.
	var sub_margin := MarginContainer.new()
	sub_margin.add_theme_constant_override("margin_left", SUB_OPTION_INDENT)
	sub_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.add_child(sub_margin)
	var sub_vbox := VBoxContainer.new()
	sub_vbox.add_theme_constant_override("separation", 6)
	sub_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_margin.add_child(sub_vbox)
	_ft_damage_cb = _add_checkbox(sub_vbox, "Damage Numbers")
	_ft_heals_cb  = _add_checkbox(sub_vbox, "Heals")
	_ft_misses_cb = _add_checkbox(sub_vbox, "Misses")
	_ft_xp_cb     = _add_checkbox(sub_vbox, "XP Gains")
	var sub_cbs := [_ft_damage_cb, _ft_heals_cb, _ft_misses_cb, _ft_xp_cb]
	_ft_master_cb.toggled.connect(func(on: bool) -> void:
		for cb: CheckBox in sub_cbs:
			cb.disabled = not on)

	_interface.add_child(HSeparator.new())

	# The UI colour: Rime Iron recoloured to any hue (GameSettings.ui_color),
	# picked on a colour wheel; Reset brings back the painted blue.
	var color_row := _make_row(_interface, "UI Colour")
	_ui_color_btn = ColorPickerButton.new()
	_ui_color_btn.edit_alpha = false
	_ui_color_btn.custom_minimum_size = Vector2(140.0, 34.0)
	_ui_color_btn.focus_mode = Control.FOCUS_NONE
	var picker := _ui_color_btn.get_picker()
	picker.picker_shape = ColorPicker.SHAPE_HSV_WHEEL
	picker.presets_visible = false
	picker.sampler_visible = false
	color_row.add_child(_ui_color_btn)
	var reset := Button.new()
	reset.text = "Reset"
	reset.theme_type_variation = &"SmallButton"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void: _ui_color_btn.color = RimeTheme.base_color(RimeTheme.load_kit()))
	color_row.add_child(reset)

# ── Keybinds ─────────────────────────────────────────────────────────────────

func _build_keybinds_tab() -> void:
	var current_category := ""
	for action: Dictionary in GameSettings.REBINDABLE_ACTIONS:
		if action.category != current_category:
			current_category = action.category
			_add_keybind_header(current_category)
		_add_keybind_row(action)

	_keybinds.add_child(HSeparator.new())
	var reset_btn := Button.new()
	reset_btn.text = "Reset to Defaults"
	reset_btn.theme_type_variation = &"SmallButton"
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_btn.pressed.connect(_on_keybinds_reset)
	_keybinds.add_child(reset_btn)

func _add_keybind_header(category: String) -> void:
	var lbl := Label.new()
	lbl.text = category
	lbl.theme_type_variation = &"TitleLabel"
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_keybinds.add_child(lbl)
	_keybinds.add_child(HSeparator.new())

# One action: its name, and a button showing its key. A press on the button
# waits for the next key (the button stays down while it waits); a second
# press, or Escape, stops waiting.
func _add_keybind_row(action: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var lbl := Label.new()
	lbl.text = action.label
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(lbl)

	var btn := Button.new()
	btn.theme_type_variation = &"SmallButton"
	btn.custom_minimum_size = KEY_BUTTON_SIZE
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.toggled.connect(_on_key_button_toggled.bind(action.id, btn))
	_keybind_btns[action.id] = btn
	row.add_child(btn)
	_keybinds.add_child(row)

func _on_key_button_toggled(down: bool, action_id: String, btn: Button) -> void:
	if down:
		_start_listening(action_id, btn)
	elif _listening_btn == btn:
		_cancel_listening()

# ── Waiting for a key ────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	# The window's own handling first (a press raises it, a drag moves it).
	super._input(event)
	if _listening_action.is_empty():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var keycode: int = (event as InputEventKey).keycode
	if keycode == KEY_ESCAPE:
		_cancel_listening()
	else:
		_commit_listening(keycode)
	get_viewport().set_input_as_handled()

func _start_listening(action_id: String, btn: Button) -> void:
	if not _listening_action.is_empty():
		_cancel_listening()
	_listening_action = action_id
	_listening_btn = btn
	btn.set_pressed_no_signal(true)
	btn.text = LISTENING

func _cancel_listening() -> void:
	if _listening_btn == null:
		return
	_listening_btn.text = _key_label(_listening_action)
	_listening_btn.set_pressed_no_signal(false)
	_listening_action = ""
	_listening_btn = null

func _commit_listening(keycode: int) -> void:
	# Reserved keys (Enter, Escape, the slash) are wired to chat and the
	# menu; binding an action to one would break them. The wait ends and the
	# old binding stays.
	if GameSettings.is_reserved_key(keycode):
		_cancel_listening()
		return
	GameSettings.keybinds[_listening_action] = keycode
	GameSettings.apply_keybinds()
	GameSettings.save_settings()
	_cancel_listening()

func _key_label(action_id: String) -> String:
	var key: int = GameSettings.keybinds.get(action_id, KEY_NONE)
	if key == KEY_NONE:
		return UNBOUND
	return OS.get_keycode_string(key)

func _on_keybinds_reset() -> void:
	_cancel_listening()
	for action: Dictionary in GameSettings.REBINDABLE_ACTIONS:
		GameSettings.keybinds[action.id] = action.default_key
	GameSettings.apply_keybinds()
	GameSettings.save_settings()
	for id: String in _keybind_btns:
		_keybind_btns[id].text = _key_label(id)

# ── Rows ─────────────────────────────────────────────────────────────────────

# A setting's row: its name at the left, and room for its control.
func _make_row(parent: Control, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = caption
	lbl.custom_minimum_size = Vector2(CAPTION_WIDTH, 0.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	parent.add_child(row)
	return row

# A row with a drop-down of `choices`, in order.
func _add_choice_row(parent: Control, caption: String, choices: PackedStringArray) -> OptionButton:
	var row := _make_row(parent, caption)
	var opt := OptionButton.new()
	for i in choices.size():
		opt.add_item(choices[i], i)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.focus_mode = Control.FOCUS_NONE
	row.add_child(opt)
	return opt

# A row with a slider and its value as a percent: [the slider, the label].
func _add_slider_row(parent: Control, caption: String, low: float, high: float, step: float) -> Array:
	var row := _make_row(parent, caption)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var pct := Label.new()
	pct.theme_type_variation = &"CoinsLabel"
	pct.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void: pct.text = _percent(v))
	row.add_child(slider)
	row.add_child(pct)
	return [slider, pct]

func _add_checkbox(parent: Control, caption: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = caption
	cb.focus_mode = Control.FOCUS_NONE
	# As wide as its words: a click beside them is not a click on the tick.
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(cb)
	return cb

# A share as a whole percent (0.85 is "85%", never "84%" for a rounding).
static func _percent(share: float) -> String:
	return "%d%%" % int(round(share * 100.0))

# ── Load / Apply ─────────────────────────────────────────────────────────────

func _load_from_settings() -> void:
	_win_mode_btn.selected = GameSettings.window_mode
	_res_btn.selected = max(0, GameSettings.resolution_index)
	_vsync_btn.selected = GameSettings.vsync_mode
	_ui_scale_slider.value = GameSettings.ui_scale
	_ui_scale_label.text = _percent(GameSettings.ui_scale)
	for ch: Dictionary in _AUDIO_CHANNELS:
		var volume: float = GameSettings.get(ch.id + "_volume")
		_audio_rows[ch.id].slider.value = volume
		_audio_rows[ch.id].pct.text = _percent(volume)
	_ft_master_cb.button_pressed = GameSettings.floating_text_enabled
	_ft_damage_cb.button_pressed = GameSettings.floating_text_damage
	_ft_heals_cb.button_pressed  = GameSettings.floating_text_heals
	_ft_misses_cb.button_pressed = GameSettings.floating_text_misses
	_ft_xp_cb.button_pressed     = GameSettings.floating_text_xp
	var base := RimeTheme.base_color(RimeTheme.load_kit())
	_ui_color_btn.color = base if GameSettings.ui_color == "" else Color.from_string(GameSettings.ui_color, base)
	for cb: CheckBox in [_ft_damage_cb, _ft_heals_cb, _ft_misses_cb, _ft_xp_cb]:
		cb.disabled = not GameSettings.floating_text_enabled
	for id: String in _keybind_btns:
		_keybind_btns[id].text = _key_label(id)

func _on_apply() -> void:
	_cancel_listening()
	GameSettings.window_mode      = _win_mode_btn.selected
	GameSettings.resolution_index = _res_btn.selected
	GameSettings.vsync_mode       = _vsync_btn.selected
	GameSettings.ui_scale         = _ui_scale_slider.value
	for ch: Dictionary in _AUDIO_CHANNELS:
		GameSettings.set(ch.id + "_volume", _audio_rows[ch.id].slider.value)
	GameSettings.floating_text_enabled = _ft_master_cb.button_pressed
	GameSettings.floating_text_damage  = _ft_damage_cb.button_pressed
	GameSettings.floating_text_heals   = _ft_heals_cb.button_pressed
	GameSettings.floating_text_misses  = _ft_misses_cb.button_pressed
	GameSettings.floating_text_xp      = _ft_xp_cb.button_pressed
	var base := RimeTheme.base_color(RimeTheme.load_kit())
	GameSettings.ui_color = "" if _ui_color_btn.color.is_equal_approx(base) else "#" + _ui_color_btn.color.to_html(false)
	GameSettings.apply_all()
	GameSettings.save_settings()

# ── What the window says (the probes read these) ─────────────────────────────

func shown_pages() -> PackedStringArray:
	var names := PackedStringArray()
	for page in [_graphics, _audio, _interface, _keybinds_scroll]:
		names.append(String(page.name))
	return names

# Shows a page by its place, as a click on its tab does.
func show_page(index: int) -> void:
	_pages.current = index

func shown_page() -> String:
	var page := _pages.current_page()
	return String(page.name) if page != null else ""

func key_text(action_id: String) -> String:
	var btn: Button = _keybind_btns.get(action_id)
	return btn.text if btn != null else ""

func key_button(action_id: String) -> Button:
	return _keybind_btns.get(action_id)

func is_listening() -> bool:
	return not _listening_action.is_empty()

func shown_ui_scale() -> String:
	return _ui_scale_label.text

func ui_scale_slider() -> HSlider:
	return _ui_scale_slider

func press_apply() -> void:
	_on_apply()
