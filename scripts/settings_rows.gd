class_name SettingsRows
# The rows a settings page is made of, for every window that has one (the
# Options window, a chat window's settings): a setting's name at the left
# and its control at the right, so every page lines up the same way.
#   row()       the name, and room for a control
#   choice()    a drop-down
#   slider()    a slider with its value beside it
#   checkbox()  a tick as wide as its words

# The column the names sit in, and the column a slider's value sits in.
const CAPTION_WIDTH := 200.0
const VALUE_WIDTH := 56.0
const GAP := 12

# A setting's row: its name at the left, and room for its control.
static func row(parent: Control, caption: String, caption_width: float = CAPTION_WIDTH) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", GAP)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = caption
	lbl.custom_minimum_size = Vector2(caption_width, 0.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(lbl)
	parent.add_child(made)
	return made

# A row with a drop-down of `choices`, in order.
static func choice(parent: Control, caption: String, choices: PackedStringArray,
		caption_width: float = CAPTION_WIDTH) -> OptionButton:
	var made := row(parent, caption, caption_width)
	var opt := OptionButton.new()
	for i in choices.size():
		opt.add_item(choices[i], i)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.focus_mode = Control.FOCUS_NONE
	made.add_child(opt)
	return opt

# A row with a slider and its value beside it: [the slider, the label].
# `as_text` turns the slider's value into the words shown (percent(), say).
static func slider(parent: Control, caption: String, low: float, high: float, step: float,
		as_text: Callable, caption_width: float = CAPTION_WIDTH) -> Array:
	var made := row(parent, caption, caption_width)
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.focus_mode = Control.FOCUS_NONE
	var value := Label.new()
	value.theme_type_variation = &"CoinsLabel"
	value.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.text = as_text.call(bar.value)
	bar.value_changed.connect(func(v: float) -> void: value.text = as_text.call(v))
	made.add_child(bar)
	made.add_child(value)
	return [bar, value]

# A tick as wide as its words: a click beside them is not a click on it.
static func checkbox(parent: Control, caption: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = caption
	cb.focus_mode = Control.FOCUS_NONE
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(cb)
	return cb

# A share as a whole percent (0.85 is "85%", never "84%" for a rounding).
static func percent(share: float) -> String:
	return "%d%%" % int(round(share * 100.0))

# A whole number out of a hundred as a percent (a slider that runs 0 to 100).
static func percent_of_hundred(value: float) -> String:
	return "%d%%" % int(round(value))
