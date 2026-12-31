extends Node

# The sky's clock: the sun, the moon, the planet, the stars, the sky's
# colours and the fog all follow `time_of_day` (and the day number under it,
# `days_total`). It places the bodies (data/sky_catalogue.gd has the orbits
# and the named stars), blends the painter's colours by the sun's height
# (data/sky_palette.gd) and hands the sky shader (assets/materials/sky.gdshader)
# its uniforms. Online the SERVER owns the hour (world/clock.rs in the server
# repo). It sends the hour as we enter the world and about once a minute
# after; this clock keeps running at the same rate in between and uses each
# send only to stay in step, so every player sees the same sky. Until the
# first send arrives (the login screen and the lobby) it is a free-running
# local clock starting at START_HOUR.

signal hour_changed(hour: int)

# One full day = DAY_DURATION real seconds (20 minutes). LOCKSTEP with the
# server's DAY_LENGTH_SECS in world/clock.rs: this clock runs at this rate
# between the server's sends, so if the two disagree the sky has to correct
# itself every minute.
const DAY_DURATION := 1200.0
const START_HOUR   := 8.0    # the local clock's start, before any server hour

# Following the server. An error up to SNAP_THRESHOLD is absorbed by running
# the clock fast or slow, so the sun never visibly steps; anything larger (the
# first send after login, a Test Panel slider drag) is a straight jump.
const SNAP_THRESHOLD := 1.0 / 24.0   # one game hour, as a fraction of a day
const CATCH_UP_RATE  := 3.0          # extra speed while behind: up to 4x
const SLOW_DOWN_RATE := 0.75         # speed shed while ahead: down to 0.25x, never backwards

var time_of_day: float = START_HOUR / 24.0  # normalized 0..1
# Holds the sky still. A dev tool (the Test Panel's Pause box): while set, the
# clock neither advances nor follows the server, and the Test Panel's slider
# sets the hour by writing `time_of_day` directly.
var paused: bool = false

# Signed fraction of a day still to absorb to match the server; positive
# means this clock is behind.
var _sync_error: float = 0.0

# The server's own time as it last let us in (seconds since 1970), and this
# machine's running time then; 0 until it has (`server_time_is`).
var _server_unix: float = 0.0
var _server_unix_ticks: int = 0

var _sun: DirectionalLight3D = null
var _moon: DirectionalLight3D = null
var _sky_material: ShaderMaterial = null
var _environment: Environment = null
var _last_hour: int = -1

# The sky's uniforms are pushed at most SKY_PUSH_HZ times a second. Every
# push makes Godot re-make the ambient light it takes from the sky, so doing
# it every frame would cost that every frame; at a 20-minute day the sun
# moves 0.03 degrees between pushes, which nobody can see.
const SKY_PUSH_HZ := 10.0
var _sky_push_left: float = 0.0

