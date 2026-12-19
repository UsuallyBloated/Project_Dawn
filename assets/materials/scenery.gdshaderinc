// What every planted thing's shader shares (bark.gdshader, foliage.gdshader,
// rock.gdshader): its tint, the wind, and the cross-fade between its levels of
// detail. A thing is drawn as `near` out to its first distance, then `mid`,
// then `far` (ZoneFlora.LEVELS); each is a MultiMesh of its own, and every
// instance is let through only over its own stretch, so a tree changes by its
// own distance and not with its whole square. Over FADE of that distance both
// levels are drawn, each the other's pixels left out, so nothing pops.
//
// The distance is from the player's camera even in the shadow pass
// (MAIN_CAM_INV_VIEW_MATRIX), or a tree would lose its shadow by how far the
// sun stands.
uniform float lod_from = 0.0;
uniform float lod_to = 100000.0;
const float LOD_FADE = 0.12;

// 0 where the level is not drawn, 1 where it is drawn whole; negative while it
// fades in (it then takes the pixels the level before it gives up).
// Where the level throws a shadow (metres from the camera), which is not where
// it is seen: a crown is all cut out cards, the dearest thing there is to draw
// into a shadow map, so a tree's middle level shades for the near one close by
// and its crossed cards shade for both further off (ZoneFlora.LEVELS).
uniform float shadow_from = 0.0;
uniform float shadow_to = 0.0;

varying flat float lod_share;
varying flat vec3 instance_tint;

// The share this level has of an instance at `origin`.
// `in_shadow`: the sun's shadow pass, whose projection is parallel.
float level_share(vec3 origin, vec3 eye, bool in_shadow) {
	float d = distance(origin, eye);
	if (in_shadow) {
		return d >= shadow_from && d < shadow_to ? 1.0 : 0.0;
	}
	float lead = lod_from * (1.0 - LOD_FADE);
	if (d < lead || d > lod_to) {
		return 0.0;
	}
	if (lod_from > 0.0 && d < lod_from) {
		return -max((d - lead) / (lod_from - lead), 0.004);
	}
	float tail = lod_to * (1.0 - LOD_FADE);
	return d > tail ? max(1.0 - (d - tail) / (lod_to - tail), 0.004) : 1.0;
}

// Whether this pixel belongs to a level that has `share` of the instance.
bool level_keeps(float share, vec2 pixel) {
	float noise = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return share >= 0.0 ? noise < share : noise >= 1.0 + share;
}

// How the wind moves a point that gives way by `sway` (0 to 1): a slow lean of
// the whole plant in gusts that travel over the ground, and a quick flutter of
// its own (`own`, 0 to 1, sets each spray's beat).
vec3 wind_at(vec3 world, float sway, float own, float lean, float flutter) {
	float gust = sin(dot(world.xz, vec2(0.021, 0.017)) - TIME * 0.55) * 0.5 + 0.5;
	gust = 0.35 + 0.65 * gust * gust;
	float slow = sin(TIME * 1.1 + dot(world.xz, vec2(0.13, 0.11))) * 0.5 + 0.6;
	float quick = sin(TIME * (3.1 + own * 2.3) + own * 43.0);
	vec3 push = vec3(0.83, 0.0, 0.56) * slow * gust * lean * sway;
	push += vec3(0.35, 0.55, -0.45) * quick * gust * flutter * sway;
	return push;
}
