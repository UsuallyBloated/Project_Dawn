extends SceneTree
# Headless probe for nightfall: the street lamps and lit windows, the night vision
# and the moon on the HUD's clock go by how dark the sky is
# (TimeOfDay.night_factor) and not by the hour, since the sun sets nearly three
# hours later at midsummer than at midwinter.
#
#   SUN     the short sum for the sun's height gives the height of the sun that is
#           in the sky;
#   DATE    the season is counted from the server's own time, told at the login, and
#           not from this machine's date, which its owner can set;
#   DARK    the night is as far on as the painter's stars are out on a clear one, on
#           any day and at any hour: none of it at noon, all of it at midnight, and on
#           the way it never turns back;
#   LAMPS   at six in the evening a lamp and a window are lit at midwinter and not at
#           midsummer, and at five in the morning the same;
#   SIGHT   so do the eyes of the races that see in the dark open, and a Human's never;
#   MOON    and so does the HUD's clock change its sun for a moon.
#
# (The boats' lanterns: tools/probe_vehicles.gd. The town's own: probe_town.gd.)
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_nightfall.gd

const HUD_CLOCK := "res://scenes/hud_clock.tscn"
const MIDSUMMER := SkyCatalogue.WINTER_SOLSTICE_DAY - SkyCatalogue.YEAR_DAYS / 2.0
const MIDWINTER := SkyCatalogue.WINTER_SOLSTICE_DAY
# A day number like the ones the real clock gives (a million and a half of them
# since its epoch), at the start of a year.
const LATE := SkyCatalogue.YEAR_DAYS * 4138.0
const MINUTE := 1.0 / 1440.0
# The hours it is dark at midwinter and light at midsummer.
const EVENING := 18.0
const MORNING := 5.0
# The sun this high is day to anyone, and this low it is night.
const DAY_FROM := 3.0
const NIGHT_FROM := -10.0
# A real time to call the server's, seconds since 1970, and the game day it is.
const SERVER_TIME := 1798761600.0
const ALL_PARTS := ["SUN", "DATE", "DARK", "LAMPS", "SIGHT", "MOON"]

var _fails := 0
# A script error ends the part it happens in without a word, so each says when it
# has come to its end.
var _ended: Array[String] = []


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


