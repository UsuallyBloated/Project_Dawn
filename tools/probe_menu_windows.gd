extends SceneTree
# Headless probe for the two windows a right-click menu opens: a chat
# window's settings and the socials (macros). Both used to be the engine's
# own pop-up dialogs. With the real HUD, the real chat manager, a hotbar and
# no server it checks:
#   - a chat window's menu is New Window, Settings and Delete, with Delete
#     off while there is one window, and the three old dialogs are gone;
#   - Settings opens the HUD's settings window on that chat window: its
#     name, a tick per kind of line as the window has them, and its look;
#   - nothing changes until Apply; Apply changes the name, what is shown and
#     the look together; an empty name is refused and changes nothing; the
#     text size keeps the chat window's own bounds;
#   - Show none and Show all tick every kind; the settings go when their
#     chat window is deleted and stay when another is; Escape closes them;
#   - the hotbar's menu opens the socials window on the library or to
#     choose for a slot, and only then offers "Put on Slot N";
#   - a new social is saved to the library and shown as a row with its first
#     line; choosing a row loads it; saving again changes it in place;
#   - the label holds six letters and a line holds a chat line;
#   - Put on Slot puts the chosen social on the slot and closes, a new
#     social saved while choosing goes straight on the slot, and a second
#     press on a row does the same only while choosing;
#   - Delete asks first: Keep keeps it, Delete takes it out of the library
#     and off the slot that held it;
#   - the help names the two things a line can stand for and no command the
#     game has not.
# What they look like is tools/shot_windows.gd --menus.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_menu_windows.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SOCIAL_SCENE := "res://scenes/social_window.tscn"
const HOTBAR_SCRIPT := "res://scripts/hotbar.gd"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const MENU_SETTINGS := 2
const HOTBAR_ASSIGN_SOCIAL := 2
const HOTBAR_MANAGE_SOCIALS := 4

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

func _piece(hud: Node, file: String) -> Node:
	for child in _hud_pieces(hud):
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == file:
			return child
	return null

# The HUD's pieces: its children, and the children of a bare layer it holds
# (the disconnect notice and the modal question each have one).
static func _hud_pieces(hud: Node) -> Array:
	var found: Array = []
	for child in hud.get_children():
		if child is CanvasLayer and child.get_script() == null:
			found.append_array(child.get_children())
		else:
			found.append(child)
	return found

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

func _menu_items(menu: PopupMenu) -> PackedStringArray:
	var out := PackedStringArray()
	for i in menu.item_count:
		if not menu.is_item_separator(i):
			out.append(menu.get_item_text(i))
	return out

