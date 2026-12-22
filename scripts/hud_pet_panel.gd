extends DraggablePanel
# The pet's plate: its name and level, its hit points, and the five commands
# as buttons, each wearing its mark (the words are the tooltips). Shown while
# the player has a pet. Each button is the /pet command it names, through the
# same PetManager call the command uses (owner, 2026-10-07: "Buttons for
# attack, guard, etc. would be terrific"); the server decides what the pet
# then does.
#
# The frame is scenes/hud_pet_panel.tscn.

const BODY_WIDTH := 214.0
# Each command: its status glyph, what the tooltip says, the PetManager call.
const COMMANDS := [
	["pet_attack", "Attack your target", "command_attack"],
	["pet_back", "Back off", "command_back"],
	["pet_guard", "Guard this spot", "command_guard"],
	["pet_follow", "Follow you", "command_follow"],
	["pet_sit", "Sit and do nothing", "command_passive"],
]

@onready var _frame: Control = $Frame
@onready var _name_label: Label = $Frame/NameRow/Name
@onready var _level_label: Label = $Frame/NameRow/Level
@onready var _hp_bar: ProgressBar = $Frame/HpBar
@onready var _commands_row: HBoxContainer = $Frame/Commands

func _ready() -> void:
	_frame.custom_minimum_size.x = BODY_WIDTH
	UITheme.style_bar(_hp_bar, UITheme.C_BAR_HP, false)
	for entry: Array in COMMANDS:
		var button := UITheme.make_glyph_button(Glyphs.status(entry[0]), entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(Callable(PetManager, entry[2]))
		_commands_row.add_child(button)
	fit_content(_frame, PLATE_INSET)

	PetManager.pet_summoned.connect(_on_pet_summoned)
	PetManager.pet_dismissed.connect(func() -> void: visible = false)
	PetManager.pet_died.connect(func(_pet: Variant) -> void: visible = false)
	PetManager.pet_hp_changed.connect(_on_hp_changed)

func _on_pet_summoned(pet: Variant) -> void:
	if pet == null or not is_instance_valid(pet):
		return
	_name_label.text = pet.pet_name
	_level_label.text = "Level %d" % pet.level
	_hp_bar.max_value = pet.max_hp
	_hp_bar.value = pet.hp
	visible = true

func _on_hp_changed(current: float, maximum: float) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value = current

# What the plate says, and its commands by tooltip (the probes read these).
func shown_name() -> String:
	return _name_label.text

func shown_level() -> String:
	return _level_label.text

func command_tips() -> PackedStringArray:
	var out := PackedStringArray()
	for child in _commands_row.get_children():
		out.append((child as Button).tooltip_text)
	return out
