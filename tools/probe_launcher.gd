extends SceneTree
# Headless probe for the launcher: the login, character and new-character
# views of scenes/login.tscn and the lobby that follows them. There is no
# server here; the probe hands the screens the messages a server would send
# and reads what they then show. It checks:
#   - the login view asks for a server, a user name and a hidden password,
#     says what is missing as a warning, and wears the build's stamp;
#   - an accepted login shows the characters as rows (the class's emblem,
#     the name, the level, race and class, the zone when the server names
#     one) with the first chosen, so Play is one press;
#   - one press chooses a character and a second soon after plays it; a
#     slow second press, or a press on another row, does not; an error from
#     the server gives Play back and is shown as a warning;
#   - the world token Play asked for hands the sky the server's time (its
#     season is counted from that), one nobody asked for does not, and an
#     empty one gives Play back;
#   - the chosen character stays chosen when the list comes again, the
#     first is chosen when it is gone, and an empty list says so with Play
#     and Delete off;
#   - Delete asks first (the old one deleted on the one press): Keep and
#     Escape send nothing, Delete says it is deleting;
#   - the new-character view shows the chosen race's and class's own
#     description and the class's emblem, every race and class has both,
#     and an empty name is refused before anything is sent;
#   - the panel is one size on the two character views and one width on all
#     three, and choosing a race or a class moves nothing; no text is under
#     14 px, no button is narrower than its words, nothing lies outside the
#     panel and nothing wears a hand-made box (whether the panel fits the
#     launcher's own canvas needs real text sizes, which a headless run has
#     not: tools/shot_windows.gd --login prints that);
#   - a tool run never writes the player's remembered server and user name;
#   - the lobby shows who is about to enter, offers Enter World only once
#     the world has answered, counts a refused login's wait down to "now",
#     and after any disconnect offers Quit and says to start the game again.
# What they look like is tools/shot_windows.gd --login.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_launcher.gd

const LOGIN_SCENE := "res://scenes/login.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"
const CHARACTER_DATA := "res://data/character_data.gd"
const PLAYER_CONFIG := "user://login.cfg"
const WATCHDOG_SECS := 60.0
const SMALLEST_TEXT := 14
const SERVER_TIME := 1800000000.0
const BOX_NAMES := ["panel", "normal", "hover", "pressed", "disabled", "focus", "fill", "background"]
const CHARACTERS := [
	{"id": 11, "name": "Brannock", "race": "Dwarf", "class": "Warrior", "level": 14, "zone": "Coldrun"},
	{"id": 12, "name": "Mirelle", "race": "Elf", "class": "Enchanter", "level": 20},
	{"id": 13, "name": "Fennric", "race": "Wood Elf", "class": "Beast Master", "level": 7},
]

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

# A left click at a point of the screen, as the engine delivers one.
func _click(p: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev, true)

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		root.push_input(ev)

# What the launcher has sent to this end of its socket since the last look.
func _heard(server_end: WebSocketPeer) -> Array:
	var out := []
	for i in 20:
		server_end.poll()
		while server_end.get_available_packet_count() > 0:
			out.append(NetProtocol.decode_auth(server_end.get_packet().get_string_from_utf8()))
		await process_frame
	return out

func _types(messages: Array) -> Array:
	return messages.map(func(m: Dictionary) -> String: return m["type"])

func _file_bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()

func _is_warning(label: Label) -> bool:
	return label.has_theme_color_override("font_color")

