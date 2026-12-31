class_name SkyEphemeris
extends RefCounted

# Where everything in the sky stands at a moment, as a pure function of the
# day number (days since the clock's epoch, the time of day as the fraction):
# the sun, the moon, the planet, the turn of the stars, the moon's phase, and
# how far an eclipse has gone. The clock (autoloads/time_of_day.gd) paints the
# sky from it and the almanac (tools/sky_almanac.gd) searches it, so the two
# can never disagree. The orbits' numbers live in data/sky_catalogue.gd.
#
# Eclipses are not scripted: they happen wherever the orbits put the moon in
# front of the sun (a sun eclipse) or into the world's shadow (a blood moon).

class Moment:
	# The bodies in the star frame (data/sky_catalogue.gd's coordinates).
	var sun_local := Vector3.RIGHT
	var moon_local := Vector3.RIGHT
	var wanderer_local := Vector3.RIGHT
	# The star frame in the world, and the bodies in the world (north is -Z).
	var star_basis := Basis.IDENTITY
	var sun_dir := Vector3.UP
	var moon_dir := Vector3.DOWN
	var wanderer_dir := Vector3.DOWN
	# How much of the moon's face is lit, 0 new to 1 full.
	var moon_lit_fraction := 0.0
	# How bright the Wanderer is, as a share of its brightest: a planet
	# shines most when it stands opposite the sun (nearest us, fully lit).
	var wanderer_brightness := 1.0
	# The Architect Alignment: 1 at its midnight, fading over a few days
	# either side, 0 the rest of the seven years.
	var alignment := 0.0
	# Ashmonth's ash in the air, 0 to 1.
	var ash := 0.0
	# A sun eclipse: the share of the sun's disc behind the moon, 0 to 1.
	var sun_cover := 0.0
	# A moon eclipse: the share of the moon's disc inside the world's dark
	# shadow (the umbra) and inside its half shadow (the penumbra), 0 to 1.
	var moon_umbra := 0.0
	var moon_penumbra := 0.0
	# Angles between centres in degrees: the moon from the sun, and the moon
	# from the centre of the world's shadow (opposite the sun).
	var sun_moon_deg := 180.0
	var shadow_moon_deg := 0.0

static func at(days: float) -> Moment:
	var s := Moment.new()
	s.sun_local = _sun_local(days)
	s.moon_local = _moon_local(days)
	s.wanderer_local = _wanderer_local(days)
	var opposition := 0.5 * (1.0 - s.sun_local.dot(s.wanderer_local))
	s.wanderer_brightness = 0.35 + 0.65 * opposition * opposition
	s.alignment = alignment_at(days)
	s.ash = ash_at(days)

	# The lit share of the moon from where it really stands against the sun.
	s.moon_lit_fraction = 0.5 * (1.0 - s.sun_local.dot(s.moon_local))
	s.sun_moon_deg = rad_to_deg(s.sun_local.angle_to(s.moon_local))
	s.shadow_moon_deg = rad_to_deg((-s.sun_local).angle_to(s.moon_local))
	s.sun_cover = disc_overlap(SkyCatalogue.SUN_RADIUS_DEG, SkyCatalogue.MOON_RADIUS_DEG, s.sun_moon_deg)
	s.moon_umbra = disc_overlap(SkyCatalogue.MOON_RADIUS_DEG, SkyCatalogue.UMBRA_RADIUS_DEG, s.shadow_moon_deg)
	s.moon_penumbra = disc_overlap(SkyCatalogue.MOON_RADIUS_DEG, penumbra_radius_deg(), s.shadow_moon_deg)

	# Turn the sky so the sun's hour angle is the clock's: noon at 0.5.
	var hour_angle := TAU * (fposmod(days, 1.0) - 0.5)
	var sun_ra := atan2(s.sun_local.y, s.sun_local.x)
	s.star_basis = sky_frame(hour_angle + sun_ra)
	s.sun_dir = (s.star_basis * s.sun_local).normalized()
	s.moon_dir = (s.star_basis * s.moon_local).normalized()
	s.wanderer_dir = (s.star_basis * s.wanderer_local).normalized()
	return s

# The sun's place on its yearly path, the winter solstice at 270 degrees.
static func _sun_lon(days: float) -> float:
	var day_of_year := fposmod(days, SkyCatalogue.YEAR_DAYS)
	return deg_to_rad(270.0 + 360.0 * (day_of_year - SkyCatalogue.WINTER_SOLSTICE_DAY) / SkyCatalogue.YEAR_DAYS)

static func _sun_local(days: float) -> Vector3:
	return SkyCatalogue.ecliptic_dir(_sun_lon(days))

