extends SceneTree
# Headless probe for the graphics quality setting (Options, Graphics, Quality)
# and for the mist and the light that follow it, on the zone as the game has it.
#
#   LEVELS   every level says the same things, all of them about how light and
#            shade are worked out, and none asks more of a card than the next one;
#   CHOICE   where a player starts, by the kind of card, and what is made of a
#            saved choice that is no level;
#   SAVED    a choice is kept, what suits the card is not, and a tool's pictures
#            are of one level whatever is saved;
#   OPTIONS  the window's row shows the level in force and changes it at Apply;
#   SCENE    the zone's scene is what Medium says, to the last number, and its sun has
#            no width, or the hills would throw no shadow (zone_light.gd);
#   PUT ON   each level puts on what it says, and Medium after any other is Medium;
#   FAIR     a level changes those things and nothing else about what is drawn: the
#            mist is as thick and everything is seen from as far, or turning the
#            setting down would show one player what is hidden from another;
#   MOVING   what moves is lit by the light thrown back and throws none itself, or
#            a wolf would leave a wall where it had stood; what is built does both;
#   MIST     thick in the dark hours, gone by noon, lying on the ground and the
#            water, and no brighter round a lamp for a race that sees in the dark;
#   WATER    it mirrors the sky it is under, and has no part in the light thrown back;
#   CARD     debug.log says what the game is drawn on.
#
# What it looks like is for the eye: tools/shoot_zone.gd takes quality=.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_graphics_quality.gd

const WORLD_SCENE := "res://scenes/world.tscn"
const OPTIONS_SCENE := "res://scenes/options_screen.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const LOG_SCRIPT := "res://autoloads/debug_log.gd"
const OWN_LOG := "user://probe_graphics_quality.log"
const WATCHDOG_SECS := 200.0

# All that a level may say. Before a line is added here: could a player at one
# level see something, or see it sooner, that is hidden at another?
const PARTS := ["sun_splits", "sun_reach", "sun_map", "lamp_shadows", "mist_cells", "corners", "bounce"]
# And all that putting one on may change of the zone's environment and its sun.
const OF_THE_ENVIRONMENT := ["ambient_light_sky_contribution", "sdfgi_enabled", "ssao_enabled", "volumetric_fog_ambient_inject"]
const OF_THE_SUN := ["directional_shadow_max_distance", "directional_shadow_mode"]
# The most lights the engine will throw back (its MAX_DYNAMIC_LIGHTS): the first it
# was told of, so one too many loses a lamp beside the player. And how many of them
# are kept for what comes and goes, ships' lamps and spells.
const LIGHTS_THROWN_BACK := 128
const LIGHTS_SPARE := 12
const MARKET := Vector3(-822, 10, 739)
# The people of the zone, by group.
const PEOPLE := ["dialogue_npcs", "vendor_npcs", "banker_npcs"]
# How far the mist's floor may be from the ground it was made of, metres: it is
# kept in half the digits (zone_mist.gd).
const FLOOR_ERROR := 0.07
# The probe's parts. A script error ends the one it happens in without a word, so
# each says when it has come to its end.
const ALL_PARTS := ["LEVELS", "CHOICE", "SAVED", "OPTIONS", "SCENE", "PUT ON", "MOVING", "MIST", "WATER", "CARD"]

var _fails := 0
var _ended: Array[String] = []


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


# The autoloads join the tree after _initialize, so the probe runs on the first
# frame. The watchdog ends a run that a script error cut short.
func _initialize() -> void:
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAIL  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var settings := root.get_node("/root/GameSettings")
	_levels()
	_choice()
	_saved(settings)
	await _options(settings)
	await _zone(settings)
	_card()
	var cut_short := ALL_PARTS.filter(func(part: String) -> bool: return not _ended.has(part))
	_check(cut_short.is_empty(), "every part of the probe ran to its end %s" % ", ".join(cut_short))
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


# ── The levels themselves ────────────────────────────────────────────────────

