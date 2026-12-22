shader_type sky;

// The sky of Project Dawn, painted by the art agent (its palette and pictures
// come in through tools/import_sky.py): a gradient keyed to the sun's height,
// cloud banks standing round the horizon and torn fields of cloud overhead,
// one moon whose phase falls out of where it stands against the sun, the
// galaxy's band, a star field that turns about the celestial pole, a few named
// stars and a wandering planet.
//
// The colours are the painter's own, as they look on the screen: every sum here
// is done in them, and only the last lines turn the result into the light the
// engine expects (`as_light`), undoing the tonemap and the night vision that
// come after it, so what was painted is what is seen.
//
// Nothing here reads TIME: autoloads/time_of_day.gd computes every direction
// and colour from the server's clock and pushes them as uniforms at a few
// hertz (see SKY_PUSH_HZ there), so every player sees the same sky and the
// ambient light is not re-made every frame. Directions are world unit
// vectors pointing FROM the viewer TOWARD the body (north is -Z, east +X).

// Sky colours, chosen by the sun's height (data/sky_palette.gd), as painted.
uniform vec3 zenith_color = vec3(0.06, 0.27, 0.48);
uniform vec3 mid_color = vec3(0.19, 0.42, 0.65);
uniform vec3 horizon_color = vec3(0.73, 0.85, 0.97);
uniform vec3 horizon_sunward_color = vec3(0.88, 0.93, 1.0);
uniform vec3 fog_color = vec3(0.71, 0.82, 0.91);
uniform vec3 glow_color = vec3(1.0, 0.92, 0.82);  // the light round the sun
uniform float glow_strength = 0.4;
// What the picture's brightness is multiplied by after the tonemap (a race's
// night vision, autoloads/vision_system.gd): the sky is painted that much
// darker, so everyone sees the same stars.
uniform float view_gain = 1.0;

// The sun.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color = vec3(1.0, 1.0, 1.0);  // its disc
uniform float sun_height_deg = 45.0;
uniform float sun_size_deg = 1.6;     // angular radius of the disc

// The moon.
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_size_deg = 2.4;    // stylised: about nine times the real moon
uniform sampler2D moon_face : filter_linear_mipmap, repeat_disable;
const vec3 MOON_HALO = vec3(1.0, 0.89, 0.69);
uniform float moon_brightness = 0.0;  // how much light the moon throws: its lit fraction, while it is up
// Eclipses (scripts/sky_ephemeris.gd): the world's shadow at the moon's
// distance, as angular radii, and how near a sun eclipse is to total.
uniform float umbra_size_deg = 3.4;     // the dark shadow: inside it the moon turns red
uniform float penumbra_size_deg = 6.6;  // the half shadow round it: the moon dims a little
uniform float eclipse_totality = 0.0;   // 0, to 1 with the sun wholly behind the moon: the corona
uniform float eclipse_dark = 0.0;       // how far a sun eclipse has darkened the day, 0 to 1

// The night sky. star_basis turns a world direction into the stars' own
// frame (its transpose turns it back): the celestial sphere, turned about
// the pole once a sidereal day.
uniform mat3 star_basis = mat3(1.0);
uniform float star_visibility = 0.0;  // 0 by day, 1 in full night
uniform float star_density = 110.0;   // grid cells across a radian; more cells, more stars
uniform vec4 named_stars[32];         // xyz: direction in the star frame; w: brightness (0 = unused)
uniform vec4 named_star_colors[32] : source_color;
uniform vec3 band_axis = vec3(0.35, 0.55, 0.76);  // pole of the faint band of stars, in the star frame
uniform vec3 wanderer_dir = vec3(0.0, -1.0, 0.0);  // the planet, world space
uniform vec3 wanderer_color : source_color = vec3(1.0, 0.72, 0.55);
uniform float wanderer_brightness = 1.6;
uniform float alignment = 0.0;          // the Architect Alignment, 0 to 1 (its midnight)
// Ashmonth's ash in the air, 0 to 1: the colours it brings to the day come
// from the clock's sky table; here it tints the moon.
uniform float ash = 0.0;

// Clouds. Both pictures hold data, not colour: red how lit the cloud is, green
// how thick, blue the thin edges that burn when the sun is behind them.
uniform sampler2D clouds_banks : filter_linear, repeat_enable;       // round the horizon, 35 degrees high
uniform sampler2D clouds_overhead : filter_linear_mipmap, repeat_enable;
uniform float cloud_cut = 0.5;        // how thick a cloud must be to show: 0 overcast, 1 clear
uniform float banks_turn = 0.0;       // how far round the banks have drifted, in turns
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 cloud_lit_color = vec3(1.0, 0.96, 0.90);
uniform vec3 cloud_shade_color = vec3(0.38, 0.49, 0.65);
uniform vec3 cloud_edge_color = vec3(1.0, 1.0, 1.0);
const float BANKS_TOP = 35.0;

