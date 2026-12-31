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
// The ripples (ripple_slopes) are eight trains of small waves, 0.6 to 9 m
// long, running with the wind: the longer ones within about 20 degrees of
// it, the short chop more widely. A slow warp of the position bends their
// crests; each longer train is strong in places of its own, so which of them
// leads changes from one stretch to the next; and the chop gathers in patches
// that drift with the wind, with calm water between; so no stretch of water
// repeats another. A train too small on screen
// to draw (a few pixels to a wave) fades out instead of breaking into bands,
// and the tilt it would have given turns into roughness, so far water is
// smooth with a soft glint.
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
//
// The light the water takes from the sky, and the sky it mirrors, are worked out
// here from the sky's own gradient and not by the engine (ambient_light_disabled).
// Where walls and ground throw light back (the High graphics quality,
// scripts/zone/zone_light.gd) the engine would blur the mirror to one colour, or
// light the water by what lies under it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx, ambient_light_disabled;

#include "res://assets/materials/sky_gradient.gdshaderinc"

// The painter's shade colour as light, which with the sky's own fills what the
// sun does not reach (scripts/zone/zone_water.gd copies it from the scene, where
// each has half).
uniform vec3 shade_light = vec3(0.10, 0.13, 0.18);

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow_color : source_color = vec3(0.24, 0.42, 0.40);
uniform vec3 deep_color : source_color = vec3(0.04, 0.12, 0.16);
// Metres of water over the bed at which the colour is fully the deep one.
uniform float deep_at = 5.0;
// Metres over which the water fades in at the shore.
uniform float shore_fade = 0.35;
uniform float ripple_height = 0.07;
// How glossy the water is where every ripple is drawn; how many radians of a
// wave per pixel start and finish its fade (at about pi a wave has two pixels
// and can only draw as bands); how much of a faded wave's tilt is kept as
// roughness (1: all of it).
uniform float ripple_roughness = 0.08;
uniform float ripple_fade_start = 0.6;
uniform float ripple_fade_end = 1.9;
uniform float lost_ripple_roughness = 1.0;
// The way the wind blows (world x/z) and how fast the patches of short ripples
// drift with it, m/s (the ripples run with the wind too, the longer ones
// within about 20 degrees of it, the short chop more widely); the patches'
// size, and the size of the places where each longer train is stronger or
// weaker, metres; the short ripples' strength in the calmest patch and in the
// roughest; how far the warp bends the crests at most, metres, and over what
// distance.
uniform vec2 wind = vec2(0.6, -0.8);
uniform float gust_speed = 1.2;
uniform float patch_size = 38.0;
uniform float strength_size = 160.0;
uniform float calm_strength = 0.2;
uniform float rough_strength = 1.3;
uniform float bend = 5.0;
uniform float bend_size = 55.0;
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
// The light that falls on the water from all round.
varying flat vec3 from_all_round;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = UV2;
	const float S = 0.7071068;
	vec3 sky_over = 0.4 * sky_light(vec3(0.0, 1.0, 0.0)) + 0.15 * (sky_light(vec3(S, S, 0.0))
		+ sky_light(vec3(-S, S, 0.0)) + sky_light(vec3(0.0, S, S)) + sky_light(vec3(0.0, S, -S)));
	from_all_round = 0.5 * (sky_over + shade_light);
}

// What of the sky a glossy surface throws back to the eye: the engine's own sums
// for light from all round (its fit of the surface's part in it is Lazarov's).
vec3 mirrored_sky(vec3 n, vec3 to_eye, float roughness, float specular) {
	vec3 back = mix(reflect(-to_eye, n), n, roughness * roughness);
	float horizon = min(1.0 + dot(back, n), 1.0);
	vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float a004 = min(r.x * r.x, exp2(-9.28 * clamp(dot(n, to_eye), 0.0, 1.0))) * r.x + r.y;
	vec2 part = vec2(-1.04, 1.04) * a004 + r.zw;
	float head_on = 0.16 * specular * specular;
	return sky_light(normalize(back)) * horizon * horizon * (part.x * head_on + part.y * clamp(50.0 * head_on, 0.0, 1.0));
}

