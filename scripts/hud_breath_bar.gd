# The breath bar: the air the player has left while its head is under water
# (docs/design/water_and_swimming.md, slice 2). The server keeps the air and
# deals the drowning; this draws what it says (Net.world_breath: seconds left
# of the seconds a full breath lasts). Shown while the air is short of full,
# hidden when it is full again. In the open sea (docs/design/coast_and_ocean.md)
# the same bar is the fatigue bar: shown while the server says so, full or not,
# in its own colour and label. Centred under the cast bar; draggable like the
# other HUD panels.
extends DraggablePanel

# The bar runs towards the server's number at this share of a full breath a
# second, so two sends half a second apart read as one movement.
const FOLLOW_RATE := 4.0
# A breath this close to full is full (the last send before it fills).
const FULL_SLACK_SECS := 0.05
const C_AIR := Color(0.25, 0.62, 0.86)
const C_FATIGUE := Color(0.86, 0.62, 0.22)
const C_DROWNING := Color(0.85, 0.16, 0.12)

@onready var _label: Label = $Label
@onready var _progress: ProgressBar = $Progress
var _air: float = 0.0
var _full: float = 0.0
var _fatigue: bool = false
var _shown: float = 1.0


func _ready() -> void:
	UITheme.style_bar(_progress, C_AIR, false)
	Net.world_breath.connect(_on_breath)
	set_process(false)


# The server's word on the air. The first one after entering the world is a
# full breath, which shows nothing; fatigue shows the bar even when it is full.
func _on_breath(air_secs: float, full_secs: float, fatigue: bool = false) -> void:
	_air = maxf(air_secs, 0.0)
	_full = maxf(full_secs, 0.0)
	if fatigue != _fatigue:
		_fatigue = fatigue
		UITheme.style_bar(_progress, C_FATIGUE if _fatigue else C_AIR, false)
	var short := _full > 0.0 and (_fatigue or _air < _full - FULL_SLACK_SECS)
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
	var word := "Fatigue" if _fatigue else "Air"
	_label.text = "Drowning!" if out else "%s  %d s" % [word, int(ceil(_air))]
	_label.modulate = C_DROWNING if out else Color.WHITE
