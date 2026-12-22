extends DraggablePanel
# The Character window: who the character is, what they wear, three pages
# under that (their stats, their skills, how each faction regards them), and
# what they carry in a column at the right (InventoryPanel). It took the
# place of three windows: the character sheet, the paperdoll and the
# inventory.
#
# The frame is scenes/character_window.tscn. This script fills it: the ten
# equipment slots either side of the well (a UISlot each, wearing the mark of
# what goes there until something does), the stat rows, one group of skill
# rows per skill tracker, and the faction rows. Everything it shows is read
# from the autoloads that hold it; a click on a slot asks Equipment, which
# asks the server.

const HINT_UNEQUIP := "Right-click to unequip"
const NO_VALUE := "-"

# The Stats page, read across in two columns. Each row: its id, its name, and
# what the stat does (the tooltip).
const STATS := [
	["strength", "Strength", "Raw physical power. Adds to the damage of every melee blow and to how much you can carry."],
	["agility", "Agility", "Speed and reflexes. Raises your chance to dodge."],
	["constitution", "Constitution", "Physical toughness. Raises your hit points."],
	["dexterity", "Dexterity", "Hand and eye. Steadies ranged attacks."],
	["intelligence", "Intelligence", "Arcane knowledge. Raises the mana of the arcane casters."],
	["wisdom", "Wisdom", "Insight and attunement. Raises the mana of priests."],
	["charisma", "Charisma", "Force of personality. Colours how people and merchants take to you."],
	["armor", "Armor", "Armor class, the sum of what you wear. More of it takes more off every physical blow."],
	["attack", "Attack", "The damage one blow of your main hand does: the weapon's own range, plus one for every five Strength."],
	["weight", "Weight", "Everything you carry (coins, bags and what you wear) against your capacity of 10 plus Strength. Over it you move slower; at twice it your stamina stops coming back."],
]
# How wide the value at a row's right is kept, so a page's rows line up.
const SKILL_VALUE_WIDTH := 74.0
# How tall the Skills and Factions pages are (six rows); longer lists scroll,
# and a window dragged taller shows more.
const LIST_HEIGHT := 6 * UIRow.READING_HEIGHT + 5 * 2.0
# The least width of everything under the header, so the bars in the well and
# the two columns of stats have room.
const BODY_WIDTH := 404.0
const ALIGNMENT_ROW := "Alignment"
const NO_FACTIONS := "No faction has taken notice of you yet."
# The first faction level that is a good one, and the last that is hostile.
const AMIABLE_LEVEL := 5
const THREATENING_LEVEL := 1

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _name: Label = $Frame/Body/Cols/VBox/NameRow/Name
@onready var _who: Label = $Frame/Body/Cols/VBox/NameRow/Who
@onready var _left: VBoxContainer = $Frame/Body/Cols/VBox/Worn/Left
@onready var _right: VBoxContainer = $Frame/Body/Cols/VBox/Worn/Right
@onready var _emblem: TextureRect = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Emblem
@onready var _hp_bar: ProgressBar = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/HPBar
@onready var _mp_bar: ProgressBar = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/MPBar
@onready var _st_bar: ProgressBar = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/STBar
@onready var _xp_bar: ProgressBar = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/XPBar
@onready var _hp_value: Label = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/V_HP
@onready var _mp_value: Label = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/V_MP
@onready var _st_value: Label = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/V_ST
@onready var _xp_value: Label = $Frame/Body/Cols/VBox/Worn/Well/Pad/VBox/Vitals/V_XP
@onready var _stats_page: GridContainer = $Frame/Body/Cols/VBox/Pages/Stats
@onready var _skills_scroll: ScrollContainer = $Frame/Body/Cols/VBox/Pages/Skills
@onready var _skills_list: VBoxContainer = $Frame/Body/Cols/VBox/Pages/Skills/List
@onready var _factions_scroll: ScrollContainer = $Frame/Body/Cols/VBox/Pages/Factions
@onready var _factions_list: VBoxContainer = $Frame/Body/Cols/VBox/Pages/Factions/List
@onready var _inventory: InventoryPanel = $Frame/Body/Cols/Inventory

var _slots: Dictionary = {}       # equipment slot name -> UISlot
var _stat_rows: Dictionary = {}   # stat id -> UIRow
# One entry per skill tracker: {caption: Label, tracker: Node, rows: {skill key -> UIRow}}
var _skill_groups: Array = []
var _faction_rows: Array[UIRow] = []
var _no_factions: Label
var _tooltip: PanelContainer
var _tooltip_label: Label

