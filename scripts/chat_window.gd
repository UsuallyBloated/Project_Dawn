extends DraggablePanel
class_name ChatWindow

# Per-window chat output panel. Subscribes to CombatLog.line_added and
# gates each line through `filters` (a per-window MsgType allow-list)
# before rendering. The chat input bar at the bottom is owned by this
# window — pressing Enter focuses the active window's input.

signal window_renamed(id: int, new_name: String)
signal close_requested(id: int)
signal context_menu_requested(id: int, screen_pos: Vector2)
signal focus_requested(id: int)
signal text_submitted(id: int, text: String)
# Emitted when the user finishes dragging this window. Manager decides
# whether the drop position falls on another window's title/tab strip
# and should trigger a dock-merge, or whether to leave the window where
# it landed.
signal drag_ended(id: int, drop_pos: Vector2)
# Emitted when the user finishes sizing this window, by an edge or by the
# grip, so the manager can save the size (a drag's place is saved the same
# way; without this a new size lasted only until a quit that was not clean).
signal resize_ended(id: int)
# A tab button inside this window's strip wants to activate a peer in
# the same group.
signal tab_activated(target_id: int)
# A tab button was dragged outside its strip — manager undocks that tab
# into a new floating window at drop_pos.
signal tab_dragged_out(member_id: int, drop_pos: Vector2)

const MAX_LINES   := 200

# The window's parts sit inside the kit's frame: a strip at the top (the
# window's name, or its group's tabs), the lines under it, and the entry at
# the foot, where the chat line is typed.
const FRAME_PAD     := Vector2(20.0, 16.0)
const STRIP_H       := 34.0
const ENTRY_H       := 38.0
const PART_GAP      := 6.0
const STRIP_FONT_SZ := 14
const ENTRY_FONT_SZ := 15

# The layout a saved window was laid out for. A window saved for the thin
# frame of before Rime Iron (no number) is grown once to the size this frame
# needs (ChatWindowManager), or it would open three lines tall.
const LAYOUT_FRAME := 2

const BG_ALPHA_DEFAULT   := 80
const FONT_ALPHA_DEFAULT := 100
const FONT_SIZE_DEFAULT  := 15
const FONT_SIZE_MIN      := 9
const FONT_SIZE_MAX      := 21
const FONT_ALPHA_MIN     := 10

# Channel keys for the "default channel" dropdown: the channel the chat line
# starts on (and returns to when the setting changes). Empty string means Say.
# The line itself is sticky (ChatChannel): typing `/shout ` moves it to Shout
# until another channel command moves it again.
const CHANNEL_KEYS: Array[String] = ["", "say", "shout", "ooc", "group"]
const CHANNEL_LABELS: Dictionary = {
	"":      "Default (Say)",
	"say":   "Say",
	"shout": "Shout",
	"ooc":   "OOC",
	"group": "Group",
}
const C_DMG_OUT  := Color(0.95, 0.78, 0.25)
const C_CRIT     := Color(1.00, 0.92, 0.30)
const C_DMG_IN   := Color(0.90, 0.30, 0.25)
const C_HEAL     := Color(0.35, 0.90, 0.45)
const C_INFO     := Color(0.70, 0.65, 0.55)
const C_LEVEL    := Color(0.60, 0.85, 1.00)
const C_LOOT     := Color(0.55, 0.90, 0.55)
const C_EVADE    := Color(0.55, 0.75, 0.95)
const C_SAY      := Color(1.00, 1.00, 1.00)
const C_SHOUT    := Color(1.00, 0.75, 0.20)
const C_OOC      := Color(0.30, 0.85, 0.70)
const C_TELL_OUT := Color(0.90, 0.55, 1.00)
const C_TELL_IN  := Color(1.00, 0.70, 1.00)
const C_GROUP    := Color(0.45, 0.80, 1.00)
const C_PET_OUT  := Color(0.78, 0.95, 0.40)
const C_PET_IN   := Color(0.85, 0.55, 0.25)

