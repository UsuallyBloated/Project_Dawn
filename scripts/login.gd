extends Control

# The launcher: login, character select and character creation, three views
# in one framed panel at the right of the screen, over the launcher's
# backdrop. The frame is scenes/login.tscn; this script owns the flow.
#
# This is the standalone launcher folded into the game client, so a tester
# runs ONE executable:
#   * Race and class come from `CharacterData` (the client's canonical
#     lists), with each one's description under its drop-down.
#   * On Play the renet ConnectToken is handed to `Net` IN PROCESS
#     (`Net.start_with_token`) instead of being written to a tempfile and
#     passed to a second executable over CLI args. That keeps the session
#     token out of the command line, which any other process can read.
#
# After a successful handoff we change to the LOBBY scene rather than straight
# into the world: the lobby owns the ConnectOk -> `apply_character` step
# (which must run before the world loads, or the character arrives with no
# class and default stats) and the Enter World button.
#
# The server decides everything here (the account, the list, whether a name
# is taken): the screen sends what was typed and shows what comes back.

const CONFIG_PATH := "user://login.cfg"
const DEFAULT_AUTH_HOST := "127.0.0.1:8765"
const LOBBY_SCENE := "res://scenes/lobby.tscn"

# Startup window size (playtest 2026-09-22: the game opened at the full
# 1920x1080 design viewport times the OS display scale — the project's
# window_width/height_override settings are ignored in the exported build,
# a Godot quirk — so the size is applied in code where it cannot be ignored).
# The canvas_items stretch keeps the UI rendering at the design resolution.
const STARTUP_WINDOW_SIZE := Vector2i(1280, 720)

# Launcher-flow UI scale (login, char select/create, and the lobby, which
# inherits it). Deliberately SEPARATE from the in-game scale: hud.gd applies
# the player's saved UI scale (GameSettings.apply_ui_scale) when the world
# loads (user call, 2026-09-23). Turn this dial without touching the HUD.
const LOGIN_UI_SCALE := 1.6

# What the title rail reads on each view.
const TITLE_LOGIN := "Log In"
const TITLE_SELECT := "Characters"
const TITLE_CREATE := "New Character"
# The character list shows this many rows before it scrolls.
const LIST_ROWS := 5
# Room kept under the views for two lines of status, so the panel does not
# change size when a message appears.
const STATUS_LINES := 2
# How many frames the panel may wait for its first layout.
const LAYOUT_FRAMES := 4
# Two presses on one character within this long are a double click: Play.
const DOUBLE_CLICK_MS := 400
# The side of one cell of the class grid (nine across fit the panel).
const CLASS_CELL := 44.0
# How long a press of Log In or Register gives way to one that has no answer yet.
# An answer takes seconds at the worst; a press after this is sent all the same,
# by a socket of its own.
const GIVES_WAY_MSEC := 20000
# The question asked before a character is deleted.
const DELETE_TITLE := "Delete Character"
const DELETE_ASK := "Delete %s?"
const DELETE_NOTE := "Level %d %s %s. The character is removed from your account."
const DELETE_YES := "Delete"
const DELETE_NO := "Keep"

# Session state
var _session_token := ""
var _account_id := -1
var _is_gm := false
var _world_endpoint := ""
var _username := ""
var _characters: Array = []  # Array of CharacterSummary dicts
var _selected_char_id := -1

# Connection helpers
var _pending_msg: Dictionary = {}
# The login that follows a Register once it is answered, with the name and the
# password that were typed for it, whatever the fields read by then.
var _login_to_follow: Dictionary = {}
# The name in the request that is out: whose login it is when it is answered,
# and so the name that is greeted and remembered.
var _asked_as := ""
var _play_pending := false   # Play clicked, awaiting WorldConnectToken
# The character the world token was asked for: the hand-over names this one,
# whatever row is chosen by the time the token arrives.
var _play_char_id := -1
# A new character has been asked for and not yet answered: a second press of
# Create sends nothing.
var _create_pending := false
# A login or register is out and unanswered: a socket that closes now is a
# lost connection the player must be told of, and another press waits.
var _awaiting_reply := false
var _asked_at_msec := 0
# The server the socket is open to. The Server field can be edited while a
# socket to another server is still open; the request then goes to the server
# the field names, never to the old one.
var _connected_host := ""

