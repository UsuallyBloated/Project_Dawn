extends SceneTree
# Headless probe for the debug console, with the real HUD and no server. The
# console was a fixed box drawn in code that closed on Escape before anything
# else; it is a window of the kit now. It checks:
#   - the HUD holds one console, a window on the Rime Iron frame, hidden;
#   - the backtick key shows it where it first stands, at its first size, and
#     the chat says so; the key again hides it;
#   - a line logged before the HUD existed is in it, and a line of each level
#     logged while it is open appears in it, in the level's colour;
#   - it holds no more than its cap of lines: the oldest go first;
#   - at the end of the log it follows new lines; scrolled up it stays put;
#   - Escape closes the window on top: a window opened over the console
#     first, then the console; its close button hides it too;
#   - it drags by its header;
#   - the grip in its corner sizes it from that corner, never below what it
#     holds, with its top left corner where it was;
#   - sized from its left edge below its least width, it stops there with its
#     right edge where it was (every window: the shared DraggablePanel rule).
# What it looks like is tools/shot_windows.gd --gm.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_debug_console.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 90.0
const SEED_LINE := "probe: a line from before the HUD"
const EXTRA_LINES := 40

var _fails := 0
var _lines: PackedStringArray = []

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _piece(hud: Node, file: String) -> Node:
	for child in hud.get_children():
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == file:
			return child
	return null

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		root.push_input(ev)

