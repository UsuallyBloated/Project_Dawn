class_name UITheme

# The colours the runtime code paints with (bars, states and the few frame
# colours drawn in code), all from Rime Iron, the one UI (chosen by the
# owner 2026-12-21; the ten flat themes and their picker were removed the same
# day). The palette and the bar colours are read from the art agent's manifest,
# data/rime_kit.json, the same file tools/author_rime_theme.gd builds the
# project theme (assets/ui/themes/rime_iron.tres) from, so the two cannot
# disagree. Every Control takes that theme with no override: a Label is the
# body colour, a window names a variation (WindowPanel, SectionPanel, SlotCell,
# Tooltip, SpeechPanel, BarStrip, ChatPanel, TitleLabel, CoinsLabel, DimLabel,
# SmallButton, ChatEntry).

const KIT_PATH := "res://data/rime_kit.json"
static var _KIT: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KIT_PATH))
# The kit in force: the shipped one, or the player's colour of it (apply_kit).
static var _DEFAULTS: Dictionary = _runtime_colors(_KIT["palette"])

# The names below are older than Rime Iron (they were named for brass and
# wood); each now reads the kit's palette role given in _runtime_colors.

# The band round a window, the title and the body text
static var C_GOLDEN_BORDER : Color = _DEFAULTS["C_GOLDEN_BORDER"]  # steel: the band round a window, a lit button
static var C_TITLE        : Color = _DEFAULTS["C_TITLE"]  # titles
static var C_TEXT         : Color = _DEFAULTS["C_TEXT"]  # body text

# A window's field
static var C_WINDOW_BG  : Color = _DEFAULTS["C_WINDOW_BG"]

# Stat delta colours
const C_POSITIVE := Color(0.40, 0.90, 0.40)
const C_NEGATIVE := Color(0.90, 0.35, 0.35)
static var C_NEUTRAL: Color = _DEFAULTS["C_NEUTRAL"]

# Encumbrance
const C_ENCUMBERED := Color(0.95, 0.85, 0.30)  # weight over capacity — movement slowed
const C_OVERLOADED := Color(0.95, 0.30, 0.25)  # weight ≥ 2× capacity — stamina regen stopped

# Resource bars, the kit's fill colours
static var C_BAR_HP      : Color = Color(String(_KIT["bar_colors"]["hp"]))
static var C_BAR_STAMINA : Color = Color(String(_KIT["bar_colors"]["stamina"]))
static var C_BAR_MANA    : Color = Color(String(_KIT["bar_colors"]["mana"]))
static var C_BAR_XP      : Color = Color(String(_KIT["bar_colors"]["xp"]))
static var C_BAR_CAST    : Color = Color(String(_KIT["bar_colors"]["cast"]))
static var C_BAR_BREATH  : Color = Color(String(_KIT["bar_colors"]["breath"]))

# Take the colours of `kit` (RimeTheme.tinted's, when the player picks a UI
# colour): the code's colour names, the bars and the pieces style_bar draws.
# Pieces already built keep their colours until they are next built.
static func apply_kit(kit: Dictionary) -> void:
	_KIT = kit
	var colors := _runtime_colors(kit["palette"])
	for key: String in colors:
		set_static_colour(key, colors[key])


static func set_static_colour(key: String, value: Color) -> void:
	match key:
		"C_GOLDEN_BORDER": C_GOLDEN_BORDER = value
		"C_TITLE": C_TITLE = value
		"C_TEXT": C_TEXT = value
		"C_WINDOW_BG": C_WINDOW_BG = value
		"C_NEUTRAL": C_NEUTRAL = value


# A kit piece's picture in the colour in force (a TextureRect showing a rune,
# say, so it follows the player's UI colour like the theme does).
static func kit_texture(piece: String) -> Texture2D:
	return RimeTheme.texture(_KIT, piece)


# The palette in force, by role (the fade and other drawn pieces read it).
static func palette_colour(role: String) -> Color:
	return Color(String(_KIT["palette"][role]))


