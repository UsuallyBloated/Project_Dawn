shader_type canvas_item;
// The world as the dead see it: drained of colour, cold, dark toward the
// edges. It reads what has been drawn behind it (the world; the HUD is drawn
// after it, so the HUD keeps its colour) and `amount` fades it in and out:
// 0 is the living world untouched, 1 is the full wash.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// What the grey world is tinted with, and how much of its light is kept.
uniform vec3 tint : source_color = vec3(0.62, 0.70, 0.80);
uniform float light_kept : hint_range(0.0, 1.0) = 0.9;
// How much darker the corners are than the middle.
uniform float edge_dark : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec3 world = texture(screen_texture, SCREEN_UV).rgb;
	float grey = dot(world, vec3(0.299, 0.587, 0.114));
	float edge = smoothstep(0.3, 1.0, length(UV - vec2(0.5)) * 1.6);
	vec3 dead = grey * tint * light_kept * (1.0 - edge_dark * edge);
	COLOR = vec4(mix(world, dead, amount), 1.0);
}