@onready var _header: WindowHeader = $Panel/Frame/Header
@onready var _views: Control = $Panel/Frame/Body/VBox/Views
@onready var _status: Label = $Panel/Frame/Body/VBox/Status
@onready var _prompt: ModalPrompt = $Prompt

@onready var _login_view: Control = $Panel/Frame/Body/VBox/Views/LoginView
@onready var _server_input: LineEdit = $Panel/Frame/Body/VBox/Views/LoginView/Server
@onready var _username_input: LineEdit = $Panel/Frame/Body/VBox/Views/LoginView/Username
@onready var _password_input: LineEdit = $Panel/Frame/Body/VBox/Views/LoginView/Password
@onready var _login_btn: Button = $Panel/Frame/Body/VBox/Views/LoginView/Buttons/LoginBtn
@onready var _register_btn: Button = $Panel/Frame/Body/VBox/Views/LoginView/Buttons/RegisterBtn

@onready var _char_select_view: Control = $Panel/Frame/Body/VBox/Views/SelectView
@onready var _welcome_label: Label = $Panel/Frame/Body/VBox/Views/SelectView/Welcome
@onready var _char_list: UIRowList = $Panel/Frame/Body/VBox/Views/SelectView/List
@onready var _no_characters: Label = $Panel/Frame/Body/VBox/Views/SelectView/Empty
@onready var _play_btn: Button = $Panel/Frame/Body/VBox/Views/SelectView/Buttons/PlayBtn
@onready var _create_btn: Button = $Panel/Frame/Body/VBox/Views/SelectView/Buttons/CreateBtn
@onready var _delete_btn: Button = $Panel/Frame/Body/VBox/Views/SelectView/Buttons/DeleteBtn
@onready var _logout_btn: Button = $Panel/Frame/Body/VBox/Views/SelectView/Buttons/LogoutBtn

@onready var _char_create_view: Control = $Panel/Frame/Body/VBox/Views/CreateView
@onready var _name_input: LineEdit = $Panel/Frame/Body/VBox/Views/CreateView/Name
@onready var _race_dropdown: OptionButton = $Panel/Frame/Body/VBox/Views/CreateView/Race
@onready var _race_note: Label = $Panel/Frame/Body/VBox/Views/CreateView/RaceNote
@onready var _class_name: Label = $Panel/Frame/Body/VBox/Views/CreateView/ClassRow/ClassName
@onready var _class_grid: GridContainer = $Panel/Frame/Body/VBox/Views/CreateView/ClassGrid
@onready var _class_note: Label = $Panel/Frame/Body/VBox/Views/CreateView/ClassNote
@onready var _confirm_create_btn: Button = $Panel/Frame/Body/VBox/Views/CreateView/Buttons/CreateBtn
@onready var _cancel_create_btn: Button = $Panel/Frame/Body/VBox/Views/CreateView/Buttons/CancelBtn

# The view that is up, and the height the two character views share (0 until
# the panel has been laid out once).
var _current_view: Control
var _character_views_height := 0.0
# The class grid's cells, in the order of CharacterData.CLASSES, and which
# of them is chosen.
var _class_cells: Array[UISlot] = []
var _class_index := 0
# The row last pressed in the character list and when, to tell a double click.
var _last_pressed_row := -1
var _last_pressed_ms := 0

# ─── Lifecycle ───────────────────────────────────────────────────────