// The galaxy, once round the sky along its own equator and 50 degrees high.
uniform sampler2D galaxy : filter_linear, repeat_enable;
const float GALAXY_HEIGHT = 50.0;
const float GALAXY_CORE = 0.551;      // where along the picture its bright core is

// "The sky is wrong" (docs/design/sky_and_solar_system.md): 0 is the sky as
// it is, 1 the sky as the Architects' notation charts it.
uniform float wrongness = 0.0;
uniform mat3 wrong_basis = mat3(1.0);

// The night sky over the Ashen Marches (the design doc, section 3d): three
// battle lines drawn across the sky, met over the Convergence Point. 0 is an
// ordinary sky; the clock raises it from 19:00 and clears it by 05:00.
uniform float marches = 0.0;
uniform vec3 marches_focus = vec3(0.0, 0.87, 0.5);  // toward the sky over the Convergence Point
uniform float marches_time = 0.0;                   // game hours, wrapped: the lines creep on it
// 1 the marching stars, 2 the ash eye in Ashmonth; 0 is the battle lines, the
// first design, which only the render tools show.
uniform int marches_design = 0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453123);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), u.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y),
		u.z);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise3(p);
		p = p * 2.07 + vec3(5.3, 1.9, 7.7);
		a *= 0.5;
	}
	return s;
}

// The colour of one star from a random number: most are white to pale
// yellow, some blue, some orange, a few deep red, as a real sky's are.
vec3 star_tint(float r) {
	if (r < 0.18) {
		return mix(vec3(0.62, 0.74, 1.0), vec3(0.80, 0.86, 1.0), r / 0.18);
	}
	if (r < 0.70) {
		return mix(vec3(0.95, 0.96, 1.0), vec3(1.0, 0.93, 0.78), (r - 0.18) / 0.52);
	}
	if (r < 0.95) {
		return mix(vec3(1.0, 0.86, 0.62), vec3(1.0, 0.70, 0.45), (r - 0.70) / 0.25);
	}
	return vec3(1.0, 0.52, 0.38);
}

// The band of the galaxy: where it lies across the sky, as (latitude off its
// midline in radians, longitude round it in radians, how near its bright core
// 0 to 1). The core is one side of the band, as ours lies toward one
// constellation.
vec3 band_coords(vec3 d) {
	vec3 axis = normalize(band_axis);
	vec3 ref = normalize(cross(axis, vec3(0.0, 0.0, 1.0)));
	vec3 ref2 = cross(axis, ref);
	float b = asin(clamp(dot(d, axis), -1.0, 1.0));
	float l = atan(dot(d, ref2), dot(d, ref));
	float core = exp(-l * l / 0.9);
	return vec3(b, l, core);
}

// One layer of stars: at most one star per cell of a grid round the sphere (a
// cell is a cube of the 3D grid the unit sphere passes through, so the cells
// are evenly spread with no seam at any pole). `keep` is the share of cells
// that hold a star. A star is never drawn smaller than about a pixel
// (`px` is the angle one pixel spans); a fainter star is a dimmer pixel,
// not a smaller one, so the field does not shimmer as the view turns.
vec3 star_layer(vec3 d, float density, float keep, float bright, float px) {
	vec3 p = d * density;
	vec3 base = floor(p - 0.5);
	vec3 col = vec3(0.0);
	float r_px = px * 0.7;
	for (int z = 0; z <= 1; z++) {
		for (int y = 0; y <= 1; y++) {
			for (int x = 0; x <= 1; x++) {
				vec3 c = base + vec3(float(x), float(y), float(z));
				vec3 rnd = hash33(c);
				if (rnd.x > keep) {
					continue;
				}
				vec3 star = normalize(c + rnd.yzx);
				float ang = length(star - d);
				float mag = pow(fract(rnd.y * 7.31), 4.0);  // a few bright, many faint
				float radius = r_px * (1.0 + 0.9 * mag * bright);
				float core = smoothstep(radius, radius * 0.25, ang);
				col += star_tint(fract(rnd.z * 3.17)) * core * (0.04 + 1.2 * mag) * bright;
			}
		}
	}
	return col;
}

// Every star: a sparse bright layer, a middle layer, and a dense field of
// faint ones that crowds toward the galaxy's band. `band` is the band at this
// point: its light crowds the faint stars in, its dust hides them.
vec3 star_field(vec3 d, float px, vec3 band) {
	float crowd = clamp(band.x * 5.0, 0.0, 1.0);
	vec3 col = star_layer(d, star_density * 0.6, 0.03, 1.5, px);
	col += star_layer(d, star_density * 1.5, 0.022, 0.45, px) * (1.0 - 0.5 * band.y);
	col += star_layer(d, star_density * 3.2, 0.03 + 0.22 * crowd, 0.26, px) * (1.0 - 0.8 * band.y);
	return col;
}

// The colour the painter's sums are in, from light, and back.
vec3 as_painted(vec3 light) {
	return pow(max(light, vec3(0.0)), vec3(1.0 / 2.2));
}