# Tools only: a whole day number to show instead of the one the clock gives
# (the moon's phase and the stars' season), and how far toward the
# Architects' sky the stars stand (0 to 1, "the sky is wrong"). Online the
# server will own both when they matter to play (the design doc).
var day_override: float = -1.0
var wrongness: float = 0.0
# How cloudy the sky is: 0.5 the day's own sky, 0 clear, 1 overcast. The
# weather's to set (docs/design/weather.md).
var cloud_cover: float = 0.5
# How thick a cloud must be to show, by the sun's height: the painter's dawns
# and dusks are full of torn cloud, her noons open and her nights clear.
const CLOUD_CUT := [[-18.0, 1.0], [-11.0, 0.60], [-5.0, 0.29], [-1.0, 0.21], [3.0, 0.16], [8.0, 0.44], [18.0, 0.49], [45.0, 0.79]]
# How far a day's sky is from the painted one, either way.
const CLOUD_DAY_SWING := 0.16
# How far the clouds overhead drift in a day, in tiles of their picture, and
# the banks round the horizon, in turns. Whole numbers over CLOUD_WRAP_DAYS, so
# the wrap below moves nothing.
const CLOUD_DRIFT := Vector2(0.40, 0.15)
const BANKS_DRIFT := 0.12
const CLOUD_WRAP_DAYS := 1000.0
# The night's light, as a share of the painter's: she painted a night anyone
# could walk by, and the races' night vision (vision_system.gd) needs a dark to
# see through.
const NIGHT_AMBIENT := 0.36
# And of her days: her haze and her shade were painted for a wide view, and
# close by they would wash the rocks out.
const DAY_AMBIENT := 0.84
const DAY_FOG := 0.72
# Where light is thrown back by what it falls on (the High graphics quality,
# scripts/zone/zone_light.gd) the engine asks the sky what fills a shadow, past
# everything that stands between. Asked for all of it that way, a back alley was
# black at eight in the morning. So it is asked for this share, by day and by
# night, and ZoneLight lays the rest evenly on everything, as the other levels do
# with the whole of it.
const ASKED_BY_DAY := 0.5
const ASKED_BY_NIGHT := 0.1
# What fills a shadow is half the painter's shade colour and half her sky, and a
# floor takes other parts of the sky than a wall: these shares of its middle and of
# its haze (measured from the engine's own; within 6% at any hour).
const SKY_ON_FLOORS := Vector2(0.65, 0.28)
const SKY_ON_WALLS := Vector2(0.46, 0.60)
var light_bounces := false:
	set(on):
		light_bounces = on
		_sky_push_left = 0.0
# What fills a shadow on a floor and on a wall now, linear (while `light_bounces`).
var fill_on_floors := Color.BLACK
var fill_on_walls := Color.BLACK
# What the night vision multiplies the whole picture by after the tonemap
# (vision_system.gd sets it): the sky is painted that much darker.
var view_gain: float = 1.0

# The Ashen Marches' night sky (the design doc, section 3d). How much of it
# this zone has, 0 to 1: 0 everywhere but the Marches, which are not built, so
# only tools/shoot_zone.gd sets it today. A zone will set both as it loads.
var marches_sky: float = 0.0
var marches_focus := Vector3(0.0, 0.87, 0.5)  # toward the sky over the Convergence Point
# Which sky it is (the design doc, section 3d): the season's, or for the render
# tools one of 0 the battle lines (the spare), 1 the marching stars, 2 the ash
# eye. And what each does to the whole sky's zenith, horizon and haze and to
# the moonlight.
const MARCHES_BY_SEASON := -1
var marches_design: int = MARCHES_BY_SEASON
# The nights with at least this much of Ashmonth's ash in the air are the ash
# eye's; every other night is the marching stars'.
const MARCHES_ASH_EYE_FROM := 0.5
const MARCHES_TINTS := [
	[Color(0.040, 0.050, 0.022), Color(0.125, 0.135, 0.050), Color(0.72, 0.80, 0.42)],
	[Color(0.050, 0.014, 0.022), Color(0.150, 0.045, 0.045), Color(0.85, 0.55, 0.50)],
	[Color(0.040, 0.018, 0.044), Color(0.130, 0.075, 0.095), Color(0.80, 0.62, 0.66)],
]
# The hours the calendar gives the Marches' night patrols (world_calendar.md:
# out at 19, back at 5), and how long the sky takes to turn inside them.
const MARCHES_FROM_HOUR := 19.0
const MARCHES_TO_HOUR := 5.0
const MARCHES_TURN_HOURS := 1.5
# Its strength out of Ashmonth; the Convergence Tide, when the ash is thickest,
# brings it to full.
const MARCHES_ORDINARY := 0.8

# The painter's pictures, by the sky shader's names for them.
const SKY_PICTURES := {
	"clouds_banks": preload("res://assets/textures/sky/clouds_banks.png"),
	"clouds_overhead": preload("res://assets/textures/sky/clouds_overhead.png"),
	"moon_face": preload("res://assets/textures/sky/moon.png"),
	"galaxy": preload("res://assets/textures/sky/galaxy.png"),
}

