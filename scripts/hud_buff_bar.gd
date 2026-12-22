extends DraggablePanel
# The player's own buffs, beside the player frame: one BuffIcon each (the
# picture of the spell or skill that gave it, the time left under it), eight
# to a row. The strip has no frame of its own, is exactly as big as its
# icons, and is hidden while there are none, so an empty strip never takes a
# click meant for the world. Drag it by an icon.
#
# BuffManager holds the buffs (the server's word); this only draws them.

const COLUMNS := 8
# The absorb shield with no spell named for it.
const UNNAMED_SHIELD := "Shield"
# The buff book's single-buff readers, each with the name shown when the buff
# carries none of its own.
const NAMELESS := {
	"speed": "Spirit of Wolf",
	"haste": "Haste",
	"mp_regen": "Clarity",
	"stat": "Focused",
	"breath": "Enduring Breath",
	"damage_shield": "Thorns",
}

@onready var _grid: GridContainer = $Grid
# One per icon: {"icon": BuffIcon, "read": Callable}. `read` gives the
# seconds left (a float) or a word for the time's place (a String).
var _entries: Array = []

func _ready() -> void:
	_grid.columns = COLUMNS
	fit_content(_grid, 0.0)
	BuffManager.buffs_changed.connect(_rebuild)
	_rebuild()

func _process(_delta: float) -> void:
	for entry: Dictionary in _entries:
		var now: Variant = (entry["read"] as Callable).call()
		var icon: BuffIcon = entry["icon"]
		if now is String:
			icon.set_note(now)
		else:
			icon.set_time(float(now))

func _rebuild() -> void:
	_entries.clear()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()

	for hot in BuffManager.get_hots():
		var hot_name: String = hot.spell_name
		_add(hot_name, func() -> Variant: return _named_remaining(BuffManager.get_hots(), "spell_name", hot_name))
	if BuffManager.get_absorb_hp() > 0.0:
		var source := BuffManager.get_absorb_source()
		_add(source if source != "" else UNNAMED_SHIELD, func() -> Variant: return "%d hp" % int(BuffManager.get_absorb_hp()))
	if BuffManager.get_evade_remaining() > 0.0:
		_add("Evade", func() -> Variant: return BuffManager.get_evade_remaining())
	var singles := {
		"speed": BuffManager.get_speed_buff,
		"haste": BuffManager.get_haste_buff,
		"mp_regen": BuffManager.get_mp_regen_buff,
		"stat": BuffManager.get_stat_buff,
		"breath": BuffManager.get_water_breathing,
		"damage_shield": BuffManager.get_damage_shield,
	}
	for key: String in singles:
		var reader: Callable = singles[key]
		var buff: Dictionary = reader.call()
		if not buff.is_empty():
			_add(String(buff.get("buff_name", NAMELESS[key])),
				func() -> Variant: return float((reader.call() as Dictionary).get("remaining", 0.0)))
	for stat_buff in BuffManager.get_primary_stat_buffs():
		var stat_name: String = stat_buff.buff_name
		_add(stat_name, func() -> Variant: return _named_remaining(BuffManager.get_primary_stat_buffs(), "buff_name", stat_name))
	if BuffManager.is_stealthed():
		_add("Hidden", func() -> Variant: return BuffManager.get_stealth_remaining())
	if BuffManager.is_lich_form():
		_add("Lich Form", func() -> Variant: return "On")

	visible = not _entries.is_empty()
	set_process(visible)
	_process(0.0)

func _add(shown_name: String, read: Callable) -> void:
	var icon := BuffIcon.new()
	icon.show_buff(shown_name)
	_grid.add_child(icon)
	_entries.append({"icon": icon, "read": read})

# The seconds left on the buff of that name in a list the buff book gave.
static func _named_remaining(buffs: Array, name_key: String, wanted: String) -> float:
	for buff in buffs:
		if buff.get(name_key) == wanted:
			return float(buff.get("remaining"))
	return 0.0

# What the strip shows, in order, as "name time" (the probes read this).
func shown() -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in _entries:
		var icon: BuffIcon = entry["icon"]
		out.append(("%s %s" % [icon.buff_name, icon.shown_time()]).strip_edges())
	return out
