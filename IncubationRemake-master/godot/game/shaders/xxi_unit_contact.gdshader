// `--xxi-units` (XxiUnits, sprint 26): the soft contact shadow under a unit,
// a flat disc just above the floor under the unit's node, so it follows the
// unit wherever its node goes. Black laid on at a share falling from the
// centre: a tight core under the feet and a wide soft skirt. Never on a body
// (the stencil mark, XxiUnits.STENCIL_MARK) and drawn before the ambient
// occlusion pass (XxiUnits.PRIORITY_CONTACT). XxiUnits.set_active() sets
// `strength` to 0 outside the enhanced preset, which hides it without a rebuild.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 64;

// Look-development tuning (sprint 26, qa/sprint26/NOTES.md): the darkest share
// at the centre (XxiUnits.CONTACT_STRENGTH), the core's radius as a share of the
// disc's, and the skirt's share of the darkening.
uniform float strength = 0.0;
const float CORE = 0.35;
// The skirt's share of the darkening (sprint 26: 0.8; sprint 39b under the lamps less, for a darker core at the
// feet: XxiUnits.LAMPS_CONTACT_SKIRT).
uniform float skirt = 0.8;
instance uniform float bounce_gain = 0.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float wide = 1.0 - smoothstep(0.1, 1.0, r);
	float core = 1.0 - smoothstep(0.0, CORE, r);
	ALBEDO = vec3(0.0);
	ALPHA = clamp(strength * (skirt * wide + (1.0 - skirt) * core), 0.0, 1.0);
	if (bounce_gain > 0.0) {
		// Composite a muted bounce behind a narrow black footprint in one pass.
		float foot = 1.0 - smoothstep(0.06, 0.43, r);
		float shade = strength * (0.94 * foot + 0.06 * wide);
		float bounce = strength * 0.16 * (1.0 - smoothstep(0.12, 0.85, r)) * (1.0 - shade);
		ALPHA = mix(ALPHA, shade + bounce, bounce_gain);
		ALBEDO = vec3(0.38, 0.42, 0.45) * (bounce_gain * bounce / max(ALPHA, 0.00001));
	}
}
