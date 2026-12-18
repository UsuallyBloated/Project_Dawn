shader_type sky;

// The sky of Project Dawn: a gradient keyed to the sun's height, a sun disc,
// one moon whose phase falls out of where it stands against the sun, a star
// field that turns about the celestial pole, a few named stars, a band of
// faint stars across the sky, a wandering planet and a layer of clouds.
//
// Nothing here reads TIME: autoloads/time_of_day.gd computes every direction
// and colour from the server's clock and pushes them as uniforms at a few
// hertz (see SKY_PUSH_HZ there), so every player sees the same sky and the
// ambient light is not re-made every frame. Directions are world unit
// vectors pointing FROM the viewer TOWARD the body (north is -Z, east +X).

// Sky colours, chosen by the sun's height (time_of_day.gd's colour table).
uniform vec3 zenith_color : source_color = vec3(0.24, 0.42, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.78, 0.86);
uniform vec3 ground_color : source_color = vec3(0.30, 0.27, 0.22);
uniform vec3 glow_color : source_color = vec3(1.0, 0.75, 0.45);  // the light round the sun, strongest at dawn and dusk
uniform float glow_strength = 0.4;
uniform float sky_energy = 1.0;

// The sun.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_size_deg = 1.6;     // angular radius of the disc

// The moon.
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_size_deg = 2.4;    // stylised: about nine times the real moon
uniform vec3 moon_color : source_color = vec3(0.92, 0.93, 1.0);
uniform float moon_dark_side = 0.02;  // how much of the unlit side shows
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

// Clouds.
uniform float cloud_cover = 0.45;     // 0 clear to 1 overcast
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade_color : source_color = vec3(0.62, 0.66, 0.74);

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
// Which of the three proposed designs: 0 the battle lines, 1 the marching
// stars, 2 the ash eye. The two not chosen come out when the user picks.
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

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash13(vec3(i, 1.7));
	float b = hash13(vec3(i + vec2(1.0, 0.0), 1.7));
	float c = hash13(vec3(i + vec2(0.0, 1.0), 1.7));
	float d = hash13(vec3(i + vec2(1.0, 1.0), 1.7));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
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

float fbm2(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise2(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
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
				float radius = r_px * (1.0 + 1.4 * mag * bright);
				float core = smoothstep(radius, radius * 0.25, ang);
				col += star_tint(fract(rnd.z * 3.17)) * core * (0.04 + 1.2 * mag) * bright;
			}
		}
	}
	return col;
}

// Every star: a sparse bright layer, a middle layer, and a dense field of
// faint ones that crowds toward the galaxy's band. `band` is the band at this
// point (band_at): its light crowds the faint stars in, its dust hides them.
vec3 star_field(vec3 d, float px, vec3 band) {
	float crowd = clamp(band.x * 5.0, 0.0, 1.0);
	vec3 col = star_layer(d, star_density * 0.6, 0.03, 1.5, px);
	col += star_layer(d, star_density * 1.5, 0.022, 0.45, px) * (1.0 - 0.5 * band.y);
	col += star_layer(d, star_density * 3.2, 0.03 + 0.22 * crowd, 0.26, px) * (1.0 - 0.8 * band.y);
	return col;
}

