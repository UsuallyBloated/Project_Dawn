// The zone's ground (scripts/terrain_mesh.gd): eight painted textures (grass,
// straw, forest floor, dirt, scree, sand, cliff, snow), blended by where a
// spot is and how steep it is.
//
// What lies where: two surface maps over the whole plate (surface_a: dirt,
// forest floor, dry grass; surface_b: scree, sand, tilled field), written with
// the ground's paint by tools/author_terrain.gd; whatever they leave is meadow.
// Anything too steep to stand on is cliff (so a face still reads as a face),
// the high mountains are bare rock whatever their slope, and their tops snow.
// Two surfaces meet by their heights, so stones stand out of the grass that
// grows between them and no border is a smear.
//
// The paint texture (roads, farms, camps in their own colours) tints what is
// under it: a texture is divided by its own mean colour and multiplied by the
// painted one, so the ground keeps its detail and takes the place's colour.
//
// From far away a tile would repeat in rows, so past TILE_NEAR metres the same
// texture is read again, turned and several times larger, and the near reading
// fades out; broad noise varies colour and brightness over hundreds of metres.
shader_type spatial;

// Where the ground is high it dries towards this.
uniform vec3 high_color : source_color = vec3(0.50, 0.47, 0.34);
uniform vec3 rock_tint : source_color = vec3(0.44, 0.42, 0.40);
// Nothing grows above alpine_top; the ground thins to rock from alpine_from.
// (The valley's own ground tops out near 200 m, the terrace by the portal.)
// Snow lies from about snow_from up,
// on anything a little less than sheer.
uniform float alpine_from = 225.0;
uniform float alpine_top = 285.0;
uniform float snow_from = 330.0;
uniform float snow_top = 400.0;
// The height tint is full at tint_top metres.
uniform float tint_top = 300.0;
// The paint and the surface maps cover the whole plate, centred on its origin.
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D surface_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D surface_b : filter_linear_mipmap, repeat_disable;
uniform float paint_strength = 1.0;
uniform float zone_size = 4000.0;
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
// The painted textures, one layer each: colour with the height in alpha, and
// the normal (tools/pack_ground_textures.gd).
uniform sampler2DArray ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_strength = 1.0;
// The whole ground's brightness under the zone's sun.
uniform float brightness = 0.80;
// How sharply two surfaces meet (smaller is sharper).
uniform float blend_depth = 0.22;

const int MEADOW = 0;
const int DRY = 1;
const int FOREST = 2;
const int DIRT = 3;
const int SCREE = 4;
const int SAND = 5;
const int CLIFF = 6;
const int SNOW = 7;
// Metres one tile covers, by layer.
const float TILE[8] = float[](4.0, 4.0, 4.0, 4.0, 5.0, 5.0, 12.0, 6.0);
// The far reading: this many times larger, the ground's turned by about 37
// degrees (a cliff's beds stay level).
const float FAR_SCALE = 5.3;
const mat2 TURN = mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986));
const float TILE_NEAR = 22.0;
const float TILE_FAR = 95.0;
// The single-texel mip of a 1024 texture: its mean.
const float MEAN_LOD = 10.0;

varying vec3 world_pos;
varying vec3 smooth_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	smooth_normal = NORMAL;
}

// One layer at a plane coordinate in metres: its colour (and height in a),
// its tangent normal in n, the near and the far reading (turned by `turn`)
// blended by `far`.
vec4 read_layer(int layer, vec2 metres, vec2 ddx, vec2 ddy, float far, mat2 turn, out vec2 n) {
	vec2 uv = metres / TILE[layer];
	vec2 dx = ddx / TILE[layer];
	vec2 dy = ddy / TILE[layer];
	vec4 c = vec4(0.0);
	n = vec2(0.0);
	float l = float(layer);
	if (far < 0.99) {
		c += textureGrad(ground_color, vec3(uv, l), dx, dy) * (1.0 - far);
		n += (textureGrad(ground_normal, vec3(uv, l), dx, dy).xy * 2.0 - 1.0) * (1.0 - far);
	}
	if (far > 0.01) {
		vec2 fuv = turn * uv / FAR_SCALE + vec2(0.37, 0.11);
		c += textureGrad(ground_color, vec3(fuv, l), turn * dx / FAR_SCALE, turn * dy / FAR_SCALE) * far;
		n += (textureGrad(ground_normal, vec3(fuv, l), turn * dx / FAR_SCALE, turn * dy / FAR_SCALE).xy * 2.0 - 1.0) * turn * far;
	}
	return c;
}

vec3 mean_of(int layer) {
	return max(textureLod(ground_color, vec3(0.5, 0.5, float(layer)), MEAN_LOD).rgb, vec3(0.004));
}

