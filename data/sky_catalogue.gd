class_name SkyCatalogue
extends RefCounted

# The named stars of the night sky, and the bodies that move against them.
# A short authored list, not a real star catalogue: these are the stars a
# player can learn and point at, drawn by assets/materials/sky.gdshader on
# top of a faint procedural field. Positions are equatorial: right ascension
# (RA, degrees east along the celestial equator) and declination (DEC,
# degrees from it, +90 the pole). The sky turns about the pole once a
# sidereal day, so a star with a DEC near 90 barely moves.
#
# Every name here is a PROPOSAL (docs/design/sky_and_solar_system.md, the
# decisions): none is canon until the user says so.

# [name, constellation, ra_deg, dec_deg, brightness 0..1, colour]
const STARS := [
	# The pole star: the one fixed point of the night.
	["the Watchlight", "", 18.0, 88.6, 1.0, Color(1.0, 0.96, 0.86)],

	# The Wolf (Solrath kills the wolf): a long body and a raised head.
	["Fang", "the Wolf", 40.0, 32.0, 0.95, Color(0.85, 0.9, 1.0)],
	["", "the Wolf", 47.0, 36.0, 0.5, Color(0.95, 0.95, 1.0)],
	["", "the Wolf", 55.0, 33.0, 0.55, Color(1.0, 0.92, 0.8)],
	["", "the Wolf", 64.0, 30.0, 0.5, Color(0.95, 0.95, 1.0)],
	["", "the Wolf", 71.0, 26.0, 0.6, Color(1.0, 0.85, 0.7)],
	["", "the Wolf", 60.0, 24.0, 0.42, Color(0.9, 0.93, 1.0)],

	# The Spinner (Aracheth): a body of four and two bright eyes.
	["", "the Spinner", 140.0, 18.0, 0.55, Color(1.0, 0.8, 0.65)],
	["", "the Spinner", 146.0, 23.0, 0.5, Color(1.0, 0.85, 0.7)],
	["", "the Spinner", 152.0, 18.0, 0.55, Color(1.0, 0.8, 0.65)],
	["", "the Spinner", 146.0, 12.0, 0.5, Color(1.0, 0.85, 0.7)],
	["Left Eye", "the Spinner", 144.0, 27.5, 0.8, Color(1.0, 0.55, 0.45)],
	["Right Eye", "the Spinner", 148.5, 27.5, 0.8, Color(1.0, 0.55, 0.45)],

	# The Ledger (Vethis): an open book, a rectangle split by its spine.
	["", "the Ledger", 215.0, 48.0, 0.55, Color(0.9, 0.93, 1.0)],
	["", "the Ledger", 229.0, 50.0, 0.55, Color(0.9, 0.93, 1.0)],
	["", "the Ledger", 222.0, 49.0, 0.45, Color(0.9, 0.93, 1.0)],
	["", "the Ledger", 215.0, 40.0, 0.5, Color(0.9, 0.93, 1.0)],
	["", "the Ledger", 229.0, 42.0, 0.5, Color(0.9, 0.93, 1.0)],

	# The Antlers (Erindra): two branching lines from one root.
	["Heartroot", "the Antlers", 300.0, 20.0, 0.9, Color(0.8, 1.0, 0.85)],
	["", "the Antlers", 294.0, 27.0, 0.45, Color(0.95, 1.0, 0.95)],
	["", "the Antlers", 289.0, 34.0, 0.5, Color(0.95, 1.0, 0.95)],
	["", "the Antlers", 283.0, 31.0, 0.4, Color(0.95, 1.0, 0.95)],
	["", "the Antlers", 306.0, 27.0, 0.45, Color(0.95, 1.0, 0.95)],
	["", "the Antlers", 311.0, 34.0, 0.5, Color(0.95, 1.0, 0.95)],
	["", "the Antlers", 317.0, 31.0, 0.4, Color(0.95, 1.0, 0.95)],

	# Three bright stars on their own.
	["the Ember", "", 95.0, -8.0, 0.9, Color(1.0, 0.6, 0.4)],
	["the Lamp", "", 255.0, 12.0, 0.85, Color(0.85, 0.9, 1.0)],
	["the Lonely", "", 340.0, 55.0, 0.7, Color(0.9, 0.95, 1.0)],

	# The Keystone: the star the Wanderer stands beside at the Architect
	# Alignment (world_calendar.md: Greenrise, every seven years, when every
	# Architect site's calibration points to one configuration). It lies on
	# the Wanderer's path, opposite the mid-Greenrise sun (ecliptic longitude
	# ALIGNMENT_LON_DEG, 0.7 degrees south of it). Name and role: proposals.
	["the Keystone", "", 207.66, -12.13, 0.8, Color(0.95, 0.88, 1.0)],
]

