class_name ZoneLight
extends Node

# Puts the graphics quality setting (scripts/graphics_quality.gd) on the zone, as
# the zone loads and each time the setting changes: the sun's shadows and the
# lamps', the cells the mist is worked out in and, at High, shade in the corners
# and the light that walls and ground throw back (the engine's SDFGI).
#
# At Low and Medium what fills a shadow is one wash everywhere: half the sky as it
# is painted, half the painter's own shade colour (autoloads/time_of_day.gd), and
# less of it for whatever is indoors (room_shade.gd). At High it is what reaches a
# place past everything that stands about it, so three things change with it:
#   * only the sky is asked, so the painter's shade colour is laid over the sky
#     that is asked (TimeOfDay.light_bounces);
#   * nothing indoors is dimmed by hand: its walls do that;
#   * the mist is filled the same way, or it would glow in a cellar.
#
# The engine works what stands about into cells as they come near the camera, and
# leaves them so: a wolf would be a wall where it had stood. So whatever moves is
# left out of that and is lit all the same: every child of the zone after this
# node, and all that enters the game once the zone is built. (This node belongs
# after everything that is built and before everybody.) A door is left in as it
# hung when it was worked, which is shut; the water is left out by its own builder
# (zone_water.gd).
#
# The sun has no width (`light_angular_distance`) at any level. With one the engine
# blurs a shadow's edge the more the further off what throws it stands, and without
# end for a hill or a tall house near where the sun's shadows begin: those threw none
# at all, and mornings and evenings the ground was sunlit through them.
#
# Drawn only: nothing here is asked by any rule of the game.

const SPLITS := {1: DirectionalLight3D.SHADOW_ORTHOGONAL, 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}
# The sky's own part in what fills a shadow, where the painter's shade colour has
# the rest (the zone's scene says the same).
const SKY_SHARE := 0.5
# The autoloads, by path: a tool that names this class before they exist still
# compiles.
const SETTINGS_PATH := ^"/root/GameSettings"
const CLOCK_PATH := ^"/root/TimeOfDay"
const LOG_PATH := ^"/root/DebugLog"

@export var environment_path := NodePath("../WorldEnvironment")
@export var sun_path := NodePath("../Sun")
@export var lamp_walls_path := NodePath("../LampWalls")

# The level in force here, or -1 before the first.
var level := -1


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
	var cells: Vector2i = its["mist_cells"]
	RenderingServer.environment_set_volumetric_fog_volume_size(cells.x, cells.y)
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
	environment.ambient_light_sky_contribution = 1.0 if on else SKY_SHARE
	environment.volumetric_fog_ambient_inject = 0.0 if on else 1.0
	RoomShade.let_in(1.0 if on else RoomShade.SKY_SHARE)
	var clock := get_node_or_null(CLOCK_PATH)
	if clock != null:
		clock.light_bounces = on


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
