shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
// Snow with thickness on the winter props: the mound XxiSnowMound builds over each flat "snow" quad. COLOR.r is the
// share of the full height (0 at the edge); the colour is the wall snow's, kept low (dark mood).
uniform float value = 0.9;
uniform float lift = 0.16;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float high = COLOR.r;
	float px = max(length(dFdx(wpos.xz)), length(dFdy(wpos.xz)));
	// a ragged, grainy edge where the mound runs out
	float ragged = vn(wpos.xz * 17.0) * 0.6 + vn(wpos.xz * 47.0) * 0.4;
	if (high < 0.04 + ragged * 0.22) {
		discard;
	}
	float grain = (vn(wpos.xz * 55.0) - 0.5) * (1.0 - smoothstep(0.2, 0.65, px * 55.0));
	vec3 snow = vec3(0.76, 0.815, 0.885) * value;
	snow *= 1.0 + 0.10 * (vn(wpos.xz * 4.0) - 0.5) + 0.12 * grain;
	snow *= mix(vec3(0.78, 0.82, 0.90), vec3(1.0), smoothstep(0.1, 0.8, high));
	ALBEDO = snow;
	EMISSION = snow * lift;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
	METALLIC = 0.0;
}
