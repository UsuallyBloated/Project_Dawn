class_name UIRow
extends PanelContainer
# One row of a list: a picture in a small frame, a name, and a word or number
# at the right (a price, a mana cost, a count). The merchant's stock, a
# corpse's loot, the spell book and the quest journal are all lists of these,
# so every list in the game has the same row, stripe, hover and lit state,
# all from the kit. UIRowList builds and owns rows; a window can also make
# one by itself.

signal pressed(button: MouseButton)

# Tall enough for a name with a second line under it, so a row is the same
# height with or without one and a list set to show eight rows shows eight.
const HEIGHT := 46.0
# A row that is only read (a stat and its value, a skill and its score).
const READING_HEIGHT := 30.0
const BAR_SIZE := Vector2(96.0, 15.0)
const PICTURE := 34.0
# Between the name and the line under it (the two overlap their empty edges).
const TWO_LINE_GAP := -2
const PLAIN := &"RowPlain"
const STRIPE := &"RowStripe"
const HOVER := &"RowHover"
const SELECTED := &"RowSelected"
const DIMMED_ALPHA := 0.45

var _frame: Panel
var _icon: TextureRect
var _text: Label
var _note: Label
var _right: Label
var _mid: Label
var _bar: ProgressBar
var _striped := false
var _selected := false
var _hovered := false

func _init() -> void:
	custom_minimum_size = Vector2(0.0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = PLAIN
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	# The picture, in the kit's small slot frame. A row with no picture has
	# no frame either, and its name starts at the row's edge.
	_frame = Panel.new()
	_frame.theme_type_variation = &"RowPicture"
	_frame.custom_minimum_size = Vector2(PICTURE, PICTURE)
	_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.visible = false
	row.add_child(_frame)
	_icon = TextureRect.new()
	_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 3.0; _icon.offset_top = 3.0
	_icon.offset_right = -3.0; _icon.offset_bottom = -3.0
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_icon)

	# The name, and under it an optional second line in the dim colour.
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", TWO_LINE_GAP)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	_text = Label.new()
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(_text)
	_note = Label.new()
	_note.theme_type_variation = &"DimLabel"
	_note.add_theme_font_size_override("font_size", 14)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	words.add_child(_note)

	# A bar between the name and the word at the right (how far a skill has
	# come toward its cap); not there until set_bar.
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = BAR_SIZE
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	UITheme.style_bar(_bar, UITheme.C_BAR_XP, false)
	row.add_child(_bar)

	# A quieter word left of the one at the right (a creature's level beside
	# how far off it is); not there until set_mid.
	_mid = Label.new()
	_mid.theme_type_variation = &"DimLabel"
	_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mid.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid.visible = false
	row.add_child(_mid)

	_right = Label.new()
	_right.theme_type_variation = &"CoinsLabel"
	_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.visible = false
	row.add_child(_right)

# What the row says: its picture (null for none), its name, the word at its
# right ("" for none) and a second line under the name ("" for none).
func show_row(picture: Texture2D, text: String, right_text: String = "", note: String = "") -> void:
	_icon.texture = picture
	_frame.visible = picture != null
	_text.text = text
	_right.text = right_text
	_right.visible = right_text != ""
	_note.text = note
	_note.visible = note != ""

# What the row shows, as text (the probes read these).
func shown_text() -> String:
	return _text.text

func shown_right() -> String:
	return _right.text

func shown_note() -> String:
	return _note.text

# The quieter word left of the one at the right ("" takes it away), kept at
# least `width` wide so a column of them lines up.
func set_mid(text: String, width: float = 0.0) -> void:
	_mid.text = text
	_mid.visible = text != ""
	_mid.custom_minimum_size.x = width

func shown_mid() -> String:
	return _mid.text

func has_picture() -> bool:
	return _icon.texture != null

# A row that is only read: shorter, and a press on it falls through to the
# window (which drags by it). It still lights under the mouse, which helps the
# eye across to its value.
func set_reading() -> void:
	custom_minimum_size.y = READING_HEIGHT
	mouse_filter = Control.MOUSE_FILTER_PASS

# The bar's fill, 0 to 1; a negative ratio takes the bar away.
func set_bar(ratio: float) -> void:
	_bar.visible = ratio >= 0.0
	_bar.value = clampf(ratio, 0.0, 1.0)

func shown_bar() -> float:
	return _bar.value if _bar.visible else -1.0

# The word at the right in a colour of its own (a faction's regard);
# Color.TRANSPARENT puts the theme's back.
func set_right_color(color: Color) -> void:
	if color == Color.TRANSPARENT:
		_right.remove_theme_color_override("font_color")
	else:
		_right.add_theme_color_override("font_color", color)

# The least width the word at the right takes, so a column of rows lines up
# whatever each one's word is.
func set_right_width(width: float) -> void:
	_right.custom_minimum_size.x = width

# Every other row of a list carries the kit's stripe.
func set_striped(striped: bool) -> void:
	_striped = striped
	_restyle()

func set_selected(selected: bool) -> void:
	_selected = selected
	_restyle()

func is_selected() -> bool:
	return _selected

# A row that cannot be used now (too dear, too high a level): drawn faint.
func set_dimmed(dimmed: bool) -> void:
	var alpha := DIMMED_ALPHA if dimmed else 1.0
	_frame.modulate.a = alpha
	_text.modulate.a = alpha
	_note.modulate.a = alpha
	_mid.modulate.a = alpha
	_right.modulate.a = alpha

# The name in a colour of its own (a quest ready to hand in, an item's
# rarity); Color.TRANSPARENT puts the theme's back.
func set_text_color(color: Color) -> void:
	if color == Color.TRANSPARENT:
		_text.remove_theme_color_override("font_color")
	else:
		_text.add_theme_color_override("font_color", color)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		pressed.emit(event.button_index)

func _set_hovered(hovered: bool) -> void:
	_hovered = hovered
	_restyle()

func _restyle() -> void:
	if _selected:
		theme_type_variation = SELECTED
	elif _hovered:
		theme_type_variation = HOVER
	else:
		theme_type_variation = STRIPE if _striped else PLAIN
