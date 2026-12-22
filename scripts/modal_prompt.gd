class_name ModalPrompt
extends ColorRect
# A question that must be answered before anything else: the screen behind
# it dims and takes no clicks, the keyboard opens nothing, and Escape answers
# no. Dropping an item on the ground and destroying one are asked this way.
# The question itself is a QuestionWindow in the middle of the dim.
#
# These used to be the engine's own pop-up dialogs, which looked like nothing
# else in the game and sat outside the HUD: a click on one was invisible to
# the check that tells a click on the UI from a click on the world, so the
# click that answered a drop prompt was read as a second drop. This one is a
# piece of the UI like any window, so the dim itself is what the click lands
# on.
#
# The HUD holds one, on a layer of its own over every other layer of the UI
# (a loot window, which has its own layer, used to lie over the question);
# whoever needs an answer finds it by GROUP and asks.

const GROUP := "modal_prompt"

@onready var _question: QuestionWindow = $Question
# When the last question closed (engine ticks). The click that answers lands
# on this piece, never on the world; whoever asks on a world click may still
# refuse one that follows a close too closely (Inventory's drop does).
var last_closed_ms: int = -100000

func _ready() -> void:
	add_to_group(GROUP)
	# A window raised while the question is up goes back beneath it.
	add_to_group(DraggablePanel.MODAL_OVERLAY_GROUP)
	# An answer may ask the next question: the dim stays up for that one.
	_question.answered.connect(func(_yes: bool) -> void:
		if not _question.visible:
			_close())
	# The question grows with its words; it keeps to the middle as it does.
	_question.resized.connect(_question.centre_on_screen)
	# A dead connection answers nothing: the question goes with it, and the
	# disconnect notice has the screen.
	Net.app_disconnected.connect(func(_reason: String) -> void: withdraw())

# The HUD's prompt, or null where there is no HUD (a tool run).
static func find(tree: SceneTree) -> ModalPrompt:
	return tree.get_first_node_in_group(GROUP) as ModalPrompt

# Asks (see QuestionWindow.ask); the question opens in the middle of the
# screen every time.
func ask(title: String, text: String, yes_label: String, no_label: String,
		on_yes: Callable = Callable(), on_no: Callable = Callable(), note: String = "") -> void:
	visible = true
	move_to_front()
	_question.ask(title, text, yes_label, no_label, on_yes, on_no, note)
	_question.centre_on_screen()

# Takes the question down with nobody answering it.
func withdraw() -> void:
	_question.withdraw()
	_close()

func is_asking() -> bool:
	return visible

func _close() -> void:
	visible = false
	last_closed_ms = Time.get_ticks_msec()

# Nothing behind the question can be used, the keyboard included: I, B and
# the rest open windows from the HUD's key handler, and a window opened under
# the dim could not be reached. Escape is the answer that changes nothing.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_question.answer(false)
	get_viewport().set_input_as_handled()

# The question in the middle (the probes read it).
func question() -> QuestionWindow:
	return _question
