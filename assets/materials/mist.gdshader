// The mist that lies along the ground (scripts/zone/zone_mist.gd): the engine's
// volumetric fog, which lamps and sunbeams light up, given a depth here so it is
// thick at the ground and gone a few metres over it. Fog of one thickness
// everywhere fills the air to the sky: the far hills went the colour of the
// nearest lamp and ended in a hard line against the clear sky.
//
// Run once for each cell of the engine's fog, so it costs what the fog's
// fineness is and not what the screen is.
shader_type fog;

// The height of the ground, or of the water lying over it, in world metres: one
// texel to a corner of the terrain's grid.
uniform sampler2D floor_map : filter_linear, repeat_disable;
// The plate's side in metres, its middle at the world's own, and the corners along it.
uniform float zone_size = 4000.0;
uniform float corners = 401.0;
// How much of the light a metre of it takes, at the ground; and how far up it goes.
uniform float thickness = 0.0;
uniform float deep = 8.0;
// It lies in banks this many metres across, never thinner than `thinnest` of
// itself between them. They have drifted `drift` banks with the wind by now, which
// zone_mist.gd works out by the game's clock (TIME is each machine's own, and
// starts over every hour), and they repeat after `banks` of them.
uniform float bank_size = 46.0;
uniform float thinnest = 0.35;
uniform vec2 drift = vec2(0.0);
uniform float banks = 100.0;

// The engine keeps a cell's thickness as a whole number of these.
const float STEPS = 1024.0;

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hash2(vec2 p) {
	return hash3(vec3(p, 7.0));
}

// Value noise, 0 to 1, that comes round again after `period` of its squares.
float noise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, period);
	vec2 b = mod(i + 1.0, period);
	return mix(mix(hash2(a), hash2(vec2(b.x, a.y)), u.x),
		mix(hash2(vec2(a.x, b.y)), hash2(b), u.x), u.y);
}

void fog() {
	vec2 at = (WORLD_POSITION.xz / zone_size + 0.5) * (corners - 1.0);
	float ground = texture(floor_map, (at + 0.5) / corners).r;
	float up = (WORLD_POSITION.y - ground) / deep;
	// Under the ground counts as on it: a cell of the fog is metres across far
	// off, and its middle may be in a hillside whose top it covers.
	float lies = 1.0 - smoothstep(0.0, 1.0, up);
	vec2 q = WORLD_POSITION.xz / bank_size - drift;
	float bank = noise(q, banks) * 0.65 + noise(q * 2.3 + vec2(31.0, 17.0), round(banks * 2.3)) * 0.35;
	float d = thickness * lies * mix(thinnest, 1.0, smoothstep(0.25, 0.7, bank));
	// Whole steps with a throw of the dice for what is left over: the engine
	// cuts a thin mist down to the step below it, blue a step further than red,
	// which draws it as yellow shelves. (The last bit keeps a step from being
	// cut to the one below.) The engine's own smoothing over time hides the dice.
	float n = floor(d * STEPS + hash3(WORLD_POSITION * 7.31 + vec3(fract(TIME) * 61.0)));
	DENSITY = n > 0.5 ? (n + 0.05) / STEPS : 0.0;
	ALBEDO = vec3(1.0);
}
