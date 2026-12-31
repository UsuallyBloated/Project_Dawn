class_name ZoneLight
extends Node

# Puts the graphics quality setting (scripts/graphics_quality.gd) on the zone, as
# the zone loads and each time the setting changes: the sun's shadows and the
# lamps' and, at High, shade in the corners and the light that walls and ground
# throw back (the engine's SDFGI).
#
# At Low and Medium what fills a shadow is one wash everywhere: half the sky as it
# is painted, half the painter's own shade colour (autoloads/time_of_day.gd), and
# less of it for whatever is indoors (room_shade.gd). The bounced light puts the
# engine's own answer in its place: the light of the sky past everything that
# stands about, and nothing where little gets past. An alley would be black at
# High and plain at Medium. So:
#   * the engine is asked for a share of what fills a shadow, half by day and next
#     to nothing by night (TimeOfDay.asked_share), and that share it works out;
#   * the rest is laid on everything alike by lights of our own that nothing
#     stops, as the wash is (_even_lights): out of doors all of it, indoors the
#     share a room has at the other levels;
#   * the mist takes what it takes at the other levels.
# (What of that is laid on evenly goes by what is drawn indoors and what is not, so at
# High a body takes the room's share of it in one step at the door, where at the other
# levels room_shade.gd brings it down over a third of a second.)
#
# The engine works what stands about into cells as they come near the camera, and
# leaves them so: a wolf would be a wall where it had stood, and a window lit at
# dusk stays dark in them until they are worked again. So whatever moves is left
# out of that and is lit all the same: every child of the zone after this node, and
# all that enters the game once the zone is built. (This node belongs after
# everything that is built and before everybody.) A door is left in as it hung when
# it was worked, which is shut. The water is left out by its own builder
# (zone_water.gd), and so is all that changes its make by how far off it is, trees
# and rocks and grass: in the pass that works the cells it would be far off
# everywhere but at the zone's middle (SceneryModels.LEFT_OUT).
#
# The sun has no width (`light_angular_distance`) at any level. With one the engine
# blurs a shadow's edge the more the further off what throws it stands, and without
# end for a hill or a tall house near where the sun's shadows begin: those threw none
# at all, and mornings and evenings the ground was sunlit through them.
#
# Drawn only: nothing here is asked by any rule of the game.

const SPLITS := {1: DirectionalLight3D.SHADOW_ORTHOGONAL, 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}
# The autoloads, by path: a tool that names this class before they exist still
# compiles.
const SETTINGS_PATH := ^"/root/GameSettings"
const CLOCK_PATH := ^"/root/TimeOfDay"
const LOG_PATH := ^"/root/DebugLog"

# Where the even light comes from: straight overhead, which alone falls on what
# looks up, and from three sides a little under the horizon, which between them
# light every wall about alike, and what looks down.
const EVEN_FROM: Array[Vector3] = [Vector3(0.0, 1.0, 0.0), Vector3(0.943, -0.333, 0.0), Vector3(-0.471, -0.333, 0.816), Vector3(-0.471, -0.333, -0.816)]
# How strong each is for the light it stands for: a floor is lit a little too
# brightly far off, and no wall by the whole of its three (tools/compare_quality.gd).
const EVEN_OVERHEAD := 0.95
const EVEN_ASIDE := 1.22
# How far off they hang and how far they reach, metres: from there each shines one
# way on the whole zone. They are lamps and not suns because the engine puts a glow
# in the haze toward every sun, and has room for eight.
const EVEN_AWAY := 100000.0
const EVEN_REACH := 1000000.0

@export var environment_path := NodePath("../WorldEnvironment")
@export var sun_path := NodePath("../Sun")
@export var lamp_walls_path := NodePath("../LampWalls")

# The level in force here, or -1 before the first.
var level := -1
# The even light's lamps, while there are any: out of doors and then indoors, each
# in EVEN_FROM's order.
var _even: Array[OmniLight3D] = []