func _run() -> void:
	var data: Dictionary = (load(CHARACTER_DATA) as Script).get_script_constant_map()
	var races: Array = data["RACES"]
	var classes: Array = data["CLASSES"]
	var config_before := _file_bytes(PLAYER_CONFIG)

	var login = (load(LOGIN_SCENE) as PackedScene).instantiate()
	root.add_child(login)
	await _frames(6)
	var status: Label = login._status

	# ── The login view ─────────────────────────────────────────────────
	_check(login.shown_title() == "Log In", "the launcher opens on the login view")
	_check(login._login_view.visible and not login._char_select_view.visible and not login._char_create_view.visible,
		"one view is up at a time")
	_check(login._password_input.secret, "the password is typed hidden")
	_check(login.get_node("Backdrop").shown_stamp() != "", "the build's stamp is on the screen")
	_check(login.panel().modulate.a == 1.0, "the panel is shown once it has been laid out")
	login._password_input.text = ""
	login._on_login_pressed()
	_check(login.shown_status() == "Username and password required" and _is_warning(status),
		"a login with nothing typed says what is missing, as a warning")
	login._on_register_pressed()
	_check(login.shown_status() == "Username and password required", "so does a register")
	var login_size: Vector2 = login.panel().size

	# ── An accepted login ──────────────────────────────────────────────
	login._on_message({"type": "LoginOk", "session_token": "probe", "account_id": 7, "is_gm": false,
		"world_endpoint": "127.0.0.1:7777", "characters": CHARACTERS.duplicate(true)})
	await _frames(3)
	var list = login.character_list()
	_check(login.shown_title() == "Characters" and login._char_select_view.visible,
		"an accepted login shows the characters")
	_check(login.shown_status() == "" and not _is_warning(status), "and clears the status")
	_check(list.row_count() == 3, "a row for each character")
	var first = list.row(0)
	_check(first.shown_text() == "Brannock" and first.shown_note() == "Level 14 Dwarf Warrior",
		"a row names the character and its level, race and class (\"%s\", \"%s\")" % [first.shown_text(), first.shown_note()])
	_check(first.shown_right() == "Coldrun" and list.row(1).shown_right() == "",
		"with the zone at the right when the server names one")
	_check(first.has_picture() and list.row(1).has_picture() and list.row(2).has_picture(),
		"every row wears its class's emblem")
	_check(list.selected == 0 and login._selected_char_id == 11, "the first character is chosen")
	_check(not login._play_btn.disabled and not login._delete_btn.disabled, "so Play and Delete are ready")
	_check(list.has_focus(), "the list has the keyboard")
	_key(KEY_DOWN)
	_check(list.selected == 1 and login._selected_char_id == 12, "Down chooses the next character")
	_key(KEY_UP)
	_key(KEY_UP)
	_check(list.selected == 0 and login._selected_char_id == 11, "Up the one before, and stops at the first")
	_check(_file_bytes(PLAYER_CONFIG) == config_before, "a tool run does not write the player's remembered login")

	# ── Choosing and playing ───────────────────────────────────────────
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(list.selected == 1 and login._selected_char_id == 12 and not login._play_pending,
		"one press chooses a character and does not play it")
	login._last_pressed_ms -= 1000
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(not login._play_pending, "a slow second press does not play")
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 2)
	_check(login._selected_char_id == 13 and not login._play_pending, "nor does a press on another row")
	list._on_row_pressed(MOUSE_BUTTON_RIGHT, 2)
	_check(not login._play_pending, "nor a right press")
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(login._play_pending and login._selected_char_id == 12 and login._play_btn.disabled,
		"a second press soon after the first plays the character")
	_check(login.shown_status() == "Requesting world token...", "and says so (\"%s\")" % login.shown_status())
	login._on_message({"type": "Error", "code": "Busy", "msg": "try again"})
	_check(not login._play_pending and not login._play_btn.disabled, "an error from the server gives Play back")
	_check(login.shown_status() == "Error (Busy): try again" and _is_warning(status), "and is shown as a warning")
	list.grab_focus()
	_key(KEY_ENTER)
	_check(login._play_pending and login._play_char_id == 12, "Enter on the list plays the chosen character")
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 2)
	_check(login._play_char_id == 12 and login._selected_char_id == 13,
		"the world token is for the character Play was pressed on, whatever row is chosen before it comes")
	login._on_message({"type": "Error", "code": "Busy", "msg": "try again"})
	login._last_pressed_row = -1
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	_check(login._selected_char_id == 12 and not login._play_pending, "(the second character chosen again)")

	# ── The world token ────────────────────────────────────────────────
	# It carries the server's own time, which the sky counts its season from. (An
	# empty token goes no further than this screen.)
	var sky_clock: Node = root.get_node("/root/TimeOfDay")
	var token := {"type": "WorldConnectToken", "token_bytes": [], "world_endpoint": "127.0.0.1:7777",
		"expires_at_unix": SERVER_TIME}
	login._on_message(token)
	_check(sky_clock._server_unix == 0.0, "a world token nobody pressed Play for is let go by")
	login._on_play_pressed()
	login._on_message(token)
	_check(sky_clock._server_unix == SERVER_TIME, "the one Play asked for hands the sky the server's time")
	_check(login.shown_status() == "Server returned empty world token." and _is_warning(status) and not login._play_pending,
		"and an empty one is said to be, with Play ready again")
	login._set_status("")

	# ── The list comes again ───────────────────────────────────────────
	var reordered: Array = [CHARACTERS[2], CHARACTERS[1], CHARACTERS[0]]
	login._on_message({"type": "CharList", "characters": reordered.duplicate(true)})
	_check(login._selected_char_id == 12 and list.selected == 1 and list.row(1).shown_text() == "Mirelle",
		"the chosen character stays chosen when the list comes again")
	login._on_message({"type": "CharList", "characters": [CHARACTERS[0], CHARACTERS[2]]})
	_check(login._selected_char_id == 11 and list.selected == 0, "the first is chosen once the chosen one is gone")
	login._on_message({"type": "CharList", "characters": []})
	await _frames(2)
	_check(login._no_characters.visible and not list.visible, "an account with no characters is told so")
	_check(login._play_btn.disabled and login._delete_btn.disabled and login._selected_char_id == -1,
		"with Play and Delete off")
	login._on_delete_pressed()
	_check(not login.delete_prompt().is_asking(), "Delete with nobody chosen asks nothing")
	login._on_play_pressed()
	_check(not login._play_pending, "and Play with nobody chosen plays nothing")

	# ── Delete asks first ──────────────────────────────────────────────
	login._on_message({"type": "CharList", "characters": CHARACTERS.duplicate(true)})
	list._on_row_pressed(MOUSE_BUTTON_LEFT, 1)
	login._set_status("")
	login._on_delete_pressed()
	var prompt = login.delete_prompt()
	var question = prompt.question()
	_check(prompt.is_asking() and question.shown_title() == "Delete Character" and question.shown_text() == "Delete Mirelle?",
		"Delete asks first, by name (\"%s\")" % question.shown_text())
	_check(question.shown_note().contains("Level 20 Elf Enchanter") and question.shown_answers() == ["Delete", "Keep"],
		"the question says who it is and offers Delete and Keep")
	_check(login.shown_status() == "", "nothing is sent while it is asked")
	question.answer(false)
	_check(not prompt.is_asking() and login.shown_status() == "", "Keep sends nothing")
	login._on_delete_pressed()
	_key(KEY_ESCAPE)
	_check(not prompt.is_asking() and login.shown_status() == "", "Escape is Keep")
	login._on_delete_pressed()
	question.answer(true)
	_check(not prompt.is_asking() and login.shown_status() == "Deleting Mirelle...", "Delete says it is deleting")
	login._on_message({"type": "CharDeleted"})
	_check(login.shown_status() == "", "and the status clears when the server has done it")

	# ── A new character ────────────────────────────────────────────────
	await _frames(2)
	var select_size: Vector2 = login.panel().size
	login._on_create_pressed()
	await _frames(3)
	_check(login.shown_title() == "New Character" and login._char_create_view.visible, "Create opens the new-character view")
	_check(login.panel().size.is_equal_approx(select_size),
		"the panel is one size on the two character views (%s, %s)" % [select_size, login.panel().size])
	_check(is_equal_approx(login_size.x, select_size.x) and login_size.y < select_size.y,
		"and one width on the login view, which is as tall as its form (%s)" % login_size)
	var notes: Array = login.create_notes()
	_check(notes[0] == data["RACE_DATA"][races[0]]["desc"] and notes[1] == data["CLASS_DATA"][classes[0]]["desc"],
		"the view opens on the first race and class, each with its own description")
	var all_described := true
	var all_emblems := true
	var steady := true
	var cells: Array = login.class_cells()
	var all_named := true
	var one_lit := true
	var all_inside := true
	var panel_rect: Rect2 = login.panel().get_global_rect()
	for i in classes.size():
		_click(cells[i].get_global_rect().get_center())
		await process_frame
		all_described = all_described and login.create_notes()[1] == data["CLASS_DATA"][classes[i]]["desc"] and login.create_notes()[1] != ""
		all_emblems = all_emblems and cells[i].has_picture() and cells[i].tooltip_text == classes[i]
		all_named = all_named and login.chosen_class() == classes[i] and login._class_name.text == classes[i]
		var lit := 0
		for cell in cells:
			lit += 1 if cell._selected else 0
		one_lit = one_lit and lit == 1 and cells[i]._selected
		all_inside = all_inside and panel_rect.encloses(cells[i].get_global_rect())
		steady = steady and login.panel().size.is_equal_approx(select_size)
	for i in races.size():
		login._race_dropdown.select(i)
		login._race_dropdown.item_selected.emit(i)
		await process_frame
		all_described = all_described and login.create_notes()[0] == data["RACE_DATA"][races[i]]["desc"] and login.create_notes()[0] != ""
		steady = steady and login.panel().size.is_equal_approx(select_size)
	_check(all_described, "every race and class shows its own description")
	_check(all_emblems, "every class has a cell with its emblem and its name as the tooltip")
	_check(all_named, "a click on a cell chooses that class and names it beside the caption")
	_check(one_lit, "the chosen cell is lit, and no other")
	_check(all_inside, "every cell of the grid lies inside the panel")
	# The arrow keys walk the grid once it has the keyboard, and the cell
	# they reach is the class chosen.
	_click(cells[0].get_global_rect().get_center())
	await process_frame
	_key(KEY_RIGHT)
	await process_frame
	_check(login.chosen_class() == classes[1], "with the grid holding the keyboard, Right chooses the next class (%s)" % login.chosen_class())
	_key(KEY_DOWN)
	await process_frame
	_check(login.chosen_class() == classes[1 + login._class_grid.columns],
		"and Down the class in the row below (%s)" % login.chosen_class())
	# The grid is one stop for Tab: tabbing through the view never changes
	# the class. (Held on the top row's last cell, as far from the buttons as
	# the grid goes, so the cell nearest a button is another class.)
	var held: int = login._class_grid.columns - 1
	_click(cells[held].get_global_rect().get_center())
	await process_frame
	var tab_on: Control = cells[held].find_next_valid_focus()
	var tab_back: Control = cells[held].find_prev_valid_focus()
	_check(tab_on == login._confirm_create_btn and tab_back == login._race_dropdown,
		"Tab from a class goes on to Create and Shift+Tab back to the race, not to the next class (%s, %s)" % [tab_on.name, tab_back.name])
	_check(login._race_dropdown.find_next_valid_focus() == cells[held] and login._confirm_create_btn.find_prev_valid_focus() == cells[held],
		"and Tab into the grid, from either side, lands on the class already chosen")
	_check(login._race_dropdown.find_valid_focus_neighbor(SIDE_BOTTOM) == cells[held]
			and login._confirm_create_btn.find_valid_focus_neighbor(SIDE_TOP) == cells[held]
			and login._cancel_create_btn.find_valid_focus_neighbor(SIDE_TOP) == cells[held],
		"so do the arrows: Down from the race and Up from either button land on it, not on the cell nearest")
	_key(KEY_TAB)
	await process_frame
	_check(root.gui_get_focus_owner() == login._confirm_create_btn and login.chosen_class() == classes[held],
		"pressed, Tab leaves the grid with the class still chosen (%s)" % login.chosen_class())
	_key(KEY_UP)
	await process_frame
	_check(root.gui_get_focus_owner() == cells[held] and login.chosen_class() == classes[held],
		"and Up from Create comes back to that class, still chosen (%s)" % login.chosen_class())
	_check(steady, "choosing a race or a class moves nothing")
	_check(login._race_dropdown.item_count == races.size() and cells.size() == classes.size(),
		"the lists are the game's own races and classes (%d, %d)" % [login._race_dropdown.item_count, cells.size()])
	# What Create would send is what the view shows as chosen.
	login._race_dropdown.select(3)
	login._race_dropdown.item_selected.emit(3)
	_click(cells[7].get_global_rect().get_center())
	await process_frame
	var request: Dictionary = login.create_request("Tovin")
	_check(request["name"] == "Tovin" and request["race"] == races[3] and request["class"] == classes[7]
			and login._class_name.text == classes[7],
		"Create asks for the race and the class the view shows (%s %s)" % [request["race"], request["class"]])
	login._name_input.text = "   "
	login._on_confirm_create_pressed()
	_check(login.shown_status() == "Name required" and _is_warning(status), "an empty name is refused before anything is sent")
	login._on_cancel_create_pressed()
	_check(login.shown_title() == "Characters" and login.shown_status() == "", "Cancel goes back and clears the status")
	login._on_create_pressed()
	_check(login._name_input.text == "" and login._race_dropdown.selected == 0 and login.chosen_class() == classes[0],
		"the view opens fresh each time")
	login._name_input.text = "Tovin"
	login._on_confirm_create_pressed()
	_check(login._create_pending and login._confirm_create_btn.disabled,
		"Create takes one press: it is off until the server has answered")
	login._on_message({"type": "Error", "code": "NameTaken", "msg": "that name is taken"})
	_check(not login._create_pending and not login._confirm_create_btn.disabled, "a refusal gives Create back")
	login._on_confirm_create_pressed()
	var before_create: int = login._selected_char_id
	login._on_message({"type": "CharCreated", "char_id": 13})
	_check(login.shown_title() == "Characters", "a character made goes back to the list")
	_check(before_create != 13 and login._selected_char_id == 13 and not login._play_btn.disabled and not login._create_pending,
		"and is the one Play enters, before the new list has even come")
	login._on_message({"type": "CharList", "characters": CHARACTERS.duplicate(true)})
	await _frames(2)
	_check(list.selected == 2 and list.row(2).shown_text() == "Fennric" and login._selected_char_id == 13,
		"the new character is the chosen row when the list comes (it used to stay on the one chosen before)")

	# ── Nothing small, cut, outside the panel or hand-made ─────────────
	var wrong := ""
	for view: Control in [login._login_view, login._char_select_view, login._char_create_view]:
		login._show_view(view, login.shown_title())
		await _frames(2)
		wrong += _judge(login.panel())
	_check(wrong == "", "in every view: no text under %d px, no button narrower than its words, nothing outside the panel, no hand-made box %s" % [SMALLEST_TEXT, wrong])

	# ── A dropped connection ───────────────────────────────────────────
	login._show_char_select()
	login._on_play_pressed()
	login._on_delete_pressed()
	_check(login._play_pending and login.delete_prompt().is_asking(), "(Play is out and the delete question is up)")
	login._on_ws_disconnected(true)
	_check(not login.delete_prompt().is_asking(), "a dropped connection takes the delete question down")
	_check(not login._play_pending, "and ends the wait for a world token")
	_check(login.shown_title() == "Log In" and login.shown_status() == "Connection lost. Please log in again." and _is_warning(status),
		"a dropped connection goes back to the login view and says why")
	login._on_message({"type": "LoginOk", "session_token": "probe", "account_id": 7, "is_gm": false,
		"world_endpoint": "127.0.0.1:7777", "characters": CHARACTERS.duplicate(true)})
	_check(not login._play_btn.disabled, "Play is ready again after the next login (it used to stay off for good)")
	login._on_logout_pressed()
	login._set_status("Connecting to probe...")
	login._awaiting_reply = true
	login._on_ws_disconnected(true)
	_check(login.shown_status() == "Connection lost. Please try again." and _is_warning(status),
		"a socket that closes with a login unanswered says so (the Connecting line used to stay)")
	login._set_status("Logged out.")
	login._on_ws_disconnected(true)
	_check(login.shown_status() == "Logged out.", "one that closes with nothing asked says nothing")

	# ── A try that waits for its answer ────────────────────────────────
	# The socket stays open after a wrong password, so the next try goes out
	# at once, and says so in the place of the last one's error.
	var door := TCPServer.new()
	door.listen(0, "127.0.0.1")
	var server_end := WebSocketPeer.new()
	login._server_input.text = "127.0.0.1:%d" % door.get_local_port()
	login._username_input.text = "probe"
	login._password_input.text = "probe-password"
	login._on_login_pressed()
	var auth: Node = root.get_node("/root/AuthClient")
	for i in 300:
		if door.is_connection_available():
			server_end.accept_stream(door.take_connection())
		server_end.poll()
		if auth.is_open():
			break
		await process_frame
	_check(auth.is_open(), "(the socket is open)")
	for pair in [[login._on_login_pressed, "Logging in..."], [login._on_register_pressed, "Creating the account..."]]:
		login._on_message({"type": "Error", "code": "AuthFailed", "msg": "wrong name or password"})
		_check(_is_warning(status), "(the last one's error stands there)")
		(pair[0] as Callable).call()
		_check(login.shown_status() == pair[1] and not _is_warning(status),
			"the next try says that it waits (\"%s\")" % login.shown_status())

	# One request at a time: a press before the answer sends nothing, so it uses
	# up no try at the password, and a new account is logged in to with the
	# password that was typed for it.
	await _heard(server_end)
	login._on_message({"type": "Error", "code": "NameTaken", "msg": "taken"})
	for pressed: Callable in [login._on_register_pressed, login._on_login_pressed, login._on_register_pressed]:
		pressed.call()
	var out := await _heard(server_end)
	_check(out.size() == 1 and out[0]["type"] == "Register", "three presses before the answer are one request: %s" % [_types(out)])
	var here: String = login._server_input.text
	login._server_input.text = ""
	login._username_input.text = "mistyped"
	login._on_login_pressed()
	login._server_input.text = here
	login._on_message({"type": "RegisterOk", "account_id": 5})
	login._on_login_pressed()
	out = await _heard(server_end)
	_check(out.size() == 1 and out[0]["type"] == "Login" and out[0]["username"] == "probe" and out[0]["password"] == "probe-password",
		"the new account is logged in to with what was typed for it, once, whatever the fields read since: %s" % [_types(out)])
	login._asked_at_msec -= login.GIVES_WAY_MSEC
	login._username_input.text = "second"
	login._on_login_pressed()
	var first_end := server_end
	server_end = WebSocketPeer.new()
	for i in 300:
		if door.is_connection_available():
			server_end.accept_stream(door.take_connection())
		server_end.poll()
		if auth.is_open():
			break
		await process_frame
	out = await _heard(server_end)
	_check(out.size() == 1 and out[0]["username"] == "second", "one that is never answered does not hold the next for good: %s" % [_types(out)])
	first_end.poll()
	if first_end.get_ready_state() == WebSocketPeer.STATE_OPEN:
		first_end.send_text(NetProtocol.encode_auth({"type": "LoginOk", "session_token": "late", "account_id": 5, "characters": []}))
	await _heard(first_end)
	_check(login._session_token == "", "and what comes for it late is not taken for the next one's answer")
	login._on_message({"type": "RegisterOk", "account_id": 5})
	out = await _heard(server_end)
	_check(out.is_empty(), "nor does a late answer log in beside it: %s" % [_types(out)])

	# The field names another server: the press goes there and does not wait for
	# the first one's answer. With the field empty it goes nowhere, not even to the
	# server that is being connected to.
	var other_door := TCPServer.new()
	other_door.listen(0, "127.0.0.1")
	login._server_input.text = "127.0.0.1:%d" % other_door.get_local_port()
	login._username_input.text = "elsewhere"
	login._on_login_pressed()
	_check(login.shown_status().begins_with("Connecting to"), "another server is not kept waiting (\"%s\")" % login.shown_status())
	login._server_input.text = ""
	login._username_input.text = "nowhere"
	login._on_login_pressed()
	_check(login.shown_status() == "Server host required", "with no server named it says so")
	var other_end := WebSocketPeer.new()
	for i in 300:
		if other_door.is_connection_available():
			other_end.accept_stream(other_door.take_connection())
		other_end.poll()
		if auth.is_open():
			break
		await process_frame
	out = await _heard(other_end)
	_check(out.size() == 1 and out[0]["username"] == "elsewhere", "and what was typed for no server is sent to none: %s" % [_types(out)])

	# Whoever was logged in is greeted and remembered, with the server they are
	# on, whatever the fields read by the time the answer comes.
	var there := "127.0.0.1:%d" % other_door.get_local_port()
	login._on_message({"type": "LoginOk", "session_token": "probe", "account_id": 7, "is_gm": false,
		"world_endpoint": "127.0.0.1:1", "characters": []})
	var kept := ConfigFile.new()
	kept.load(ToolRun.path(PLAYER_CONFIG))
	var remembered := [kept.get_value("login", "last_username", ""), kept.get_value("server", "host", "")]
	_check(login._welcome_label.text == "Welcome, elsewhere" and remembered == ["elsewhere", there],
		"the one who logged in is greeted (\"%s\") and remembered %s" % [login._welcome_label.text, remembered])
	auth.disconnect_now()
	_check(_file_bytes(PLAYER_CONFIG) == config_before, "the player's remembered login is as it was")
	login.queue_free()
	await _frames(2)

	# ── The lobby ──────────────────────────────────────────────────────
	var net: Node = root.get_node("/root/Net")
	var stats: Node = root.get_node("/root/PlayerStats")
	var lobby = (load(LOBBY_SCENE) as PackedScene).instantiate()
	root.add_child(lobby)
	await _frames(3)
	var lobby_status: Label = lobby.status_label
	var quit_btn: Button = lobby.get_node("%QuitButton")
	_check(lobby.shown_title() == "Enter World" and lobby_status.text == "Connecting to the world...",
		"the lobby waits for the world (\"%s\")" % lobby_status.text)
	_check(not lobby.enter_world_btn.visible and quit_btn.visible, "with Quit and no Enter World yet")
	_check(lobby.get_node("Backdrop").shown_stamp() != "", "the build's stamp is on this screen too")
	net._own_name = "Brannock"
	net._own_race = "Dwarf"
	net._own_class = "Warrior"
	net._own_level = 14
	lobby._on_app_connected(1)
	await _frames(2)
	_check(lobby.shown_character() == ["Brannock", "Level 14 Dwarf Warrior", true],
		"once the world answers it shows who is about to enter %s" % [lobby.shown_character()])
	_check(lobby.enter_world_btn.visible and lobby_status.text == "Connected. Press Enter World to begin." and not _is_warning(lobby_status),
		"and offers Enter World")
	_check(stats.player_name == "Brannock" and stats.level == 14, "the character the server sent is the one the game holds")
	_check(lobby.shown_hint() == "", "no restart hint while connected")
	net._kick_retry_at_msec = Time.get_ticks_msec() + 26500
	lobby._on_app_disconnected("That character is still in the world. You can try again in about 27s.")
	_check(lobby_status.text == "Disconnected: That character is still in the world. You can log in again in 27 s." and _is_warning(lobby_status),
		"a refused login counts its wait down (\"%s\")" % lobby_status.text)
	_check(not lobby.enter_world_btn.visible and quit_btn.visible and lobby.shown_hint() != "",
		"with Enter World gone, Quit there, and the word to start the game again")
	_check(lobby.is_processing(), "the countdown ticks")
	net._kick_retry_at_msec = Time.get_ticks_msec() + 1500
	lobby._process(0.0)
	_check(lobby_status.text.ends_with("You can log in again in 2 s."), "and follows the time (\"%s\")" % lobby_status.text)
	net._kick_retry_at_msec = Time.get_ticks_msec() - 10
	lobby._process(0.0)
	_check(lobby_status.text.ends_with("You can log in again now.") and not lobby.is_processing(),
		"down to now, where it stops (\"%s\")" % lobby_status.text)
	net._kick_retry_at_msec = 0
	lobby._on_app_disconnected("Your account has been banned.")
	_check(lobby_status.text == "Disconnected: Your account has been banned." and not lobby.is_processing(),
		"a later drop with no time shows the reason as the server wrote it")
	await _frames(2)
	var lobby_wrong := _judge(lobby.panel())
	_check(lobby_wrong == "", "the lobby keeps the same four rules %s" % lobby_wrong)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)