func _levels() -> void:
	var levels := GraphicsQuality.LEVELS
	_check(levels.size() == 3 and GraphicsQuality.NAMES == PackedStringArray(["Low", "Medium", "High"]), "LEVELS there are three, Low, Medium and High")
	var wrong: Array[String] = []
	for i in levels.size():
		var parts := levels[i].keys()
		parts.sort()
		var all := PARTS.duplicate()
		all.sort()
		if parts != all:
			wrong.append("%s says %s" % [GraphicsQuality.NAMES[i], str(parts)])
	_check(wrong.is_empty(), "LEVELS each says all of it, and nothing about how much is drawn %s" % ", ".join(wrong))
	var dearer: Array[String] = []
	for i in range(1, levels.size()):
		var less := levels[i - 1]
		var more := levels[i]
		for part: String in PARTS:
			var worse := float((less[part] as Vector2i).x * (less[part] as Vector2i).y) > float((more[part] as Vector2i).x * (more[part] as Vector2i).y) \
				if part == "mist_cells" else float(less[part]) > float(more[part])
			if worse:
				dearer.append("%s at %s" % [part, GraphicsQuality.NAMES[i - 1]])
	_check(dearer.is_empty(), "LEVELS none asks more of a card than the next one %s" % ", ".join(dearer))
	_check(levels.all(func(its: Dictionary) -> bool: return ZoneLight.SPLITS.has(its["sun_splits"]) and int(its["lamp_shadows"]) <= LampWalls.BUDGET),
		"LEVELS each asks for shadows the zone can be given")
	_ended.append("LEVELS")


func _choice() -> void:
	var weak := [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]
	var wrong: Array[String] = []
	for kind in RenderingDevice.DEVICE_TYPE_MAX:
		var starts := GraphicsQuality.first_for(kind)
		if starts != (GraphicsQuality.LOW if kind in weak else GraphicsQuality.MEDIUM):
			wrong.append("a card of kind %d starts at %s" % [kind, GraphicsQuality.NAMES[starts]])
	_check(wrong.is_empty(), "CHOICE a chip in the processor starts at Low, any card at Medium, none at High %s" % ", ".join(wrong))
	var kept := range(3).all(func(level: int) -> bool: return GraphicsQuality.from_saved(level) == level)
	_check(kept, "CHOICE a saved level is that level")
	var taken: Array = [-1, 3, 99, 1.5, "High", "2", null, true, [2]].filter(func(odd: Variant) -> bool:
		return GraphicsQuality.from_saved(odd) != GraphicsQuality.first_choice())
	_check(taken.is_empty(), "CHOICE and anything else is no choice %s" % (str(taken) if not taken.is_empty() else ""))
	_ended.append("CHOICE")


func _saved(settings: Node) -> void:
	_check(settings.graphics_quality == GraphicsQuality.MEDIUM, "SAVED a tool draws at Medium, whatever this machine's player chose")
	var first := GraphicsQuality.first_choice()
	for level in 3:
		settings.graphics_quality = level
		settings.save_settings()
		var cfg := ConfigFile.new()
		var read := cfg.load(settings.save_path())
		_check(read == OK and cfg.has_section_key("graphics", "quality") == (level != first)
			and settings.quality_in(cfg, false) == level and settings.quality_in(cfg, true) == GraphicsQuality.MEDIUM,
			"SAVED %s is %s, and the game starts at it again" % [GraphicsQuality.NAMES[level], "kept" if level != first else "what suits this card, so it is not kept as a choice"])
	settings.graphics_quality = GraphicsQuality.LOW
	settings.load_settings()
	_check(settings.graphics_quality == GraphicsQuality.MEDIUM, "SAVED the level is read with the other settings")
	settings.save_settings()
	_ended.append("SAVED")


# ── The Options window ───────────────────────────────────────────────────────

func _options(settings: Node) -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var options: Control = (load(OPTIONS_SCENE) as PackedScene).instantiate()
	options.visible = false
	layer.add_child(options)
	await process_frame
	var heard: Array[int] = []
	var ear := func(level: int) -> void: heard.append(level)
	settings.graphics_quality_changed.connect(ear)
	settings.graphics_quality = GraphicsQuality.HIGH
	options.visible = true
	var row: OptionButton = options.quality_choice()
	var words := PackedStringArray(range(row.item_count).map(func(i: int) -> String: return row.get_item_text(i)))
	_check(words == GraphicsQuality.NAMES and row.selected == GraphicsQuality.HIGH, "OPTIONS the row has the three, on the one in force (%s)" % row.text)
	_check(row.tooltip_text.split("\n").size() == 3 and range(3).all(func(i: int) -> bool: return row.tooltip_text.split("\n")[i].begins_with(GraphicsQuality.NAMES[i] + ":")),
		"OPTIONS and says what each is for")
	row.select(GraphicsQuality.LOW)
	_check(settings.graphics_quality == GraphicsQuality.HIGH and heard.is_empty(), "OPTIONS a choice changes nothing before Apply")
	options.press_apply()
	var cfg := ConfigFile.new()
	cfg.load(settings.save_path())
	_check(settings.graphics_quality == GraphicsQuality.LOW and heard == [GraphicsQuality.LOW] and settings.quality_in(cfg, false) == GraphicsQuality.LOW,
		"OPTIONS Apply puts it on, tells the zone once and keeps it (%s)" % str(heard))
	settings.graphics_quality_changed.disconnect(ear)
	layer.free()
	settings.graphics_quality = GraphicsQuality.MEDIUM
	settings.save_settings()
	_ended.append("OPTIONS")


