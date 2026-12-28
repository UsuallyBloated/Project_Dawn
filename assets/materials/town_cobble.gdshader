// Coldrun's cobbled streets, laid stone by stone in world space so the
// pattern never repeats: each stone is a cell of a jittered grid (a Voronoi
// pattern) whose size, shape, colour and wear come from a hash of the cell,
// over broad noise for dirt, wear and damp, and a slow warp so no row runs
// straight for long. Faces that do not look up (a paving slab's edge, a
// step's riser) keep the painted texture by their UVs.
//
// Far away a stone is smaller than a pixel, and drawing it there only
// flickers, so the stones fade into their average colour as the screen
// footprint of one grows (and their bump with them).
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// The size of one stone (metres) and how far its corners wander.
uniform float stone_size = 0.21;
uniform float jitter = 0.66;
// How high a stone stands over the joints (metres) and how wide the joint.
uniform float dome_height = 0.018;
uniform float joint_width = 0.022;
// How round a stone's corners are (larger is sharper).
uniform float corner_round = 22.0;

varying vec3 world_pos;
varying vec3 world_normal;

// A hash of two integers to two floats in [0, 1) (Jarzynski and Olano's
// pcg2d): no sine, so it holds at the town's kilometre coordinates.
uvec2 pcg2d(uvec2 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return v;
}

vec2 hash2(ivec2 c) {
	return vec2(pcg2d(uvec2(c))) * (1.0 / 4294967296.0);
}

float hash1(ivec2 c) {
	return float(pcg2d(uvec2(c) + uvec2(7919u, 104729u)).x) * (1.0 / 4294967296.0);
}

// Gradient noise in [-1, 1], for the broad variation and the grain.
float gnoise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 g00 = hash2(i) * 2.0 - 1.0;
	vec2 g10 = hash2(i + ivec2(1, 0)) * 2.0 - 1.0;
	vec2 g01 = hash2(i + ivec2(0, 1)) * 2.0 - 1.0;
	vec2 g11 = hash2(i + ivec2(1, 1)) * 2.0 - 1.0;
	float a = dot(g00, f);
	float b = dot(g10, f - vec2(1.0, 0.0));
	float c = dot(g01, f - vec2(0.0, 1.0));
	float d = dot(g11, f - vec2(1.0, 1.0));
	return 1.4 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	return 0.55 * gnoise(p) + 0.3 * gnoise(p * 2.03 + 17.1) + 0.15 * gnoise(p * 4.1 - 9.3);
}

// The stone under p (in stone units): the distance to its joints, softened
// at the corners (a smooth minimum over the edges, so stones come out
// rounded, not cut glass), the way out to the nearest joint, and its cell.
void stones(vec2 p, out float edge, out vec2 edge_dir, out ivec2 cell, out vec2 to_centre) {
	ivec2 n = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 mr = vec2(0.0);
	ivec2 mc = n;
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 g = ivec2(i, j);
			vec2 o = hash2(n + g) * jitter + 0.5 * (1.0 - jitter);
			vec2 r = vec2(g) + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mc = n + g;
			}
		}
	}
	float sum = 0.0;
	float me = 8.0;
	vec2 dir = vec2(0.0, 1.0);
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			ivec2 g = ivec2(i, j);
			vec2 o = hash2(n + g) * jitter + 0.5 * (1.0 - jitter);
			vec2 r = vec2(g) + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				vec2 en = normalize(r - mr);
				float d = dot(0.5 * (mr + r), en);
				sum += exp(-corner_round * d);
				if (d < me) {
					me = d;
					dir = en;
				}
			}
		}
	}
	// A smooth minimum lies under the true one by up to log(count) / k; add
	// back about what three joints near a corner take, so the rounding eats
	// the corners and not the whole stone.
	edge = (-log(max(sum, 1e-6)) + log(3.0)) / corner_round;
	edge_dir = dir;
	cell = mc;
	to_centre = mr;
}

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