# Directions toward each body, world space, from the last `_place_bodies`.
var sun_dir := Vector3.UP
var moon_dir := Vector3.DOWN
var wanderer_dir := Vector3.DOWN
# How much of the moon's face is lit, 0 new to 1 full.
var moon_lit_fraction: float = 0.0
# Eclipses, from the orbits (scripts/sky_ephemeris.gd): the share of the sun
# behind the moon, and of the moon inside the world's dark and half shadow.
var sun_cover: float = 0.0
var moon_umbra: float = 0.0
var moon_penumbra: float = 0.0
# The Wanderer's brightness (a share of its brightest), the Architect
# Alignment (0 to 1) and Ashmonth's ash in the air (0 to 1), from the clock.
var wanderer_brightness: float = 1.0
var alignment: float = 0.0
var ash: float = 0.0
var _star_basis := Basis.IDENTITY

func _ready() -> void:
	call_deferred("_find_world_nodes")
	ZoneLoader.zone_ready.connect(_find_world_nodes)
	Net.world_time_of_day.connect(_on_server_hour)

func _find_world_nodes() -> void:
	_sun = null
	_moon = null
	_sky_material = null
	_environment = null
	_sun = get_tree().get_first_node_in_group("sun")
	var env_node: WorldEnvironment = get_tree().get_first_node_in_group("world_environment")
	if env_node:
		_environment = env_node.environment
		if _environment and _environment.sky:
			_sky_material = _environment.sky.sky_material as ShaderMaterial
	_setup_moon()
	_push_catalogue()
	_sky_push_left = 0.0

func _setup_moon() -> void:
	_moon = get_tree().get_first_node_in_group("moon")
	if _moon != null:
		return
	# No scene yet (a headless run, or the instant between two scenes): the
	# next zone_ready comes back through here.
	var scene := get_tree().current_scene
	if scene == null:
		return
	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.add_to_group("moon")
	_moon.light_color = Color(0.65, 0.72, 1.0)
	_moon.light_energy = 0.0
	_moon.shadow_enabled = false
	scene.add_child(_moon)

# The named stars go to the shader once per scene; they never change.
func _push_catalogue() -> void:
	if _sky_material == null:
		return
	var dirs: Array[Vector4] = []
	var cols: Array[Color] = []
	for star in SkyCatalogue.STARS:
		var d := SkyCatalogue.local_dir(star[2], star[3])
		dirs.append(Vector4(d.x, d.y, d.z, star[4]))
		cols.append(star[5])
	while dirs.size() < 32:
		dirs.append(Vector4.ZERO)
		cols.append(Color.BLACK)
	_sky_material.set_shader_parameter("named_stars", dirs)
	_sky_material.set_shader_parameter("named_star_colors", cols)
	_sky_material.set_shader_parameter("band_axis", SkyCatalogue.BAND_POLE.normalized())
	for picture: String in SKY_PICTURES:
		_sky_material.set_shader_parameter(picture, SKY_PICTURES[picture])
	_sky_material.set_shader_parameter("sun_size_deg", SkyCatalogue.SUN_RADIUS_DEG)
	_sky_material.set_shader_parameter("moon_size_deg", SkyCatalogue.MOON_RADIUS_DEG)
	_sky_material.set_shader_parameter("umbra_size_deg", SkyCatalogue.UMBRA_RADIUS_DEG)
	_sky_material.set_shader_parameter("penumbra_size_deg", SkyEphemeris.penumbra_radius_deg())

func _process(delta: float) -> void:
	# A paused clock still paints, so the Test Panel's slider moves the sky
	# while Pause holds it there (the only way to keep a hand-set hour online,
	# where an unpaused clock rejoins the server at the next send).
	if not paused:
		time_of_day = fmod(time_of_day + _step_for(delta), 1.0)
	_sky_push_left -= delta
	_apply(_sky_push_left <= 0.0)
	if _sky_push_left <= 0.0:
		_sky_push_left = 1.0 / SKY_PUSH_HZ
	_emit_hour_if_changed()