var window_id: int = 0
var window_name: String = "Chat"
# Per-window MsgType filter set. Keys are FILTER_KEYS values; values are
# bool. Missing keys default to enabled so that layouts saved before
# chunk 2 still show everything on load.
var filters: Dictionary = {}

# Per-window display settings (chunk 3). All persisted alongside layout.
var bg_alpha: int = BG_ALPHA_DEFAULT
var font_alpha: int = FONT_ALPHA_DEFAULT
var font_size: int = FONT_SIZE_DEFAULT
# The channel the chat line starts on (CHANNEL_KEYS; empty = Say).
var default_channel: String = ""
# The chat line's current channel and, for a tell, who it goes to. Sticky:
# kept across lines until a channel command (typed, pasted or TAB) moves it.
var _line_channel: String = ChatChannel.SAY
var _line_target: String = ""

# Tab-docking group ID. 0 sentinel = "not assigned yet" (manager sets
# it on creation). Windows sharing a group_id render as tabs in the
# active member; non-active members are hidden but kept in the tree so
# their message history and per-window state survive tab switches.
var group_id: int = 0
# True for the currently visible tab in this window's group; the only
# member whose scroll, input, and back-button are shown. Solo windows
# (group of 1) are always active.
var is_active_tab: bool = true

var _title_bar: Control = null
var _title_label: Label = null
var _tab_strip: HBoxContainer = null
var _scroll: ScrollContainer = null
var _msg_vbox: VBoxContainer = null
var _back_btn: Button = null
var _entry: PanelContainer = null
var _chat_input: LineEdit = null
var _channel_label: Label = null
var _grip: ResizeGrip = null
var _auto_scroll: bool = true

# Drag tracking for tab buttons. A tab Button receives mouse-down,
# motion, and release — we use motion-distance to distinguish a click
# (activate) from a drag (potential undock).
const _TAB_DRAG_THRESHOLD := 8.0
var _tab_drag_member_id: int = 0
var _tab_drag_start_pos: Vector2 = Vector2.ZERO
var _tab_dragging: bool = false

# Filter keys used in the `filters` dict and persisted to settings.cfg.
# Index of each entry MUST match the corresponding `CombatLog.MsgType`
# enum value — that's how `_filter_key_for(type)` resolves an incoming
# line's type to its filter key. Strings (not ints) are persisted so
# settings.cfg stays human-readable and survives enum reorderings IF
# this array is reordered to match.
const FILTER_KEYS: Array[String] = [
	"damage_out",     # MsgType.DAMAGE_OUT
	"damage_in",      # MsgType.DAMAGE_IN
	"heal",           # MsgType.HEAL
	"info",           # MsgType.INFO
	"level_up",       # MsgType.LEVEL_UP
	"loot",           # MsgType.LOOT
	"evade",          # MsgType.EVADE
	"say",            # MsgType.SAY
	"shout",          # MsgType.SHOUT
	"ooc",            # MsgType.OOC
	"tell_out",       # MsgType.TELL_OUT
	"tell_in",        # MsgType.TELL_IN
	"group_chat",     # MsgType.GROUP_CHAT
	"crit",           # MsgType.CRIT
	"pet_damage_out", # MsgType.PET_DAMAGE_OUT
	"pet_damage_in",  # MsgType.PET_DAMAGE_IN
]

static func default_filters() -> Dictionary:
	var d: Dictionary = {}
	for key in FILTER_KEYS:
		d[key] = true
	return d

func _ready() -> void:
	theme_type_variation = &"ChatFrame"
	_apply_panel_style()
	if filters.is_empty():
		filters = default_filters()
	_build_title_bar()
	_build_tab_strip()
	_build_scroll()
	_build_back_button()
	_build_chat_input()
	_apply_input_placeholder()
	CombatLog.line_added.connect(add_line)

# The frame is the kit's; the player's "background" setting is how solid it
# is drawn (the lines, the tabs and the entry stay as they are).
func _apply_panel_style() -> void:
	self_modulate = Color(1.0, 1.0, 1.0, float(bg_alpha) / 100.0)