func _ready() -> void:
	_apply_startup_window_size()
	# (The build's stamp is the backdrop's, so it is on screen on every path
	# through here, the hand-over below included.)
	# Backward compatibility: the standalone launcher is retired, but if someone
	# still runs it, it starts a world session from CLI args in Net's _ready
	# before this scene loads. Showing a login form on top of a live session
	# would be nonsense, so hand straight over to the lobby.
	if Net.has_world_session():
		call_deferred("_goto_lobby")
		return
	AuthClient.connected.connect(_on_ws_connected)
	AuthClient.disconnected.connect(_on_ws_disconnected)
	AuthClient.connection_failed.connect(_on_ws_failed)
	AuthClient.message_received.connect(_on_message)
	_wire_login_view()
	_wire_char_select_view()
	_wire_char_create_view()
	_load_config()
	_show_login()
	_steady_the_panel()

func _load_config() -> void:
	var cfg := ConfigFile.new()
	var ok := cfg.load(CONFIG_PATH) == OK
	_server_input.text = cfg.get_value("server", "host", DEFAULT_AUTH_HOST) if ok else DEFAULT_AUTH_HOST
	_username_input.text = cfg.get_value("login", "last_username", "") if ok else ""

# A tool run (a probe that plays a login through, a screenshot) reads the
# player's file as the game does and never writes it.
#
# What is remembered is the login that went through. The fields can be edited
# while it is out, and a name mistyped there met its player the next time.
func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("server", "host", _connected_host)
	cfg.set_value("login", "last_username", _username)
	cfg.save(ToolRun.path(CONFIG_PATH))

# ─── The views ──────────────────────────────────────────────────────

func _wire_login_view() -> void:
	_username_input.text_submitted.connect(func(_text: String) -> void: _password_input.grab_focus())
	_password_input.text_submitted.connect(_on_password_submitted)
	_login_btn.pressed.connect(_on_login_pressed)
	_register_btn.pressed.connect(_on_register_pressed)

func _wire_char_select_view() -> void:
	_char_list.set_visible_rows(LIST_ROWS)
	_no_characters.custom_minimum_size.y = _char_list.custom_minimum_size.y
	_char_list.keyboard = true
	_char_list.row_chosen.connect(_on_char_selected)
	_char_list.row_pressed.connect(_on_char_row_pressed)
	_char_list.row_activated.connect(func(_index: int) -> void: _on_play_pressed())
	_play_btn.pressed.connect(_on_play_pressed)
	_create_btn.pressed.connect(_on_create_pressed)
	_delete_btn.pressed.connect(_on_delete_pressed)
	_logout_btn.pressed.connect(_on_logout_pressed)

func _wire_char_create_view() -> void:
	for r in CharacterData.RACES:
		_race_dropdown.add_item(r)
	_build_class_grid()
	_race_dropdown.item_selected.connect(func(_index: int) -> void: _show_create_notes())
	_name_input.text_submitted.connect(func(_text: String) -> void: _on_confirm_create_pressed())
	_confirm_create_btn.pressed.connect(_on_confirm_create_pressed)
	_cancel_create_btn.pressed.connect(_on_cancel_create_pressed)

# The class is chosen from a grid of the emblems, one cell a class: a click on
# a cell chooses it, and so do the arrow keys once the grid has the keyboard
# (Tab reaches it after the race). The chosen cell is lit and its class is
# named beside the caption; Enter on the grid is Create, as in the name field.
# The grid is one stop for Tab, as a group of radio buttons is: Tab from any
# cell goes on to Create and Shift+Tab back to the race, and the keyboard
# coming INTO the grid (Tab from either side, Down from the race, Up from
# the buttons) lands on the class already chosen (choose_class), so moving
# through the view never changes the class. (A cell takes the class when it
# takes the keyboard, so Tab walking cell by cell would have left the last
# one chosen on the way to Create, and the first on the way back to the
# name; and Up from Create would have chosen whichever cell stood over it.)
func _build_class_grid() -> void:
	for i in CharacterData.CLASSES.size():
		var cls: String = CharacterData.CLASSES[i]
		var cell := UISlot.new()
		cell.custom_minimum_size = Vector2(CLASS_CELL, CLASS_CELL)
		cell.show_entry(Glyphs.class_emblem(cls))
		cell.tooltip_text = cls
		cell.focus_mode = Control.FOCUS_ALL
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.gui_input.connect(_on_class_cell_input.bind(i))
		cell.focus_entered.connect(choose_class.bind(i))
		_class_grid.add_child(cell)
		_class_cells.append(cell)
	for cell in _class_cells:
		cell.focus_next = cell.get_path_to(_confirm_create_btn)
		cell.focus_previous = cell.get_path_to(_race_dropdown)