# How far the clock moves this frame: real time at the day's rate, plus or
# minus whatever part of the outstanding server correction fits.
func _step_for(delta: float) -> float:
	var step := delta / DAY_DURATION
	if _sync_error > 0.0:
		var extra := minf(_sync_error, step * CATCH_UP_RATE)
		_sync_error -= extra
		return step + extra
	if _sync_error < 0.0:
		var held := minf(-_sync_error, step * SLOW_DOWN_RATE)
		_sync_error += held
		return step - held
	return step

# The server's hour arrived. A small difference becomes a correction that
# `_step_for` works off over the next few seconds; a large one is a jump.
func _on_server_hour(hour: float) -> void:
	if not is_finite(hour):
		return
	if paused:
		_sync_error = 0.0
		return
	var target := fposmod(hour / 24.0, 1.0)
	# Shortest way round the clock, in [-0.5, 0.5): 23:50 to 00:10 is +20
	# minutes, not -23 hours 40.
	var error := fposmod(target - time_of_day + 0.5, 1.0) - 0.5
	if absf(error) > SNAP_THRESHOLD:
		time_of_day = target
		_sync_error = 0.0
		_apply()
		_emit_hour_if_changed()
	else:
		_sync_error = error

func _emit_hour_if_changed() -> void:
	var hour := int(time_of_day * 24.0)
	if hour != _last_hour:
		_last_hour = hour
		hour_changed.emit(hour)

func get_hour() -> int:
	return int(time_of_day * 24.0)

func get_time_string() -> String:
	var h := get_hour()
	var m := int(fmod(time_of_day * 24.0, 1.0) * 60.0)
	return "%02d:%02d" % [h, m]

