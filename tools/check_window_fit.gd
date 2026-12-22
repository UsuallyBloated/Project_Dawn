extends SceneTree
# Everything a window holds lies inside it, and nothing in it is cut or tiny.
# The old UI had buttons hanging out of their windows and words cut short;
# this holds every window rebuilt on the Rime Iron frame (a DraggablePanel
# with a `Frame` child) to five rules, on the real HUD with no server:
#   FIT    the window is at least as big as its frame's least size plus the
#          frame's own inset, and every visible control in it lies inside it
#          (what a scroll area clips is the scroll area's business);
#   WORDS  no button is narrower than its words, and no label set to cut its
#          text is cutting it;
#   SIZE   no text is under 14 px (the kit's smallest);
#   KIT    no control wears a hand-made flat box in place of the theme's;
#   SCREEN the window, opened for the first time, lies on the screen and is
#          seen (a window measured while hidden could be far too tall, and
#          was then centred on that size: the tradeskill window first opened
#          with its title rail off the top of the screen).
# And one rule for the HUD's standing pieces (the player and target frames,
# the hunger, group and pet plates, the buff and debuff strips, the cast and
# breath bars):
#   APART  at the spots they are given when the HUD starts, on a 1920 by 1080
#          screen, no two of them overlap (a strip is taken at a full row of
#          eight icons). The old HUD started with the group panel and the
#          buff bar lying on the player frame.
# Every window of the HUD is on the frame now, so every one is judged: one
# with no `Frame` child fails. A window that asks a question (QuestionWindow)
# is judged asking a long one, and one inside an overlay with the overlay up.
# A window with tabs is judged on every page, not only the one it opens on
# (a page that is not showing is where a cut button hides longest). The GM
# Test Panel is its own layer and is judged the same way.
# The plates that take no clicks (the clock, the notices above the hotbar)
# are held to SIZE and KIT, and to APART with every notice showing: clear of
# each other, of the standing pieces and of the hotbar's two bars.
#
#   godot --headless --path . -s tools/check_window_fit.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const SMALLEST_TEXT := 14
const BOX_NAMES := ["panel", "normal", "hover", "pressed", "disabled", "focus", "fill", "background"]
# The strips of icons have no frame and no box to hang out of: nothing to
# judge but that they stand clear of the other pieces.
const STRIPS := ["hud_buff_bar.gd", "hud_debuff_bar.gd"]

# The standing pieces, by script file; the two frames in hud.tscn are plain
# DraggablePanels and go by node name.
const STANDING := [
	"hud_hunger_panel.gd", "hud_group_panel.gd", "hud_pet_panel.gd",
	"hud_buff_bar.gd", "hud_debuff_bar.gd", "hud_cast_bar.gd", "hud_breath_bar.gd",
]
const STANDING_NODES := ["Panel", "TargetFrame"]
const STRIP_ICONS := 8
const STRIP_GAP := 4.0
# The plates that are not windows, by script file.
const PLATES := ["hud_notices.gd", "hud_clock.gd"]
const HOTBAR_SCRIPT := "res://scripts/hotbar.gd"
const TEST_PANEL_SCRIPT := "res://scripts/test_panel.gd"
# The longest question a window is asked to hold.
const LONG_QUESTION := ["Destroy Item", "Destroy 20 x Gnoll Raider's Rusted Chain Hauberk?", "Destroy", "Keep", "It is gone for good."]

var _fails := 0
var _judged := 0
var _pages_judged := 0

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
	await _judge_windows(hud, windows)
	var plates := await _judge_plates(hud)
	_judge_apart(windows, plates)
	# The GM Test Panel: a layer of its own over the HUD, one window.
	var test_panel: CanvasLayer = (load(TEST_PANEL_SCRIPT) as GDScript).new()
	root.add_child(test_panel)
	for i in 4:
		await process_frame
	var panel_windows: Array = []
	_windows(test_panel, panel_windows)
	if panel_windows.size() != 1:
		_fail("the Test Panel has %d windows: it is one window of the kit" % panel_windows.size())
	await _judge_windows(test_panel, panel_windows)
	print("%d windows judged, and %d more pages of the tabbed ones" % [_judged, _pages_judged])
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)

# Every window under `top` (the HUD, or another layer), one at a time, each
# shown alone as it first opens.
func _judge_windows(top: Node, windows: Array) -> void:
	for window: DraggablePanel in windows:
		var file := _file(window)
		var frame := window.get_node_or_null("Frame") as Control
		if file in STRIPS:
			continue
		if frame == null:
			_fail("%s has no Frame: every window is built on the Rime Iron frame" % file)
			continue
		for w: DraggablePanel in windows:
			w.visible = false
		# A window inside an overlay (the modal prompt's question) is laid
		# out only while the overlay is up.
		var raised: Array = []
		var above := window.get_parent()
		while above != null and above != top:
			if above is CanvasItem and not (above as CanvasItem).visible:
				(above as CanvasItem).visible = true
				raised.append(above)
			above = above.get_parent()
		if window.has_method("ask"):
			window.call("ask", LONG_QUESTION[0], LONG_QUESTION[1], LONG_QUESTION[2], LONG_QUESTION[3],
				Callable(), Callable(), LONG_QUESTION[4])
		window.visible = true
		for i in 4:
			await process_frame
		_judged += 1
		_judge(window, frame, file)
		# The other pages of a tabbed window: what each holds, in the window
		# as it stands (the window itself was judged on the page it opens on).
		var tabs := _tab_pages(frame)
		if tabs != null:
			var opened_on: int = tabs.get("current")
			for i in int(tabs.call("page_count")):
				if i == opened_on:
					continue
				tabs.set("current", i)
				for f in 2:
					await process_frame
				_pages_judged += 1
				_judge(window, frame, "%s [%s]" % [file, tabs.call("current_page").name], true)
			tabs.set("current", opened_on)
		window.visible = false
		for overlay: CanvasItem in raised:
			overlay.visible = false