# The code's colour names from the kit's palette roles: a window's field and
# band, and the text weights.
static func _runtime_colors(p: Dictionary) -> Dictionary:
	var c := func(role: String) -> Color: return Color(String(p[role]))
	var window: Color = c.call("panel")
	return {
		"C_GOLDEN_BORDER": c.call("steel"),
		"C_TITLE": c.call("title"),
		"C_TEXT": c.call("body_text"),
		"C_WINDOW_BG": window,
		"C_NEUTRAL": c.call("dim_text"),
	}

# A bar in the kit's look: the painted track, and inside it the painted fill
# whose colour is `color` (the kit has one fill for each of HP, mana, stamina,
# XP, cast and breath; any other colour tints the cast fill). The fill is drawn
# inside the track's content margins by negative expand margins, since a
# ProgressBar draws its fill over the whole height.
static func style_bar(bar: ProgressBar, color: Color, with_label: bool = true) -> Label:
	var bg := RimeTheme.kit_box(_KIT, "bar_empty")
	bar.add_theme_stylebox_override("background", bg)
	var fill := RimeTheme.kit_box(_KIT, _fill_piece(color))
	if _fill_piece(color) == "cast_fill" and not color.is_equal_approx(Color(String(_KIT["bar_colors"]["cast"]))):
		fill.modulate_color = Color(color.r * 1.6, color.g * 1.6, color.b * 1.6)
	fill.expand_margin_left = -bg.content_margin_left
	fill.expand_margin_top = -bg.content_margin_top
	fill.expand_margin_right = -bg.content_margin_right
	fill.expand_margin_bottom = -bg.content_margin_bottom
	bar.add_theme_stylebox_override("fill", fill)
	if not with_label:
		return null
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", int(_KIT["font"]["sizes"]["small"]))
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.90))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.80))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(lbl)
	return lbl

# A slim bar (a group member's): the kit's thin track, 13 px tall, with the
# fill of that colour drawn inside it. Hit points take the kit's own slim
# fill; the other colours' fills are drawn at the track's inner height.
const SLIM_BAR_HEIGHT := 13.0

static func style_slim_bar(bar: ProgressBar, color: Color) -> void:
	var bg := RimeTheme.kit_box(_KIT, "group_empty")
	bar.custom_minimum_size.y = SLIM_BAR_HEIGHT
	bar.add_theme_stylebox_override("background", bg)
	var piece := "group_fill" if color.is_equal_approx(C_BAR_HP) else _fill_piece(color)
	var fill := RimeTheme.kit_box(_KIT, piece)
	fill.expand_margin_left = -bg.content_margin_left
	fill.expand_margin_top = -bg.content_margin_top
	fill.expand_margin_right = -bg.content_margin_right
	fill.expand_margin_bottom = -bg.content_margin_bottom
	bar.add_theme_stylebox_override("fill", fill)

# The kit's fill piece for a bar colour: the one whose colour it is.
static func _fill_piece(color: Color) -> String:
	for key in ["hp", "mana", "stamina", "xp", "cast", "breath"]:
		if color.is_equal_approx(Color(String(_KIT["bar_colors"][key]))):
			return key + "_fill"
	return "cast_fill"

# A small button that wears a mark in place of words (a pet command, a tool):
# the kit's small plate with the mark drawn at GLYPH_BUTTON_MARK in its
# middle, whatever the plate's own margins, and the words as its tooltip.
const GLYPH_BUTTON_SIZE := Vector2(38.0, 34.0)
const GLYPH_BUTTON_MARK := 22.0

static func make_glyph_button(mark: Texture2D, tip: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"SmallButton"
	button.custom_minimum_size = GLYPH_BUTTON_SIZE
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	var picture := TextureRect.new()
	picture.texture = mark
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_preset(Control.PRESET_CENTER)
	picture.offset_left = -GLYPH_BUTTON_MARK * 0.5
	picture.offset_top = -GLYPH_BUTTON_MARK * 0.5
	picture.offset_right = GLYPH_BUTTON_MARK * 0.5
	picture.offset_bottom = GLYPH_BUTTON_MARK * 0.5
	button.add_child(picture)
	return button
