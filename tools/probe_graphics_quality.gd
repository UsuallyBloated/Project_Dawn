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
#   EVEN     what High does not ask the engine for of the light in the shade is laid
#            on everything alike, out of doors and in a room, and comes to the whole;
#   FAIR     a level changes those things and nothing else about what is drawn: the
#            mist is as thick, the grass as full and everything is seen from as far,
#            or turning the setting down would show one player what is hidden from
#            another;
#   MOVING   what moves is lit by the light thrown back and throws none itself, or
#            a wolf would leave a wall where it had stood; nor do trees and rocks,
#            which are drawn by how far off they are; what is built does both;
#   MIST     thick in the dark hours, gone by noon, lying on the ground and the
#            water, never thicker or thinner at a stroke, drifting by the game's
#            clock, lit by no moon in a room, and no brighter round a lamp for a race
#            that sees in the dark;
#   WATER    it mirrors the sky it is under, takes the same light at every level, and
#            has no part in the light thrown back;
#   CARD     debug.log says what the game is drawn on.
#
# What only the graphics card knows is not read back here: how fine the sun's shadow
# is drawn, and how bright a view comes out (tools/compare_quality.gd measures that).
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
const PARTS := ["sun_splits", "sun_reach", "sun_map", "lamp_shadows", "corners", "bounce"]
# And all that putting one on may change of the zone's environment and its sun. (The
# last two are numbers the engine lists only while light is thrown back.)
const OF_THE_ENVIRONMENT := ["ambient_light_energy", "background_energy_multiplier", "sdfgi_enabled", "ssao_enabled", "volumetric_fog_ambient_inject",
	"sdfgi_cascade0_distance", "sdfgi_max_distance"]
const OF_THE_SUN := ["directional_shadow_max_distance", "directional_shadow_mode"]
# The most lights the engine will throw back (its MAX_DYNAMIC_LIGHTS): the first it
# was told of, so one too many loses a lamp beside the player. And how many of them
# are kept for what comes and goes, ships' lamps and spells.
const LIGHTS_THROWN_BACK := 128
const LIGHTS_SPARE := 12
const MARKET := Vector3(-822, 10, 739)
# Where there is grass to look at, and a spot in the inn's common room.
const MEADOW := Vector3(-600, 60, -190)
const INN := Vector3(-896.0, 9.9, 722.0)
# The day the zone is looked at: in the autumn, when it is dark by seven in the
# evening and light by seven in the morning. (By the real clock the season would be
# whatever it is today.)
const DAY := 268.0
# The days on which the mist is followed through every minute, midwinter first.
const MIST_DAYS: Array[float] = [314.0, 44.0, 134.0, 224.0, DAY]
# What the engine gives a floor and a wall in the shade at Medium, read off its own
# picture of bare white shapes on 2026-12-31 (linear light): day, hour, floor, wall. What
# High lays on evenly is a share of this, so it must be told the same, to a tenth.
const SHADE_SEEN := [
	[267.0, 12.0, Color(0.346, 0.429, 0.545), Color(0.415, 0.482, 0.582)],
	[267.0, 17.8, Color(0.080, 0.084, 0.156), Color(0.101, 0.098, 0.174)],
	[267.0, 23.0, Color(0.025, 0.046, 0.090), Color(0.030, 0.056, 0.109)],
	[134.0, 12.0, Color(0.288, 0.417, 0.652), Color(0.355, 0.499, 0.731)],
]
# How much the haze and the mist may change in a minute of the game's day.
const MIST_STEP := 0.0004
# The people of the zone, by group.
const PEOPLE := ["dialogue_npcs", "vendor_npcs", "banker_npcs"]
# How far the mist's floor may be from the ground it was made of, metres: it is
# kept in half the digits (zone_mist.gd).
const FLOOR_ERROR := 0.07
# The probe's parts. A script error ends the one it happens in without a word, so
# each says when it has come to its end.
const ALL_PARTS := ["LEVELS", "CHOICE", "SAVED", "OPTIONS", "SCENE", "PUT ON", "EVEN", "MOVING", "MIST", "WATER", "CARD"]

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
			if float(less[part]) > float(more[part]):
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
	clock.day_override = DAY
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
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_position = MEADOW
	camera.make_current()

	await _put_on(world, light, settings, clock)
	await _even(world, light, clock)
	_moving(world)
	_mist(world, mist, clock)
	_moon(mist, camera)
	_water(world, light, clock)
	camera.free()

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
	for named: String in was:
		if not now.has(named):
			out.append(named)
	out.sort()
	return out


