// Sprint 235 r3 (scratch prototype): haze / steam sheet over the slag lake: additive warm wisps, world space, rising and drifting; the deck hides it.
shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, fog_disabled;

// s242 trim: gain -25 %, tint desaturated ~22 % (was 0.6 and 1.0, 0.38, 0.1)
uniform float gain = 0.30;
uniform vec3 tint : source_color = vec3(0.88, 0.42, 0.2);
uniform vec2 drift = vec2(0.22, 0.08);
uniform float seed = 0.0;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz + seed + wpos.y * vec2(7.3, 3.1);
	vec2 q = p * 0.07 - drift * TIME * 0.35;
	float n = vnoise(q) * 0.55 + vnoise(q * 2.3 + 7.0 - drift * TIME * 0.2) * 0.3 + vnoise(q * 5.1 + 3.0) * 0.15;
	float m = smoothstep(0.42, 0.78, n) * (0.6 + 0.4 * clamp((wpos.y + 8.0) * -0.25 + 1.0, 0.0, 1.0));
	ALBEDO = tint * m * gain;
}
