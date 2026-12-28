class_name UISlot
extends Panel
# One square slot: what the hotbar, the spell bar, the inventory, a bag, the
# bank and the paperdoll each show an item, a spell or a skill in. Built once
# here so every slot in the game has the same frame, inset, key tab, count,
# cooldown and hover, all from the kit (the frames are theme variations, so
# they follow the UI colour). The owner connects the Panel's own signals
# (gui_input, mouse_entered) and tells the slot what to show.

const SIZE := 52.0
# The picture sits inside the frame's rail (the kit: "inset the item by 6 px").
const INSET := 6.0
const FRAME := &"SlotCell"
const FRAME_HOVER := &"SlotCellHover"
const FRAME_SELECTED := &"SlotCellSelected"
# The theme type the empty-slot marks are icons of.
const MARKS := &"SlotMark"
const COOLDOWN_SHADE := Color(0.0, 0.0, 0.0, 0.66)
const PROGRESS_FILL := Color(0.45, 0.62, 0.95, 0.5)
const LOCKED_ALPHA := 0.35
# Behind an uncommon, rare or epic item; a common one has the plain slot.
const RARITY_WASH := {
	ItemData.Rarity.UNCOMMON: Color(0.25, 0.75, 0.30, 0.28),
	ItemData.Rarity.RARE: Color(0.25, 0.50, 1.00, 0.30),
	ItemData.Rarity.EPIC: Color(0.70, 0.35, 1.00, 0.32),
}

var _rarity: ColorRect
var _mark: TextureRect
var _mark_name: StringName = &""
var _icon: TextureRect
var _name: Label
var _count: Label
var _key_tab: PanelContainer
var _key: Label
var _shade: ColorRect
var _fill: ColorRect
var _seconds: Label
var _lock: Label
var _selected := false
var _hovered := false

func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	theme_type_variation = FRAME
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))

	_rarity = ColorRect.new()
	_inset(_rarity)
	_rarity.visible = false
	add_child(_rarity)

	# What an empty slot is for (the head, a ring): a faint mark from the
	# theme, gone as soon as the slot holds something.
	_mark = TextureRect.new()
	_inset(_mark)
	_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mark.visible = false
	add_child(_mark)

	_icon = TextureRect.new()
	_inset(_icon)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_icon)

	# With no picture the slot shows a name (a social macro's label, an item
	# the icon set does not know).
	_name = _label(&"", 12)
	_inset(_name)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_name.clip_text = true
	_name.visible = false
	add_child(_name)

	# A fill that rises from the foot (a spell being memorized).
	_fill = ColorRect.new()
	_inset(_fill)
	_fill.color = PROGRESS_FILL
	_fill.visible = false
	add_child(_fill)

	# A shade that drains from the top as a cooldown runs out.
	_shade = ColorRect.new()
	_inset(_shade)
	_shade.color = COOLDOWN_SHADE
	_shade.visible = false
	add_child(_shade)

	_seconds = _label(&"", 15)
	_seconds.set_anchors_preset(Control.PRESET_FULL_RECT)
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seconds.add_theme_color_override("font_color", Color.WHITE)
	_seconds.add_theme_color_override("font_outline_color", Color.BLACK)
	_seconds.add_theme_constant_override("outline_size", 4)
	_seconds.visible = false
	add_child(_seconds)

	_lock = _label(&"DimLabel", 12)
	_lock.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lock.visible = false
	add_child(_lock)

	_count = _label(&"", 13)
	_count.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count.offset_right = -INSET
	_count.offset_bottom = -INSET + 2.0
	_count.add_theme_color_override("font_outline_color", Color.BLACK)
	_count.add_theme_constant_override("outline_size", 4)
	add_child(_count)

	# The key that fires the slot, on the kit's little tab at the upper left.
	_key_tab = PanelContainer.new()
	_key_tab.theme_type_variation = &"NumberTab"
	_key_tab.position = Vector2(3.0, 3.0)
	_key_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_tab.visible = false
	add_child(_key_tab)
	_key = _label(&"", 11)
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_tab.add_child(_key)