# What is drawn, how it is, and from how far off: every mesh of the zone and how many
# of it there are, the mist, and the picture's own settings. (The grass grows about
# the camera, a few squares a frame.)
func _drawn(world: Node) -> Dictionary:
	(world.get_node("Mist") as ZoneMist)._process(1.0)
	var grass: ZoneGrass = world.get_node("Grass")
	await process_frame
	while not grass.settled():
		await process_frame
	var out := {}
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		var many := g as MultiMeshInstance3D
		out[str(world.get_path_to(g))] = [g.is_visible_in_tree(), g.visibility_range_begin, g.visibility_range_end, g.transparency, g.lod_bias, g.layers, g.cast_shadow, g.gi_mode,
			[many.multimesh.instance_count, many.multimesh.visible_instance_count] if many != null and many.multimesh != null else []]
	var mist := world.get_node("Mist") as FogVolume
	for named in ["thickness", "deep", "bank_size", "banks", "drift", "thinnest"]:
		out["mist " + named] = (mist.material as ShaderMaterial).get_shader_parameter(named)
	out["mist shape"] = [mist.shape, mist.visible]
	for named in ["scaling_3d_scale", "scaling_3d_mode", "mesh_lod_threshold", "msaa_3d", "screen_space_aa", "use_taa", "use_occlusion_culling"]:
		out["picture " + named] = root.get(named)
	return out


func _put_on(world: Node, light: ZoneLight, settings: Node, clock: Node) -> void:
	var walls: LampWalls = world.get_node("LampWalls")
	var environment: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun: DirectionalLight3D = world.get_node("Sun")
	var medium := [_said(environment), _said(sun), await _drawn(world)]
	var tufts := (medium[2] as Dictionary).keys().filter(func(named: String) -> bool: return named.begins_with("Grass/")).size()
	_check((medium[2] as Dictionary).size() > 1000 and tufts > 10, "FAIR %d things drawn are looked at, %d of them grass" % [(medium[2] as Dictionary).size(), tufts])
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
		clock._apply()
		var thrown_back: bool = environment.sdfgi_enabled and clock.light_bounces and is_equal_approx(RoomShade._let_in, 1.0) and light._even.size() == 2 * ZoneLight.EVEN_FROM.size()
		var washed: bool = not environment.sdfgi_enabled and not clock.light_bounces and is_equal_approx(RoomShade._let_in, RoomShade.SKY_SHARE) and light._even.is_empty()
		_check(thrown_back if its["bounce"] else washed, "PUT ON %s: light %s" % [named, "is thrown back, and what is not asked of it laid on evenly" if its["bounce"] else "is not thrown back, and the shade is the one wash"])
		var changed := _differs(medium[0], _said(environment)).filter(func(n: String) -> bool: return not OF_THE_ENVIRONMENT.has(n))
		changed += _differs(medium[1], _said(sun)).filter(func(n: String) -> bool: return not OF_THE_SUN.has(n))
		changed += _differs(medium[2], await _drawn(world))
		_check(changed.is_empty(), "FAIR %s changes nothing of what can be seen %s" % [named, ", ".join(changed.slice(0, 6))])
	await process_frame
	_check(light.get_child_count() == 0, "PUT ON Medium after the others keeps none of the even light's lamps (%d)" % light.get_child_count())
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
	_ended.append("PUT ON")


# ── High's even light ────────────────────────────────────────────────────────

# How strong a light is, as a colour on what it falls straight on.
static func _shines(light: Light3D) -> Color:
	return light.light_color.srgb_to_linear() * light.light_energy


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.002 and absf(a.g - b.g) < 0.002 and absf(a.b - b.b) < 0.002


