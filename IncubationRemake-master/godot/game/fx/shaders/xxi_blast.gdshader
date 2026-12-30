shader_type spatial;
// Sprint 301, --xxi-fx `fxexplo`: the explosion's volumes (XxiBlast) -- camera-facing quads, one shader for both
// the flame (hot core to cool edge) and the smoke (lit from inside while young), premultiplied so a hot part adds
// and a sooty part covers. UV = the quad's 0..1 square (v 0 at the top); UV2.x = age 0..1; UV2.y = seed (0..1),
// plus 2 for flame; COLOR.g = the glow inside the smoke, COLOR.a = opacity.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_fx_light.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// A quad fades over this many metres before it meets the scene, so it has no cut line on the floor.
const float SOFT_METRES = 0.35;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.07 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s / 0.9375;
}

vec3 ramp(float h) {
	vec3 c = mix(vec3(0.10, 0.04, 0.03), vec3(0.55, 0.09, 0.02), smoothstep(0.0, 0.3, h));
	c = mix(c, vec3(0.97, 0.38, 0.04), smoothstep(0.3, 0.55, h));
	c = mix(c, vec3(1.0, 0.72, 0.2), smoothstep(0.55, 0.78, h));
	return mix(c, vec3(1.0, 0.95, 0.78), smoothstep(0.8, 1.0, h));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = UV2.x;
	float flame = step(1.5, UV2.y);
	float seed = UV2.y - 2.0 * flame;
	vec2 q = p * 1.8 + seed * 37.0;
	q.y += age * 1.6;
	vec2 warp = vec2(fbm(q), fbm(q + vec2(5.2, 1.3))) - 0.5;
	float n = fbm(q * 1.7 + warp * 2.6);
	float r = length(p + warp * 0.6);
	float dens = 1.0 - smoothstep(0.3, 1.0, r + (0.55 - n) * 1.1);
	// It breaks up as it ages: the thin parts of the noise go first.
	dens *= smoothstep(age * 0.6 - 0.1, age * 0.6 + 0.2, n);
	dens *= 1.0 - smoothstep(0.85, 1.0, length(p));
	float scene = texture(depth_texture, SCREEN_UV).r;
	vec4 at = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, scene) * 2.0 - 1.0, 1.0);
	float soft = clamp((VERTEX.z - at.z / at.w) / SOFT_METRES, 0.0, 1.0);
	dens *= soft;
	if (dens * COLOR.a < 0.004) {
		discard;
	}
	vec3 col;
	float a;
	if (COLOR.r > 0.5) {
		// Set 3 only. Reuse the advected field for pockets of fuel and
		// broken, side-lit curls of soot. Keep the edge opaque as it cools.
		float fold = vnoise(q * 12.0 + warp * 7.0);
		float fuel = n + 0.16 * (fold - 0.5);
		float heat = clamp(1.18 - 1.15 * age - 0.72 * r + 1.8 * (fuel - 0.5), 0.0, 1.0);
		float ridge = clamp(0.52 - p.y * 0.38 - warp.x + (fold - n) * 0.32, 0.0, 1.0);
		vec3 ash = mix(vec3(0.038, 0.031, 0.032), vec3(0.24, 0.23, 0.225), ridge * ridge);
		a = dens * COLOR.a * (1.0 - smoothstep(0.48, 1.0, age));
		if (flame > 0.5) {
			vec3 fire = mix(ash, vec3(0.83, 0.15, 0.012), smoothstep(0.08, 0.44, heat));
			fire = mix(fire, vec3(1.0, 0.62, 0.09), smoothstep(0.4, 0.76, heat));
			fire = mix(fire, vec3(1.0, 0.96, 0.73), smoothstep(0.72, 1.0, heat));
			col = fire * a;
			a *= 1.0 - 0.22 * heat;
		} else {
			float firelight = COLOR.g * exp(-age * 6.0) * smoothstep(0.26, 0.61, fuel);
			col = (ash + vec3(1.0, 0.32, 0.043) * firelight * (0.85 + p.y * 0.55)) * a;
		}
	} else if (flame > 0.5) {
		float heat = clamp(1.1 - age * 1.2 - r * 0.75 + (n - 0.55) * 1.8, 0.0, 1.0);
		a = dens * COLOR.a * (1.0 - smoothstep(0.6, 1.0, age));
		col = ramp(heat) * a;
		// The hot heart adds its light over what is behind; the cool edge covers it with soot.
		a *= mix(0.95, 0.45, smoothstep(0.25, 0.8, heat));
	} else {
		a = dens * COLOR.a * (1.0 - smoothstep(0.35, 1.0, age));
		vec3 light = min(xfx_diffuse(v_world, vec3(0.0, 1.0, 0.0)), vec3(2.5));
		float top = mix(2.6, 0.45, clamp(p.y * 0.5 + 0.5 + (n - 0.5), 0.0, 1.0));
		col = vec3(0.075, 0.066, 0.062) * light * top * (0.5 + n);
		// Lit from inside: the fire under the smoke shows through its thinner folds while it is young.
		float inner = COLOR.g * exp(-age * 3.6) * max(1.1 - r, 0.0) * smoothstep(0.42, 0.72, n)
			* (0.8 + 0.2 * sin(TIME * 17.0 + seed * 60.0));
		col = col * a + mix(vec3(0.8, 0.16, 0.02), vec3(1.0, 0.55, 0.12), inner) * inner * a * 2.8;
	}
	col *= 1.0 - xfx_haze(-VERTEX.z);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
