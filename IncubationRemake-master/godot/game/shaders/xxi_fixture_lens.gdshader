shader_type spatial;

// A modelled lamp fixture's lens under `--xxi-light` ([XxiFixtures], sprint 30):
// frosted glass lit from inside. Unshaded -- the glass shows its lamp's light,
// not the hall's sun on its outside, so a lens on a wall the sun misses (the
// _C_141 bare-wall bulkhead) is as lit as the others. The glTF's emission map
// is the bulb's hot spot; the glass keeps GLASS_FLOOR of the peak where the
// hot spot is not (the frosting scatters it). Sprint 31: the dome darkens
// towards its rim (RIM_DARK seen edge-on: the frosting's glow is brightest
// where the eye looks through it straight), and the glow is eased through a
// soft exponential shoulder towards CEILING -- the gradient from the hot spot
// to the rim stays (sprint 30's knee pressed most of the glass to one flat
// cream). `energy` and `tint`
// come from the lamp (XxiFixtures.lens_energy, its colour towards white).
// Look-development values, set by eye on _C_141 at the game camera and close up
// (qa/sprint30/NOTES.md).
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D emit_map : hint_default_white, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0, 0.73, 0.5);
uniform float energy = 1.6;
const float GLASS_FLOOR = 0.35;
const float RIM_DARK = 0.45;
const float CEILING = 1.4;
// Seen from afar (the game camera, about 14 m), the lens is a few pixels: it
// takes up to FAR_GAIN times its glow and a ceiling of FAR_CEILING from
// FAR_FROM to FAR_TO metres, so each lamp is the brightest point of its wall
// on screen; close up (under FAR_FROM) it is the frosted dome above.
const float FAR_FROM = 5.0;
const float FAR_TO = 14.0;
const float FAR_GAIN = 2.2;
const float FAR_CEILING = 2.8;
const float FAR_EVEN = 0.8;

void fragment() {
	float hot = texture(emit_map, UV).r;
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float far = smoothstep(FAR_FROM, FAR_TO, length(VERTEX));
	// Afar the dome is a few pixels: its gradient would only dim them, so it
	// fades out (FAR_EVEN of it) and the whole lens takes the hot spot's glow.
	float profile = mix(GLASS_FLOOR, 1.0, hot * hot) * mix(RIM_DARK, 1.0, sqrt(facing));
	float glow = energy * mix(profile, 1.0, FAR_EVEN * far) * mix(1.0, FAR_GAIN, far);
	float ceiling = mix(CEILING, FAR_CEILING, far);
	ALBEDO = tint * ceiling * (1.0 - exp(-glow / ceiling));
}
