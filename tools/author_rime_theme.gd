extends SceneTree
# Builds the Rime Iron UI theme, assets/ui/themes/rime_iron.tres, from the art
# agent's kit: the pieces in assets/ui/rime/ and their manifest data/rime_kit.json
# (nine-slice margins, content margins, which edges tile, the palette, the font
# sizes). Every Control type the game uses gets its pieces here, under the same
# type variations the windows already name (WindowPanel, SectionPanel, SlotCell,
# Tooltip, SpeechPanel, BarStrip, TitleLabel, CoinsLabel), so nothing in a scene
# changes to take the new look. Run after the kit or this mapping changes, then
# `--import` once:
#   godot --headless --path . -s tools/author_rime_theme.gd

const KIT := "res://data/rime_kit.json"
const PIECES := "res://assets/ui/rime/%s"
const FONT := "res://assets/ui/fonts/Inter.woff2"
const OUT := "res://assets/ui/themes/rime_iron.tres"

func _initialize() -> void:
	var t := build(load_kit())
	if t == null:
		quit(1)
		return
	var err := ResourceSaver.save(t, OUT)
	print("wrote %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)


static func load_kit() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(KIT))


# The whole theme from the kit's manifest. Static, so tools/check_ui_theme.gd
# can build it again and compare it with the file on disk.
static func build(kit: Dictionary) -> Theme:
	var t := Theme.new()
	var font := load(FONT) as FontFile
	if font == null:
		printerr("cannot load " + FONT)
		return null
	t.default_font = font
	var sizes: Dictionary = kit["font"]["sizes"]
	t.default_font_size = int(sizes["body"])
	var text := _col_of(kit, "body_text")
	var title := _col_of(kit, "title")
	var dim := _col_of(kit, "dim_text")

	# Windows and panels.
	for type in ["Panel", "PanelContainer"]:
		t.set_stylebox("panel", type, _box_of(kit, "window"))
	_variation(t, "WindowPanel", "Panel", {"panel": _box_of(kit, "window")})
	_variation(t, "SectionPanel", "PanelContainer", {"panel": _box_of(kit, "inner_section")})
	_variation(t, "SpeechPanel", "PanelContainer", {"panel": _box_of(kit, "dialogue_speech")})
	_variation(t, "Tooltip", "PanelContainer", {"panel": _box_of(kit, "tooltip")})
	t.set_stylebox("panel", "TooltipPanel", _box_of(kit, "tooltip"))
	t.set_color("font_color", "TooltipLabel", text)
	_variation(t, "SlotCell", "Panel", {"panel": _box_of(kit, "slot_empty")})
	_variation(t, "BarStrip", "PanelContainer", {"panel": _box_of(kit, "bar_empty")})
	_variation(t, "ChatPanel", "PanelContainer", {"panel": _box_of(kit, "chat")})

	# Text.
	t.set_color("font_color", "Label", text)
	t.set_type_variation("TitleLabel", "Label")
	t.set_color("font_color", "TitleLabel", title)
	t.set_font_size("font_size", "TitleLabel", int(sizes["title"]))
	t.set_type_variation("CoinsLabel", "Label")
	t.set_color("font_color", "CoinsLabel", _col_of(kit, "accent"))
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", dim)
	t.set_color("default_color", "RichTextLabel", text)
	t.set_color("font_color", "ItemList", text)
	t.set_color("font_selected_color", "ItemList", title)
	t.set_stylebox("panel", "ItemList", _box_of(kit, "field_normal"))
	t.set_stylebox("selected", "ItemList", _box_of(kit, "row_selected"))
	t.set_stylebox("selected_focus", "ItemList", _box_of(kit, "row_selected"))

	# Buttons: the full size and a small one.
	for pair in [["Button", "button_"], ["SmallButton", "small_button_"]]:
		var type: String = pair[0]
		var p: String = pair[1]
		if type != "Button":
			t.set_type_variation(type, "Button")
		t.set_stylebox("normal", type, _box_of(kit, p + "normal"))
		t.set_stylebox("hover", type, _box_of(kit, p + "hover"))
		t.set_stylebox("pressed", type, _box_of(kit, p + "pressed"))
		t.set_stylebox("hover_pressed", type, _box_of(kit, p + "pressed"))
		t.set_stylebox("disabled", type, _box_of(kit, p + "disabled"))
		t.set_stylebox("focus", type, _box_of(kit, p + "focus"))
		t.set_color("font_color", type, _col_of(kit, "control_text"))
		t.set_color("font_hover_color", type, title)
		t.set_color("font_pressed_color", type, title)
		t.set_color("font_hover_pressed_color", type, title)
		t.set_color("font_focus_color", type, _col_of(kit, "control_text"))
		t.set_color("font_disabled_color", type, _col_of(kit, "disabled_text"))
	t.set_font_size("font_size", "SmallButton", int(sizes["small"]))
	for type in ["OptionButton", "MenuButton"]:
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, _box_of(kit, "button_" + s if s != "focus" else "button_focus"))
		t.set_color("font_color", type, _col_of(kit, "control_text"))
		t.set_color("font_hover_color", type, title)
	t.set_icon("arrow", "OptionButton", _tex_of(kit, "dropdown_arrow"))

	# Check boxes: the box is the icon, the row has no frame of its own.
	for type in ["CheckBox", "CheckButton"]:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, StyleBoxEmpty.new())
		t.set_color("font_color", type, text)
		t.set_color("font_hover_color", type, title)
		t.set_color("font_pressed_color", type, text)
	t.set_icon("checked", "CheckBox", _tex_of(kit, "checkbox_checked"))
	t.set_icon("unchecked", "CheckBox", _tex_of(kit, "checkbox_unchecked"))
	t.set_icon("checked_disabled", "CheckBox", _tex_of(kit, "checkbox_checked_disabled"))
	t.set_icon("unchecked_disabled", "CheckBox", _tex_of(kit, "checkbox_unchecked_disabled"))

	# Tabs.
	for type in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", type, _box_of(kit, "tab_selected"))
		t.set_stylebox("tab_unselected", type, _box_of(kit, "tab_unselected"))
		t.set_stylebox("tab_hovered", type, _box_of(kit, "tab_hovered"))
		t.set_stylebox("tab_disabled", type, _box_of(kit, "tab_unselected"))
		t.set_color("font_selected_color", type, _col_of(kit, "control_text"))
		t.set_color("font_unselected_color", type, dim)
		t.set_color("font_hovered_color", type, title)
	t.set_stylebox("panel", "TabContainer", _box_of(kit, "tab_panel"))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())

	# Fields.
	for type in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _box_of(kit, "field_normal"))
		t.set_stylebox("focus", type, _box_of(kit, "field_focused"))
		t.set_stylebox("read_only", type, _box_of(kit, "field_read_only"))
		t.set_color("font_color", type, text)
		t.set_color("font_placeholder_color", type, dim)
		t.set_color("caret_color", type, title)
		t.set_color("selection_color", type, _col_of(kit, "selection"))
	_variation(t, "ChatEntry", "LineEdit", {"normal": _box_of(kit, "chat_entry"), "focus": _box_of(kit, "chat_entry")})

	# Scroll bars and sliders.
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _box_of(kit, "scroll_track"))
		t.set_stylebox("scroll_focus", type, _box_of(kit, "scroll_track"))
		t.set_stylebox("grabber", type, _box_of(kit, "scroll_grabber_normal"))
		t.set_stylebox("grabber_highlight", type, _box_of(kit, "scroll_grabber_hover"))
		t.set_stylebox("grabber_pressed", type, _box_of(kit, "scroll_grabber_pressed"))
	t.set_stylebox("slider", "HSlider", _box_of(kit, "slider_track"))
	t.set_stylebox("grabber_area", "HSlider", _box_of(kit, "slider_fill"))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box_of(kit, "slider_fill"))
	t.set_icon("grabber", "HSlider", _tex_of(kit, "slider_grabber_normal"))
	t.set_icon("grabber_highlight", "HSlider", _tex_of(kit, "slider_grabber_highlighted"))

	# Bars: the track is the theme's; each bar's fill is picked in code
	# (UITheme.style_bar) from the kit's coloured fills.
	t.set_stylebox("background", "ProgressBar", _box_of(kit, "bar_empty"))
	t.set_stylebox("fill", "ProgressBar", _box_of(kit, "cast_fill"))
	t.set_color("font_color", "ProgressBar", text)

	# Menus and separators.
	t.set_stylebox("panel", "PopupMenu", _box_of(kit, "popup_menu"))
	t.set_stylebox("hover", "PopupMenu", _box_of(kit, "row_selected"))
	t.set_color("font_color", "PopupMenu", text)
	t.set_color("font_hover_color", "PopupMenu", title)
	var line := StyleBoxLine.new()
	line.color = _col_of(kit, "rule")
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	return t


static func _tex_of(kit: Dictionary, name: String) -> Texture2D:
	var tex := load(PIECES % kit["pieces"][name]["file"]) as Texture2D
	if tex == null:
		printerr("missing kit piece " + name)
	return tex


# A kit piece as a nine-slice box with the manifest's margins; edges marked
# "tile" repeat (fitted to a whole number of tiles), the rest stretch.
static func _box_of(kit: Dictionary, name: String) -> StyleBoxTexture:
	var p: Dictionary = kit["pieces"][name]
	var b := StyleBoxTexture.new()
	b.texture = _tex_of(kit, name)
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


static func _col_of(kit: Dictionary, role: String) -> Color:
	return Color(String(kit["palette"][role]))


static func _variation(t: Theme, type: String, base: String, styles: Dictionary) -> void:
	t.set_type_variation(type, base)
	for s in styles:
		t.set_stylebox(s, type, styles[s])
