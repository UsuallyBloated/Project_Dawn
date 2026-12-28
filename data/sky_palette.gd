class_name SkyPalette

# Made by tools/import_sky.py from the art agent's palette.json: do not edit.
# The sky's colours by the sun's height in degrees, lowest first; between two
# rows the clock blends (autoloads/time_of_day.gd). The colours are as painted
# (sRGB), and the sky shader does its sums in them.

const ROWS := [
	{"height": -18, "zenith": Color(0.020, 0.055, 0.125), "mid": Color(0.031, 0.106, 0.212), "horizon": Color(0.137, 0.263, 0.416), "horizon_sunward": Color(0.157, 0.286, 0.431), "sun_glow": Color(0.529, 0.337, 0.471), "sun_disc": Color(1.000, 0.851, 0.608), "cloud_lit": Color(0.212, 0.286, 0.400), "cloud_shade": Color(0.078, 0.149, 0.251), "cloud_edge": Color(0.322, 0.396, 0.518), "fog": Color(0.196, 0.298, 0.412), "sunlight": Color(0.651, 0.792, 1.000), "ambient": Color(0.557, 0.678, 0.863),
		"sunlight_energy": 0, "ambient_energy": 0.34, "glow_strength": 0, "star_visibility": 1},
	{"height": -10, "zenith": Color(0.043, 0.090, 0.196), "mid": Color(0.110, 0.188, 0.333), "horizon": Color(0.384, 0.345, 0.471), "horizon_sunward": Color(0.624, 0.384, 0.424), "sun_glow": Color(0.910, 0.451, 0.325), "sun_disc": Color(1.000, 0.741, 0.467), "cloud_lit": Color(0.388, 0.286, 0.380), "cloud_shade": Color(0.145, 0.173, 0.302), "cloud_edge": Color(0.706, 0.392, 0.396), "fog": Color(0.333, 0.329, 0.451), "sunlight": Color(0.769, 0.800, 1.000), "ambient": Color(0.616, 0.675, 0.875),
		"sunlight_energy": 0, "ambient_energy": 0.39, "glow_strength": 0.23, "star_visibility": 0.78},
	{"height": -5, "zenith": Color(0.067, 0.125, 0.255), "mid": Color(0.188, 0.224, 0.376), "horizon": Color(0.588, 0.373, 0.439), "horizon_sunward": Color(1.000, 0.573, 0.314), "sun_glow": Color(1.000, 0.388, 0.180), "sun_disc": Color(1.000, 0.902, 0.584), "cloud_lit": Color(0.537, 0.322, 0.408), "cloud_shade": Color(0.224, 0.212, 0.329), "cloud_edge": Color(1.000, 0.443, 0.216), "fog": Color(0.502, 0.404, 0.482), "sunlight": Color(1.000, 0.639, 0.518), "ambient": Color(0.690, 0.710, 0.859),
		"sunlight_energy": 0.02, "ambient_energy": 0.48, "glow_strength": 0.68, "star_visibility": 0.26},
	{"height": -1, "zenith": Color(0.149, 0.235, 0.392), "mid": Color(0.443, 0.376, 0.502), "horizon": Color(0.894, 0.541, 0.467), "horizon_sunward": Color(1.000, 0.698, 0.404), "sun_glow": Color(1.000, 0.502, 0.200), "sun_disc": Color(1.000, 0.961, 0.706), "cloud_lit": Color(0.792, 0.443, 0.447), "cloud_shade": Color(0.318, 0.259, 0.380), "cloud_edge": Color(1.000, 0.604, 0.278), "fog": Color(0.671, 0.506, 0.533), "sunlight": Color(1.000, 0.671, 0.439), "ambient": Color(0.827, 0.749, 0.831),
		"sunlight_energy": 0.16, "ambient_energy": 0.58, "glow_strength": 0.94, "star_visibility": 0.03},
	{"height": 3, "zenith": Color(0.435, 0.573, 0.678), "mid": Color(0.671, 0.710, 0.753), "horizon": Color(0.922, 0.663, 0.651), "horizon_sunward": Color(1.000, 0.757, 0.506), "sun_glow": Color(1.000, 0.616, 0.314), "sun_disc": Color(1.000, 0.996, 0.820), "cloud_lit": Color(0.906, 0.667, 0.659), "cloud_shade": Color(0.576, 0.549, 0.675), "cloud_edge": Color(1.000, 0.765, 0.557), "fog": Color(0.784, 0.675, 0.690), "sunlight": Color(1.000, 0.757, 0.522), "ambient": Color(0.878, 0.816, 0.855),
		"sunlight_energy": 0.48, "ambient_energy": 0.71, "glow_strength": 0.85, "star_visibility": 0},
	{"height": 8, "zenith": Color(0.278, 0.494, 0.678), "mid": Color(0.557, 0.694, 0.804), "horizon": Color(0.953, 0.761, 0.663), "horizon_sunward": Color(1.000, 0.878, 0.635), "sun_glow": Color(1.000, 0.714, 0.376), "sun_disc": Color(1.000, 1.000, 0.878), "cloud_lit": Color(1.000, 0.859, 0.694), "cloud_shade": Color(0.537, 0.557, 0.663), "cloud_edge": Color(1.000, 0.906, 0.733), "fog": Color(0.820, 0.729, 0.710), "sunlight": Color(1.000, 0.843, 0.620), "ambient": Color(0.847, 0.835, 0.894),
		"sunlight_energy": 0.76, "ambient_energy": 0.78, "glow_strength": 0.65, "star_visibility": 0},
	{"height": 18, "zenith": Color(0.125, 0.349, 0.576), "mid": Color(0.380, 0.576, 0.776), "horizon": Color(0.733, 0.820, 0.898), "horizon_sunward": Color(1.000, 0.902, 0.776), "sun_glow": Color(1.000, 0.827, 0.596), "sun_disc": Color(1.000, 1.000, 0.949), "cloud_lit": Color(1.000, 0.945, 0.855), "cloud_shade": Color(0.455, 0.522, 0.651), "cloud_edge": Color(1.000, 0.949, 0.827), "fog": Color(0.737, 0.788, 0.843), "sunlight": Color(1.000, 0.886, 0.733), "ambient": Color(0.796, 0.863, 0.957),
		"sunlight_energy": 1, "ambient_energy": 0.86, "glow_strength": 0.53, "star_visibility": 0},
	{"height": 45, "zenith": Color(0.063, 0.267, 0.482), "mid": Color(0.192, 0.416, 0.647), "horizon": Color(0.725, 0.851, 0.969), "horizon_sunward": Color(0.878, 0.925, 1.000), "sun_glow": Color(1.000, 0.918, 0.820), "sun_disc": Color(1.000, 1.000, 1.000), "cloud_lit": Color(1.000, 0.965, 0.902), "cloud_shade": Color(0.384, 0.490, 0.651), "cloud_edge": Color(1.000, 1.000, 1.000), "fog": Color(0.714, 0.816, 0.914), "sunlight": Color(1.000, 0.953, 0.875), "ambient": Color(0.753, 0.851, 1.000),
		"sunlight_energy": 1.18, "ambient_energy": 0.92, "glow_strength": 0.4, "star_visibility": 0},
]

# The full moon's light on the ground.
const MOONLIGHT := {"colour": Color(0.745, 0.855, 1.000), "energy": 0.24}

# What a sky wholly clouded over turns to by day, and how much sunlight it leaves.
const OVERCAST := {"zenith": Color(0.384, 0.459, 0.549), "mid": Color(0.541, 0.596, 0.671), "horizon": Color(0.800, 0.820, 0.847), "cloud_lit": Color(0.820, 0.835, 0.859), "cloud_shade": Color(0.396, 0.439, 0.529), "fog": Color(0.643, 0.690, 0.737)}
const OVERCAST_SUNLIGHT := 0.23