# The strip at the top of the frame: the title sits in it, or the tabs.
func _place_in_strip(c: Control) -> void:
	c.anchor_left = 0.0; c.anchor_right = 1.0
	c.anchor_top = 0.0; c.anchor_bottom = 0.0
	c.offset_left = FRAME_PAD.x; c.offset_right = -FRAME_PAD.x
	c.offset_top = FRAME_PAD.y; c.offset_bottom = FRAME_PAD.y + STRIP_H

func _build_title_bar() -> void:
	# A window on its own shows its name on one plate across the strip, in
	# the look of a selected tab; in a group the tab strip takes its place.
	# Presses fall through it to the window, which drags by them.
	_title_bar = Control.new()
	_place_in_strip(_title_bar)
	_title_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_bar)

	var plate := PanelContainer.new()
	plate.theme_type_variation = &"ChatTitle"
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_bar.add_child(plate)

	_title_label = Label.new()
	_title_label.text = window_name
	_title_label.add_theme_font_size_override("font_size", STRIP_FONT_SZ)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_title_label)

func _build_tab_strip() -> void:
	# The same strip as the title; show one or the other.
	_tab_strip = HBoxContainer.new()
	_place_in_strip(_tab_strip)
	_tab_strip.add_theme_constant_override("separation", 3)
	_tab_strip.visible = false
	add_child(_tab_strip)

func _build_scroll() -> void:
	_scroll = ScrollContainer.new()
	_scroll.anchor_left = 0.0; _scroll.anchor_right = 1.0
	_scroll.anchor_top = 0.0; _scroll.anchor_bottom = 1.0
	_scroll.offset_left = FRAME_PAD.x + 2.0; _scroll.offset_right = -FRAME_PAD.x
	_scroll.offset_top = FRAME_PAD.y + STRIP_H + PART_GAP
	_scroll.offset_bottom = -(FRAME_PAD.y + ENTRY_H + PART_GAP)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_scroll)

	_msg_vbox = VBoxContainer.new()
	_msg_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg_vbox.add_theme_constant_override("separation", 1)
	_scroll.add_child(_msg_vbox)

	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_value_changed)

func _build_back_button() -> void:
	# Shown while the lines are scrolled up: one press returns to the newest.
	_back_btn = Button.new()
	_back_btn.text = "Latest"
	_back_btn.tooltip_text = "Back to the newest line"
	_back_btn.theme_type_variation = &"SmallButton"
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_back_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_back_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_back_btn.offset_right  = -(FRAME_PAD.x + 26.0)
	_back_btn.offset_bottom = -(FRAME_PAD.y + ENTRY_H + PART_GAP + 2.0)
	_back_btn.visible = false
	_back_btn.pressed.connect(_on_back_to_bottom_pressed)
	add_child(_back_btn)

func _build_chat_input() -> void:
	# The entry: the kit's field at the foot of the frame, holding the line's
	# channel and the line. It is always there; Enter, the slash key or a
	# click on it opens the line (gives it the keyboard), and sending,
	# Escape or a click elsewhere closes it again.
	_entry = PanelContainer.new()
	_entry.theme_type_variation = &"ChatEntry"
	_entry.anchor_left = 0.0; _entry.anchor_right = 1.0
	_entry.anchor_top = 1.0; _entry.anchor_bottom = 1.0
	_entry.offset_left = FRAME_PAD.x; _entry.offset_right = -FRAME_PAD.x
	_entry.offset_top = -(FRAME_PAD.y + ENTRY_H)
	_entry.offset_bottom = -FRAME_PAD.y
	_entry.mouse_filter = Control.MOUSE_FILTER_STOP
	_entry.gui_input.connect(_on_entry_gui_input)
	add_child(_entry)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry.add_child(row)

	# The line's channel, to the left of the text.
	_channel_label = Label.new()
	_channel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_channel_label.add_theme_font_size_override("font_size", STRIP_FONT_SZ)
	_channel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_channel_label)

	_chat_input = LineEdit.new()
	_chat_input.theme_type_variation = &"BareLine"
	_chat_input.add_theme_font_size_override("font_size", ENTRY_FONT_SZ)
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Typing stops at the message cap, so what you type is what everyone sees.
	_chat_input.max_length = ChatChannel.MAX_CHARS
	# The keyboard reaches the line by Enter, the slash key or a click, never
	# by the engine's own focus walk (Tab is the targeting key).
	_chat_input.focus_mode = Control.FOCUS_CLICK
	_chat_input.text_submitted.connect(_on_chat_text_submitted)
	_chat_input.text_changed.connect(_on_chat_input_text_changed)
	_chat_input.focus_entered.connect(func(): focus_requested.emit(window_id))
	_chat_input.focus_exited.connect(_on_line_focus_exited)
	_chat_input.editing_toggled.connect(_on_line_editing_toggled)
	_chat_input.gui_input.connect(_on_chat_input_gui_input)
	row.add_child(_chat_input)
	# The grip at the entry's end sizes the window from its bottom right
	# corner, as its edges do. It takes its own press, so a press on it does
	# not open the line.
	_grip = ResizeGrip.new()
	row.add_child(_grip)
	_set_line_channel(_default_line_channel(), "")