func _even(world: Node, light: ZoneLight, clock: Node) -> void:
	var environment: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky: ShaderMaterial = environment.sky.sky_material
	var asked_at := {}
	for hour: float in [12.0, 18.0, 1.0]:
		clock.time_of_day = hour / 24.0
		light.put_on(GraphicsQuality.MEDIUM)
		clock._apply()
		var whole := [environment.ambient_light_energy, environment.ambient_light_energy * environment.volumetric_fog_ambient_inject]
		light.put_on(GraphicsQuality.HIGH)
		clock._apply()
		light._process(0.0)
		var asked: float = clock.asked_share()
		asked_at[hour] = asked
		_check(is_equal_approx(environment.ambient_light_energy, whole[0] * asked) and is_equal_approx(environment.background_energy_multiplier, asked)
			and is_equal_approx(sky.get_shader_parameter("background_energy"), asked), "EVEN at %02d:00 the engine is asked for %.2f of the light in the shade, and the sky seen is not turned down" % [hour, asked])
		_check(is_equal_approx(environment.ambient_light_energy * environment.volumetric_fog_ambient_inject, whole[1]) and environment.volumetric_fog_gi_inject == 0.0,
			"EVEN at %02d:00 the mist takes the light it takes at Medium" % hour)
		var sides := ZoneLight.EVEN_FROM.size()
		var wrong: Array[String] = []
		for i in light._even.size():
			var stands_for: Color = clock.fill_on_floors * ZoneLight.EVEN_OVERHEAD if i % sides == 0 else clock.fill_on_walls * ZoneLight.EVEN_ASIDE
			var share := (1.0 - asked) * (1.0 if i < sides else RoomShade.SKY_SHARE)
			if not _near(_shines(light._even[i]), stands_for * share):
				wrong.append("lamp %d" % i)
		_check(wrong.is_empty() and clock.fill_on_floors.get_luminance() > 0.0, "EVEN at %02d:00 the rest of it comes from the even light, and a room's share of that indoors %s" % [hour, ", ".join(wrong)])
	_check(is_equal_approx(asked_at[12.0], clock.ASKED_BY_DAY) and is_equal_approx(asked_at[1.0], clock.ASKED_BY_NIGHT) and asked_at[18.0] < asked_at[12.0] and asked_at[18.0] > asked_at[1.0],
		"EVEN less is asked of it the darker it is (%s)" % ", ".join(asked_at.values().map(func(a: float) -> String: return "%.2f" % a)))
	var off := 0.0
	var where := ""
	for seen: Array in SHADE_SEEN:
		clock.day_override = seen[0]
		clock.time_of_day = seen[1] / 24.0
		clock._apply()
		for pair: Array in [["a floor", clock.fill_on_floors, seen[2]], ["a wall", clock.fill_on_walls, seen[3]]]:
			for part in 3:
				var miss := absf((pair[1] as Color)[part] / (pair[2] as Color)[part] - 1.0)
				if miss > off:
					off = miss
					where = "%s on day %d at %.1f" % [pair[0], seen[0], seen[1]]
	clock.day_override = DAY
	_check(off < 0.1, "EVEN and the whole is what a floor and a wall have at Medium (%.0f%% off at the most, %s)" % [off * 100.0, where])
	# What the even light falls on, and what it leaves alone.
	var outside := light._even.slice(0, ZoneLight.EVEN_FROM.size())
	var inside := light._even.slice(ZoneLight.EVEN_FROM.size())
	_check(outside.all(func(l: OmniLight3D) -> bool: return l.light_cull_mask & LampWalls.OUTDOORS and not l.light_cull_mask & (ZoneInsides.LAYER | ZoneWater.LAYER))
		and inside.all(func(l: OmniLight3D) -> bool: return l.light_cull_mask == ZoneInsides.LAYER), "EVEN one set of it is for out of doors, one for rooms, and none falls on the water")
	_check(light._even.all(func(l: OmniLight3D) -> bool: return l.light_specular == 0.0 and l.light_bake_mode == Light3D.BAKE_DISABLED and l.light_volumetric_fog_energy == 0.0 and not l.shadow_enabled),
		"EVEN it glints on nothing, is thrown back by nothing, and lights no mist")
	# Whichever way a face looks, it takes about as much as another.
	var least := 9.0
	var most := 0.0
	for i in 2000:
		var up := 1.0 - 2.0 * (i + 0.5) / 2000.0
		var face := Vector3(sqrt(1.0 - up * up) * cos(i * 2.399963), up, sqrt(1.0 - up * up) * sin(i * 2.399963))
		var takes := 0.0
		for from in ZoneLight.EVEN_FROM:
			takes += maxf(face.dot(from), 0.0)
		least = minf(least, takes)
		most = maxf(most, takes)
	_check(least > 0.7 and most < 1.25, "EVEN no way a face can look is dark in it, or twice lit (%.2f to %.2f)" % [least, most])
	light.put_on(GraphicsQuality.MEDIUM)
	clock.time_of_day = 1.0 / 24.0
	clock._apply()
	await process_frame
	_ended.append("EVEN")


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
	# Whatever wears a painted model's materials is drawn by how far off it is.
	var by_distance := [0, 0]
	for part: String in ["Town", "Flora", "Grass", "Assets", "Landmarks", "Insides", "TerrainMesh"]:
		var built := [0, 0]
		for node in world.get_node(part).find_children("*", "GeometryInstance3D", true, false):
			var g := node as GeometryInstance3D
			var mesh: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else (g as MeshInstance3D).mesh if g is MeshInstance3D else null
			var painted := mesh != null and mesh.get_surface_count() > 0 and SceneryModels._materials.values().has(mesh.surface_get_material(0))
			var count: Array = by_distance if painted else built
			count[0] += 1
			if g.gi_mode == (GeometryInstance3D.GI_MODE_DYNAMIC if painted else GeometryInstance3D.GI_MODE_STATIC):
				count[1] += 1
		if built[0] > 0:
			_check(built[0] == built[1], "MOVING all that is built of %s does (%d of %d)" % [part, built[1], built[0]])
	_check(by_distance[0] > 500 and by_distance[0] == by_distance[1], "MOVING and no tree, rock or grass, which are not there for the pass that asks (%d of %d)" % [by_distance[1], by_distance[0]])
	# No crag stands in the zone today, and anyone may set one down in it. (Built out
	# of the tree, where the zone's ear for what arrives does not hear it.)
	var crag := ZoneAssets.of("crag_1", Vector2.ZERO, 0.0, world.get_node("TerrainMesh"))
	crag._build()
	var stones := crag.find_children("*", "GeometryInstance3D", true, false)
	_check(not stones.is_empty() and stones.all(func(g: GeometryInstance3D) -> bool: return g.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC),
		"MOVING nor does a crag, set down by hand (%d meshes)" % stones.size())
	crag.free()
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
	var between := ZoneMist.at_height((float(low[0]) + float(high[0])) * 0.5, 6.0)
	_check(is_equal_approx(between["haze"], (float(low[1]) + float(high[1])) * 0.5) and is_equal_approx(ZoneMist.at_height(90.0, 15.0)["haze"], ZoneMist.HOURS[-1][2])
		and is_equal_approx(ZoneMist.at_height(-90.0, 1.0)["mist"], ZoneMist.HOURS[0][3]), "MIST it goes from one row to the next, and stays at the last")
	# And through the whole day, the short ones too, whose noon has the sun low.
	var leap := 0.0
	var at := ""
	for day in MIST_DAYS:
		var before := {}
		for minute in 1441:
			var days := day + minute / 1440.0
			var now := ZoneMist.at_height(SkyEphemeris.sun_height_deg(days), fposmod(days, 1.0) * 24.0)
			for part: String in ["haze", "mist"]:
				if not before.is_empty() and absf(now[part] - before[part]) > leap:
					leap = absf(now[part] - before[part])
					at = "the %s on day %d at %02d:%02d" % [part, int(day), minute / 60, minute % 60]
			before = now
	_check(leap < MIST_STEP, "MIST it never changes at a stroke (by %.5f in a minute at the most, %s)" % [leap, at])
	# Where its banks lie is the game's clock's to say, and one place after another.
	var second: float = clock.days_total() * clock.DAY_DURATION
	var went := ZoneMist.drift_at(second + 10.0) - ZoneMist.drift_at(second)
	mist.set_by_clock()
	_check(((mist.material as ShaderMaterial).get_shader_parameter("drift") as Vector2).distance_to(ZoneMist.drift_at(second)) < 0.001
		and went.distance_to(ZoneMist.WIND * 10.0 / ZoneMist.BANK_SIZE) < 0.001, "MIST its banks drift with the wind by the game's clock (%.3f, %.3f of one in ten seconds)" % [went.x, went.y])
	var farthest := 0.0
	for i in 5000:
		var where := ZoneMist.drift_at(second + i * 7.0)
		farthest = maxf(farthest, maxf(where.x, where.y) if minf(where.x, where.y) >= 0.0 else INF)
	# The shader's second noise is finer by a number written in the shader, and must come
	# round with the first.
	var finer := RegEx.create_from_string("noise\\(q \\* ([0-9.]+) \\+ vec2\\([^)]*\\), round\\(banks \\* ([0-9.]+)\\)\\)").search(ZoneMist.SHADER.code)
	var rounds := ZoneMist.BANKS * finer.get_string(1).to_float() if finer != null and finer.get_string(1) == finer.get_string(2) else 0.5
	_check(farthest < ZoneMist.BANKS and ZoneMist.SHADER.code.contains("noise(q, banks)") and absf(rounds - roundf(rounds)) < 0.001,
		"MIST and come round again without a seam (%.1f of %.0f banks, %.2f of the finer)" % [farthest, ZoneMist.BANKS, rounds])

	# It lies on the ground and on the water.
	var terrain: TerrainMesh = world.get_node("TerrainMesh")
	var floors := ZoneMist._floors(terrain, world.get_node("Water"))
	floors.convert(Image.FORMAT_RF)
	var off := 0.0
	var worst := "anywhere"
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
			worst = spot[0]
	_check(floors.get_width() == terrain.grid_size + 1 and off <= FLOOR_ERROR, "MIST it lies on the ground, and on the water where there is some (%.3f m off at the most, %s)" % [off, worst])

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
	_ended.append("MIST")


