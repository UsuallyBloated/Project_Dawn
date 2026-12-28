shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// The leaded glass of a window with a room behind it (scripts/zone/zone_town.gd
// material_for "pane"). From near by it is old clear glass: the room shows
// through it from the street and the street from the room, behind the leads.
// Further off it thickens into the painted glass every other window wears, dark
// by day and lit at night, which is where the rooms themselves stop being drawn
// (scripts/zone/zone_insides.gd): nobody sees them go.
//
// Drawn over everything else that is seen through (its material's render
// priority), or the sea would be drawn over the leads of a window that looks
// out on it.

// The painted glass, and the leads cut out of it: white on a pane, black on a
// lead.
uniform sampler2D painted_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panes_tex : filter_linear_mipmap_anisotropic, repeat_enable;
// Nearer than this (metres) the glass is clear, and from this on painted.
uniform float clear_to = 20.0;
uniform float painted_from = 36.0;
// How much of the painted glass is left on a clear pane, straight on and seen
// along the wall.
uniform float film : hint_range(0.0, 1.0) = 0.10;
uniform float film_edge : hint_range(0.0, 1.0) = 0.62;
// The light in it at night (ZoneTown sets it by the clock).
uniform vec3 glow_color : source_color = vec3(1.0, 0.62, 0.28);
uniform float glow = 0.0;

void fragment() {
	vec3 painted = texture(painted_tex, UV).rgb;
	float pane = smoothstep(0.12, 0.6, texture(panes_tex, UV).r);
	float far = smoothstep(clear_to, painted_from, length(VERTEX));
	float along = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float glass = mix(mix(film, film_edge, along), 1.0, far);
	ALBEDO = painted;
	ALPHA = mix(1.0, glass, pane);
	ROUGHNESS = mix(0.7, 0.16, pane);
	SPECULAR = mix(0.2, 0.6, pane);
	// The lamps behind it, seen from outside only: from the room the glass is
	// only as bright as the night beyond it. Near by the lamps are seen
	// themselves, and it keeps a little of their light.
	if (FRONT_FACING) {
		EMISSION = glow_color * glow * texture(panes_tex, UV).r * mix(0.18, 1.0, far);
	}
}
