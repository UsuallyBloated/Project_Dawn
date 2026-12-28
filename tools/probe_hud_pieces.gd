extends SceneTree
# Headless probe for the HUD's standing pieces: the buff and debuff strips
# (and the one BuffIcon they and the target frame share), the hunger plate,
# the group plate and the pet plate. With the real HUD and no server it
# checks:
#   - a BuffIcon's short name, its time text, its picture and its harm tint;
#   - the buff strip is hidden with no buffs, shows one icon a buff with the
#     time left under it, and hides again when they are gone;
#   - the debuff strip shows only the spells that control, only the player's
#     own, counts them down, and drops one the server no longer lists;
#   - the hunger plate is hidden until the server speaks, then draws each bar
#     in its stage (fed, hungry, out) and says so in words;
#   - the group plate alone is a head and an Invite; with a roster it lists
#     each member with level and class, marks the loot rule, and offers Leave;
#   - the pet plate is hidden with no pet, shows the pet's name and level and
#     its five commands, and keeps under the group plate as the group grows;
#   - the target frame's buffs are the same icons.
# Where the pieces stand (none on another) is tools/check_window_fit.gd.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_hud_pieces.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const MY_ID := 7
# A pet as the pet plate reads it.
const FAKE_PET := """
extends Node
var pet_name := "Bonewalker"
var level := 21
var max_hp := 180.0
var hp := 90.0
"""
# A targeted player as the target frame reads one (RemotePlayer's surface).
const FAKE_TARGET := """
extends Node3D
signal hp_changed(current, maximum)
signal mp_changed(current, maximum)
signal stamina_changed(current, maximum)
signal cast_started(spell_name, duration)
signal cast_ended()
signal buffs_changed()
signal died(who)
signal target_changed(target_id)
var mob_name := "Orm"
var level := 12
var hp := 100.0
var max_hp := 100.0
var mp := 100.0
var max_mp := 100.0
var stamina := 100.0
var max_stamina := 100.0
var target_id := 0
var cast_spell_name := ""
var buff_names := PackedStringArray(["Valor", "Spirit of Wolf"])
var buff_durations := PackedFloat32Array([540.0, 38.0])
func is_casting() -> bool:
	return false
func cast_progress_ratio() -> float:
	return 0.0
func apply_buff_snapshot(_n, _d) -> void:
	pass
"""

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _piece(hud: Node, file: String) -> Control:
	for child in hud.get_children():
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == file:
			return child
	return null