// A star's light as painted. Less than the full turn (`as_painted`), which would
// lift a star's soft rim as well and make every one a ball.
vec3 star_painted(vec3 light) {
	return pow(max(light, vec3(0.0)), vec3(1.0 / 1.25)) * 0.95;
}

// The galaxy's band at `d` in the star frame, as painted.
vec3 galaxy_at(vec3 d) {
	vec3 bc = band_coords(d);
	float v = 0.5 - bc.x / radians(GALAXY_HEIGHT);
	if (v <= 0.0 || v >= 1.0) {
		return vec3(0.0);
	}
	// No mipmaps: the picture's two ends meet behind the viewer, and a
	// derivative across the seam would draw it as a line.
	vec3 band = textureLod(galaxy, vec2(GALAXY_CORE + bc.y / TAU, v), 0.0).rgb * vec3(0.96, 1.01, 1.09);
	// Its bright core eased under white, so its gold and its dust still show and
	// the stars in front of it can.
	return band * 0.9 / (1.0 + max(band - 0.45, vec3(0.0)) * 0.75);
}

// The whole star sky at a direction in the star frame, as painted: the band
// and its stars. The faint stars crowd where the band is bright, and the dark
// dust in it hides them. `band_shown`: the band waits for full dark and thins
// into the haze, long after the stars are out.
vec3 star_sky(vec3 d, float px, float band_shown) {
	vec3 band = galaxy_at(d) * band_shown;
	float bright = dot(band, vec3(0.3, 0.5, 0.2));
	float off = band_coords(d).x / radians(9.0);
	float dust = exp(-off * off) * smoothstep(0.30, 0.08, bright);
	vec3 field = star_field(d, px, vec3(bright * 0.5, dust * 0.8, 0.0));
	return band + star_painted(field);
}

// The named stars: a short authored list, so a constellation is the same
// shape for every player and can be moved by an event.
vec3 named(vec3 d, float px_global) {
	vec3 col = vec3(0.0);
	for (int i = 0; i < 32; i++) {
		float b = named_stars[i].w;
		if (b <= 0.0) {
			continue;
		}
		float ang = acos(clamp(dot(normalize(named_stars[i].xyz), d), -1.0, 1.0));
		float r = max(0.0013 * (0.6 + 0.5 * b), px_global * 1.4);
		float core = smoothstep(r, 0.0, ang);
		float halo = exp(-ang / (r * 2.2)) * 0.25;
		col += named_star_colors[i].rgb * (core * 2.2 + halo) * b;
	}
	return col;
}

// The corona round a moon that covers the sun: pale streamers that fade over a
// few moon widths, uneven round the rim, and a thin pink fringe at the edge.
// `q` is the point in moon radii from the moon's centre.
vec3 corona(vec2 q) {
	float r = length(q);
	if (r < 1.0) {
		return vec3(0.0);
	}
	float a = atan(q.y, q.x);
	float streak = vnoise3(vec3(cos(a) * 3.0, sin(a) * 3.0, 1.7)) * 0.7
		+ vnoise3(vec3(cos(a) * 9.0, sin(a) * 9.0, 4.2)) * 0.5;
	float reach = 0.16 + 0.5 * streak;
	float halo = exp(-(r - 1.0) / reach) * (0.45 + 0.5 * streak);
	float fringe = exp(-(r - 1.0) * 45.0) * smoothstep(0.45, 0.75, vnoise3(vec3(cos(a) * 14.0, sin(a) * 14.0, 9.0)));
	return vec3(0.92, 0.95, 1.0) * halo * 1.1 + vec3(1.0, 0.35, 0.45) * fringe * 1.2;
}

// One battle line at `p` (the sky flattened round the meeting point, in
// radians), running out along `dir`. x: how strongly it shows, ragged where
// the front bends and wider as it nears the horizon. y: its ranks, thin rays
// standing across the line like a hedge of spears, thinning as they rise.
vec2 battle_line(vec2 p, vec2 dir, float seed, float push) {
	float along = dot(p, dir);
	float across = dot(p, vec2(-dir.y, dir.x));
	float t = marches_time * 0.35;
	across += (vnoise3(vec3(along * 2.6 - t, seed, t * 0.6)) - 0.5) * 0.42 * along;
	across += (vnoise3(vec3(along * 8.0 - t * 2.0, seed + 7.0, across * 5.0)) - 0.5) * 0.09;
	across -= push * along * along * 0.22;
	float width = 0.030 + 0.15 * along;
	float k = across / width;
	// Away from the third army the glow stands up in rays; toward it, a hard front.
	float front = k > 0.0 ? exp(-k * k * 4.0) : exp(-k * k * 0.75);
	float rays = vnoise3(vec3(along * 26.0, seed + 13.0, across * 1.5 + t)) * 0.6
		+ vnoise3(vec3(along * 64.0, seed + 29.0, across * 3.0 - t)) * 0.4;
	float stands = mix(1.0, smoothstep(0.30, 0.75, rays), 0.45 + 0.45 * smoothstep(0.0, 1.4, abs(k)));
	return vec2(smoothstep(-0.02, 0.14, along) * front, stands);
}