# The band of faint stars across the sky (the "Iron Road", after Durrath's
# symbol, is the proposed name): its pole in the star frame.
const BAND_POLE := Vector3(0.38, -0.46, 0.80)

# The sky's numbers. All are proposals for the user (the design doc).
const LATITUDE_DEG := 40.0       # where the zone sits; 0 puts the sun straight overhead at noon every day
const AXIAL_TILT_DEG := 23.44    # how far the sun's path swings north and south over the year
# New moon to new moon: Earth's own month, about half a day short of a
# calendar month. A whole number of days would bring every new moon at the same
# hour (at 30 days, always midnight, so no sun eclipse could ever be seen);
# this one walks the phases through the hours and the calendar.
const MOON_MONTH_DAYS := 29.53
const MOON_EPOCH_DAYS := 0.0     # a new moon falls on this day number
# The moon's path, tilted from the sun's. Our moon and sun are drawn far
# larger than real ones, so Earth's 5 degrees would bring an eclipse at most
# new moons; at 12 a sun eclipse is seen from the zone about once a game year
# and a total one about once in four (the design doc has the table).
const MOON_TILT_DEG := 12.0
# Where the moon's path crosses the sun's (its nodes) turns once in this many
# days, so the eclipse seasons move round the calendar.
const MOON_NODE_DAYS := 540.0
# Sizes in the sky, as angular radii. Drawn large on purpose (the real sun and
# moon are about 0.27 degrees). The moon is larger than the sun, so it can
# cover it whole: a total eclipse. The world's dark shadow at the moon's
# distance (the umbra) is larger than the moon, so it can swallow it whole: a
# total blood moon.
const SUN_RADIUS_DEG := 1.6
const MOON_RADIUS_DEG := 2.4
const UMBRA_RADIUS_DEG := 3.4
const WANDERER_YEARS := 7.0      # the planet's one lap of the sky: the Architect Alignment's seven years
# The Architect Alignment: every seventh year (a year whose number is a
# multiple of 7, counted from the clock's epoch until the epoch is decided)
# at ALIGNMENT_DAY_OF_YEAR (Greenrise 15, midnight), the Wanderer stands
# opposite the sun, at its brightest and highest at midnight, beside the
# Keystone. ALIGNMENT_LON_DEG is the sun's opposite point that night.
const ALIGNMENT_DAY_OF_YEAR := 74.0
const ALIGNMENT_LON_DEG := 210.0
# Ashmonth (world_calendar.md: "named for the ash-fall in agricultural
# zones"; the same month as the Convergence Tide, when the Ashen Marches
# intensify): ash in the air dulls the day and reddens the sun, the sunsets
# and the moon, most at mid-month and fading over about three weeks either
# side.
const ASH_PEAK_DAY_OF_YEAR := 254.5  # Ashmonth 15
const ASH_SPREAD_DAYS := 13.0
const YEAR_DAYS := 360.0
const MONTH_DAYS := 30.0
# The months, from docs/concepts/world/world_calendar.md (canon).
const MONTH_NAMES := ["Firstthaw", "Seedmonth", "Greenrise", "Brightmonth", "Highsun", "Goldmonth",
	"Harvestmonth", "Turnmonth", "Ashmonth", "Deepcold", "Ironmonth", "Stillmonth"]
# The winter solstice, Ironmonth 15 (world_calendar.md: Solrath's Vigil, "the
# longest night"), as a day of the year counted from 0 (Firstthaw 1).
const WINTER_SOLSTICE_DAY := 314.0
# How far the stars of the Architects' charts stand from today's: the pole's
# slow wobble (precession) over about four thousand years, on a 26,000-year
# turn, as an angle about the pole of the sun's path.
const ARCHITECT_PRECESSION_DEG := 55.0

# A direction in the star frame from RA and DEC in degrees.
static func local_dir(ra_deg: float, dec_deg: float) -> Vector3:
	var ra := deg_to_rad(ra_deg)
	var dec := deg_to_rad(dec_deg)
	return Vector3(cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec))

# The pole of the sun's path (the ecliptic) in the star frame.
static func ecliptic_pole() -> Vector3:
	var e := deg_to_rad(AXIAL_TILT_DEG)
	return Vector3(0.0, -sin(e), cos(e))

# A point on the sun's path (the ecliptic) at longitude `lon` radians, with
# `lat` radians above or below it, in the star frame. Longitude 0 is the
# spring equinox.
static func ecliptic_dir(lon: float, lat: float = 0.0) -> Vector3:
	var e := deg_to_rad(AXIAL_TILT_DEG)
	var x := cos(lat) * cos(lon)
	var y := cos(lat) * sin(lon)
	var z := sin(lat)
	# Tilt the ecliptic's frame about the equinox direction (x) by the tilt.
	return Vector3(x, y * cos(e) - z * sin(e), y * sin(e) + z * cos(e))
