extends Node

# The sky's clock: the sun, the moon, the planet, the stars, the sky's
# colours and the fog all follow `time_of_day` (and the day number under it,
# `days_total`). It places the bodies (data/sky_catalogue.gd has the orbits
# and the named stars) and hands the sky shader (assets/materials/sky.gdshader)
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

# Night: the sky is fully dark from NIGHT_START_HOUR through midnight to
# NIGHT_END_HOUR, and fades over TWILIGHT_HOURS either side. LOCKSTEP with the
# server's `NIGHT_START_HOUR` / `NIGHT_END_HOUR` (`world/clock.rs`): the night
# animals of its roam table are out exactly while it looks like night here.
const NIGHT_START_HOUR := 21.0
const NIGHT_END_HOUR   := 5.0
const TWILIGHT_HOURS   := 2.0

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
# How cloudy the sky is, 0 clear to 1 overcast: the weather's to set.
var cloud_cover: float = 0.45
const CLOUD_WRAP_DAYS := 1000.0

# The Ashen Marches' night sky (the design doc, section 3d). How much of it
# this zone has, 0 to 1: 0 everywhere but the Marches, which are not built, so
# only tools/shoot_zone.gd sets it today. A zone will set both as it loads.
var marches_sky: float = 0.0
var marches_focus := Vector3(0.0, 0.87, 0.5)  # toward the sky over the Convergence Point
# Which sky it is (the design doc, section 3d): the season's, or for the render
# tools one of 0 the battle lines (the spare), 1 the marching stars, 2 the ash
# eye. And what each does to the whole sky's zenith, horizon and ground and to
# the moonlight.
const MARCHES_BY_SEASON := -1
var marches_design: int = MARCHES_BY_SEASON
# The nights with at least this much of Ashmonth's ash in the air are the ash
# eye's; every other night is the marching stars'.
const MARCHES_ASH_EYE_FROM := 0.5
const MARCHES_TINTS := [
	[Color(0.040, 0.050, 0.022), Color(0.125, 0.135, 0.050), Color(0.028, 0.030, 0.016), Color(0.72, 0.80, 0.42)],
	[Color(0.050, 0.014, 0.022), Color(0.150, 0.045, 0.045), Color(0.030, 0.014, 0.014), Color(0.85, 0.55, 0.50)],
	[Color(0.040, 0.018, 0.044), Color(0.130, 0.075, 0.095), Color(0.028, 0.018, 0.026), Color(0.80, 0.62, 0.66)],
]
# The hours the calendar gives the Marches' night patrols (world_calendar.md:
# out at 19, back at 5), and how long the sky takes to turn inside them.
const MARCHES_FROM_HOUR := 19.0
const MARCHES_TO_HOUR := 5.0
const MARCHES_TURN_HOURS := 1.5
# Its strength out of Ashmonth; the Convergence Tide, when the ash is thickest,
# brings it to full.
const MARCHES_ORDINARY := 0.8

