extends SceneTree

# Zone camera: renders scenes/world.tscn's scenery from a list of viewpoints
# and saves one PNG each, so the zone can be looked at (and compared with the
# composition sketches) without logging in. It opens a window, since the
# headless renderer draws nothing. The world's own script, HUD and players are
# left out: only the sky, the sun, the ground, the NPCs and the dressing load.
#
# Run from the client repo root (no --headless):
#   godot --path . -s tools/shoot_zone.gd -- <output dir> [hour] [shot name ...]
#   godot --path . -s tools/shoot_zone.gd -- <output dir> 12 "0,400,600:0,0,1200"
#   godot --path . -s tools/shoot_zone.gd -- <output dir> 23 race=Gnome old_watch
#
# hour is the time of day (0 to 24, default 17: late afternoon, the comps'
# light). With no shot names every viewpoint in SHOTS is taken. A shot is
# [name, eye, look-at] in world x, y, z (what /loc raw prints; north is -z);
# eye heights are metres above what is on top there: a water's surface, or the
# ground where there is none (a negative height is under the surface or the
# ground: an underwater view). race=<name> shows the night
# as that race sees it (Human: no night vision; Gnome: infravision; Troll:
# ultravision); without it the picture has no night vision, a Human's.

const WORLD_SCENE := "res://scenes/world.tscn"
const SIZE := Vector2i(1600, 900)
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
# Frames to let the sky, the shadows and the noise texture settle per shot.
const SETTLE_FRAMES := 12
# Frames to wait once after the clock is set, before the first shot. The sky's
# light on the ground is re-made over several frames, and only once the one
# already under way (the scene's own daytime sky) has finished, so a first
# shot taken sooner is lit by the wrong sky: a night came out far too bright.
const SKY_SETTLE_FRAMES := 48
const RACE_ARG := "race="