// Value noise: a hash on a grid, blended smoothly between its points. 0 to 1.
// The ripples' patches and the foam's bubbles draw on it.
float water_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
float water_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(water_hash(i), water_hash(i + vec2(1.0, 0.0)), u.x),
		mix(water_hash(i + vec2(0.0, 1.0)), water_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Gradient noise: a slope of random heading at each grid point, blended with
// the quintic, so the noise's own slope changes with no crease at the grid's
// lines. About -0.7 to 0.7. The warp that bends the crests draws on it: with
// value noise there (blended with the cubic) a crest kinked wherever it
// crossed a grid line, and the kinks lined up into visible seams.
vec2 water_heading_at(vec2 c) {
	float a = 6.2831853 * water_hash(c + vec2(19.0, 47.0));
	return vec2(cos(a), sin(a));
}
float water_gradient_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(water_heading_at(i), f);
	float b = dot(water_heading_at(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(water_heading_at(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(water_heading_at(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// A pattern `size` metres across, where one pixel spans `px` metres, fades to
// `mean` before it is small enough on screen to break into specks.
float fade_to_mean(float v, float mean, float size, float px) {
	return mix(v, mean, smoothstep(0.15, 0.5, px / size));
}

// How strong one of the longer trains is at p: a field of patches of its own,
// `size` metres across, `seed` setting it apart from the others'. 0.4 to 1.4,
// its average where the patches are too small on screen to draw.
float long_strength(vec2 p, float size, vec2 seed, float px) {
	float n = fade_to_mean(water_noise(p / size + seed), 0.5, size, px);
	return mix(0.4, 1.4, smoothstep(0.2, 0.8, n));
}

// v turned by the angle whose cosine and sine are r.
vec2 turn(vec2 v, vec2 r) {
	return vec2(v.x * r.x - v.y * r.y, v.x * r.y + v.y * r.x);
}

// One train of ripples, added to the slopes at a river's two copies of the
// position, pa and pb (still water's two are the same point): heading d, k
// radians a metre, w radians a second, phi where it starts, a its slope. It
// fades by how many radians of it one pixel spans (dpx, dpy: how far the
// position moves to the next pixel across and down), and the share of its
// tilt's variance the fading took goes into `lost`.
void add_train(vec2 pa, vec2 pb, vec2 d, float k, float w, float phi, float a, float t,
		vec2 dpx, vec2 dpy, inout vec2 sa, inout vec2 sb, inout float lost) {
	float per_px = k * length(vec2(dot(dpx, d), dot(dpy, d)));
	float keep = 1.0 - smoothstep(ripple_fade_start, ripple_fade_end, per_px);
	sa += d * (a * keep * cos(k * dot(pa, d) + w * t + phi));
	sb += d * (a * keep * cos(k * dot(pb, d) + w * t + phi));
	lost += a * a * (1.0 - keep * keep);
}

// The ripples' slopes at a river's two copies of the position (pa, pb), and
// the variance of the slope their fading took away (lost, before
// ripple_height). `here` is the position itself, for what stays where it is
// while a river's ripples drift through it: the bends and the patches.
void ripple_slopes(vec2 pa, vec2 pb, vec2 here, float t, vec2 dpx, vec2 dpy,
		out vec2 sa, out vec2 sb, out float lost) {
	float px = max(length(dpx), length(dpy));
	vec2 wd = normalize(wind);
	vec2 drift = wd * gust_speed * t;
	// The bend: a slow warp of the position, a few metres either way, so no
	// crest runs straight for long.
	vec2 warp = vec2(water_gradient_noise(here / bend_size),
		water_gradient_noise(here / bend_size + vec2(23.0, 71.0))) * bend;
	vec2 qa = pa + warp;
	vec2 qb = pb + warp;
	// Where the short ripples gather: patches drifting with the wind, with
	// calm water between them.
	float gust = fade_to_mean(water_noise((here - drift) / patch_size + vec2(57.0, 13.0)),
		0.5, patch_size, px);
	float chop = mix(calm_strength, rough_strength, smoothstep(0.25, 0.75, gust));
	// Each longer train strong in places of its own, drifting slowly, so which
	// of them leads changes from one stretch of water to the next.
	vec2 slow = here - drift * 0.4;
	float s1 = long_strength(slow, strength_size, vec2(91.0, 37.0), px);
	float s2 = long_strength(slow, strength_size * 0.78, vec2(13.0, 59.0), px);
	float s3 = long_strength(slow, strength_size * 1.27, vec2(71.0, 5.0), px);
	// Eight trains, 8.8 m down to 0.6 m long (each about 1.47 times the next,
	// so no two keep in step), each headed off the wind by its turn (the
	// cosine and sine of the angle: the three longer ones within 22 degrees,
	// the chop out to 85) and running at the speed of a wave its length in a
	// slow world, downwind, all but the shortest.
	sa = vec2(0.0);
	sb = vec2(0.0);
	lost = 0.0;
	add_train(qa, qb, turn(wd, vec2(0.927, -0.375)), 0.71, -1.07, 0.0, 0.80 * s1, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.951, 0.309)), 1.04, -1.29, 1.7, 0.68 * s2, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.996, -0.087)), 1.53, -1.57, 4.2, 0.56 * s3, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.574, 0.819)), 2.25, -1.90, 2.9, 0.44 * chop, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.500, -0.866)), 3.31, -2.30, 5.5, 0.34 * chop, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.866, 0.500)), 4.87, -2.79, 0.8, 0.26 * chop, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.819, -0.574)), 7.15, -3.38, 3.6, 0.19 * chop, t, dpx, dpy, sa, sb, lost);
	add_train(qa, qb, turn(wd, vec2(0.087, 0.996)), 10.5, 4.10, 2.2, 0.145 * chop, t, dpx, dpy, sa, sb, lost);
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