# The colour of the sky by the sun's height in degrees, as WoW's light tables
# key theirs by time: [elevation, zenith, horizon, ground, glow, glow strength,
# sky energy, sun colour, star visibility]. Between two rows it blends.
const SKY_TABLE := [
	[-18.0, Color(0.010, 0.014, 0.034), Color(0.026, 0.034, 0.070), Color(0.012, 0.012, 0.018), Color(0.20, 0.22, 0.40), 0.00, 1.00, Color(0.30, 0.30, 0.45), 1.00],
	[-9.0,  Color(0.035, 0.045, 0.120), Color(0.140, 0.120, 0.220), Color(0.030, 0.028, 0.040), Color(0.55, 0.32, 0.40), 0.35, 1.00, Color(0.70, 0.40, 0.35), 0.75],
	[-3.0,  Color(0.120, 0.160, 0.340), Color(0.720, 0.420, 0.320), Color(0.110, 0.090, 0.090), Color(1.00, 0.45, 0.25), 0.90, 1.00, Color(1.00, 0.50, 0.28), 0.15],
	[3.0,   Color(0.170, 0.280, 0.600), Color(0.980, 0.740, 0.420), Color(0.300, 0.250, 0.200), Color(1.00, 0.58, 0.30), 0.85, 1.00, Color(1.00, 0.70, 0.45), 0.00],
	[14.0,  Color(0.220, 0.390, 0.760), Color(0.800, 0.800, 0.760), Color(0.400, 0.360, 0.300), Color(1.00, 0.82, 0.60), 0.45, 1.00, Color(1.00, 0.90, 0.78), 0.00],
	[45.0,  Color(0.220, 0.420, 0.800), Color(0.690, 0.790, 0.880), Color(0.420, 0.380, 0.320), Color(1.00, 0.92, 0.80), 0.30, 1.00, Color(1.00, 0.97, 0.92), 0.00],
]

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
	var row := _marches_row(_eclipse_row(_ash_row(_sky_row(elev), elev)), marches)
	# The light that still gets past the moon. A real eclipse hardly dims the
	# day until the last sliver: the light falls with the uncovered area.
	var sun_left := 1.0 - sun_cover

	if _sun != null:
		_orient(_sun, sun_dir)
		# The sun lights nothing once it is under the horizon: it fades out as
		# it sets (an hour-keyed fade let it light the hills from below).
		_sun.light_energy = 1.2 * smoothstep(-2.0, 6.0, elev) * sun_left
		_sun.light_color = row[7]

	var moon_elev := rad_to_deg(asin(clampf(moon_dir.y, -1.0, 1.0)))
	# A moon in the world's shadow throws little light: the half shadow takes
	# some, the dark shadow nearly all (what it keeps is the red light bent
	# round the world's edge).
	var moon_light := moon_lit_fraction * smoothstep(-1.0, 8.0, moon_elev) * _moon_shadow_left()
	if _moon != null:
		_orient(_moon, moon_dir)
		_moon.light_energy = 0.22 * moon_light * row[8]
		_moon.light_color = Color(0.65, 0.72, 1.0).lerp(Color(0.85, 0.42, 0.30), moon_umbra) \
				.lerp(MARCHES_TINTS[design][3], marches * 0.7)

	# The haze takes the sky's horizon colour, so the far hills and the sky
	# behind them always meet in one colour.
	if _environment != null:
		_environment.fog_light_color = row[2]

	if _sky_material == null or not push_sky:
		return
	var m := _sky_material
	m.set_shader_parameter("zenith_color", row[1])
	m.set_shader_parameter("horizon_color", row[2])
	m.set_shader_parameter("ground_color", row[3])
	m.set_shader_parameter("glow_color", row[4])
	m.set_shader_parameter("glow_strength", row[5])
	m.set_shader_parameter("sky_energy", row[6])
	m.set_shader_parameter("sun_color", row[7])
	m.set_shader_parameter("star_visibility", row[8])
	m.set_shader_parameter("sun_dir", sun_dir)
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
	m.set_shader_parameter("cloud_cover", cloud_cover)
	# The clouds drift on the clock, so everyone's drift the same way. The day
	# number is about a million and a half on the real clock, far past what
	# the shader's 32-bit floats hold exactly (the clouds turned to hard-edged
	# blocks), so the drift wraps every CLOUD_WRAP_DAYS game days: the cloud
	# pattern jumps once then, about every two real weeks.
	var drift := fposmod(days_total(), CLOUD_WRAP_DAYS)
	m.set_shader_parameter("cloud_offset", Vector2(drift * 6.0, drift * 2.5))
	m.set_shader_parameter("marches_time", drift * 24.0)

# Days since the clock's epoch, with the time of day as the fraction. The
# server sends only the hour, but its hour comes from the wall clock
# (world/clock.rs), so the whole day number is the one that puts this
# machine's own wall clock nearest the server's hour: right for any clock
# within ten real minutes of the server's.
func days_total() -> float:
	if day_override >= 0.0:
		return floorf(day_override) + time_of_day
	var by_wall := Time.get_unix_time_from_system() / DAY_DURATION
	return roundf(by_wall - time_of_day) + time_of_day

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

