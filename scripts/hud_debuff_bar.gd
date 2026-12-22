extends DraggablePanel
# What is holding the player back: mesmerized, rooted, snared, slowed,
# silenced. One BuffIcon each, its frame tinted as harm, under the buff
# strip. The server says what the player is under and for how long (its
# BuffSnapshot for the local player); this filters that to the spells that
# control and counts each down between snapshots. Hidden while there are
# none; drag it by an icon.

const COLUMNS := 8
# The spells that control their target (the server's names).
const CONTROL_SPELLS := [
	"Mesmerize", "Ensnare", "Immobilize", "Ensnaring Roots", "Snare",
	"Slow", "Torpor", "Aria of Dismay", "Spellbreak",
]

@onready var _grid: GridContainer = $Grid
# By spell name: {"icon": BuffIcon, "remaining": float}.
var _entries: Dictionary = {}

func _ready() -> void:
	_grid.columns = COLUMNS
	fit_content(_grid, 0.0)
	Net.world_buff_snapshot.connect(_on_buff_snapshot)
	_show_or_hide()

func _process(delta: float) -> void:
	for spell_name: String in _entries:
		var entry: Dictionary = _entries[spell_name]
		entry["remaining"] = maxf(0.0, float(entry["remaining"]) - delta)
		(entry["icon"] as BuffIcon).set_time(entry["remaining"])

func _on_buff_snapshot(target: int, names: PackedStringArray, durations: PackedFloat32Array) -> void:
	if target != Net.get_player_id():
		return
	var held := {}
	for i in names.size():
		if names[i] in CONTROL_SPELLS:
			held[names[i]] = durations[i] if i < durations.size() else 0.0
	for spell_name: String in _entries.keys():
		if not held.has(spell_name):
			var gone: BuffIcon = _entries[spell_name]["icon"]
			_grid.remove_child(gone)
			gone.queue_free()
			_entries.erase(spell_name)
	for spell_name: String in held:
		if _entries.has(spell_name):
			_entries[spell_name]["remaining"] = held[spell_name]
		else:
			var icon := BuffIcon.new()
			icon.show_buff(spell_name, true)
			_grid.add_child(icon)
			_entries[spell_name] = {"icon": icon, "remaining": held[spell_name]}
	_show_or_hide()
	_process(0.0)

func _show_or_hide() -> void:
	visible = not _entries.is_empty()
	set_process(visible)

# What the strip shows, as "name time" (the probes read this).
func shown() -> PackedStringArray:
	var out := PackedStringArray()
	for spell_name: String in _entries:
		out.append(("%s %s" % [spell_name, (_entries[spell_name]["icon"] as BuffIcon).shown_time()]).strip_edges())
	return out
