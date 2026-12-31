extends SceneTree

# How bright the same views are at each graphics quality, set against Medium: rule L5
# (docs/reference/invariants.md) says a picture setting never shows one player what
# another cannot see, and an alley that is black at one level and plain at another
# breaks it. The picture is cut into blocks and each block's light is compared, those
# with sky in them apart from the rest: every level paints the same sky.
#
# It opens a window (the headless renderer draws nothing), so it is no part of
# probe_all: run it by hand after a change to the zone's light or to the levels.
#
#   .\tools\run_hidden.ps1 tools/compare_quality.gd [places=market,alley] [hours=8,23]
#       [day=267] [levels=low,high] [race=Troll] [out=<folder for the pictures>]
#
# Without places= it looks at all of them, without hours= at morning, noon, dusk and
# midnight: some eight minutes on a graphics chip. Two or three places at two hours take about one.
#
# A line for each view says how many times as bright as at Medium it is: the whole of it,
# and then its blocks, in order from the one that has lost the most light to the one that
# has gained the most. "least" is a hundredth of the way up (what is darker still is less
# of the view than a doorway), "lower" a twentieth, "middle" half way, "upper" a twentieth
# from the top, and "sky" the middle block of its sky where it shows one. FAIL, and exit
# code 1, where one of those is outside what BOUNDS allows.

