// The wet floor's reflection for the XXI lighting (XxiMaterials; Sprint 17,
// `--xxi-light` only): the `next_pass` of a material-set face, drawn in the
// transparent pass over the face itself. Where the material's masks say
// water or damp, it marches the reflected ray through the depth buffer and
// mirrors what the frame already shows there -- the lit walls, the signs, the
// lamps' glass, the soldiers -- broken by the deck's grain; where the ray
// leaves the frame it mirrors the cold hall. The lamps' and the muzzle flash's
// own images come from the face's analytic specular (scene.gdshaderinc), which
// this adds to.
//
// Why screen space: the floor is opaque, and on the Compatibility renderer
// only the transparent pass may read the frame; a mirror camera would draw
// the scene twice; reflection probes would be static.
//
// Depth: the pass uses the face's own vertex position (no `POSITION`
// override), so its depth equals the face's and the default depth test draws
// it over the opaque face and nowhere else. Measured on _C_141 at the game
// camera (2026-11-13, the pass's pixels painted by |scene depth - VERTEX.z|):
// every pixel it drew was within 5 cm of the depth buffer's own reading at that
// pixel, 79 % within 1 cm -- the depth buffer's resolution at 20 m -- which
// also confirms the `(uv, depth) * 2 - 1` reconstruction used below. An
// earlier cut pushed the pass off its face by a hard-coded clip-space offset
// (its sign found by trial, the clip depth being reversed on this build).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled,
	shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D xxi_page_wet : filter_linear_mipmap, repeat_enable;
// Sprint 22: with XXI_PACKED_WATER (XxiMaterials.reflection_for, a round that
// packs its masks) `xxi_page_wet` is the `water` pack and the damp is its green.
#ifndef XXI_PACKED_WATER
uniform sampler2D xxi_page_damp : filter_linear_mipmap, repeat_enable;
#endif
uniform sampler2D xxi_detail_normal : filter_linear_mipmap, repeat_enable;
uniform float xxi_detail_period = 4.0;
uniform vec2 xxi_detail_origin = vec2(0.0);
global uniform float xxi_light;
// The lamps' table, whose rows 3 and 4 hold the mission's wet zones.
global uniform sampler2D xxi_lamps;

#include "res://game/shaders/xxi_wet_mask.gdshaderinc"

// Look-development tuning (Sprint 17, by eye on _C_141 at the game camera;
// pass 3 raised the water's share to 0.7): how much of the mirrored frame
// water and damp take at most (the game camera looks down steeply, where real
// water mirrors a few per cent), how far the grain bends the ray (damp: all
// round; water: along the line of sight, the streak), the march, and the cold
// the hall gives where the ray finds nothing.
const float WATER_SHARE = 0.7;
const float DAMP_SHARE = 0.22;
// Sprint 25: the share a fresh --xxi-fx pool of blood mirrors.
const float POOL_SHARE = 0.2;
const float WATER_STREAK = 0.35;
const float DAMP_RIPPLE = 0.22;
const int STEPS = 28;
const float FIRST_STEP = 0.12;
const float GROWTH = 1.17;
const vec3 HALL = vec3(0.07, 0.09, 0.12);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float scene_z(vec2 uv, mat4 inverse_projection) {
	float depth = texture(depth_texture, uv).r;
	vec4 at = inverse_projection * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
	return at.z / at.w;
}

vec2 to_screen(vec3 q, mat4 projection) {
	vec4 clip = projection * vec4(q, 1.0);
	return clip.xy / clip.w * 0.5 + 0.5;
}

void fragment() {
	// The zones wet an up-facing face only (as in scene.gdshaderinc's xxi_layers).
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = max(xxi_wet_share(xxi_wet_blur(xxi_page_wet, UV)),
		xxi_zone_share(world_pos.xz) * smoothstep(0.7, 0.95, up));
#ifdef XXI_PACKED_WATER
	float damp = texture(xxi_page_wet, UV).g;
#else
	float damp = texture(xxi_page_damp, UV).r;
#endif
	float share = max(wet * WATER_SHARE, damp * DAMP_SHARE);
	// Sprint 25: --xxi-fx blood lying in the floor mirrors as standing water does while it is fresh, a little
	// less (a dark, thick liquid); nothing without the layer.
	if (xxi_fx_pool_count > 0) {
		float pool_thick;
		vec3 pool_tint;
		float pool_wet;
		float pool_dry;
		float pool = xxi_fx_pool(world_pos.xz, pool_thick, pool_tint, pool_wet, pool_dry)
			* smoothstep(0.7, 0.95, up) * pool_wet;
		if (pool > 0.0) {
			wet = max(wet, pool);
			share = max(share, pool * POOL_SHARE);
		}
	}
	if (share < 0.01 || xxi_light <= 0.0) {
		discard;
	}
	vec2 at = (world_pos.xz - xxi_detail_origin) / xxi_detail_period;
	vec3 grain = texture(xxi_detail_normal, at).rgb * 2.0 - 1.0;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - world_pos;
	vec3 along = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4));
	vec3 spread = vec3(grain.x, 0.0, grain.y) * DAMP_RIPPLE;
	vec3 streak = along * dot(grain.xy, vec2(along.x, along.z)) * WATER_STREAK;
	vec3 n_world = normalize(vec3(0.0, 1.0, 0.0) + mix(spread, streak, wet));
	vec3 n = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	vec3 p = VERTEX;
	vec3 r = reflect(normalize(p), n);
	float t = FIRST_STEP;
	float last = 0.0;
	float found = 0.0;
	vec2 uv = SCREEN_UV;
	for (int i = 0; i < STEPS; i++) {
		vec3 q = p + r * t;
		uv = to_screen(q, PROJECTION_MATRIX);
		if (q.z > -0.05 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float behind = scene_z(uv, INV_PROJECTION_MATRIX) - q.z;
		if (behind > 0.0 && behind < 0.3 + t * 0.12) {
			// Halve back to the surface between the last miss and this hit.
			float lo = last;
			float hi = t;
			for (int k = 0; k < 5; k++) {
				float mid = (lo + hi) * 0.5;
				vec3 m = p + r * mid;
				vec2 m_uv = to_screen(m, PROJECTION_MATRIX);
				if (scene_z(m_uv, INV_PROJECTION_MATRIX) - m.z > 0.0) {
					hi = mid;
				} else {
					lo = mid;
				}
			}
			uv = to_screen(p + r * hi, PROJECTION_MATRIX);
			t = hi;
			found = 1.0;
			break;
		}
		last = t;
		t *= GROWTH;
	}
	vec2 edge = min(uv, 1.0 - uv);
	float fade = found * smoothstep(0.0, 0.08, min(edge.x, edge.y))
		* (1.0 - smoothstep(10.0, 16.0, t));
	// Damp blurs what it mirrors; standing water keeps it sharp.
	vec3 mirrored = textureLod(screen_texture, uv, mix(2.5, 0.0, wet)).rgb;
	float facing = clamp(dot(n, normalize(-p)), 0.0, 1.0);
	float fresnel = 0.35 + 0.65 * pow(1.0 - facing, 5.0);
	ALBEDO = mix(HALL, mirrored, fade);
	ALPHA = share * fresnel * mix(0.6, 1.0, fade);
}