# A click anywhere on the entry (its channel, its rim) opens the line.
func _on_entry_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		show_input()
		_entry.accept_event()

# A line that loses the keyboard is closed: what was typed and not sent goes.
func _on_line_focus_exited() -> void:
	_chat_input.text = ""

# Escape ends the line's editing; a line not being edited is closed, so the
# keys go back to the game.
func _on_line_editing_toggled(editing: bool) -> void:
	if not editing:
		_close_line()

# TAB in the chat line walks the tell reply targets (EQ) and never leaves the
# line: left to the engine, TAB moves keyboard focus to the next control, which
# hides the input mid-sentence. The `gui_input` signal fires before the
# LineEdit's own handling, so accepting here stops both.
func _on_chat_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and event.keycode == KEY_TAB):
		return
	_chat_input.accept_event()
	if event.echo:
		return
	# The tell cycler works on a full "/tell <name> <message>" line; the line
	# here holds only the message, with the name in the channel.
	var current := _chat_input.text
	if _line_channel == ChatChannel.TELL:
		current = "/tell %s %s" % [_line_target, _chat_input.text]
	var cycled := CombatLog.cycle_tell_text(current)
	if cycled != current:
		_apply_typed(cycled)

func _apply_input_placeholder() -> void:
	if _chat_input == null:
		return
	_chat_input.placeholder_text = "Press Enter to type..."

func _default_line_channel() -> String:
	return default_channel if default_channel != "" else ChatChannel.SAY

## Move the chat line to a channel and show it beside the text.
func _set_line_channel(channel: String, target: String) -> void:
	_line_channel = channel
	_line_target = target
	if _channel_label == null:
		return
	_channel_label.text = "[%s]" % ChatChannel.label_for(channel, target)
	_channel_label.add_theme_color_override("font_color", _color_for(_msg_type_for_channel(channel)))

func _msg_type_for_channel(channel: String) -> int:
	match channel:
		ChatChannel.SHOUT: return CombatLog.MsgType.SHOUT
		ChatChannel.OOC:   return CombatLog.MsgType.OOC
		ChatChannel.GROUP: return CombatLog.MsgType.GROUP_CHAT
		ChatChannel.TELL:  return CombatLog.MsgType.TELL_OUT
	return CombatLog.MsgType.SAY

# Closes the chat line: the keyboard goes back to the game.
func _close_line() -> void:
	if _chat_input != null and _chat_input.has_focus():
		_chat_input.release_focus()

## A channel command typed (or pasted) at the start of the line switches the
## line and leaves the text. Setting `text` from code emits no text_changed,
## so the rewrite below does not re-enter.
func _on_chat_input_text_changed(new_text: String) -> void:
	_apply_typed(new_text)

