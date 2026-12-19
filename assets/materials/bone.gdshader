// The bones and skeletons lying about: one painted sheet over every bone and
// rag. Shares the levels of detail with the trees.
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/materials/scenery.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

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
	ALBEDO = texture(picture, UV).rgb * instance_tint;
	ROUGHNESS = 0.93;
	SPECULAR = 0.15;
}