# The mouse, as the window and the engine both read it: the event goes to the
# GUI, and Input is told where the mouse is (a headless run has no real one,
# and a window being dragged asks where the mouse is).
func _mouse_to(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	Input.parse_input_event(mv)
	Input.flush_buffered_events()
	root.push_input(mv, true)

func _mouse_button(p: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)

# Press at `from`, move to `to` in a few steps, let go.
func _drag(from: Vector2, to: Vector2) -> void:
	_mouse_to(from)
	_mouse_button(from, true)
	for step in [0.25, 0.5, 0.75, 1.0]:
		_mouse_to(from.lerp(to, step))
	_mouse_button(to, false)

func _on_line(text: String, _type: int) -> void:
	_lines.append(text)

func _run() -> void:
	root.size = SCREEN
	var debug_log: Node = root.get_node("/root/DebugLog")
	var chat: Node = root.get_node("/root/CombatLog")
	chat.line_added.connect(_on_line)
	debug_log.info(SEED_LINE)

	var hud: CanvasLayer = (load(HUD_SCENE) as PackedScene).instantiate()
	root.add_child(hud)
	await _frames(3)

	# ── One console, a window of the kit, hidden ─────────────────────────
	var consoles := 0
	for child in hud.get_children():
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == "debug_console.gd":
			consoles += 1
	var console = _piece(hud, "debug_console.gd")
	_check(consoles == 1 and console is DraggablePanel, "the HUD holds one console, and it is a window (%d found)" % consoles)
	if not (console is DraggablePanel):
		print("1 FAILED")
		quit(1)
		return
	_check(console.get_node_or_null("Frame") != null, "it is built on the Rime Iron frame")
	_check(not console.visible, "it starts hidden")

	# ── The backtick key ─────────────────────────────────────────────────
	_lines.clear()
	_key(KEY_QUOTELEFT)
	await _frames(4)
	_check(console.visible, "the backtick key shows it")
	_check(_lines.size() == 1 and _lines[0].begins_with("Debug console: ON"), "and the chat says so (%s)" % ", ".join(_lines))
	_check(console.position.is_equal_approx(console.FIRST_PLACE) and console.size.is_equal_approx(console.FIRST_SIZE),
		"it first stands at %s, %s (%s, %s)" % [console.FIRST_PLACE, console.FIRST_SIZE, console.position, console.size])
	_check(console.get_index() == hud.get_child_count() - 1, "it opens on top of the HUD's other windows")
	_key(KEY_QUOTELEFT)
	await _frames(2)
	_check(not console.visible, "the key again hides it")
	console.toggle()
	await _frames(4)

	# ── What it shows ────────────────────────────────────────────────────
	_check(SEED_LINE in console.shown_text(), "a line logged before the HUD existed is in it")
	debug_log.info("probe: plain line")
	debug_log.combat("probe: combat line")
	var shown: String = console.shown_text()
	_check("probe: plain line" in shown and "probe: combat line" in shown, "lines logged while it is open appear in it")
	_check(console._colour_for_level("ERROR").is_equal_approx(UITheme.palette_colour("warning"))
		and console._colour_for_level("COMBAT").is_equal_approx(UITheme.palette_colour("link"))
		and console._colour_for_level("INFO").is_equal_approx(UITheme.palette_colour("body_text"))
		and console._colour_for_level("WARN").is_equal_approx(console.WARN_COLOUR),
		"each level has its colour: the kit's for an error, a fight and a plain line, amber for a warning")

	# ── Following the log ────────────────────────────────────────────────
	var scroll: ScrollContainer = console.get("_scroll")
	var bar := scroll.get_v_scroll_bar()
	for i in 60:
		debug_log.info("probe: filler %d" % i)
	await _frames(4)
	_check(bar.max_value > bar.page, "sixty more lines are more than the window shows (%d px of %d)" % [int(bar.page), int(bar.max_value)])
	_check(scroll.scroll_vertical >= int(bar.max_value - bar.page) - console.AT_BOTTOM_PX, "at the end of the log, it follows the new lines")
	scroll.scroll_vertical = 0
	await _frames(1)
	debug_log.info("probe: a line while reading older ones")
	await _frames(4)
	_check(scroll.scroll_vertical == 0, "scrolled up to read, it stays where it was (%d)" % scroll.scroll_vertical)

	# ── The cap ──────────────────────────────────────────────────────────
	var cap: int = console.MAX_VISIBLE_LINES
	var before: int = console.line_count()
	for i in cap - before + EXTRA_LINES:
		debug_log.info("probe: capped %d" % i)
	_check(console.line_count() == cap, "it holds %d lines and no more (%d)" % [cap, console.line_count()])
	shown = console.shown_text()
	_check(not (SEED_LINE in shown) and ("probe: capped %d" % (cap - before + EXTRA_LINES - 1)) in shown, "the oldest lines went first; the newest is there")

	# ── Escape, and the close button ─────────────────────────────────────
	var bank = _piece(hud, "bank_window.gd")
	_check(bank != null, "the HUD holds the bank")
	if bank != null:
		bank.visible = true
		await _frames(3)
		_key(KEY_ESCAPE)
		await _frames(2)
		_check(not bank.visible and console.visible, "Escape closes the window opened over the console, not the console")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not console.visible, "Escape then closes the console")
	console.toggle()
	await _frames(4)
	var close: Button = null
	for c in console.get_node("Frame/Header").get_children():
		if c is Button and (c as Button).theme_type_variation == &"CloseButton":
			close = c
	_check(close != null and close.visible, "the console has a close button")
	if close != null:
		close.pressed.emit()
	_check(not console.visible, "which hides it")
	console.toggle()
	await _frames(4)

	# ── Dragging and sizing ──────────────────────────────────────────────
	var header: Control = console.get_node("Frame/Header")
	var grab := header.get_global_rect().position + Vector2(40.0, 10.0)
	var stood: Vector2 = console.position
	_drag(grab, grab + Vector2(120.0, 80.0))
	await _frames(2)
	_check(console.position.is_equal_approx(stood + Vector2(120.0, 80.0)), "it drags by its header (%s from %s)" % [console.position, stood])

	var grip: Control = console.get_node("Frame/Body/VBox/Foot/Grip")
	_check(grip is TextureRect and (grip as TextureRect).texture != null, "it has the kit's grip in its corner")
	var corner: Vector2 = grip.get_global_rect().get_center()
	var size_before: Vector2 = console.size
	stood = console.position
	_drag(corner, corner + Vector2(100.0, 60.0))
	await _frames(2)
	_check(console.size.is_equal_approx(size_before + Vector2(100.0, 60.0)) and console.position.is_equal_approx(stood),
		"the grip makes it larger from that corner (%s from %s)" % [console.size, size_before])
	corner = grip.get_global_rect().get_center()
	_drag(corner, corner - Vector2(3000.0, 3000.0))
	await _frames(2)
	var least: Vector2 = console.get_combined_minimum_size()
	_check(console.size.is_equal_approx(least) and least.x >= console.SMALLEST.x and least.y >= console.SMALLEST.y,
		"dragged far up and left, it stops at its least size (%s, least %s)" % [console.size, least])
	_check(console.position.is_equal_approx(stood), "with its top left corner where it was (%s)" % console.position)

	# From the left edge, wider first, then far past the least width.
	var edge: Vector2 = console.position + Vector2(2.0, console.size.y * 0.5)
	_drag(edge, edge - Vector2(200.0, 0.0))
	await _frames(2)
	var right_edge: float = console.position.x + console.size.x
	_check(is_equal_approx(console.size.x, least.x + 200.0), "the left edge makes it wider (%d px)" % int(console.size.x))
	edge = console.position + Vector2(2.0, console.size.y * 0.5)
	_drag(edge, edge + Vector2(1500.0, 0.0))
	await _frames(2)
	_check(is_equal_approx(console.size.x, least.x) and is_equal_approx(console.position.x + console.size.x, right_edge),
		"sized from its left edge past its least width, it stops there with its right edge where it was (%d wide, right edge %d of %d)"
			% [int(console.size.x), int(console.position.x + console.size.x), int(right_edge)])

	print("")
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