func _on_class_cell_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		choose_class(index)
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		_on_confirm_create_pressed()
		_class_cells[index].accept_event()

func choose_class(index: int) -> void:
	_class_index = index
	for i in _class_cells.size():
		_class_cells[i].set_selected(i == index)
	var chosen := _class_cells[index]
	_race_dropdown.focus_next = _race_dropdown.get_path_to(chosen)
	_race_dropdown.focus_neighbor_bottom = _race_dropdown.get_path_to(chosen)
	_confirm_create_btn.focus_previous = _confirm_create_btn.get_path_to(chosen)
	for button: Button in [_confirm_create_btn, _cancel_create_btn]:
		button.focus_neighbor_top = button.get_path_to(chosen)
	_show_create_notes()

# The class chosen, and the grid's cells in the order of the game's classes.
func chosen_class() -> String:
	return CharacterData.CLASSES[_class_index]

func class_cells() -> Array[UISlot]:
	return _class_cells

# The panel keeps one width whatever view is up, and the two character views
# keep one height (the list takes the room the new character's notes need),
# so going between them moves nothing; the login view is as tall as its form.
# Each note keeps the height of the longest description it will ever hold, so
# choosing a race moves nothing either. The notes wrap at the width the
# layout gives them, which is known once the panel has been laid out; it
# stays unseen for that one frame.
func _steady_the_panel() -> void:
	var shown := panel()
	shown.modulate.a = 0.0
	for i in LAYOUT_FRAMES:
		await get_tree().process_frame
		if _views.size.x > 0.0:
			break
	var widest := 0.0
	for view: Control in _all_views():
		widest = maxf(widest, view.get_combined_minimum_size().x)
	_views.custom_minimum_size.x = widest
	var wrap_width := maxf(_views.size.x, widest)
	_race_note.custom_minimum_size.y = _tallest_note(_race_note, CharacterData.RACES.map(_race_text), wrap_width)
	_class_note.custom_minimum_size.y = _tallest_note(_class_note, CharacterData.CLASSES.map(_class_text), wrap_width)
	_status.custom_minimum_size.y = _lines_height(_status, STATUS_LINES)
	_character_views_height = maxf(_char_select_view.get_combined_minimum_size().y,
		_char_create_view.get_combined_minimum_size().y)
	_show_view(_current_view, _header.title)
	shown.modulate.a = 1.0

func _all_views() -> Array[Control]:
	return [_login_view, _char_select_view, _char_create_view]

# How tall a label is with this many lines of its own type.
func _lines_height(label: Label, lines: int) -> float:
	var font := label.get_theme_font("font")
	var line := font.get_height(label.get_theme_font_size("font_size"))
	return line * lines + label.get_theme_constant("line_spacing") * maxi(lines - 1, 0)

# The height the tallest of these texts needs in a label this wide.
func _tallest_note(label: Label, texts: Array, width: float) -> float:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var line := font.get_height(font_size)
	var most := 1
	for text: String in texts:
		var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
		most = maxi(most, int(ceil(height / line - 0.01)))
	return _lines_height(label, most)

func _race_text(race: String) -> String:
	return String(CharacterData.RACE_DATA.get(race, {}).get("desc", ""))

