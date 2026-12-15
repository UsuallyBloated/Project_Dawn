extends SceneTree
# Headless probe for the client's half of Enduring Breath (data/spell_definitions.gd,
# autoloads/buff_manager.gd, scripts/hud_buff_bar.gd). The server decides who breathes
# (tick/breath.rs) and how long the buff lasts; the client must:
#   - know the spell with EverQuest's classes and levels (Druid 6, Shaman and Enchanter
#     12, Ranger 20, Beast Master 25) and its duration fields;
#   - take the buff from the server's snapshot, with the server's time left, say
#     "You feel no need to breathe." once, and follow the snapshot's countdown;
#   - drop it when the snapshot no longer carries it and say "You resume breathing.";
#   - show it on the buff bar, in minutes while a minute or more is left.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_enduring_breath.gd

const BUFF_BAR_SCENE := "res://scenes/hud_buff_bar.tscn"

var _fails: int = 0
var _changes: Array = []


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _on_change(active: bool) -> void:
	_changes.append(active)


func _bar_text(bar: Node) -> String:
	var text := ""
	for label in bar.find_children("*", "Label", true, false):
		text += (label as Label).text + "|"
	return text


func _run() -> void:
	var spells: Node = root.get_node("Spells")
	var buffs: Node = root.get_node("BuffManager")
	var spell: SpellData = spells.get_spell_by_name("Enduring Breath")
	_check(spell != null, "the client knows Enduring Breath")
	if spell != null:
		_check(spell.water_breathing_duration == 1620.0 and spell.water_breathing_per_level == 180.0,
			"27 minutes at most, 3 a level of the caster")
		var levels := {"Druid": 6, "Shaman": 12, "Enchanter": 12, "Ranger": 20, "Beast Master": 25}
		for cls in levels:
			_check(spell.required_level(cls) == levels[cls], "%s learns it at %d" % [cls, levels[cls]])

	buffs.clear_all()
	buffs.water_breathing_changed.connect(_on_change)
	var bar: Node = (load(BUFF_BAR_SCENE) as PackedScene).instantiate()
	root.add_child(bar)
	await process_frame

	# The server's snapshot carries it: eighteen minutes from a level 6 caster.
	buffs.reconcile_with_server_snapshot(PackedStringArray(["Enduring Breath"]), PackedFloat32Array([1080.0]))
	var held: Dictionary = buffs.get_water_breathing()
	_check(not held.is_empty() and is_equal_approx(float(held.get("remaining", 0.0)), 1080.0),
		"the buff is taken from the snapshot with the server's time")
	_check(_changes == [true], "one 'You feel no need to breathe.'")
	await process_frame
	await process_frame
	_check(_bar_text(bar).contains("18m"), "the buff bar shows it in minutes (%s)" % _bar_text(bar))

	# A later snapshot moves the countdown and says nothing again.
	buffs.reconcile_with_server_snapshot(PackedStringArray(["Enduring Breath"]), PackedFloat32Array([45.0]))
	_check(is_equal_approx(float(buffs.get_water_breathing().get("remaining", 0.0)), 45.0),
		"the countdown follows the server")
	_check(_changes == [true], "no second line on a later snapshot")
	await process_frame
	_check(_bar_text(bar).contains("45s"), "seconds under a minute (%s)" % _bar_text(bar))

	# The snapshot drops it.
	buffs.reconcile_with_server_snapshot(PackedStringArray(), PackedFloat32Array())
	_check(buffs.get_water_breathing().is_empty(), "gone when the server drops it")
	_check(_changes == [true, false], "then 'You resume breathing.'")

	bar.queue_free()
	await process_frame
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
