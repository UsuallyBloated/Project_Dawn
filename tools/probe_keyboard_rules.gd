extends SceneTree
# Headless probe for the two rules that keep the keyboard the player's while
# the UI is in use (hud.gd: _on_gui_focus_changed and _take_typed_number),
# with the real HUD and no server. Space is Jump and Enter opens the chat
# line, and both press a button that holds the focus, so:
#   - a button clicked does its work once and then holds no focus: Space
#     after it presses nothing (it used to press the button again: Buy bought
#     another, Abandon dropped the quest chosen next, Accept accepted an
#     offer that had since changed). The same for a tick box and a slider,
#     and for a button on another layer of the UI;
#   - a button pressed and held keeps its press until the mouse lets go (a
#     button that loses the focus gives its press up, so the focus is dropped
#     only after the release);
#   - a control handed the focus with no mouse button down lets go at once;
#   - a text field clicked keeps the focus while it is typed in, and lets go
#     on Enter;
#   - a drop-down lets go when its menu closes (the menu takes the mouse's
#     release, so the rule cannot wait for it);
#   - a colour button opens its picker and holds no focus, then or after;
#   - a number typed into a box and not entered is taken when a button that
#     takes no focus is pressed (the bank's Exchange read the old number), and
#     when open ground is pressed; and the box lets go of the keyboard;
#   - a press on a number box's arrow changes the number and leaves the
#     keyboard with the player (the arrows hand the box's field the focus),
#     and steps from a number typed and not entered.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_keyboard_rules.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
# Where the bench of plain controls stands: ground no HUD piece covers.
const BENCH_AT := Vector2(1330.0, 420.0)
const OTHER_LAYER_AT := Vector2(1330.0, 760.0)
const OPEN_GROUND := Vector2(1700.0, 620.0)
const OTHER_LAYER := 7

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

# The mouse moved to `p` in canvas coordinates (the headless window is 64 px
# square, so a window-space event would land outside every panel).
func _move(p: Vector2) -> Control:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv, true)
	return root.gui_get_hovered_control()

func _button(p: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)

func _click(p: Vector2) -> void:
	_move(p)
	_button(p, true)
	_button(p, false)