# Paints the world from the clock: the bodies' directions every call (the
# lights move smoothly), the sky's uniforms only when `push_sky` is set.
func _apply(push_sky: bool = true) -> void:
	_place_bodies()
	var elev := rad_to_deg(asin(clampf(sun_dir.y, -1.0, 1.0)))
	var marches := marches_now()
	var design := marches_design_now()
	var row := _marches_row(_eclipse_row(_ash_row(_overcast_row(_sky_row(elev)), elev)), marches)
	var stars: float = row["star_visibility"]

	if _sun != null:
		_orient(_sun, sun_dir)
		# The sun lights nothing once it is under the horizon: the palette's
		# sunlight is gone 5 degrees below it (an hour-keyed fade let it light
		# the hills from below). The light that still gets past the moon falls
		# with the uncovered area: a real eclipse hardly dims the day until the
		# last sliver.
		_sun.light_energy = float(row["sunlight_energy"]) * smoothstep(-6.0, 0.0, elev) * (1.0 - sun_cover)
		_sun.light_color = row["sunlight"]

	var moon_elev := rad_to_deg(asin(clampf(moon_dir.y, -1.0, 1.0)))
	# A moon in the world's shadow throws little light: the half shadow takes
	# some, the dark shadow nearly all (what it keeps is the red light bent
	# round the world's edge).
	var moon_light := moon_lit_fraction * smoothstep(-1.0, 8.0, moon_elev) * _moon_shadow_left()
	if _moon != null:
		_orient(_moon, moon_dir)
		_moon.light_energy = float(SkyPalette.MOONLIGHT["energy"]) * moon_light * stars
		_moon.light_color = (SkyPalette.MOONLIGHT["colour"] as Color).lerp(Color(0.85, 0.42, 0.30), moon_umbra) \
				.lerp(MARCHES_TINTS[design][2], marches * 0.7)

	# The haze takes the sky's own haze colour, so the far hills and the sky
	# behind them always meet in one colour, and the shade takes the palette's
	# ambient (half of what fills a shadow is the sky itself, the scene's
	# ambient_light_sky_contribution, and half this).
	if _environment != null:
		_environment.fog_light_color = row["fog"]
		_environment.fog_light_energy = lerpf(DAY_FOG, NIGHT_AMBIENT, stars)
		var strong := float(row["ambient_energy"]) * lerpf(DAY_AMBIENT, NIGHT_AMBIENT, stars)
		_environment.ambient_light_color = row["ambient"]
		_environment.ambient_light_energy = strong * asked_share()
		if light_bounces:
			_fill_by_face(row, strong)

	if _sky_material == null or not push_sky:
		return
	var m := _sky_material
	# (The two together: the shader undoes the one for all but the bounced light.)
	_environment.background_energy_multiplier = asked_share()
	m.set_shader_parameter("background_energy", asked_share())
	for part: String in ["zenith", "mid", "horizon", "horizon_sunward", "fog", "cloud_lit", "cloud_shade", "cloud_edge"]:
		m.set_shader_parameter(part + "_color", _painted(row[part]))
	m.set_shader_parameter("glow_color", _painted(row["sun_glow"]))
	m.set_shader_parameter("sun_color", _painted(row["sun_disc"]))
	m.set_shader_parameter("glow_strength", row["glow_strength"])
	m.set_shader_parameter("star_visibility", stars)
	m.set_shader_parameter("view_gain", view_gain)
	m.set_shader_parameter("sun_dir", sun_dir)
	m.set_shader_parameter("sun_height_deg", elev)
	m.set_shader_parameter("moon_dir", moon_dir)
	m.set_shader_parameter("moon_brightness", moon_light)
	m.set_shader_parameter("eclipse_totality", smoothstep(0.9, 1.0, sun_cover))
	m.set_shader_parameter("eclipse_dark", _eclipse_dark())
	m.set_shader_parameter("wanderer_dir", wanderer_dir)
	m.set_shader_parameter("wanderer_brightness", 1.8 * wanderer_brightness * (1.0 + 0.8 * alignment))
	m.set_shader_parameter("alignment", alignment)
	m.set_shader_parameter("ash", ash)
	m.set_shader_parameter("marches", marches)
	m.set_shader_parameter("marches_focus", marches_focus)
	m.set_shader_parameter("marches_design", design)
	m.set_shader_parameter("star_basis", _star_basis.transposed())
	var wrong := Basis(SkyCatalogue.ecliptic_pole(), deg_to_rad(-SkyCatalogue.ARCHITECT_PRECESSION_DEG))
	m.set_shader_parameter("wrong_basis", wrong * _star_basis.transposed())
	m.set_shader_parameter("wrongness", wrongness)
	# The clouds drift on the clock, so everyone's drift the same way. The day
	# number is about a million and a half on the real clock, far past what
	# the shader's 32-bit floats hold exactly (the clouds turned to hard-edged
	# blocks), so the drift wraps every CLOUD_WRAP_DAYS game days.
	var drift := fposmod(days_total(), CLOUD_WRAP_DAYS)
	m.set_shader_parameter("cloud_cut", cloud_cut_now(elev))
	m.set_shader_parameter("cloud_offset", (CLOUD_DRIFT * drift).posmod(1.0))
	m.set_shader_parameter("banks_turn", fposmod(BANKS_DRIFT * drift, 1.0))
	m.set_shader_parameter("marches_time", drift * 24.0)

# The share of what fills a shadow that the engine is asked for now (ASKED_BY_DAY):
# all of it wherever light is not thrown back.
func asked_share() -> float:
	return lerpf(ASKED_BY_DAY, ASKED_BY_NIGHT, night_factor()) if light_bounces else 1.0

# Works out what fills a shadow on a floor and on a wall, from the colours the sky is
# painted in and how strong the shade colour is.
func _fill_by_face(row: Dictionary, strong: float) -> void:
	var shade := (row["ambient"] as Color).srgb_to_linear() * strong
	var middle := _sky_light(row["mid"])
	var haze := _sky_light(row["fog"])
	fill_on_floors = (shade + middle * SKY_ON_FLOORS.x + haze * SKY_ON_FLOORS.y) * 0.5
	fill_on_walls = (shade + middle * SKY_ON_WALLS.x + haze * SKY_ON_WALLS.y) * 0.5

