// Water (scripts/zone/zone_water.gd): a surface whose colour and
// clearness follow how deep the ground lies under it, read from the depth
// buffer, so the shallows show the bed and the middle is dark; small ripples
// move the highlights. No texture: the ripples are sums of sines on the world
// position, so every client draws the same water. On a river each vertex
// carries the current (UV2, world x/z in metres a second) and the ripples
// drift down it: two copies of the pattern, each carried for one period and
// then started again, blended so neither one's restart shows. Still water
// carries none, and its ripples are as they were.
//
// Foam where a river's water is broken (the foot of a chute, its mouth):
// spots handed over by zone_water.gd, each fading from its centre, broken up
// by a pattern of value noise on the world position (a hash, so every client
// draws the same foam) that drifts down the current with the ripples. Lit by
// the scene like the water, so it darkens at night.
//
// The same sheet is drawn from below for a camera under it (its back face): a
// swimmer looking up sees a bright window of sky overhead, about fifty degrees
// wide, and round it the surface mirroring the dark water under it, as still
// water does. The ripples shake the window's rim.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow_color : source_color = vec3(0.24, 0.42, 0.40);
uniform vec3 deep_color : source_color = vec3(0.04, 0.12, 0.16);
// Metres of water over the bed at which the colour is fully the deep one.
uniform float deep_at = 5.0;
// Metres over which the water fades in at the shore.
uniform float shore_fade = 0.35;
uniform float ripple_height = 0.07;
// From below: the sky's light through the surface, and the surface where it
// mirrors the depths instead.
uniform vec3 under_window_color : source_color = vec3(0.50, 0.80, 0.82);
uniform vec3 under_mirror_color : source_color = vec3(0.03, 0.11, 0.14);
// How bright the sky over the water is: 1 by day, little at night. The
// underside is lit by nothing in the scene (the sun is on its far side), so
// scripts/zone/zone_water.gd sets this from the game's clock.
uniform float under_light = 1.0;

// How long one copy of a river's ripples drifts before it starts again, s.
uniform float flow_period = 3.0;

// Foam (scripts/zone/zone_water.gd foam_spots): each spot's world x/z and the
// way the water runs there (x, y, then the direction's x, y), and its shape:
// how far it reaches downstream and upstream, metres, and its strength, 0 to 1.
// FOAM_SPOTS must match ZoneWater.FOAM_SPOTS.
#define FOAM_SPOTS 16
uniform vec4 foam_spot[FOAM_SPOTS];
uniform vec4 foam_shape[FOAM_SPOTS];
uniform int foam_count = 0;
uniform vec3 foam_color : source_color = vec3(0.82, 0.86, 0.85);
// How much of a spot's strength turns to foam at its heart (1: all of it, a
// solid sheet), the size of the bubbles' pattern, metres, and how much longer
// its patches run down the current than across it.
uniform float foam_cover = 0.72;
uniform float foam_scale = 0.8;
uniform float foam_streak = 2.6;

varying vec3 world_pos;
varying vec2 flow;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = UV2;
}

// The slope of the ripples at a point: two crossing trains of small waves.
vec2 ripple_slope(vec2 p, float t) {
	// Five trains of unlike length and heading: no two line up, so the
	// highlights never fall into a grid.
	vec2 s = vec2(0.0);
	s += vec2(0.81, 0.59) * cos(dot(p, vec2(0.81, 0.59)) * 0.83 + t * 0.9);
	s += vec2(-0.37, 0.93) * cos(dot(p, vec2(-0.37, 0.93)) * 1.37 + t * 1.3) * 0.7;
	s += vec2(0.26, -0.97) * cos(dot(p, vec2(0.26, -0.97)) * 2.11 - t * 1.7) * 0.5;
	s += vec2(-0.92, -0.39) * cos(dot(p, vec2(-0.92, -0.39)) * 3.47 + t * 2.3) * 0.3;
	s += vec2(0.55, 0.83) * cos(dot(p, vec2(0.55, 0.83)) * 5.9 - t * 3.1) * 0.18;
	return s;
}

// How much foam a world x/z point has before the pattern breaks it up: the
// strongest spot's, fading smoothly to nothing at its reach. ZoneWater's
// foam_weight() is the same sum, written out again for the tools.
float foam_weight(vec2 p) {
	float best = 0.0;
	for (int k = 0; k < FOAM_SPOTS; k++) {
		if (k >= foam_count) {
			break;
		}
		vec2 d = p - foam_spot[k].xy;
		float reach = dot(d, foam_spot[k].zw) >= 0.0 ? foam_shape[k].x : foam_shape[k].y;
		float t = clamp(length(d) / reach, 0.0, 1.0);
		best = max(best, foam_shape[k].z * (1.0 - smoothstep(0.0, 1.0, t)));
	}
	return best;
}