func _label(variation: StringName, font_size: int) -> Label:
	var l := Label.new()
	l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _inset(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = INSET
	c.offset_top = INSET
	c.offset_right = -INSET
	c.offset_bottom = -INSET
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

# What the slot holds: its picture, or its name where there is no picture.
# Both empty is an empty slot.
func show_entry(picture: Texture2D, entry_name: String = "") -> void:
	_icon.texture = picture
	_name.text = entry_name
	_name.visible = picture == null and entry_name != ""
	_show_mark()

# The mark an empty slot wears, by the equipment slot's name ("head"): the
# theme's SlotMark icon of that name, so it turns with the UI colour.
func set_empty_mark(slot_mark: StringName) -> void:
	_mark_name = slot_mark
	_load_mark()

# Whether the slot is showing its empty mark now (the probes read this).
func shows_mark() -> bool:
	return _mark.visible

func _load_mark() -> void:
	var known := _mark_name != &"" and has_theme_icon(_mark_name, MARKS)
	_mark.texture = get_theme_icon(_mark_name, MARKS) if known else null
	_show_mark()

func _show_mark() -> void:
	_mark.visible = _mark.texture != null and _icon.texture == null and not _name.visible

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _mark != null:
		_load_mark()

# An item stack ({item, count}, or null for an empty slot), as the inventory,
# a bag and the bank hold them: the item's picture (its name where it has
# none), the count, and a wash of its rarity's colour behind it.
func show_stack(stack: Variant) -> void:
	if stack == null:
		show_entry(null)
		set_count(0)
		_rarity.visible = false
		return
	var item: ItemData = stack["item"]
	show_entry(item.icon, item.item_name)
	set_count(int(stack["count"]))
	_rarity.visible = RARITY_WASH.has(item.rarity)
	if _rarity.visible:
		_rarity.color = RARITY_WASH[item.rarity]

# The name and the count the slot holds, as text (the probes read them).
func shown_name() -> String:
	return _name.text

func shown_count() -> String:
	return _count.text

func has_picture() -> bool:
	return _icon.texture != null

# Whether a cooldown's shade is on the slot, and how solid its picture is
# drawn (the probes read these too).
func is_cooling() -> bool:
	return _shade.visible

func picture_alpha() -> float:
	return _icon.modulate.a

# A stack's size; one (or none) shows no number.
func set_count(count: int) -> void:
	_count.text = str(count) if count > 1 else ""

func set_key(text: String) -> void:
	_key.text = text
	_key_tab.visible = text != ""

# The slot the player is being pointed at (a spell waiting to be placed, an
# open bag): the kit's lit frame.
func set_selected(selected: bool) -> void:
	_selected = selected
	_restyle()

# A cooldown: the shade covers the part still to run and the seconds show.
func set_cooldown(remaining: float, total: float) -> void:
	var running := remaining > 0.0 and total > 0.0
	_shade.visible = running
	_seconds.visible = running
	if running:
		_seconds.text = "%.1f" % remaining if remaining < 10.0 else "%d" % int(ceil(remaining))
		_shade.anchor_top = 1.0 - clampf(remaining / total, 0.0, 1.0)
		_shade.offset_top = INSET if _shade.anchor_top <= 0.0 else 0.0

# A fill rising from the foot, 0 to 1; below zero hides it.
func set_progress(ratio: float) -> void:
	_fill.visible = ratio >= 0.0
	if _fill.visible:
		_fill.anchor_top = 1.0 - clampf(ratio, 0.0, 1.0)
		_fill.offset_top = INSET if _fill.anchor_top <= 0.0 else 0.0

# A slot not yet open: dimmed, with a word on it ("Lv 12"); "" opens it.
func set_locked(text: String) -> void:
	_lock.text = text
	_lock.visible = text != ""
	var alpha := LOCKED_ALPHA if text != "" else 1.0
	_key_tab.modulate.a = alpha
	_name.modulate.a = alpha

# How solid the picture is drawn (a spell half-shown while it is memorized).
func set_picture_alpha(alpha: float) -> void:
	_icon.modulate.a = alpha
	_name.modulate.a = alpha

func _set_hovered(hovered: bool) -> void:
	_hovered = hovered
	_restyle()

func _restyle() -> void:
	theme_type_variation = FRAME_SELECTED if _selected else (FRAME_HOVER if _hovered else FRAME)