func _class_text(cls: String) -> String:
	return String(CharacterData.CLASS_DATA.get(cls, {}).get("desc", ""))

# The chosen race's and class's descriptions, and the class's name.
func _show_create_notes() -> void:
	var race: String = CharacterData.RACES[_race_dropdown.selected]
	var cls: String = chosen_class()
	_race_note.text = _race_text(race)
	_class_note.text = _class_text(cls)
	_class_name.text = cls

# ─── View switching ──────────────────────────────────────────────────

func _show_view(view: Control, title: String) -> void:
	_current_view = view
	for each: Control in _all_views():
		each.visible = each == view
	_views.custom_minimum_size.y = 0.0 if view == _login_view else _character_views_height
	_header.title = title

func _show_login() -> void:
	_show_view(_login_view, TITLE_LOGIN)
	# The name is remembered between launches, so the password is what is
	# usually typed next.
	(_password_input if _username_input.text != "" else _username_input).grab_focus()

func _show_char_select() -> void:
	_show_view(_char_select_view, TITLE_SELECT)
	_refresh_char_list()
	_focus_char_list()

# The list takes the keyboard (Up and Down choose, Enter plays); with no
# characters the Create button does.
func _focus_char_list() -> void:
	if _char_list.visible:
		_char_list.grab_focus()
	else:
		_create_btn.grab_focus()

func _show_char_create() -> void:
	_show_view(_char_create_view, TITLE_CREATE)
	_end_create()
	_name_input.text = ""
	_race_dropdown.selected = 0
	choose_class(0)
	_set_status("")
	_name_input.grab_focus()

# A row per character: the class's emblem, the name, and under it the level,
# race and class; the zone the character is in at the right, when the server
# names one. The character chosen before stays chosen while it still exists;
# with none chosen the first is, so one press of Play is enough for the
# usual case of one character.
func _refresh_char_list() -> void:
	_welcome_label.text = "Welcome, %s" % _username
	var rows: Array = []
	var chosen := -1
	for i in _characters.size():
		var ch: Dictionary = _characters[i]
		var zone_v: Variant = ch.get("zone", null)
		rows.append({
			"picture": Glyphs.class_emblem(str(ch["class"])),
			"text": str(ch["name"]),
			"note": "Level %d %s %s" % [int(ch.get("level", 1)), ch["race"], ch["class"]],
			"right": str(zone_v) if zone_v != null and typeof(zone_v) == TYPE_STRING else "",
		})
		if int(ch["id"]) == _selected_char_id:
			chosen = i
	if chosen < 0 and not rows.is_empty():
		chosen = 0
	_char_list.set_rows(rows)
	_char_list.selected = chosen
	_char_list.visible = not rows.is_empty()
	_no_characters.visible = rows.is_empty()
	_last_pressed_row = -1
	_on_char_selected(chosen)
	# A character chosen by the launcher (the one just made) may be below the
	# rows that show; the rows have their places once the list is laid out.
	_char_list.reveal.call_deferred(chosen)

# The line under the views: what the launcher is doing, or (as a warning)
# what went wrong.
func _set_status(text: String, warning: bool = false) -> void:
	_status.text = text
	if warning:
		_status.add_theme_color_override("font_color", UITheme.palette_colour("warning"))
	else:
		_status.remove_theme_color_override("font_color")

# ─── Connection orchestration ────────────────────────────────────────

func _send_or_queue(msg: Dictionary, login_to_follow: Dictionary = {}) -> void:
	var host := _server_input.text.strip_edges()
	if host == "":
		_set_status("Server host required", true)
		return
	_login_to_follow = login_to_follow
	_asked_as = str(msg.get("username", _asked_as))
	# (One that has no answer yet is given up, and its socket with it: the
	# answer, come late, was taken for this one's, under this one's name.)
	if AuthClient.is_open() and host == _connected_host and not _awaiting_reply:
		_await_reply()
		# The answer may take a few seconds (the server looks at so many
		# passwords at a time), and until it comes the last one's error would
		# go on standing here.
		var logs_in: bool = msg["type"] == NetProtocol.AUTH_LOGIN
		_set_status("Logging in..." if logs_in else "Creating the account...")
		AuthClient.send_msg(msg)
		return
	_pending_msg = msg
	_set_status("Connecting to %s..." % host)
	_await_reply()
	_connected_host = host
	if not AuthClient.connect_to("ws://%s" % host):
		_awaiting_reply = false
		_connected_host = ""
		_set_status("Failed to start connection", true)

