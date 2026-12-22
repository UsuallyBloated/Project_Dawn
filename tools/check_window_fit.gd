extends SceneTree
# Everything a window holds lies inside it, and nothing in it is cut or tiny.
# The old UI had buttons hanging out of their windows and words cut short;
# this holds every window rebuilt on the Rime Iron frame (a DraggablePanel
# with a `Frame` child) to four rules, on the real HUD with no server:
#   FIT    the window is at least as big as its frame's least size plus the
#          frame's own inset, and every visible control in it lies inside it
#          (what a scroll area clips is the scroll area's business);
#   WORDS  no button is narrower than its words, and no label set to cut its
#          text is cutting it;
#   SIZE   no text is under 14 px (the kit's smallest);
#   KIT    no control wears a hand-made flat box in place of the theme's.
# A window not yet rebuilt is listed and not judged, and the list may only
# shrink: NOT_YET names them, and a window missing from it must pass.
#
#   godot --headless --path . -s tools/check_window_fit.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const SMALLEST_TEXT := 14
const BOX_NAMES := ["panel", "normal", "hover", "pressed", "disabled", "focus", "fill", "background"]
# Windows and bars still on the old layout, by script file. Take a name out
# when its window is rebuilt; never add one.
const NOT_YET := [
	"crafting_window.gd", "inspect_window.gd", "options_screen.gd", "track_window.gd",
	"hud_group_panel.gd", "hud_pet_panel.gd", "hud_hunger_panel.gd",
	"hud_cast_bar.gd", "hud_breath_bar.gd", "hud_buff_bar.gd", "hud_debuff_bar.gd",
]

var _fails := 0
var _judged := 0

func _fail(what: String) -> void:
	print("FAIL  " + what)
	_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _windows(node: Node, found: Array) -> void:
	if node is DraggablePanel:
		found.append(node)
		return
	for c in node.get_children():
		_windows(c, found)

func _file(window: Node) -> String:
	var s := window.get_script() as Script
	return s.resource_path.get_file() if s != null else window.name

# Every visible control under `node`, with whether a scroll area clips it.
func _controls(node: Node, clipped: bool, out: Array) -> void:
	for c in node.get_children():
		if not (c is Control) or not (c as Control).visible:
			continue
		out.append([c, clipped])
		_controls(c, clipped or c is ScrollContainer, out)

func _run() -> void:
	root.size = SCREEN
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var windows: Array = []
	_windows(hud, windows)
	var waiting := PackedStringArray()
	for window: DraggablePanel in windows:
		var file := _file(window)
		var frame := window.get_node_or_null("Frame") as Control
		if frame == null:
			if file in NOT_YET:
				waiting.append(file)
			else:
				_fail("%s has no Frame: a window is on the Rime Iron frame, or named in NOT_YET" % file)
			continue
		if file in NOT_YET:
			_fail("%s is rebuilt: take it out of NOT_YET" % file)
		for w: DraggablePanel in windows:
			w.visible = false
		window.visible = true
		for i in 4:
			await process_frame
		_judged += 1
		_judge(window, frame, file)
		window.visible = false
	print("%d windows judged, %d waiting to be rebuilt (%s)" % [_judged, waiting.size(), ", ".join(waiting)])
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)

func _judge(window: DraggablePanel, frame: Control, file: String) -> void:
	# The frame fills the window less its inset (its four offsets), so the
	# window needs the frame's least size plus that inset.
	var inset := Vector2(frame.offset_left - frame.offset_right, frame.offset_top - frame.offset_bottom)
	var needs := frame.get_combined_minimum_size() + inset
	if needs.x > window.size.x + 0.5 or needs.y > window.size.y + 0.5:
		_fail("FIT %s is %s and what it holds needs %s" % [file, window.size, needs])
	var rect := window.get_global_rect().grow(0.5)
	var all: Array = []
	_controls(frame, false, all)
	for pair in all:
		var c: Control = pair[0]
		var where := "%s %s" % [file, window.get_path_to(c)]
		if not pair[1] and c.size.x > 0.0 and c.size.y > 0.0 and not rect.encloses(c.get_global_rect()):
			_fail("FIT %s lies outside its window (%s in %s)" % [where, c.get_global_rect(), rect])
		if c is Button:
			var b := c as Button
			if b.text != "" and b.size.x + 0.5 < b.get_combined_minimum_size().x:
				_fail("WORDS %s is narrower than its words (\"%s\")" % [where, b.text])
		if c is Label:
			var l := c as Label
			var font_size := l.get_theme_font_size("font_size")
			if l.text != "" and font_size < SMALLEST_TEXT:
				_fail("SIZE %s is %d px (\"%s\")" % [where, font_size, l.text.left(24)])
			if l.clip_text and l.text != "" and not pair[1]:
				var wide := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				if wide > l.size.x + 1.0:
					_fail("WORDS %s is cut (\"%s\" needs %d px of %d)" % [where, l.text.left(32), int(wide), int(l.size.x)])
		elif c is Button or c is LineEdit:
			var size := c.get_theme_font_size("font_size")
			if size < SMALLEST_TEXT:
				_fail("SIZE %s is %d px" % [where, size])
		for box in BOX_NAMES:
			if c.has_theme_stylebox_override(box) and c.get_theme_stylebox(box) is StyleBoxFlat:
				_fail("KIT %s wears a hand-made flat box (%s)" % [where, box])