# The rules every window is held to (tools/check_window_fit.gd), for a
# launcher panel: what is wrong with it, or "".
func _judge(panel: Control) -> String:
	var wrong := ""
	var rect := panel.get_global_rect().grow(0.5)
	for pair in _visible_controls(panel, false):
		var c: Control = pair[0]
		var where := " [%s]" % panel.get_path_to(c)
		if (c is Label and (c as Label).text != "") or c is Button or c is LineEdit:
			if c.get_theme_font_size("font_size") < SMALLEST_TEXT:
				wrong += where + " small text"
		if c is Button and (c as Button).text != "" and c.size.x + 0.5 < c.get_combined_minimum_size().x:
			wrong += where + " narrower than its words"
		if not pair[1] and c.size.x > 0.0 and c.size.y > 0.0 and not rect.encloses(c.get_global_rect()):
			wrong += where + " outside the panel"
		for box in BOX_NAMES:
			if c.has_theme_stylebox_override(box) and c.get_theme_stylebox(box) is StyleBoxFlat:
				wrong += where + " a hand-made box"
	return wrong

# Every visible control under `node`, each with whether a scroll area clips
# it (what a list scrolls out of sight is the list's business).
func _visible_controls(node: Node, clipped: bool) -> Array:
	var out: Array = []
	for c in node.get_children():
		if c is Control and (c as Control).visible:
			out.append([c, clipped])
			out.append_array(_visible_controls(c, clipped or c is ScrollContainer))
	return out