// The sky flattened round the meeting point: x east, y south, in radians from it.
vec2 marches_flat(vec3 d) {
	vec3 f = normalize(marches_focus);
	vec3 east = normalize(vec3(1.0, 0.0, 0.0) - f * f.x);
	vec3 south = normalize(vec3(0.0, 0.0, 1.0) - f * f.z - east * east.z);
	vec2 flat_p = vec2(dot(d, east), dot(d, south));
	return flat_p / max(length(flat_p), 0.0001) * acos(clamp(dot(d, f), -1.0, 1.0));
}

// Game hours since noon. The battle starts over every day, so each night is
// the same night, as it has been for three hundred years.
float marches_night_hours() {
	return mod(marches_time - 12.0, 24.0);
}

// Design 1, one army of stars: regiments in blocks, each a lattice of lights
// with one brighter at its front, `advance` radians nearer the meeting point.
// `order` is how well it keeps its ranks: 1 is perfect and loses nobody.
// `spread` is how wide the army stands for its distance.
vec3 star_army(vec2 p, vec2 dir, vec3 tint, float advance, float order, float spread, float seed, float px) {
	float along = dot(p, dir);
	if (along < -0.1) {
		return vec3(0.0);
	}
	vec2 q = vec2(along + advance, dot(p, vec2(-dir.y, dir.x)));
	const vec2 BLOCK = vec2(0.128, 0.186);   // a regiment and the gap round it
	const vec2 FILE = vec2(0.0120, 0.0100);  // between ranks, between files
	// Every other row of regiments stands half a block over, as they deployed.
	float row = floor(q.x / BLOCK.x);
	float shift = (mod(row, 2.0) - 0.5) * BLOCK.y * 0.5;
	vec2 block = vec2(row, floor((q.y + shift) / BLOCK.y));
	vec3 b = hash33(vec3(block, seed));
	// A regiment stands where its middle stands, so none is cut in half.
	vec2 middle = (block + 0.5) * BLOCK - vec2(advance, shift);
	float clash = 1.0 - smoothstep(0.12, 0.50, middle.x);
	if (middle.x < 0.06 || abs(middle.y) > middle.x * spread + 0.05 || b.x > mix(0.88, 1.0, order)) {
		return vec3(0.0);
	}
	float rough = 1.0 - order;
	vec2 in_block = vec2(q.x, q.y + shift) - (block + 0.5) * BLOCK - (b.yz - 0.5) * 0.014 * rough;
	// The living armies' ranks stand a little askew, and bow.
	float tilt = (b.y - 0.5) * 0.5 * rough;
	in_block = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * in_block;
	in_block.x -= in_block.y * in_block.y * (b.z - 0.5) * 8.0 * rough;
	vec2 cell = floor(in_block / FILE);
	vec2 half_size = vec2(2.0 + floor(b.z * 1.99 * rough + order), 4.0 + floor(b.y * 2.99 * rough + order));
	float inside = step(abs(cell.x + 0.5), half_size.x) * step(abs(cell.y + 0.5), half_size.y);
	// Near the meeting point the ranks come apart and the lights go out.
	float loose = (0.32 + clash * 0.23) * rough;  // no further, or a light is cut by its cell's edge
	vec3 id = vec3(cell + block * 31.0, seed + 5.0);
	vec3 h = hash33(id);
	float alive = step(h.z, mix(0.86 - 0.50 * clash, 1.0, order));
	vec2 spot = (cell + 0.5 + (h.xy - 0.5) * loose) * FILE;
	float size = max(0.0020, px * 1.1);
	// Uneven as stars are; the third army's are all alike.
	float bright = mix(0.35 + 2.2 * h.x * h.x * h.x, 0.62, order);
	float light = smoothstep(size, size * 0.2, length(in_block - spot)) * bright * alive;
	// Lights that flare once and are gone, in the clash only.
	float beat = marches_night_hours() * 28.0 + h.y * 9.0;
	float flare = step(0.97, hash13(vec3(id.xy, floor(beat)))) * sin(fract(beat) * PI) * clash * rough;
	float from_middle = length(in_block - (cell + 0.5) * FILE);
	light += flare * 3.0 * exp(-from_middle / 0.0016) * smoothstep(0.0049, 0.0020, from_middle);
	// The standard: one brighter light before the front rank. The third has none:
	// no flags, no insignia.
	float banner = length(in_block + vec2((half_size.x + 1.2) * FILE.x, 0.0));
	float standard = exp(-banner / 0.0020) * smoothstep(0.007, 0.002, banner) * 2.2 * rough * (1.0 - 0.7 * clash);
	// The faintest haze round a regiment, so it reads as one body.
	float glow = exp(-dot(in_block / vec2(0.026, 0.042), in_block / vec2(0.026, 0.042))) * mix(0.009, 0.003, order);
	return tint * (light * inside + standard + glow);
}

