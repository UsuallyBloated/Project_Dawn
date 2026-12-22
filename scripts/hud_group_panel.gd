extends DraggablePanel
# The group's plate: who is in the group, each with their level and class and
# three slim bars (hit points, then mana and stamina side by side), the loot
# rule as a mark at the head, and Invite and Leave. Alone, it is the head and
# an Invite button (Follow, when someone has invited you).
#
# The server owns the group (GroupManager mirrors its roster and the members'
# bars); the buttons only ask. The leader passes leadership with a right click
# on a member's row.
#
# The frame is scenes/hud_group_panel.tscn; this builds the rows.

signal layout_changed

const BODY_WIDTH := 214.0
const MARK_SIZE := Vector2(16.0, 16.0)
const NAME_FONT_SIZE := 15
const LEVEL_FONT_SIZE := 14
const PASS_LEADERSHIP := 0

@onready var _frame: Control = $Frame
@onready var _title: Label = $Frame/Header/Title
@onready var _loot_mark: TextureRect = $Frame/Header/LootMark
@onready var _members_vbox: VBoxContainer = $Frame/Members
@onready var _action_btn: Button = $Frame/Buttons/ActionBtn
@onready var _leave_btn: Button = $Frame/Buttons/LeaveBtn
var _context_menu: PopupMenu = null
var _context_peer: int = 0
# By member id: {"hp": ProgressBar, "mp": ProgressBar, "sta": ProgressBar}.
var _member_bars: Dictionary = {}

func _ready() -> void:
	_frame.custom_minimum_size.x = BODY_WIDTH
	_action_btn.pressed.connect(_on_action_pressed)
	_leave_btn.pressed.connect(GroupManager.leave_group)

	_context_menu = PopupMenu.new()
	_context_menu.add_item("Pass Leadership", PASS_LEADERSHIP)
	_context_menu.id_pressed.connect(_on_context_id_pressed)
	add_child(_context_menu)

	GroupManager.group_updated.connect(_on_group_updated)
	GroupManager.invite_received.connect(func(_id: int, _name: String) -> void: _on_group_updated(true))
	# Whatever sits under the plate (the pet's) follows its height.
	resized.connect(func() -> void: layout_changed.emit())
	fit_content(_frame, PLATE_INSET)
	_refresh()

func _on_group_updated(membership_changed: bool) -> void:
	if membership_changed:
		_refresh()
	else:
		_update_bars()

func _refresh() -> void:
	_member_bars.clear()
	for child in _members_vbox.get_children():
		_members_vbox.remove_child(child)
		child.queue_free()

	if GroupManager.in_group:
		for member: Dictionary in GroupManager.members:
			var row := _build_member_row(member)
			_members_vbox.add_child(row["panel"])
			_member_bars[int(member.get("peer_id", 0))] = {"hp": row["hp_bar"], "mp": row["mp_bar"], "sta": row["sta_bar"]}
		_members_vbox.visible = true
		_action_btn.visible = GroupManager.is_leader and GroupManager.members.size() < GroupManager.MAX_SIZE
		_action_btn.text = "Invite"
		_leave_btn.visible = true
		_title.text = "Group"
		var free_for_all := GroupManager.loot_mode == GroupManager.LOOT_FREE_FOR_ALL
		_loot_mark.texture = Glyphs.status("loot_free_for_all" if free_for_all else "loot_round_robin")
		_loot_mark.tooltip_text = "Loot: free for all" if free_for_all else "Loot: round robin"
		_loot_mark.visible = true
	else:
		_members_vbox.visible = false
		_leave_btn.visible = false
		_loot_mark.visible = false
		_action_btn.visible = true
		var invited := GroupManager.pending_invite_from != 0
		_action_btn.text = "Follow" if invited else "Invite"
		_title.text = "Group: invited" if invited else "Group"
	layout_changed.emit()

func _update_bars() -> void:
	for member: Dictionary in GroupManager.members:
		var bars: Dictionary = _member_bars.get(int(member.get("peer_id", 0)), {})
		if bars.is_empty():
			continue
		_set_bar(bars["hp"], member, "hp", "max_hp")
		_set_bar(bars["mp"], member, "mp", "max_mp")
		_set_bar(bars["sta"], member, "sta", "max_sta")