# The window's pages (a TabPages), if it has tabs.
func _tab_pages(node: Node) -> Node:
	for c in node.get_children():
		if c.has_method("current_page") and c.has_method("page_count"):
			return c
		var deeper := _tab_pages(c)
		if deeper != null:
			return deeper
	return null

# The plates that are not windows: every notice shown at once with its
# longest line, and the clock. Each is held to SIZE and KIT; their rects, and
# the hotbar's two bars, go on to APART.
func _judge_plates(hud: Node) -> Dictionary:
	var rects := {}
	for child in hud.get_children():
		var s := child.get_script() as Script
		var file := s.resource_path.get_file() if s != null else ""
		if not (file in PLATES):
			continue
		if child.has_method("show_notice"):
			for key in child.get("ORDER"):
				child.call("show_notice", key, "overloaded", "Overloaded  188.5 / 62.0")
		for i in 4:
			await process_frame
		_judged += 1
		var all: Array = [[child, false]]
		_controls(child, false, all)
		for pair in all:
			_judge_text_and_kit(pair[0], "%s %s" % [file, child.get_path_to(pair[0])], pair[1])
		rects[file] = (child as Control).get_global_rect()
	if rects.size() != PLATES.size():
		_fail("found %d of the HUD's %d plates (%s)" % [rects.size(), PLATES.size(), ", ".join(rects.keys())])
	var hotbar: CanvasLayer = load(HOTBAR_SCRIPT).new()
	root.add_child(hotbar)
	for i in 4:
		await process_frame
	var bars := 0
	for child in hotbar.get_children():
		if child is DraggablePanel:
			rects["hotbar/%d" % bars] = (child as Control).get_global_rect()
			bars += 1
	if bars != 2:
		_fail("found %d of the hotbar's 2 bars" % bars)
	return rects

# APART: the standing pieces where the HUD put them, and the plates.
func _judge_apart(windows: Array, plates: Dictionary) -> void:
	var rects := {}
	for window: DraggablePanel in windows:
		var file := _file(window)
		if file in STRIPS:
			var row := Vector2(STRIP_ICONS * BuffIcon.SIZE + (STRIP_ICONS - 1) * STRIP_GAP, BuffIcon.ROW_HEIGHT)
			rects[file] = Rect2(window.global_position, row)
		elif file in STANDING:
			rects[file] = window.get_global_rect()
		elif String(window.name) in STANDING_NODES:
			rects[String(window.name)] = window.get_global_rect()
	var wanted := STANDING.size() + STANDING_NODES.size()
	if rects.size() != wanted:
		_fail("APART found %d of the HUD's %d standing pieces (%s)" % [rects.size(), wanted, ", ".join(rects.keys())])
	rects.merge(plates)
	var names: Array = rects.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: Rect2 = rects[names[i]]
			var b: Rect2 = rects[names[j]]
			if a.intersects(b):
				_fail("APART %s %s lies on %s %s" % [names[i], a, names[j], b])

# `page_only`: a later page of a tabbed window, where only what the page holds
# is new (the window's own size and place were judged on its first page).
func _judge(window: DraggablePanel, frame: Control, file: String, page_only: bool = false) -> void:
	# The frame fills the window less its inset (its four offsets), so the
	# window needs the frame's least size plus that inset.
	var inset := Vector2(frame.offset_left - frame.offset_right, frame.offset_top - frame.offset_bottom)
	var needs := frame.get_combined_minimum_size() + inset
	if needs.x > window.size.x + 0.5 or needs.y > window.size.y + 0.5:
		_fail("FIT %s is %s and what it holds needs %s" % [file, window.size, needs])
	if not page_only:
		if not Rect2(Vector2.ZERO, Vector2(SCREEN)).grow(0.5).encloses(window.get_global_rect()):
			_fail("SCREEN %s first opens at %s, off a %s screen" % [file, window.get_global_rect(), SCREEN])
		if window.modulate.a < 1.0:
			_fail("SCREEN %s is still unseen four frames after it opened" % file)
	var rect := window.get_global_rect().grow(0.5)
	var all: Array = []
	_controls(frame, false, all)
	for pair in all:
		var c: Control = pair[0]
		var where := "%s %s" % [file, window.get_path_to(c)]
		if not pair[1] and c.size.x > 0.0 and c.size.y > 0.0 and not rect.encloses(c.get_global_rect()):
			_fail("FIT %s lies outside its window (%s in %s)" % [where, c.get_global_rect(), rect])
		_judge_text_and_kit(c, where, pair[1])

# WORDS, SIZE and KIT for one control (`clipped`: a scroll area clips it).
func _judge_text_and_kit(c: Control, where: String, clipped: bool) -> void:
	if c is Button:
		var b := c as Button
		if b.text != "" and b.size.x + 0.5 < b.get_combined_minimum_size().x:
			_fail("WORDS %s is narrower than its words (\"%s\")" % [where, b.text])
	if c is Label:
		var l := c as Label
		var font_size := l.get_theme_font_size("font_size")
		if l.text != "" and font_size < SMALLEST_TEXT:
			_fail("SIZE %s is %d px (\"%s\")" % [where, font_size, l.text.left(24)])
		if l.clip_text and l.text != "" and not clipped:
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
