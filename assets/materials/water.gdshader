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
	}
}