func _await_reply() -> void:
	_awaiting_reply = true
	_asked_at_msec = Time.get_ticks_msec()

# The server the field names still owes an answer. Another press now would only
# use up another try at the password.
func _still_waiting() -> bool:
	return _awaiting_reply and AuthClient.is_open() \
		and _server_input.text.strip_edges() == _connected_host \
		and Time.get_ticks_msec() - _asked_at_msec < GIVES_WAY_MSEC

func _on_ws_connected() -> void:
	if _pending_msg.is_empty():
		return
	AuthClient.send_msg(_pending_msg)
	_pending_msg = {}

# The socket closed. Whatever was waiting on it is over: a Play, a Create, a
# question about a delete. With a session it was dropped by the server, and
# the player logs in again; with a login out and unanswered they are told,
# where the "Connecting..." line used to stay for good.
func _on_ws_disconnected(_was_open: bool) -> void:
	var unanswered := _awaiting_reply
	_pending_msg = {}
	_login_to_follow = {}
	_awaiting_reply = false
	_connected_host = ""
	_play_pending = false
	_end_create()
	_prompt.withdraw()
	if _session_token != "":
		_session_token = ""
		_characters.clear()
		_set_status("Connection lost. Please log in again.", true)
		_show_login()
	elif unanswered:
		_set_status("Connection lost. Please try again.", true)

func _on_ws_failed(reason: String) -> void:
	_pending_msg = {}
	_login_to_follow = {}
	_awaiting_reply = false
	_connected_host = ""
	_set_status("Connection failed: %s" % reason, true)

func _on_message(msg: Dictionary) -> void:
	var t: String = str(msg.get("type", ""))
	_awaiting_reply = false
	match t:
		NetProtocol.AUTH_REGISTER_OK:
			_account_id = int(msg.get("account_id", -1))
			_set_status("Account created. Logging in...")
			_await_reply()
			# (None to send where a Log In was pressed since, which is out.)
			if not _login_to_follow.is_empty():
				AuthClient.send_msg(_login_to_follow)
		NetProtocol.AUTH_LOGIN_OK:
			_session_token = str(msg.get("session_token", ""))
			_account_id = int(msg.get("account_id", -1))
			_is_gm = bool(msg.get("is_gm", false))
			# Seed Net's copy early so the char-select screen could use it. The
			# AUTHORITATIVE value now arrives on the world handshake (ConnectOk,
			# PD_W0026), which fires on every path into the world including ones
			# that skip this screen entirely — this line alone was why a GM who
			# reached the world another way saw no Test Panel.
			Net.set_is_gm(_is_gm)
			_world_endpoint = str(msg.get("world_endpoint", ""))
			_username = _asked_as
			_characters = msg.get("characters", []) as Array
			_login_to_follow = {}
			_save_config()
			_set_status("")
			_show_char_select()
		NetProtocol.AUTH_CHAR_LIST:
			_characters = msg.get("characters", []) as Array
			_refresh_char_list()
		NetProtocol.AUTH_CHAR_CREATED:
			# The new character is the chosen one, so the list that follows
			# shows it chosen and Play enters it. (The list on screen is still
			# the old one, and the launcher used to leave the character chosen
			# before in place: one press of Play then entered the wrong one.)
			_end_create()
			_selected_char_id = int(msg.get("char_id", _selected_char_id))
			AuthClient.send_msg(NetProtocol.make_char_list(_session_token))
			_set_status("")
			_show_view(_char_select_view, TITLE_SELECT)
			_play_btn.disabled = _selected_char_id < 0
			_focus_char_list()
		NetProtocol.AUTH_CHAR_DELETED:
			AuthClient.send_msg(NetProtocol.make_char_list(_session_token))
			_set_status("")
		NetProtocol.AUTH_LOGOUT_OK:
			_session_token = ""
			_characters.clear()
			_play_pending = false
			AuthClient.disconnect_now()
			_show_login()
			_set_status("Logged out.")
		NetProtocol.AUTH_WORLD_CONNECT_TOKEN:
			_handle_world_connect_token(msg)
		NetProtocol.AUTH_ERROR:
			var code: String = str(msg.get("code", ""))
			var emsg: String = str(msg.get("msg", ""))
			if _play_pending:
				# RequestWorldToken failed — re-enable Play so user can retry.
				_play_pending = false
				_play_btn.disabled = (_selected_char_id < 0)
			_end_create()
			_set_status("Error (%s): %s" % [code, emsg], true)
		_:
			_set_status("Unknown message: %s" % t, true)