// The colour of a stone from its hash (sRGB): mostly grey granite, some
// brown, a few dark and a rare reddish one, each lighter or darker on its own.
vec3 stone_colour(ivec2 cell) {
	float k = hash1(cell);
	float shade = hash2(cell + ivec2(31, 57)).x;
	vec3 c = vec3(0.53, 0.51, 0.47);
	if (k < 0.22) {
		c = vec3(0.55, 0.48, 0.40);
	} else if (k < 0.32) {
		c = vec3(0.37, 0.36, 0.35);
	} else if (k < 0.35) {
		c = vec3(0.57, 0.43, 0.37);
	} else if (k < 0.5) {
		c = vec3(0.6, 0.59, 0.56);
	}
	return c * (0.8 + 0.34 * shade);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 painted = texture(albedo_tex, UV).rgb;
	float up = smoothstep(0.55, 0.8, world_normal.y);

	vec2 w = world_pos.xz;
	// Broad noise: dirt and damp in the low places of the noise, worn and
	// pale where it is high, and a slow warp that bends the rows.
	float broad = fbm(w * 0.09);
	float mid = fbm(w * 0.37 + 40.0);
	vec2 warp = vec2(gnoise(w * 0.05 + 3.0), gnoise(w * 0.05 - 11.0)) * 1.2;
	// One stone size throughout: a size that changes with position would
	// scale the whole kilometre-sized coordinate with it, and the pattern
	// would spiral round the world's origin. The jitter varies the stones.
	float size = stone_size;
	vec2 p = (w + warp) / size;

	float edge;
	vec2 edge_dir;
	ivec2 cell;
	vec2 to_centre;
	stones(p, edge, edge_dir, cell, to_centre);

	// Each joint is softened by how far its own distance changes across a
	// pixel, so a joint seen end-on stays sharp and one seen edge-on fades
	// (a blur by the pixel's size alone smears the stones into rings round
	// the viewer). Once a stone is smaller than a pixel the stones fade into
	// their average colour.
	float footprint = sqrt(length(dFdx(p)) * length(dFdy(p)));
	float near = 1.0 - smoothstep(0.45, 1.2, footprint);
	float blur = min(fwidth(edge), 0.5);

	float joint = joint_width / size;
	float bevel = 0.22;
	float in_stone = smoothstep(joint * 0.5 - blur, joint * 1.5 + blur, edge);
	// The stone's shoulder: it rises from the joint over `bevel` stone units.
	float shoulder = smoothstep(joint * 0.5 - blur, joint * 0.5 + bevel + blur, edge);
	float rc = length(to_centre);
	float dome = 1.0 - smoothstep(0.0, 0.75, rc);
	float grain = gnoise(p * 3.7 + vec2(hash2(cell)) * 50.0);
	vec3 stone = stone_colour(cell) * (0.92 + 0.1 * grain) * (0.86 + 0.18 * shoulder);
	vec3 mortar = vec3(0.3, 0.27, 0.22) * (0.85 + 0.3 * mid);
	vec3 near_col = mix(mortar, stone, in_stone);
	// The stones' own average (about seven parts stone to three of joint),
	// broken up so a far street is not one flat colour.
	vec3 far_col = vec3(0.43, 0.41, 0.37) * (0.9 + 0.12 * mid + 0.07 * gnoise(w * 1.7));
	vec3 col = mix(far_col, near_col, near);

	// Damp and dirt where the broad noise is low, wear where it is high.
	col *= 1.0 - 0.22 * smoothstep(-0.1, -0.6, broad);
	col *= 1.0 + 0.08 * smoothstep(0.2, 0.7, broad);
	col = mix(col, col * vec3(0.93, 0.9, 0.84), 0.5 * smoothstep(0.1, 0.6, mid));

	ALBEDO = mix(painted, to_linear(col), up);
	ROUGHNESS = mix(0.9, 0.84 - 0.18 * smoothstep(-0.2, -0.6, broad), up);
	SPECULAR = 0.25;

	// The normal, worked out from the stone's own shape (no screen
	// derivatives, which shimmer): the shoulder falls toward the nearest
	// joint and the crown away from the stone's middle. `to_centre` points
	// from here to the middle, `edge_dir` from here toward the joint.
	float ds = 1.0 - abs(2.0 * shoulder - 1.0);
	vec2 slope = -edge_dir * ds * (1.4 / bevel) * 0.5
			+ normalize(to_centre + vec2(1e-5)) * 0.35 * (1.0 - dome) * in_stone;
	slope *= dome_height / size * 8.0 * near * up;
	// p runs along world x and z (the warp bends it only a little).
	vec3 n_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, up));
}
