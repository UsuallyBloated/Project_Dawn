# The breath bar: the air the player has left while its head is under water
# (docs/design/water_and_swimming.md, slice 2). The server keeps the air and
# deals the drowning; this draws what it says (Net.world_breath: seconds left
# of the seconds a full breath lasts). Shown while the air is short of full,
# hidden when it is full again. Nothing tires a swimmer with its head out, the
# open sea included (2026-12-17, EverQuest's and Monsters and Memories' rule),
# so the wire's fatigue flag is ignored. A small plate centred under the cast
# bar (scenes/hud_breath_bar.tscn); draggable like the other HUD pieces.
extends DraggablePanel

# The bar runs towards the server's number at this share of a full breath a
# second, so two sends half a second apart read as one movement.
const FOLLOW_RATE := 4.0
# A breath this close to full is full (the last send before it fills).
const FULL_SLACK_SECS := 0.05

@onready var _label: Label = $Frame/Label
@onready var _progress: ProgressBar = $Frame/Progress
var _air: float = 0.0
var _full: float = 0.0
var _shown: float = 1.0


func _ready() -> void:
	UITheme.style_bar(_progress, UITheme.C_BAR_BREATH, false)
	Net.world_breath.connect(_on_breath)
	set_process(false)


# The server's word on the air. The first one after entering the world is a
# full breath, which shows nothing. `_fatigue` is the wire's old open-sea flag,
# always false from the server since 2026-12-17 and ignored here.
func _on_breath(air_secs: float, full_secs: float, _fatigue: bool = false) -> void:
	_air = maxf(air_secs, 0.0)
	_full = maxf(full_secs, 0.0)
	var short := _full > 0.0 and _air < _full - FULL_SLACK_SECS
	if short and not visible:
		_shown = _share()
	visible = short
	set_process(short)
	_paint()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _share(), FOLLOW_RATE * delta)
	_paint()


func _share() -> float:
	return clampf(_air / _full, 0.0, 1.0) if _full > 0.0 else 1.0


func _paint() -> void:
	_progress.value = _shown
	var out := _air <= 0.0
	_label.text = "Drowning!" if out else "Air  %d s" % int(ceil(_air))
	if out:
		_label.add_theme_color_override("font_color", UITheme.palette_colour("warning"))
	else:
		_label.remove_theme_color_override("font_color")
