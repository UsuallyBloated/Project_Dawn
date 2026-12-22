class_name CoinRow
extends HBoxContainer
# A purse, drawn: the four coins (platinum, gold, silver, copper), each the
# kit's coin beside how many are carried. The stacks are shown as they are and
# never reduced (a 4,000-copper hoard reads 4000 copper): every coin has
# weight. One row for every window that shows money.

const TIERS := ["platinum", "gold", "silver", "copper"]
const COIN_SIZE := 18.0

var _counts: Array[Label] = []

func _init() -> void:
	add_theme_constant_override("separation", 14)
	alignment = BoxContainer.ALIGNMENT_CENTER
	for tier: String in TIERS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 5)
		pair.tooltip_text = tier.capitalize()
		pair.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(pair)
		var coin := TextureRect.new()
		coin.texture = UITheme.kit_texture("currency_" + tier)
		coin.custom_minimum_size = Vector2(COIN_SIZE, COIN_SIZE)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(coin)
		var count := Label.new()
		count.text = "0"
		count.add_theme_font_size_override("font_size", 15)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(count)
		_counts.append(count)

func show_coins(platinum: int, gold: int, silver: int, copper: int) -> void:
	var amounts := [platinum, gold, silver, copper]
	for i in _counts.size():
		_counts[i].text = str(amounts[i])
