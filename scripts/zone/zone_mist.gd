class_name ZoneMist
extends FogVolume

# The zone's mist: air that lamps and sunbeams light up (the engine's volumetric
# fog). It is thickest at dawn and in the night and all but gone by noon, and it
# follows the sun's height, not the hour, so a winter noon keeps a little of it.
# Two parts:
#   * the haze, a thin even veil everywhere, which the light between the trees
#     and out of a lamp shows up in;
#   * the mist proper, lying along the ground and on the water a few metres deep
#     and drifting in banks (assets/materials/mist.gdshader).
# It is one mist for everybody: the same banks in the same places, since they drift
# by the game's clock, and the same thickness at every graphics quality
# (scripts/graphics_quality.gd), or one player could see through it where another
# cannot. (For up to a minute after coming in, until the server's next send, that clock
# is behind by as long as the zone took to load: some seconds, a few metres of drift.)
#
# A lamp in the open lights the mist (add_lamp); a room's lights none until a
# wall can hold its light (lamp_walls.gd), since the engine asks nothing else of a
# light in fog. The moon has no shadow, so to whoever is in a room it lights none.
#
# Drawn only: nothing here is asked by any rule of the game.

# By the sun's height in degrees, lowest first, blended between: the haze before
# noon and after it, the mist before noon and after it (NOON_HOURS says how the one
# goes over into the other; each the share of the
# light a metre of it takes), how many metres deep the mist lies, how much of the
# sun's light they catch, how far forward they throw it (0 every way alike,
# 1 straight on: a high one draws the glow in round the sun), and how much of it
# lies over the sky behind (all of it by night, or a lamp's glow and the misty sea
# would end in a hard line at the sky; less by day, for the painter's blue).
const HOURS := [
	[-12.0, 0.0020, 0.0020, 0.0130, 0.0130, 7.0, 1.5, 0.60, 1.0],
	[-4.0, 0.0025, 0.0020, 0.0140, 0.0090, 7.0, 1.5, 0.60, 1.0],
	[2.0, 0.0032, 0.0020, 0.0140, 0.0050, 9.0, 1.5, 0.65, 1.0],
	[9.0, 0.0044, 0.0020, 0.0090, 0.0020, 13.0, 2.4, 0.75, 0.8],
	[16.0, 0.0044, 0.0018, 0.0040, 0.0, 16.0, 2.6, 0.75, 0.6],
	[30.0, 0.0018, 0.0015, 0.0, 0.0, 16.0, 1.8, 0.65, 0.4],
	[45.0, 0.0013, 0.0013, 0.0, 0.0, 16.0, 1.5, 0.60, 0.4],
]
# The hours round noon over which the morning's mist goes over into the
# afternoon's: at midwinter the sun stands low enough at noon for both.
const NOON_HOURS := Vector2(10.0, 14.0)
# How much of the moon's light the mist catches, and how long that takes to go as
# one steps in by a door, and to come back outside.
const MOON_SHARE := 1.5
const MOON_SECS := 1.0
# How brightly a lamp in the open lights the mist, and a room's.
const LAMP_SHARE := 6.0
const ROOM_SHARE := 1.5
# The group the lamps in the open are in, and how far their share may be from
# what it should be before they are all told.
const LAMPS := "mist_lamps"
const LAMP_STEP := 0.1
# It lies in banks this many metres across that drift with the wind (world x/z,
# metres a second). They repeat after BANKS of them, so where they are stays a
# small number, which is all the shader's digits can hold: more of them than the
# zone is wide, and a number that the shader's second noise fits too (its scale
# times this is whole).
const BANK_SIZE := 46.0
const WIND := Vector2(0.45, -0.6)
const BANKS := 100.0
# How often the mist is set by the clock.
const SET_SECS := 0.2
const SHADER := preload("res://assets/materials/mist.gdshader")
# The game's clock (autoloads/time_of_day.gd), found by path so a tool that
# names this class without the autoloads still compiles.
const CLOCK_PATH := ^"/root/TimeOfDay"

# How brightly the lamps in the open light the mist now.
static var lamp_share := LAMP_SHARE

@export var terrain_path := NodePath("../TerrainMesh")
@export var water_path := NodePath("../Water")
@export var environment_path := NodePath("../WorldEnvironment")

var _mist := ShaderMaterial.new()
var _environment: Environment
var _wait := 0.0
# How much of the moon's light the mist takes for the camera where it is, 0 to 1.
var _moonlit := 1.0


# A lamp in the open is made known here by whoever hangs it. (The town's are hung
# in the editor too, where no static of this script exists: ZoneDressing does the
# same by the two constants.)
static func add_lamp(light: Light3D) -> void:
	light.light_volumetric_fog_energy = lamp_share
	light.add_to_group(LAMPS)


