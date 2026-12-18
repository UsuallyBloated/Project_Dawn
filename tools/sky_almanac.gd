extends SceneTree

# The almanac: lists the eclipses to come, worked out from the sky's own orbits
# (scripts/sky_ephemeris.gd), with when each falls in the game's calendar and
# on your own wall clock (the sky runs on the wall clock, one game day to 20
# real minutes, so an eclipse has a real date and time anyone can log in for),
# how deep and how long it is, and whether it can be seen from the zone; and
# the Architect Alignment, when it falls in the span.
#
#   godot --headless --path . -s tools/sky_almanac.gd -- [real days ahead] [all]
#
# Real days ahead defaults to 30. Only the eclipses seen from the zone are
# listed unless "all" is given (the rest happen while the sun or the moon is
# under the horizon). Times are the machine's local time. Each line ends with
# the day number and hour to give tools/shoot_zone.gd (day=<n> <hour>) to
# picture it.

const DAY_SECS := 1200.0  # one game day in real seconds (TimeOfDay.DAY_DURATION)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var real_days := 30.0
	var show_all := false
	for a in args:
		if a == "all":
			show_all = true
		elif a.is_valid_float():
			real_days = float(a)
	var now_unix := Time.get_unix_time_from_system()
	var from := now_unix / DAY_SECS
	var to := from + real_days * 86400.0 / DAY_SECS
	var bias_secs := int(Time.get_time_zone_from_system().get("bias", 0)) * 60

	var all := SkyEphemeris.eclipses(from, to)
	var shown := 0
	var seen := {"sun": 0, "moon": 0, "sun_total": 0, "moon_total": 0}
	print("Eclipses in the next %d real days (%d game years), %s local time:" % [roundi(real_days), roundi((to - from) / SkyCatalogue.YEAR_DAYS), "machine"])
	print("")
	for e in all:
		var visible: bool = e.elevation > 0.0
		if visible:
			seen[e.kind] += 1
			if e.total:
				seen[e.kind + "_total"] += 1
		if not visible and not show_all:
			continue
		shown += 1
		var what: String = ("Total " if e.total else "Partial ") + ("sun eclipse" if e.kind == "sun" else "blood moon")
		var depth := "%d%% of the sun covered" % roundi(e.depth * 100.0) if e.kind == "sun" \
			else "%d%% of the moon in shadow" % roundi(e.depth * 100.0)
		var real := Time.get_datetime_string_from_unix_time(int(e.peak * DAY_SECS) + bias_secs, true)
		var lasts := "partial %d real min" % roundi((e.ends - e.begins) * DAY_SECS / 60.0)
		if e.total:
			lasts = "total %.1f real min, " % ((e.total_ends - e.total_begins) * DAY_SECS / 60.0) + lasts
		var where := "%s %d degrees up" % ["sun" if e.kind == "sun" else "moon", roundi(e.elevation)] if visible \
			else "below the horizon"
		print("%-20s  %s   real %s   %s; %s; %s   (day=%d hour %.2f)" % [what, SkyEphemeris.game_date(e.peak), real,
			depth, lasts, where, int(floorf(e.peak)), fposmod(e.peak, 1.0) * 24.0])
	print("")
	# The Architect Alignment, every seven game years (35 real days).
	var align := SkyEphemeris.next_alignment(from)
	while align < to:
		var real_a := Time.get_datetime_string_from_unix_time(int(align * DAY_SECS) + bias_secs, true)
		var up := SkyEphemeris.elevation_deg(SkyEphemeris.at(align).wanderer_dir)
		print("%-20s  %s   real %s   the Wanderer beside the Keystone, %d degrees up   (day=%d hour %.2f)" % [
			"Architect Alignment", SkyEphemeris.game_date(align), real_a, roundi(up),
			int(floorf(align)), fposmod(align, 1.0) * 24.0])
		align += SkyCatalogue.WANDERER_YEARS * SkyCatalogue.YEAR_DAYS
	print("")
	print("%d eclipses in all; seen from the zone: %d of the sun (%d total), %d of the moon (%d total)." % [
		all.size(), seen.sun, seen.sun_total, seen.moon, seen.moon_total])
	quit(0)
