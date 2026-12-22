// Boulders and crags: one painted stone over every rock, moss where the
// model's vertex colour (red) says it would grow, shade where it (blue) says
// the sky does not reach. Shares the levels of detail with the trees.
shader_type spatial;
render_mode cull_back;
#include "res://assets/materials/scenery.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 moss : source_color = vec3(0.30, 0.34, 0.16);
uniform float moss_most = 0.8;

void vertex() {
	lod_share = level_share(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, PROJECTION_MATRIX[3][3] > 0.5);
	instance_tint = INSTANCE_CUSTOM.rgb;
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
	float grown = smoothstep(0.35, 0.65, COLOR.r + (light - 0.25) * 0.9) * moss_most;
	ALBEDO = mix(c * instance_tint, moss * (0.55 + light * 1.8), grown) * mix(0.6, 1.0, COLOR.b);
	NORMAL_MAP = texture(bumps, UV).xyz;
	NORMAL_MAP_DEPTH = 1.0;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.93;
	SPECULAR = 0.15;
}