# The mouse, as the window and the engine both read it: the event goes to the
# GUI, and Input is told where the mouse is (a headless run has no real one,
# and a window being dragged asks where the mouse is).
func _mouse_to(p: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	Input.parse_input_event(mv)
	Input.flush_buffered_events()
	root.push_input(mv, true)

func _mouse_button(p: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)

# Press at `from`, move to `to` in a few steps, let go.
func _drag(from: Vector2, to: Vector2) -> void:
	_mouse_to(from)
	_mouse_button(from, true)
	for step in [0.25, 0.5, 0.75, 1.0]:
		_mouse_to(from.lerp(to, step))
	_mouse_button(to, false)

func _scripted(source: String, base: Node) -> Node:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	base.set_script(script)
	return base

func _run() -> void:
	root.size = SCREEN
	var net = root.get_node("/root/Net")
	var buffs = root.get_node("/root/BuffManager")
	var groups = root.get_node("/root/GroupManager")
	var pets = root.get_node("/root/PetManager")
	net._player_id = MY_ID
	var hud = load(HUD_SCENE).instantiate()
	root.add_child(hud)
	for i in 3:
		await process_frame

	# ── One icon ────────────────────────────────────────────────────────────
	var icon_script: Script = load("res://scripts/buff_icon.gd")
	_check(icon_script.initials("Spirit of Wolf") == "SW" and icon_script.initials("Spirit of the Bear") == "SB",
		"a name of several words is its significant initials (%s, %s)" % [icon_script.initials("Spirit of Wolf"), icon_script.initials("Spirit of the Bear")])
	_check(icon_script.initials("Clarity") == "Clar" and icon_script.initials("Healing Light Rk. II") == "HL",
		"one word is its first four letters, and a rank is left off (%s, %s)" % [icon_script.initials("Clarity"), icon_script.initials("Healing Light Rk. II")])
	_check(icon_script.time_text(1620.0) == "27m" and icon_script.time_text(38.2) == "39s" and icon_script.time_text(60.0) == "1m",
		"time reads in minutes from a minute up, seconds under (%s, %s, %s)" % [icon_script.time_text(1620.0), icon_script.time_text(38.2), icon_script.time_text(60.0)])
	_check(icon_script.time_text(0.0) == "" and icon_script.time_text(99999.0) == "",
		"no time is shown for none, or for a buff with no end")
	var icon = icon_script.new()
	root.add_child(icon)
	icon.show_buff("Spirit of Wolf")
	_check(icon.has_picture() and icon.shown_letters() == "" and icon.tooltip_text == "Spirit of Wolf",
		"a spell's buff wears the spell's picture, with its name as the tooltip")
	icon.show_buff("Mesmerized", true)
	_check(icon.has_picture(), "a state with no spell of its name wears its status mark (Mesmerized)")
	_check(icon.get_child(0).self_modulate != Color.WHITE, "a harmful one has its frame tinted")
	icon.show_buff("Shield")
	_check(not icon.has_picture() and icon.shown_letters() == "Shie", "one with no picture shows its short name (%s)" % icon.shown_letters())
	icon.queue_free()

	# ── The buff strip ──────────────────────────────────────────────────────
	var strip := _piece(hud, "hud_buff_bar.gd")
	_check(strip != null, "the HUD has a buff strip")
	if strip != null:
		buffs.clear_all()
		await process_frame
		_check(not strip.visible, "with no buffs the strip is hidden (it takes no click meant for the world)")
		buffs.add_speed_buff(1.3, 90.0, "Spirit of Wolf")
		buffs.add_hot(4.0, 18.0, "Regrowth")
		buffs.add_absorb(60.0, "Rune")
		await process_frame
		var shown: PackedStringArray = strip.shown()
		_check(strip.visible and shown.size() == 3, "three buffs are three icons (%s)" % ", ".join(shown))
		_check(shown.has("Regrowth 18s") and shown.has("Spirit of Wolf 2m") and shown.has("Rune 60 hp"),
			"each with its time left, or a shield's points (%s)" % ", ".join(shown))
		var grid: Control = strip.get_node("Grid")
		for i in 3:
			await process_frame
		_check(absf(strip.size.x - grid.get_combined_minimum_size().x) < 0.5 and absf(strip.size.y - grid.get_combined_minimum_size().y) < 0.5,
			"the strip is exactly as big as its icons (%s for %s)" % [strip.size, grid.get_combined_minimum_size()])
		buffs.clear_all()
		await process_frame
		_check(not strip.visible, "and it hides again when they are gone")

	# ── The debuff strip ────────────────────────────────────────────────────
	var held := _piece(hud, "hud_debuff_bar.gd")
	_check(held != null, "the HUD has a debuff strip")
	if held != null:
		_check(not held.visible, "with nothing holding the player it is hidden")
		net.world_buff_snapshot.emit(MY_ID + 1, PackedStringArray(["Mesmerize"]), PackedFloat32Array([12.0]))
		_check(not held.visible, "someone else's snapshot is not the player's")
		net.world_buff_snapshot.emit(MY_ID, PackedStringArray(["Valor", "Mesmerize", "Snare"]), PackedFloat32Array([500.0, 12.0, 70.0]))
		var holding: PackedStringArray = held.shown()
		_check(held.visible and holding.size() == 2 and holding.has("Mesmerize 12s") and holding.has("Snare 2m"),
			"only the spells that control are shown, with their time (%s)" % ", ".join(holding))
		held._process(2.0)
		_check((held.shown() as PackedStringArray).has("Mesmerize 10s"), "they count down between the server's snapshots (%s)" % ", ".join(held.shown()))
		net.world_buff_snapshot.emit(MY_ID, PackedStringArray(["Valor", "Snare"]), PackedFloat32Array([498.0, 68.0]))
		_check((held.shown() as PackedStringArray).size() == 1, "one the server no longer lists is dropped (%s)" % ", ".join(held.shown()))
		net.world_buff_snapshot.emit(MY_ID, PackedStringArray(["Valor"]), PackedFloat32Array([497.0]))
		_check(not held.visible, "and the strip hides when none is left")

	# ── The hunger plate ────────────────────────────────────────────────────
	var hunger := _piece(hud, "hud_hunger_panel.gd")
	_check(hunger != null, "the HUD has a hunger plate")
	if hunger != null:
		var stage: Dictionary = (hunger.get_script() as Script).get_script_constant_map()["Stage"]
		_check(not hunger.visible, "it is hidden until the server speaks")
		hunger.apply_update(14400.0, 900.0, 14400.0, 1.0)
		var stages: PackedInt32Array = hunger.shown_stages()
		_check(hunger.visible and stages[0] == stage["FED"] and stages[1] == stage["HUNGRY"],
			"full of food and short of water: fed, and thirsty (%s)" % str(stages))
		hunger.apply_update(0.0, 14400.0, 14400.0, 1.0)
		stages = hunger.shown_stages()
		_check(stages[0] == stage["OUT"] and stages[1] == stage["FED"], "out of food and full of water (%s)" % str(stages))
		var words: String = hunger.get_node("Frame/FoodRow/FoodBar").tooltip_text
		_check(words == "Out of food", "the bar says so in words (\"%s\")" % words)
		_check(hunger.get_node("Frame/FoodRow/FoodMark").texture != null and hunger.get_node("Frame/DrinkRow/DrinkMark").texture != null,
			"each bar wears its mark")

	# ── The group plate ─────────────────────────────────────────────────────
	var group := _piece(hud, "hud_group_panel.gd")
	var pet_plate := _piece(hud, "hud_pet_panel.gd")
	_check(group != null and pet_plate != null, "the HUD has a group plate and a pet plate")
	if group != null and pet_plate != null:
		_check(group.shown_title() == "Group" and group.shown_buttons() == PackedStringArray(["Invite"]) and group.shown_members().is_empty(),
			"alone it is a head and an Invite (\"%s\": %s)" % [group.shown_title(), ", ".join(group.shown_buttons())])
		var solo_height: float = group.size.y
		net.world_group_roster.emit(1, MY_ID, PackedInt64Array([MY_ID, 9, 11]), PackedStringArray(["Sigrid", "Orm", "Hale"]),
			groups.LOOT_ROUND_ROBIN, PackedInt32Array([14, 12, 9]), PackedStringArray(["Cleric", "Warrior", "Necromancer"]))
		for i in 3:
			await process_frame
		var members: PackedStringArray = group.shown_members()
		_check(members == PackedStringArray(["Sigrid 14 CLR", "Orm 12 WAR", "Hale 9 NEC"]),
			"a roster lists each member with level and class (%s)" % ", ".join(members))
		_check(group.shown_buttons() == PackedStringArray(["Invite", "Leave"]), "the leader of a group with room has Invite and Leave (%s)" % ", ".join(group.shown_buttons()))
		var loot: TextureRect = group.get_node("Frame/Header/LootMark")
		_check(loot.visible and loot.texture != null and loot.tooltip_text == "Loot: round robin", "the loot rule is a mark at the head (\"%s\")" % loot.tooltip_text)
		_check(group.size.y > solo_height + 60.0, "the plate grows with its members (%d px, %d alone)" % [int(group.size.y), int(solo_height)])
		for member: Dictionary in groups.members:
			if member.get("peer_id") == 9:
				member["hp"] = 25.0
				member["max_hp"] = 100.0
		groups.group_updated.emit(false)
		var orm_row: Node = group.get_node("Frame/Members").get_child(1)
		var orm_hp: ProgressBar = orm_row.get_child(0).get_child(1)
		_check(is_equal_approx(orm_hp.value, 25.0) and is_equal_approx(orm_hp.max_value, 100.0), "a member's bars follow the server (%s of %s)" % [orm_hp.value, orm_hp.max_value])

		# ── The pet plate ───────────────────────────────────────────────────
		_check(not pet_plate.visible, "with no pet the pet plate is hidden")
		var pet := _scripted(FAKE_PET, Node.new())
		root.add_child(pet)
		pets.pet_summoned.emit(pet)
		for i in 2:
			await process_frame
		_check(pet_plate.visible and pet_plate.shown_name() == "Bonewalker" and pet_plate.shown_level() == "Level 21",
			"a pet shows its name and level (\"%s\", \"%s\")" % [pet_plate.shown_name(), pet_plate.shown_level()])
		var tips: PackedStringArray = pet_plate.command_tips()
		_check(tips.size() == 5 and tips[0] == "Attack your target" and tips[4] == "Sit and do nothing",
			"with its five commands, each named by its tooltip (%s)" % ", ".join(tips))
		var every_marked := true
		for button in pet_plate.get_node("Frame/Commands").get_children():
			var mark := button.get_child(0) as TextureRect if button.get_child_count() > 0 else null
			every_marked = every_marked and mark != null and mark.texture != null
		_check(every_marked, "each command wears its mark")
		_check(pet_plate.position.y >= group.position.y + group.size.y, "the pet plate keeps under the group plate as it grows (%d under %d)" % [
			int(pet_plate.position.y), int(group.position.y + group.size.y)])
		# Dragged by the player, it stays where it was put: it used to jump
		# back under the group plate whenever that changed.
		var grab: Vector2 = pet_plate.global_position + Vector2(pet_plate.size.x * 0.5, 8.0)
		_drag(grab, grab + Vector2(420.0, 80.0))
		await process_frame
		var put: Vector2 = pet_plate.position
		_check(put.x > 300.0, "the pet plate drags (to %s)" % put)
		groups.group_updated.emit(true)
		for i in 3:
			await process_frame
		_check(pet_plate.position.is_equal_approx(put),
			"and stays where the player put it when the group plate changes (%s, put at %s)" % [pet_plate.position, put])
		pets.pet_dismissed.emit()
		_check(not pet_plate.visible, "and goes when the pet does")
		net.world_group_roster.emit(1, MY_ID, PackedInt64Array(), PackedStringArray(), 0, PackedInt32Array(), PackedStringArray())
		for i in 3:
			await process_frame
		_check(group.shown_members().is_empty() and absf(group.size.y - solo_height) < 0.5, "the group over, the plate is its head and Invite again")

		# An invitation answered stops being offered at once, before any
		# roster comes: a second press of Follow used to invite the target.
		net.world_group_invited.emit(9, "Orm")
		await process_frame
		_check(group.shown_buttons().has("Follow"), "an invitation turns the button to Follow (%s)" % ", ".join(group.shown_buttons()))
		groups.accept_invite()
		await process_frame
		_check(not group.shown_buttons().has("Follow") and group.shown_buttons().has("Invite"),
			"answered, the plate offers Invite again at once (%s)" % ", ".join(group.shown_buttons()))

	# ── The target frame's buffs ────────────────────────────────────────────
	var target := _scripted(FAKE_TARGET, Node3D.new())
	target.add_to_group("remote_players")
	root.add_child(target)
	hud._on_target_changed(target)
	await process_frame
	var row: Node = hud.get_node("TargetFrame/Frame/Buffs")
	var names := PackedStringArray()
	var all_icons := row.get_child_count() > 0
	for child in row.get_children():
		all_icons = all_icons and child.get_script() == icon_script
		if child.get_script() == icon_script:
			names.append("%s %s" % [child.buff_name, child.shown_time()])
	_check(all_icons and names == PackedStringArray(["Valor 9m", "Spirit of Wolf 38s"]),
		"the target frame's buffs are the same icons (%s)" % ", ".join(names))
	# A target says its buffs changed on every frame a timed one runs. The
	# icons keep their places and take their times; made again each frame,
	# none lived long enough to show its tooltip.
	var first_icon: Node = row.get_child(0)
	target.buff_durations = PackedFloat32Array([470.0, 37.0])
	target.buffs_changed.emit()
	_check(row.get_child(0) == first_icon and first_icon.shown_time() == "8m" and not first_icon.is_queued_for_deletion(),
		"with only the times changed the icons stay as they are and show the new times (\"%s\")" % first_icon.shown_time())
	target.buff_names = PackedStringArray(["Spirit of Wolf"])
	target.buff_durations = PackedFloat32Array([36.0])
	target.buffs_changed.emit()
	_check(row.get_child_count() == 1 and row.get_child(0).buff_name == "Spirit of Wolf",
		"and are made again when the buffs themselves change (%d icon)" % row.get_child_count())

	# The row for the target's own target goes when a pet is targeted next.
	var tot: Control = hud.get_node("TargetFrame/Frame/Info/ToT")
	target.target_id = MY_ID
	hud._on_target_changed(target)
	_check(tot.visible, "a target that has the player targeted shows it in its frame")
	var pet_target := _scripted(FAKE_PET, Node3D.new())
	pet_target.add_to_group("remote_pets")
	root.add_child(pet_target)
	hud._on_target_changed(pet_target)
	_check(not tot.visible, "a pet targeted next shows no such row (it stayed, under the pet's name)")
	hud._on_target_changed(null)

	# The frame goes when its target leaves the world: a despawn only frees
	# the node, and nothing else said the target was gone.
	var combat = root.get_node("/root/Combat")
	var frame: Control = hud.get_node("TargetFrame")
	combat.set_target(target)
	await process_frame
	_check(frame.visible and combat.current_target == target, "a target chosen is shown in the target frame")
	target.queue_free()
	for i in 3:
		await process_frame
	_check(combat.current_target == null and not frame.visible,
		"when the target leaves the world the frame goes with it (frame shown: %s)" % frame.visible)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
