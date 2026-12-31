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
#   godot --path . -s tools/shoot_zone.gd -- <output dir> 23 race=Gnome drift_chapel
#
# hour is the time of day (0 to 24, default 17: late afternoon, the comps'
# light). day=<n> shows the sky of day n (the moon's phase and the season;
# day 14 is a full moon, day 0 a new one, day 314 the winter solstice),
# wrong=<0..1> moves the stars toward the Architects' sky, fov=<deg> widens
# the camera for sky shots, look=moon|sun|wanderer aims at that body.
# marches=<0..1> gives this zone the Ashen Marches' night sky (19:00 to 05:00);
# the season picks which, or design=<0..2> does: the battle lines, the marching
# stars, the ash eye.
# lower=<deg> aims that far below the body, to get the ground into the picture.
# doors=<metres> stands every door that near the eye open; they are shut without it.
# quality=low|medium|high draws at that graphics quality (scripts/graphics_quality.gd;
# medium without it, whatever this machine's own setting says).
# level=1 reads heights as the world's own (/loc raw's y, a room's floor in
# assets/models/town/insides.json) instead of over the ground: for a room upstairs.
# sweep=<to hour>/<frames> takes each shot as a time-lapse from the hour given
# to <to hour> (past 24 runs into the next day), saving <name>_000.png on, for
# tools/blender/frames_to_mp4.py or ffmpeg; with look= the camera follows the
# body (hold=1 aims at it once, at the middle of the sweep, and holds there),
# otherwise it holds still on the shot's own look-at. With no shot names every
# viewpoint is taken: SHOTS, and every place and road of the zone's layout
# (`layout_shots`). A shot is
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
const DAY_ARG := "day="      # the day number the sky shows (the moon's phase, the season)
const WRONG_ARG := "wrong="  # 0 to 1: how far toward the Architects' sky the stars stand
const MARCHES_ARG := "marches="  # 0 to 1: the Ashen Marches' night sky over this zone
const DESIGN_ARG := "design="    # which of the Marches' three proposed skies
const FOV_ARG := "fov="      # the camera's field of view in degrees (default 62)
const LOOK_ARG := "look="    # moon, sun or planet: aim every shot at that body instead of its look-at
const SWEEP_ARG := "sweep="  # <to hour>/<frames>: a time-lapse from the hour given
const LOWER_ARG := "lower="  # degrees to aim below the body named by look=
const HOLD_ARG := "hold="    # 1: a time-lapse aims at the body once and holds still
const DOORS_ARG := "doors="  # metres from the eye within which doors stand open
const LEVEL_ARG := "level="  # 1: heights are the world's own, not over the ground
const QUALITY_ARG := "quality="  # low, medium or high: the graphics quality to draw at
# Frames between time-lapse pictures: the sky moves a little each step, so the
# light it gives the ground needs less time to catch up than a first shot.
const SWEEP_SETTLE_FRAMES := 20
# Frames more for each shot at High, where the light thrown back about a new place
# is worked out over a second or two.
const BOUNCE_SETTLE_FRAMES := 80

const SHOTS := [
	# Coldrun, the harbour town under the Anvil (docs/design/harbour_town_plan.md).
	["coldrun_market", Vector3(-822, 1.7, 739), Vector3(-820, 18, 690)],
	["coldrun_from_bay", Vector3(-800, 6.0, 930), Vector3(-820, 12, 740)],
	["coldrun_quay", Vector3(-760, 1.7, 788), Vector3(-900, 4, 780)],
	["coldrun_from_above", Vector3(-640, 140, 930), Vector3(-820, 0, 735)],
	["coldrun_harbour_road", Vector3(-640, 1.8, 672), Vector3(-735, 18, 676)],
	["coldrun_upper_town", Vector3(-760, 1.7, 690), Vector3(-880, 18, 670)],
	["coldrun_stilts", Vector3(-760, 3.0, 860), Vector3(-740, 3, 830)],
	# The Sundered Bay (docs/design/coast_and_ocean.md).
	["coast_beach", Vector3(-1000, 1.7, 735), Vector3(-1000, -2, 1400)],
	["coast_beach_east", Vector3(-850, 2.0, 790), Vector3(-640, 10, 1120)],
	["coast_from_barrow_hills", Vector3(-1450, 6.0, 420), Vector3(-1150, -10, 1300)],
	["coast_river_mouth", Vector3(-640, 4.0, 760), Vector3(-760, 0, 915)],
	["coast_overview", Vector3(-1250, 650, 150), Vector3(-1250, 0, 1500)],
	["coast_open_sea", Vector3(-1300, 1.7, 1600), Vector3(-1300, 0, 3000)],
	["coast_under_bay", Vector3(-1150, -4.0, 860), Vector3(-1150, -9, 960)],
	["coast_wreck", Vector3(-1286, 2.2, 712), Vector3(-1304, 0.5, 731)],
	["coast_driftwood", Vector3(-1060, 1.7, 722), Vector3(-990, 0.3, 748)],
	# The whole plate.
	["overview_from_south", Vector3(0, 900, 2600), Vector3(0, 0, -100)],
	["overview_top", Vector3(0, 3600, 1), Vector3(0, 0, 0)],
]


