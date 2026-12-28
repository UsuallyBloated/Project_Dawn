extends SceneTree
# Probe (run headless, exits 1 on failure): the chat line takes the keyboard
# only when it is opened and gives it back when it is closed.
#
# The entry at the foot of a chat window is always drawn (Rime Iron), so
# "open" is no longer "shown": the line is open while it holds the keyboard.
# What runs: the real hud.tscn and the chat windows the manager builds, with
# keys and clicks pushed into the root window as the engine delivers them.
# Held:
#   - closed, the entry is shown with its channel and takes no keys: Tab
#     (the targeting key) never lands in it;
#   - Enter opens it; Escape closes it, drops what was typed, and is used up
#     (the same press closes no window and opens no menu), and the next
#     Escape goes to the game as before;
#   - a click on the entry opens it; sending closes it;
#   - a line that loses the keyboard is emptied;
#   - a window saved for the thin frame of before Rime Iron is grown once
#     (the manager's layout_for_this_frame, asked directly: the probe writes
#     no chat windows of its own to this machine's settings);
#   - the grip at the end of the entry sizes the window from its bottom
#     right corner, never below its least size, a press on it does not
#     open the line, and the new size is saved when the mouse lets go.
#   godot --headless --path . -s tools/probe_chat_line.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _key(keycode: Key, unicode: int = 0) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.unicode = unicode
	ev.pressed = true
	root.push_input(ev)

func _type(text: String) -> void:
	for i in text.length():
		var ch := text.unicode_at(i)
		_key(OS.find_keycode_from_string(text[i].to_upper()), ch)

# A left click in canvas coordinates (the headless window is 64 px square, so
# a window-space event would land outside every panel).
func _click(p: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev, true)

# The mouse, as the window and the engine both read it: the event goes to the
# GUI, and Input is told where the mouse is (a headless run has no real one,
# and a window being sized asks where the mouse is).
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

