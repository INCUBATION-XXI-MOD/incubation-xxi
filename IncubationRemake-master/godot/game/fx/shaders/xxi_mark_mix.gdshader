shader_type spatial;
// The stain itself, lit as the floor under it is (xxi_fx_light.gdshaderinc). Alpha mix, not multiply: the
// compatibility renderer's multiply blend is a different equation from the other renderers', and a stain must
// read the same everywhere. Drawn before every other transparent thing (render priority, XxiFx), so the
// grid, the reach overlay and the markers stay on top of it.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_fx_light.gdshaderinc"
#include "res://game/fx/shaders/xxi_mark.gdshaderinc"

// Blood on the floor: the page's own colour at this value when the hall is lit (the floor's own grade takes
// its page to 0.42), at this one when it is not (iteration 1's stain).
const float STAIN_LIT = 0.2;
const float STAIN_PLAIN = 0.62;
// A turn is 60 s of age (XxiFx.TURN_SECONDS): tacky after a turn or two, dry by about seven.
const float DRY_FROM = 20.0;
const float DRY_BY = 420.0;

// Sprint 81: a fragment's matter at this share of its colour (the chunks' dark chitin, as thrown), and the contact
// shadow round it.
const float LUMP_VALUE = 0.9;
const float LUMP_SHADOW = 0.04;

void vertex() {
	v_info = CUSTOM0.xyz;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float age = now - v_info.y;
	if (age < 0.0) {
		discard;
	}
	vec3 m = xxi_mark(UV, v_info.x, COLOR.a, age);
	float kind = m.z;
	vec3 tint = xfx_to_linear(COLOR.rgb);
	float dry = smoothstep(DRY_FROM, DRY_BY, age);
	vec3 col;
	float a;
	if (xxi_is_blood(kind)) {
		// Thick in the heart and darker there; the thin rim keeps more of the colour. Drying darkens and
		// browns it, and leaves the rim darker than the heart (the film shrinks to its edge).
		// The heart near black, the thin rim lighter.
		col = xfx_blood(tint, dry) * (xfx_lit() ? STAIN_LIT : STAIN_PLAIN) * mix(1.1, 0.28, m.y);
		col *= mix(1.0, 0.6, dry);
		float rim = 1.0 - smoothstep(0.0, 0.35, m.y);
		col *= 1.0 - 0.35 * dry * rim;
		a = m.x * mix(0.96, 0.85, dry) * mix(0.85, 1.0, smoothstep(0.0, 0.25, m.y));
	} else if (kind == KIND_CASING) {
		// Brass, darker at the edge of the cylinder (sprint 25: brighter, so a lying case reads at the game camera).
		col = tint * mix(0.8, 2.0, m.y);
		a = m.x;
	} else if (kind == KIND_LUMP) {
		// Sprint 81: a fragment -- its dark matter lit through its dome (darker towards its foot), on a contact
		// shadow; the light of its top is the gloss pass's (xxi_mark_add).
		vec3 n_lump = xxi_lump_normal(UV, v_world, m.y);
		float solid = smoothstep(0.0, 0.12, m.y);
		vec3 matter = tint * LUMP_VALUE * (0.45 + 0.55 * m.y) * xfx_diffuse(v_world, n_lump);
		col = mix(vec3(LUMP_SHADOW) * xfx_diffuse(v_world, vec3(0.0, 1.0, 0.0)), matter, solid);
		a = mix(m.x, 1.0, solid);
	} else {
		// Soot: the darkest at the heart. A chip's heart is scraped bare: the metal under the paint.
		col = tint * (0.55 + 0.45 * (1.0 - m.y));
		a = m.x * (kind == KIND_CHIP ? 0.85 : (kind == KIND_BLAST ? 0.95 : 0.78)) * mix(1.0, 0.75, dry);
		if (kind == KIND_CHIP) {
			float bare = smoothstep(0.55, 0.85, m.y) * (0.6 + 0.4 * xxi_fbm((UV * 2.0 - 1.0) * 9.0 + v_info.x * 5.0));
			col = mix(col, vec3(0.16, 0.16, 0.17), bare);
		}
	}
	if (kind == KIND_BLAST) {
		// Sprint 301: an explosion's scorch is burnt black at its heart and sooty brown at its tongues.
		col = mix(vec3(0.016, 0.011, 0.008), vec3(0.003, 0.0028, 0.0028), smoothstep(0.1, 0.75, m.y));
		a = clamp(m.x * 1.25, 0.0, 0.96) * mix(1.0, 0.85, dry);
	}
	if (kind != KIND_LUMP) {
		// (Sprint 81: a fragment is lit through its own dome above.)
		col *= xfx_diffuse(v_world, vec3(0.0, 1.0, 0.0));
	}
	float haze = xfx_haze(-VERTEX.z);
	col = mix(col, XFX_HAZE_COLOUR, haze);
	ALBEDO = xfx_to_srgb(col);
	ALPHA = clamp(a, 0.0, 1.0) * xxi_alive(v_info.z);
}
