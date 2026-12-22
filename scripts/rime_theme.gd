class_name RimeTheme

# Rime Iron, the game's one UI (chosen 2026-12-21), built from the art agent's
# kit: the pieces in assets/ui/rime/ and their manifest data/rime_kit.json
# (nine-slice margins, content margins, which edges tile, the palette, the
# font sizes). build() maps every Control type the game uses to its pieces,
# under the type variations the windows name. tools/author_rime_theme.gd saves
# it as the project theme (assets/ui/themes/rime_iron.tres);
# tools/check_ui_theme.gd builds it again and compares.
#
# The player's UI colour (Options, Interface) recolours the same kit: tinted()
# turns every piece that carries the UI's own colour to the chosen hue (the
# painted bars, coins and the trash can keep theirs, since their colour means
# something) and the palette's text and accent colours with it, and build()
# makes the theme from that. One theme, any colour; nothing is stored but the
# colour.

const KIT := "res://data/rime_kit.json"
const PIECES := "res://assets/ui/rime/%s"
const FONT := "res://assets/ui/fonts/Inter.woff2"
# The kit's own colour: a pick of this colour changes nothing.
const BASE_COLOR_ROLE := "button"
# Pieces whose colour means something keep it.
const KEEP_COLOUR := ["hp_fill", "mana_fill", "stamina_fill", "xp_fill", "breath_fill", "group_fill",
	"currency_platinum", "currency_gold", "currency_silver", "currency_copper", "trash", "timer_warning", "timer_good"]
# Palette roles that keep their colour (warnings, the good news).
const KEEP_ROLE := ["warning", "good"]
# How far a pick may lighten or darken the kit, so text keeps its contrast.
const VALUE_SCALE_RANGE := Vector2(0.7, 1.35)
# Air between a full-size button's end marks and its label, on top of the
# kit's own margins (which end where the marks do): a button fitted to its
# label would otherwise have the label touching them.
const BUTTON_LABEL_PAD := 10.0
# How wide the column of a number field's two arrows is (the arrows are 12).
const SPIN_ARROWS_WIDTH := 22
# Words over the world with no plate under them (the death view, a new level):
# the large line, and the dark edge that keeps both lines readable over snow
# as over night.
const BANNER_FONT_SIZE := 46
const BANNER_OUTLINE := 10
const BANNER_NOTE_OUTLINE := 6

# Recoloured pieces by name, while a tint is on; texture() prefers them.
static var _tinted: Dictionary = {}


static func load_kit() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(KIT))


static func base_color(kit: Dictionary) -> Color:
	return Color(String(kit["palette"][BASE_COLOR_ROLE]))


# The kit turned to `target`: every piece not in KEEP_COLOUR and every palette
# role not in KEEP_ROLE has its hue turned by the difference between the
# target's hue and the base colour's, its saturation and brightness scaled by
# theirs. Returns the kit with the new palette, and from then on texture()
# hands out the recoloured pieces. A target equal to the base clears the tint.
static func tinted(kit: Dictionary, target: Color) -> Dictionary:
	_tinted.clear()
	var base := base_color(kit)
	if target.is_equal_approx(base):
		return kit
	var shift := target.h - base.h
	var sat_scale := target.s / maxf(base.s, 0.01)
	var val_scale := clampf(target.v / maxf(base.v, 0.01), VALUE_SCALE_RANGE.x, VALUE_SCALE_RANGE.y)
	var out := kit.duplicate(true)
	for role: String in out["palette"]:
		if role in KEEP_ROLE:
			continue
		out["palette"][role] = "#" + _turn(Color(String(out["palette"][role])), shift, sat_scale, val_scale).to_html(false)
	for piece: String in kit["pieces"]:
		if piece in KEEP_COLOUR:
			continue
		var img := (load(PIECES % kit["pieces"][piece]["file"]) as Texture2D).get_image()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					img.set_pixel(x, y, _turn(c, shift, sat_scale, val_scale))
		_tinted[piece] = ImageTexture.create_from_image(img)
	return out