static func _set_bar(bar: ProgressBar, member: Dictionary, value_key: String, max_key: String) -> void:
	bar.max_value = maxf(member.get(max_key, 100.0), 1.0)
	bar.value = member.get(value_key, 0.0)

# One member's row. Returns {"panel", "hp_bar", "mp_bar", "sta_bar"}.
func _build_member_row(member: Dictionary) -> Dictionary:
	var peer_id: int = member.get("peer_id", 0)
	var is_me := peer_id == Net.get_player_id()
	var is_leader := peer_id == GroupManager.leader_peer_id

	var row := PanelContainer.new()
	row.theme_type_variation = &"RowStripe" if is_me else &"RowPlain"
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	if GroupManager.is_leader and not is_me:
		row.gui_input.connect(_on_member_row_input.bind(peer_id))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vbox)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 5)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_row)

	if is_leader:
		var mark := TextureRect.new()
		mark.texture = Glyphs.status("group_leader")
		mark.custom_minimum_size = MARK_SIZE
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(mark)

	var name_lbl := Label.new()
	name_lbl.text = member.get("name", "???")
	name_lbl.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	if is_leader:
		name_lbl.theme_type_variation = &"TitleLabel"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(name_lbl)

	# "12 WAR": the member's level and three-letter class, both the server's.
	var level_lbl := Label.new()
	level_lbl.text = member_level_text(member)
	level_lbl.theme_type_variation = &"DimLabel"
	level_lbl.add_theme_font_size_override("font_size", LEVEL_FONT_SIZE)
	level_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(level_lbl)

	var hp_bar := _slim_bar(UITheme.C_BAR_HP)
	_set_bar(hp_bar, member, "hp", "max_hp")
	vbox.add_child(hp_bar)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 4)
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bar_row)
	var mp_bar := _slim_bar(UITheme.C_BAR_MANA)
	_set_bar(mp_bar, member, "mp", "max_mp")
	bar_row.add_child(mp_bar)
	var sta_bar := _slim_bar(UITheme.C_BAR_STAMINA)
	_set_bar(sta_bar, member, "sta", "max_sta")
	bar_row.add_child(sta_bar)

	return {"panel": row, "hp_bar": hp_bar, "mp_bar": mp_bar, "sta_bar": sta_bar}

static func _slim_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_slim_bar(bar, color)
	return bar

# The level-and-class text a member row shows: "12 WAR", or the level alone
# when the class is unknown, or nothing before the server has said a level
# (never "Lv 0").
static func member_level_text(member: Dictionary) -> String:
	var level: int = member.get("level", 0)
	if level <= 0:
		return ""
	var abbrev := CharacterData.class_abbrev(member.get("class", ""))
	return ("%d %s" % [level, abbrev]) if abbrev != "" else str(level)

# What the plate says: its head, its rows as "name level", its buttons (the
# probes read these).
func shown_title() -> String:
	return _title.text

func shown_members() -> PackedStringArray:
	var out := PackedStringArray()
	for member: Dictionary in GroupManager.members if _members_vbox.visible else []:
		out.append(("%s %s" % [member.get("name", "???"), member_level_text(member)]).strip_edges())
	return out

func shown_buttons() -> PackedStringArray:
	var out := PackedStringArray()
	for button: Button in [_action_btn, _leave_btn]:
		if button.visible:
			out.append(button.text)
	return out

func _on_action_pressed() -> void:
	if GroupManager.pending_invite_from != 0:
		GroupManager.accept_invite()
		return
	var target = Combat.current_target
	if not is_instance_valid(target):
		CombatLog.add_line("Target a player to invite.", CombatLog.MsgType.INFO)
		return
	# The server resolves the invite by name.
	if not (target is RemotePlayer):
		CombatLog.add_line("Target must be a player.", CombatLog.MsgType.INFO)
		return
	var nm: String = target.player_name
	if nm == "":
		return
	# The server says "You invite X to join your group." once it has.
	GroupManager.invite_player_by_name(nm)

func _on_member_row_input(event: InputEvent, peer_id: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_context_peer = peer_id
		_context_menu.popup(Rect2(get_viewport().get_mouse_position(), Vector2.ZERO))

func _on_context_id_pressed(id: int) -> void:
	if id == PASS_LEADERSHIP:
		GroupManager.pass_leadership(_context_peer)