## Put `new_text` on the line, first eating any channel command at its start.
func _apply_typed(new_text: String) -> void:
	var r := ChatChannel.consume(new_text, _line_channel, _line_target,
			CombatLog.last_tell_sender(), false)
	if not r["consumed"]:
		if _chat_input.text != new_text:
			_chat_input.text = new_text
			_chat_input.caret_column = new_text.length()
		return
	var remaining := String(r["text"])
	var removed := new_text.length() - remaining.length()
	var caret := maxi(_chat_input.caret_column - removed, 0)
	if _chat_input.text != new_text:
		caret = remaining.length()
	_set_line_channel(r["channel"], r["target"])
	_chat_input.text = remaining
	_chat_input.caret_column = mini(caret, remaining.length())

## Open the chat line, optionally already holding `prefill` (the "/" key
## opens it on a slash; a prefill that is a channel command, "/tell <name> ",
## becomes the line's channel) with the caret at the end.
func show_input(prefill: String = "") -> void:
	if _chat_input == null:
		return
	_chat_input.text = ""
	_chat_input.grab_focus()
	if prefill != "":
		_apply_typed(prefill)
	_chat_input.caret_column = _chat_input.text.length()

func is_input_focused() -> bool:
	return _chat_input != null and _chat_input.has_focus()

## Send the line on its channel. A channel command left on the line (typed
## with no space before Enter: "/shout") switches the channel and sends
## nothing; any other command ("/sit", "/loc") passes through as typed.
func _on_chat_text_submitted(text: String) -> void:
	_close_line()
	_chat_input.text = ""
	var r := ChatChannel.consume(text, _line_channel, _line_target,
			CombatLog.last_tell_sender(), true)
	_set_line_channel(r["channel"], r["target"])
	var body := String(r["text"]).strip_edges()
	if body.is_empty():
		return
	if body.begins_with("/"):
		text_submitted.emit(window_id, body)
		return
	text_submitted.emit(window_id, ChatChannel.command_for(_line_channel, _line_target, body))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			focus_requested.emit(window_id)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			focus_requested.emit(window_id)
			context_menu_requested.emit(window_id, get_global_mouse_position())
			accept_event()
			return
	super._gui_input(event)

func set_window_name(new_name: String) -> void:
	window_name = new_name
	if _title_label != null:
		_title_label.text = new_name
	window_renamed.emit(window_id, new_name)

func add_line(text: String, type: int) -> void:
	if _msg_vbox == null:
		return
	if not _passes_filter(type):
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long lines wrap at the window's width and re-wrap when it is resized
	# (user ask 2026-10-07). The width is bounded because the scroll
	# container never scrolls sideways; clipping used to cut them off instead.
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Tag the MsgType so apply_display_settings can re-derive the base
	# colour when the user changes font_alpha (the stored colour on the
	# Label already has alpha baked in and isn't reversible).
	lbl.set_meta("msg_type", type)
	lbl.add_theme_color_override("font_color", _color_with_alpha(type))
	_msg_vbox.add_child(lbl)

	if _msg_vbox.get_child_count() > MAX_LINES:
		_msg_vbox.get_child(0).queue_free()

	if _auto_scroll:
		_scroll_to_bottom()

func _color_with_alpha(type: int) -> Color:
	var c := _color_for(type)
	c.a = float(font_alpha) / 100.0
	return c

func apply_display_settings() -> void:
	_apply_panel_style()
	_apply_input_placeholder()
	if _msg_vbox == null:
		return
	for child in _msg_vbox.get_children():
		if child is Label:
			var lbl: Label = child
			lbl.add_theme_font_size_override("font_size", font_size)
			var type := int(lbl.get_meta("msg_type", CombatLog.MsgType.INFO))
			lbl.add_theme_color_override("font_color", _color_with_alpha(type))

func set_display_settings(d: Dictionary) -> void:
	bg_alpha = clampi(int(d.get("bg_alpha", bg_alpha)), 0, 100)
	font_alpha = clampi(int(d.get("font_alpha", font_alpha)), FONT_ALPHA_MIN, 100)
	font_size = clampi(int(d.get("font_size", font_size)), FONT_SIZE_MIN, FONT_SIZE_MAX)
	var ch := String(d.get("default_channel", default_channel))
	var new_default := ch if ch in CHANNEL_KEYS else ""
	if new_default != default_channel:
		default_channel = new_default
		_set_line_channel(_default_line_channel(), "")
	apply_display_settings()