static func _turn(c: Color, shift: float, sat_scale: float, val_scale: float) -> Color:
	var t := Color.from_hsv(fposmod(c.h + shift, 1.0), clampf(c.s * sat_scale, 0.0, 1.0), clampf(c.v * val_scale, 0.0, 1.0), c.a)
	return t


static func texture(kit: Dictionary, piece: String) -> Texture2D:
	if _tinted.has(piece):
		return _tinted[piece]
	var tex := load(PIECES % kit["pieces"][piece]["file"]) as Texture2D
	if tex == null:
		push_error("RimeTheme: missing kit piece " + piece)
	return tex


# A kit piece as a nine-slice box with the manifest's margins: edges marked
# "tile" repeat (fitted to a whole number of tiles), the rest stretch.
static func kit_box(kit: Dictionary, piece: String) -> StyleBoxTexture:
	var p: Dictionary = kit["pieces"][piece]
	var b := StyleBoxTexture.new()
	b.texture = texture(kit, piece)
	var m: Array = p["nine_slice_margins"]
	b.texture_margin_left = m[0]
	b.texture_margin_top = m[1]
	b.texture_margin_right = m[2]
	b.texture_margin_bottom = m[3]
	var c: Array = p["content_margins"]
	b.content_margin_left = c[0]
	b.content_margin_top = c[1]
	b.content_margin_right = c[2]
	b.content_margin_bottom = c[3]
	var edges: Dictionary = p.get("edges", {})
	if edges.get("top", "stretch") == "tile":
		b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	if edges.get("left", "stretch") == "tile":
		b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return b