// A face's stain, bed and wear (0 to 1) so far along it, at a height. Stain and
// bed wander, or the two together are a chequered cloth.
vec3 marks_of(float along, float up) {
	float wander = texture(detail_noise, vec2(along * 0.0027, up * 0.0034) + vec2(0.31, 0.77)).r - 0.5;
	return vec3(texture(detail_noise, vec2(along * 0.0053 + wander * 0.42, up * 0.0026)).r,
		texture(detail_noise, vec2(along * 0.0013, up * 0.0075 + wander * 0.30)).r,
		texture(detail_noise, vec2(along * 0.0016, up * 0.0021) + vec2(0.63, 0.18)).r);
}

void fragment() {
	// The triangle's own normal, in world space, for the slope (front faces
	// only, so the sign is fixed), and the smooth one for the light.
	vec3 flat_view = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 flat_n = normalize((INV_VIEW_MATRIX * vec4(flat_view, 0.0)).xyz);
	vec3 soft_n = normalize(smooth_normal);

	vec2 xz = world_pos.xz;
	vec2 map = xz / zone_size + vec2(0.5);
	float dist = length(VERTEX);
	float far = smoothstep(TILE_NEAR, TILE_FAR, dist) * 0.9;
	float coarse = texture(detail_noise, xz * 0.0040).r;
	float broad = texture(detail_noise, xz * 0.0011 + vec2(0.13, 0.57)).r;
	float fine = texture(detail_noise, xz * 0.055).r;
	vec4 painted = texture(paint, map);
	painted.a *= paint_strength;

	// What lies here: the surface maps, their borders broken up by the noise.
	vec3 sa = texture(surface_a, map).rgb;
	vec3 sb = texture(surface_b, map).rgb;
	float high = clamp(world_pos.y / tint_top, 0.0, 1.0);
	float w[8];
	w[DIRT] = max(sa.r, sb.b);
	w[FOREST] = sa.g;
	// The meadow is half straw here and there, never a patch with an edge: the
	// broad noise leans it, the fine one frays it.
	float dryness = smoothstep(0.42, 0.92, coarse * 0.62 + fine * 0.38) * 0.55;
	w[DRY] = max(sa.b * mix(0.75, 1.0, fine), max(dryness, high * smoothstep(0.20, 0.70, fine + high * 0.5)));
	w[SCREE] = sb.r;
	w[SAND] = sb.g;
	w[SNOW] = 0.0;
	w[CLIFF] = 0.0;
	w[DRY] *= 1.0 - max(max(w[DIRT], w[FOREST]), max(w[SCREE], w[SAND]));
	w[MEADOW] = max(1.0 - w[DIRT] - w[FOREST] - w[DRY] - w[SCREE] - w[SAND], 0.0);

	// The cosine of the slope: 0.82 at 35 degrees, 0.57 at 55 (the steepest
	// floor), 0.5 at 60 (a face). Read from the rounded ground, or rock and
	// scree would end along the triangles' own edges; a triangle that is a face
	// is rock whatever lies round it. Scree lies in patches where the ground
	// starts to steepen.
	float steep = mix(flat_n.y, soft_n.y, 0.88) + (fine - 0.5) * 0.10 + (coarse - 0.5) * 0.08;
	float rock = max(smoothstep(0.78, 0.64, steep), smoothstep(0.57, 0.50, flat_n.y));
	float alpine = smoothstep(alpine_from, alpine_top, world_pos.y + (coarse - 0.5) * 40.0);
	float loose = smoothstep(0.38, 0.66, coarse * 0.55 + fine * 0.45);
	float foot = max(smoothstep(0.88, 0.78, steep) * 0.70 * loose, alpine) * (1.0 - rock);
	for (int i = 0; i < 6; i++) {
		w[i] *= (1.0 - rock) * (1.0 - (i == SCREE ? 0.0 : foot));
	}
	w[SCREE] = max(w[SCREE], foot);
	w[CLIFF] = rock;
	float snow = smoothstep(snow_from, snow_top, world_pos.y + (coarse - 0.5) * 60.0 + (fine - 0.5) * 24.0) * smoothstep(0.45, 0.70, steep);
	for (int i = 0; i < 7; i++) {
		w[i] *= 1.0 - snow;
	}
	w[SNOW] = snow;

	// Which way a face looks, x and z sharing 1: from the rounded ground, or the
	// rock changes sides along a triangle's edge.
	vec2 side = pow(abs(mix(flat_n.xz, soft_n.xz, 0.85)) + vec2(0.0001), vec2(4.0));
	side /= side.x + side.y;

	// Read every surface that is here.
	vec2 ddx_xz = dFdx(xz);
	vec2 ddy_xz = dFdy(xz);
	vec3 ddx_p = dFdx(world_pos);
	vec3 ddy_p = dFdy(world_pos);
	vec4 colours[8];
	vec3 bumps[8];
	float top = 0.0;
	for (int i = 0; i < 8; i++) {
		colours[i] = vec4(0.0);
		bumps[i] = vec3(0.0);
		if (w[i] < 0.02) {
			w[i] = 0.0;
			continue;
		}
		vec4 c;
		vec2 n;
		if (i == CLIFF) {
			// A face is painted from the side, up being up: two readings, one
			// across each axis, weighted by which way it looks.
			c = vec4(0.0);
			// Read from far off it is larger still, so a mountain shows beds
			// and buttresses and not courses of brick.
			float far_rock = smoothstep(45.0, 220.0, dist) * 0.85;
			if (side.x > 0.03) {
				vec4 cx = read_layer(CLIFF, vec2(world_pos.z, -world_pos.y), vec2(ddx_p.z, -ddx_p.y), vec2(ddy_p.z, -ddy_p.y), far_rock, mat2(1.0), n);
				c += cx * side.x;
				bumps[i] += vec3(0.0, n.y, n.x) * side.x;
			}
			if (side.y > 0.03) {
				vec4 cz = read_layer(CLIFF, vec2(world_pos.x, -world_pos.y), vec2(ddx_p.x, -ddx_p.y), vec2(ddy_p.x, -ddy_p.y), far_rock, mat2(1.0), n);
				c += cz * side.y;
				bumps[i] += vec3(n.x, n.y, 0.0) * side.y;
			}
		} else {
			c = read_layer(i, xz, ddx_xz, ddy_xz, far, TURN, n);
			bumps[i] = vec3(n.x, 0.0, -n.y);
		}
		// The place's own colour over the texture's detail.
		vec3 detail = c.rgb / mean_of(i);
		if (i == CLIFF) {
			c.rgb = mix(c.rgb, detail * rock_tint, 0.35);
			// Stains that run down the face, and beds of darker and paler stone
			// that run along it, each tens of metres across.
			vec3 marks = vec3(0.0);
			for (int k = 0; k < 2; k++) {
				float part = k == 0 ? side.x : side.y;
				if (part > 0.03) {
					marks += marks_of(k == 0 ? world_pos.z : world_pos.x, world_pos.y) * part;
				}
			}
			float stain = marks.x;
			float bed = marks.y;
			float worn = marks.z;
			c.rgb *= mix(1.0, mix(0.66, 1.22, smoothstep(0.28, 0.72, stain)), smoothstep(0.30, 0.62, worn)) * mix(0.80, 1.16, smoothstep(0.3, 0.7, bed));
			c.rgb = mix(c.rgb, c.rgb * vec3(1.10, 0.98, 0.84), smoothstep(0.5, 0.75, bed));
		} else if (i != SNOW) {
			c.rgb = mix(c.rgb, detail * high_color, i == SAND ? 0.0 : high * 0.45);
			c.rgb = mix(c.rgb, detail * painted.rgb, painted.a * 0.6);
		}
		colours[i] = c;
		top = max(top, w[i] + c.a * blend_depth * step(0.02, w[i]));
	}

	// Blend by height: a surface shows where it stands within blend_depth of
	// the highest one.
	vec3 albedo = vec3(0.0);
	vec3 bump = vec3(0.0);
	float height = 0.0;
	float total = 0.0;
	for (int i = 0; i < 8; i++) {
		if (w[i] <= 0.0) {
			continue;
		}
		float b = max(w[i] + colours[i].a * blend_depth - (top - blend_depth), 0.0) * min(w[i] * 8.0, 1.0);
		albedo += colours[i].rgb * b;
		bump += bumps[i] * b;
		height += colours[i].a * b;
		total += b;
	}
	total = max(total, 0.0001);
	albedo /= total;
	bump /= total;
	height /= total;

	// Broad variation: no two meadows quite the same green.
	albedo *= mix(0.84, 1.14, broad) * mix(0.90, 1.10, coarse);
	albedo *= brightness;
	albedo *= mix(vec3(1.04, 1.0, 0.92), vec3(0.95, 1.01, 1.02), smoothstep(0.3, 0.7, broad));

	// A face keeps some of its facets; the ground rolls.
	vec3 n = normalize(mix(soft_n, flat_n, rock * 0.35));
	n = normalize(n + bump * normal_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = albedo;
	AO = mix(0.62, 1.0, smoothstep(0.05, 0.5, height));
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.95, 0.8, snow);
	SPECULAR = 0.12;
}
