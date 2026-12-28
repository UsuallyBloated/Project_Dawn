extends DraggablePanel
# What someone says, and what can be said back: an NPC's dialogue tree
# (data/dialogue_definitions.gd), and the same window for anything read (the
# notice board, a signpost). A response can move through the tree, open the
# speaker's shop, bind the soul, give a quest or hand one in; each of those
# is asked of the manager or the server that owns it, never done here.
#
# The frame is scenes/dialogue_window.tscn: the speaker's name on the title
# rail, their trade under it, the speech in the kit's speech panel, and the
# responses as a column of buttons. The speech panel is as tall as its text
# needs (worked out from the font, so the window is the right size the moment
# it opens) up to SPEECH_MOST, past which the text scrolls.

const BODY_WIDTH := 500.0
const SPEECH_FONT_SIZE := 16
const SPEECH_LEAST := 96.0
const SPEECH_MOST := 340.0
# Room kept at the text's right for a scroll bar, whether or not one shows,
# so the lines break in the same places either way.
const SCROLL_ROOM := 14.0

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _npc_title_lbl: Label = $Frame/Body/VBox/NpcTitle
@onready var _speech: PanelContainer = $Frame/Body/VBox/Speech
@onready var _scroll: ScrollContainer = $Frame/Body/VBox/Speech/Scroll
@onready var _text_lbl: Label = $Frame/Body/VBox/Speech/Scroll/Text
@onready var _response_vbox: VBoxContainer = $Frame/Body/VBox/Responses

var _current_npc: String = ""
var _current_tree: Dictionary = {}

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	DialogueManager.dialogue_opened.connect(open_for)
	fit_content(_frame)
	centre_when_first_shown()

# ── Public API ────────────────────────────────────────────────────────────────

func open_for(npc_name: String) -> void:
	_current_npc = npc_name
	_current_tree = DialogueDefinitions.ALL.get(npc_name, {})
	if _current_tree.is_empty():
		return
	_header.title = npc_name
	_npc_title_lbl.text = _current_tree.get("npc_title", "")
	_npc_title_lbl.visible = _npc_title_lbl.text != ""
	_navigate_to("root")
	visible = true

# Whether the page shown fits the speech panel without scrolling, and how
# many pixels the panel could still grow past it (negative: that much is
# scrolled). Both are measured from the text as it is laid out on screen, not
# from the height worked out for it, so the fit tool (tools/shot_dialogue.gd)
# catches a sum that is wrong. Read them a few frames after a page opens.
func text_fits() -> bool:
	return _text_lbl.get_minimum_size().y <= _scroll.size.y + 0.5

func text_spare() -> float:
	var box := _speech.get_theme_stylebox("panel")
	return SPEECH_MOST - box.get_margin(SIDE_TOP) - box.get_margin(SIDE_BOTTOM) - _text_lbl.get_minimum_size().y

func shown_text() -> String:
	return _text_lbl.text

func shown_responses() -> PackedStringArray:
	var out := PackedStringArray()
	for child in _response_vbox.get_children():
		if child is Button and not child.is_queued_for_deletion():
			out.append((child as Button).text)
	return out

# ── Internal ──────────────────────────────────────────────────────────────────

func _navigate_to(node_id: String) -> void:
	var node: Dictionary = _current_tree.get(node_id, {})
	if node.is_empty():
		visible = false
		return

	_text_lbl.text = node.get("text", "")
	_speech.custom_minimum_size.y = clampf(_speech_height_for(_text_lbl.text), SPEECH_LEAST, SPEECH_MOST)

	for child in _response_vbox.get_children():
		_response_vbox.remove_child(child)
		child.queue_free()

	var responses: Array = node.get("responses", [])
	var btn_index := 1
	for resp: Dictionary in responses:
		if not _response_passes_condition(resp):
			continue
		var btn := Button.new()
		btn.text = "%d.  %s" % [btn_index, resp.get("text", "")]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_response.bind(resp))
		_response_vbox.add_child(btn)
		btn_index += 1

# How tall the speech panel must be to show `text` whole: the wrapped text's
# height at the panel's inner width, plus the panel's own margins. The text
# is broken as the label breaks it, and the label's gap between lines is
# added (a font's own measure of a wrapped text leaves it out, which made a
# twelve-line notice three lines too short).
func _speech_height_for(text: String) -> float:
	var box := _speech.get_theme_stylebox("panel")
	var inner := BODY_WIDTH - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) - SCROLL_ROOM
	var para := TextParagraph.new()
	para.width = inner
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.add_string(text, _text_lbl.get_theme_font("font"), SPEECH_FONT_SIZE)
	var lines := maxi(para.get_line_count(), 1)
	var gaps := float(lines - 1) * float(_text_lbl.get_theme_constant("line_spacing"))
	return ceilf(para.get_size().y + gaps) + box.get_margin(SIDE_TOP) + box.get_margin(SIDE_BOTTOM) + 2.0

func _response_passes_condition(resp: Dictionary) -> bool:
	if not resp.has("quest_condition"):
		return true
	var cond: Dictionary = resp["quest_condition"]
	var qid: String = cond.get("id", "")
	var required: String = cond.get("status", "")
	var status: int = QuestManager.get_quest_status(qid)
	match required:
		"none":      return status == -1
		"ACTIVE":    return status == QuestManager.Status.ACTIVE
		"READY":     return status == QuestManager.Status.READY
		"COMPLETED": return status == QuestManager.Status.COMPLETED
		_:           return true

func _on_response(resp: Dictionary) -> void:
	var action: String = resp.get("action", "")
	var goto_id: String = resp.get("goto", "")
	var qid: String = resp.get("quest_id", "")
	match action:
		"close":
			visible = false
		"open_vendor":
			visible = false
			# The speaker's own shop, not whichever vendor the player is
			# standing nearest: a counter keeps a customer out of the
			# proximity bubble the fallback needs.
			var speaker := DialogueManager.current_npc
			if is_instance_valid(speaker) and speaker is DialogueNPC and (speaker as DialogueNPC).vendor_name != "":
				VendorManager.open_for(speaker)
			else:
				VendorManager.open_nearby()
		"bind_soul":
			# Soul Binder: your respawn point becomes wherever you're standing.
			# Server-authoritative: send the intent and say nothing, since the
			# server answers both ways ("Your soul is bound to this place." on
			# success, a refusal when dead or out of range). A line printed
			# here would make a refused bind read as a granted one.
			Net.broadcast_bind_at_current_location()
			if goto_id != "":
				_navigate_to(goto_id)
		"give_quest":
			if qid != "":
				var def: Dictionary = QuestDefinitions.ALL.get(qid, {})
				if not def.is_empty():
					QuestManager.add_quest(def)
			if goto_id != "":
				_navigate_to(goto_id)
		"complete_quest":
			if qid != "":
				QuestManager.complete_quest(qid)
			if goto_id != "":
				_navigate_to(goto_id)
		_:
			if goto_id != "":
				_navigate_to(goto_id)