# ── The zone ─────────────────────────────────────────────────────────────────

func _zone(settings: Node) -> void:
	var clock := root.get_node("/root/TimeOfDay")
	clock.paused = true
	var hooks := node_added.get_connections().size()
	var world := (load(WORLD_SCENE) as PackedScene).instantiate()
	world.set_script(null)
	for skip: String in SKIP_NODES:
		world.get_node(skip).free()
	var environment: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun: DirectionalLight3D = world.get_node("Sun")
	var made := [_said(environment), _said(sun)]
	root.add_child(world)
	current_scene = world
	var light: ZoneLight = world.get_node("Light")
	var off := _differs(made[0], _said(environment)) + _differs(made[1], _said(sun))
	_check(light.level == GraphicsQuality.MEDIUM and off.is_empty(), "SCENE the zone as it was made is Medium %s" % ", ".join(off))
	_check(sun.shadow_enabled and sun.light_angular_distance == 0.0, "SCENE its sun throws shadows and has no width (%s degrees)" % sun.light_angular_distance)
	# (One frame, for whatever hangs itself on the zone once it stands.)
	await process_frame
	clock.time_of_day = 1.0 / 24.0
	clock._find_world_nodes()
	clock._apply()
	var mist: ZoneMist = world.get_node("Mist")
	mist._process(1.0)

	_put_on(world, light, settings, clock)
	_moving(world)
	_mist(world, mist, clock)
	_water(world, clock)

	world.free()
	_ended.append("SCENE")
	_check(node_added.get_connections().size() == hooks, "MOVING the zone's ear for what arrives goes with it (%d left over)" % (node_added.get_connections().size() - hooks))


# Everything a node or a resource keeps, by name.
static func _said(of: Object) -> Dictionary:
	var out := {}
	for property in of.get_property_list():
		if property["usage"] & PROPERTY_USAGE_STORAGE:
			out[property["name"]] = of.get(property["name"])
	return out


