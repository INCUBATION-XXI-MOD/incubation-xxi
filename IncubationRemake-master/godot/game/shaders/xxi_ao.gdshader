// Contact darkening for the XXI lighting prototype (XxiLighting, Sprint 16):
// a screen-space ambient occlusion pass the Compatibility renderer has no
// built-in for. A full-screen quad, first of the transparent pass
// (render_priority -128), darkens the opaque picture by the occlusion it
// reads from the depth buffer -- before the grid, the markers and the effect
// sprites, which therefore stay untouched.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled,
	cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// Look-development tuning (Sprint 16), set by eye on _C_141 at the game
// camera (crates and units against the floor): the radius and strength
// here, the 0.12 bias against self-occlusion on flat ground, the fall-off
// band and the 3.4 gain in fragment() (radius 1.3, strength 0.9 since Sprint 17).
// The hemisphere radius in metres and the darkest the multiply goes.
uniform float radius = 1.3;
uniform float strength = 0.9;
const int SAMPLES = 12;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

vec3 view_at(vec2 screen, mat4 inverse_projection) {
	float depth = texture(depth_texture, screen).r;
	vec4 at = inverse_projection * vec4(vec3(screen, depth) * 2.0 - 1.0, 1.0);
	return at.xyz / at.w;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	float lit = 1.0;
	if (depth < 0.99999) {
		vec3 here = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
		vec3 normal = normalize(cross(dFdx(here), dFdy(here)));
#ifdef XXI_AO_EDGE
		// Sprint 156 r7 (XxiScenery spec `ao_edge`, only in the variant it builds): at a depth edge the screen
		// derivative spans the jump, the normal turns sideways and the edge's own pixels read as occluded -- a dotted
		// black line along every crate and beam. Each axis takes the one-sided difference with the smaller jump.
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vec3 east = view_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		vec3 west = view_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		vec3 north = view_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
		vec3 south = view_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
		vec3 along_x = abs(east.z - here.z) < abs(here.z - west.z) ? east - here : here - west;
		vec3 along_y = abs(north.z - here.z) < abs(here.z - south.z) ? north - here : here - south;
		normal = normalize(cross(along_x, along_y));
#endif
		if (dot(normal, here) > 0.0) {
			normal = -normal;
		}
		vec2 reach = vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1])
			* 0.5 * radius / max(-here.z, 0.1);
		// Interleaved gradient noise turns the spiral per pixel; the quad has
		// no blur pass, the noise is fine enough at this sample count.
		float turn = 6.2831853 * fract(52.9829189 * fract(dot(FRAGCOORD.xy,
			vec2(0.06711056, 0.00583715))));
		float occluded = 0.0;
		float used = 0.0;
		for (int i = 0; i < SAMPLES; i++) {
			float t = (float(i) + 0.5) / float(SAMPLES);
			float angle = turn + float(i) * 2.39996;
			vec2 offset = vec2(cos(angle), sin(angle)) * reach * sqrt(t);
			vec2 tap = SCREEN_UV + offset;
			if (tap.x < 0.0 || tap.y < 0.0 || tap.x > 1.0 || tap.y > 1.0) {
				continue;
			}
			used += 1.0;
			vec3 there = view_at(tap, INV_PROJECTION_MATRIX);
			vec3 to = there - here;
			float dist = length(to);
			occluded += max(dot(normal, to / max(dist, 1e-4)) - 0.12, 0.0)
				* (1.0 - smoothstep(radius * 0.6, radius * 1.6, dist));
		}
		lit = 1.0 - strength * clamp(occluded / max(used, 1.0) * 3.4, 0.0, 1.0);
	}
	// Black at the occluded share: a multiply by `lit` (blend_mul draws black
	// on the Compatibility renderer, measured 2026-11-13).
	ALBEDO = vec3(0.0);
	ALPHA = 1.0 - lit;
}