# ─── Button handlers ─────────────────────────────────────────────────

func _on_login_pressed() -> void:
	if _still_waiting():
		return
	var u := _username_input.text.strip_edges()
	var p := _password_input.text
	if u == "" or p == "":
		_set_status("Username and password required", true)
		return
	_send_or_queue(NetProtocol.make_login(u, p))

func _on_register_pressed() -> void:
	if _still_waiting():
		return
	var u := _username_input.text.strip_edges()
	var p := _password_input.text
	if u == "" or p == "":
		_set_status("Username and password required", true)
		return
	_send_or_queue(NetProtocol.make_register(u, p), NetProtocol.make_login(u, p))

func _on_password_submitted(_text: String) -> void:
	_on_login_pressed()

func _goto_lobby() -> void:
	get_tree().change_scene_to_file(LOBBY_SCENE)

func _on_logout_pressed() -> void:
	if _session_token != "" and AuthClient.is_open():
		AuthClient.send_msg(NetProtocol.make_logout(_session_token))
	else:
		_session_token = ""
		_characters.clear()
		_play_pending = false
		AuthClient.disconnect_now()
		_show_login()

func _on_create_pressed() -> void:
	_show_char_create()

# One request at a time: a double click on Create used to send two, and the
# second came back "name taken" beside the character the first had made.
func _on_confirm_create_pressed() -> void:
	if _create_pending:
		return
	var char_name := _name_input.text.strip_edges()
	if char_name == "":
		_set_status("Name required", true)
		return
	_create_pending = true
	_confirm_create_btn.disabled = true
	AuthClient.send_msg(create_request(char_name))

# What Create asks the server for: this name, with the race and the class
# the view shows as chosen.
func create_request(char_name: String) -> Dictionary:
	return NetProtocol.make_char_create(_session_token, char_name,
		CharacterData.RACES[_race_dropdown.selected], chosen_class())

# The new character was answered (made, or refused), or the view is opened
# afresh: Create takes a press again.
func _end_create() -> void:
	_create_pending = false
	_confirm_create_btn.disabled = false

func _on_cancel_create_pressed() -> void:
	_set_status("")
	_show_char_select()

# Delete asks first: the screen dims until the question is answered, and Keep
# (or Escape) sends nothing. It used to send the delete on the one press.
func _on_delete_pressed() -> void:
	var ch := _selected_character()
	if ch.is_empty():
		return
	var char_id := int(ch["id"])
	_prompt.ask(DELETE_TITLE, DELETE_ASK % ch["name"], DELETE_YES, DELETE_NO,
		_send_delete.bind(char_id, str(ch["name"])), Callable(),
		DELETE_NOTE % [int(ch.get("level", 1)), ch["race"], ch["class"]])