// Design 1: the stars over the Marches have fallen in. xyz light, w how much
// of the ordinary sky is gone.
vec4 marching_stars(vec3 d, float px) {
	vec2 p = marches_flat(d);
	float away = length(p);
	float hours = marches_night_hours();
	// Both armies come on at a walk all night and never arrive.
	float walk = hours * 0.055;
	vec3 light = star_army(p, normalize(vec2(1.0, -0.12)), vec3(1.0, 0.24, 0.07), walk, 0.0, 0.95, 3.0, px);
	light += star_army(p, normalize(vec2(-1.0, -0.12)), vec3(0.28, 0.50, 1.0), walk * 0.94, 0.0, 0.95, 19.0, px);
	// The third is simply there after ten: it does not move, nobody in it is
	// missing, and its lights have no colour.
	float arrived = smoothstep(9.6, 10.6, hours) * smoothstep(17.0, 16.0, hours);
	light += star_army(p, vec2(0.0, 1.0), vec3(0.80, 0.80, 0.76), 0.0, 1.0, 0.36, 41.0, px) * arrived;
	// The smoke of it, where they meet.
	float smoke = vnoise3(vec3(p * 7.0, hours * 0.5)) * 0.6 + vnoise3(vec3(p * 19.0, hours)) * 0.4;
	light += vec3(0.075, 0.014, 0.014) * exp(-away * 4.5) * (0.3 + smoke);
	return vec4(light, 1.0);
}

// Design 2: Ashmonth's ash, drawn up into a storm that turns about the meeting
// point on three arms. xyz its colour, w how much it covers; nothing covers
// the eye, and what shows through the eye is the Architects' sky.
vec4 ash_eye(vec3 d) {
	vec2 p = marches_flat(d);
	float r = max(length(p), 0.0001);
	float hours = marches_night_hours();
	float lr = log(r + 0.05);
	float turn = 2.3 * lr + hours * 0.22;
	vec2 u = p / r;
	vec2 a = vec2(u.x * cos(turn) - u.y * sin(turn), u.x * sin(turn) + u.y * cos(turn));
	// Noise in the storm's own frame, so every streak lies along an arm.
	float big = fbm3(vec3(a * 1.5, lr * 2.6 + 4.0));
	float fine = fbm3(vec3(a * 4.5, lr * 11.0 - hours * 0.15));
	float arms = 0.5 + 0.5 * (4.0 * a.x * a.x * a.x - 3.0 * a.x);  // cos of three times the angle
	float body = big * 0.85 + fine * 0.45 + arms * 0.30;
	float eye_edge = 0.20 + 0.05 * (fine - 0.5);
	float wall = smoothstep(eye_edge, eye_edge + 0.05, r);
	float cover = wall * smoothstep(0.42, 0.78, body + 0.35 * exp(-r * 2.0));
	// Plum in the folds, the yellow of an old bruise on the ridges and round the eye.
	float ridge = smoothstep(0.62, 1.10, body);
	vec3 c = mix(vec3(0.005, 0.002, 0.007), vec3(0.034, 0.009, 0.036), smoothstep(0.35, 0.80, body));
	c = mix(c, vec3(0.088, 0.054, 0.018), ridge * (0.35 + 0.65 * exp(-r * 1.3)));
	c += vec3(0.17, 0.125, 0.06) * exp(-(r - eye_edge) / 0.035) * wall * (0.2 + 1.2 * fine * fine);
	// Guns with no sound: the ash lit from inside, a moment at a time.
	float beat = hours * 34.0;
	vec2 at = floor(p * 2.2);
	vec3 h = hash33(vec3(at, floor(beat)));
	vec2 spot = (at + 0.25 + 0.5 * h.xy) / 2.2;
	// Each stays inside its own square of sky, faded out before the edge.
	vec2 edge = 0.5 - abs(fract(p * 2.2) - 0.5);
	float gun = step(0.90, h.z) * exp(-fract(beat) * 4.0) * exp(-length(p - spot) / 0.09)
		* smoothstep(0.0, 0.22, edge.x) * smoothstep(0.0, 0.22, edge.y);
	c += vec3(0.30, 0.17, 0.20) * gun * smoothstep(0.3, 0.9, body);
	return vec4(c, cover);
}