static func _differs(was: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for named: String in now:
		if not was.has(named) or not is_same(was[named], now[named]) and was[named] != now[named]:
			out.append(named)
	out.sort()
	return out


# What is drawn, how it is, and from how far off: every mesh of the zone, the
# mist, and the picture's own settings.
func _drawn(world: Node) -> Dictionary:
	var out := {}
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		out[str(world.get_path_to(g))] = [g.is_visible_in_tree(), g.visibility_range_begin, g.visibility_range_end, g.transparency, g.lod_bias, g.layers, g.cast_shadow, g.gi_mode]
	var mist := world.get_node("Mist") as FogVolume
	for named in ["thickness", "deep", "bank_size", "thinnest"]:
		out["mist " + named] = (mist.material as ShaderMaterial).get_shader_parameter(named)
	out["mist shape"] = [mist.shape, mist.visible]
	for named in ["scaling_3d_scale", "scaling_3d_mode", "mesh_lod_threshold", "msaa_3d", "screen_space_aa", "use_taa", "use_occlusion_culling"]:
		out["picture " + named] = root.get(named)
	return out


func _put_on(world: Node, light: ZoneLight, settings: Node, clock: Node) -> void:
	var walls: LampWalls = world.get_node("LampWalls")
	var environment: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun: DirectionalLight3D = world.get_node("Sun")
	var medium := [_said(environment), _said(sun), _drawn(world)]
	_check((medium[2] as Dictionary).size() > 1000, "FAIR %d things drawn are looked at" % (medium[2] as Dictionary).size())
	for level: int in [GraphicsQuality.HIGH, GraphicsQuality.LOW, GraphicsQuality.HIGH, GraphicsQuality.MEDIUM]:
		var named := GraphicsQuality.NAMES[level]
		var its := GraphicsQuality.LEVELS[level]
		settings.graphics_quality = level
		settings.graphics_quality_changed.emit(level)
		_check(light.level == level and sun.directional_shadow_mode == ZoneLight.SPLITS[its["sun_splits"]]
			and is_equal_approx(sun.directional_shadow_max_distance, its["sun_reach"]),
			"PUT ON %s: the sun's shadows (%d m, %d pieces)" % [named, sun.directional_shadow_max_distance, its["sun_splits"]])
		_check(walls.budget == its["lamp_shadows"] and walls.bouncing == (LampWalls.THROWN_BACK if its["bounce"] else 0) and environment.ssao_enabled == its["corners"],
			"PUT ON %s: the lamps' (%d), and the shade in the corners" % [named, walls.budget])
		var asks_the_sky: bool = environment.sdfgi_enabled and clock.light_bounces and is_equal_approx(environment.ambient_light_sky_contribution, 1.0) \
			and is_zero_approx(environment.volumetric_fog_ambient_inject) and is_equal_approx(RoomShade._let_in, 1.0)
		var washed: bool = not environment.sdfgi_enabled and not clock.light_bounces and is_equal_approx(environment.ambient_light_sky_contribution, ZoneLight.SKY_SHARE) \
			and is_equal_approx(environment.volumetric_fog_ambient_inject, 1.0) and is_equal_approx(RoomShade._let_in, RoomShade.SKY_SHARE)
		_check(asks_the_sky if its["bounce"] else washed, "PUT ON %s: what fills a shadow, out of doors, in a room and in the mist, is %s" % [named, "what reaches it" if its["bounce"] else "the one wash"])
		var changed := _differs(medium[0], _said(environment)).filter(func(n: String) -> bool: return not OF_THE_ENVIRONMENT.has(n))
		changed += _differs(medium[1], _said(sun)).filter(func(n: String) -> bool: return not OF_THE_SUN.has(n))
		changed += _differs(medium[2], _drawn(world))
		_check(changed.is_empty(), "FAIR %s changes nothing of what can be seen %s" % [named, ", ".join(changed.slice(0, 6))])
	var left := _differs(medium[0], _said(environment)) + _differs(medium[1], _said(sun))
	_check(left.is_empty(), "PUT ON Medium after the others is Medium again %s" % ", ".join(left))
	var thrown := func() -> int: return world.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.light_bake_mode != Light3D.BAKE_DISABLED).size()
	var others: int = thrown.call()
	walls.bouncing = LampWalls.THROWN_BACK
	walls._pick_thrown_back(MARKET)
	_check(others > 1 and thrown.call() == others + LampWalls.THROWN_BACK and thrown.call() <= LIGHTS_THROWN_BACK - LIGHTS_SPARE,
		"PUT ON at High the zone leaves room among the lights the engine throws back (%d of %d)" % [thrown.call(), LIGHTS_THROWN_BACK])
	walls.bouncing = 0
	walls._pick_thrown_back(MARKET)
	# The light in the shade is laid over the sky only where that is asked.
	clock.light_bounces = true
	var laid: Vector3 = clock._shade_light(1.0)
	var by_day: Vector3 = clock._shade_light(0.0)
	clock.light_bounces = false
	_check(laid.length() > by_day.length() and by_day.length() > 0.0 and clock._shade_light(1.0) == Vector3.ZERO,
		"PUT ON at High the painter's shade is laid over the sky, more of it by night; at the others none is")
	_ended.append("PUT ON")


# ── What moves ───────────────────────────────────────────────────────────────

func _moving(world: Node) -> void:
	var people := 0
	var walls: Array[String] = []
	for group: String in PEOPLE:
		for person in get_nodes_in_group(group):
			for mesh in person.find_children("*", "GeometryInstance3D", true, false):
				people += 1
				if (mesh as GeometryInstance3D).gi_mode != GeometryInstance3D.GI_MODE_DYNAMIC:
					walls.append(str(world.get_path_to(mesh)))
	_check(people > 0 and walls.is_empty(), "MOVING the townsfolk throw no light back (%d meshes) %s" % [people, ", ".join(walls)])
	var late := Node3D.new()
	var body := MeshInstance3D.new()
	late.add_child(body)
	world.add_child(late)
	var hat := MeshInstance3D.new()
	body.add_child(hat)
	_check(body.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC and hat.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC, "MOVING nor does whatever arrives later, or what it puts on")
	late.free()
	for built: String in ["Town", "Flora", "Landmarks", "Insides", "TerrainMesh"]:
		var meshes := world.get_node(built).find_children("*", "GeometryInstance3D", true, false)
		var still := meshes.filter(func(m: Node) -> bool: return (m as GeometryInstance3D).gi_mode == GeometryInstance3D.GI_MODE_STATIC).size()
		_check(not meshes.is_empty() and still == meshes.size(), "MOVING all of %s does (%d of %d)" % [built, still, meshes.size()])
	_ended.append("MOVING")


