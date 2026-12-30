// Sprint 233 (scratch prototype): the cheap material of the authored hall (route A). ONE pass instead of
// StandardMaterial3D + the lamp-table next_pass, ONE texture fetch (RGB baked albedo: wear, relief, AO; an
// RGBA image costs +3 ms on the iGPU, so the wet patches are a world-space noise here), vertex AO (COLOR.r). The lamp-table POOLS (diffuse) are summed per VERTEX (the hall's
// floor and walls are cut into 1-2 m pieces); the wet specular (glints + one broad sheen lobe) is summed per
// pixel, but only on wet pixels (roughness low), by a dynamic branch. No normal map, no ORM.
// Presentation only: reads the globals the lighting sets and nothing else.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://game/shaders/xxi_shafts.gdshaderinc"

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
uniform float wet_cover = 0.54;
uniform float refl_gain = 1.0;
uniform float rough_const = 0.8;
uniform float gain = 1.0;
uniform float albedo_floor = 0.02;
uniform float ao_strength = 1.0;
// Wet specular: the sharp glint scale, the broad sheen scale, the cap of the sum.
uniform float glint_gain = 0.05;
uniform float sheen_gain = 0.5;
uniform float spec_cap = 2.0;
// s234: dark base. base_dim scales what the scene's own lights and ambient give; key_skip_y: lamps higher than this (the hall's key
// lamps) are left to the hard shafts; lightmap_gain scales the far-field map; macro_amp: the large-scale tone breakup of the floor
// (no tile repeat); pool_rect (x0, z0, x1, z1) + pool_glow: the basin's green spill and the wet apron around it.
uniform float base_dim = 0.55;
uniform float key_skip_y = 8.0;
uniform float lightmap_gain = 0.6;
uniform float macro_amp = 0.5;
uniform vec4 pool_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec3 pool_glow : source_color = vec3(0.10, 0.80, 0.30);
uniform float pool_gain = 0.5;
uniform float shaft_spec = 1.0;
uniform float shaft_mul = 1.0;
// s234 r2: smeared reflections of the shafts / basin on the wet floor, and the cool light the clerestory throws on the upper walls
uniform float streak_gain = 2.2;
uniform float wall_rake = 1.0;
// Constant emission (the clerestory panes).
uniform vec4 emission_color : source_color = vec4(0.0);

varying vec3 wpos;
varying vec3 wnormal;
varying float vao;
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

// metres from the basin's rectangle (0 inside)
float pool_dist(vec3 w) {
	vec2 d = vec2(max(max(pool_rect.x - w.x, w.x - pool_rect.z), 0.0), max(max(pool_rect.y - w.z, w.z - pool_rect.w), 0.0));
	return length(d);
}

// Wet patches. x: 0..1 puddle mask (a sharp edge on the floor), y: the rim ring just outside it (dark wet apron). The floor has
// 3-5 distinct puddles of about 3-6 m (the wet cover grows toward the basin); the walls keep soft condensation bands.
vec2 wet_patch(vec3 w) {
	bool floor_mode = wet_mode < 1.5;
	vec2 p = floor_mode ? w.xz : vec2(w.x + w.z, w.y * 0.18);
	float n;
	float apron = pool_rect.z > pool_rect.x ? 0.09 * exp(-pool_dist(w) * 0.30) : 0.0;
	if (floor_mode) {
		n = vnoise(p * 0.16) * 0.72 + vnoise(p * 0.55 + 7.3) * 0.28;
		float thr = wet_cover + 0.10 - apron;
		float pm = smoothstep(thr, thr + 0.014, n);
		float rim = smoothstep(thr - 0.045, thr, n) * (1.0 - pm);
		return vec2(pm, rim);
	}
	n = vnoise(p * 0.5) * 0.6 + vnoise(p * 1.3 + 7.3) * 0.4;
	return vec2(smoothstep(wet_cover - apron, wet_cover - apron + 0.07, n), 0.0);
}