// Value noise: a hash on a grid, blended smoothly between its points. 0 to 1.
float foam_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
float foam_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(foam_hash(i), foam_hash(i + vec2(1.0, 0.0)), u.x),
		mix(foam_hash(i + vec2(0.0, 1.0)), foam_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
// The bubbles: two sizes of noise, churning slowly where they stand, their
// patches drawn out along the current `dir` (a unit vector) into streaks.
float foam_pattern(vec2 p, vec2 dir, float t) {
	vec2 q = vec2(dot(p, dir) / foam_streak, dot(p, vec2(-dir.y, dir.x))) / foam_scale;
	return 0.62 * foam_noise(q + vec2(t * 0.11, -t * 0.07))
		+ 0.38 * foam_noise(q * 2.7 + vec2(31.0 - t * 0.19, 17.0 + t * 0.13));
}

void fragment() {
	vec3 view_dir = normalize(VERTEX);
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// The ripples carried down a river's current (none on still water).
	float phase_a = fract(TIME / flow_period);
	float phase_b = fract(TIME / flow_period + 0.5);
	vec2 slope_a = ripple_slope(world_pos.xz - flow * phase_a * flow_period, TIME);
	vec2 slope_b = ripple_slope(world_pos.xz - flow * phase_b * flow_period, TIME);
	float weight_a = 1.0 - abs(1.0 - 2.0 * phase_a);
	vec2 slope = (slope_a * weight_a + slope_b * (1.0 - weight_a)) * ripple_height;

	if (!FRONT_FACING) {
		// Seen from under the water. How nearly straight up the eye looks at
		// this pixel, 1 overhead; light from above only gets through within
		// about 49 degrees of that (0.66), and past it the surface is a
		// mirror of what lies below. The ripples tilt the surface, which
		// moves the rim to and fro and puts moving light in the window.
		float up = abs(dot(view_dir, up_view));
		float tilt = (slope.x * 0.7 + slope.y) * 0.5;
		float window = smoothstep(0.60, 0.72, up + tilt);
		// Brightest straight overhead, and brighter where a ripple leans
		// toward the eye.
		float shimmer = mix(0.85, 1.1, smoothstep(0.72, 1.0, up)) + tilt * 5.0;
		ALBEDO = vec3(0.0);
		EMISSION = mix(under_mirror_color, under_window_color * shimmer, window) * under_light;
		ALPHA = mix(0.94, 0.62, window);
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		SPECULAR = 0.0;
	} else {
		// How far the ground behind this pixel lies under the surface, along
		// the view ray, then as a depth straight down.
		float raw = texture(depth_texture, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
		behind.xyz /= behind.w;
		float through = max(VERTEX.z - behind.z, 0.0);
		float below = through * abs(dot(view_dir, up_view));

		float deep = clamp(below / deep_at, 0.0, 1.0);
		ALBEDO = mix(shallow_color, deep_color, deep);
		// Clear at the very edge, then mostly hiding the bed as it deepens.
		ALPHA = smoothstep(0.0, shore_fade, below) * mix(0.55, 0.93, deep);

		vec3 n_world = normalize(vec3(-slope.x, 1.0, -slope.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
		ROUGHNESS = 0.08;
		METALLIC = 0.0;
		SPECULAR = 0.6;

		// Foam: where the pattern, carried down the current as the ripples
		// are, passes a threshold the spot's weight lowers. It hides the
		// water under it and is rough, and keeps the shore's fade.
		float weight = foam_weight(world_pos.xz);
		if (weight > 0.001) {
			// Still water (a lake's cells near a mouth) has no current to
			// draw its patches out along.
			vec2 dir = length(flow) > 0.01 ? normalize(flow) : vec2(1.0, 0.0);
			float n_a = foam_pattern(world_pos.xz - flow * phase_a * flow_period, dir, TIME);
			float n_b = foam_pattern(world_pos.xz - flow * phase_b * flow_period, dir, TIME);
			float n = n_a * weight_a + n_b * (1.0 - weight_a);
			float edge = 1.0 - weight * foam_cover;
			float foam = smoothstep(edge, edge + 0.12, n) * smoothstep(0.0, 0.15, weight);
			ALBEDO = mix(ALBEDO, foam_color, foam);
			ALPHA = mix(ALPHA, 0.95 * smoothstep(0.0, shore_fade, below), foam);
			ROUGHNESS = mix(ROUGHNESS, 0.75, foam);
			SPECULAR = mix(SPECULAR, 0.2, foam);
		}
	}
}
