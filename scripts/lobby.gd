extends Control

# The lobby: the screen between the login screen's Play and the world. Net is
# already connecting by the time it loads (login.gd hands the world token over
# in process); this scene waits for the app-layer ConnectOk, applies the
# server's character to PlayerStats, shows who is about to enter (the class's
# emblem, the name, the level, race and class as the server has them) and then
# Enter World. A drop before Enter World shows the reason and, for a kick that
# named one, a live relogin countdown.
#
# The frame is scenes/lobby.tscn, on the launcher's backdrop like the login
# screen. There is no way back to the login screen from here yet (the session
# lives in that scene), so the way out is Quit.

const GAME_SCENE := "res://scenes/world.tscn"
const TITLE := "Enter World"
const CONNECTING := "Connecting to the world..."
const READY := "Connected. Press Enter World to begin."
# Under a disconnect: the launcher cannot log in again without a restart.
const RESTART_HINT := "Close the game and start it again to log back in."
# Room kept for the status, so a long reason does not resize the panel much.
const STATUS_LINES := 2

@onready var _header: WindowHeader = $Panel/Frame/Header
@onready var _emblem: TextureRect = $Panel/Frame/Body/VBox/Character/Well/Emblem
@onready var _name: Label = $Panel/Frame/Body/VBox/Character/Words/Name
@onready var _line: Label = $Panel/Frame/Body/VBox/Character/Words/Line
@onready var _hint: Label = $Panel/Frame/Body/VBox/Hint
@onready var status_label: Label = %StatusLabel
@onready var enter_world_btn: Button = %EnterWorldButton

func _ready() -> void:
	# The countdown's _process runs only while a kick's relogin time ticks.
	set_process(false)
	_header.title = TITLE
	_hint.text = RESTART_HINT
	var font := status_label.get_theme_font("font")
	var line := font.get_height(status_label.get_theme_font_size("font_size"))
	status_label.custom_minimum_size.y = line * STATUS_LINES + status_label.get_theme_constant("line_spacing") * (STATUS_LINES - 1)
	enter_world_btn.visible = false
	_set_status(CONNECTING)
	Net.app_connected.connect(_on_app_connected)
	Net.app_disconnected.connect(_on_app_disconnected)
	# The Net autoload runs _ready before scenes load, so the app-layer
	# Connect handshake may already have completed by the time we get here.
	if Net.is_app_ready():
		_on_app_connected(Net.get_player_id())

func _on_app_connected(_player_id: int) -> void:
	# Initialize PlayerStats from the server-authoritative identity carried
	# in ConnectOk. Without this the character lands in world.tscn with no
	# class set — no spells, no skills, default base stats. Race/class/level
	# come from the DB-loaded CharacterSpawn on the server side.
	var cls := Net.get_own_class()
	var race := Net.get_own_race()
	var lvl := Net.get_own_level()
	var pname := Net.get_own_name()
	if cls != "" and race != "":
		PlayerStats.player_name = pname
		PlayerStats.apply_character(race, cls, lvl)
		_emblem.texture = Glyphs.class_emblem(cls)
		_name.text = pname
		_line.text = "Level %d %s %s" % [lvl, race, cls]
	_set_status(READY)
	_hint.visible = false
	enter_world_btn.visible = true
	# Enter or Space goes in.
	enter_world_btn.grab_focus()

func _on_app_disconnected(reason: String) -> void:
	enter_world_btn.visible = false
	_hint.visible = true
	_disconnect_reason = reason
	_show_disconnect()

# The status line: what is happening, or (as a warning) why it stopped.
func _set_status(text: String, warning: bool = false) -> void:
	status_label.text = text
	if warning:
		status_label.add_theme_color_override("font_color", UITheme.palette_colour("warning"))
	else:
		status_label.remove_theme_color_override("font_color")

# The live relogin countdown. When the kick named a time (a duplicate login
# refused while the old body lingers), the server's one-shot "You can try again
# in about Ns." is replaced by a line that ticks down to "now"; with no time,
# the reason shows as the server wrote it.
var _disconnect_reason := ""
var _countdown_shown := -2

func _show_disconnect() -> void:
	var remaining := Net.get_kick_retry_remaining()
	_countdown_shown = remaining
	if remaining < 0:
		_set_status("Disconnected: %s" % _disconnect_reason, true)
		set_process(false)
		return
	var reason := _strip_server_retry(_disconnect_reason)
	if remaining > 0:
		_set_status("Disconnected: %s You can log in again in %d s." % [reason, remaining], true)
		set_process(true)
	else:
		_set_status("Disconnected: %s You can log in again now." % reason, true)
		set_process(false)

# Drop the server's own "about Ns" sentence, which the live line replaces.
# Matched on its exact wording (tick.rs, the duplicate-login refusal); if the
# wording ever changes, the old sentence simply stays beside the countdown.
func _strip_server_retry(reason: String) -> String:
	var re := RegEx.new()
	re.compile(" You can try again in about \\d+s\\.")
	return re.sub(reason, "")

func _process(_delta: float) -> void:
	if Net.get_kick_retry_remaining() != _countdown_shown:
		_show_disconnect()

func _on_enter_world_pressed() -> void:
	# Track 4 follow-up E: tell the server we've left the lobby. Server
	# gates EntitySpawn / Position fan-out on this so other players don't
	# see our static body while we're still on the Enter World screen.
	# Idempotent server-side; safe even if app_disconnect / reconnect
	# replays this path.
	if Net.is_app_ready():
		Net.send_enter_world()
	get_tree().change_scene_to_file(GAME_SCENE)

# Quit tells the server first when there is a connection to tell (the same
# clean leave as the game's own Quit). The character has not entered the
# world from here, and the server lets nothing act on one that has not.
func _on_quit_pressed() -> void:
	Net.leave_session()
	get_tree().quit()

# What the lobby shows (the probes read these).
func shown_title() -> String:
	return _header.title

func shown_character() -> Array:
	return [_name.text, _line.text, _emblem.texture != null]

func shown_hint() -> String:
	return _hint.text if _hint.visible else ""

func panel() -> Control:
	return $Panel as Control