# The moon: its age in the month sets how far round it is from the sun; its
# tilted path crosses the sun's at two nodes that slowly turn, so the months
# that bring eclipses move round the year.
static func _moon_local(days: float) -> Vector3:
	var age := fposmod(days - SkyCatalogue.MOON_EPOCH_DAYS, SkyCatalogue.MOON_MONTH_DAYS) / SkyCatalogue.MOON_MONTH_DAYS
	var moon_lon := _sun_lon(days) + TAU * age
	var node := TAU * days / SkyCatalogue.MOON_NODE_DAYS
	var moon_lat := deg_to_rad(SkyCatalogue.MOON_TILT_DEG) * sin(moon_lon - node)
	return SkyCatalogue.ecliptic_dir(moon_lon, moon_lat)

# The Wanderer: once round the sun's path in WANDERER_YEARS, timed so it
# stands at ALIGNMENT_LON_DEG at every Architect Alignment, 1.5 degrees north
# of the sun's path (0.8 degrees from the Keystone).
static func _wanderer_local(days: float) -> Vector3:
	var lap := SkyCatalogue.WANDERER_YEARS * SkyCatalogue.YEAR_DAYS
	var lon := deg_to_rad(SkyCatalogue.ALIGNMENT_LON_DEG) + TAU * (days - SkyCatalogue.ALIGNMENT_DAY_OF_YEAR) / lap
	return SkyCatalogue.ecliptic_dir(lon, deg_to_rad(1.5))

# The day number of the next Architect Alignment's midnight at or after `days`.
static func next_alignment(days: float) -> float:
	var lap := SkyCatalogue.WANDERER_YEARS * SkyCatalogue.YEAR_DAYS
	var k := ceilf((days - SkyCatalogue.ALIGNMENT_DAY_OF_YEAR) / lap)
	return SkyCatalogue.ALIGNMENT_DAY_OF_YEAR + k * lap

# 1 at an Alignment's midnight, fading over about three days either side.
static func alignment_at(days: float) -> float:
	var lap := SkyCatalogue.WANDERER_YEARS * SkyCatalogue.YEAR_DAYS
	var off := fposmod(days - SkyCatalogue.ALIGNMENT_DAY_OF_YEAR + 0.5 * lap, lap) - 0.5 * lap
	return exp(-off * off / 4.5)

# Ashmonth's ash in the air at `days`, 0 to 1.
static func ash_at(days: float) -> float:
	var off := fposmod(days - SkyCatalogue.ASH_PEAK_DAY_OF_YEAR + 0.5 * SkyCatalogue.YEAR_DAYS, SkyCatalogue.YEAR_DAYS) - 0.5 * SkyCatalogue.YEAR_DAYS
	return exp(-off * off / (2.0 * SkyCatalogue.ASH_SPREAD_DAYS * SkyCatalogue.ASH_SPREAD_DAYS))

# The world's half shadow reaches past its dark shadow by the sun's width.
static func penumbra_radius_deg() -> float:
	return SkyCatalogue.UMBRA_RADIUS_DEG + 2.0 * SkyCatalogue.SUN_RADIUS_DEG

# The star frame in the world at sidereal angle `theta`: its columns are the
# world directions of RA 0, RA 90 and the celestial pole, which stands over
# the north horizon at the zone's latitude (north is -Z, east +X).
static func sky_frame(theta: float) -> Basis:
	var lat := deg_to_rad(SkyCatalogue.LATITUDE_DEG)
	var east := Vector3.RIGHT
	var pole := Vector3(0.0, sin(lat), -cos(lat))
	var meridian := Vector3(0.0, cos(lat), sin(lat))  # the equator's highest point, over the south horizon
	var x := cos(theta) * meridian - sin(theta) * east
	var y := sin(theta) * meridian + cos(theta) * east
	return Basis(x, y, pole)

# The share of a disc of radius `r` covered by a disc of radius `big_r` whose
# centre is `d` away (all in degrees; the sky is flat enough at this size).
static func disc_overlap(r: float, big_r: float, d: float) -> float:
	if d >= r + big_r:
		return 0.0
	if d <= absf(big_r - r):
		return 1.0 if big_r >= r else (big_r * big_r) / (r * r)
	var a := r * r * acos(clampf((d * d + r * r - big_r * big_r) / (2.0 * d * r), -1.0, 1.0))
	var b := big_r * big_r * acos(clampf((d * d + big_r * big_r - r * r) / (2.0 * d * big_r), -1.0, 1.0))
	var c := 0.5 * sqrt(maxf((-d + r + big_r) * (d + r - big_r) * (d - r + big_r) * (d + r + big_r), 0.0))
	return clampf((a + b - c) / (PI * r * r), 0.0, 1.0)

# A body's height above the zone's horizon, in degrees.
static func elevation_deg(dir: Vector3) -> float:
	return rad_to_deg(asin(clampf(dir.y, -1.0, 1.0)))