func _run() -> void:
	root.size = SCREEN
	var chat_mgr := root.get_node("/root/ChatWindowManager") as CanvasLayer
	chat_mgr.visible = true
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame

	var window = chat_mgr.get_active_window()
	if window == null:
		_check(false, "the chat manager has a window for the line")
		quit(1)
		return
	var line: LineEdit = window._chat_input
	var entry: Control = window._entry
	var channel: Label = window._channel_label

	# Closed: drawn, and deaf.
	_check(entry.is_visible_in_tree() and line.is_visible_in_tree() and channel.is_visible_in_tree(),
		"the entry is drawn with the line closed")
	_check(channel.text == "[Say]", "it shows the channel the next line goes to (%s)" % channel.text)
	_check(not chat_mgr.is_chat_input_focused(), "the line starts closed")
	_key(KEY_TAB)
	await process_frame
	_check(not chat_mgr.is_chat_input_focused(), "Tab with the line closed does not land in it")
	# Nothing in a chat window can hand the line the keyboard by the engine's
	# focus walk today; this keeps it so if a focusable control is added.
	_check(line.focus_mode == Control.FOCUS_CLICK, "the line is out of the engine's focus walk (click and code only)")
	_type("w")
	await process_frame
	_check(line.text == "", "a key pressed with the line closed is not typed into it (it holds %s)" % var_to_str(line.text))

	# Enter opens, typing lands, Escape closes and is used up.
	var inventory: Control = hud.character_window
	inventory.visible = true
	_key(KEY_ENTER)
	await process_frame
	_check(chat_mgr.is_chat_input_focused(), "Enter opens the line")
	_type("hi")
	await process_frame
	_check(line.text == "hi", "typing lands in the open line (it holds %s)" % var_to_str(line.text))
	_key(KEY_ESCAPE)
	await process_frame
	_check(not chat_mgr.is_chat_input_focused(), "Escape closes the line")
	_check(line.text == "", "and drops what was typed (it holds %s)" % var_to_str(line.text))
	_check(inventory.visible, "the Escape that closed the line closed no window")
	_check(hud._options_screen == null or not hud._options_screen.visible, "and opened no menu")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not inventory.visible, "the next Escape goes to the game (it closes the open window)")

	# A click on the entry opens the line; sending closes it.
	_click(entry.get_global_rect().position + Vector2(12.0, entry.size.y * 0.5))
	await process_frame
	_check(chat_mgr.is_chat_input_focused(), "a click on the entry opens the line")
	_type("yo")
	await process_frame
	var sent: Array = []
	var catch := func(text: String) -> void: sent.append(text)
	var log_node: Node = root.get_node("/root/CombatLog")
	log_node.connect("chat_submitted", catch)
	_key(KEY_ENTER)
	await process_frame
	log_node.disconnect("chat_submitted", catch)
	_check(sent == ["/say yo"], "Enter sends the line on its channel (%s)" % var_to_str(sent))
	_check(not chat_mgr.is_chat_input_focused() and line.text == "", "and closes it, empty")

	# A line that loses the keyboard is emptied.
	_key(KEY_ENTER)
	await process_frame
	_type("half a thought")
	await process_frame
	line.release_focus()
	await process_frame
	_check(line.text == "", "a line that loses the keyboard is emptied (it holds %s)" % var_to_str(line.text))

	# A layout saved for the old thin frame is grown once; one saved for this
	# frame is left as the player set it, held only to the smallest size. The
	# rule is one pure function on the manager, asked here directly: nothing
	# is written to this machine's saved layout.
	var frame: int = (window.get_script() as GDScript).get_script_constant_map()["LAYOUT_FRAME"]
	var default_size: Vector2 = chat_mgr.DEFAULT_SIZE
	var min_size: Vector2 = chat_mgr.MIN_SIZE
	var old_layout := {"id": 901, "name": "Old", "x": 700.0, "y": 300.0, "w": 300.0, "h": 168.0, "font_size": 12, "group_id": 901}
	var grown: Dictionary = chat_mgr.layout_for_this_frame(old_layout)
	_check(float(grown["w"]) >= default_size.x and float(grown["h"]) >= default_size.y and int(grown["font_size"]) >= 15,
		"a window saved for the old frame is grown to this frame's size and type (%s by %s, %d px)" % [grown["w"], grown["h"], grown["font_size"]])
	_check(float(old_layout["w"]) == 300.0 and int(old_layout["font_size"]) == 12, "and the saved layout handed in is not changed")
	var big_old := {"id": 903, "w": 900.0, "h": 500.0, "font_size": 20}
	var big: Dictionary = chat_mgr.layout_for_this_frame(big_old)
	_check(float(big["w"]) == 900.0 and float(big["h"]) == 500.0 and int(big["font_size"]) == 20,
		"an old window already larger keeps its size and type (%s by %s, %d px)" % [big["w"], big["h"], big["font_size"]])
	var new_layout := {"id": 902, "name": "New", "x": 700.0, "y": 600.0, "w": 300.0, "h": 190.0, "font_size": 12, "group_id": 902, "frame": frame}
	var left: Dictionary = chat_mgr.layout_for_this_frame(new_layout)
	_check(float(left["w"]) == 300.0 and float(left["h"]) == 190.0 and int(left["font_size"]) == 12,
		"a window saved for this frame keeps its size and type (%s by %s, %d px)" % [left["w"], left["h"], left["font_size"]])
	var tiny: Dictionary = chat_mgr.layout_for_this_frame({"id": 904, "w": 40.0, "h": 30.0, "frame": frame})
	_check(float(tiny["w"]) == min_size.x and float(tiny["h"]) == min_size.y,
		"a saved size under the smallest is held to it (%s by %s)" % [tiny["w"], tiny["h"]])
	_check(int(window.get_layout().get("frame", 0)) == frame, "a window is saved with the frame's number")

	# The grip at the entry's end sizes the window from its bottom right
	# corner. The window is first put where a drag has room, whatever this
	# machine's saved layout is.
	window.setup(Vector2(300.0, 300.0), default_size, min_size)
	await process_frame
	await process_frame
	var grip: Control = window._grip
	_check(grip is ResizeGrip and (grip as TextureRect).texture != null and grip.is_visible_in_tree(),
		"a chat window has the kit's grip")
	var grip_rect: Rect2 = grip.get_global_rect()
	_check(entry.get_global_rect().encloses(grip_rect) and grip_rect.position.x >= line.get_global_rect().end.x - 0.5,
		"it sits at the end of the entry, after the line (%s in %s)" % [grip_rect, entry.get_global_rect()])
	var corner: Vector2 = grip_rect.get_center()
	var size_before: Vector2 = window.size
	var stood: Vector2 = window.position
	_drag(corner, corner + Vector2(100.0, 60.0))
	await process_frame
	await process_frame
	_check(window.size.is_equal_approx(size_before + Vector2(100.0, 60.0)) and window.position.is_equal_approx(stood),
		"the grip makes the window larger from its bottom right corner (%s from %s)" % [window.size, size_before])
	_check(not chat_mgr.is_chat_input_focused(), "a press on the grip does not open the line")
	# The size is saved the moment the mouse lets go (a tool run saves to its
	# own copy of the settings, never the player's).
	var saved_size := Vector2.ZERO
	for saved: Dictionary in root.get_node("/root/GameSettings").chat_windows:
		if int(saved.get("id", -1)) == window.window_id:
			saved_size = Vector2(float(saved.get("w", 0.0)), float(saved.get("h", 0.0)))
	_check(saved_size.is_equal_approx(window.size), "the new size is saved when the mouse lets go (%s saved, the window %s)" % [saved_size, window.size])
	# A plain click on the grip sizes nothing and is nothing to save.
	var resizes := [0]
	window.resize_ended.connect(func(_id: int) -> void: resizes[0] += 1)
	corner = grip.get_global_rect().get_center()
	_mouse_to(corner)
	_mouse_button(corner, true)
	_mouse_button(corner, false)
	await process_frame
	_check(resizes[0] == 0, "a click on the grip that moves nothing reports no resize (%d)" % resizes[0])
	_drag(corner, corner + Vector2(10.0, 10.0))
	await process_frame
	_check(resizes[0] == 1, "and a drag that does reports one (%d)" % resizes[0])
	corner = grip.get_global_rect().get_center()
	_drag(corner, corner - Vector2(3000.0, 3000.0))
	await process_frame
	await process_frame
	var least: Vector2 = window.get_combined_minimum_size()
	_check(window.size.is_equal_approx(least) and least.x >= min_size.x and least.y >= min_size.y,
		"dragged far up and left, it stops at its least size (%s, least %s)" % [window.size, least])
	_check(window.position.is_equal_approx(stood), "with its top left corner where it was (%s)" % window.position)

	print("\n%s" % ("ALL OK" if _fails == 0 else "%d FAILED" % _fails))
	quit(0 if _fails == 0 else 1)
