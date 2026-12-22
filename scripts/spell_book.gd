class_name SpellBook
extends DraggablePanel
# The book: every spell and every skill the character's class has at their
# level, as two tabs over one list (a pure caster has only Spells, a pure
# fighter only Skills), and under it what the chosen one does.
#
# A click on a row reads it. For a spell it also, when the character is
# sitting, stages it to be memorized: the next click on a gem of the spell
# bar memorizes it there (Memorize; the server keeps the bar). For a skill it
# picks the skill up, and the next click on a hotbar slot places it. A second
# click on the staged row puts it down again.
#
# The frame is scenes/spell_book.tscn; this script fills the list and the
# detail.

enum Kind { SPELLS, SKILLS }

const KIND_NAMES := ["Spells", "Skills"]
const VISIBLE_ROWS := 6
const BODY_WIDTH := 404.0
const PICTURE_SIZE := 52.0
const NO_RECAST := "none"
const HINTS := {
	"spell_stand": "Sit down to memorize a spell.",
	"spell_sit": "Click a spell, then a gem on the spell bar, to memorize it.",
	"spell_staged": "Now click a gem on the spell bar.",
	"skill": "Click a skill, then a hotbar slot, to place it.",
	"skill_carried": "Now click a hotbar slot.",
	"empty": "Your class has learned nothing yet.",
}

# The kinds this character has anything of, in tab order.
var _kinds: Array[int] = []
var _kind: int = Kind.SPELLS
# True once the player has clicked a tab. Until then the book opens on the
# first kind the character has, whichever list happened to be filled first.
var _kind_picked: bool = false
# What the list shows now, in its order: SpellData or SkillData.
var _listed: Array = []
var _picture: UISlot

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _tabs: TabRow = $Frame/Body/VBox/Mode
@onready var _list: UIRowList = $Frame/Body/VBox/List
@onready var _head: HBoxContainer = $Frame/Body/VBox/Detail/Pad/VBox/Head
@onready var _entry_name: Label = $Frame/Body/VBox/Detail/Pad/VBox/Head/Names/EntryName
@onready var _entry_kind: Label = $Frame/Body/VBox/Detail/Pad/VBox/Head/Names/Kind
@onready var _about: Label = $Frame/Body/VBox/Detail/Pad/VBox/About/Text
@onready var _numbers: Label = $Frame/Body/VBox/Detail/Pad/VBox/Numbers
@onready var _hint: Label = $Frame/Body/VBox/Hint

func _ready() -> void:
	($Frame/Body/VBox as Control).custom_minimum_size.x = BODY_WIDTH
	_header.close_pressed.connect(func() -> void: visible = false)
	# The chosen entry's picture, in a slot frame at the head of the detail.
	_picture = UISlot.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(_picture)
	_head.move_child(_picture, 0)
	_tabs.tab_chosen.connect(func(index: int) -> void:
		_kind_picked = true
		_set_kind(_kinds[index]))
	_list.set_visible_rows(VISIBLE_ROWS)
	_list.row_pressed.connect(_on_row_pressed)
	Spells.spells_changed.connect(_rebuild)
	Skills.skills_changed.connect(_rebuild)
	Memorize.candidate_changed.connect(func(_spell: Variant) -> void: _sync_staged())
	SocialHotkeys.skill_carry_changed.connect(func(_skill: Variant) -> void: _sync_staged())
	visibility_changed.connect(_on_visibility_changed)
	_rebuild()
	fit_content(_frame)
	centre_when_first_shown()

# ── The tabs and the list ────────────────────────────────────────────────────

# A pure caster sees only Spells, a pure fighter only Skills, a hybrid both:
# by what the lists hold, not by a table of classes, so it stays right as the
# definitions change. With neither, the book is an empty Spells page.
func _rebuild() -> void:
	_kinds.clear()
	if Spells.available.size() > 0 or Skills.available.is_empty():
		_kinds.append(Kind.SPELLS)
	if Skills.available.size() > 0:
		_kinds.append(Kind.SKILLS)
	var names := PackedStringArray()
	for k in _kinds:
		names.append(KIND_NAMES[k])
	_tabs.set_tabs(names)
	_tabs.visible = _kinds.size() > 1
	if not _kind_picked or not _kinds.has(_kind):
		_kind = _kinds[0]
	# A staged spell the class no longer has (a rank that went with a level)
	# is put down.
	if Memorize.candidate != null and not Spells.available.has(Memorize.candidate):
		Memorize.clear()
	_set_kind(_kind)

func _set_kind(kind: int) -> void:
	_kind = kind
	_tabs.current = _kinds.find(kind)
	_listed.clear()
	var entries := []
	if kind == Kind.SPELLS:
		for spell: SpellData in Spells.available:
			_listed.append(spell)
			entries.append({
				"text": spell.spell_name,
				"picture": Icons.spell(spell.spell_name),
				"right": "%d MP" % int(spell.mana_cost) if spell.mana_cost > 0.0 else "",
			})
	else:
		for skill: SkillData in Skills.available:
			_listed.append(skill)
			entries.append({
				"text": skill.skill_name,
				"picture": Icons.skill(skill.skill_name),
				"right": "%d ST" % int(skill.stamina_cost) if skill.stamina_cost > 0.0 else "",
			})
	_list.set_rows(entries)
	# What is staged stays lit through a rebuild and a change of tab. A click
	# on its row puts it down, so it has to be seen to be staged: unlit, the
	# click meant to choose it un-staged it, and the gem clicked next cast the
	# spell already in it.
	var staged: Variant = Memorize.candidate if kind == Kind.SPELLS else SocialHotkeys.carried_skill
	_list.selected = _listed.find(staged) if staged != null else -1
	_sync_staged()