func _ready() -> void:
	_header.close_pressed.connect(func() -> void: visible = false)
	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	_inventory.attach(self, _tooltip, _tooltip_label)
	($Frame/Body/Cols/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_build_slots()
	_build_vitals()
	_build_stats()
	_build_skills()
	_build_factions()
	fit_content(_frame)
	centre_when_first_shown()

	PlayerStats.hp_changed.connect(func(_c: float, _m: float) -> void: _refresh_vitals())
	PlayerStats.mp_changed.connect(func(_c: float, _m: float) -> void: _refresh_vitals())
	PlayerStats.stamina_changed.connect(func(_c: float, _m: float) -> void: _refresh_vitals())
	PlayerStats.xp_changed.connect(func(_xp: int, _next: int) -> void: _refresh_vitals())
	PlayerStats.level_changed.connect(func(_level: int) -> void: _refresh_all())
	PlayerStats.stats_changed.connect(_refresh_all)
	PlayerStats.character_applied.connect(_refresh_all)
	Equipment.equipment_changed.connect(_on_equipment_changed)
	Encumbrance.encumbrance_changed.connect(func(_w: float, _c: float) -> void: _refresh_stats())
	# Armor on the Stats page is each worn piece scaled by its armor skill, so
	# it follows those skills as well as what is worn.
	ArmorSkills.skill_advanced.connect(func(_skill: String, _value: int, _cap: int) -> void: _refresh_stats())
	ArmorSkills.snapshot_applied.connect(_refresh_stats)
	Alignment.alignment_changed.connect(func(_tier: String, _score: int) -> void: _refresh_factions())
	Alignment.faction_changed.connect(func(_id: String, _n: String, _s: float, _l: int) -> void: _refresh_factions())
	_refresh_all()

func _refresh_all() -> void:
	_refresh_identity()
	_refresh_vitals()
	_refresh_stats()
	_refresh_skills()
	_refresh_factions()
	for slot: String in _slots:
		_refresh_slot(slot)

# ── Who ──────────────────────────────────────────────────────────────────────

func _refresh_identity() -> void:
	_name.text = PlayerStats.player_name if PlayerStats.player_name != "" else NO_VALUE
	var parts := PackedStringArray()
	if PlayerStats.race != "":
		parts.append(PlayerStats.race)
	if PlayerStats.player_class != "":
		parts.append(PlayerStats.player_class)
	_who.text = "%s  /  Lv. %d" % [" ".join(parts) if not parts.is_empty() else NO_VALUE, PlayerStats.level]
	_emblem.texture = Glyphs.class_emblem(PlayerStats.player_class)

# What the name row says, as text (the probes read these).
func shown_name() -> String:
	return _name.text

func shown_who() -> String:
	return _who.text

# ── The well: emblem and vitals ──────────────────────────────────────────────

func _build_vitals() -> void:
	UITheme.style_bar(_hp_bar, UITheme.C_BAR_HP, false)
	UITheme.style_bar(_mp_bar, UITheme.C_BAR_MANA, false)
	UITheme.style_bar(_st_bar, UITheme.C_BAR_STAMINA, false)
	UITheme.style_bar(_xp_bar, UITheme.C_BAR_XP, false)

func _refresh_vitals() -> void:
	_show_vital(_hp_bar, _hp_value, PlayerStats.hp, PlayerStats.max_hp)
	_show_vital(_mp_bar, _mp_value, PlayerStats.mp, PlayerStats.max_mp)
	_show_vital(_st_bar, _st_value, PlayerStats.stamina, PlayerStats.max_stamina)
	var next := maxi(PlayerStats.xp_to_next, 1)
	_xp_bar.max_value = next
	_xp_bar.value = PlayerStats.xp
	# Whole percents, rounded down: 100% is a level, never shown short of one.
	_xp_value.text = "%d%%" % int(floor(100.0 * PlayerStats.xp / next))
	_xp_value.tooltip_text = "%d of %d experience to level %d" % [PlayerStats.xp, PlayerStats.xp_to_next, PlayerStats.level + 1]
	_xp_value.mouse_filter = Control.MOUSE_FILTER_PASS

func _show_vital(bar: ProgressBar, value: Label, current: float, maximum: float) -> void:
	bar.max_value = maxf(maximum, 1.0)
	bar.value = current
	value.text = "%d / %d" % [int(current), int(maximum)]

# ── Equipment ────────────────────────────────────────────────────────────────

func _build_slots() -> void:
	# Paperdoll has the slots' order and names (the Inspect window's too).
	for pair in [[_left, Paperdoll.LEFT], [_right, Paperdoll.RIGHT]]:
		for slot_name: String in pair[1]:
			var cell := UISlot.new()
			cell.set_empty_mark(slot_name)
			cell.gui_input.connect(_on_slot_input.bind(slot_name))
			cell.mouse_entered.connect(_on_slot_hover.bind(slot_name))
			cell.mouse_exited.connect(func() -> void: _tooltip.visible = false)
			(pair[0] as VBoxContainer).add_child(cell)
			_slots[slot_name] = cell

# What the character carries: the column at the window's right.
func inventory() -> InventoryPanel:
	return _inventory

# The slot a piece of equipment is worn in, or null (the probes and the
# inventory read this).
func slot_cell(slot_name: String) -> UISlot:
	return _slots.get(slot_name)

func _on_equipment_changed(slot_name: String, _item: Variant) -> void:
	_refresh_slot(slot_name)
	_refresh_stats()

func _refresh_slot(slot_name: String) -> void:
	var cell: UISlot = _slots.get(slot_name)
	if cell == null:
		return
	var item: ItemData = Equipment.equipped.get(slot_name)
	if item == null:
		cell.show_stack(null)
	else:
		# The count is the arrows left in the quiver; one for any worn piece.
		cell.show_stack({"item": item, "count": int(Equipment.equipped_counts.get(slot_name, 1))})

# What a slot's tooltip says.
func slot_tooltip_text(slot_name: String) -> String:
	var item: ItemData = Equipment.equipped.get(slot_name)
	if item == null:
		return "%s (empty)" % Paperdoll.title(slot_name)
	return item_tooltip_text(item, HINT_UNEQUIP)

func _on_slot_hover(slot_name: String) -> void:
	_tooltip_label.text = slot_tooltip_text(slot_name)
	show_tooltip_beside(_tooltip, _slots[slot_name])

# A right click takes the piece off into the bags. A left click with something
# in the hand wears it here (the piece it replaces comes back onto the hand,
# the server's swap); with an empty hand it lifts the worn piece onto it.
func _on_slot_input(event: InputEvent, slot_name: String) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		Equipment.request_unequip(slot_name)
		_tooltip.visible = false
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if Inventory.cursor_slot != null:
		Equipment.request_equip_from(NetProtocol.INV_LOCATION_CURSOR, 0, Inventory.cursor_slot["item"], slot_name)
	elif Equipment.equipped.get(slot_name) != null:
		Equipment.request_unequip_to_cursor(slot_name)
	else:
		return
	_tooltip.visible = false
	get_viewport().set_input_as_handled()

# ── Stats ────────────────────────────────────────────────────────────────────

func _build_stats() -> void:
	for i in STATS.size():
		var stat: Array = STATS[i]
		var row := UIRow.new()
		row.set_reading()
		# Striped by line, so the two columns stripe together.
		@warning_ignore("integer_division")
		row.set_striped((i / _stats_page.columns) % 2 == 1)
		# The page is as tall as the two lists beside it; its rows share that.
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.mouse_entered.connect(_on_stat_hover.bind(row, String(stat[1]), String(stat[2])))
		row.mouse_exited.connect(func() -> void: _tooltip.visible = false)
		_stats_page.add_child(row)
		_stat_rows[stat[0]] = row

func _on_stat_hover(row: UIRow, stat_name: String, about: String) -> void:
	_tooltip_label.text = "%s\n%s" % [stat_name, about]
	show_tooltip_beside(_tooltip, row)

# A stat's value as its row shows it (the probes read this).
func shown_stat(stat_id: String) -> String:
	var row: UIRow = _stat_rows.get(stat_id)
	return row.shown_right() if row != null else ""

func _refresh_stats() -> void:
	for stat: Array in STATS:
		var id: String = stat[0]
		var row: UIRow = _stat_rows[id]
		row.show_row(null, String(stat[1]), _stat_value(id))
		row.set_right_color(_weight_color() if id == "weight" else Color.TRANSPARENT)

func _stat_value(id: String) -> String:
	match id:
		"armor":
			return str(Equipment.get_armor_class())
		"attack":
			return _attack_range()
		"weight":
			return "%.1f / %.1f" % [Encumbrance.total_weight, Encumbrance.capacity]
	return str(PlayerStats.get(id))

func _attack_range() -> String:
	@warning_ignore("integer_division")
	var str_bonus: int = PlayerStats.strength / 5
	var weapon: ItemData = Equipment.equipped.get("weapon")
	if weapon != null and weapon.weapon_damage_max > 0:
		return "%d - %d" % [weapon.weapon_damage_min + str_bonus, weapon.weapon_damage_max + str_bonus]
	return "%d - %d" % [1 + str_bonus, 4 + str_bonus]

# The weight's colour at the two penalty thresholds (Encumbrance: over
# capacity slows movement, at twice it stamina stops coming back).
func _weight_color() -> Color:
	if Encumbrance.total_weight >= Encumbrance.capacity * Encumbrance.OVERLOADED_RATIO:
		return UITheme.C_OVERLOADED
	if Encumbrance.total_weight > Encumbrance.capacity:
		return UITheme.C_ENCUMBERED
	return Color.TRANSPARENT

# ── Skills ───────────────────────────────────────────────────────────────────

# One group per skill tracker: a caption, then a row per skill the class
# trains (its score, its cap, and a bar of how far along it is).
func _build_skills() -> void:
	_skills_scroll.custom_minimum_size.y = LIST_HEIGHT
	for group in [
			["Combat", WeaponSkills, WeaponSkillDefinitions.ALL, WeaponSkillDefinitions.DISPLAY],
			["Armor", ArmorSkills, ArmorSkillDefinitions.ALL, ArmorSkillDefinitions.DISPLAY],
			["Casting", CastingSkills, CastingSkillDefinitions.ALL, CastingSkillDefinitions.DISPLAY],
			["Other", UtilitySkills, UtilitySkillDefinitions.ALL, UtilitySkillDefinitions.DISPLAY]]:
		var caption := Label.new()
		caption.text = group[0]
		caption.theme_type_variation = &"DimLabel"
		caption.add_theme_font_size_override("font_size", 14)
		_skills_list.add_child(caption)
		var tracker: Node = group[1]
		var names: Dictionary = group[3]
		var rows := {}
		for skill: String in group[2]:
			var row := UIRow.new()
			row.set_reading()
			row.set_right_width(SKILL_VALUE_WIDTH)
			row.set_meta("skill_name", String(names.get(skill, skill)))
			_skills_list.add_child(row)
			rows[skill] = row
		_skill_groups.append({"caption": caption, "tracker": tracker, "rows": rows})
		tracker.skill_advanced.connect(func(_skill: String, _value: int, _cap: int) -> void: _refresh_skills())
		# The enter-world snapshot lands after this window is built and sets
		# the real scores without a skill_advanced; this paints them.
		tracker.snapshot_applied.connect(_refresh_skills)

# A skill's row, by its tracker's place in the list (0 Combat, 1 Armor,
# 2 Casting, 3 Other) and its key; null for one that is not there.
func skill_row(group: int, skill: String) -> UIRow:
	return _skill_groups[group]["rows"].get(skill) if group < _skill_groups.size() else null

func _refresh_skills() -> void:
	for group: Dictionary in _skill_groups:
		var tracker: Node = group["tracker"]
		var shown := 0
		for skill: String in group["rows"]:
			var row: UIRow = group["rows"][skill]
			var cap: int = tracker.get_cap(skill)
			# A skill the class never trains has no cap and no row.
			row.visible = cap > 0
			if cap <= 0:
				continue
			var current: int = tracker.get_current(skill)
			row.show_row(null, String(row.get_meta("skill_name")), "%d / %d" % [current, cap])
			row.set_bar(float(current) / cap)
			row.set_striped(shown % 2 == 1)
			shown += 1
		(group["caption"] as Label).visible = shown > 0

# ── Factions ─────────────────────────────────────────────────────────────────

func _build_factions() -> void:
	_factions_scroll.custom_minimum_size.y = LIST_HEIGHT
	_no_factions = Label.new()
	_no_factions.text = NO_FACTIONS
	_no_factions.theme_type_variation = &"DimLabel"
	_no_factions.add_theme_font_size_override("font_size", 14)
	_factions_list.add_child(_no_factions)

# The rows of the Factions page as [name, regard] pairs, the alignment first
# (the probes read this).
func shown_factions() -> Array:
	var out := []
	for row in _faction_rows:
		if row.visible:
			out.append([row.shown_text(), row.shown_right()])
	return out

func _refresh_factions() -> void:
	# The alignment, then every faction the server has told us of, by name.
	var entries := [[ALIGNMENT_ROW, Alignment.alignment_tier, _tier_color(Alignment.alignment_tier)]]
	var known: Array = Alignment.factions.values()
	known.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	for faction: Dictionary in known:
		var level := int(faction["level"])
		entries.append([String(faction["name"]), Alignment.faction_level_name(level), _regard_color(level)])
	while _faction_rows.size() < entries.size():
		var row := UIRow.new()
		row.set_reading()
		_factions_list.add_child(row)
		_faction_rows.append(row)
	for i in _faction_rows.size():
		var row := _faction_rows[i]
		row.visible = i < entries.size()
		if not row.visible:
			continue
		row.show_row(null, entries[i][0], entries[i][1])
		row.set_right_color(entries[i][2])
		row.set_striped(i % 2 == 1)
	# The hint sits under the alignment until a faction is known.
	_no_factions.visible = known.is_empty()
	_factions_list.move_child(_no_factions, -1)

func _regard_color(level: int) -> Color:
	if level >= AMIABLE_LEVEL:
		return UITheme.palette_colour("good")
	if level <= THREATENING_LEVEL:
		return UITheme.palette_colour("warning")
	return Color.TRANSPARENT

func _tier_color(tier: String) -> Color:
	match tier:
		"Exalted", "Good":
			return UITheme.palette_colour("good")
		"Bad", "Evil":
			return UITheme.palette_colour("warning")
	return Color.TRANSPARENT
