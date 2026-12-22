// Trunks and limbs: a painted bark that tiles up and round, with moss on the
// foot where it is damp. Shares the levels of detail with the leaves.
shader_type spatial;
render_mode cull_back;
#include "res://assets/materials/scenery.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 moss : source_color = vec3(0.27, 0.31, 0.15);

const float FOOT_DEPTH = 0.9;
// No trunk's lowest ring reaches higher than this, and its next one is above.
const float FOOT_RING = 0.24;

varying float height_up;

void vertex() {
	lod_share = level_share(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, PROJECTION_MATRIX[3][3] > 0.5);
	instance_tint = INSTANCE_CUSTOM.rgb;
	height_up = VERTEX.y;
	// The foot's lowest ring is drawn on down into the ground, so a trunk on a
	// slope shows no gap under its downhill side.
	if (VERTEX.y < FOOT_RING) {
		VERTEX.y -= FOOT_DEPTH;
	}
	if (lod_share == 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (!level_keeps(lod_share, FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = texture(picture, UV).rgb;
	float light = dot(c, vec3(0.333));
	float damp = smoothstep(1.6, 0.0, height_up + light * 3.0) * 0.7;
	ALBEDO = mix(c, moss * (0.6 + light * 1.6), damp) * instance_tint;
	NORMAL_MAP = texture(bumps, UV).xyz;
	NORMAL_MAP_DEPTH = 1.1;
	// The foot of a trunk sits in its own shade.
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.7, height_up)) * COLOR.b;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