const SHOTS := [
	# The four composition sketches.
	["a_town_from_east_road", Vector3(330, 2.0, 34), Vector3(60, 14, 0)],
	["b_the_pass", Vector3(8, 2.0, -640), Vector3(0, 30, -900)],
	["c_sunken_barrow", Vector3(-1300, 3.0, 40), Vector3(-1600, 0, 60)],
	["d_wraith_gate", Vector3(1300, 2.0, 150), Vector3(1506, 76, 40)],
	# The Old Watch, the crossroads waystation where the town used to stand.
	["old_watch", Vector3(30, 1.7, 34), Vector3(0, 9, 0)],
	["old_watch_from_above", Vector3(-70, 62, 98), Vector3(2, 0, -4)],
	# Coldrun, the harbour town under the Anvil (docs/design/harbour_town_plan.md).
	["coldrun_market", Vector3(-822, 1.7, 739), Vector3(-820, 18, 690)],
	["coldrun_from_bay", Vector3(-800, 6.0, 930), Vector3(-820, 12, 740)],
	["coldrun_quay", Vector3(-760, 1.7, 788), Vector3(-900, 4, 780)],
	["coldrun_from_above", Vector3(-640, 140, 930), Vector3(-820, 0, 735)],
	["coldrun_harbour_road", Vector3(-640, 1.8, 672), Vector3(-735, 18, 676)],
	["coldrun_upper_town", Vector3(-760, 1.7, 690), Vector3(-880, 18, 670)],
	["coldrun_stilts", Vector3(-760, 3.0, 860), Vector3(-740, 3, 830)],
	["town_west_farms", Vector3(-470, 3.0, 60), Vector3(-90, 8, 0)],
	# Camps and set pieces.
	["gnoll_raider_camp", Vector3(500, 3.0, -20), Vector3(565, 3, -72)],
	["east_road_and_flats", Vector3(420, 14.0, 90), Vector3(900, 0, 120)],
	["bonepile", Vector3(-985, 2.2, 716), Vector3(-1003, 0.8, 697)],
	["shallow_graves", Vector3(-572, 2.2, 520), Vector3(-560, 1, 470)],
	["bandit_outpost", Vector3(-520, 2.0, -560), Vector3(-600, 8, -640)],
	["bat_hollow", Vector3(-60, 3.0, -470), Vector3(-140, -2, -560)],
	["spider_copse", Vector3(1010, 2.0, 0), Vector3(1140, 8, -50)],
	["broken_crypt", Vector3(10, 4.0, -1130), Vector3(20, 2, -1262)],
	["greywood_road", Vector3(4, 1.8, -1070), Vector3(8, 6, -1400)],
	["gnoll_war_camp", Vector3(-70, 4.0, 1400), Vector3(30, 2, 1540)],
	["ossuary", Vector3(-1640, 3.0, -20), Vector3(-1765, 14, -105)],
	["wraith_gate_top", Vector3(1620, 2.0, 110), Vector3(1506, 16, 40)],
	["mill", Vector3(-10, 2.0, 350), Vector3(60, 8, 420)],
	["rotfang_den", Vector3(10, 2.0, 720), Vector3(52, 0, 820)],
	["festering_mound", Vector3(570, 2.0, 560), Vector3(640, 2, 620)],
	# The Sundered Bay (docs/design/coast_and_ocean.md).
	["coast_beach", Vector3(-1000, 1.7, 735), Vector3(-1000, -2, 1400)],
	["coast_beach_east", Vector3(-850, 2.0, 790), Vector3(-640, 10, 1120)],
	["coast_from_barrow_hills", Vector3(-1450, 6.0, 420), Vector3(-1150, -10, 1300)],
	["coast_river_mouth", Vector3(-640, 4.0, 760), Vector3(-760, 0, 915)],
	["coast_river_valley", Vector3(-150, 4.0, 380), Vector3(-300, 0, 565)],
	["coast_overview", Vector3(-1250, 650, 150), Vector3(-1250, 0, 1500)],
	["coast_open_sea", Vector3(-1300, 1.7, 1600), Vector3(-1300, 0, 3000)],
	["coast_under_bay", Vector3(-1150, -4.0, 860), Vector3(-1150, -9, 960)],
	["coast_wreck", Vector3(-1286, 2.2, 712), Vector3(-1304, 0.5, 731)],
	["coast_driftwood", Vector3(-1060, 1.7, 722), Vector3(-990, 0.3, 748)],
	# The whole plate.
	["overview_from_south", Vector3(0, 900, 2600), Vector3(0, 0, -100)],
	["overview_top", Vector3(0, 3600, 1), Vector3(0, 0, 0)],
	["west_from_town_wall", Vector3(-100, 14, 0), Vector3(-1500, 60, 0)],
	["north_from_town_wall", Vector3(0, 14, -100), Vector3(0, 40, -900)],
]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Usage: godot --path . -s tools/shoot_zone.gd -- <output dir> [hour] [shot name ...]")
		quit(2)
		return
	var out_dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var hour := 17.0
	var race := ""
	var wanted: Array[String] = []
	var shots: Array = SHOTS.duplicate()
	for i in range(1, args.size()):
		if args[i].is_valid_float():
			hour = float(args[i])
		elif args[i].begins_with(RACE_ARG):
			race = args[i].substr(RACE_ARG.length())
		elif args[i].contains(":"):
			# A viewpoint of the caller's own: "x,y,z:x,y,z" (eye, then look-at).
			var ends: PackedStringArray = args[i].split(":")
			var e: PackedFloat64Array = ends[0].split_floats(",")
			var t: PackedFloat64Array = ends[1].split_floats(",")
			var custom_name := "custom_%d" % i
			shots.append([custom_name, Vector3(e[0], e[1], e[2]), Vector3(t[0], t[1], t[2])])
			wanted.append(custom_name)
		else:
			wanted.append(args[i])

	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	var packed := load(WORLD_SCENE) as PackedScene
	var world := packed.instantiate()
	world.set_script(null)
	for skip in SKIP_NODES:
		var node := world.get_node_or_null(skip)
		if node != null:
			world.remove_child(node)
			node.free()
	root.add_child(world)
	# The clock hangs its moon on the current scene, as it does in the game;
	# without one a night here has no moonlight.
	current_scene = world
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 62.0
	root.add_child(camera)
	camera.make_current()
	await process_frame

	# The sky and the sun follow the game's own clock.
	var clock := root.get_node_or_null("TimeOfDay")
	if clock != null:
		clock.paused = true
		clock.time_of_day = hour / 24.0
		clock._find_world_nodes()
		clock._apply()
	# Night vision: the brightness and tint the game adds for the player's race.
	var stats := root.get_node_or_null("PlayerStats")
	var vision := root.get_node_or_null("VisionSystem")
	if race != "" and stats != null and vision != null:
		stats.race = race
		vision._find_environment()
	for i in SKY_SETTLE_FRAMES:
		await process_frame

	var terrain := world.get_node_or_null("TerrainMesh")
	var taken := 0
	var flora := world.get_node("Flora") as ZoneFlora
	var kinds := flora.placed_kinds()
	var xfs := flora.placed_transforms()
	shots = []
	wanted = []
	var seen := {}
	for i in kinds.size():
		var k: String = kinds[i]
		if not (k.begins_with("bones#") or k.begins_with("skeleton#")) or seen.has(k):
			continue
		var p: Vector3 = xfs[i].origin
		var clear := true
		for j in kinds.size():
			if j != i and Vector2(xfs[j].origin.x - p.x, xfs[j].origin.z - p.z).length() < 5.0:
				clear = false
				break
		if not clear:
			continue
		seen[k] = true
		var d := 5.0 if k.begins_with("bones") else 2.6
		var side := Vector3(d, d * 0.55, d * 0.35)
		shots.append([k.replace("#", "_"), Vector3(p.x, 0, p.z) + side, Vector3(p.x, 0.2, p.z)])
	print("%d kinds found" % shots.size())
	for shot in shots:
		var shot_name: String = shot[0]
		if not wanted.is_empty() and not wanted.has(shot_name):
			continue
		var eye: Vector3 = shot[1]
		var target: Vector3 = shot[2]
		if terrain != null:
			eye.y += _top_at(terrain, eye)
			target.y += _top_at(terrain, target)
		camera.global_position = eye
		# Looking straight down, north (-z) is the top of the picture, as on the map.
		camera.look_at(target, Vector3.UP if absf((target - eye).normalized().y) < 0.99 else Vector3.FORWARD)
		for i in SETTLE_FRAMES:
			await process_frame
		# The undergrowth round the camera grows a slice a frame.
		var grass := world.get_node_or_null("Grass") as ZoneGrass
		while grass != null and not grass.settled():
			await process_frame
		var image := root.get_texture().get_image()
		var path := out_dir.path_join(shot_name + ".png")
		image.save_png(path)
		print("shot %s" % path)
		taken += 1
	print("%d shot(s)." % taken)
	quit(0 if taken > 0 else 1)


# What a shot's height is measured from at a world point: a water's surface
# where one lies over the ground, the ground elsewhere.
func _top_at(terrain: Node, at: Vector3) -> float:
	var ground: float = terrain.height_at(at.x, at.z)
	var level := ZoneLayout.water_level_over(ZoneLayout.to_map_xz(Vector2(at.x, at.z)), ground)
	return maxf(ground, level)
