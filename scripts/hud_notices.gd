class_name HudNotices
extends VBoxContainer
# The lines that say what state the player is in, stacked above the hotbar:
# flying, over-laden, resting, making camp. Each is a small plate with its
# mark and its words, shown only while it is true. None takes a click, so the
# world behind them stays clickable. One home for all of them: they used to
# be four labels placed by hand, one of them at the top of the screen over
# the target frame and one under the player frame where the hunger plate now
# stands. tools/check_window_fit.gd holds the stack clear of the other pieces.
#
# The HUD tells the stack what is true (show_notice, hide_notice); the stack
# holds no state of its own beyond what it is showing.

# The notices, top to bottom. The one nearest the hotbar is the countdown
# that ends the session.
const FLIGHT := &"flight"
const WEIGHT := &"weight"
const POSTURE := &"posture"
const CAMP := &"camp"
const ORDER: Array[StringName] = [FLIGHT, WEIGHT, POSTURE, CAMP]
const PLATE := &"NoticePlate"
const MARK_SIZE := 20.0
const TEXT_SIZE := 15
const MARK_GAP := 8

# One plate per notice, by its key: [plate, mark, label].
var _plates := {}

func _ready() -> void:
	for key in ORDER:
		var plate := PanelContainer.new()
		plate.name = String(key).capitalize()
		plate.theme_type_variation = PLATE
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.visible = false
		add_child(plate)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", MARK_GAP)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(row)
		var mark := TextureRect.new()
		mark.custom_minimum_size = Vector2(MARK_SIZE, MARK_SIZE)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mark)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", TEXT_SIZE)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		_plates[key] = [plate, mark, label]

# Shows the notice `key` (one of ORDER) with a status mark (Glyphs.status's
# name) and its words. `colour` is for a line whose colour is the news (the
# yellow of a heavy load, the red of one too heavy to carry); with none the
# line is the theme's.
func show_notice(key: StringName, mark: String, text: String, colour: Variant = null) -> void:
	var parts: Array = _plates[key]
	(parts[1] as TextureRect).texture = Glyphs.status(mark)
	var label := parts[2] as Label
	label.text = text
	if colour is Color:
		label.add_theme_color_override("font_color", colour)
	else:
		label.remove_theme_color_override("font_color")
	(parts[0] as Control).visible = true

func hide_notice(key: StringName) -> void:
	(_plates[key][0] as Control).visible = false

# What a notice says, or "" while it is not showing (the probes read this).
func shown(key: StringName) -> String:
	var parts: Array = _plates[key]
	return (parts[2] as Label).text if (parts[0] as Control).visible else ""

# The notice's mark, by its picture's file name (the probes read this).
func shown_mark(key: StringName) -> String:
	var texture := (_plates[key][1] as TextureRect).texture
	return texture.resource_path.get_file().get_basename() if texture != null else ""

# The keys showing now, top to bottom.
func showing() -> Array:
	var keys: Array = []
	for key in ORDER:
		if (_plates[key][0] as Control).visible:
			keys.append(key)
	return keys
