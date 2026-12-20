shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// A campfire's flames on one upright card that always turns to the eye
// (ZoneDressing.add_flame). Tongues rise and break up: value noise climbing the
// card, cut to a narrowing shape. Drawn only.

uniform vec3 core_color : source_color = vec3(1.0, 0.70, 0.24);
uniform vec3 edge_color : source_color = vec3(0.92, 0.26, 0.05);
uniform float energy = 1.7;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying float phase;

void vertex() {
	// Turned about the upright only; the node's own size is kept.
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - at;
	vec3 side = normalize(vec3(to_eye.z, 0.0001, -to_eye.x));
	side.y = 0.0;
	mat4 turned = mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)), 0.0), vec4(at, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
	phase = fract(at.x * 0.37 + at.z * 0.71) * 40.0;
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * 1.15 + phase;
	// The whole flame sways more the higher it is.
	float x = (UV.x - 0.5) * 2.0 + (noise(vec2(t * 0.9, up * 1.6)) - 0.5) * 0.9 * up;
	float lick = noise(vec2(x * 2.6 + phase, up * 2.2 - t * 2.1)) * 0.62
		+ noise(vec2(x * 5.4 - phase, up * 4.6 - t * 3.4)) * 0.38;
	// Wide at the logs, drawn to a point; the foot rounds off.
	float shape = 1.0 - abs(x) / mix(0.78, 0.16, pow(up, 0.8));
	float heat = shape * 0.95 + lick * 0.95 - up * 0.82 - 0.34;
	heat *= smoothstep(0.0, 0.12, up);
	float body = smoothstep(0.02, 0.16, heat);
	ALBEDO = mix(edge_color, core_color, smoothstep(0.1, 0.5, heat)) * energy;
	ALPHA = body * 0.92;
	if (ALPHA < 0.01) {
		discard;
	}
}
