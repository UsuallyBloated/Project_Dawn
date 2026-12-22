extends CanvasLayer
# The banner for a new level: "Level 12" in the kit's large type over the
# kit's rune rule, with a line beneath, rising a little above the middle of
# the screen and fading out. Words over the world: they take no clicks.
#
# Only a level gained shows it. The level also "changes" when the character
# is first applied and when a death takes a level away, and the old banner
# cheered for both.

const DISPLAY_TIME := 3.5
const RISE_PX := 40.0
# Where the banner starts, above the middle of the screen.
const START_ABOVE_MIDDLE := 210.0
# The share of DISPLAY_TIME after which it fades.
const FADE_FROM := 0.6
const TITLE := "Level %d"
const NOTE := "You have gained a level"
const GAP := 8

var _column: VBoxContainer = null
var _title: Label = null
var _age := 0.0
# The last level seen, so a level lost and a level merely applied are told
# from a level gained.
var _seen_level := 0

func _ready() -> void:
	_column = VBoxContainer.new()
	_column.set_anchors_preset(Control.PRESET_CENTER)
	_column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	_column.add_theme_constant_override("separation", GAP)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.visible = false
	add_child(_column)

	_title = Label.new()
	_title.theme_type_variation = &"BannerLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_title)

	_column.add_child(BannerRule.new())

	var note := Label.new()
	note.theme_type_variation = &"BannerNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.text = NOTE
	_column.add_child(note)

	_seen_level = PlayerStats.level
	PlayerStats.level_changed.connect(_on_level_changed)
	set_process(false)

func _on_level_changed(new_level: int) -> void:
	var gained := _seen_level > 0 and new_level > _seen_level
	_seen_level = new_level
	if gained:
		_show(new_level)

func _show(level: int) -> void:
	_title.text = TITLE % level
	_age = 0.0
	_column.modulate.a = 1.0
	_place()
	_column.visible = true
	set_process(true)

func _process(delta: float) -> void:
	_age += delta
	_place()
	var fade_at := DISPLAY_TIME * FADE_FROM
	if _age > fade_at:
		_column.modulate.a = clampf(1.0 - (_age - fade_at) / (DISPLAY_TIME - fade_at), 0.0, 1.0)
	if _age >= DISPLAY_TIME:
		_column.visible = false
		set_process(false)

# The banner's place for its age: it rises RISE_PX over its time on screen.
func _place() -> void:
	var lift := START_ABOVE_MIDDLE + RISE_PX * (_age / DISPLAY_TIME)
	_column.offset_top = -lift
	_column.offset_bottom = -lift

# What the banner says, or "" while it is not up (the probes read this).
func shown_title() -> String:
	return _title.text if _column.visible else ""
