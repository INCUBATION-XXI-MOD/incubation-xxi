// Sprint 233 (scratch prototype): the cheap material of the authored hall (route A). ONE pass instead of
// StandardMaterial3D + the lamp-table next_pass, ONE texture fetch (RGB baked albedo: wear, relief, AO; an
// RGBA image costs +3 ms on the iGPU, so the wet patches are a world-space noise here), vertex AO (COLOR.r). The lamp-table POOLS (diffuse) are summed per VERTEX (the hall's
// floor and walls are cut into 1-2 m pieces); the wet specular (glints + one broad sheen lobe) is summed per
// pixel, but only on wet pixels (roughness low), by a dynamic branch. No normal map, no ORM.
// Presentation only: reads the globals the lighting sets and nothing else.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

global uniform float xxi_light;
// Phase 4b (XxiTone): the baked ambient fill, linear radiance added once; 0 without `--xxi-tone=`.
global uniform float xxi_tone_fill;
global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;
global uniform sampler2D xxi_lightmap;
global uniform vec4 xxi_lightmap_rect;
global uniform vec4 xxi_lightmap_height;

const int LAMP_LIMIT = 32;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
// 0: constant roughness; 1: floor (puddles in world xz); 2: wall (condensation bands, stretched along y).
uniform float wet_mode = 0.0;
uniform float wet_cover = 0.64;
uniform float rough_const = 0.8;
uniform float gain = 1.0;
uniform float albedo_floor = 0.02;
uniform float ao_strength = 1.0;
// Wet specular: the sharp glint scale, the broad sheen scale, the cap of the sum.
uniform float glint_gain = 0.05;
uniform float sheen_gain = 0.5;
uniform float spec_cap = 2.0;
// Constant emission (the clerestory panes).
uniform vec4 emission_color : source_color = vec4(0.0);
// s235: the slag lake's underglow (heat from below on faces turned sideways or down): colour, height of the lake (world y), fall-off (m).
uniform vec4 lake_col : source_color = vec4(0.0);
uniform float lake_y = -11.0;
uniform float lake_h = 6.0;
uniform float macro_gain = 0.0;
// s235 r3: warm light of the slag on the deck rim, rails, pillars (baked per vertex, COLOR.g), flickering.
uniform float heat_gain = 0.9;

varying vec3 wpos;
varying vec3 wnormal;
varying float vao;
varying float vheat;
varying vec3 vsum;
// The dominant lamp of the vertex (the pools' weighted mean direction and summed colour): ONE glint per pixel, no table fetch.
varying vec3 vldir;
varying vec3 vlcol;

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