# A sky row under Ashmonth's ash: by day a dull ochre sky and a redder sun,
# at sunset deeper reds; at night the haze is dark, so the ash shows only in
# the moon's colour and the stars it hides.
func _ash_row(row: Array, elev: float) -> Array:
	if ash <= 0.001:
		return row
	var out := row.duplicate()
	var lit := smoothstep(-10.0, 2.0, elev)       # 0 at night: the haze is not lit
	var low := 1.0 - smoothstep(2.0, 18.0, elev)  # the sun near the horizon
	var a := ash * lit
	out[1] = (row[1] as Color).lerp(Color(0.52, 0.47, 0.38), a * 0.55)
	var haze := Color(0.84, 0.66, 0.42).lerp(Color(0.78, 0.32, 0.18), low)
	out[2] = (row[2] as Color).lerp(haze, a * 0.65)
	out[3] = (row[3] as Color).lerp(Color(0.40, 0.34, 0.26), a * 0.4)
	out[4] = (row[4] as Color).lerp(Color(1.0, 0.78, 0.46).lerp(Color(1.0, 0.34, 0.14), low), a * 0.7)
	out[5] = row[5] * (1.0 + 0.4 * a)
	out[7] = (row[7] as Color).lerp(Color(1.0, 0.62, 0.38), ash * 0.6)
	out[8] = row[8] * (1.0 - 0.45 * ash)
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
func _marches_row(row: Array, strength: float) -> Array:
	if strength <= 0.001:
		return row
	var tint: Array = MARCHES_TINTS[marches_design_now()]
	var out := row.duplicate()
	out[1] = (row[1] as Color).lerp(tint[0], strength * 0.8)
	out[2] = (row[2] as Color).lerp(tint[1], strength * 0.8)
	out[3] = (row[3] as Color).lerp(tint[2], strength * 0.8)
	return out

# How far a sun eclipse has darkened the day: nothing until the sun is
# nearly covered, then quickly to full.
func _eclipse_dark() -> float:
	return smoothstep(0.82, 1.0, sun_cover)

# A sky row darkened by a sun eclipse. Nothing shows until the sun is nearly
# covered; then the sky falls to a deep blue with stars, and the horizon keeps
# a band of sunset colour all round (the light from beyond the moon's shadow).
func _eclipse_row(row: Array) -> Array:
	var dark := _eclipse_dark()
	if dark <= 0.0:
		return row
	var night: Array = SKY_TABLE[1]
	var out := row.duplicate()
	out[1] = (row[1] as Color).lerp(Color(0.05, 0.07, 0.17), dark)
	out[2] = (row[2] as Color).lerp(Color(0.46, 0.33, 0.32), dark * 0.85)
	out[3] = (row[3] as Color).lerp(night[3], dark * 0.9)
	out[5] = lerpf(row[5], 0.0, dark)
	out[6] = lerpf(row[6], 0.45, dark)
	# Only the brightest stars and the planet come out: the sky is still lit
	# from beyond the moon's shadow.
	out[8] = maxf(row[8], dark * 0.4)
	return out

# Points a directional light so it shines from `toward` (a body's direction).
func _orient(light: DirectionalLight3D, toward: Vector3) -> void:
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.BACK
	light.global_transform.basis = Basis.looking_at(-toward, up)

# The sky table blended at `elev` degrees.
func _sky_row(elev: float) -> Array:
	var rows := SKY_TABLE
	if elev <= rows[0][0]:
		return rows[0]
	for i in range(1, rows.size()):
		if elev <= rows[i][0]:
			var a: Array = rows[i - 1]
			var b: Array = rows[i]
			var t := smoothstep(a[0], b[0], elev)
			var out := [elev]
			for k in range(1, a.size()):
				if a[k] is Color:
					out.append((a[k] as Color).lerp(b[k], t))
				else:
					out.append(lerpf(a[k], b[k], t))
			return out
	return rows[rows.size() - 1]

func night_factor() -> float:
	var hour := time_of_day * 24.0
	if hour < NIGHT_END_HOUR or hour > NIGHT_START_HOUR:
		return 1.0
	if hour < NIGHT_END_HOUR + TWILIGHT_HOURS:
		return 1.0 - smoothstep(NIGHT_END_HOUR, NIGHT_END_HOUR + TWILIGHT_HOURS, hour)
	if hour > NIGHT_START_HOUR - TWILIGHT_HOURS:
		return smoothstep(NIGHT_START_HOUR - TWILIGHT_HOURS, NIGHT_START_HOUR, hour)
	return 0.0
