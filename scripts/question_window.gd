class_name QuestionWindow
extends DraggablePanel
# A question with two answers, in the window frame: its title on the rail,
# the question, an optional smaller line under it, and the two buttons.
# "Drop Bread Loaf on the ground?"  [Drop] [Keep]. One piece for every such
# question, so each has the same frame, the same button sizes and the same
# place for the answer that changes nothing (always the right-hand button).
#
# On its own it is an ordinary window the player may drag aside and answer
# later (a resurrection offer). Inside a ModalPrompt it is a question that
# must be answered before anything else (dropping or destroying an item).
#
# It decides nothing: whoever asks hands it what to do on each answer.

signal answered(yes: bool)

# How wide the question's lines run before they wrap.
const BODY_WIDTH := 380.0

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _text: Label = $Frame/Body/VBox/Text
@onready var _note: Label = $Frame/Body/VBox/Note
@onready var _yes: Button = $Frame/Body/VBox/Buttons/YesBtn
@onready var _no: Button = $Frame/Body/VBox/Buttons/NoBtn
var _on_yes := Callable()
var _on_no := Callable()

func _ready() -> void:
	_text.custom_minimum_size.x = BODY_WIDTH
	_note.custom_minimum_size.x = BODY_WIDTH
	_yes.pressed.connect(answer.bind(true))
	_no.pressed.connect(answer.bind(false))
	fit_content(_frame)
	centre_when_first_shown()

# Asks. `on_yes` and `on_no` are what each answer does; either may be left
# out. A question asked while another is still open takes its place, and the
# one it replaced is answered by nobody.
func ask(title: String, text: String, yes_label: String, no_label: String,
		on_yes: Callable = Callable(), on_no: Callable = Callable(), note: String = "") -> void:
	_header.title = title
	_text.text = text
	_note.text = note
	_note.visible = note != ""
	_yes.text = yes_label
	_no.text = no_label
	_on_yes = on_yes
	_on_no = on_no
	visible = true

# Takes the question down with nobody answering it (the offer it was about
# is gone).
func withdraw() -> void:
	_on_yes = Callable()
	_on_no = Callable()
	visible = false

# Answers and closes. The answer's action runs after the window has let go of
# both, so an action that asks a new question keeps its own.
func answer(yes: bool) -> void:
	if not visible:
		return
	var action := _on_yes if yes else _on_no
	withdraw()
	if action.is_valid():
		action.call()
	answered.emit(yes)

# What the window is asking (the probes read these).
func shown_title() -> String:
	return _header.title

func shown_text() -> String:
	return _text.text if visible else ""

func shown_note() -> String:
	return _note.text if visible and _note.visible else ""

func shown_answers() -> Array:
	return [_yes.text, _no.text]