# A place is looked at from this far outside its radius, from the side a
# traveller from Coldrun comes by; a road from ROAD_SHOTS shares of its length,
# looking ROAD_AHEAD metres on.
const PLACE_BACK := 40.0
const ROAD_SHOTS := [0.12, 0.3, 0.5, 0.7, 0.88]
const ROAD_AHEAD := 150.0


# Every named place and every road of the layout as shots: "house_of_names",
# "wool_road_30" (at 30 hundredths of it).
static func layout_shots() -> Array:
	var out: Array = []
	for place: Dictionary in ZoneLayout.PLACES:
		var at: Vector2 = place["at"]
		var from := at + (ZoneLayout.COLDRUN_ARRIVAL - at).normalized() * (minf(float(place["radius"]), 90.0) + PLACE_BACK)
		out.append([(place["name"] as String).replace("'", "").to_snake_case().replace(" ", "_"),
			ZoneLayout.to_world(from, 1.8), ZoneLayout.to_world(at, 7.0)])
	for road: Dictionary in ZoneLayout.ROADS:
		var line := Curve2D.new()
		for p in ZoneLayout.road_points(road):
			line.add_point(p)
		for share: float in ROAD_SHOTS:
			var along := line.get_baked_length() * share
			out.append(["%s_%d" % [(road["name"] as String).replace("'", "").to_snake_case().replace(" ", "_"), int(share * 100.0)],
				ZoneLayout.to_world(line.sample_baked(along), 1.8), ZoneLayout.to_world(line.sample_baked(minf(along + ROAD_AHEAD, line.get_baked_length() - 1.0)), 6.0)])
	return out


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
	var day := -1.0
	var wrong := 0.0
	var marches := 0.0
	var design := -1  # the season's
	var fov := 62.0
	var look_body := ""
	var sweep_to := -1.0
	var lower := 0.0
	var hold := false
	var doors_open := 0.0
	var world_heights := false
	var quality := GraphicsQuality.MEDIUM
	var sweep_frames := 0
	var wanted: Array[String] = []
	var shots: Array = SHOTS + layout_shots()
	for i in range(1, args.size()):
		if args[i].is_valid_float():
			hour = float(args[i])
		elif args[i].begins_with(RACE_ARG):
			race = args[i].substr(RACE_ARG.length())
		elif args[i].begins_with(DAY_ARG):
			day = float(args[i].substr(DAY_ARG.length()))
		elif args[i].begins_with(WRONG_ARG):
			wrong = float(args[i].substr(WRONG_ARG.length()))
		elif args[i].begins_with(MARCHES_ARG):
			marches = float(args[i].substr(MARCHES_ARG.length()))
		elif args[i].begins_with(DESIGN_ARG):
			design = clampi(int(args[i].substr(DESIGN_ARG.length())), -1, 2)
		elif args[i].begins_with(LOOK_ARG):
			look_body = args[i].substr(LOOK_ARG.length())
		elif args[i].begins_with(DOORS_ARG):
			doors_open = float(args[i].substr(DOORS_ARG.length()))
		elif args[i].begins_with(LEVEL_ARG):
			world_heights = args[i].substr(LEVEL_ARG.length()) == "1"
		elif args[i].begins_with(QUALITY_ARG):
			quality = GraphicsQuality.NAMES.find(args[i].substr(QUALITY_ARG.length()).capitalize())
			if quality < 0:
				printerr("quality= takes low, medium or high")
				quit(2)
				return
		elif args[i].begins_with(HOLD_ARG):
			hold = args[i].substr(HOLD_ARG.length()) == "1"
		elif args[i].begins_with(LOWER_ARG):
			lower = float(args[i].substr(LOWER_ARG.length()))
		elif args[i].begins_with(SWEEP_ARG):
			var parts: PackedStringArray = args[i].substr(SWEEP_ARG.length()).split("/")
			sweep_to = float(parts[0])
			sweep_frames = int(parts[1]) if parts.size() > 1 else 60
		elif args[i].begins_with(FOV_ARG):
			fov = float(args[i].substr(FOV_ARG.length()))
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
	(world.get_node("Light") as ZoneLight).put_on(quality)
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = fov
	root.add_child(camera)
	camera.make_current()
	await process_frame

	# The sky and the sun follow the game's own clock.
	var clock := root.get_node_or_null("TimeOfDay")
	if clock != null:
		clock.paused = true
		clock.time_of_day = hour / 24.0
		if "day_override" in clock:
			clock.day_override = day
			clock.wrongness = wrong
			clock.marches_sky = marches
			clock.marches_design = design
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
	for shot in shots:
		var shot_name: String = shot[0]
		if not wanted.is_empty() and not wanted.has(shot_name):
			continue
		var eye: Vector3 = shot[1]
		var target: Vector3 = shot[2]
		if terrain != null and not world_heights:
			eye.y += _top_at(terrain, eye)
			target.y += _top_at(terrain, target)
		_stand_doors(world.get_node_or_null("Doors"), eye, doors_open)
		if sweep_frames > 0 and clock != null:
			# A time-lapse: the clock runs while the camera follows the body
			# named by look=, or holds still on the shot's own look-at.
			camera.global_position = eye
			var follow := look_body != "" and (look_body + "_dir") in clock
			if follow and hold:
				_set_clock(clock, day, lerpf(hour, sweep_to, 0.5))
				target = eye + _aim(clock.get(look_body + "_dir"), lower) * 100.0
				follow = false
			for k in sweep_frames:
				var h := lerpf(hour, sweep_to, float(k) / maxf(float(sweep_frames - 1), 1.0))
				_set_clock(clock, day, h)
				if follow:
					target = eye + _aim(clock.get(look_body + "_dir"), lower) * 100.0
				camera.look_at(target, Vector3.UP if absf((target - eye).normalized().y) < 0.99 else Vector3.FORWARD)
				for i in (SKY_SETTLE_FRAMES if k == 0 else SWEEP_SETTLE_FRAMES):
					await process_frame
				var frame := root.get_texture().get_image()
				frame.save_png(out_dir.path_join("%s_%03d.png" % [shot_name, k]))
			print("time-lapse %s: %d frames" % [shot_name, sweep_frames])
			taken += 1
			continue
		if look_body != "" and clock != null and (look_body + "_dir") in clock:
			target = eye + _aim(clock.get(look_body + "_dir"), lower) * 100.0
		camera.global_position = eye
		# Looking straight down, north (-z) is the top of the picture, as on the map.
		camera.look_at(target, Vector3.UP if absf((target - eye).normalized().y) < 0.99 else Vector3.FORWARD)
		for i in SETTLE_FRAMES + (BOUNCE_SETTLE_FRAMES if quality == GraphicsQuality.HIGH else 0):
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