const WORLD_SCENE := "res://scenes/world.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const SIZE := Vector2i(640, 360)
const BLOCKS := Vector2i(32, 18)
# [eye (height over the ground), look at], world coordinates; with a true after them
# the heights are the world's own.
const PLACES := {
	"market": [Vector3(-822, 1.7, 739), Vector3(-820, 12, 690)],
	"alley": [Vector3(-806, 1.7, 712), Vector3(-790, 3, 690)],
	"lane": [Vector3(-852, 1.7, 738), Vector3(-866, 5, 700)],
	"upper_street": [Vector3(-760, 1.7, 690), Vector3(-880, 10, 670)],
	"quay": [Vector3(-760, 1.7, 788), Vector3(-900, 4, 780)],
	"inn": [Vector3(-896.0, 9.9, 722.0), Vector3(-886.0, 9.3, 715.0), true],
	"shop": [Vector3(-834.6, 9.8, 717.0), Vector3(-834.6, 9.5, 730.0), true],
	"smithy": [Vector3(-890, 1.7, 762), Vector3(-903, 1.2, 762)],
	"lowlands": [Vector3(-600, 1.8, -190), Vector3(-300, 4, -60)],
	"grass": [Vector3(-600, 0.9, -190), Vector3(-592, 0.2, -186)],
	"deep_wood": [Vector3(-1460, 1.8, -620), Vector3(-1440, 1.5, -600)],
	"camp": [Vector3(-658, 1.8, -140), Vector3(-643, 2.2, -156)],
	"stones": [Vector3(-425, 1.8, 55), Vector3(-436, 3.5, 72)],
}
const HOURS := "8,12,18,23"
# What a view may be of its light at Medium, at the least and at the most. (High is meant
# to be deeper in the shade by day and warmer round the lamps by night.) Its sky is meant
# to be the same. How many blocks of that there must be for it to count.
const BOUNDS := {"whole": [0.6, 1.5], "least": [0.2, 1.5], "lower": [0.3, 1.5], "middle": [0.5, 1.6], "upper": [0.6, 2.5], "sky": [0.93, 1.07]}
const SKY_ENOUGH := 40
# What a block may be brighter by before it counts, linear: a step of the screen's own.
const NOTHING := 0.0003
# How long a level is given before its picture is taken: so many frames, for the light
# thrown back gathers by the frame, and so many seconds, for the lamps' shadows come and
# go by the clock (lamp_walls.gd).
const SETTLE := {"Low": 24, "Medium": 24, "High": 60}
const SETTLE_SECS := 1.0
# And before the first of them: the engine keeps nine tenths of the mist from one frame
# to the next, so it is this long before it is all there again, and the moon goes from it
# over a second (zone_mist.gd).
const MIST_SETTLES := 45
const MIST_SECS := 1.2


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var asked := {"places": ",".join(PLACES.keys()), "hours": HOURS, "day": "267", "levels": "low,high", "race": "Human", "out": ""}
	for arg in OS.get_cmdline_user_args():
		var key := arg.get_slice("=", 0)
		if not asked.has(key) or not arg.contains("="):
			printerr("compare_quality: does not know '%s'" % arg)
			quit(2)
			return
		asked[key] = arg.substr(key.length() + 1)
	var levels: Array[int] = [GraphicsQuality.MEDIUM]
	for named: String in (asked["levels"] as String).split(","):
		levels.append(GraphicsQuality.NAMES.find(named.capitalize()))
	var places := (asked["places"] as String).split(",")
	for place in places:
		if not PLACES.has(place):
			printerr("compare_quality: no place called '%s'; there are %s" % [place, ", ".join(PLACES.keys())])
			quit(2)
			return
	if levels.has(-1) or levels.count(GraphicsQuality.MEDIUM) == levels.size():
		printerr("compare_quality: levels= takes low and high")
		quit(2)
		return
	if not CharacterData.RACE_DATA.has(asked["race"]):
		printerr("compare_quality: no race called '%s'" % asked["race"])
		quit(2)
		return
	if asked["out"] != "":
		DirAccess.make_dir_recursive_absolute(asked["out"])

	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var world := (load(WORLD_SCENE) as PackedScene).instantiate()
	world.set_script(null)
	for skip: String in SKIP_NODES:
		world.get_node(skip).free()
	root.add_child(world)
	current_scene = world
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	await process_frame
	var clock := root.get_node("/root/TimeOfDay")
	clock.paused = true
	clock.day_override = float(asked["day"])
	clock._find_world_nodes()
	root.get_node("/root/PlayerStats").race = asked["race"]
	var light: ZoneLight = world.get_node("Light")
	var grass: ZoneGrass = world.get_node("Grass")
	print("on %s, day %s, %s" % [RenderingServer.get_video_adapter_name(), asked["day"], asked["race"]])

	var fails := 0
	for hour: String in (asked["hours"] as String).split(","):
		clock.time_of_day = float(hour) / 24.0
		clock._apply()
		for place in places:
			_stand(camera, PLACES[place], world.get_node("TerrainMesh"))
			for i in 10:
				await process_frame
			while not grass.settled():
				await process_frame
			var sky := await _where_sky(world, clock)
			var medium: PackedFloat32Array
			for level in levels:
				light.put_on(level)
				clock._apply()
				var named := GraphicsQuality.NAMES[level]
				await _wait(SETTLE[named], SETTLE_SECS)
				var picture := root.get_texture().get_image()
				if asked["out"] != "":
					picture.save_jpg((asked["out"] as String).path_join("%s_%s_%s.jpg" % [place, hour, named.to_lower()]), 0.92)
				if level == GraphicsQuality.MEDIUM:
					medium = _light_of(picture)
				elif not _compare("%-12s %5s h  %-4s" % [place, hour, named], _light_of(picture), medium, sky):
					fails += 1
	print("%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)


func _wait(frames: int, secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	var drawn := 0
	while drawn < frames or Time.get_ticks_msec() < until:
		await process_frame
		drawn += 1


func _stand(camera: Camera3D, place: Array, terrain: TerrainMesh) -> void:
	var eye: Vector3 = place[0]
	var at: Vector3 = place[1]
	if place.size() == 2:
		eye.y += terrain.height_at(eye.x, eye.z)
		at.y += terrain.height_at(at.x, at.z)
	camera.look_at_from_position(eye, at)


# Which blocks have sky in them: the view with the sky painted one loud colour, and
# nothing of its own in the air.
func _where_sky(world: Node, clock: Node) -> Array[bool]:
	const LOUD := Color(1.0, 0.0, 1.0)
	var environment: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	# (The clock would paint it back.)
	clock.set_process(false)
	var was := [environment.background_mode, environment.background_color, environment.background_energy_multiplier]
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = LOUD
	environment.background_energy_multiplier = 8.0
	var hidden := ["fog_enabled", "volumetric_fog_enabled", "glow_enabled"]
	for named: String in hidden:
		environment.set(named, false)
	for i in 4:
		await process_frame
	var picture := root.get_texture().get_image()
	for named: String in hidden:
		environment.set(named, true)
	environment.background_mode = was[0]
	environment.background_color = was[1]
	environment.background_energy_multiplier = was[2]
	clock.set_process(true)
	clock._apply()
	await _wait(MIST_SETTLES, MIST_SECS)
	var out: Array[bool] = []
	for by in BLOCKS.y:
		for bx in BLOCKS.x:
			var hits := 0
			for k in 9:
				var c := picture.get_pixel(int((bx + (k % 3 + 0.5) / 3.0) * picture.get_width() / BLOCKS.x), int((by + (k / 3 + 0.5) / 3.0) * picture.get_height() / BLOCKS.y))
				# (Not quite as loud under the green that infravision lays over all.)
				if c.r > 0.8 and c.g < 0.2 and c.b > 0.8:
					hits += 1
			out.append(hits > 1)
	return out


# How bright each block of a picture is, as light.
func _light_of(picture: Image) -> PackedFloat32Array:
	picture.convert(Image.FORMAT_RGB8)
	var out := PackedFloat32Array()
	var w := picture.get_width() / BLOCKS.x
	var h := picture.get_height() / BLOCKS.y
	for by in BLOCKS.y:
		for bx in BLOCKS.x:
			var sum := 0.0
			for y in range(by * h, (by + 1) * h, 2):
				for x in range(bx * w, (bx + 1) * w, 2):
					sum += picture.get_pixel(x, y).srgb_to_linear().get_luminance()
			out.append(sum / (ceili(h / 2.0) * ceili(w / 2.0)))
	return out


# Says how a view compares, and whether that is within BOUNDS.
func _compare(what: String, now: PackedFloat32Array, medium: PackedFloat32Array, sky: Array[bool]) -> bool:
	var times: Array[float] = []
	var above: Array[float] = []
	var sums := [0.0, 0.0]
	for i in now.size():
		var here := (now[i] + NOTHING) / (medium[i] + NOTHING)
		if sky[i]:
			above.append(here)
			continue
		sums[0] += now[i]
		sums[1] += medium[i]
		times.append(here)
	if times.size() < BLOCKS.x:
		print("SKIP  %s  hardly anything in it but sky" % what)
		return true
	times.sort()
	var said := {"whole": sums[0] / maxf(sums[1], 1e-6), "least": times[times.size() / 100], "lower": times[times.size() / 20], "middle": times[times.size() / 2], "upper": times[times.size() * 19 / 20]}
	if above.size() >= SKY_ENOUGH:
		above.sort()
		said["sky"] = above[above.size() / 2]
	var ok := true
	var parts: Array[String] = []
	for part: String in said:
		ok = ok and said[part] >= BOUNDS[part][0] and said[part] <= BOUNDS[part][1]
		parts.append("%s %.2f" % [part, said[part]])
	print("%s  %s  of Medium's light: %s" % ["ok  " if ok else "FAIL", what, ", ".join(parts)])
	return ok