# The rows as text (the probes read these).
func row_text(index: int) -> String:
	var r := _list.row(index)
	return r.shown_text() if r != null else ""

func row_cost(index: int) -> String:
	var r := _list.row(index)
	return r.shown_right() if r != null else ""

func row_count() -> int:
	return _list.row_count()

func shown_kinds() -> PackedStringArray:
	var names := PackedStringArray()
	for k in _kinds:
		names.append(KIND_NAMES[k])
	return names

# The row lit now, or -1 (the probes read this).
func chosen_row() -> int:
	return _list.selected

# Press a row as a left click on it does (the probes call this).
func press_row(index: int) -> void:
	_list.selected = index
	_on_row_pressed(index, MOUSE_BUTTON_LEFT)

func _on_row_pressed(index: int, button: MouseButton) -> void:
	if button != MOUSE_BUTTON_LEFT or index < 0 or index >= _listed.size():
		return
	var entry: Variant = _listed[index]
	if entry is SpellData:
		# Staging is for the seated: memorizing is done sitting. Standing,
		# the row is only read.
		if _is_sitting():
			if Memorize.candidate == entry:
				Memorize.clear()
			else:
				Memorize.set_candidate(entry)
		else:
			Memorize.clear()
	elif entry is SkillData:
		if SocialHotkeys.carried_skill == entry:
			SocialHotkeys.clear_skill_carry()
		else:
			SocialHotkeys.begin_skill_carry(entry)
	_show_detail(entry)
	_refresh_hint()

# The staged spell or carried skill changed somewhere (a gem took it, the
# hotbar placed it): the hint follows.
func _sync_staged() -> void:
	var chosen: Variant = _listed[_list.selected] if _list.selected >= 0 and _list.selected < _listed.size() else null
	_show_detail(chosen)
	_refresh_hint()

# ── The chosen entry ─────────────────────────────────────────────────────────

func _show_detail(entry: Variant) -> void:
	_head.visible = entry != null
	_numbers.visible = entry != null
	if entry == null:
		_about.text = HINTS["empty"] if _listed.is_empty() else "Choose one to read it."
		return
	if entry is SpellData:
		var spell: SpellData = entry
		_picture.show_entry(Icons.spell(spell.spell_name), spell.spell_name)
		_entry_name.text = spell.spell_name
		var school := String(CastingSkillDefinitions.DISPLAY.get(spell.discipline, ""))
		var cast := "%.1f s cast" % spell.cast_time if spell.cast_time > 0.0 else "instant"
		_entry_kind.text = "%s  /  %s" % [school, cast] if school != "" else cast
		_about.text = spell.description
		var parts := PackedStringArray(["Mana %d" % int(spell.mana_cost)])
		var reach := Spells.spell_range_text(spell)
		if reach != "":
			parts.append("Range %s" % reach)
		parts.append("Recast %s" % ("%.0f s" % spell.cooldown if spell.cooldown > 0.0 else NO_RECAST))
		_numbers.text = "     ".join(parts)
	else:
		var skill: SkillData = entry
		_picture.show_entry(Icons.skill(skill.skill_name), skill.skill_name)
		_entry_name.text = skill.skill_name
		_entry_kind.text = "Skill"
		_about.text = skill.description
		var parts := PackedStringArray(["Stamina %d" % int(skill.stamina_cost)])
		parts.append("Recast %s" % ("%.0f s" % skill.cooldown if skill.cooldown > 0.0 else NO_RECAST))
		if skill.damage_multiplier > 0.0 and not is_equal_approx(skill.damage_multiplier, 1.0):
			parts.append("Damage %.1fx" % skill.damage_multiplier)
		_numbers.text = "     ".join(parts)

# What the detail and the hint say (the probes read these).
func shown_entry() -> String:
	return _entry_name.text if _head.visible else ""

func shown_numbers() -> String:
	return _numbers.text if _numbers.visible else ""

func shown_hint() -> String:
	return _hint.text

func _refresh_hint() -> void:
	if _listed.is_empty():
		_hint.text = ""
	elif _kind == Kind.SKILLS:
		_hint.text = HINTS["skill_carried"] if SocialHotkeys.carried_skill != null else HINTS["skill"]
	elif Memorize.candidate != null:
		_hint.text = HINTS["spell_staged"]
	else:
		_hint.text = HINTS["spell_sit"] if _is_sitting() else HINTS["spell_stand"]

func _is_sitting() -> bool:
	for n in get_tree().get_nodes_in_group("player"):
		if n is PlayerCharacter:
			return n.state == PlayerCharacter.PlayerState.SITTING
	return false

func _on_visibility_changed() -> void:
	# Closing the book puts a staged spell down: the gem click belongs to the
	# same gesture, and a spell still staged after a close and reopen is more
	# surprising than helpful.
	if not visible:
		Memorize.clear()
	else:
		_watch_player()
		_refresh_hint()

# The hint says to sit or what to click, so it follows the player sitting
# down and standing up while the book is open. The player's body is found the
# first time the book is shown with one in the world.
var _player_watched: PlayerCharacter = null

func _watch_player() -> void:
	if is_instance_valid(_player_watched):
		return
	for n in get_tree().get_nodes_in_group("player"):
		if n is PlayerCharacter:
			_player_watched = n
			n.state_changed.connect(_on_player_state_changed)
			return

func _on_player_state_changed(_state: int) -> void:
	_refresh_hint()