// The sky over the Marches. xyz is the light it adds; w is how much of the
// sky behind it is gone. The Dominion's line (from the east) and the
// Coalition's (from the west) are the same old-brass green. The third army's,
// from the south, gives no light: it is where the stars are not, and shows
// only by a thin edge of violet.
vec4 marches_sky(vec3 d) {
	vec3 f = normalize(marches_focus);
	vec2 p = marches_flat(d);
	float away = length(p);

	// The two lines push at each other through the night and neither gains.
	// The west line is mirrored, so both keep their front to the south.
	float push = sin(marches_time * 0.9);
	vec2 dominion = battle_line(p, normalize(vec2(1.0, 0.16)), 3.0, push);
	vec2 coalition = battle_line(vec2(-p.x, p.y), normalize(vec2(1.0, 0.16)), 19.0, -push);
	float third = battle_line(p, vec2(0.0, 1.0), 41.0, 0.35 * push).x;

	float t = marches_time * 0.5;
	float drifts = 0.35 + 0.95 * smoothstep(0.25, 0.8, vnoise3(vec3(p * 4.0, t)));
	float lit = (dominion.x * dominion.y + coalition.x * coalition.y) * drifts;
	vec3 stain = vec3(0.052, 0.056, 0.010);
	vec3 bright = vec3(0.118, 0.118, 0.016);
	vec3 light = mix(stain, bright, smoothstep(0.3, 1.1, lit)) * lit;
	// A bruise of the same green under everything, deepest round the meeting point.
	float bruise = exp(-away * 1.6);
	light += stain * 0.35 * bruise;

	// The third line takes the light and the stars, and keeps a violet edge.
	float gone = smoothstep(0.22, 0.55, third);
	float edge = smoothstep(0.12, 0.26, third) * (1.0 - smoothstep(0.26, 0.46, third));
	light *= 1.0 - gone;
	light += vec3(0.034, 0.006, 0.058) * edge * drifts;

	// The meeting point: a small round hole, the one clean edge in that sky.
	float hole = smoothstep(0.041, 0.038, away);
	light *= 1.0 - hole;
	light += vec3(0.10, 0.105, 0.040) * exp(-pow((away - 0.041) / 0.0022, 2.0));
	float hidden = max(max(gone, hole), clamp(lit * 1.3 + 0.75 * bruise, 0.0, 0.94));
	return vec4(light, hidden);
}

// One layer of cloud laid over `under`: `data` is what its picture holds there,
// `cut` how thick a cloud must be to show. The lit side, the shaded side, and
// edges that burn toward a low sun. `cover` comes back as how much it hides.
vec3 cloud_layer(vec3 under, vec3 data, float opacity, float cut, float facing, out float cover) {
	cover = smoothstep(cut, cut + 0.14, data.g) * opacity;
	float low_sun = smoothstep(10.0, 0.0, sun_height_deg);
	float lit = mix(data.r, data.r * data.r * 0.54, low_sun);
	vec3 col = mix(cloud_shade_color, cloud_lit_color, lit);
	float burn = clamp(data.b * 1.65 + smoothstep(cut + 0.25, cut + 0.04, data.g), 0.0, 1.0) * (0.36 + 0.64 * facing);
	burn = max(burn, smoothstep(cut + 0.17, cut + 0.055, data.g) * 0.88) * (1.0 - eclipse_dark);
	col += cloud_edge_color * burn * low_sun * facing * 0.22;
	col = mix(col, cloud_edge_color, burn) + glow_color * 0.12 * burn * low_sun * facing;
	return mix(under, col, cover);
}

