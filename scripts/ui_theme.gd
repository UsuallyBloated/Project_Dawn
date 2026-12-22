class_name UITheme

# The colours the runtime code paints with (bars, states, rarities, the
# character creation screen), all from Rime Iron, the one UI (chosen by the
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
static var _DEFAULTS: Dictionary = _runtime_colors(_KIT["palette"])

# Brass, three weights, and the body text
static var C_BORDER       : Color = _DEFAULTS["C_BORDER"]  # dim brass: hairlines, slot cells, sections
static var C_GOLDEN_BORDER : Color = _DEFAULTS["C_GOLDEN_BORDER"]  # brass: the band round a window, a lit button
static var C_TITLE        : Color = _DEFAULTS["C_TITLE"]  # bright brass: titles
static var C_TEXT         : Color = _DEFAULTS["C_TEXT"]  # candle amber

# Wood, three depths
static var C_WINDOW_BG  : Color = _DEFAULTS["C_WINDOW_BG"]  # a window's field, deep walnut
static var C_SCREEN_BG  : Color = _DEFAULTS["C_SCREEN_BG"]         # character creation full-screen
static var C_PANEL_BG   : Color = _DEFAULTS["C_PANEL_BG"]         # raised section panels

# Slot cells (inventory grid, equipment frames): oiled dark wood
static var C_SLOT_BG : Color = _DEFAULTS["C_SLOT_BG"]

# Tooltip / overlay
static var C_TOOLTIP : Color = _DEFAULTS["C_TOOLTIP"]

# Buttons (brass plates) and the selected state
static var C_SELECTED  : Color = _DEFAULTS["C_SELECTED"]
static var C_BTN_NORM  : Color = _DEFAULTS["C_BTN_NORM"]
static var C_BTN_HOVER : Color = _DEFAULTS["C_BTN_HOVER"]

# Character creation: locked (unavailable) race/class buttons
static var C_BTN_LOCKED_BG     : Color = _DEFAULTS["C_BTN_LOCKED_BG"]
static var C_BTN_LOCKED_BORDER : Color = _DEFAULTS["C_BTN_LOCKED_BORDER"]
static var C_BTN_LOCKED_TEXT   : Color = _DEFAULTS["C_BTN_LOCKED_TEXT"]

# Character creation: "Begin Adventure" confirm button states
static var C_CONFIRM_BG          : Color = _DEFAULTS["C_CONFIRM_BG"]
static var C_CONFIRM_BG_HOVER    : Color = _DEFAULTS["C_CONFIRM_BG_HOVER"]
static var C_CONFIRM_BG_DISABLED : Color = _DEFAULTS["C_CONFIRM_BG_DISABLED"]
static var C_CONFIRM_BORDER_DISABLED : Color = _DEFAULTS["C_CONFIRM_BORDER_DISABLED"]

# Stat delta colours
const C_POSITIVE := Color(0.40, 0.90, 0.40)
const C_NEGATIVE := Color(0.90, 0.35, 0.35)
static var C_NEUTRAL: Color = _DEFAULTS["C_NEUTRAL"]

# Currency & encumbrance
static var C_COINS: Color = _DEFAULTS["C_COINS"]  # wallet text (vendor + inventory windows)
const C_ENCUMBERED := Color(0.95, 0.85, 0.30)  # weight over capacity — movement slowed
const C_OVERLOADED := Color(0.95, 0.30, 0.25)  # weight ≥ 2× capacity — stamina regen stopped

# Resource bars, the kit's fill colours
static var C_BAR_HP      : Color = Color(String(_KIT["bar_colors"]["hp"]))
static var C_BAR_STAMINA : Color = Color(String(_KIT["bar_colors"]["stamina"]))
static var C_BAR_MANA    : Color = Color(String(_KIT["bar_colors"]["mana"]))
static var C_BAR_XP      : Color = Color(String(_KIT["bar_colors"]["xp"]))
static var C_BAR_BG      : Color = Color(String(_KIT["palette"]["well"]), 0.9)

# The code's colour names from the kit's palette roles: the field and the
# rails of a window, the button plate, the text weights; the in-between states
# are mixes of those.
static func _runtime_colors(p: Dictionary) -> Dictionary:
	var c := func(role: String) -> Color: return Color(String(p[role]))
	var window: Color = c.call("panel")
	return {
		"C_BORDER": c.call("rail"),
		"C_GOLDEN_BORDER": c.call("steel"),
		"C_TITLE": c.call("title"),
		"C_TEXT": c.call("body_text"),
		"C_WINDOW_BG": window,
		"C_SCREEN_BG": c.call("well"),
		"C_PANEL_BG": c.call("header"),
		"C_SLOT_BG": c.call("well"),
		"C_TOOLTIP": Color(window, 0.97),
		"C_SELECTED": c.call("selection"),
		"C_BTN_NORM": c.call("button"),
		"C_BTN_HOVER": (c.call("button") as Color).lerp(c.call("accent"), 0.2),
		"C_BTN_LOCKED_BG": (c.call("button") as Color).lerp(window, 0.6),
		"C_BTN_LOCKED_BORDER": (c.call("rail") as Color).lerp(window, 0.5),
		"C_BTN_LOCKED_TEXT": c.call("disabled_text"),
		"C_CONFIRM_BG": (c.call("button") as Color).lerp(c.call("accent"), 0.25),
		"C_CONFIRM_BG_HOVER": (c.call("button") as Color).lerp(c.call("accent"), 0.4),
		"C_CONFIRM_BG_DISABLED": (c.call("button") as Color).lerp(window, 0.6),
		"C_CONFIRM_BORDER_DISABLED": (c.call("rail") as Color).lerp(window, 0.5),
		"C_NEUTRAL": c.call("dim_text"),
		"C_COINS": c.call("accent"),
	}

static func style_bar(bar: ProgressBar, color: Color, with_label: bool = true) -> Label:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = C_BAR_BG
	bg.set_corner_radius_all(4)
	bg.border_color = Color(C_BORDER.r, C_BORDER.g, C_BORDER.b, 0.85)
	bg.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", bg)
	if not with_label:
		return null
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.90))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.80))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(lbl)
	return lbl

# A standard button: the theme's brass plate, at the standard size.
static func make_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(96.0, 34.0)
	return btn

static func make_stylebox(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = C_GOLDEN_BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	return s

static func set_all_margins(node: MarginContainer, px: int) -> void:
	node.add_theme_constant_override("margin_top",    px)
	node.add_theme_constant_override("margin_left",   px)
	node.add_theme_constant_override("margin_right",  px)
	node.add_theme_constant_override("margin_bottom", px)