func _ready() -> void:
	lamp_share = LAMP_SHARE
	var holder := get_node_or_null(environment_path) as WorldEnvironment
	if holder != null:
		_environment = holder.environment
	shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
	_mist.shader = SHADER
	material = _mist
	var terrain := get_node_or_null(terrain_path) as TerrainMesh
	if terrain != null:
		var corners := terrain.grid_size + 1
		_mist.set_shader_parameter("corners", float(corners))
		_mist.set_shader_parameter("zone_size", terrain.grid_size * terrain.cell_size)
		_mist.set_shader_parameter("bank_size", BANK_SIZE)
		_mist.set_shader_parameter("banks", BANKS)
		_mist.set_shader_parameter("floor_map", ImageTexture.create_from_image(_floors(terrain, get_node_or_null(water_path) as ZoneWater)))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = SET_SECS
		set_by_clock()
	_light_by_moon(delta)


# Sets the mist by the clock now (a tool that has just moved the clock calls it).
func set_by_clock() -> void:
	var clock := get_node_or_null(CLOCK_PATH)
	if clock == null or _environment == null:
		return
	var height := rad_to_deg(asin(clampf(clock.sun_dir.y, -1.0, 1.0)))
	var now := at_height(height, clock.time_of_day * 24.0)
	_environment.volumetric_fog_density = now["haze"]
	_environment.volumetric_fog_anisotropy = now["forward"]
	_environment.volumetric_fog_sky_affect = now["over_sky"]
	_mist.set_shader_parameter("thickness", now["mist"])
	_mist.set_shader_parameter("deep", now["deep"])
	_mist.set_shader_parameter("drift", drift_at(clock.days_total() * clock.DAY_DURATION))
	for sun in get_tree().get_nodes_in_group("sun"):
		(sun as Light3D).light_volumetric_fog_energy = now["sunlight"]
	# Night vision brightens the whole picture once it is made (vision_system.gd):
	# the lamps light the mist by that much less, or their glow burns white.
	var share := LAMP_SHARE / maxf(clock.view_gain, 1.0)
	if absf(share - lamp_share) >= LAMP_STEP:
		lamp_share = share
		for lamp in get_tree().get_nodes_in_group(LAMPS):
			(lamp as Light3D).light_volumetric_fog_energy = share


# Lets the moon light the mist, or not where the camera is in a room.
func _light_by_moon(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var shut_in := camera != null and LampWalls.in_a_room(camera.global_position)
	_moonlit = move_toward(_moonlit, 0.0 if shut_in else 1.0, delta / MOON_SECS)
	for moon in get_tree().get_nodes_in_group("moon"):
		(moon as Light3D).light_volumetric_fog_energy = MOON_SHARE * _moonlit


# How far the banks have drifted by a moment, seconds on the game's clock, in banks.
static func drift_at(seconds: float) -> Vector2:
	return Vector2(fposmod(WIND.x * seconds / BANK_SIZE, BANKS), fposmod(WIND.y * seconds / BANK_SIZE, BANKS))


# The mist with the sun `height` degrees up at an hour of the day.
static func at_height(height: float, hour: float) -> Dictionary:
	var low: Array = HOURS[0]
	var high: Array = HOURS[-1]
	for i in range(1, HOURS.size()):
		if height <= float(HOURS[i][0]):
			low = HOURS[i - 1]
			high = HOURS[i]
			break
	var t := clampf(inverse_lerp(float(low[0]), float(high[0]), height), 0.0, 1.0)
	var past_noon := smoothstep(NOON_HOURS.x, NOON_HOURS.y, hour)
	return {"haze": lerpf(lerpf(low[1], high[1], t), lerpf(low[2], high[2], t), past_noon),
		"mist": lerpf(lerpf(low[3], high[3], t), lerpf(low[4], high[4], t), past_noon),
		"deep": lerpf(low[5], high[5], t), "sunlight": lerpf(low[6], high[6], t), "forward": lerpf(low[7], high[7], t),
		"over_sky": lerpf(low[8], high[8], t)}


# What the mist lies on: the ground's height at every corner of its grid, or the
# water's where that lies over it.
static func _floors(terrain: TerrainMesh, water: ZoneWater) -> Image:
	var row := terrain.grid_size + 1
	var floors := terrain.heights.duplicate()
	if water != null:
		var half := terrain.grid_size * terrain.cell_size * 0.5
		for v in water.corners():
			var x := roundi((v.x + half) / terrain.cell_size)
			var z := roundi((v.z + half) / terrain.cell_size)
			if x >= 0 and x < row and z >= 0 and z < row:
				floors[z * row + x] = maxf(floors[z * row + x], v.y)
	var map := Image.create_from_data(row, row, false, Image.FORMAT_RF, floors.to_byte_array())
	# (Half as fine: every card smooths between the texels of one, and six
	# centimetres at the zone's heights is nothing to a mist.)
	map.convert(Image.FORMAT_RH)
	return map