func _mid(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func _focus() -> Control:
	return root.gui_get_focus_owner()

func _run() -> void:
	root.size = SCREEN
	var stats = root.get_node("/root/PlayerStats")
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	await process_frame
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)
	await _frames(2)

	# A bench of plain controls on the HUD's layer, on open ground.
	var bench := VBoxContainer.new()
	bench.position = BENCH_AT
	bench.custom_minimum_size.x = 260.0
	hud.add_child(bench)
	var presses := [0]
	var plain := Button.new()
	plain.text = "Buy"
	plain.pressed.connect(func() -> void: presses[0] += 1)
	bench.add_child(plain)
	var tick := CheckBox.new()
	tick.text = "A tick box"
	bench.add_child(tick)
	var slider := HSlider.new()
	slider.max_value = 100.0
	slider.custom_minimum_size = Vector2(260.0, 24.0)
	bench.add_child(slider)
	var field := LineEdit.new()
	bench.add_child(field)
	var drop_down := OptionButton.new()
	drop_down.add_item("One")
	drop_down.add_item("Two")
	bench.add_child(drop_down)
	var colour := ColorPickerButton.new()
	colour.custom_minimum_size = Vector2(260.0, 28.0)
	bench.add_child(colour)
	var number := SpinBox.new()
	number.max_value = 100000.0
	number.value = 100.0
	bench.add_child(number)
	var read := [0.0]
	var send := Button.new()
	send.text = "Exchange"
	send.focus_mode = Control.FOCUS_NONE
	send.pressed.connect(func() -> void: read[0] = number.value)
	bench.add_child(send)
	# One more button on a layer of its own: the rules are the viewport's.
	var other_layer := CanvasLayer.new()
	other_layer.layer = OTHER_LAYER
	root.add_child(other_layer)
	var far_presses := [0]
	var far := Button.new()
	far.text = "Take"
	far.position = OTHER_LAYER_AT
	far.pressed.connect(func() -> void: far_presses[0] += 1)
	other_layer.add_child(far)
	await _frames(3)

	_check(_move(_mid(plain)) == plain and _move(_mid(far)) == far and _move(OPEN_GROUND) == null,
		"the bench stands on open ground: the mouse finds its controls, and nothing where there is none")

	# ── A button clicked holds no focus afterwards ───────────────────────────
	_click(_mid(plain))
	await _frames(2)
	_check(presses[0] == 1, "a click on a button presses it once (%d)" % presses[0])
	_check(_focus() == null, "and the button holds no focus afterwards (%s)" % _focus())
	_key(KEY_SPACE)
	await process_frame
	_check(presses[0] == 1, "Space after the click presses nothing: it is the player's Jump (%d presses)" % presses[0])

	# Held down, it keeps its press until the mouse lets go.
	_move(_mid(plain))
	_button(_mid(plain), true)
	await _frames(3)
	_check(_focus() == plain, "a button held down keeps the focus while it is held (%s)" % _focus())
	_button(_mid(plain), false)
	await _frames(2)
	_check(presses[0] == 2 and _focus() == null,
		"the release presses it and then it lets go (%d presses, focus %s)" % [presses[0], _focus()])

	_click(_mid(tick))
	await _frames(2)
	_check(tick.button_pressed and _focus() == null, "a tick box is ticked by its click and holds no focus (%s)" % _focus())
	_key(KEY_SPACE)
	await process_frame
	_check(tick.button_pressed, "Space does not untick it")

	_click(slider.get_global_rect().position + Vector2(slider.size.x * 0.75, slider.size.y * 0.5))
	await _frames(2)
	_check(slider.value > 50.0 and _focus() == null, "a slider moves to its click and holds no focus (%.0f, %s)" % [slider.value, _focus()])

	_click(_mid(far))
	await _frames(2)
	_check(far_presses[0] == 1 and _focus() == null, "a button on another layer of the UI is pressed once and lets go too")
	_key(KEY_SPACE)
	await process_frame
	_check(far_presses[0] == 1, "and Space does not press it again")

	# Handed the focus with no mouse button down (a Tab, a grab in code).
	plain.grab_focus()
	await _frames(2)
	_check(_focus() == null, "a button handed the focus with no click lets go at once (%s)" % _focus())

	# ── What is typed in keeps the keyboard, until it is done with ───────────
	_click(_mid(field))
	await _frames(3)
	_check(_focus() == field, "a text field clicked keeps the focus: it is typed in (%s)" % _focus())
	_key(KEY_ENTER)
	await _frames(2)
	_check(_focus() == null, "and lets go on Enter (%s)" % _focus())

	# ── A drop-down lets go when its menu closes ────────────────────────────
	_move(_mid(drop_down))
	_button(_mid(drop_down), true)
	await _frames(2)
	var menu: PopupMenu = drop_down.get_popup()
	_check(menu.visible, "a press on a drop-down opens its menu")
	menu.hide()
	await _frames(2)
	_check(_focus() == null, "the drop-down lets go when its menu closes (%s)" % _focus())
	_key(KEY_SPACE)
	await _frames(2)
	_check(not menu.visible, "and Space does not open the menu again")
	menu.hide()

	_click(_mid(colour))
	await _frames(2)
	var picker: Popup = colour.get_popup()
	_check(picker.visible and _focus() == null, "a click on a colour button opens its picker, and the button holds no focus (%s)" % _focus())
	picker.hide()
	await _frames(2)
	_check(_focus() == null, "nor when its picker closes (%s)" % _focus())

	# ── A number typed and not entered is taken ──────────────────────────────
	var number_field := number.get_line_edit()
	_click(_mid(number_field))
	await _frames(2)
	number_field.text = "5000"
	_check(_focus() == number_field and is_equal_approx(number.value, 100.0),
		"a number typed into a box is not the box's until it is entered (the box still holds %.0f)" % number.value)
	_click(_mid(send))
	await _frames(2)
	_check(is_equal_approx(read[0], 5000.0), "a button that takes no focus reads the number as typed (%.0f)" % read[0])
	_check(_focus() == null, "and the box has let go of the keyboard (%s)" % _focus())
	_click(_mid(number_field))
	await _frames(2)
	number_field.text = "250"
	_click(OPEN_GROUND)
	await _frames(2)
	_check(is_equal_approx(number.value, 250.0) and _focus() == null,
		"a press on open ground takes the typed number too, and frees the keyboard (%.0f, %s)" % [number.value, _focus()])

	# The box's own arrows: a press on one changes the number, and the box
	# does not keep the keyboard for it (the arrows hand the field the focus
	# without anything being typed, and the body takes no movement keys while
	# a text field has it).
	var before: float = number.value
	_click(number.get_global_rect().position + Vector2(number.size.x - 8.0, number.size.y * 0.25))
	await _frames(3)
	_check(number.value > before, "a press on the box's up arrow raises the number (%.0f to %.0f)" % [before, number.value])
	_check(_focus() == null, "and leaves the keyboard with the player (%s)" % _focus())
	# Typed and not entered, then an arrow: the step is from the number typed.
	_click(_mid(number_field))
	await _frames(2)
	number_field.text = "40"
	_click(number.get_global_rect().position + Vector2(number.size.x - 8.0, number.size.y * 0.25))
	await _frames(3)
	_check(is_equal_approx(number.value, 41.0) and _focus() == null,
		"a number typed and then stepped by the arrow steps from what was typed (%.0f)" % number.value)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