# The autoloads join the tree after _initialize, so the probe runs on the first
# frame.
func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var clock := root.get_node("/root/TimeOfDay")
	clock.paused = true
	_sun()
	_date(clock)
	_dark(clock)
	_lamps(clock)
	_sight(clock)
	_moon(clock)
	var cut_short := ALL_PARTS.filter(func(part: String) -> bool: return not _ended.has(part))
	_check(cut_short.is_empty(), "every part of the probe ran to its end %s" % ", ".join(cut_short))
	print("%d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)


func _sun() -> void:
	var off := 0.0
	for i in 3000:
		var days := LATE + i * 0.1237
		off = maxf(off, absf(SkyEphemeris.sun_height_deg(days) - SkyEphemeris.elevation_deg(SkyEphemeris.at(days).sun_dir)))
	_check(off < 0.001, "SUN the short sum is the sky's own sun, to %.5f degrees at the worst" % off)
	_ended.append("SUN")


func _date(clock: Node) -> void:
	clock.time_of_day = 0.75
	var here: float = Time.get_unix_time_from_system() / clock.DAY_DURATION
	_check(absf(clock.days_total() - here) <= 0.5 and is_equal_approx(fposmod(clock.days_total(), 1.0), 0.75), "DATE before a login the day is this machine's (day %.2f)" % clock.days_total())
	var off := 0.0
	for days_away: float in [0.0, 90.0, -180.0, 4000.0]:
		clock.server_time_is(SERVER_TIME + days_away * clock.DAY_DURATION)
		off = maxf(off, absf(clock.days_total() - SERVER_TIME / clock.DAY_DURATION - days_away))
	_check(off <= 0.5, "DATE after it the server's, however far off this machine's is (%.2f of a day at the worst)" % off)
	var then: float = clock.days_total()
	for nonsense: float in [0.0, -5.0, NAN, INF]:
		clock.server_time_is(nonsense)
	_check(clock.days_total() == then, "DATE and what is no time changes nothing")
	# It goes on by itself: half a day later the wall clock is half a day on.
	var wall: float = clock._wall_clock()
	clock._server_unix_ticks -= int(clock.DAY_DURATION * 500.0)
	_check(absf(clock._wall_clock() - wall - clock.DAY_DURATION * 0.5) < 1.0, "DATE it runs on from there with this machine")
	clock._server_unix = 0.0
	_ended.append("DATE")


func _dark(clock: Node) -> void:
	var off := 0.0
	var by_day := 0.0
	var by_night := 1.0
	var turned_back: Array[String] = []
	for day in range(0, int(SkyCatalogue.YEAR_DAYS), 6):
		var before := 0.0
		for minute in range(720, 2160, 6):
			var days := LATE + day + minute * MINUTE
			var height := SkyEphemeris.sun_height_deg(days)
			var night: float = clock.night_at(days)
			off = maxf(off, absf(night - float(clock._sky_row(height)["star_visibility"])))
			if height >= DAY_FROM:
				by_day = maxf(by_day, night)
			elif height <= NIGHT_FROM:
				by_night = minf(by_night, night)
			if (night < before - 1e-6) if minute <= 1440 else (night > before + 1e-6):
				turned_back.append("day %d, %02d:%02d" % [day, (minute / 60) % 24, minute % 60])
			before = night
	_check(off < 0.001, "DARK it is as far on as the painter's stars are out on a clear night (%.5f off at the worst)" % off)
	_check(by_day == 0.0 and by_night >= 0.75, "DARK none of it with the sun %d degrees up, most of it with the sun %d under (%.2f and %.2f)" % [DAY_FROM, -NIGHT_FROM, by_day, by_night])
	_check(turned_back.is_empty(), "DARK it falls until midnight and lifts until noon, all year %s" % ", ".join(turned_back.slice(0, 4)))
	clock.day_override = MIDWINTER
	clock.time_of_day = 0.0
	var midnight: float = clock.night_factor()
	clock.time_of_day = 0.5
	_check(midnight == 1.0 and clock.night_factor() == 0.0, "DARK what is asked of the clock is its own hour, painted or not (%.2f at midnight, %.2f at noon)" % [midnight, clock.night_factor()])
	_ended.append("DARK")


# What `asked` says at the two hours, at midwinter and at midsummer.
func _by_season(clock: Node, asked: Callable) -> Array:
	var out := []
	for day: float in [MIDWINTER, MIDSUMMER]:
		clock.day_override = day
		for hour: float in [EVENING, MORNING]:
			clock.time_of_day = hour / 24.0
			out.append(asked.call())
	return out


func _lamps(clock: Node) -> void:
	var street := ZoneDressing.new()
	var ground := TerrainMesh.new()
	street._terrain = ground
	root.add_child(street)
	var lamp := street.add_night_light(Vector3.ZERO, Color.WHITE, 2.0, 8.0)
	var pane := LowPoly.new()
	pane.box(Transform3D.IDENTITY, Vector3.ONE, Color.WHITE)
	var window := street.add_night_glow(pane, "Window", 0.1, 1.6)
	# (A lamp is made lit: put it out, as the zone does once all is built by day.)
	street._apply_night(0.0)
	var seen := _by_season(clock, func() -> Array:
		street._process(0.1)
		return [lamp.visible, lamp.light_energy, (window.material_override as ShaderMaterial).get_shader_parameter("energy")])
	var lit := func(s: Array) -> bool: return s[0] and s[1] > 1.6 and s[2] > 1.2
	var out := func(s: Array) -> bool: return not s[0] and is_equal_approx(s[2], 0.1)
	_check(lit.call(seen[0]) and lit.call(seen[1]), "LAMPS lit at midwinter at %d:00 and at %d:00 (%s)" % [EVENING, MORNING, str(seen.slice(0, 2))])
	_check(out.call(seen[2]) and out.call(seen[3]), "LAMPS out at midsummer at the same hours (%s)" % str(seen.slice(2)))
	street.free()
	ground.free()
	_ended.append("LAMPS")


func _sight(clock: Node) -> void:
	var stats := root.get_node("/root/PlayerStats")
	var vision := root.get_node("/root/VisionSystem")
	var was: String = stats.race
	var gains := {}
	for race: String in ["Troll", "Gnome", "Human"]:
		stats.race = race
		gains[race] = _by_season(clock, func() -> float:
			vision._process(0.0)
			return clock.view_gain)
	stats.race = was
	vision._process(0.0)
	var opens := func(race: String, full: float) -> bool:
		var g: Array = gains[race]
		return g[0] > lerpf(1.0, full, 0.8) and g[1] > lerpf(1.0, full, 0.8) and g[2] == 1.0 and g[3] == 1.0
	_check(opens.call("Troll", 2.9) and opens.call("Gnome", 2.0), "SIGHT a Troll's and a Gnome's eyes open in the winter's dark and not in the summer's light (%s, %s)" % [str(gains["Troll"]), str(gains["Gnome"])])
	_check(gains["Human"].all(func(g: float) -> bool: return g == 1.0), "SIGHT and a Human's never do")
	_ended.append("SIGHT")


func _moon(clock: Node) -> void:
	var plate: Control = (load(HUD_CLOCK) as PackedScene).instantiate()
	root.add_child(plate)
	var shown := _by_season(clock, func() -> bool:
		plate._refresh()
		return plate.shows_moon())
	_check(shown == [true, true, false, false], "MOON the HUD's clock wears the moon at those hours at midwinter and the sun at midsummer (%s)" % str(shown))
	plate.free()
	_ended.append("MOON")