# The whole theme from a kit (the shipped one, or tinted()'s).
static func build(kit: Dictionary) -> Theme:
	var t := Theme.new()
	var font := load(FONT) as FontFile
	if font == null:
		printerr("cannot load " + FONT)
		return null
	t.default_font = font
	var sizes: Dictionary = kit["font"]["sizes"]
	t.default_font_size = int(sizes["body"])
	var text := _col(kit, "body_text")
	var title := _col(kit, "title")
	var dim := _col(kit, "dim_text")

	# Windows and panels.
	for type in ["Panel", "PanelContainer"]:
		t.set_stylebox("panel", type, kit_box(kit, "window"))
	_variation(t, "WindowPanel", "Panel", {"panel": kit_box(kit, "window")})
	_variation(t, "SectionPanel", "PanelContainer", {"panel": kit_box(kit, "inner_section")})
	_variation(t, "SpeechPanel", "PanelContainer", {"panel": kit_box(kit, "dialogue_speech")})
	_variation(t, "Tooltip", "PanelContainer", {"panel": kit_box(kit, "tooltip")})
	t.set_stylebox("panel", "TooltipPanel", kit_box(kit, "tooltip"))
	t.set_color("font_color", "TooltipLabel", text)
	_variation(t, "SlotCell", "Panel", {"panel": kit_box(kit, "slot_empty")})
	_variation(t, "SlotCellHover", "Panel", {"panel": kit_box(kit, "slot_hovered")})
	_variation(t, "SlotCellSelected", "Panel", {"panel": kit_box(kit, "slot_selected")})
	# What an empty equipment slot wears: one mark per slot, by the slot's name
	# (get_theme_icon("head", "SlotMark")), so the marks turn with the UI.
	for piece: String in kit["pieces"]:
		if kit["pieces"][piece]["kind"] == "mark":
			t.set_icon(piece.trim_prefix("mark_"), "SlotMark", texture(kit, piece))
	t.set_icon("resize_grip", "Glyph", texture(kit, "resize_grip"))
	# A list's row (UIRow): plain, striped, under the mouse, chosen; and the
	# small frame its picture sits in. All four share the chosen row's margins,
	# so a row's words never move as its state changes.
	var row_margins: Array = kit["pieces"]["row_selected"]["content_margins"]
	var plain_row := StyleBoxEmpty.new()
	_set_content_margins(plain_row, row_margins)
	_variation(t, "RowPlain", "PanelContainer", {"panel": plain_row})
	_variation(t, "RowStripe", "PanelContainer", {"panel": _set_content_margins(kit_box(kit, "row_stripe"), row_margins)})
	_variation(t, "RowHover", "PanelContainer", {"panel": _set_content_margins(kit_box(kit, "row_hover"), row_margins)})
	_variation(t, "RowSelected", "PanelContainer", {"panel": kit_box(kit, "row_selected")})
	_variation(t, "RowPicture", "Panel", {"panel": kit_box(kit, "paperdoll_slot")})
	# The sunk panel a portrait, an emblem or a set of bars sits in.
	_variation(t, "PortraitWell", "PanelContainer", {"panel": kit_box(kit, "portrait_well")})
	_variation(t, "NumberTab", "PanelContainer", {"panel": kit_box(kit, "number_tab")})
	_variation(t, "BuffFrame", "Panel", {"panel": kit_box(kit, "buff_frame")})
	_variation(t, "BarStrip", "PanelContainer", {"panel": kit_box(kit, "bar_empty")})
	# The small pieces of the HUD: a plate for a bar or a short panel (the
	# cast bar, the group), and no frame at all for a strip of icons.
	_variation(t, "HudPlate", "Panel", {"panel": kit_box(kit, "tooltip")})
	_variation(t, "BarePanel", "Panel", {"panel": StyleBoxEmpty.new()})
	# A notice over the world (the clock, "Making camp", "Encumbered"): a
	# plate one line tall that holds a mark and its words and takes no clicks.
	# The kit's read-only field is the piece of that height.
	_variation(t, "NoticePlate", "PanelContainer", {"panel": kit_box(kit, "field_read_only")})
	_variation(t, "ChatPanel", "PanelContainer", {"panel": kit_box(kit, "chat")})
	# A chat window: its frame, the plate its name sits on, its entry.
	_variation(t, "ChatFrame", "Panel", {"panel": kit_box(kit, "chat")})
	_variation(t, "ChatTitle", "PanelContainer", {"panel": kit_box(kit, "tab_selected")})
	_variation(t, "ChatEntry", "PanelContainer", {"panel": kit_box(kit, "chat_entry")})
	_variation(t, "TitleBar", "PanelContainer", {"panel": kit_box(kit, "title_bar")})

	# Text.
	t.set_color("font_color", "Label", text)
	t.set_type_variation("TitleLabel", "Label")
	t.set_color("font_color", "TitleLabel", title)
	t.set_font_size("font_size", "TitleLabel", int(sizes["title"]))
	# The character's name, on their own window.
	t.set_type_variation("NameLabel", "Label")
	t.set_color("font_color", "NameLabel", title)
	t.set_font_size("font_size", "NameLabel", int(sizes["character"]))
	t.set_type_variation("CoinsLabel", "Label")
	t.set_color("font_color", "CoinsLabel", _col(kit, "accent"))
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", dim)
	# Words over the world itself: the large line and the line under it.
	for pair in [["BannerLabel", title, BANNER_FONT_SIZE, BANNER_OUTLINE], ["BannerNote", text, int(sizes["title"]), BANNER_NOTE_OUTLINE]]:
		t.set_type_variation(pair[0], "Label")
		t.set_color("font_color", pair[0], pair[1])
		t.set_font_size("font_size", pair[0], pair[2])
		t.set_color("font_outline_color", pair[0], _col(kit, "well"))
		t.set_constant("outline_size", pair[0], pair[3])
	t.set_color("default_color", "RichTextLabel", text)
	t.set_color("font_color", "ItemList", text)
	t.set_color("font_selected_color", "ItemList", title)
	t.set_stylebox("panel", "ItemList", kit_box(kit, "field_normal"))
	t.set_stylebox("selected", "ItemList", kit_box(kit, "row_selected"))
	t.set_stylebox("selected_focus", "ItemList", kit_box(kit, "row_selected"))

	# Buttons: the full size and a small one.
	for pair in [["Button", "button_"], ["SmallButton", "small_button_"]]:
		var type: String = pair[0]
		var p: String = pair[1]
		if type != "Button":
			t.set_type_variation(type, "Button")
		var pad := BUTTON_LABEL_PAD if type == "Button" else 0.0
		t.set_stylebox("normal", type, _padded(kit_box(kit, p + "normal"), pad))
		t.set_stylebox("hover", type, _padded(kit_box(kit, p + "hover"), pad))
		t.set_stylebox("pressed", type, _padded(kit_box(kit, p + "pressed"), pad))
		t.set_stylebox("hover_pressed", type, _padded(kit_box(kit, p + "pressed"), pad))
		t.set_stylebox("disabled", type, _padded(kit_box(kit, p + "disabled"), pad))
		t.set_stylebox("focus", type, _padded(kit_box(kit, p + "focus"), pad))
		t.set_color("font_color", type, _col(kit, "control_text"))
		t.set_color("font_hover_color", type, title)
		t.set_color("font_pressed_color", type, title)
		t.set_color("font_hover_pressed_color", type, title)
		t.set_color("font_focus_color", type, _col(kit, "control_text"))
		t.set_color("font_disabled_color", type, _col(kit, "disabled_text"))
	t.set_font_size("font_size", "SmallButton", int(sizes["small"]))
	# Tabs as buttons, the one showing and the others: a chat window's (small
	# type) and a window's pages (TabRow).
	for spec in [["ChatTab", "ChatTabActive", "small"], ["PageTab", "PageTabActive", "numbers"]]:
		for active: bool in [false, true]:
			var tab: String = spec[1] if active else spec[0]
			var rest := "tab_selected" if active else "tab_unselected"
			t.set_type_variation(tab, "Button")
			t.set_stylebox("normal", tab, kit_box(kit, rest))
			t.set_stylebox("hover", tab, kit_box(kit, "tab_selected" if active else "tab_hovered"))
			t.set_stylebox("pressed", tab, kit_box(kit, "tab_selected"))
			t.set_stylebox("hover_pressed", tab, kit_box(kit, "tab_selected"))
			t.set_stylebox("disabled", tab, kit_box(kit, rest))
			t.set_stylebox("focus", tab, StyleBoxEmpty.new())
			t.set_font_size("font_size", tab, int(sizes[spec[2]]))
			t.set_color("font_color", tab, _col(kit, "control_text") if active else dim)
			t.set_color("font_hover_color", tab, title)
			t.set_color("font_pressed_color", tab, title)
			t.set_color("font_hover_pressed_color", tab, title)
			t.set_color("font_focus_color", tab, _col(kit, "control_text") if active else dim)
	# A window's close button: the kit's three pictures, no text.
	t.set_type_variation("CloseButton", "Button")
	t.set_stylebox("normal", "CloseButton", kit_box(kit, "close_normal"))
	t.set_stylebox("hover", "CloseButton", kit_box(kit, "close_hover"))
	t.set_stylebox("pressed", "CloseButton", kit_box(kit, "close_pressed"))
	t.set_stylebox("hover_pressed", "CloseButton", kit_box(kit, "close_pressed"))
	t.set_stylebox("disabled", "CloseButton", kit_box(kit, "close_normal"))
	t.set_stylebox("focus", "CloseButton", StyleBoxEmpty.new())
	for type in ["OptionButton", "MenuButton"]:
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, _padded(kit_box(kit, "button_" + s if s != "focus" else "button_focus"), BUTTON_LABEL_PAD))
		t.set_color("font_color", type, _col(kit, "control_text"))
		t.set_color("font_hover_color", type, title)
	t.set_icon("arrow", "OptionButton", texture(kit, "dropdown_arrow"))
	# The colour picker's button is a swatch in a slot's frame, not a plate:
	# the colour it shows is the whole of it.
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(s, "ColorPickerButton", kit_box(kit, "slot_hovered" if s == "hover" else "paperdoll_slot"))

	# Check boxes: the box is the icon, the row has no frame of its own.
	for type in ["CheckBox", "CheckButton"]:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, StyleBoxEmpty.new())
		t.set_color("font_color", type, text)
		t.set_color("font_hover_color", type, title)
		t.set_color("font_pressed_color", type, text)
	t.set_icon("checked", "CheckBox", texture(kit, "checkbox_checked"))
	t.set_icon("unchecked", "CheckBox", texture(kit, "checkbox_unchecked"))
	t.set_icon("checked_disabled", "CheckBox", texture(kit, "checkbox_checked_disabled"))
	t.set_icon("unchecked_disabled", "CheckBox", texture(kit, "checkbox_unchecked_disabled"))

	# Tabs.
	for type in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", type, kit_box(kit, "tab_selected"))
		t.set_stylebox("tab_unselected", type, kit_box(kit, "tab_unselected"))
		t.set_stylebox("tab_hovered", type, kit_box(kit, "tab_hovered"))
		t.set_stylebox("tab_disabled", type, kit_box(kit, "tab_unselected"))
		t.set_color("font_selected_color", type, _col(kit, "control_text"))
		t.set_color("font_unselected_color", type, dim)
		t.set_color("font_hovered_color", type, title)
	t.set_stylebox("panel", "TabContainer", kit_box(kit, "tab_panel"))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())

	# Fields.
	for type in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, kit_box(kit, "field_normal"))
		t.set_stylebox("focus", type, kit_box(kit, "field_focused"))
		t.set_stylebox("read_only", type, kit_box(kit, "field_read_only"))
		t.set_color("font_color", type, text)
		t.set_color("font_placeholder_color", type, dim)
		t.set_color("caret_color", type, title)
		t.set_color("selection_color", type, _col(kit, "selection"))
	# A number field's arrows: the kit's own, lit under the mouse. The field
	# draws its box; the arrows' column has none.
	for way in ["up", "down"]:
		t.set_icon(way, "SpinBox", texture(kit, "spin_" + way))
		t.set_icon(way + "_hover", "SpinBox", texture(kit, "spin_%s_hover" % way))
		t.set_icon(way + "_pressed", "SpinBox", texture(kit, "spin_%s_hover" % way))
		t.set_icon(way + "_disabled", "SpinBox", texture(kit, "spin_" + way))
	t.set_constant("buttons_width", "SpinBox", SPIN_ARROWS_WIDTH)
	t.set_constant("set_min_buttons_width_from_icons", "SpinBox", 0)
	# A line with no field of its own: it sits in a frame that is one already
	# (the chat entry).
	_variation(t, "BareLine", "LineEdit", {"normal": StyleBoxEmpty.new(), "focus": StyleBoxEmpty.new(), "read_only": StyleBoxEmpty.new()})

	# Scroll bars and sliders.
	for type in ["VScrollBar", "HScrollBar"]:
		var upright: bool = type == "VScrollBar"
		t.set_stylebox("scroll", type, _scroll_box(kit, "scroll_track", upright, true))
		t.set_stylebox("scroll_focus", type, _scroll_box(kit, "scroll_track", upright, true))
		t.set_stylebox("grabber", type, _scroll_box(kit, "scroll_grabber_normal", upright, false))
		t.set_stylebox("grabber_highlight", type, _scroll_box(kit, "scroll_grabber_hover", upright, false))
		t.set_stylebox("grabber_pressed", type, _scroll_box(kit, "scroll_grabber_pressed", upright, false))
	t.set_stylebox("slider", "HSlider", kit_box(kit, "slider_track"))
	t.set_stylebox("grabber_area", "HSlider", kit_box(kit, "slider_fill"))
	t.set_stylebox("grabber_area_highlight", "HSlider", kit_box(kit, "slider_fill"))
	t.set_icon("grabber", "HSlider", texture(kit, "slider_grabber_normal"))
	t.set_icon("grabber_highlight", "HSlider", texture(kit, "slider_grabber_highlighted"))

	# Bars: the track is the theme's; each bar's fill is picked in code
	# (UITheme.style_bar) from the kit's coloured fills.
	t.set_stylebox("background", "ProgressBar", kit_box(kit, "bar_empty"))
	t.set_stylebox("fill", "ProgressBar", kit_box(kit, "cast_fill"))
	t.set_color("font_color", "ProgressBar", text)

	# Menus and separators.
	t.set_stylebox("panel", "PopupMenu", kit_box(kit, "popup_menu"))
	t.set_stylebox("hover", "PopupMenu", kit_box(kit, "row_selected"))
	t.set_color("font_color", "PopupMenu", text)
	t.set_color("font_hover_color", "PopupMenu", title)
	t.set_color("font_disabled_color", "PopupMenu", _col(kit, "disabled_text"))
	t.set_color("font_separator_color", "PopupMenu", dim)
	var line := StyleBoxLine.new()
	line.color = _col(kit, "rule")
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	# A menu's own rule between its items (it was the engine's, a tan line).
	for rule in ["separator", "labeled_separator_left", "labeled_separator_right"]:
		t.set_stylebox(rule, "PopupMenu", line)
	return t

