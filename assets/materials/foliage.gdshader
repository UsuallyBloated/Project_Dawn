// Leaves, needles, grass and flowers: flat cards cut out by their picture's
// alpha, moved by the wind, lit softly on both sides. The models' vertex
// colour says how (tools/install_scenery_models.py): red how far a point sways,
// green its spray's own beat, blue how open to the sky it is.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://assets/materials/scenery.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brightness = 1.0;
uniform float cut = 0.5;
// Metres the tips lean and flutter in a gust.
uniform float lean = 0.18;
uniform float flutter = 0.05;
uniform float glow_through = 0.35;
// Metres over the ground in which a plant's foot breaks up into single stems,
// so its cards do not end in a straight cut. 0 for what grows on a limb.
uniform float foot = 0.0;

varying float height_up;

void vertex() {
	height_up = VERTEX.y;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	lod_share = level_share(origin, eye, PROJECTION_MATRIX[3][3] > 0.5);
	instance_tint = INSTANCE_CUSTOM.rgb;
	if (lod_share == 0.0) {
		// Not this level's: every corner in one point draws nothing.
		VERTEX = vec3(0.0);
	} else {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 push = wind_at(world, COLOR.r, COLOR.g, lean, flutter);
		// Into the model's own space: its turn undone, and its size.
		mat3 turn = mat3(MODEL_MATRIX);
		VERTEX += (push * turn) / vec3(dot(turn[0], turn[0]), dot(turn[1], turn[1]), dot(turn[2], turn[2]));
	}
}

void fragment() {
	if (!level_keeps(lod_share, FRAGCOORD.xy)) {
		discard;
	}
	vec4 c = texture(picture, UV);
	// A leaf's alpha thins as its picture shrinks: hold its area.
	vec2 px = UV * vec2(textureSize(picture, 0));
	float level = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(c.a * (1.0 + level * 0.10), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	if (foot > 0.0 && height_up < foot) {
		// Each stem, a few pixels of the picture wide, starts at its own height.
		float stem = fract(sin(floor(px.x / 5.0) * 12.9898) * 43758.5453);
		if (height_up < foot * stem) {
			discard;
		}
	}
	float open = COLOR.b;
	// The sprays differ a little among themselves.
	vec3 own = mix(vec3(0.93, 0.97, 0.90), vec3(1.07, 1.03, 1.0), COLOR.g);
	ALBEDO = c.rgb * brightness * instance_tint * own * mix(0.55, 1.0, open);
	// The models' normals point out of the crown on both faces of a card.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * glow_through * open;
	AO = open;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
}