func _ready() -> void:
	for i in range(get_index() + 1, get_parent().get_child_count()):
		leave_out(get_parent().get_child(i))
	get_tree().node_added.connect(_on_node_added)
	var settings := get_node_or_null(SETTINGS_PATH)
	if settings == null:
		put_on(GraphicsQuality.MEDIUM)
		return
	settings.graphics_quality_changed.connect(put_on)
	put_on(settings.graphics_quality)


# Sets everything a level says. Again and again does no harm.
func put_on(quality: int) -> void:
	var its: Dictionary = GraphicsQuality.LEVELS[quality]
	var sun := get_node_or_null(sun_path) as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_mode = SPLITS[its["sun_splits"]]
		sun.directional_shadow_max_distance = its["sun_reach"]
	RenderingServer.directional_shadow_atlas_set_size(its["sun_map"], true)
	var walls := get_node_or_null(lamp_walls_path) as LampWalls
	if walls != null:
		walls.budget = its["lamp_shadows"]
		walls.bouncing = LampWalls.THROWN_BACK if its["bounce"] else 0
	var holder := get_node_or_null(environment_path) as WorldEnvironment
	if holder != null:
		holder.environment.ssao_enabled = its["corners"]
		_bounce(holder.environment, its["bounce"])
	var changed := quality != level
	level = quality
	var debug_log := get_node_or_null(LOG_PATH)
	if changed and debug_log != null:
		debug_log.info("Graphics quality: %s" % GraphicsQuality.NAMES[quality])


# Light thrown back by what it falls on, and what goes with it (the header).
func _bounce(environment: Environment, on: bool) -> void:
	environment.sdfgi_enabled = on
	RoomShade.let_in(1.0 if on else RoomShade.SKY_SHARE)
	var clock := get_node_or_null(CLOCK_PATH)
	if clock != null:
		clock.light_bounces = on
	if on and _even.is_empty():
		_even = _even_lights(LampWalls.EVERYTHING & ~ZoneInsides.LAYER & ~ZoneWater.LAYER) + _even_lights(ZoneInsides.LAYER)
	elif not on:
		for light in _even:
			light.queue_free()
		_even.clear()
		environment.volumetric_fog_ambient_inject = 1.0
	set_process(on)
	if on:
		_process(0.0)


# The lamps of the even light for what is on these layers.
func _even_lights(layers: int) -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for from in EVEN_FROM:
		var light := OmniLight3D.new()
		light.light_cull_mask = layers
		light.light_specular = 0.0
		light.light_bake_mode = Light3D.BAKE_DISABLED
		light.light_volumetric_fog_energy = 0.0
		light.omni_range = EVEN_REACH
		light.omni_attenuation = 0.0
		light.position = from * EVEN_AWAY
		add_child(light)
		out.append(light)
	return out


# (At High only.) Keeps the even light, and the mist's, in step with the clock.
func _process(_delta: float) -> void:
	var clock := get_node_or_null(CLOCK_PATH)
	var holder := get_node_or_null(environment_path) as WorldEnvironment
	if clock == null or holder == null:
		return
	var asked: float = clock.asked_share()
	# The engine lights the mist by what fills a shadow too, turned down with it.
	holder.environment.volumetric_fog_ambient_inject = 1.0 / asked
	for i in _even.size():
		var falls: Color = clock.fill_on_floors * EVEN_OVERHEAD if i % EVEN_FROM.size() == 0 else clock.fill_on_walls * EVEN_ASIDE
		falls *= 1.0 - asked
		if i >= EVEN_FROM.size():
			falls *= RoomShade.SKY_SHARE
		# A light wants its colour as it looks on a screen, and its strength apart.
		var strong := maxf(maxf(falls.r, falls.g), maxf(falls.b, 0.0001))
		_even[i].light_color = Color(falls.r / strong, falls.g / strong, falls.b / strong).linear_to_srgb()
		_even[i].light_energy = strong


func _on_node_added(node: Node) -> void:
	_leave_out_one(node)


# Leaves everything drawn under a node out of what light is thrown back by.
static func leave_out(node: Node) -> void:
	_leave_out_one(node)
	for child in node.get_children():
		leave_out(child)


static func _leave_out_one(node: Node) -> void:
	var drawn := node as GeometryInstance3D
	if drawn != null:
		drawn.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