# The moon has no shadow: in a closed room it would light the mist through the wall.
# (That no room's lamp does is tools/check_lamp_walls.gd's.)
func _moon(mist: ZoneMist, camera: Camera3D) -> void:
	var moon: Light3D = get_first_node_in_group("moon")
	var seen: Array[float] = []
	for at: Vector3 in [INN, MARKET]:
		camera.global_position = at
		mist._process(ZoneMist.MOON_SECS * 0.5)
		seen.append(moon.light_volumetric_fog_energy)
		mist._process(ZoneMist.MOON_SECS)
		seen.append(moon.light_volumetric_fog_energy)
	var half := ZoneMist.MOON_SHARE * 0.5
	_check(is_equal_approx(seen[0], half) and seen[1] == 0.0 and is_equal_approx(seen[2], half) and is_equal_approx(seen[3], ZoneMist.MOON_SHARE),
		"MIST the moon lights none to whoever is in a room, and goes and comes back gently (%s)" % str(seen))


# ── The water ────────────────────────────────────────────────────────────────

func _water(world: Node, light: ZoneLight, clock: Node) -> void:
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
	light.put_on(GraphicsQuality.HIGH)
	clock._apply()
	water.mirror_sky()
	var at_high: Variant = water._material.get_shader_parameter(&"shade_light")
	light.put_on(GraphicsQuality.MEDIUM)
	clock._apply()
	_check(shade is Vector3 and (shade as Vector3).length() > 0.0 and (shade as Vector3).distance_to(at_high) < 0.0001, "WATER and the light in the shade, the same at High (%s)" % str(shade))
	var parts := water.surfaces.values().filter(func(s: MeshInstance3D) -> bool:
		return s.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or s.material_override != water._material or s.layers != ZoneWater.LAYER)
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