# ── The mist ─────────────────────────────────────────────────────────────────

func _mist(world: Node, mist: ZoneMist, clock: Node) -> void:
	var rising := true
	for i in range(1, ZoneMist.HOURS.size()):
		rising = rising and float(ZoneMist.HOURS[i][0]) > float(ZoneMist.HOURS[i - 1][0])
	_check(rising and ZoneMist.HOURS.all(func(row: Array) -> bool: return row.size() == 9), "MIST its hours go up with the sun, each of them whole")
	var said := ""
	var by_hour := {}
	for hour: float in [1.0, 6.5, 12.0, 21.0]:
		clock.time_of_day = hour / 24.0
		clock._apply()
		mist._process(1.0)
		var thick: float = (mist.material as ShaderMaterial).get_shader_parameter("thickness")
		var haze: float = mist._environment.volumetric_fog_density
		by_hour[hour] = [thick, haze]
		said += " %04.1f: %.4f and %.4f." % [hour, thick, haze]
	_check(by_hour[1.0][0] > 0.01 and by_hour[6.5][0] > 0.01 and by_hour[12.0][0] == 0.0 and by_hour[12.0][1] > 0.0 and by_hour[12.0][1] < by_hour[6.5][1],
		"MIST thick by night and at dawn, gone by noon but for a haze.%s" % said)
	# Halfway between two rows it is halfway between them, and past the ends it is the end.
	var low: Array = ZoneMist.HOURS[1]
	var high: Array = ZoneMist.HOURS[2]
	var between := ZoneMist.at_height((float(low[0]) + float(high[0])) * 0.5, true)
	_check(is_equal_approx(between["haze"], (float(low[1]) + float(high[1])) * 0.5) and is_equal_approx(ZoneMist.at_height(90.0, false)["haze"], ZoneMist.HOURS[-1][2])
		and is_equal_approx(ZoneMist.at_height(-90.0, true)["mist"], ZoneMist.HOURS[0][3]), "MIST it goes from one row to the next, and stays at the last")

	# It lies on the ground and on the water.
	var terrain: TerrainMesh = world.get_node("TerrainMesh")
	var floors := ZoneMist._floors(terrain, world.get_node("Water"))
	floors.convert(Image.FORMAT_RF)
	var off := 0.0
	var where := ""
	var spots: Array = [["the market", Vector2(ZoneLayout.to_world_xz(ZoneLayout.COLDRUN_ARRIVAL)), NAN]]
	for water: Dictionary in ZoneLayout.WATERS:
		spots.append([water["name"], ZoneLayout.to_world_xz(water["center"]), float(water["level"])])
	spots.append(["the bay", Vector2(-1100, 1300), float(ZoneLayout.SEAS[0]["level"])])
	for spot: Array in spots:
		var half := terrain.grid_size * terrain.cell_size * 0.5
		var x := roundi((spot[1].x + half) / terrain.cell_size)
		var z := roundi((spot[1].y + half) / terrain.cell_size)
		var ground := terrain.heights[z * (terrain.grid_size + 1) + x]
		var should: float = ground if is_nan(spot[2]) else maxf(ground, spot[2])
		var miss := absf(floors.get_pixel(x, z).r - should)
		if miss > off:
			off = miss
			where = spot[0]
	_check(floors.get_width() == terrain.grid_size + 1 and off <= FLOOR_ERROR, "MIST it lies on the ground, and on the water where there is some (%.3f m off at the most, %s)" % [off, where])

	# Night vision brightens the whole picture: a lamp's glow in the mist must not
	# grow with it.
	var lamps := get_nodes_in_group(ZoneMist.LAMPS)
	clock.time_of_day = 1.0 / 24.0
	var glows: Array[float] = []
	for gain: float in [1.0, 2.6, 5.0]:
		clock.view_gain = gain
		mist.set_by_clock()
		var share: float = (lamps[0] as Light3D).light_volumetric_fog_energy
		if not lamps.all(func(l: Light3D) -> bool: return is_equal_approx(l.light_volumetric_fog_energy, share)):
			share = -1.0
		glows.append(share * gain)
	var hung := OmniLight3D.new()
	world.add_child(hung)
	ZoneMist.add_lamp(hung)
	var hung_right := is_equal_approx(hung.light_volumetric_fog_energy, ZoneMist.lamp_share) and is_equal_approx(ZoneMist.lamp_share * clock.view_gain, ZoneMist.LAMP_SHARE)
	hung.free()
	clock.view_gain = 1.0
	mist.set_by_clock()
	_check(lamps.size() > 20 and glows.all(func(g: float) -> bool: return absf(g - ZoneMist.LAMP_SHARE) <= ZoneMist.LAMP_STEP * 5.0) and hung_right,
		"MIST %d lamps in the open glow alike in it for every race's eyes, and so does one hung later (%s)" % [lamps.size(), ", ".join(glows.map(func(g: float) -> String: return "%.2f" % g))])
	# A room's lamp lights none until a wall can hold its light.
	var leaks := LampWalls._lamps.filter(func(l: OmniLight3D) -> bool: return l.has_meta(LampWalls.ROOM) and not l.shadow_enabled and l.light_volumetric_fog_energy > 0.0).size()
	_check(leaks == 0, "MIST no room's lamp lights it through a wall (%d)" % leaks)
	_ended.append("MIST")