func _send_delete(char_id: int, char_name: String) -> void:
	_set_status("Deleting %s..." % char_name)
	AuthClient.send_msg(NetProtocol.make_char_delete(_session_token, char_id))

# The character the list has chosen, or {} with none.
func _selected_character() -> Dictionary:
	for ch in _characters:
		if int(ch["id"]) == _selected_char_id:
			return ch
	return {}

func _on_char_selected(idx: int) -> void:
	if idx < 0 or idx >= _characters.size():
		_selected_char_id = -1
		_play_btn.disabled = true
		_delete_btn.disabled = true
		return
	_selected_char_id = int(_characters[idx]["id"])
	_play_btn.disabled = _play_pending
	_delete_btn.disabled = false

# A second press on the same character soon after the first is Play.
func _on_char_row_pressed(idx: int, button: MouseButton) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	var now := Time.get_ticks_msec()
	if idx == _last_pressed_row and now - _last_pressed_ms <= DOUBLE_CLICK_MS:
		_last_pressed_row = -1
		_on_char_selected(idx)
		_on_play_pressed()
		return
	_last_pressed_row = idx
	_last_pressed_ms = now

func _on_play_pressed() -> void:
	if _selected_char_id < 0 or _play_pending:
		return
	_play_pending = true
	_play_char_id = _selected_char_id
	_play_btn.disabled = true
	_set_status("Requesting world token...")
	AuthClient.send_msg(NetProtocol.make_request_world_token(
		_session_token, _play_char_id))

# WorldConnectToken arrived. Hand the bytes straight to `Net` in process and
# move to the lobby, which drives ConnectOk -> apply_character -> Enter World.
# The token has a ~30 s server-side TTL, so a slow first launch (shader compile,
# antivirus scan) can still expire it; the user can press Play again.
func _handle_world_connect_token(msg: Dictionary) -> void:
	if not _play_pending:
		# Stray reply (e.g. Play canceled) — ignore.
		return
	_play_pending = false
	_play_btn.disabled = (_selected_char_id < 0)
	# The token's end is the server's own time and half a minute: near enough for a
	# sky that counts days of twenty.
	TimeOfDay.server_time_is(float(str(msg.get("expires_at_unix", 0))))

	var token_arr: Variant = msg.get("token_bytes", null)
	var token_bytes := NetProtocol.decode_world_token_bytes(token_arr)
	if token_bytes.is_empty():
		_set_status("Server returned empty world token.", true)
		return

	var endpoint := str(msg.get("world_endpoint", _world_endpoint))
	if endpoint == "":
		_set_status("Server omitted world_endpoint in WorldConnectToken.", true)
		return

	if not Net.start_with_token(
			token_bytes, _session_token, _play_char_id,
			endpoint, NetProtocol.CLIENT_VERSION):
		_set_status("Could not start the world connection. Press Play to retry.", true)
		return

	get_tree().change_scene_to_file(LOBBY_SCENE)


# Shrink and center the OS window once, at boot (the login screen is the
# first scene). Skipped when already fullscreen/maximized so a player's own
# window choice on later scene changes is never fought.
func _apply_startup_window_size() -> void:
	var win := get_window()
	if win == null:
		return
	win.content_scale_factor = LOGIN_UI_SCALE
	if win.mode != Window.MODE_WINDOWED:
		return
	win.size = STARTUP_WINDOW_SIZE
	var screen_rect := DisplayServer.screen_get_usable_rect(win.current_screen)
	win.position = screen_rect.position + (screen_rect.size - win.size) / 2

# ─── For the probes ───────────────────────────────────────────────────

# The view that is up, by its title; the status line; the panel.
func shown_title() -> String:
	return _header.title

func shown_status() -> String:
	return _status.text

func panel() -> Control:
	return $Panel as Control

func character_list() -> UIRowList:
	return _char_list

func delete_prompt() -> ModalPrompt:
	return _prompt

func create_notes() -> Array:
	return [_race_note.text, _class_note.text]