// The bubbles: two sizes of noise, churning slowly where they stand, their
// patches drawn out along the current `dir` (a unit vector) into streaks.
float foam_pattern(vec2 p, vec2 dir, float t) {
	vec2 q = vec2(dot(p, dir) / foam_streak, dot(p, vec2(-dir.y, dir.x))) / foam_scale;
	return 0.62 * water_noise(q + vec2(t * 0.11, -t * 0.07))
		+ 0.38 * water_noise(q * 2.7 + vec2(31.0 - t * 0.19, 17.0 + t * 0.13));
}

void fragment() {
	vec3 view_dir = normalize(VERTEX);
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// How far the world position moves from this pixel to the next one across
	// and down: ripples too small on screen fade by it. Taken here, before any
	// branch, as screen derivatives must be.
	vec2 dpx = dFdx(world_pos.xz);
	vec2 dpy = dFdy(world_pos.xz);
	// The ripples carried down a river's current (none on still water).
	float phase_a = fract(TIME / flow_period);
	float phase_b = fract(TIME / flow_period + 0.5);
	vec2 slope_a;
	vec2 slope_b;
	float lost;
	ripple_slopes(world_pos.xz - flow * phase_a * flow_period,
		world_pos.xz - flow * phase_b * flow_period, world_pos.xz, TIME, dpx, dpy,
		slope_a, slope_b, lost);
	float weight_a = 1.0 - abs(1.0 - 2.0 * phase_a);
	vec2 slope = (slope_a * weight_a + slope_b * (1.0 - weight_a)) * ripple_height;
	// The tilt the faded ripples would have given, kept as roughness (a GGX
	// alpha squared is about the variance of the slopes it stands for): water
	// too far off to draw its ripples still scatters the light they would.
	float alpha = ripple_roughness * ripple_roughness;
	float alpha_sq = alpha * alpha
		+ lost_ripple_roughness * 0.5 * lost * ripple_height * ripple_height;
	float surface_roughness = sqrt(sqrt(alpha_sq));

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
		ROUGHNESS = surface_roughness;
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
		EMISSION = ALBEDO * from_all_round
			+ mirrored_sky(n_world, normalize(CAMERA_POSITION_WORLD - world_pos), ROUGHNESS, SPECULAR);
	}
}