// The light that shows as the painted colour `c` once the engine has put the
// picture through its filmic tonemap (the scene's Environment, white at 1) and
// the night vision's gain: the tonemap's curve solved backwards.
vec3 as_light(vec3 c) {
	const float A = 0.88;
	const float B = 0.60;
	const float C = 0.10;
	const float DE = 0.002;
	const float DF = 0.06;
	const float EF = 0.01 / 0.30;
	const float WHITE = ((A + C * B) + DE) / ((A + B) + DF) - EF;
	vec3 seen = pow(clamp(c / view_gain, 0.0, 0.995), vec3(2.2));
	vec3 y = seen * WHITE + EF;
	vec3 qa = A * (1.0 - y);
	vec3 qb = B * (y - C);
	vec3 qc = y * DF - DE;
	return max((qb + sqrt(max(qb * qb + 4.0 * qa * qc, vec3(0.0)))) / (2.0 * qa), vec3(0.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = d.y;
	float alt = degrees(asin(clamp(up, -1.0, 1.0)));
	float above_alt = max(alt, 0.0);
	vec3 sd = normalize(sun_dir);
	float sun_up = sd.y;
	float to_sun = length(d - sd);
	float facing = exp(-2.0 * to_sun * to_sun);

	// The gradient, warmer toward the sun, and the light round it.
	vec3 col = mix(horizon_color, horizon_sunward_color, facing);
	col = mix(col, mid_color, pow(clamp(above_alt / 30.0, 0.0, 1.0), 0.72));
	col = mix(col, zenith_color, clamp((above_alt - 30.0) / 28.0, 0.0, 1.0));
	col += glow_color * glow_strength * (0.32 * exp(-6.0 * to_sun * to_sun) + 0.85 * exp(-12.0 * to_sun));

	// Twilight opposite the sun: the world's own shadow rising from the
	// horizon as a blue-grey band, and above it a band of pink (on Earth,
	// the Belt of Venus), there from just before sunset until the sky is
	// dark, and the same at dawn.
	float twilight = smoothstep(0.07, 0.0, sun_up) * smoothstep(-0.22, -0.07, sun_up);
	if (twilight > 0.001 && up > -0.02 && up < 0.5) {
		vec2 flat_d = normalize(d.xz + vec2(0.0001));
		vec2 flat_s = normalize(sd.xz + vec2(0.0001));
		float away = pow(max(-dot(flat_d, flat_s), 0.0), 1.2);
		float shadow_top = 0.025 + clamp(-sun_up, 0.0, 0.2) * 1.0;
		float in_shadow = smoothstep(shadow_top + 0.02, shadow_top - 0.01, up);
		float belt = exp(-pow((up - shadow_top - 0.06) / 0.06, 2.0));
		float k = twilight * away;
		col = mix(col, col * 0.62 + vec3(0.10, 0.12, 0.20), in_shadow * k * 0.7);
		col += vec3(0.30, 0.10, 0.16) * belt * k * 0.6 * (1.0 - in_shadow);
	}

	float haze = 0.43 * exp(-above_alt * 0.29);
	if (AT_CUBEMAP_PASS) {
		// The ambient light the ground takes from the sky: the gradient alone.
		// Everything below is drawn only where it is seen.
		col = mix(col, fog_color, max(haze, smoothstep(0.0, -0.05, up)));
		COLOR = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	} else {
		float above = smoothstep(-0.02, 0.06, up);
		float px = max(length(fwidth(d)), 0.0002);
		vec3 sd_local = star_basis * d;
		vec3 wrong_local = wrong_basis * d;
		vec3 night = vec3(0.0);
		float band_shown = smoothstep(0.55, 1.0, star_visibility) * smoothstep(0.02, 0.38, up);
		if (star_visibility > 0.001 && up > -0.05) {
			vec3 now_sky = star_sky(sd_local, px, band_shown) + star_painted(named(sd_local, px));
			if (wrongness > 0.001) {
				vec3 wrong_sky = star_sky(wrong_local, px, band_shown) + star_painted(named(wrong_local, px));
				now_sky = mix(now_sky, wrong_sky * vec3(1.0, 0.85, 1.15), wrongness);
			}
			// Stars sink into the haze near the horizon.
			night += now_sky * star_visibility * smoothstep(0.0, 13.0, alt);
		}

		// The planet: a steady point, no twinkle, a little warmer than a star.
		vec3 wd = normalize(wanderer_dir);
		float wang = acos(clamp(dot(wd, d), -1.0, 1.0));
		night += wanderer_color * smoothstep(0.0028, 0.0, wang) * wanderer_brightness * star_visibility;
		// At the Architect Alignment the Wanderer, beside the Keystone, burns
		// with a soft glow, and a faint pale ring stands round the pair: the
		// point every Architect site was built to look at.
		if (alignment > 0.001) {
			float halo = exp(-wang / 0.012) * 0.45;
			float ring = exp(-pow((wang - 0.085) / 0.016, 2.0)) * 0.10;
			night += vec3(0.85, 0.80, 1.0) * (halo + ring) * alignment * star_visibility;
		}

		// The Marches' night: the battle lines, over the stars and the planet
		// and under the moon, sinking into the haze at the horizon.
		if (marches > 0.001 && up > -0.02) {
			vec4 line_sky = vec4(0.0);
			vec3 in_the_eye = vec3(0.0);
			if (marches_design == 0) {
				line_sky = marches_sky(d);
			} else if (marches_design == 1) {
				line_sky = marching_stars(d, px);
			} else {
				// Through the eye of the storm stands the Architects' sky.
				float in_eye = smoothstep(0.30, 0.22, length(marches_flat(d)));
				if (in_eye > 0.0) {
					in_the_eye = (star_sky(wrong_local, px, band_shown) + star_painted(named(wrong_local, px))) * vec3(0.86, 0.95, 1.2) * in_eye;
					line_sky.w = in_eye;
				}
			}
			float shown = marches * smoothstep(-0.02, 0.16, up);
			float taken = line_sky.w * min(shown * 1.25, 1.0);
			night = night * (1.0 - taken) + (as_painted(line_sky.rgb) + in_the_eye) * shown;
			col *= 1.0 - (marches_design == 1 ? 0.35 : 0.9) * taken;
		}

		// The moon: a sphere lit by the sun. The phase is not stored anywhere;
		// it is how much of the lit half faces the viewer.
		vec3 md = normalize(moon_dir);
		float mr = radians(moon_size_deg);
		float mang = acos(clamp(dot(md, d), -1.0, 1.0));
		float moon_mask = 0.0;
		vec3 moon_col = vec3(0.0);
		vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0001)));
		vec3 mup = cross(right, md);
		vec2 q = vec2(dot(d, right), dot(d, mup)) / sin(mr);
		float at_night = smoothstep(0.4, 0.95, star_visibility);
		if (mang < mr * 1.02) {
			float r2 = dot(q, q);
			moon_mask = smoothstep(1.0, 0.965, sqrt(r2));
			vec3 n = normalize(q.x * right + q.y * mup - sqrt(max(1.0 - r2, 0.0)) * md);
			float lit = clamp(dot(n, sd), 0.0, 1.0);
			vec3 face = textureLod(moon_face, vec2(0.5) + vec2(0.5, -0.5) * q, max(log2(512.0 * px / mr), 0.0)).rgb;
			// By night the whole ball shows, its dark side faintly; by day only
			// the lit part, pale, over the blue of the air before it.
			moon_col = mix(face * sqrt(lit) * 0.45, face * (0.115 + 1.27 * sqrt(lit)), at_night);
			// The world's shadow, opposite the sun: a moon in the half shadow
			// dims; in the dark shadow it turns the red of every sunset on the
			// world's rim at once, brightest near the shadow's edge. The edge
			// is drawn where it falls, so it crosses the face as a curve.
			float sh = acos(clamp(dot(d, -sd), -1.0, 1.0));
			float ur = radians(umbra_size_deg);
			float umbra = smoothstep(ur * 1.03, ur * 0.97, sh);
			float pen = smoothstep(radians(penumbra_size_deg), ur, sh);
			vec3 blood = vec3(0.86, 0.36, 0.20) * face * sqrt(lit) * mix(0.70, 1.0, smoothstep(0.0, ur, sh));
			moon_col = mix(moon_col * (1.0 - 0.32 * pen), blood, umbra);
			// Ashmonth's ash dims the moon and turns it orange, most when it is low.
			moon_col *= mix(vec3(1.0), vec3(0.78, 0.50, 0.26), ash * mix(0.93, 1.0, 1.0 - clamp(md.y * 3.0, 0.0, 1.0)));
		}
		// A soft halo when the moon is bright, mostly at night.
		float moon_halo = 0.16 * exp(-0.65 * mang / mr) * star_visibility * clamp(moon_brightness * 1.6, 0.0, 1.0);

		// The moon hides what is behind it (the stars, the sun) but not the
		// air in front of it, so a dark new moon by day is lost in the blue,
		// as ours is. Near the sun the air in front is let go, so a moon
		// crossing the sun reads as a dark bite out of it.
		float sr = radians(sun_size_deg);
		float near_sun = acos(clamp(dot(md, sd), -1.0, 1.0));
		float silhouette = smoothstep(sr + mr + radians(2.0), sr + mr, near_sun);
		col += night * above * (1.0 - moon_mask);
		col += MOON_HALO * mix(vec3(1.0), vec3(0.88, 0.65, 0.43), ash) * moon_halo * above;
		vec3 before_it = col * mix(1.0 - at_night, 0.25, silhouette);
		col = mix(col, before_it + moon_col, moon_mask * above);

		// The sun's disc, behind the moon and the clouds. It is brighter than any
		// paint: `blaze` is what it adds over white, for the glow round it.
		float sang = acos(clamp(dot(sd, d), -1.0, 1.0));
		float disc = smoothstep(sr, sr * 0.84, sang) * smoothstep(-0.03, 0.01, up) * (1.0 - moon_mask);
		col = mix(col, sun_color, disc);
		float blaze = disc;
		// A sun wholly behind the moon shows its corona.
		if (eclipse_totality > 0.001) {
			col += as_painted(corona(q) * eclipse_totality) * above * (1.0 - moon_mask);
		}

		// The clouds. None hang under the Marches' night, whose sky is its own.
		float clouds_here = 1.0 - marches;
		float cover = 0.0;
		if (alt > -1.0 && clouds_here > 0.001) {
			if (alt < BANKS_TOP) {
				vec2 uv = vec2(atan(d.x, -d.z) / TAU + banks_turn, clamp(1.0 - alt / BANKS_TOP, 0.001, 0.999));
				vec3 data = textureLod(clouds_banks, uv, 0.0).rgb;
				col = cloud_layer(col, data, smoothstep(BANKS_TOP, BANKS_TOP - 2.0, alt) * clouds_here, 0.09 + cloud_cut * 0.27, facing, cover);
				blaze *= 1.0 - cover;
			}
			if (alt > 3.0 && cloud_cut < 1.0) {
				vec2 uv = d.xz * 0.146 / (up + 0.09) + cloud_offset;
				vec3 data = texture(clouds_overhead, uv).rgb;
				col = cloud_layer(col, data, smoothstep(3.0, 17.0, alt) * 0.92 * clouds_here, cloud_cut, facing, cover);
				blaze *= 1.0 - cover;
			}
		}
		// The ash storm is nearer than everything: it goes over the moon, which
		// shows through the thin places and lights the ash round itself.
		if (marches > 0.001 && marches_design == 2 && up > -0.02) {
			vec4 storm = ash_eye(d);
			vec3 ash_col = as_painted(storm.rgb + vec3(0.15, 0.070, 0.032) * moon_brightness * exp(-mang / 0.17));
			col = mix(col, ash_col, storm.w * min(marches * 1.25, 1.0) * smoothstep(-0.02, 0.10, up) * mix(1.0, 0.50, moon_mask));
		}

		// The haze along the horizon, and nothing but haze below it.
		col = mix(col, fog_color, max(haze, smoothstep(0.0, -0.05, up)));
		COLOR = as_light(col) + sun_color * blaze * 4.0;
	}
}
