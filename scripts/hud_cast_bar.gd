extends DraggablePanel
# The player's own cast bar: the spell's name over a bar that fills across
# the cast time. Shown when Spells says a cast has begun, hidden when it is
# cancelled or lands. A small plate under the middle of the screen (its
# centre 110 px below the middle, so it does not cover the target; the
# placement is the scene's); draggable like the other HUD pieces.

@onready var _label: Label = $Frame/Label
@onready var _progress: ProgressBar = $Frame/Progress
var _total: float = 0.0
var _elapsed: float = 0.0

func _ready() -> void:
	UITheme.style_bar(_progress, UITheme.C_BAR_CAST, false)
	Spells.casting_started.connect(_on_casting_started)
	Spells.casting_cancelled.connect(_hide)
	Spells.spell_cast.connect(func(_spell: SpellData) -> void: _hide())
	set_process(false)

func _process(delta: float) -> void:
	if _total > 0.0:
		_elapsed = minf(_elapsed + delta, _total)
		_progress.value = _elapsed / _total

func _on_casting_started(spell: SpellData) -> void:
	_total = spell.cast_time
	_elapsed = 0.0
	_label.text = spell.spell_name
	_progress.value = 0.0
	visible = true
	set_process(true)

func _hide() -> void:
	set_process(false)
	visible = false

# What the bar says (the probes read this).
func shown_spell() -> String:
	return _label.text if visible else ""
