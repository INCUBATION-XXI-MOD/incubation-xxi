// A practical lamp's halo for the XXI lighting (XxiLighting; Sprint 17, look
// pass 3): a soft additive disc around the lamp's hot core, always facing the
// camera, about three times the core's radius -- the glow of the lamp in dusty
// air, not a second light. The depth test hides it behind what stands in
// front of the lamp.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled,
	shadows_disabled;

uniform vec3 colour = vec3(1.0, 0.64, 0.33);
// Look-development tuning (pass 3, by eye at the game camera): the glow at the
// core's edge, and the fall-off power of the disc.
uniform float strength = 1.6;
// Sprint 30: a modelled fixture's halo is a larger disc with a steeper fall-off
// (XxiLighting.MODEL_HALO_*), so it holds a few more pixels at the game camera
// round the same bright centre; the bare glass dome keeps FALLOFF (its own
// expression, unchanged).
uniform float falloff = 2.0;
const float FALLOFF = 2.0;
// Sprint 30: a modelled fixture's halo grows with the eye's distance, so a
// lamp holds its glow on screen at the game camera (about 14 m off) without
// a bloom disc close up: up to `far_grow` times larger and `far_gain` times
// stronger from FAR_FROM to FAR_TO metres. 0 / 1 (the glass dome): unchanged.
uniform float far_grow = 0.0;
uniform float far_gain = 1.0;
const float FAR_FROM = 5.0;
const float FAR_TO = 14.0;
varying float gain;

void vertex() {
	gain = 1.0;
	if (far_grow > 0.0) {
		float far = smoothstep(FAR_FROM, FAR_TO, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
		VERTEX *= 1.0 + far_grow * far;
		gain = mix(1.0, far_gain, far);
	}
	// Face the camera: the node's origin, the view's own axes.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float v = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = colour * strength * (falloff == FALLOFF ? pow(v, FALLOFF) : pow(v, falloff));
	if (far_grow > 0.0) {
		ALBEDO *= gain;
	}
}
