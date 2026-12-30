shader_type spatial;
// XXI (--xxi-fx): the four markers round the selected unit (A_ARROW, BlobModels.set_skin). Own drawing, no
// picture: one chevron on the model's rhombus, pointing at the unit, green with a dark edge. The records, the model, its
// motion and its timing are the game's; only the material differs.
render_mode unshaded, cull_disabled, fog_disabled, blend_mix, depth_draw_never;

uniform vec3 colour : source_color = vec3(0.322, 0.851, 0.588);
uniform vec3 edge : source_color = vec3(0.016, 0.063, 0.043);
uniform float opacity = 0.95;
// The face's rectangle in its page (geometry A00: u 28608..31424, v 15936..18880 of 32768).
const vec2 UV_MIN = vec2(0.873046875, 0.486328125);
const vec2 UV_SIZE = vec2(0.0859375, 0.08984375);
// 1 when the chevron points to the model's far end (the unit), 0 to its origin.
const float FAR_TIP = 1.0;
// Chevron in units of the model's length: tip, arm ends (half width, position), half thickness, dark edge.
const float TIP = 0.24;
const vec2 ARM = vec2(0.275, 0.48);
const float HALF = 0.057;
const float EDGE = 0.040;

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void fragment() {
	vec2 st = (UV - UV_MIN) / UV_SIZE;
	float along = (st.x + 1.0 - st.y) * 0.5;
	float across = (st.x + st.y - 1.0) * 0.518;
	vec2 p = vec2(abs(across), mix(along, 1.0 - along, FAR_TIP));
	vec2 out_dir = normalize(ARM - vec2(0.0, TIP));
	// The arm ends are cut square.
	float d = max(segment(p, vec2(0.0, TIP), ARM), dot(p - ARM, out_dir) + HALF * 0.6);
	float soft = max(fwidth(d), 0.004);
	float core = 1.0 - smoothstep(HALF - soft, HALF + soft, d);
	float outer = 1.0 - smoothstep(HALF + EDGE - soft, HALF + EDGE + soft, d);
	ALBEDO = mix(edge, colour, core);
	ALPHA = outer * opacity * mix(0.78, 1.0, core);
}