# ── Group / tab state (driven by ChatWindowManager) ──────────────────────────

func set_group_state(members: Array, active_id: int) -> void:
	# `members` is Array[{id: int, name: String}] in tab order. When the
	# group has one member this window renders as solo (title bar, body
	# always visible). When it has two or more, the title bar is hidden
	# behind a tab strip and only the active member shows its body.
	if members.size() <= 1:
		_set_solo()
	else:
		_set_grouped(members, active_id)

func _set_solo() -> void:
	visible = true
	if _title_bar != null:
		_title_bar.visible = true
	if _tab_strip != null:
		_tab_strip.visible = false
		_clear_tab_strip()
	is_active_tab = true
	if _back_btn != null:
		_back_btn.visible = not _auto_scroll

func _set_grouped(members: Array, active_id: int) -> void:
	is_active_tab = (active_id == window_id)
	if is_active_tab:
		# Active tab renders the panel + tab strip; the body's scroll
		# and input belong to this member.
		visible = true
		if _title_bar != null:
			_title_bar.visible = false
		if _tab_strip == null:
			_build_tab_strip()
		_tab_strip.visible = true
		_populate_tab_strip(members, active_id)
		if _back_btn != null:
			_back_btn.visible = not _auto_scroll
	else:
		# Non-active members hide the whole panel — the active member's
		# tab strip lists every group member, including this one, and
		# clicking that tab swaps activity over. Lines keep accumulating
		# into the hidden vbox so the history is preserved on return.
		visible = false
		_close_line()
		if _back_btn != null:
			_back_btn.visible = false

func _populate_tab_strip(members: Array, active_id: int) -> void:
	_clear_tab_strip()
	for m_any in members:
		var m: Dictionary = m_any
		var member_id := int(m.get("id", 0))
		var member_name := String(m.get("name", "Chat"))
		var btn := Button.new()
		btn.text = member_name
		btn.tooltip_text = member_name
		btn.theme_type_variation = &"ChatTabActive" if member_id == active_id else &"ChatTab"
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.gui_input.connect(_on_tab_button_gui_input.bind(member_id))
		_tab_strip.add_child(btn)

func _clear_tab_strip() -> void:
	if _tab_strip == null:
		return
	for child in _tab_strip.get_children():
		child.queue_free()

func _on_tab_button_gui_input(event: InputEvent, member_id: int) -> void:
	# Distinguish click (activate this tab) from drag (undock to a new
	# floating window). Threshold-based: any motion > _TAB_DRAG_THRESHOLD
	# while the button is held is treated as the start of a drag, and
	# the release decides between "stayed in strip" (no-op) and "dropped
	# outside" (undock).
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tab_drag_member_id = member_id
			_tab_drag_start_pos = get_global_mouse_position()
			_tab_dragging = false
		else:
			var drop_pos := get_global_mouse_position()
			if _tab_dragging:
				if _tab_strip != null and _tab_strip.get_global_rect().has_point(drop_pos):
					pass
				else:
					tab_dragged_out.emit(member_id, drop_pos)
			else:
				tab_activated.emit(member_id)
			_tab_drag_member_id = 0
			_tab_dragging = false
	elif event is InputEventMouseMotion:
		if _tab_drag_member_id != 0 and not _tab_dragging:
			if get_global_mouse_position().distance_to(_tab_drag_start_pos) > _TAB_DRAG_THRESHOLD:
				_tab_dragging = true

# ── Window drag-to-merge ─────────────────────────────────────────────────────

func _stop_interaction() -> void:
	# Capture pre-super state so we can tell drag from resize. The base
	# clobbers both flags before returning.
	var was_dragging := _dragging
	var was_resizing := _resizing
	super._stop_interaction()
	if was_dragging:
		drag_ended.emit(window_id, get_global_mouse_position())
	elif was_resizing and (size != _resize_start_size or global_position != _resize_start_pos):
		# Only a resize that changed something: a plain click on an edge or on
		# the grip begins and ends one too, and is nothing to save.
		resize_ended.emit(window_id)

