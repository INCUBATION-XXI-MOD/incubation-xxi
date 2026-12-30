shader_type spatial;
// The light on a mark: fresh blood is standing liquid with the floor's own wet response (its water
// reflectance, ripple and the hall it mirrors, the lamps' and the effect lights' images, and -- when the hall
// is lit -- what the frame shows along the reflected ray, as the wet floor's own pass xxi_wet.gdshader
// marches it); without the hall's lights it is a plain dark gloss: the effect lights' images and a faint
// sheen. As it dries the gloss goes. A casing glints; a scorch and a chip keep an ember for a second.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_fx_light.gdshaderinc"
#include "res://game/fx/shaders/xxi_mark.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

// The wet look lasts about a turn and a half of age (a turn is 60 s, XxiFx.TURN_SECONDS); this is its time
// constant.
const float WET_SECONDS = 70.0;
// The share of the mirrored frame a pool takes at most (the floor's water takes 0.7: blood is darker and
// thicker), and the march (shorter than the floor's: a pool is small and seen from above).
const float MIRROR_SHARE = 0.45;
const int STEPS = 16;
const float FIRST_STEP = 0.12;
const float GROWTH = 1.25;
// The pool's surface: its roughness when fresh (sharper than the floor's water ripple, so a lamp is a glint),
// the tilt of its slow swell, the share of a lamp's image the heart keeps (drawn on a dark absorbing liquid);
// the rim's roughness and the share of the lamps' light its meniscus gives back; the share of the hall's
// cold reflection; the gloss left on dried blood (a fifth: the critic's "about 20 % by turn 10"). Tuned on the
// _C_141 frames of qa/sprint20.
const float GLOSS_ROUGH = 0.05;
const float SWELL = 0.12;
const float LAMP_IMAGE = 0.8;
const float RIM_ROUGH = 0.3;
const float RIM_SHEEN = 0.025;
const float ENV_SHARE = 0.35;
const float DRY_SHEEN = 0.2;
// Without the hall's lights: a faint sheen of this colour on the thick of a fresh pool.
const vec3 PLAIN_SHEEN = vec3(0.10, 0.09, 0.09);

// Sprint 81: a fragment's wet chitin -- its roughness, reflectance and the share of the hall's cold it mirrors.
const float LUMP_ROUGH = 0.22;
const float LUMP_F0 = 0.06;
const float LUMP_ENV = 0.8;