// The galaxy's band at `d`: x its light (0 to about 0.4) with the dust taken
// out, y the dust (0 to 0.85), z how near the bright core (0 to 1). Clumpy
// star clouds and fine wisps along it, wider and brighter at the core; lanes
// of dust that wander along it, thickest at its middle, and a dark rift down
// the middle near the core.
vec3 band_at(vec3 d) {
	vec3 bc = band_coords(d);
	float b = bc.x;
	float core = bc.z;
	float width = 0.085 + 0.12 * core;
	float off = b / width;
	if (abs(off) > 3.2) {
		return vec3(0.0, 0.0, core);
	}
	// The light of the unseen stars: a ridge broken into clouds and wisps.
	float clouds = fbm3(d * 7.0 + 11.0);
	float wisps = vnoise3(d * 41.0 + 5.0) * 0.6 + vnoise3(d * 90.0) * 0.4;
	float lumps = smoothstep(0.32, 0.82, clouds);
	float glow = exp(-off * off) * (0.12 + 0.88 * lumps * lumps) * (0.75 + 0.5 * wisps);
	glow += exp(-off * off * 0.3) * 0.10;  // a faint wide skirt
	glow *= 0.22 + 0.78 * core;
	// The dust.
	vec3 warp = vec3(vnoise3(d * 4.0 + 2.0), vnoise3(d * 4.0 + 9.0), vnoise3(d * 4.0 + 17.0)) - 0.5;
	float lanes = smoothstep(0.50, 0.76, fbm3(d * 22.0 + warp * 2.5));
	float rift_line = b - 0.025 * sin(bc.y * 5.0) - 0.012 * (vnoise3(d * 9.0) - 0.5);
	float rift = exp(-rift_line * rift_line / (0.0004 + 0.0014 * core)) * (0.3 + 0.7 * core);
	float dust = clamp(lanes * exp(-off * off * 1.4) * 0.8 + rift * 0.75, 0.0, 0.85);
	return vec3(glow * (1.0 - dust) * (0.30 + 0.14 * core), dust, core);
}

// The band's colour: a warm gold core, a paler, cooler far side; the edges
// of the dust redden what light gets through, as dust does.
vec3 band_color(vec3 band) {
	vec3 col = mix(vec3(0.80, 0.77, 0.80), vec3(1.0, 0.80, 0.58), band.z);
	return mix(col, col * vec3(1.0, 0.82, 0.68), band.y);
}

// The whole star sky at a direction in the star frame: the band and its stars.
vec3 star_sky(vec3 d, float px) {
	vec3 band = band_at(d);
	return band_color(band) * band.x + star_field(d, px, band);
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
		float r = max(0.0016 * (0.6 + 0.5 * b), px_global * 1.6);
		float core = smoothstep(r, 0.0, ang);
		float halo = exp(-ang / (r * 2.2)) * 0.25;
		col += named_star_colors[i].rgb * (core * 2.2 + halo) * b;
	}
	return col;
}