// 0..1 wet-patch mask of a hall point
float wet_patch(vec3 w) {
	vec2 p = wet_mode < 1.5 ? w.xz : vec2(w.x + w.z, w.y * 0.18);
	float n = vnoise(p * 0.5) * 0.6 + vnoise(p * 1.3 + 7.3) * 0.4;
	return smoothstep(wet_cover, wet_cover + 0.07, n);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vao = COLOR.r;
	vheat = COLOR.g;
	vec3 n = wnormal;
	vec3 sum = vec3(0.0);
	vec3 ld = vec3(0.0);
	vec3 lc = vec3(0.0);
	for (int i = 0; i < LAMP_LIMIT; i++) {
		if (i >= xxi_lamp_count) {
			break;
		}
		vec4 source = texelFetch(xxi_lamps, ivec2(i, 2), 0);
		if (source.z <= 0.0) {
			continue;
		}
		vec4 where = texelFetch(xxi_lamps, ivec2(i, 0), 0);
		vec3 to = where.xyz - wpos;
		float dist = max(length(to), 1e-3);
		float radius = max(abs(where.w), 1e-3);
		float reach_dist = where.w < 0.0 ? length(to.xz) : dist;
		float near = max(1.0 - reach_dist / radius, 0.0);
		if (near <= 0.0) {
			continue;
		}
		vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
		float facing = clamp((dot(n, to / dist) + 0.35) / 1.35, 0.0, 1.0);
		float pw = near * near * (3.0 - 2.0 * near) * source.z;
		sum += colour.rgb * pw * facing;
		ld += (to / dist) * pw * dot(colour.rgb, vec3(0.33));
		lc += colour.rgb * pw;
	}
	if (xxi_lightmap_rect.z > 0.0) {
		vec2 map_uv = (wpos.xz - xxi_lightmap_rect.xy) * xxi_lightmap_rect.zw;
		if (map_uv.x >= 0.0 && map_uv.y >= 0.0 && map_uv.x <= 1.0 && map_uv.y <= 1.0) {
			float hh = max(wpos.y - xxi_lightmap_height.x, 0.0);
			float fade = 1.0 / (1.0 + hh * hh / (xxi_lightmap_height.y * xxi_lightmap_height.y));
			float up = mix(xxi_lightmap_height.z, 1.0, clamp(n.y, 0.0, 1.0));
			sum += textureLod(xxi_lightmap, map_uv, 0.0).rgb * fade * up;
		}
	}
	if (lake_col.a > 0.0) {
		float hh2 = max(wpos.y - lake_y, 0.0);
		float below = clamp(0.62 - 0.9 * n.y, 0.0, 1.0);
		sum += lake_col.rgb * lake_col.a * exp(-hh2 / lake_h) * below;
	}
	vsum = sum;
	vldir = ld;
	vlcol = lc;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_color;
	float patch = wet_mode > 0.5 ? wet_patch(wpos) : 0.0;
	float ao = mix(1.0, vao, ao_strength);
	vec3 base = tex.rgb;
	float oil = 0.0;
	if (macro_gain > 0.0) {
		// s235 r3: mid-frequency wear in world space (no texture): per-plate tone and rust tint, seam rust, oil, painted bay marks, hazard hatching,
		// damaged plates, scorch (deck); per-panel tone, seam grooves and drip streaks, soot, heat tint (walls).
		float heat_h = exp(-max(wpos.y - lake_y, 0.0) / 9.0);
		if (wet_mode < 1.5) {
			vec2 q = wpos.xz;
			vec2 pc = (q + 1.0) * 0.25;
			vec2 pt = floor(pc);
			float th = hash21(pt + 3.7);
			float th2 = hash21(pt + 41.1);
			vec2 pf = fract(pc);
			float sd = min(min(pf.x, 1.0 - pf.x), min(pf.y, 1.0 - pf.y)) * 4.0;
			float rn = vnoise(q * 1.9);
			float m1 = vnoise(q * 0.13) * 0.6 + vnoise(q * 0.41 + 3.1) * 0.4;
			base *= mix(0.55, 1.4, th) * mix(0.8, 1.2, m1);
			base = mix(base, base * vec3(1.55, 0.82, 0.5), smoothstep(0.84, 0.96, th2) * 0.5);
			float seam = 1.0 - smoothstep(0.0, 0.07 + 0.2 * th2, sd);
			base = mix(base, base * vec3(2.1, 0.8, 0.36) + vec3(0.010, 0.003, 0.0), seam * smoothstep(0.42, 0.7, rn) * 0.85);
			base *= 1.0 - 0.45 * seam * (1.0 - smoothstep(0.0, 0.03, sd));
			float o1 = smoothstep(0.56, 0.74, vnoise(q * 0.27 + 11.0) * 0.6 + vnoise(q * 0.8 + 2.0) * 0.4);
			oil = o1;   // s242 trim: the two extra oil layers (o2, o3) dropped
			float rimo = smoothstep(0.0, 0.3, oil) * (1.0 - smoothstep(0.3, 0.7, oil));
			vec3 grey = vec3(dot(base, vec3(0.33)));
			base = mix(base, grey * 0.62, oil * 0.75) * (1.0 + 0.5 * rimo);
			patch = max(patch, oil * 0.9);
			// heat-bleach near the slag edge
			base = mix(base, base * vec3(1.5, 1.15, 0.9) + vec3(0.008, 0.004, 0.002), vheat * 0.5);
			float scorch = smoothstep(0.5, 0.78, vnoise(q * 0.21 + 9.7));
			base = mix(base, base * vec3(1.35, 0.9, 0.66), scorch * 0.6);
			// bay marks: an inset painted rectangle on some plates, hatched hazard band on others
			float ring = smoothstep(0.2, 0.24, sd) * (1.0 - smoothstep(0.34, 0.38, sd));
			float hatch = step(fract((q.x + q.y) * 2.2), 0.5);
			float worn = smoothstep(0.3, 0.62, vnoise(q * 3.1 + 5.0));
			vec3 paint = vec3(0.42, 0.29, 0.035) * 0.85;
			base = mix(base, paint, ring * step(0.86, th) * worn * 0.85);
			float band = smoothstep(0.2, 0.24, sd) * (1.0 - smoothstep(0.52, 0.56, sd));
			base = mix(base, mix(vec3(0.02), paint, hatch), band * step(0.55, th) * (1.0 - step(0.62, th)) * worn * 0.8);
			// damaged plates: darker, scorched, a crack line
			float dmg = step(0.1, th2) * (1.0 - step(0.17, th2));
			float crack = 1.0 - smoothstep(0.0, 0.025, abs(vnoise(q * 2.7 + vec2(th * 9.0, th2 * 5.0)) - 0.5));
			base *= 1.0 - dmg * (0.4 + 0.5 * crack);
		} else {
			float u = wpos.x + wpos.z;
			float y = wpos.y;
			vec2 pn = vec2(floor(u * 0.25), floor((y + 11.0) / 6.0));
			float th = hash21(pn + 1.3);
			float th2 = hash21(pn + 29.7);
			float st = vnoise(vec2(u * 0.9, y * 0.045)) * 0.6 + vnoise(vec2(u * 2.3 + 4.0, y * 0.09)) * 0.4;
			base *= mix(0.55, 1.3, th) * mix(0.55, 1.2, st);
			base = mix(base, base * vec3(1.7, 0.85, 0.5), smoothstep(0.82, 0.95, th2) * 0.5);
			// vertical seams every 4 m: groove + rust drip streaks below it
			float fu = fract(u * 0.25);
			float du = min(fu, 1.0 - fu) * 4.0;
			float drip = (1.0 - smoothstep(0.0, 0.16 + 0.3 * th2, du)) * smoothstep(0.35, 0.75, vnoise(vec2(u * 7.0, y * 0.05 + th * 5.0)));
			base = mix(base, base * vec3(2.0, 0.8, 0.38) + vec3(0.008, 0.002, 0.0), drip * 0.8);
			base *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.05, du));
			// soot toward the roof, heat tint toward the slag
			base *= 1.0 - 0.45 * smoothstep(10.0, 24.0, y) * smoothstep(0.3, 0.7, vnoise(vec2(u * 0.35, y * 0.2)));
			base = mix(base, base * vec3(1.6, 1.0, 0.62), clamp(heat_h * 0.9, 0.0, 1.0) * 0.5);
		}
		base = mix(tex.rgb, base, macro_gain);
	}
	float rough = mix(rough_const, 0.06, patch);
	base *= (1.0 - 0.36 * patch);
	vec3 diffuse = base + vec3(1.0, 0.78, 0.66) * albedo_floor;
	vec3 spec = vec3(0.0);
	if (patch > 0.02) {
		vec3 n = normalize(wnormal);
		if (!FRONT_FACING) {
			n = -n;
		}
		vec3 view = normalize(INV_VIEW_MATRIX[3].xyz - wpos);
		float a1 = rough * rough;
		float a2 = max(rough, 0.42);
		a2 = a2 * a2;
		float wet = clamp(1.0 - rough * 1.5, 0.0, 1.0);
		if (dot(vldir, vldir) > 1e-8) {
			vec3 l = normalize(vldir);
			vec3 h = normalize(l + view);
			float ndh = max(dot(n, h), 0.0);
			float d1 = ndh * ndh * (a1 * a1 - 1.0) + 1.0;
			float d2 = ndh * ndh * (a2 * a2 - 1.0) + 1.0;
			float glint = (a1 * a1) / (3.14159 * d1 * d1);
			float sheen = (a2 * a2) / (3.14159 * d2 * d2);
			float nl = max(dot(n, l), 0.0);
			spec = vlcol * nl * (glint * glint_gain * wet * wet + sheen * sheen_gain * (0.15 + wet));
		}
		spec = min(spec * ao * ao, vec3(spec_cap));
	}
	// the slag's warm light on the architecture (rim of the deck, rails, kerb, pillars), flickering
	float flick = 0.8 + 0.2 * (0.6 * sin(TIME * 1.9 + wpos.x * 0.8 + wpos.z * 0.6) + 0.4 * sin(TIME * 4.7 - wpos.z * 1.3 + wpos.x * 0.4));
	float vert = 1.0 - clamp(abs(wnormal.y), 0.0, 1.0);
	vec3 warm = vec3(1.0, 0.34, 0.07);
	vec3 heatlit = (oil * vheat * 0.06 + diffuse * ao * (heat_gain * (1.0 + 0.7 * vert)) + vec3(0.02) * (0.35 + vert)) * warm * vheat * flick;
	ALBEDO = base * ao;
	EMISSION = (diffuse * ao * vsum * gain + spec + heatlit + vec3(xxi_tone_fill)) * xxi_light + emission_color.rgb;
}