void vertex() {
	v_info = CUSTOM0.xyz;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

// What the frame shows along the ray reflected at view-space point `p` about view-space normal `n`; `found`
// is 0 where the ray leaves the frame or finds nothing.
vec3 mirrored(vec3 p, vec3 n, mat4 projection, mat4 inverse_projection, out float found) {
	vec3 r = reflect(normalize(p), n);
	float t = FIRST_STEP;
	vec2 uv = vec2(0.5);
	found = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 q = p + r * t;
		uv = to_screen(q, projection);
		if (q.z > -0.05 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float behind = scene_z(uv, inverse_projection) - q.z;
		if (behind > 0.0 && behind < 0.3 + t * 0.15) {
			found = 1.0;
			break;
		}
		t *= GROWTH;
	}
	vec2 edge = min(uv, 1.0 - uv);
	found *= smoothstep(0.0, 0.08, min(edge.x, edge.y)) * (1.0 - smoothstep(8.0, 12.0, t));
	return textureLod(screen_texture, uv, 0.0).rgb;
}

void fragment() {
	float age = now - v_info.y;
	if (age < 0.0) {
		discard;
	}
	vec3 m = xxi_mark(UV, v_info.x, COLOR.a, age);
	float kind = m.z;
	if (m.x < 0.02) {
		discard;
	}
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - v_world);
	vec3 col = vec3(0.0);
	if (xxi_is_blood(kind)) {
		// Wet for about a turn and a half of age, then a residue of sheen: dried blood keeps a dull gloss.
		float wet = mix(DRY_SHEEN, 1.0, exp(-age / WET_SECONDS)) * m.x;
		float heart = smoothstep(0.02, 0.3, m.y);
		vec2 p = UV * 2.0 - 1.0;
		vec2 out_dir = length(p) > 1e-3 ? normalize(p) : vec2(0.0);
		vec3 f0 = vec3(XFX_WATER_F0);
		// The heart: a thick liquid with a slow swell, so a lamp is a few tight glints, not one disc the size of
		// the pool.
		vec2 swell = vec2(xxi_fbm(p * 5.0 + v_info.x * 17.0), xxi_fbm(p * 5.0 + v_info.x * 29.0 + 5.0)) - 0.5;
		vec3 n = normalize(vec3(swell.x * SWELL, 1.0, swell.y * SWELL));
		float rough = mix(GLOSS_ROUGH, 0.45, smoothstep(0.0, WET_SECONDS * 2.0, age));
		vec3 spec = xfx_specular(v_world, n, eye, rough, f0) * LAMP_IMAGE * heart;
		// The rim: the meniscus tilts down to the floor and catches the light round about -- a thin lighter line,
		// as bright as the lamps there make it.
		float rim = (1.0 - heart) * smoothstep(0.0, 0.12, m.x);
		vec3 n_rim = normalize(vec3(out_dir.x * 0.6, 1.0, out_dir.y * 0.6));
		vec3 rim_light = (xfx_specular(v_world, n_rim, eye, RIM_ROUGH, f0)
			+ xfx_diffuse(v_world, n_rim) * RIM_SHEEN) * rim;
		float facing = clamp(dot(n, eye), 0.0, 1.0);
		vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - facing, 5.0);
		vec3 r = reflect(-eye, n);
		vec3 env;
		if (xfx_lit()) {
			// What the hall gives a smooth surface, kept low: on the near-black heart a full share read as a
			// blue-grey blob (critic round 1); the frame along the reflected ray adds the lit things round about.
			env = mix(XFX_ENV_LOW, XFX_ENV_HIGH, clamp(r.y, 0.0, 1.0)) * ENV_SHARE;
			vec3 n_view = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
			float found;
			vec3 frame = xfx_to_linear(mirrored(VERTEX, n_view, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, found));
			env = mix(env, frame, found * MIRROR_SHARE);
		} else {
			env = PLAIN_SHEEN;
		}
		col = (spec + rim_light + env * fresnel * heart) * wet;
	} else if (kind == KIND_CASING) {
		// Brass: a metal, its reflectance its own colour; and the hall's cold in it.
		vec3 f0 = xfx_to_linear(COLOR.rgb);
		vec3 n = normalize(vec3(0.0, 1.0, 0.0) + vec3(0.0, 0.0, (UV.y * 2.0 - 1.0) * 0.8));
		col = xfx_specular(v_world, n, eye, 0.3, f0) * m.x * m.y
			+ f0 * (xfx_lit() ? XFX_ENV_HIGH : PLAIN_SHEEN) * m.x * m.y * 0.6;
	} else if (kind == KIND_LUMP) {
		// Sprint 81: a fragment's wet top -- the lamps' and the effect lights' glints on its dome, and the hall's cold
		// mirrored at its grazing flanks; nothing on its contact shadow.
		float solid = smoothstep(0.0, 0.12, m.y);
		vec3 n = xxi_lump_normal(UV, v_world, m.y);
		vec3 f0 = vec3(LUMP_F0);
		vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 5.0);
		vec3 r = reflect(-eye, n);
		vec3 env = xfx_lit() ? mix(XFX_ENV_LOW, XFX_ENV_HIGH, clamp(r.y, 0.0, 1.0)) : PLAIN_SHEEN;
		col = (xfx_specular(v_world, n, eye, LUMP_ROUGH, f0) + env * fresnel * LUMP_ENV) * solid;
	} else if (kind == KIND_BLAST) {
		// Sprint 301: embers in the scorch, flickering and going out over several seconds.
		vec2 p = UV * 2.0 - 1.0;
		float grain = xxi_vnoise(p * 27.0 + v_info.x * 23.0);
		float patchy = xxi_fbm(p * 3.5 + v_info.x * 11.0);
		float fleck = smoothstep(0.7, 0.9, grain) * smoothstep(0.42, 0.66, patchy);
		float flicker = 0.7 + 0.3 * sin(age * 6.0 + grain * 40.0);
		float cool = exp(-age / 7.0);
		// Cracks still glowing through the char at the heart.
		float crack = (1.0 - smoothstep(0.0, 0.035, abs(xxi_fbm(p * 6.0 + v_info.x * 41.0) - 0.5)))
			* smoothstep(0.45, 0.7, xxi_fbm(p * 2.5 + v_info.x * 3.0));
		col = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.3, 0.03), cool) * (fleck * 1.6 + crack * smoothstep(0.4, 0.8, m.y))
			* cool * flicker * m.y * 0.85
			+ vec3(0.5, 0.13, 0.02) * exp(-age * 0.9) * m.y * m.y * patchy;
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float ember = exp(-age * 1.4) * m.y * m.y;
		col = vec3(0.9, 0.38, 0.1) * ember * (0.4 + 0.6 * xxi_fbm(p * 5.0 + v_info.x * 7.0)) * 0.8;
	}
	col *= 1.0 - xfx_haze(-VERTEX.z);
	ALBEDO = xfx_to_srgb(col * xxi_alive(v_info.z));
	ALPHA = 1.0;
}
