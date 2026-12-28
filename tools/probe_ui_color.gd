extends SceneTree
# Headless probe for the UI colour (Options, Interface; RimeTheme.tinted and
# GameSettings.apply_ui_color): the kit's own colour changes nothing; another
# colour turns the window frame and the palette's title to its hue, leaves the
# pieces whose colour means something (the HP fill, the coins) as painted,
# reaches the project theme every Control draws with, and takes well under a
# second; back to the painted colour restores the shipped pieces. Exits 1 on
# any miss. Run:
#   godot --headless --path . -s tools/probe_ui_color.gd

const PICK := Color(0.55, 0.12, 0.10)
const MAX_MS := 1500

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var kit := RimeTheme.load_kit()
	var base := RimeTheme.base_color(kit)
	var same := RimeTheme.tinted(kit, base)
	_check(same == kit and RimeTheme.texture(kit, "window").resource_path != "", "the kit's own colour changes nothing")

	var t0 := Time.get_ticks_msec()
	var red := RimeTheme.tinted(kit, PICK)
	var ms := Time.get_ticks_msec() - t0
	_check(ms < MAX_MS, "the recolour takes %d ms (under %d)" % [ms, MAX_MS])
	var frame_hue := _mean_hue(RimeTheme.texture(red, "window").get_image())
	_check(absf(angle_difference(frame_hue * TAU, PICK.h * TAU)) < 0.35, "the window frame turns to the pick's hue (%.2f against %.2f)" % [frame_hue, PICK.h])
	var title := Color(String(red["palette"]["title"]))
	_check(absf(angle_difference(title.h * TAU, PICK.h * TAU)) < 0.35, "the title colour turns with it")
	_check(RimeTheme.texture(red, "hp_fill").resource_path != "" and Color(String(red["palette"]["warning"])) == Color(String(kit["palette"]["warning"])), "the HP fill and the warning colour keep theirs")
	_check(RimeTheme.texture(red, "currency_gold").resource_path != "", "the gold coin keeps its colour")

	var settings: Node = root.get_node("/root/GameSettings")
	var saved: String = settings.ui_color
	settings.ui_color = "#" + PICK.to_html(false)
	settings.apply_ui_color()
	var box := ThemeDB.get_project_theme().get_stylebox("panel", "WindowPanel") as StyleBoxTexture
	_check(box != null and box.texture.resource_path == "", "the project theme's window frame is the recoloured one")
	# The setting keeps the pick as six-digit html, so compare with that.
	var stored := Color.from_string("#" + PICK.to_html(false), PICK)
	var title_stored := Color(String(RimeTheme.tinted(RimeTheme.load_kit(), stored)["palette"]["title"]))
	_check(UITheme.C_TITLE.is_equal_approx(title_stored), "UITheme's title colour is the pick's")
	settings.ui_color = ""
	settings.apply_ui_color()
	box = ThemeDB.get_project_theme().get_stylebox("panel", "WindowPanel") as StyleBoxTexture
	_check(box != null and box.texture.resource_path.ends_with("window.png"), "back to the painted colour, the shipped frame is drawn")
	settings.ui_color = saved
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


# The mean hue of an image's saturated, opaque pixels, as a fraction of a turn.
static func _mean_hue(img: Image) -> float:
	var sum := Vector2.ZERO
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.s > 0.15:
				sum += Vector2.from_angle(c.h * TAU) * c.s
	return fposmod(sum.angle() / TAU, 1.0)