# The sun's height at `days`, in degrees: `at(days)`'s own, without working out the
# rest of the sky, for what asks on every frame.
static func sun_height_deg(days: float) -> float:
	var north := _sun_local(days).z  # the sine of how far north of the equator it stands
	var lat := deg_to_rad(SkyCatalogue.LATITUDE_DEG)
	var hour_angle := TAU * (fposmod(days, 1.0) - 0.5)
	var up := sin(lat) * north + cos(lat) * sqrt(maxf(1.0 - north * north, 0.0)) * cos(hour_angle)
	return rad_to_deg(asin(clampf(up, -1.0, 1.0)))

# A day number as the calendar gives it: "Greenrise 12, 14:05". The year is
# left out: its epoch is not decided (the design doc).
static func game_date(days: float) -> String:
	var day_of_year := int(floorf(fposmod(days, SkyCatalogue.YEAR_DAYS)))
	var month := day_of_year / int(SkyCatalogue.MONTH_DAYS)
	var day := day_of_year % int(SkyCatalogue.MONTH_DAYS) + 1
	var minutes := int(fposmod(days, 1.0) * 1440.0)
	return "%s %d, %02d:%02d" % [SkyCatalogue.MONTH_NAMES[month], day, minutes / 60, minutes % 60]

# Every eclipse from day `from_days` to `to_days`, in order. Each is a
# Dictionary: kind ("sun" or "moon"), total (bool), peak (day number of the
# deepest moment), depth (the share of the sun covered, or of the moon in the
# dark shadow, at the peak), begins and ends (day numbers of the partial
# phase), total_begins and total_ends (of totality; equal to peak when it is
# not total), and elevation (the eclipsed body's height over the zone's
# horizon at the peak, in degrees: above 0 it can be seen from the zone).
# A moon that only grazes the half shadow is no eclipse anyone would notice,
# so only the dark shadow counts.
static func eclipses(from_days: float, to_days: float) -> Array[Dictionary]:
	const STEP := 1.0 / 96.0  # a quarter of a game hour
	var found: Array[Dictionary] = []
	for kind in ["sun", "moon"]:
		var reach := SkyCatalogue.SUN_RADIUS_DEG + SkyCatalogue.MOON_RADIUS_DEG if kind == "sun" \
			else SkyCatalogue.UMBRA_RADIUS_DEG + SkyCatalogue.MOON_RADIUS_DEG
		var t := from_days
		var before := _gap(kind, t - STEP)
		var now := _gap(kind, t)
		while t < to_days:
			var after := _gap(kind, t + STEP)
			if now < reach and now <= before and now < after:
				var e := _describe(kind, _deepest(kind, t - STEP, t + STEP))
				# A graze that covers under one part in a hundred is no eclipse
				# anyone would see.
				if e.depth >= 0.01:
					found.append(e)
			before = now
			now = after
			t += STEP
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.peak < b.peak)
	return found

# How far the moon's centre is from what it eclipses: the sun's centre, or
# the centre of the world's shadow. Degrees.
static func _gap(kind: String, days: float) -> float:
	var sun := _sun_local(days)
	var moon := _moon_local(days)
	return rad_to_deg(moon.angle_to(sun if kind == "sun" else -sun))

static func _depth(kind: String, days: float) -> float:
	var sky := at(days)
	return sky.sun_cover if kind == "sun" else sky.moon_umbra

# The moment between `lo` and `hi` when the moon is closest (a ternary search:
# the gap has one low point in so short a span).
static func _deepest(kind: String, lo: float, hi: float) -> float:
	for i in 40:
		var a := lo + (hi - lo) / 3.0
		var b := hi - (hi - lo) / 3.0
		if _gap(kind, a) < _gap(kind, b):
			hi = b
		else:
			lo = a
	return 0.5 * (lo + hi)

# The moment between `inside` and `outside` when the depth crosses `level`.
static func _crossing(kind: String, inside: float, outside: float, level: float) -> float:
	for i in 40:
		var mid := 0.5 * (inside + outside)
		if _depth(kind, mid) >= level:
			inside = mid
		else:
			outside = mid
	return 0.5 * (inside + outside)

static func _describe(kind: String, peak: float) -> Dictionary:
	var sky := at(peak)
	var depth: float = sky.sun_cover if kind == "sun" else sky.moon_umbra
	var total: bool = depth >= 0.999
	# The partial phase lasts at most about two game days either side.
	const SPAN := 2.0
	var tiny := 1e-4
	var e := {
		"kind": kind,
		"total": total,
		"peak": peak,
		"depth": depth,
		"begins": _crossing(kind, peak, peak - SPAN, tiny),
		"ends": _crossing(kind, peak, peak + SPAN, tiny),
		"total_begins": peak,
		"total_ends": peak,
		"elevation": elevation_deg(sky.sun_dir if kind == "sun" else sky.moon_dir),
	}
	if total:
		e.total_begins = _crossing(kind, peak, peak - SPAN, 0.999)
		e.total_ends = _crossing(kind, peak, peak + SPAN, 0.999)
	return e
