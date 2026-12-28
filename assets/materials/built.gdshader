// Everything the zone builds out of plain solids (scripts/zone/low_poly.gd):
// ruins, tents, barns, bridges, palisades. The builder's colour says what hue a
// solid is and, in its alpha, what it is made of; the painted block of that
// stuff is laid over the colour by the metre. A colour with alpha 1 is plain.
shader_type spatial;
render_mode cull_disabled;

// Four by four blocks in the order of LowPoly's PAINT_ constants.
uniform sampler2DArray paints : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D web : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float strength = 1.0;
uniform float own_colour = 0.45;
uniform float depth = 1.1;
// A model with no paints in its colours (the bone models) is made of this one
// all over, laid on by its own shape.
uniform int all_of = -1;

// LowPoly.PAINT_STEPS and PAINT_WEB (the sheet web has a picture of its own).
const float STEPS = 32.0;
const int WEB = 16;
const float WEB_METRES = 3.0;
const int ROCK = 2;
const float ROCK_FAR = 23.0;
// How many metres one tile of each block covers.
const float METRES[16] = {2.0, 2.0, 4.0, 3.0, 1.0, 1.5, 1.5, 2.0, 2.0, 2.0, 2.0, 1.0, 1.0, 2.0, 3.0, 1.5};

varying vec3 hue;
varying flat int paint;
varying vec3 spot;
varying vec3 looks;

void vertex() {
	// The colours are the sRGB numbers of the palette.
	hue = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	paint = COLOR.a > 0.99 ? -1 : int(floor(COLOR.a * STEPS));
	spot = VERTEX;
	looks = NORMAL;
}

void fragment() {
	ALBEDO = hue;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	int stuff = paint;
	vec2 lay = UV;
	if (paint < 0 && all_of >= 0) {
		stuff = all_of;
		vec3 w = abs(looks);
		lay = w.y > w.x && w.y > w.z ? spot.xz : (w.x > w.z ? spot.zy : spot.xy);
	}
	if (stuff == WEB) {
		vec4 threads = texture(web, lay / WEB_METRES);
		// The threads thin out to nothing far away; keep a haze of them.
		if (threads.a < 0.42) {
			discard;
		}
		ALBEDO = hue * mix(0.8, 1.25, threads.g);
	} else if (stuff >= 0) {
		vec3 at = vec3(lay / METRES[stuff], float(stuff));
		vec3 c = texture(paints, at).rgb;
		// The last mipmap is the block's average: a picture over its own average
		// leaves the solid's colour as it was, only worked.
		vec3 average = textureLod(paints, at, 16.0).rgb;
		vec3 worked = c / max(average, vec3(0.02));
		if (stuff == ROCK) {
			// A cliff is many tiles high: a second, far larger reading breaks up
			// the first one's repeats.
			worked *= mix(vec3(1.0), texture(paints, vec3(lay.yx / ROCK_FAR, float(ROCK))).rgb / max(average, vec3(0.02)), 0.55);
		}
		// The solid's own colour leads: most of the picture's is light and dark.
		worked = mix(vec3(dot(worked, vec3(0.3, 0.6, 0.1))), worked, own_colour);
		ALBEDO = hue * mix(vec3(1.0), worked, strength);
		// The way the picture lies on this face, found from how it changes over
		// the screen, so the mesh needs no tangents.
		vec3 bump = texture(bumps, at).xyz;
		bump.xy = (bump.xy * 2.0 - 1.0) * depth;
		bump.z = sqrt(max(0.05, 1.0 - dot(bump.xy, bump.xy)));
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(lay);
		vec2 uy = dFdy(lay);
		float turn = ux.x * uy.y - ux.y * uy.x;
		if (abs(turn) > 1e-12) {
			vec3 t = normalize((px * uy.y - py * ux.y) * sign(turn));
			// V grows down the picture; its up is the other way.
			vec3 b = normalize((px * uy.x - py * ux.x) * sign(turn));
			NORMAL = normalize(t * bump.x + b * bump.y + NORMAL * bump.z);
		}
	}
}
