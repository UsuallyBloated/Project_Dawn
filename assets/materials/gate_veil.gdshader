// The light that stands in the Wraith Gate and in the barrow's door
// (scripts/zone/zone_assets.gd SHEETS): a curtain of falling light, brighter
// than white where its folds meet so the world's glow blooms it. Unlit, and
// seen from both sides.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float energy = 2.0;

varying vec3 place;

// No sin of a big number here: a driver may work it out a little differently for
// the same corner seen from two cells, and the pattern then jumps between them.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = place.x + place.z;
	float t = TIME * 0.35;
	// Broad folds that sway, and fine threads that fall down them.
	float sway = (noise(vec2(place.y * 0.12, t)) - 0.5) * 1.6;
	float folds = noise(vec2(across * 0.55 + sway, t * 0.6));
	float threads = noise(vec2(across * 3.4 + sway * 2.0, place.y * 0.10 + t * 2.4));
	float sparks = smoothstep(0.80, 0.98, noise(vec2(across * 7.0 + sway * 3.0, place.y * 0.8 + t * 6.0)));
	float light = 0.10 + 0.34 * folds * folds + 0.30 * threads * threads + 0.8 * sparks * folds;
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	// Pale where it is bright, its own deep colour in the folds.
	ALBEDO = mix(tint * tint, mix(tint, vec3(1.0), 0.45), clamp(light * 1.6, 0.0, 1.0)) * light * energy;
}