// Moon surface pattern: dark seas on a pale ground, fixed to the moon so it
// always shows the same face, as ours does.
float moon_albedo(vec3 n) {
	float seas = smoothstep(0.42, 0.6, vnoise3(n * 2.3 + vec3(4.0, 1.0, 7.0)));
	float grain = vnoise3(n * 11.0) * 0.12;
	return 1.0 - 0.45 * seas - grain;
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

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = d.y;
	vec3 sd = normalize(sun_dir);
	float sun_up = sd.y;

	// The gradient: horizon to zenith above, a fade to the ground below.
	float t = pow(clamp(up, 0.0, 1.0), 0.32);
	vec3 col = mix(horizon_color, zenith_color, t);
	col = mix(col, ground_color, smoothstep(0.0, -0.08, up));

	// The light round the sun, widest along the horizon when it is low.
	float to_sun = max(dot(d, sd), 0.0);
	float near_horizon = 1.0 - clamp(abs(up) * 3.0, 0.0, 1.0);
	float glow = pow(to_sun, 6.0) * 0.6 + pow(to_sun, 48.0) * 0.8;
	glow += near_horizon * pow(to_sun, 4.0) * 0.35;
	col += glow_color * glow * glow_strength;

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
		col = mix(col, col * 0.45 + vec3(0.12, 0.15, 0.27), in_shadow * k * 0.85);
		col += vec3(0.90, 0.45, 0.55) * belt * k * 0.26 * (1.0 - in_shadow);
	}
	col *= sky_energy;

	if (!AT_CUBEMAP_PASS) {
		// Everything from here on is drawn only where it is seen, never into
		// the ambient light the ground takes from the sky.
		float above = smoothstep(-0.02, 0.06, up);
		float px = max(length(fwidth(d)), 0.0002);
		vec3 sd_local = star_basis * d;
		vec3 wrong_local = wrong_basis * d;
		vec3 night = vec3(0.0);
		if (star_visibility > 0.001 && up > -0.05) {
			vec3 now_sky = star_sky(sd_local, px) + named(sd_local, px);
			if (wrongness > 0.001) {
				vec3 wrong_sky = star_sky(wrong_local, px) + named(wrong_local, px);
				now_sky = mix(now_sky, wrong_sky * vec3(1.0, 0.85, 1.15), wrongness);
			}
			// Stars sink into the haze near the horizon.
			night += now_sky * star_visibility * smoothstep(0.0, 0.25, up);
		}

		// The planet: a steady point, no twinkle, a little warmer than a star.
		vec3 wd = normalize(wanderer_dir);
		float wang = acos(clamp(dot(wd, d), -1.0, 1.0));
		float wvis = max(star_visibility, 0.15 * (1.0 - sky_energy));
		night += wanderer_color * smoothstep(0.0028, 0.0, wang) * wanderer_brightness * wvis;
		// At the Architect Alignment the Wanderer, beside the Keystone, burns
		// with a soft glow, and a faint pale ring stands round the pair: the
		// point every Architect site was built to look at.
		if (alignment > 0.001) {
			float halo = exp(-wang / 0.012) * 0.35;
			float ring = exp(-pow((wang - 0.085) / 0.016, 2.0)) * 0.035;
			night += vec3(0.85, 0.80, 1.0) * (halo + ring) * alignment * wvis;
		}

		// The Marches' night: the battle lines, over the stars and the planet
		// and under the moon, sinking into the haze at the horizon.
		if (marches > 0.001 && up > -0.02) {
			vec4 line_sky = vec4(0.0);
			if (marches_design == 0) {
				line_sky = marches_sky(d);
			} else if (marches_design == 1) {
				line_sky = marching_stars(d, px);
			} else {
				// Through the eye of the storm stands the Architects' sky.
				float in_eye = smoothstep(0.30, 0.22, length(marches_flat(d)));
				if (in_eye > 0.0) {
					line_sky.rgb = (star_sky(wrong_local, px) * 1.5 + named(wrong_local, px)) * vec3(0.86, 0.95, 1.2) * in_eye;
					line_sky.rgb += vec3(0.002, 0.006, 0.016) * in_eye;
					line_sky.w = in_eye;
				}
			}
			float shown = marches * smoothstep(-0.02, 0.16, up);
			float taken = line_sky.w * min(shown * 1.25, 1.0);
			night = night * (1.0 - taken) + line_sky.rgb * shown;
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
		if (mang < mr * 1.02) {
			float r2 = dot(q, q);
			moon_mask = smoothstep(1.0, 0.94, sqrt(r2));
			vec3 n = normalize(q.x * right + q.y * mup - sqrt(max(1.0 - r2, 0.0)) * md);
			float lit = smoothstep(-0.06, 0.12, dot(n, sd));
			// The face is fixed to the moon's own frame, not the screen.
			vec3 face = vec3(dot(n, right), dot(n, mup), dot(n, -md));
			float alb = moon_albedo(face);
			moon_col = moon_color * alb * (lit * 1.05 + moon_dark_side);
			// The world's shadow, opposite the sun: a moon in the half shadow
			// dims; in the dark shadow it turns the red of every sunset on the
			// world's rim at once, brightest near the shadow's edge. The edge
			// is drawn where it falls, so it crosses the face as a curve.
			float sh = acos(clamp(dot(d, -sd), -1.0, 1.0));
			float ur = radians(umbra_size_deg);
			float umbra = smoothstep(ur * 1.03, ur * 0.97, sh);
			float pen = smoothstep(radians(penumbra_size_deg), ur, sh);
			vec3 blood = vec3(0.62, 0.21, 0.09) * alb * lit * mix(0.28, 0.55, smoothstep(0.0, ur, sh));
			moon_col = mix(moon_col * (1.0 - 0.55 * pen), blood, umbra);
			// Ashmonth's ash dims the moon and turns it orange, most when it is low.
			moon_col *= mix(vec3(1.0), vec3(0.50, 0.19, 0.05), ash * mix(0.93, 1.0, 1.0 - clamp(md.y * 3.0, 0.0, 1.0)));
		}
		// A soft halo when the moon is bright, mostly at night.
		float moon_halo = exp(-mang / (mr * 1.6)) * 0.08 * star_visibility;

		// The moon hides what is behind it (the stars, the sun) but not the
		// air in front of it, so a dark new moon by day is lost in the blue,
		// as ours is. Near the sun the air in front is let go, so a moon
		// crossing the sun reads as a dark bite out of it.
		float sr = radians(sun_size_deg);
		float near_sun = acos(clamp(dot(md, sd), -1.0, 1.0));
		float silhouette = smoothstep(sr + mr + radians(2.0), sr + mr, near_sun);
		col = col + night * above * (1.0 - moon_mask);
		col = mix(col, col * mix(1.0, 0.08, silhouette) + moon_col, moon_mask * above);
		col += moon_color * mix(vec3(1.0), vec3(0.75, 0.38, 0.16), ash) * moon_halo * above;

		// The sun disc, under the clouds and behind the moon.
		float sang = acos(clamp(dot(sd, d), -1.0, 1.0));
		float disc = smoothstep(sr, sr * 0.82, sang) * smoothstep(-0.03, 0.01, up);
		col += sun_color * disc * 6.0 * smoothstep(-0.12, 0.0, sun_up) * (1.0 - moon_mask);
		// A sun wholly behind the moon shows its corona.
		if (eclipse_totality > 0.001) {
			col += corona(q) * eclipse_totality * above * (1.0 - moon_mask);
		}

		// Clouds: one layer on a flat ceiling, drawn over the stars and the
		// moon and the sun, lit by the sun's colour by day and the sky's by night.
		if (up > 0.0 && cloud_cover > 0.001) {
			vec2 uv = d.xz / (up + 0.12) * 0.55 + cloud_offset;
			float n = fbm2(uv * 1.6);
			float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n);
			// Two bands of shade give the flat, painted look of the scenery.
			float shade = smoothstep(0.0, 0.18, fbm2(uv * 1.6 + vec2(0.06, 0.04)) - n + 0.07);
			// By day the sun lights them; by night only the sky and the moon do,
			// so a cloud at night is a dark shape across the stars.
			float day_light = smoothstep(-0.10, 0.12, sun_up) * (1.0 - eclipse_dark);
			vec3 day_col = mix(cloud_shade_color, cloud_lit_color, shade) * mix(vec3(1.0), sun_color, 0.5);
			vec3 night_col = (zenith_color * 1.4 + horizon_color * 0.8) * mix(0.6, 1.0, shade)
				+ moon_color * moon_brightness * 0.06 * mix(0.5, 1.0, shade);
			vec3 lit_col = mix(night_col, day_col, day_light) * sky_energy;
			lit_col += glow_color * pow(to_sun, 8.0) * 0.6 * glow_strength;
			float fade = smoothstep(0.0, 0.18, up);
			// No cloud crosses the Marches' meeting point.
			float from_focus = length(d - normalize(marches_focus));
			fade *= 1.0 - marches * smoothstep(0.30, 0.06, from_focus);
			// Under the ash eye, and among the marching stars, there are none.
			fade *= marches_design == 0 ? 1.0 : 1.0 - marches;
			col = mix(col, lit_col, c * fade * 0.92);
		}
		// The ash storm is nearer than everything: it goes over the moon, which
		// shows through the thin places and lights the ash round itself.
		if (marches > 0.001 && marches_design == 2 && up > -0.02) {
			vec4 storm = ash_eye(d);
			vec3 ash_col = storm.rgb + vec3(0.15, 0.070, 0.032) * moon_brightness * exp(-mang / 0.17);
			col = mix(col, ash_col, storm.w * min(marches * 1.25, 1.0) * smoothstep(-0.02, 0.10, up) * mix(1.0, 0.50, moon_mask));
		}
	}

	COLOR = col;
}