func _run() -> void:
	root.size = SCREEN
	var hud = (load(HUD_SCENE) as PackedScene).instantiate()
	root.add_child(hud)
	var hotbar: CanvasLayer = (load(HOTBAR_SCRIPT) as GDScript).new()
	root.add_child(hotbar)
	await _frames(4)
	var manager: Node = root.get_node("/root/ChatWindowManager")
	var hotkeys: Node = root.get_node("/root/SocialHotkeys")
	var settings = _piece(hud, "chat_settings_window.gd")
	var socials = _piece(hud, "social_window.gd")
	var prompt = _piece(hud, "modal_prompt.gd")
	_check(settings != null and socials != null, "the HUD holds a chat settings window and a socials window")

	# ── A chat window's menu and its settings ──────────────────────────
	while manager.window_count() > 1:
		manager.delete_window(manager._windows[manager.window_count() - 1].window_id)
	var chat = manager.get_active_window()
	var menu: PopupMenu = manager._context_menu
	manager._on_window_context_menu_requested(chat.window_id, Vector2(300, 300))
	_check(_menu_items(menu) == PackedStringArray(["New Window", "Settings...", "Delete"]),
		"a chat window's menu is New Window, Settings and Delete %s" % [_menu_items(menu)])
	_check(menu.is_item_disabled(menu.get_item_index(5)), "Delete is off while there is one window")
	menu.hide()
	var dialogs := 0
	for child in manager.get_children():
		if child is AcceptDialog:
			dialogs += 1
	_check(dialogs == 0, "the engine's three dialogs are gone")

	var was_name: String = chat.window_name
	var was_filters: Dictionary = chat.filters.duplicate()
	var was_look := [chat.bg_alpha, chat.font_alpha, chat.font_size, chat.default_channel]
	chat.filters["shout"] = false
	manager._on_context_menu_selected(MENU_SETTINGS)
	await _frames(3)
	_check(settings.visible and settings.shown_window_id() == chat.window_id and settings.shown_name() == was_name,
		"Settings opens the settings window on that chat window (\"%s\")" % settings.shown_name())
	_check(settings.shown_pages() == PackedStringArray(["Shows", "Look"]), "with a page for what it shows and one for its look")
	var all_keys := true
	for key: String in chat.filters:
		all_keys = all_keys and settings.tick(key) != null and settings.tick(key).button_pressed == bool(chat.filters[key])
	_check(all_keys and not settings.tick("shout").button_pressed, "a tick per kind of line, set as the window has them")
	var look: Dictionary = settings.look_controls()
	_check(int(look["window"].value) == chat.bg_alpha and int(look["text"].value) == chat.font_alpha and int(look["size"].value) == chat.font_size,
		"and the window's own look")
	var chat_script: Dictionary = (chat.get_script() as Script).get_script_constant_map()
	_check(int(look["size"].min_value) == int(chat_script["FONT_SIZE_MIN"]) and int(look["size"].max_value) == int(chat_script["FONT_SIZE_MAX"])
		and int(look["text"].min_value) == int(chat_script["FONT_ALPHA_MIN"]),
		"the text size and the text's strength keep the chat window's own bounds")

	settings.name_field().text = "Battle"
	settings.tick("say").button_pressed = false
	look["window"].value = 40
	look["size"].value = 18
	look["channel"].selected = 2
	_check(chat.window_name == was_name and bool(chat.filters["say"]) and chat.bg_alpha == was_look[0] and chat.font_size == was_look[2],
		"nothing changes until Apply")
	settings.name_field().text = "   "
	settings.press_apply()
	_check(chat.window_name == was_name and bool(chat.filters["say"]) and settings.shown_said() == "The window needs a name.",
		"an empty name is refused and changes nothing (\"%s\")" % settings.shown_said())
	settings.name_field().text = "Battle"
	settings.press_apply()
	_check(chat.window_name == "Battle", "Apply changes the name")
	_check(not bool(chat.filters["say"]) and not bool(chat.filters["shout"]) and bool(chat.filters["loot"]), "what the window shows")
	_check(chat.bg_alpha == 40 and chat.font_size == 18 and chat.default_channel == String(chat_script["CHANNEL_KEYS"][2]),
		"and its look (%d%%, %d px, \"%s\")" % [chat.bg_alpha, chat.font_size, chat.default_channel])
	_check(settings.shown_said() == "Applied." and settings.visible, "and says so, staying open")
	settings.tick("loot").button_pressed = false
	_check(settings.shown_said() == "", "a change after Apply takes \"Applied.\" away: it is not applied yet")
	settings.tick("loot").button_pressed = true
	# A size typed and not entered (Apply takes no focus, so the field is
	# still being typed in when it is pressed).
	var size_field: LineEdit = look["size"].get_line_edit()
	size_field.grab_focus()
	size_field.edit()
	size_field.text = "20"
	settings.press_apply()
	_check(chat.font_size == 20, "a size typed and not entered is taken by Apply (%d px)" % chat.font_size)
	size_field.release_focus()
	# Enter in the name field applies and leaves the window open; the field
	# must then let go of the keyboard, or the body takes no movement keys.
	var name_field: LineEdit = settings.name_field()
	name_field.grab_focus()
	name_field.edit()
	_key(KEY_ENTER)
	await _frames(2)
	_check(settings.visible and settings.shown_said() == "Applied." and not name_field.has_focus()
		and root.gui_get_focus_owner() == null,
		"Enter in the name field applies, and the field lets go of the keyboard (the body moves again)")
	# A name from an older layout, longer than the field takes.
	var long_name := "Guild, group and tells only, please"
	manager.apply_settings(chat.window_id, {"name": long_name, "filters": chat.filters.duplicate(), "bg_alpha": chat.bg_alpha,
		"font_alpha": chat.font_alpha, "font_size": chat.font_size, "default_channel": chat.default_channel})
	manager.settings_requested.emit(chat)
	settings.look_controls()["window"].value = 55
	settings.press_apply()
	_check(chat.window_name == long_name and chat.bg_alpha == 55,
		"a name longer than the field is kept when something else is changed (\"%s\")" % chat.window_name)
	settings.get_node("Frame/Body/VBox/Pages/Shows/AllRow/NoneBtn").pressed.emit()
	var none_on := true
	for key: String in chat.filters:
		none_on = none_on and not settings.tick(key).button_pressed
	settings.get_node("Frame/Body/VBox/Pages/Shows/AllRow/AllBtn").pressed.emit()
	var all_on := true
	for key: String in chat.filters:
		all_on = all_on and settings.tick(key).button_pressed
	_check(none_on and all_on, "Show none and Show all tick every kind")

	var other = manager.new_window("Other")
	manager.delete_window(other.window_id)
	_check(settings.visible, "the settings stay when another chat window is deleted")
	_key(KEY_ESCAPE)
	_check(not settings.visible, "Escape closes them")
	var doomed = manager.new_window("Doomed")
	manager.settings_requested.emit(doomed)
	_check(settings.visible and settings.shown_name() == "Doomed", "they open on whichever window asks")
	manager.delete_window(doomed.window_id)
	_check(not settings.visible, "and go when their chat window is deleted")
	# Put the window back as it was (the layout is saved to a scratch file in
	# a tool run, but the manager is still this run's).
	manager.apply_settings(chat.window_id, {"name": was_name, "filters": was_filters, "bg_alpha": was_look[0],
		"font_alpha": was_look[1], "font_size": was_look[2], "default_channel": was_look[3]})

	# ── The socials ────────────────────────────────────────────────────
	hotkeys.library.clear()
	hotkeys.clear_slot(2)
	hotbar._on_ctx_menu_id(HOTBAR_MANAGE_SOCIALS)
	await _frames(3)
	_check(socials.visible and not socials.assign_button().visible, "Manage Socials opens the library with no slot to put one on")
	_check(socials.shown_rows().is_empty() and socials.delete_button().disabled, "an empty library has nothing to delete")
	_check(socials.shown_help().contains("%t") and socials.shown_help().contains("%n") and not socials.shown_help().contains("/attack"),
		"the help names what a line can stand for, and no command the game has not")
	_check(socials.label_field().max_length == 6 and socials.line_fields().size() == 5 and socials.line_fields()[0].max_length == 250,
		"the label holds six letters, and each of five lines a chat line")
	socials.press_new()
	socials.label_field().text = "Pull"
	socials.line_fields()[0].text = ""
	socials.line_fields()[1].text = "/say Incoming: %t"
	socials.press_save()
	await _frames(2)
	_check(hotkeys.library_list().size() == 1 and hotkeys.library_list()[0]["label"] == "Pull",
		"a new social is saved to the library")
	var list = socials.library_list()
	_check(socials.shown_rows() == PackedStringArray(["Pull"]) and list.row(0).shown_note() == "/say Incoming: %t" and list.selected == 0,
		"and shown as a row with its first line (\"%s\")" % list.row(0).shown_note())
	socials.line_fields()[2].text = "/pet attack"
	socials.press_save()
	_check(hotkeys.library_list().size() == 1 and hotkeys.library_list()[0]["lines"][2] == "/pet attack",
		"saving again changes it in place")
	socials.press_new()
	socials.label_field().text = ""
	socials.press_save()
	await _frames(2)
	_check(hotkeys.library_list().size() == 2 and hotkeys.library_list()[1]["label"] == "Macro", "a social with no label is called Macro")
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 0)
	_check(socials.label_field().text == "Pull" and socials.line_fields()[1].text == "/say Incoming: %t" and not socials.delete_button().disabled,
		"choosing a row loads it")
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 0)
	_check(socials.visible and String(hotkeys.get_slot(2).get("type", "")) == "empty",
		"a second press on a row does nothing while only looking after the library")
	# A text field that is being typed in takes the first Escape for itself
	# (it leaves the field), as every text field in the game does.
	socials.label_field().grab_focus()
	_key(KEY_ESCAPE)
	var after_first: bool = socials.visible
	_key(KEY_ESCAPE)
	_check(not socials.visible, "Escape closes the window (after leaving a text field: %s)" % after_first)

	hotbar._ctx_slot = 2
	hotbar._on_ctx_menu_id(HOTBAR_ASSIGN_SOCIAL)
	await _frames(3)
	_check(socials.visible and socials.assign_button().visible and socials.assign_button().text == "Put on Slot 3" and socials.assign_button().disabled,
		"Assign Social opens it to choose for the slot (\"%s\"), with nothing chosen yet" % socials.assign_button().text)
	_check(socials.shown_said().contains("slot 3"), "and says which slot (\"%s\")" % socials.shown_said())
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 0)
	_check(not socials.assign_button().disabled, "choosing a social makes it ready")
	socials.press_assign()
	var slot: Dictionary = hotkeys.get_slot(2)
	_check(not socials.visible and String(slot.get("type", "")) == "social" and String(slot.get("library_id", "")) == String(hotkeys.library_list()[0]["id"]),
		"Put on Slot puts it on the slot and closes")
	hotkeys.clear_slot(2)
	hotbar._on_ctx_menu_id(HOTBAR_ASSIGN_SOCIAL)
	await _frames(2)
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(not socials.visible and String(hotkeys.get_slot(2).get("library_id", "")) == String(hotkeys.library_list()[1]["id"]),
		"a second press on a row does the same while choosing")
	hotkeys.clear_slot(2)
	hotbar._on_ctx_menu_id(HOTBAR_ASSIGN_SOCIAL)
	await _frames(2)
	socials.press_new()
	socials.label_field().text = "Rest"
	socials.line_fields()[0].text = "/sit"
	socials.press_save()
	_check(not socials.visible and hotkeys.library_list().size() == 3
		and String(hotkeys.get_slot(2).get("library_id", "")) == String(hotkeys.library_list()[2]["id"]),
		"a new social saved while choosing goes straight on the slot")

	hotbar._on_ctx_menu_id(HOTBAR_MANAGE_SOCIALS)
	await _frames(2)
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 2)
	socials.press_delete()
	var question = prompt.question()
	_check(prompt.is_asking() and question.shown_text() == "Delete Rest?" and question.shown_answers() == ["Delete", "Keep"],
		"Delete asks first (\"%s\")" % question.shown_text())
	_check(question.shown_note().contains("every slot"), "and says it comes off the slots that hold it")
	question.answer(false)
	_check(hotkeys.library_list().size() == 3 and String(hotkeys.get_slot(2).get("type", "")) == "social", "Keep keeps it")
	socials.press_delete()
	question.answer(true)
	await _frames(2)
	_check(hotkeys.library_list().size() == 2 and String(hotkeys.get_slot(2).get("type", "")) == "empty",
		"Delete takes it out of the library and off its slot")
	_check(socials.shown_rows() == PackedStringArray(["Pull", "Macro"]) and socials.label_field().text == "" and socials.delete_button().disabled,
		"and the editor is cleared %s" % [socials.shown_rows()])
	_check(socials.shown_said() == "Choose a social to change it, or make a new one.",
		"and the line under the title says what the window is for again (\"%s\")" % socials.shown_said())
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 0)
	_check(socials.shown_said() == "Change Pull here, then Save.", "choosing a row says which social is being changed (\"%s\")" % socials.shown_said())

	# A long first line: the row shows its start, and the window keeps its size.
	var width_before: float = socials.size.x
	socials.line_fields()[0].text = "/say " + "a very long line of words that goes on and on ".repeat(5)
	socials.line_fields()[1].text = ""
	socials.press_save()
	await _frames(3)
	_check(list.row(0).shown_note().length() <= 29 and list.row(0).shown_note().ends_with("..."),
		"a long first line is shown by its start (\"%s\")" % list.row(0).shown_note())
	_check(is_equal_approx(socials.size.x, width_before) and socials.get_global_rect().end.x <= SCREEN.x,
		"and the window keeps its width (%d px; the whole line used to make it as wide as the line)" % int(socials.size.x))
	socials.visible = false

	# Put on Slot keeps what was typed, and means the page it was opened on.
	hotkeys.switch_bank(0)
	hotkeys.clear_slot(2)
	hotbar._ctx_slot = 2
	hotbar._on_ctx_menu_id(HOTBAR_ASSIGN_SOCIAL)
	await _frames(2)
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(socials.shown_said() == "Macro is chosen: put it on slot 3, or change it first.", "choosing for a slot says so (\"%s\")" % socials.shown_said())
	socials.line_fields()[3].text = "/stand"
	hotkeys.switch_bank(1)
	_check(socials.assign_button().text == "Put on Slot 3, Page 1",
		"with the hotbar turned to another page the button says which page it means (\"%s\")" % socials.assign_button().text)
	socials.press_assign()
	_check(hotkeys.library_list()[1]["lines"][3] == "/stand", "Put on Slot keeps a change typed and not saved (it used to throw it away)")
	_check(String(hotkeys.banks[0][2].get("library_id", "")) == String(hotkeys.library_list()[1]["id"])
		and String(hotkeys.banks[1][2].get("type", "")) == "empty",
		"and puts it on the page the window was opened from, not the page showing")
	hotkeys.switch_bank(0)
	hotkeys.clear_slot(2)
	hotkeys.library.clear()

	# ── A window closed before its first size had settled ──────────────
	# (two presses of its key in one slow frame): the place it was given came
	# from the unsettled size, so the next showing centres it afresh.
	var fresh = (load(SOCIAL_SCENE) as PackedScene).instantiate()
	hud.add_child(fresh)
	await _frames(1)
	fresh.open_library()
	fresh.visible = false
	await _frames(6)
	fresh.open_library()
	await _frames(6)
	var at: Rect2 = fresh.get_global_rect()
	_check(at.position.y >= 0.0 and at.end.y <= SCREEN.y and fresh.modulate.a == 1.0,
		"a window closed before its first size settled opens on the screen the next time (top at %d px)" % int(at.position.y))
	fresh.queue_free()

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
