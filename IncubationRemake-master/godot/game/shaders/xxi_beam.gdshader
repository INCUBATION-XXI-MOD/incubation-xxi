// Sprint 234 r4 (scratch prototype): the faint dusty beam of a skylight shaft. An additive, unshaded prism from the roof pane down to the
// floor footprint; brightest where the side faces the camera, faded at the roof and at the floor. Presentation only.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

global uniform float xxi_light;

uniform vec3 beam_col : source_color = vec3(0.60, 0.68, 0.80);
uniform float beam_gain = 0.05;
uniform float beam_roof = 26.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - wpos);
	float f = abs(dot(normalize(wnorm), v));
	float h = clamp(wpos.y / beam_roof, 0.0, 1.0);
	float fade = smoothstep(0.0, 0.10, h) * (1.0 - smoothstep(0.55, 1.0, h));
	ALBEDO = beam_col * beam_gain * pow(f, 1.6) * (0.35 + 0.65 * (1.0 - h)) * fade * xxi_light;
}