# Stands the doors within `reach` of `eye` open and every other one shut.
func _stand_doors(doors: Node, eye: Vector3, reach: float) -> void:
	if doors == null:
		return
	for leaf in doors.get_children():
		leaf.stand((leaf.get_meta("door_middle") as Vector3).distance_to(eye) <= reach, true)


# A body's direction, tipped `lower` degrees down toward the horizon.
func _aim(dir: Vector3, lower: float) -> Vector3:
	if is_zero_approx(lower):
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		return dir
	return dir.rotated(side.normalized(), deg_to_rad(-lower)).normalized()


# Sets the game clock to `hour` of day number `day` (past 24 runs into the
# next day) and paints the sky from it.
func _set_clock(clock: Node, day: float, hour: float) -> void:
	clock.time_of_day = fposmod(hour, 24.0) / 24.0
	if "day_override" in clock and day >= 0.0:
		clock.day_override = day + floorf(hour / 24.0)
	clock._apply()


# What a shot's height is measured from at a world point: a water's surface
# where one lies over the ground, the ground elsewhere.
func _top_at(terrain: Node, at: Vector3) -> float:
	var ground: float = terrain.height_at(at.x, at.z)
	var level := ZoneLayout.water_level_over(ZoneLayout.to_map_xz(Vector2(at.x, at.z)), ground)
	return maxf(ground, level)