# ── The water ────────────────────────────────────────────────────────────────

func _water(world: Node, clock: Node) -> void:
	var water: ZoneWater = world.get_node("Water")
	var sky: ShaderMaterial = (world.get_node("WorldEnvironment") as WorldEnvironment).environment.sky.sky_material
	var wrong: Array[String] = []
	var told := {}
	for hour: float in [12.0, 18.5]:
		clock.time_of_day = hour / 24.0
		clock._apply()
		water._process(1.0)
		for part: StringName in ZoneWater.SKY_PARTS:
			var painted: Variant = sky.get_shader_parameter(part)
			if painted == null or water._material.get_shader_parameter(part) != painted:
				wrong.append("%s at %.1f" % [part, hour])
			told[[part, hour]] = painted
	_check(wrong.is_empty() and told[[&"horizon_color", 12.0]] != told[[&"horizon_color", 18.5]], "WATER it is told the sky it is under, and told again as that changes %s" % ", ".join(wrong))
	var shade: Variant = water._material.get_shader_parameter(&"shade_light")
	_check(shade is Vector3 and (shade as Vector3).length() > 0.0, "WATER and the light in the shade (%s)" % str(shade))
	var parts := water.surfaces.values().filter(func(s: MeshInstance3D) -> bool: return s.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or s.material_override != water._material)
	_check(not water.surfaces.is_empty() and parts.is_empty(), "WATER none of its %d surfaces has a part in the light thrown back" % water.surfaces.size())
	_ended.append("WATER")


# ── The log ──────────────────────────────────────────────────────────────────

func _card() -> void:
	var line := GraphicsQuality.card_line()
	_check(line.begins_with("Graphics card: ") and not line.contains("\n"), "CARD in one line (\"%s\")" % line)
	var log_node := root.get_node("/root/DebugLog")
	_check(log_node.recent_lines.any(func(said: Dictionary) -> bool: return (said["text"] as String).contains("Graphics quality: High")),
		"CARD the log says the level where it changes")
	# A log of the probe's own: every tool run on this machine writes the one it has.
	var own := GDScript.new()
	own.source_code = "extends \"%s\"\nfunc log_path() -> String:\n\treturn \"%s\"\n" % [LOG_SCRIPT, OWN_LOG]
	own.reload()
	var started: Node = own.new()
	root.add_child(started)
	var head := FileAccess.get_file_as_string(OWN_LOG).split("\n")
	_check(head.size() > 2 and head[1].contains(BuildInfo.one_line()) and head[2].contains(line), "CARD the third line of the log, under the build")
	started._line_count = started.MAX_LINES - 1
	started._write_raw("the line that fills it")
	head = FileAccess.get_file_as_string(OWN_LOG).split("\n")
	_check(not "\n".join(head).contains("the line that fills it") and "\n".join(head).contains(line), "CARD and at the head of the one that follows a full one")
	started.free()
	for left: String in [OWN_LOG, OWN_LOG.replace(".log", "_prev.log")]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
	_ended.append("CARD")
