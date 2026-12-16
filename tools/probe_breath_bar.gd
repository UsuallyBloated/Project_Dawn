extends SceneTree
# Headless probe for the client's half of air and the Swimming skill
# (docs/design/water_and_swimming.md, slice 2). The server keeps the air, deals
# the drowning and runs every skill roll; the client draws what it is told:
#   - the breath bar (scenes/hud_breath_bar.tscn) is hidden on a full breath,
#     shown while the air is short, reads "Drowning!" at none, and hides again
#     when the air is back; in the open sea it is the fatigue bar, shown even
#     when full, and hides again back inside the line;
#   - UtilitySkills mirrors the Swimming score from the server's snapshot and
#     its advances, caps it by level, starts a Troll at 5 and a Kel`varath at
#     25 (its cap reading no less), and gives the body its swim speed share
#     (35% to 70% of run speed).
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_breath_bar.gd

const BAR_SCENE := "res://scenes/hud_breath_bar.tscn"

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var net: Node = root.get_node("Net")
	var bar: Control = load(BAR_SCENE).instantiate()
	root.add_child(bar)
	await process_frame
	var label: Label = bar.get_node("Label")
	var progress: ProgressBar = bar.get_node("Progress")

	_check(not bar.visible, "the bar is hidden until the server speaks")
	net.world_breath.emit(30.0, 30.0, false)
	_check(not bar.visible, "a full breath shows nothing")

	net.world_breath.emit(22.4, 30.0, false)
	_check(bar.visible, "air short of full shows the bar")
	_check(label.text == "Air  23 s", "it reads the seconds left, rounded up (\"%s\")" % label.text)
	_check(absf(progress.value - 22.4 / 30.0) < 0.01,
		"and starts at the share left (%.3f)" % progress.value)

	# The next send, half a second on: the bar runs to it, it does not jump.
	net.world_breath.emit(12.0, 30.0, false)
	var just_after := progress.value
	for _i in 60:
		await process_frame
	_check(just_after > 0.6 and absf(progress.value - 0.4) < 0.01,
		"the bar runs towards the next number (%.3f, then %.3f)" % [just_after, progress.value])

	net.world_breath.emit(0.0, 30.0, false)
	_check(bar.visible and label.text == "Drowning!", "out of air it says so (\"%s\")" % label.text)

	net.world_breath.emit(29.99, 30.0, false)
	_check(not bar.visible, "and hides again once the breath is back")

	# With more skill a full breath is longer; the bar is a share of it.
	net.world_breath.emit(45.0, 90.0, false)
	_check(bar.visible and label.text == "Air  45 s", "a ninety-second breath half used (\"%s\")" % label.text)

	# The open sea: the same bar, its own label and colour, shown while the server
	# says fatigue whether the bar is full or not.
	net.world_breath.emit(90.0, 90.0, false)
	_check(not bar.visible, "full again, out of the open sea: hidden")
	net.world_breath.emit(90.0, 90.0, true)
	_check(bar.visible and label.text == "Fatigue  90 s",
		"in the open sea the full bar shows as fatigue (\"%s\")" % label.text)
	net.world_breath.emit(41.2, 90.0, true)
	_check(label.text == "Fatigue  42 s", "and runs down as fatigue (\"%s\")" % label.text)
	net.world_breath.emit(0.0, 90.0, true)
	_check(label.text == "Drowning!", "out of it, the drowning (\"%s\")" % label.text)
	net.world_breath.emit(90.0, 90.0, false)
	_check(not bar.visible, "back inside the line and full: hidden")
	bar.queue_free()

	# The Swimming skill, as the server holds it.
	var utility: Node = root.get_node("UtilitySkills")
	utility.initialize("Human", 1)
	_check(utility.get_current("swimming") == 0 and utility.get_cap("swimming") == 10,
		"a level 1 Human starts at 0 of 10 (%d of %d)" % [utility.get_current("swimming"), utility.get_cap("swimming")])
	utility.initialize("Troll", 1)
	_check(utility.get_current("swimming") == 5 and utility.get_cap("swimming") == 10,
		"a Troll is born with 5 of 10")
	utility.initialize("Kel`varath", 1)
	_check(utility.get_current("swimming") == 25 and utility.get_cap("swimming") == 25,
		"a Kel`varath is born with 25, and its cap reads 25, not the level's 10 (%d of %d)"
			% [utility.get_current("swimming"), utility.get_cap("swimming")])
	utility.initialize("Kel`varath", 5)
	_check(utility.get_cap("swimming") == 30, "from level 5 the level's cap (30) is past its start")
	utility.initialize("Kel`varath", 39)
	_check(utility.get_cap("swimming") == 200, "and it ends at 200 like everyone")
	utility.initialize("Human", 39)
	_check(utility.get_cap("swimming") == 200, "the cap is 200 from level 39")
	utility.initialize("Human", 60)
	_check(utility.get_cap("swimming") == 200, "and no more at 60")

	net.world_utility_skill_snapshot.emit(PackedStringArray(["swimming"]), PackedInt32Array([120]))
	_check(utility.get_current("swimming") == 120, "the server's snapshot sets the score")
	var told := [0]
	utility.skill_advanced.connect(func(_n: String, value: int, _c: int) -> void: told[0] = value)
	net.world_skill_progress_update.emit(3, "swimming", 121)
	_check(utility.get_current("swimming") == 121 and told[0] == 121, "an advance of the utility kind is taken and announced")
	net.world_skill_progress_update.emit(2, "swimming", 5)
	_check(utility.get_current("swimming") == 121, "an advance of another kind is not")

	utility.apply_remote_score("swimming", 0)
	_check(absf(utility.swim_speed_share() - 0.35) < 1e-6, "no skill swims at 35% of run speed")
	utility.apply_remote_score("swimming", 100)
	_check(absf(utility.swim_speed_share() - 0.525) < 1e-6, "half the skill at 52.5%")
	utility.apply_remote_score("swimming", 200)
	_check(absf(utility.swim_speed_share() - 0.70) < 1e-6, "all of it at 70%")
	utility.apply_remote_score("swimming", 0)

	quit(1 if _fails > 0 else 0)