# Returns the global rect of either the title bar (solo) or the tab strip
# (grouped). Used by the manager to hit-test docking drops.
func get_drop_target_rect() -> Rect2:
	# Hidden group members would otherwise return their stale tab-strip
	# rect — _tab_strip.visible stays true from when this window was
	# last active — and become spurious dock targets while invisible.
	if not visible:
		return Rect2()
	if _tab_strip != null and _tab_strip.visible:
		return _tab_strip.get_global_rect()
	if _title_bar != null and _title_bar.visible:
		return _title_bar.get_global_rect()
	return Rect2()

func _scroll_to_bottom() -> void:
	if _scroll == null:
		return
	# A new label needs TWO frames for its size to settle: one for the
	# VBoxContainer to mark itself dirty when add_child fires, and a
	# second for the label to measure its text against the available
	# width and propagate `minimum_size_changed` back to the container.
	# Waiting only one frame snapped to the max_value of the PREVIOUS
	# layout pass, which produced the "scroll only snaps every other
	# message" symptom — the bar caught up one line behind the latest
	# label every time.
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _on_scroll_value_changed(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	_auto_scroll = value >= bar.max_value - bar.page
	_back_btn.visible = not _auto_scroll

func _on_back_to_bottom_pressed() -> void:
	_auto_scroll = true
	_back_btn.visible = false
	_scroll_to_bottom()

func get_layout() -> Dictionary:
	return {
		"id":              window_id,
		"name":            window_name,
		"x":               position.x,
		"y":               position.y,
		"w":               size.x,
		"h":               size.y,
		"filters":         filters.duplicate(),
		"bg_alpha":        bg_alpha,
		"font_alpha":      font_alpha,
		"font_size":       font_size,
		"default_channel": default_channel,
		"frame":           LAYOUT_FRAME,
		"group_id":        group_id,
		"is_active_tab":   is_active_tab,
	}

func set_filters(new_filters: Dictionary) -> void:
	filters = _merge_filters_with_defaults(new_filters)

func _passes_filter(type: int) -> bool:
	return bool(filters.get(_filter_key_for(type), true))

func _filter_key_for(type: int) -> String:
	if type < 0 or type >= FILTER_KEYS.size():
		return "info"
	return FILTER_KEYS[type]

# Fold saved filters onto a fresh defaults dict so layouts written before
# a new MsgType was added still show the new category by default rather
# than silently hiding it.
func _merge_filters_with_defaults(saved: Dictionary) -> Dictionary:
	var merged := default_filters()
	for key in saved:
		if merged.has(key):
			merged[key] = bool(saved[key])
	return merged

func _color_for(type: int) -> Color:
	# Mirrors the legacy CombatLog._color_for switch. Kept here (not on
	# CombatLog) because rendering is per-window — future chunks add
	# per-window font tints that subclass or override this.
	match type:
		CombatLog.MsgType.DAMAGE_OUT: return C_DMG_OUT
		CombatLog.MsgType.DAMAGE_IN:  return C_DMG_IN
		CombatLog.MsgType.HEAL:       return C_HEAL
		CombatLog.MsgType.LEVEL_UP:   return C_LEVEL
		CombatLog.MsgType.LOOT:       return C_LOOT
		CombatLog.MsgType.EVADE:      return C_EVADE
		CombatLog.MsgType.SAY:        return C_SAY
		CombatLog.MsgType.SHOUT:      return C_SHOUT
		CombatLog.MsgType.OOC:        return C_OOC
		CombatLog.MsgType.TELL_OUT:   return C_TELL_OUT
		CombatLog.MsgType.TELL_IN:    return C_TELL_IN
		CombatLog.MsgType.GROUP_CHAT: return C_GROUP
		CombatLog.MsgType.CRIT:       return C_CRIT
		CombatLog.MsgType.PET_DAMAGE_OUT: return C_PET_OUT
		CombatLog.MsgType.PET_DAMAGE_IN:  return C_PET_IN
		_:                            return C_INFO
