// The sky's colour each way before anything is drawn on it: no sun, stars or
// clouds. It is what sky.gdshader paints first and lights the world by, and what
// water.gdshader mirrors, so the water always mirrors the sky over it.

// Sky colours, chosen by the sun's height (data/sky_palette.gd), as painted.
// autoloads/time_of_day.gd sets them on the sky and scripts/zone/zone_water.gd
// hands them on to the water.
uniform vec3 zenith_color = vec3(0.06, 0.27, 0.48);
uniform vec3 mid_color = vec3(0.19, 0.42, 0.65);
uniform vec3 horizon_color = vec3(0.73, 0.85, 0.97);
uniform vec3 horizon_sunward_color = vec3(0.88, 0.93, 1.0);
uniform vec3 fog_color = vec3(0.71, 0.82, 0.91);
uniform vec3 glow_color = vec3(1.0, 0.92, 0.82);  // the light round the sun
uniform float glow_strength = 0.4;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);

// `d` is a unit direction and `above_alt` its height over the horizon in degrees,
// 0 below it.
vec3 sky_gradient(vec3 d, float above_alt) {
	vec3 sd = normalize(sun_dir);
	float up = d.y;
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
		float off_belt = (up - shadow_top - 0.06) / 0.06;
		float belt = exp(-off_belt * off_belt);
		float k = twilight * away;
		col = mix(col, col * 0.62 + vec3(0.10, 0.12, 0.20), in_shadow * k * 0.7);
		col += vec3(0.30, 0.10, 0.16) * belt * k * 0.6 * (1.0 - in_shadow);
	}
	return col;
}

// How much of the haze along the horizon lies over it.
float sky_haze(float above_alt) {
	return 0.43 * exp(-above_alt * 0.29);
}

// The light the world takes from the sky that way: the gradient under its haze,
// and nothing but haze below the horizon.
vec3 sky_light(vec3 d) {
	float above_alt = max(degrees(asin(clamp(d.y, -1.0, 1.0))), 0.0);
	vec3 col = mix(sky_gradient(d, above_alt), fog_color, max(sky_haze(above_alt), smoothstep(0.0, -0.05, d.y)));
	return pow(clamp(col, 0.0, 1.0), vec3(2.2));
}
