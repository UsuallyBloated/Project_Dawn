class_name CoinRow
extends BoxContainer
# A purse, drawn: the four coins (platinum, gold, silver, copper), each the
# kit's coin beside how many are carried. The stacks are shown as they are and
# never reduced (a 4,000-copper hoard reads 4000 copper): every coin has
# weight. One row for every window that shows money (stack_vertically()
# makes it a column, for a narrow place). Where a coin can be
# acted on (the bank: a right click moves that whole stack), the owner calls
# set_action_hint() and listens for coin_pressed.

signal coin_pressed(tier: String, button: MouseButton)

const TIERS := ["platinum", "gold", "silver", "copper"]
const COIN_SIZE := 18.0

var _pairs: Array[HBoxContainer] = []
var _counts: Array[Label] = []

func _init() -> void:
	add_theme_constant_override("separation", 14)
	alignment = BoxContainer.ALIGNMENT_CENTER
	for tier: String in TIERS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 5)
		pair.tooltip_text = tier.capitalize()
		pair.mouse_filter = Control.MOUSE_FILTER_PASS
		pair.gui_input.connect(_on_pair_input.bind(tier))
		add_child(pair)
		_pairs.append(pair)
		pair.add_child(coin_picture(tier))
		var count := Label.new()
		count.text = "0"
		count.add_theme_font_size_override("font_size", 15)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(count)
		_counts.append(count)

# The kit's coin of one tier, at the size a purse draws it (a field that
# takes an amount of that coin shows the same picture beside it).
static func coin_picture(tier: String) -> TextureRect:
	var coin := TextureRect.new()
	coin.texture = UITheme.kit_texture("currency_" + tier)
	coin.custom_minimum_size = Vector2(COIN_SIZE, COIN_SIZE)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.tooltip_text = tier.capitalize()
	return coin

# The purse as a column: the four coins one under another, each with its
# count to its right (the Character window's inventory column).
func stack_vertically() -> void:
	vertical = true
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 6)

func show_coins(platinum: int, gold: int, silver: int, copper: int) -> void:
	var amounts := [platinum, gold, silver, copper]
	for i in _counts.size():
		_counts[i].text = str(amounts[i])

# How many of `tier` the row shows.
func shown(tier: String) -> int:
	return int(_counts[TIERS.find(tier)].text)

# Makes each coin answer a press (coin_pressed) and say what a press does:
# "Platinum: right-click to deposit all of it".
func set_action_hint(hint: String) -> void:
	for i in _pairs.size():
		_pairs[i].mouse_filter = Control.MOUSE_FILTER_STOP
		_pairs[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_pairs[i].tooltip_text = "%s: %s" % [String(TIERS[i]).capitalize(), hint]

func _on_pair_input(event: InputEvent, tier: String) -> void:
	if event is InputEventMouseButton and event.pressed:
		coin_pressed.emit(tier, event.button_index)