# A colour of the sky as the light the world takes from it (the sum is
# sky_gradient.gdshaderinc's).
static func _sky_light(c: Color) -> Color:
	return Color(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))

# A colour as the sky shader takes it: the painter's own numbers, not turned
# into light on the way.
static func _painted(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

# How thick a cloud must be to show with the sun this high: the painter's sky,
# a little more or less cloud from one day to the next (the same for everyone,
# from the day number), and the weather's cover.
func cloud_cut_now(elev: float) -> float:
	var cut: float = CLOUD_CUT[-1][1]
	for i in range(1, CLOUD_CUT.size()):
		if elev <= CLOUD_CUT[i][0]:
			cut = lerpf(CLOUD_CUT[i - 1][1], CLOUD_CUT[i][1], clampf(inverse_lerp(CLOUD_CUT[i - 1][0], CLOUD_CUT[i][0], elev), 0.0, 1.0))
			break
	var days := fposmod(days_total(), CLOUD_WRAP_DAYS)
	var today := sin(days * 2.3) * 0.6 + sin(days * 0.71 + 1.3) * 0.4
	cut += today * CLOUD_DAY_SWING * smoothstep(-18.0, -8.0, elev)
	if cloud_cover < 0.5:
		return lerpf(1.0, cut, cloud_cover * 2.0)
	return lerpf(cut, 0.0, cloud_cover * 2.0 - 1.0)

# Days since the clock's epoch, with the time of day as the fraction. The
# server sends only the hour, but its hour comes from the wall clock
# (world/clock.rs), so the whole day number is the one that puts the wall clock
# nearest the server's hour: right for any clock within ten real minutes of it.
func days_total() -> float:
	if day_override >= 0.0:
		return floorf(day_override) + time_of_day
	var by_wall := _wall_clock() / DAY_DURATION
	return roundf(by_wall - time_of_day) + time_of_day

# The server's own time (seconds since 1970), told as it lets us into the world
# (login.gd). From then on the season is counted from it and from how long this
# machine has run since, and not from this machine's date: that is its owner's to
# set, and midsummer's evenings are light three hours longer than midwinter's.
func server_time_is(unix: float) -> void:
	if not is_finite(unix) or unix <= 0.0:
		return
	_server_unix = unix
	_server_unix_ticks = Time.get_ticks_msec()

# Seconds since 1970: the server's, or this machine's where no server has told us (the
# login screen, a tool, the old launcher's way in by Net's command line).
func _wall_clock() -> float:
	if _server_unix <= 0.0:
		return Time.get_unix_time_from_system()
	return _server_unix + (Time.get_ticks_msec() - _server_unix_ticks) / 1000.0

# Where the sun, the moon, the planet and the stars stand now, and how far an
# eclipse has gone (scripts/sky_ephemeris.gd does the sums).
func _place_bodies() -> void:
	var sky := SkyEphemeris.at(days_total())
	_star_basis = sky.star_basis
	sun_dir = sky.sun_dir
	moon_dir = sky.moon_dir
	wanderer_dir = sky.wanderer_dir
	moon_lit_fraction = sky.moon_lit_fraction
	sun_cover = sky.sun_cover
	moon_umbra = sky.moon_umbra
	moon_penumbra = sky.moon_penumbra
	wanderer_brightness = sky.wanderer_brightness
	alignment = sky.alignment
	ash = sky.ash

# The share of the moon's light left by the world's shadow.
func _moon_shadow_left() -> float:
	return (1.0 - 0.35 * moon_penumbra) * (1.0 - 0.85 * moon_umbra)

# The palette's row under a sky the weather has clouded over: by day the grey
# the painter gave it, and little of the sun.
func _overcast_row(row: Dictionary) -> Dictionary:
	var grey := smoothstep(0.75, 1.0, cloud_cover) * (1.0 - float(row["star_visibility"]))
	if grey <= 0.001:
		return row
	var out := row.duplicate()
	for part: String in SkyPalette.OVERCAST:
		out[part] = (row[part] as Color).lerp(SkyPalette.OVERCAST[part], grey)
	out["horizon_sunward"] = (row["horizon_sunward"] as Color).lerp(out["horizon"], grey)
	out["glow_strength"] = float(row["glow_strength"]) * (1.0 - 0.8 * grey)
	out["sunlight_energy"] = float(row["sunlight_energy"]) * lerpf(1.0, SkyPalette.OVERCAST_SUNLIGHT, grey)
	return out

# A sky row under Ashmonth's ash: by day a dull ochre sky and a redder sun,
# at sunset deeper reds; at night the haze is dark, so the ash shows only in
# the moon's colour and the stars it hides.
func _ash_row(row: Dictionary, elev: float) -> Dictionary:
	if ash <= 0.001:
		return row
	var out := row.duplicate()
	var lit := smoothstep(-10.0, 2.0, elev)       # 0 at night: the haze is not lit
	var low := 1.0 - smoothstep(2.0, 18.0, elev)  # the sun near the horizon
	var a := ash * lit
	var haze := Color(0.84, 0.66, 0.42).lerp(Color(0.78, 0.32, 0.18), low)
	out["zenith"] = (row["zenith"] as Color).lerp(Color(0.52, 0.47, 0.38), a * 0.55)
	out["mid"] = (row["mid"] as Color).lerp(Color(0.52, 0.47, 0.38).lerp(haze, 0.5), a * 0.60)
	for part: String in ["horizon", "horizon_sunward", "fog"]:
		out[part] = (row[part] as Color).lerp(haze, a * 0.65)
	for part: String in ["cloud_lit", "cloud_shade", "cloud_edge"]:
		out[part] = (row[part] as Color).lerp((row[part] as Color) * Color(1.0, 0.80, 0.58), a * 0.8)
	out["sun_glow"] = (row["sun_glow"] as Color).lerp(Color(1.0, 0.78, 0.46).lerp(Color(1.0, 0.34, 0.14), low), a * 0.7)
	out["glow_strength"] = float(row["glow_strength"]) * (1.0 + 0.4 * a)
	out["sunlight"] = (row["sunlight"] as Color).lerp(Color(1.0, 0.62, 0.38), ash * 0.6)
	out["star_visibility"] = float(row["star_visibility"]) * (1.0 - 0.45 * ash)
	return out

# How much of the Marches' night sky shows now: none by day, up from 19:00,
# gone by 05:00, and strongest in Ashmonth.
func marches_now() -> float:
	if marches_sky <= 0.0:
		return 0.0
	var hour := time_of_day * 24.0
	var night := 0.0
	if hour >= MARCHES_FROM_HOUR:
		night = smoothstep(MARCHES_FROM_HOUR, MARCHES_FROM_HOUR + MARCHES_TURN_HOURS, hour)
	elif hour <= MARCHES_TO_HOUR:
		night = smoothstep(MARCHES_TO_HOUR, MARCHES_TO_HOUR - MARCHES_TURN_HOURS, hour)
	return marches_sky * night * lerpf(MARCHES_ORDINARY, 1.0, ash)

# Which Marches' sky tonight is. Read from the ash at the noon before, so it
# can only change by day, while none of it shows.
func marches_design_now() -> int:
	if marches_design != MARCHES_BY_SEASON:
		return marches_design
	var noon := floorf(days_total() - 0.5) + 0.5
	return 2 if SkyEphemeris.ash_at(noon) >= MARCHES_ASH_EYE_FROM else 1

# A sky row under the Marches' night: the whole sky goes the design's colour,
# and the haze with it, so the ground and the far hills take it too.
func _marches_row(row: Dictionary, strength: float) -> Dictionary:
	if strength <= 0.001:
		return row
	var tint: Array = MARCHES_TINTS[marches_design_now()]
	var out := row.duplicate()
	out["zenith"] = (row["zenith"] as Color).lerp(tint[0], strength * 0.8)
	out["mid"] = (row["mid"] as Color).lerp((tint[0] as Color).lerp(tint[1], 0.5), strength * 0.8)
	for part: String in ["horizon", "horizon_sunward", "fog"]:
		out[part] = (row[part] as Color).lerp(tint[1], strength * 0.8)
	return out

# How far a sun eclipse has darkened the day: nothing until the sun is
# nearly covered, then quickly to full.
func _eclipse_dark() -> float:
	return smoothstep(0.82, 1.0, sun_cover)

# A sky row darkened by a sun eclipse. Nothing shows until the sun is nearly
# covered; then the sky falls to a deep blue with stars, and the horizon keeps
# a band of sunset colour all round (the light from beyond the moon's shadow).
func _eclipse_row(row: Dictionary) -> Dictionary:
	var dark := _eclipse_dark()
	if dark <= 0.0:
		return row
	var night: Dictionary = SkyPalette.ROWS[1]
	var out := row.duplicate()
	out["zenith"] = (row["zenith"] as Color).lerp(Color(0.05, 0.07, 0.17), dark)
	out["mid"] = (row["mid"] as Color).lerp(Color(0.13, 0.13, 0.24), dark)
	for part: String in ["horizon", "horizon_sunward", "fog"]:
		out[part] = (row[part] as Color).lerp(Color(0.46, 0.33, 0.32), dark * 0.85)
	for part: String in ["cloud_lit", "cloud_shade", "cloud_edge", "ambient"]:
		out[part] = (row[part] as Color).lerp(night[part], dark * 0.9)
	out["ambient_energy"] = lerpf(row["ambient_energy"], night["ambient_energy"], dark)
	out["glow_strength"] = lerpf(row["glow_strength"], 0.0, dark)
	# Only the brightest stars and the planet come out: the sky is still lit
	# from beyond the moon's shadow.
	out["star_visibility"] = maxf(row["star_visibility"], dark * 0.4)
	return out

# Points a directional light so it shines from `toward` (a body's direction).
func _orient(light: DirectionalLight3D, toward: Vector3) -> void:
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.BACK
	light.global_transform.basis = Basis.looking_at(-toward, up)

# The painter's palette blended at `elev` degrees of the sun's height.
func _sky_row(elev: float) -> Dictionary:
	var rows := SkyPalette.ROWS
	if elev <= float(rows[0]["height"]):
		return rows[0]
	for i in range(1, rows.size()):
		if elev <= float(rows[i]["height"]):
			var a: Dictionary = rows[i - 1]
			var b: Dictionary = rows[i]
			var t := inverse_lerp(float(a["height"]), float(b["height"]), elev)
			var out := {}
			for part: String in a:
				out[part] = (a[part] as Color).lerp(b[part], t) if a[part] is Color else lerpf(a[part], b[part], t)
			return out
	return rows[-1]

# How far into the night it is: 0 by day, 1 in the full dark, between through dusk
# and dawn. By the clock as it stands now, whether the sky has been painted yet or
# not. The street lamps and lit windows, the boats' lanterns, the night vision, the
# moon on the HUD's clock and the water seen from below all go by it.
func night_factor() -> float:
	return night_at(days_total())

# The same at any moment (`days_total`'s count). It goes by the sun's height and not
# by the hour, since the sun sets nearly three hours later at midsummer than at
# midwinter; and as the painter has it, by how many of her stars are out, which is
# what the haze and the shade darken by too: so night vision makes up for just what
# the dark takes. (In Ashmonth the ash hides some of the stars and the shade darkens by
# those that are left: its nights are up to 1.6 times as light, for everybody.) The
# server's night, when its night animals are out, is by the hour, 21:00 to 05:00 all
# year: `is_night` in its world/clock.rs.
static func night_at(days: float) -> float:
	var height := SkyEphemeris.sun_height_deg(days)
	var rows := SkyPalette.ROWS
	for i in range(1, rows.size()):
		var low: Dictionary = rows[i - 1]
		var high: Dictionary = rows[i]
		if height <= float(high["height"]):
			return lerpf(low["star_visibility"], high["star_visibility"],
				clampf(inverse_lerp(low["height"], high["height"], height), 0.0, 1.0))
	return 0.0
