// Sprint 235 r3 (scratch prototype): the slag lake of the authored foundry hall. Unshaded, world space (no mesh-UV tiling, so no tile seams):
// the crack image is sampled at two incommensurate scales through a flow-warped coordinate that drifts along one direction, a low-frequency
// "core" mask splits thin-crust areas (broad bright orange-yellow molten mass) from thick dark crust plates (cracks only, dim).  Presentation only.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

uniform sampler2D albedo_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow_gain = 1.0;
uniform float crust_gain = 1.0;
uniform float pulse = 0.12;
uniform vec2 flow = vec2(0.34, 0.12);      // m/s, the slag drifts this way
uniform float core_gain = 3.2;
// s242 trim: saturation of the slag (1 = r3)
uniform float sat = 0.72;
// tuned slag (qa/codex_1219/water): wider graded cracks, bevelled crust, rare blisters
uniform float relief = 0.92;               // crust bevel/bump strength (0 = s242 crust)
uniform float bubble = 0.64;               // brightness of the blisters (0 = none)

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

// F1 / F2 distances of a drifting voronoi field: the crust rafts (id) and the cracks between them (F2 - F1)
vec3 raft(vec2 p, out vec2 cid) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	cid = n;
	// full 3 x 3: the nearest raft is often outside the 2 x 2 nearest cells (raft seams popped)
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash21(n + g), hash21(n + g + 17.3));
			o = 0.5 + 0.42 * sin(TIME * 0.06 + 6.2831 * o);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				cid = n + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), 0.0);
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	vec2 w = vec2(vnoise(p * 0.05 + vec2(0.0, t * 0.01)), vnoise(p * 0.05 + vec2(31.7, -t * 0.008))) - 0.5;
	vec2 q = p + w * 14.0 - flow * t;
	// large rafts (~7 m) with their own tone and thickness: thin rafts glow through, thick ones are dark
	vec2 cid;
	vec2 qw = q * 0.14 + (vec2(vnoise(q * 0.33), vnoise(q * 0.33 + 9.0)) - 0.5) * 0.7;
	vec3 v = raft(qw, cid);
	float edge = v.y - v.x + (vnoise(q * 0.9) - 0.5) * 0.14 + (vnoise(q * 2.8) - 0.5) * 0.06;   // 0 on a crack, ragged
	float rh = hash21(cid + 3.1);
	float rh2 = hash21(cid + 9.7);
	float core = smoothstep(0.3, 0.55, vnoise(q * 0.05 + 5.0) * 0.7 + rh * 0.3);
	float wd = (0.038 + 0.06 * core + 0.03 * rh2) * (0.35 + 1.1 * vnoise(q * 0.35 + 3.0));
	float crack = (1.0 - smoothstep(0.0, wd, edge)) * smoothstep(0.18, 0.46, vnoise(q * 0.5 + 13.0) * 0.75 + rh2 * 0.25);
	float halo = 1.0 - smoothstep(0.0, wd * 3.5, edge);
	// fine detail: the crack image at low weight (hairline cracks in the crust), world space, drifting with the raft
	vec3 fine = texture(emit_tex, q * 0.0625).rgb;
	float fy = dot(fine, vec3(0.33));
	vec3 crust = texture(albedo_tex, q * 0.0625).rgb * crust_gain * mix(0.7, 1.2, rh);
	// crust relief: the plate's rim slopes into the crack, its middle is a ragged bump
	float rim = smoothstep(0.0, 0.22, edge);
	float bump = vnoise(q * 1.7 + rh * 40.0) - 0.5;
	float plate = mix(0.62, 1.0, rim) + bump * 0.35 * rim;
	crust *= mix(1.0, plate, relief);
	vec3 deep = vec3(0.45, 0.06, 0.008);
	vec3 orange = vec3(1.0, 0.3, 0.035);
	vec3 white = vec3(1.0, 0.81, 0.39);
	// crack glow graded toward the centre line, spilling onto the rim
	float centre = 1.0 - smoothstep(0.0, wd * 0.6, edge);
	vec3 hot = deep * halo * 1.15 + orange * crack * 1.0 + white * crack * crack * 0.3 + white * centre * crack * 1.05 * relief;
	hot += orange * halo * (1.0 - rim) * 0.38 * relief;
	// thin rafts (core): the whole raft glows dull orange under a broken crust
	float thin = smoothstep(0.7, 0.95, rh2) * core;
	hot += orange * thin * (0.25 + 0.45 * fy) + deep * core * 0.35 * (0.4 + fy);
	hot += fine * 0.46 * (0.4 + core);
	// blisters: a rare cell (step 0.93 = 7 %) of a 1.3 m grid lights up and fades over ~6 s, offset per cell
	vec2 bc = floor(q * 0.77);
	float bh = hash21(bc + 71.0);
	float ph = fract(t * 0.16 + bh * 7.0);
	float on = step(0.93, bh) * (1.0 - ph) * smoothstep(0.0, 0.08, ph);
	float bd = length(fract(q * 0.77) - 0.5);
	hot += white * on * (1.0 - smoothstep(0.0, 0.32, bd)) * bubble * (0.4 + 0.6 * core);
	float k = 1.0 + pulse * sin(wpos.x * 0.37 + t * 0.4) * sin(wpos.z * 0.29 - t * 0.28);
	vec3 glow = hot * glow_gain * k;
	glow = mix(vec3(dot(glow, vec3(0.2126, 0.7152, 0.0722))), glow, sat);
	ALBEDO = crust * (1.0 - 0.5 * thin) + glow;
}