// the wet specular of one light: a sharp glint and one broad sheen lobe
vec3 wet_spec(vec3 n, vec3 view, vec3 l, vec3 col, float rough) {
	float a1 = rough * rough;
	float a2 = max(rough, 0.42);
	a2 = a2 * a2;
	float wet = clamp(1.0 - rough * 1.5, 0.0, 1.0);
	vec3 h = normalize(l + view);
	float ndh = max(dot(n, h), 0.0);
	float d1 = ndh * ndh * (a1 * a1 - 1.0) + 1.0;
	float d2 = ndh * ndh * (a2 * a2 - 1.0) + 1.0;
	float glint = (a1 * a1) / (3.14159 * d1 * d1);
	float sheen = (a2 * a2) / (3.14159 * d2 * d2);
	float nl = max(dot(n, l), 0.0);
	return col * nl * (glint * glint_gain * wet * wet + sheen * sheen_gain * (0.15 + wet));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vao = COLOR.r;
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
		if (where.y > key_skip_y) {
			continue;
		}
		vec3 to = where.xyz - wpos;
		float dist = max(length(to), 1e-3);
		float radius = abs(where.w);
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
			sum += textureLod(xxi_lightmap, map_uv, 0.0).rgb * fade * up * lightmap_gain;
		}
	}
	vsum = sum;
	vldir = ld;
	vlcol = lc;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_color;
	vec2 wp = wet_mode > 0.5 ? wet_patch(wpos) : vec2(0.0);
	float patch = wp.x;
	float rim = wp.y;
	float rough = mix(mix(rough_const, 0.40, rim), 0.07, patch);
	float ao = mix(1.0, vao, ao_strength);
	float bigtone = wet_mode > 0.5 && wet_mode < 1.5 ? 1.0 + macro_amp * (vnoise(wpos.xz * 0.13 + 3.1) * 1.6 - 0.8) : 1.0;
	vec3 base = tex.rgb * bigtone * (1.0 - 0.46 * patch - 0.30 * rim);
	vec3 diffuse = base + vec3(albedo_floor);
	vec3 n = normalize(wnormal);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 view = normalize(INV_VIEW_MATRIX[3].xyz - wpos);
	// the hard skylight shafts
	vec2 sc = shaft_cover(wpos);
	vec3 ls = normalize(shaft_l);
	float shaft_nl = max(dot(n, ls), 0.0);
	vec3 shaft_light = shaft_cap(shaft_col * (sc.x + sc.y) * shaft_nl * shaft_gain * shaft_mul);
	// the basin's green spill (a rectangle-shaped glow on whatever stands near it, strongest low down)
	vec3 spill = vec3(0.0);
	if (pool_rect.z > pool_rect.x) {
		float pd = pool_dist(wpos);
		float low = 1.0 - smoothstep(0.5, 5.0, wpos.y);
		spill = pool_glow * pool_gain * exp(-pd * 0.5) * low * (0.35 + 0.65 * clamp(n.y + 0.4, 0.0, 1.0));
	}
	vec3 spec = vec3(0.0);
	if (patch > 0.02) {
		if (dot(vldir, vldir) > 1e-8) {
			spec += min(wet_spec(n, view, normalize(vldir), vlcol, rough), vec3(0.45));
		}
		spec += wet_spec(n, view, ls, shaft_col * sc.x * shaft_gain, rough) * shaft_spec;
		// reflections in the puddles: the skylight panes (found by one ray to the roof) and the basin (one slab test along the view), both
		// stretched along the line of sight by the soft edges
		if (wet_mode > 0.5 && wet_mode < 1.5) {
			vec3 rv = reflect(-view, n);
			if (rv.y > 0.08) {
				vec2 off = shaft_l.xz / max(shaft_l.y, 0.2) * shaft_roof;
				vec2 hit = wpos.xz + rv.xz * ((shaft_roof - wpos.y) / rv.y);
				float pane = 0.0;
				for (int i = 0; i < 4; i++) {
					if (i >= shaft_n) {
						break;
					}
					vec2 q = abs(hit - (shafts[i].xy + off)) - shafts[i].zw * 0.9;
					pane = max(pane, 1.0 - smoothstep(-0.8, 2.6, max(q.x, q.y)));
				}
				spec += shaft_col * pane * shaft_gain * 0.30 * refl_gain * (0.5 + patch);
			}
			if (pool_rect.z > pool_rect.x) {
				vec2 dir = normalize(-view.xz + vec2(1e-4));
				vec2 inv = vec2(abs(dir.x) > 1e-3 ? 1.0 / dir.x : 1e3, abs(dir.y) > 1e-3 ? 1.0 / dir.y : 1e3);
				vec2 t0 = (pool_rect.xy - wpos.xz) * inv;
				vec2 t1 = (pool_rect.zw - wpos.xz) * inv;
				vec2 tn = min(t0, t1);
				vec2 tf = max(t0, t1);
				float tin = max(max(tn.x, tn.y), 0.0);
				float tout = min(tf.x, tf.y);
				float hitp = smoothstep(0.4, 2.2, tout - tin) * exp(-tin * 0.35);
				spec += pool_glow * hitp * 0.26 * refl_gain * (0.4 + patch);
			}
		}
		spec += pool_glow * spill * 0.6 * (0.2 + patch);
		spec = min(spec * ao * ao, vec3(spec_cap)) * patch;
	}
	vec3 rake = vec3(0.0);
	if (wet_mode > 1.5) {
		// the clerestory band lights the hall's walls from above: a cool gradient peaking at the pane band, broken by vertical streaks
		float band = 0.45 + 0.55 * exp(-abs(wpos.y - 17.5) / 7.0);
		float streak = 0.65 + 0.35 * vnoise(vec2((wpos.x + wpos.z) * 0.9, 0.5));
		rake = vec3(0.45, 0.62, 0.85) * band * streak * wall_rake * 0.55;
	}
	ALBEDO = base * ao * base_dim;
	EMISSION = (diffuse * ao * (vsum * gain + shaft_light + spill + rake) + spec + vec3(xxi_tone_fill)) * xxi_light + emission_color.rgb;
}
