extends PanelContainer
# The world's clock, at the top right: the hour and minute of the game day
# beside a sun while it is day and a moon while it is night. The day is the
# server's (TimeOfDay follows it), so every player reads the same time. A
# plate that takes no clicks.

const DAY_MARK := "sun"
const NIGHT_MARK := "moon"
# The moon shows once the night is more than half fallen.
const NIGHT_FROM := 0.5

@onready var _mark: TextureRect = $Row/Mark
@onready var _time: Label = $Row/Time
var _shown_mark := ""

func _ready() -> void:
	_refresh()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var now := TimeOfDay.get_time_string()
	if now != _time.text:
		_time.text = now
	var mark := NIGHT_MARK if TimeOfDay.night_factor() >= NIGHT_FROM else DAY_MARK
	if mark != _shown_mark:
		_shown_mark = mark
		_mark.texture = Glyphs.status(mark)

# What the clock reads, and whether it shows the moon (the probes read these).
func shown_time() -> String:
	return _time.text

func shows_moon() -> bool:
	return _shown_mark == NIGHT_MARK
