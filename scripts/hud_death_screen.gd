extends CanvasLayer
# The death view. While the player lies dead the world drains of colour and
# darkens toward its edges, and the middle of the screen says so and counts
# down to the return. It sits on a layer of its own beneath every other 2D
# piece (the scene's layer, -1), so the wash reads the world alone
# (assets/materials/death_wash.gdshader) and the chat, the windows and a
# resurrection offer keep their colour above it. It takes no clicks. The
# words stand well above the middle of the screen, where a question or an
# offer opens.
#
# The count is PlayerDeath's own delay, after which the client asks to
# respawn; the server decides where the player comes back (the bind point,
# or the starter spawn for a character with none).

const TITLE := "You have died"
const NOTE := "You return to your bind point in %d"
const NOTE_NOW := "Returning to your bind point"
const MARK := "dead"
const FADE_IN_SECS := 1.2
const FADE_OUT_SECS := 0.4
const WASH_AMOUNT := &"amount"

@onready var _wash: ColorRect = $Wash
@onready var _column: Control = $Column
@onready var _mark: TextureRect = $Column/Mark
@onready var _title: Label = $Column/Title
@onready var _note: Label = $Column/Note
var _left := 0.0
var _fade: Tween = null

func _ready() -> void:
	_title.text = TITLE
	_mark.texture = Glyphs.status(MARK)
	PlayerDeath.player_died.connect(_on_died)
	PlayerDeath.player_respawned.connect(_on_respawned)
	set_process(false)

func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_note.text = _note_text()

func _note_text() -> String:
	return NOTE % int(ceil(_left)) if _left > 0.0 else NOTE_NOW

func _on_died() -> void:
	_left = PlayerDeath.RESPAWN_DELAY
	_note.text = _note_text()
	visible = true
	set_process(true)
	_fade_to(1.0, FADE_IN_SECS)

func _on_respawned() -> void:
	set_process(false)
	_fade_to(0.0, FADE_OUT_SECS)
	_fade.finished.connect(func() -> void: visible = false)

# The wash and the words come and go together.
func _fade_to(amount: float, secs: float) -> void:
	if _fade != null:
		_fade.kill()
	var from: float = (_wash.material as ShaderMaterial).get_shader_parameter(WASH_AMOUNT)
	_fade = create_tween()
	_fade.tween_method(_set_amount, from, amount, secs)

func _set_amount(amount: float) -> void:
	(_wash.material as ShaderMaterial).set_shader_parameter(WASH_AMOUNT, amount)
	_column.modulate.a = amount

# Whether the view is up and what it says (the probes read these).
func is_shown() -> bool:
	return visible

func shown_title() -> String:
	return _title.text

func shown_note() -> String:
	return _note.text
