extends SceneTree
# Check for the one UI theme, Rime Iron (2026-12-21). Its homes: the art agent's
# kit (assets/ui/rime/*.png and the manifest data/rime_kit.json), the theme built
# from it (assets/ui/themes/rime_iron.tres, by tools/author_rime_theme.gd), and
# UITheme, which reads the manifest's colours at runtime. Fails when the project
# does not name the theme; when a kit piece is missing; when the theme on disk
# differs in content from a fresh build of the manifest (run the author tool);
# when a script or scene names a type variation the theme lacks (a typo there
# draws the engine's grey box with no error); or when UITheme's colours are not
# the manifest's. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/check_ui_theme.gd

const THEME_PATH := "res://assets/ui/themes/rime_iron.tres"
const SEARCH_DIRS := ["res://scripts", "res://autoloads", "res://scenes"]

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	var kit := RimeTheme.load_kit()
	_check(ProjectSettings.get_setting("gui/theme/custom", "") == THEME_PATH, "project.godot's theme is Rime Iron")

	var missing: Array[String] = []
	for piece: String in kit["pieces"]:
		if not ResourceLoader.exists(RimeTheme.PIECES % kit["pieces"][piece]["file"]):
			missing.append(piece)
	_check(missing.is_empty(), "every kit piece is in assets/ui/rime (%d)%s" % [kit["pieces"].size(), "" if missing.is_empty() else "; missing: " + ", ".join(missing)])

	var on_disk := load(THEME_PATH) as Theme
	var fresh := RimeTheme.build(kit)
	_check(on_disk != null and fresh != null, "the theme loads and builds")
	if on_disk != null and fresh != null:
		var diffs := _differences(fresh, on_disk)
		_check(diffs.is_empty(), "the theme on disk is the manifest's (else run tools/author_rime_theme.gd)%s" % ("" if diffs.is_empty() else ": " + ", ".join(diffs.slice(0, 8))))
		var named := _named_variations()
		_check(named.size() >= 6, "scripts and scenes name variations (%d kinds)" % named.size())
		for v: String in named:
			# A variation of a control, or a type that only carries icons (the
			# empty-slot marks).
			var defined := on_disk.get_type_variation_base(v) != &"" or not on_disk.get_icon_list(v).is_empty()
			_check(defined, "the theme defines %s (named in %s)" % [v, ", ".join(named[v])])

	var p: Dictionary = kit["palette"]
	_check(UITheme.C_TEXT.is_equal_approx(Color(String(p["body_text"]))), "UITheme.C_TEXT is the manifest's body text")
	_check(UITheme.C_TITLE.is_equal_approx(Color(String(p["title"]))), "UITheme.C_TITLE is the manifest's title")
	_check(UITheme.C_BAR_HP.is_equal_approx(Color(String(kit["bar_colors"]["hp"]))), "UITheme.C_BAR_HP is the manifest's HP bar")
	print("\n" + ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


# What differs between two themes, item by item: style boxes by texture and
# margins, colours, sizes, icons by texture, the font and the variations.
static func _differences(a: Theme, b: Theme) -> Array[String]:
	var out: Array[String] = []
	if a.default_font_size != b.default_font_size or (a.default_font == null) != (b.default_font == null) or (a.default_font != null and a.default_font.resource_path != b.default_font.resource_path):
		out.append("the default font")
	for type in _types(a, b):
		if a.get_type_variation_base(type) != b.get_type_variation_base(type):
			out.append("%s's base" % type)
		for item in _union(a.get_stylebox_list(type), b.get_stylebox_list(type)):
			if _box_key(a, item, type) != _box_key(b, item, type):
				out.append("%s/%s" % [type, item])
		for item in _union(a.get_color_list(type), b.get_color_list(type)):
			if not a.get_color(item, type).is_equal_approx(b.get_color(item, type)) or a.has_color(item, type) != b.has_color(item, type):
				out.append("%s/%s" % [type, item])
		for item in _union(a.get_font_size_list(type), b.get_font_size_list(type)):
			if a.get_font_size(item, type) != b.get_font_size(item, type):
				out.append("%s/%s" % [type, item])
		for item in _union(a.get_icon_list(type), b.get_icon_list(type)):
			var ia := a.get_icon(item, type) if a.has_icon(item, type) else null
			var ib := b.get_icon(item, type) if b.has_icon(item, type) else null
			if (ia == null) != (ib == null) or (ia != null and ia.resource_path != ib.resource_path):
				out.append("%s/%s" % [type, item])
	return out


static func _types(a: Theme, b: Theme) -> PackedStringArray:
	var all := PackedStringArray()
	for t in a.get_type_list() + b.get_type_list():
		if not all.has(t):
			all.append(t)
	return all


static func _union(x: PackedStringArray, y: PackedStringArray) -> PackedStringArray:
	var all := x.duplicate()
	for v in y:
		if not all.has(v):
			all.append(v)
	return all


static func _box_key(t: Theme, item: String, type: String) -> String:
	if not t.has_stylebox(item, type):
		return "none"
	var s := t.get_stylebox(item, type)
	var key := s.get_class()
	if s is StyleBoxTexture:
		var b := s as StyleBoxTexture
		key += " %s %s %s" % [b.texture.resource_path if b.texture else "", [b.texture_margin_left, b.texture_margin_top, b.texture_margin_right, b.texture_margin_bottom], [b.axis_stretch_horizontal, b.axis_stretch_vertical]]
	if s is StyleBoxLine:
		key += " %s %d" % [(s as StyleBoxLine).color, (s as StyleBoxLine).thickness]
	key += " %s" % [[s.content_margin_left, s.content_margin_top, s.content_margin_right, s.content_margin_bottom]]
	return key


static func _named_variations() -> Dictionary:
	var named := {}
	var rx := RegEx.new()
	# Every StringName written in capitals: a variation set directly
	# (theme_type_variation = &"WindowPanel") or through a constant
	# (const FRAME := &"SlotCell"). Nothing else in the UI's scripts and scenes
	# is written that way (input actions and groups are lower case).
	rx.compile("&\"([A-Z][A-Za-z0-9]+)\"")
	for dir_path: String in SEARCH_DIRS:
		_scan(dir_path, rx, named)
	return named


static func _scan(dir_path: String, rx: RegEx, named: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(dir_path + "/" + sub, rx, named)
	for file in dir.get_files():
		if not (file.ends_with(".gd") or file.ends_with(".tscn")):
			continue
		for m in rx.search_all(FileAccess.get_file_as_string(dir_path + "/" + file)):
			var v: String = m.get_string(1)
			if not named.has(v):
				named[v] = []
			if not (named[v] as Array).has(file):
				(named[v] as Array).append(file)
