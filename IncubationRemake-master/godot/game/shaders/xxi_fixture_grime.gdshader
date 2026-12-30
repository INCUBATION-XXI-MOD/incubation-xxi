shader_type spatial;

// The grime under a modelled wall fixture under `--xxi-light` ([XxiFixtures],
// sprint 30; sprint 31: drips): rust run-off from the housing's fixings and soot round it, a
// film a centimetre off the wall that darkens what the wall shows -- its page,
// the hall's light and the lamp's own spill on it: a share ALPHA of it is
// replaced by a near-black (soot) or a dark rust brown, so the stain takes the
// light the wall takes instead of being painted over it (blend_mul would be
// the true multiply, but it draws black on the Compatibility renderer; see
// xxi_ao.gdshader). Procedural and data-free: a few narrow drips run from each
// of the model's fixings (`fixings`: up to four points, metres from the lens
// centre, x across and y up; `fixing_count` of them), each wandering a little,
// broken by gaps and fading towards its end, with a faint wider stain; their
// lengths and widths come from `seed` (the fixture's place), no texture. UV: x
// across, y down; the quad is `size` metres, the fixture's lens centre `above`
// metres under its top edge. Look-development values, set by eye on _C_141 close up and at the game
// camera (qa/sprint30/NOTES.md).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform vec2 size = vec2(0.4, 1.6);
uniform float above = 0.3;
uniform float seed = 0.0;
uniform vec4 fixings_a = vec4(0.0);
uniform vec4 fixings_b = vec4(0.0);
uniform int fixing_count = 0;
// The stains' own colours (what a share ALPHA of the wall turns into): rust, a
// dark brown, in the drips; soot, near black, in the smudge round the
// housing. Kept darker than the hall's darkest wall, so a stain never lightens.
const vec3 RUST = vec3(0.022, 0.011, 0.005);
const vec3 SOOT = vec3(0.006, 0.006, 0.006);
// The smudge's radius round the lens centre (metres) and its share.
const float SMUDGE_RADIUS = 0.22;
const float SMUDGE = 0.22;
// Drips per fixing; a drip's width (metres, at its start: it narrows as it
// runs), its share at the core and in its faint stain (STAIN times its width),
// how far it wanders across (metres) and how long it may run (share of the film).
const int DRIPS = 3;
const vec2 DRIP_WIDTH = vec2(0.003, 0.009);
const float DRIP_CORE = 0.5;
const float DRIP_STAIN = 0.2;
const float STAIN = 5.0;
const float WANDER = 0.012;
const vec2 DRIP_LENGTH = vec2(0.2, 0.95);

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

// Smooth 1D value noise.
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// One fixing's drips at `m` (metres from the lens centre, x across, y DOWN).
float drips(vec2 m, vec2 fixing, float index, float run_length) {
	float sum = 0.0;
	for (int k = 0; k < DRIPS; k++) {
		float id = index * 7.0 + float(k) * 1.37;
		float start = -fixing.y;
		float length_m = mix(DRIP_LENGTH.x, DRIP_LENGTH.y, pow(hash(id + 0.3), 1.5)) * run_length;
		float t = (m.y - start) / max(length_m, 0.02);
		if (t < 0.0 || t > 1.0) {
			continue;
		}
		float x0 = fixing.x + (hash(id + 0.7) - 0.5) * 0.04
			+ (noise(m.y * 7.0 + id * 3.1) - 0.5) * 2.0 * WANDER * t;
		float width = mix(DRIP_WIDTH.x, DRIP_WIDTH.y, hash(id + 0.9)) * (1.0 - 0.5 * t);
		float dx = abs(m.x - x0);
		float core = 1.0 - smoothstep(width * 0.4, width, dx);
		float stain = 1.0 - smoothstep(0.0, width * STAIN, dx);
		float gaps = smoothstep(0.2, 0.5, noise(m.y * 16.0 + id * 5.3));
		float fade = pow(1.0 - t, 1.6) * smoothstep(0.0, 0.04, t);
		sum = max(sum, (DRIP_CORE * core * gaps + DRIP_STAIN * stain) * fade);
	}
	return sum;
}

void fragment() {
	vec2 m = vec2((UV.x - 0.5) * size.x, UV.y * size.y - above);
	// Across the film: soft edges, so no quad border shows.
	float sides = 1.0 - smoothstep(0.4, 0.5, abs(UV.x - 0.5));
	float run_length = max(size.y - above, 0.05);
	float rust = 0.0;
	for (int f = 0; f < 4; f++) {
		if (f >= fixing_count) {
			break;
		}
		vec4 pair = f < 2 ? fixings_a : fixings_b;
		vec2 fixing = (f % 2 == 0) ? pair.xy : pair.zw;
		rust = max(rust, drips(m, fixing, float(f), run_length));
	}
	// The smudge round the housing: soot where the lamp's heat and the hall's
	// dust settle.
	float smudge = SMUDGE * (1.0 - smoothstep(0.0, SMUDGE_RADIUS, length(m * vec2(1.0, 0.7))));
	// The film's top edge fades in over the housing.
	float top = smoothstep(0.0, 0.12, UV.y * size.y) * sides;
	float soot = clamp(smudge, 0.0, 1.0) * top;
	rust = clamp(rust, 0.0, 1.0) * top;
	ALPHA = 1.0 - (1.0 - soot) * (1.0 - rust);
	ALBEDO = mix(SOOT, RUST, rust / max(soot + rust, 1e-4));
}
