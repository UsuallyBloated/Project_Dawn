extends DraggablePanel
# The quest journal: the quests the character carries and the ones they have
# done, as two tabs over one list, and under it what the chosen quest asks.
# It only shows what QuestManager holds (the server's word on every count)
# and sends one request, to abandon a quest.
#
# The frame is scenes/quest_journal.tscn; this script fills the list and the
# detail.

const TABS := ["Active", "Completed"]
const VISIBLE_ROWS := 4
const BODY_WIDTH := 404.0
const HINT := "Choose a quest to read it."
const NONE_ACTIVE := "You carry no quests. People with work to give wear a mark over their heads."
const NONE_DONE := "You have finished no quests yet."
const MARK_SIZE := Vector2(18.0, 18.0)

var _tab_active: bool = true  # true = Active, false = Completed
var _selected_quest_id: String = ""
# The quests the list shows now, in its order.
var _listed: Array = []

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _tabs: TabRow = $Frame/Body/VBox/Mode
@onready var _list: UIRowList = $Frame/Body/VBox/List
@onready var _title_lbl: Label = $Frame/Body/VBox/Detail/Pad/Scroll/VBox/TitleLbl
@onready var _where_lbl: Label = $Frame/Body/VBox/Detail/Pad/Scroll/VBox/WhereLbl
@onready var _desc_lbl: Label = $Frame/Body/VBox/Detail/Pad/Scroll/VBox/DescLbl
@onready var _status_lbl: Label = $Frame/Body/VBox/Detail/Pad/Scroll/VBox/StatusLbl
@onready var _obj_vbox: VBoxContainer = $Frame/Body/VBox/Detail/Pad/Scroll/VBox/ObjVBox
@onready var _abandon_btn: Button = $Frame/Body/VBox/Buttons/AbandonBtn

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	_tabs.set_tabs(PackedStringArray(TABS))
	_tabs.tab_chosen.connect(func(index: int) -> void: _switch_tab(index == 0))
	_list.set_visible_rows(VISIBLE_ROWS)
	_list.row_chosen.connect(_on_row_chosen)
	_status_lbl.add_theme_color_override("font_color", UITheme.palette_colour("good"))
	# Abandon (active quests only). The server forgets the progress;
	# accepting again starts from nothing. A chat line confirms it.
	_abandon_btn.pressed.connect(_on_abandon_pressed)
	QuestManager.quest_added.connect(_on_quests_changed)
	QuestManager.quest_updated.connect(_on_quests_changed)
	QuestManager.quest_completed.connect(_on_quests_changed)
	QuestManager.quest_failed.connect(_on_quests_changed)
	QuestManager.quest_removed.connect(_on_quests_changed)
	visibility_changed.connect(_on_visibility_changed)
	_rebuild_list()
	fit_content(_frame)
	centre_when_first_shown()

func _switch_tab(to_active: bool) -> void:
	_tab_active = to_active
	_tabs.current = 0 if to_active else 1
	_selected_quest_id = ""
	_rebuild_list()

func _rebuild_list() -> void:
	_listed = QuestManager.get_active_quests() if _tab_active else QuestManager.get_completed_quests()
	var entries := []
	var chosen := -1
	for i in _listed.size():
		var q: Dictionary = _listed[i]
		var ready: bool = q["status"] == QuestManager.Status.READY
		var mark := "quest_done" if not _tab_active else ("quest_ready" if ready else "quest_available")
		entries.append({
			"text": String(q["name"]),
			"picture": Glyphs.status(mark),
			"right": "Ready" if ready and _tab_active else "",
			"note": String(q.get("zone", "")),
		})
		if q["id"] == _selected_quest_id:
			chosen = i
	_list.set_rows(entries)
	_list.selected = chosen
	if chosen < 0:
		_selected_quest_id = ""
	_show_details(_selected_quest_id)

# The list's rows as text and the one chosen (the probes read these).
func row_text(index: int) -> String:
	var r := _list.row(index)
	return r.shown_text() if r != null else ""

func row_count() -> int:
	return _list.row_count()

# Choose a quest as a click on its row does.
func choose_row(index: int) -> void:
	_list.selected = index
	_on_row_chosen(index)
	_list.reveal(index)

func _on_row_chosen(index: int) -> void:
	_selected_quest_id = String(_listed[index]["id"]) if index >= 0 and index < _listed.size() else ""
	_show_details(_selected_quest_id)

func _show_details(quest_id: String) -> void:
	for child in _obj_vbox.get_children():
		child.queue_free()
	var q: Dictionary = QuestManager.get_quest(quest_id) if quest_id != "" else {}
	_title_lbl.visible = not q.is_empty()
	_where_lbl.visible = false
	_status_lbl.visible = false
	_abandon_btn.disabled = true
	if q.is_empty():
		if _listed.is_empty():
			_desc_lbl.text = NONE_ACTIVE if _tab_active else NONE_DONE
		else:
			_desc_lbl.text = HINT
		return

	_title_lbl.text = q["name"]
	_where_lbl.text = String(q.get("zone", ""))
	_where_lbl.visible = _where_lbl.text != ""
	_desc_lbl.text = q["description"]

	var status: int = q["status"]
	if status == QuestManager.Status.READY:
		var where: String = q.get("turn_in_npc", "")
		if where == "":
			where = "the quest giver"
		_status_lbl.text = "Ready to hand in: go back to %s." % where
		_status_lbl.visible = true
	_abandon_btn.disabled = not (_tab_active and (status == QuestManager.Status.ACTIVE or status == QuestManager.Status.READY))

	for obj: Dictionary in q["objectives"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_obj_vbox.add_child(row)
		# The kit's own tick box, ticked when the server says the step is done.
		var mark := TextureRect.new()
		mark.texture = get_theme_icon("checked" if obj["done"] else "unchecked", "CheckBox")
		mark.custom_minimum_size = MARK_SIZE
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		var obj_lbl := Label.new()
		obj_lbl.text = obj["text"]
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		obj_lbl.add_theme_font_size_override("font_size", 15)
		if obj["done"]:
			obj_lbl.theme_type_variation = &"DimLabel"
		row.add_child(obj_lbl)

# What the detail shows, as text (the probes read these).
func shown_title() -> String:
	return _title_lbl.text if _title_lbl.visible else ""

func shown_description() -> String:
	return _desc_lbl.text

func _on_abandon_pressed() -> void:
	if _selected_quest_id == "":
		return
	QuestManager.abandon_quest(_selected_quest_id)
	_selected_quest_id = ""

func _on_quests_changed(_id: String) -> void:
	_rebuild_list()

func _on_visibility_changed() -> void:
	if visible:
		_rebuild_list()