# A scroll bar's track or thumb. Godot sizes a scroll bar from its boxes'
# content margins and nothing else: the track's margins across the bar are
# the bar's thickness, the thumb's margins along it are the shortest the
# thumb gets. The kit's pieces carry no content margins (nothing sits in
# them), so each gets the kit's own smallest size as margins, or the bar
# would be no pixels wide.
static func _scroll_box(kit: Dictionary, piece: String, upright: bool, is_track: bool) -> StyleBoxTexture:
	var b := kit_box(kit, piece)
	var smallest: Array = kit["pieces"][piece]["minimum_size"]
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		b.set_content_margin(side, 0.0)
	# The kit's pieces are drawn upright: [0] is their thickness, [1] their length.
	var across := float(smallest[0]) / 2.0
	var along := float(smallest[1]) / 2.0
	if is_track:
		b.set_content_margin(SIDE_LEFT if upright else SIDE_TOP, across)
		b.set_content_margin(SIDE_RIGHT if upright else SIDE_BOTTOM, across)
	else:
		b.set_content_margin(SIDE_TOP if upright else SIDE_LEFT, along)
		b.set_content_margin(SIDE_BOTTOM if upright else SIDE_RIGHT, along)
	return b


# `box` with `pad` more room at each end of what it holds.
# The kit's two mouse pointers, in the UI's colour: the arrow, and the hand
# over anything that can be pressed. Nothing to do with no screen (a headless
# check run).
static func apply_pointers(kit: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for pair in [["cursor_arrow", Input.CURSOR_ARROW], ["cursor_hand", Input.CURSOR_POINTING_HAND]]:
		var piece: Dictionary = kit["pieces"].get(pair[0], {})
		if piece.is_empty():
			continue
		var spot: Array = piece.get("hotspot", [0, 0])
		Input.set_custom_mouse_cursor(texture(kit, pair[0]), pair[1], Vector2(spot[0], spot[1]))


static func _set_content_margins(box: StyleBox, margins: Array) -> StyleBox:
	box.content_margin_left = margins[0]
	box.content_margin_top = margins[1]
	box.content_margin_right = margins[2]
	box.content_margin_bottom = margins[3]
	return box


static func _padded(box: StyleBoxTexture, pad: float) -> StyleBoxTexture:
	box.content_margin_left += pad
	box.content_margin_right += pad
	return box


static func _col(kit: Dictionary, role: String) -> Color:
	return Color(String(kit["palette"][role]))


static func _variation(t: Theme, type: String, base: String, styles: Dictionary) -> void:
	t.set_type_variation(type, base)
	for s in styles:
		t.set_stylebox(s, type, styles[s])
