class_name BannerRule
extends HBoxContainer
# The rule under a banner's large line (the death view, a new level): the
# kit's rune between two strokes. Kit pieces, so it turns with the player's
# UI colour. It takes no clicks.

const RUNE := "divider_rune"
const STROKE := "separator"
const PIECES := [STROKE, RUNE, STROKE]
const STROKE_SIZE := Vector2(120.0, 2.0)
const GAP := 10

func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for piece: String in PIECES:
		var part := TextureRect.new()
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if piece == STROKE:
			part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			part.stretch_mode = TextureRect.STRETCH_SCALE
			part.custom_minimum_size = STROKE_SIZE
		add_child(part)

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_take_pieces()

func _take_pieces() -> void:
	for i in PIECES.size():
		(get_child(i) as TextureRect).texture = UITheme.kit_texture(PIECES[i])
