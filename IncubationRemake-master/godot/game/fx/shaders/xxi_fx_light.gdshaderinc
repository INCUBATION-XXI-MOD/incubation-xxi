// Light for the --xxi-fx marks and droplets (Sprint 20). Read from the same tables the scene shader reads
// (scene.gdshaderinc): XxiLighting's lamp table `xxi_lamps` (rows 0-2: position and reach, colour, source
// size / radiance / share / specular reach -- the size negative for a lamp with a wall wash, sprint 23; rows 3-5
// hold the wet zones and the washes; only with --xxi-light) and the effect lights `fx_lights`
// (EffectLights, every ENHANCED frame, the --xxi-fx pulses first). Without --xxi-light (`xxi_light` 0) a
// mark keeps the plain colour it is given and only the effect lights add to it.
//
// The renderer decodes ALBEDO as sRGB (scene.gdshaderinc encodes its own the same way), so the colours are
// worked in linear light and encoded at the end.
global uniform float xxi_light;
global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;
global uniform sampler2D fx_lights;
global uniform int fx_light_count;

const int XFX_LAMP_LIMIT = 32;
const int XFX_FX_LIMIT = 16;
// The floor's own numbers, so a mark sits in the floor's light: its ambient, what the lamps see of it (the
// floor's grade value 0.42 x its lamp_lift 5.5), its water (water_f0, ripple, env_low / env_high: the r4 floor
// entry's `grade`, qa/sprint18/NOTES.md), the effect lights' gain and size, the hall's distance haze
// (XXI_FX_GAIN, XXI_FX_SIZE, XXI_FX_RADIANCE, XXI_HAZE_* in scene.gdshaderinc).
const vec3 XFX_AMBIENT = vec3(0.30, 0.40, 0.56);
const float XFX_LAMP_SEES = 2.3;
const float XFX_WATER_F0 = 0.12;
const float XFX_RIPPLE = 0.12;
const vec3 XFX_ENV_LOW = vec3(0.05, 0.06, 0.075);
const vec3 XFX_ENV_HIGH = vec3(0.10, 0.14, 0.20);
const float XFX_FX_GAIN = 5.0;
const float XFX_FX_SIZE = 0.25;
const float XFX_FX_RADIANCE = 128.0;
const float XFX_SPEC_MAX = 0.55;
const float XFX_HAZE_NEAR = 9.0;
const float XFX_HAZE_FAR = 32.0;
const float XFX_HAZE_MAX = 0.5;
const vec3 XFX_HAZE_COLOUR = vec3(0.012, 0.024, 0.045);

vec3 xfx_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 xfx_to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

bool xfx_lit() {
	return xxi_light > 0.0;
}

// The blood's grade in the lit hall: the page's own colour pulled this share of the way to its own luma (kept
// warm), more as it dries. Sprint 20 critic round 1: the page's red, saturated, read as arterial red against the
// cold hall; the target is a dark red-brown. Without the hall's lights the page's colour stays as it is.
const float XFX_BLOOD_GREY = 0.55;
const float XFX_BLOOD_GREY_DRY = 0.8;

vec3 xfx_blood(vec3 lin, float dry) {
	if (!xfx_lit()) {
		return lin;
	}
	float luma = dot(lin, vec3(0.2126, 0.7152, 0.0722));
	return mix(lin, vec3(luma) * vec3(1.9, 0.78, 0.62), mix(XFX_BLOOD_GREY, XFX_BLOOD_GREY_DRY, dry));
}

// The effect lights' diffuse at `p` (as effect_light() in the scene shader).
vec3 xfx_effect_light(vec3 p) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < XFX_FX_LIMIT; i++) {
		if (i >= fx_light_count) {
			break;
		}
		vec4 where = texelFetch(fx_lights, ivec2(i, 0), 0);
		vec3 colour = texelFetch(fx_lights, ivec2(i, 1), 0).rgb;
		float near = max(1.0 - distance(p, where.xyz) / where.w, 0.0);
		sum += colour * near * near;
	}
	return sum;
}

// What falls on a surface of normal `n` at `p`, as a factor on its linear albedo: the floor's ambient and the
// lamps' pools (as xxi_lamp_light() draws them) when lit, 1 when not; the effect lights on top either way.
vec3 xfx_diffuse(vec3 p, vec3 n) {
	vec3 fx = xfx_effect_light(p) * XFX_FX_GAIN;
	if (!xfx_lit()) {
		return vec3(1.0) + fx;
	}
	vec3 sum = vec3(0.0);
	for (int i = 0; i < XFX_LAMP_LIMIT; i++) {
		if (i >= xxi_lamp_count) {
			break;
		}
		vec4 where = texelFetch(xxi_lamps, ivec2(i, 0), 0);
		vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
		vec4 source = texelFetch(xxi_lamps, ivec2(i, 2), 0);
		vec3 to = where.xyz - p;
		float dist = max(length(to), 1e-3);
		float radius = abs(where.w);
		float reach_dist = where.w < 0.0 ? length(to.xz) : dist;
		float near = max(1.0 - reach_dist / radius, 0.0);
		float facing = clamp((dot(n, to / dist) + 0.35) / 1.35, 0.0, 1.0);
		// Sprint 63: a shaped lamp (negative radiance) with a fall-off exponent (its shape row, 8).
		float falloff = source.y < 0.0 ? texelFetch(xxi_lamps, ivec2(i, 8), 0).x : 0.0;
		if (falloff > 0.0) {
			sum += colour.rgb * pow(near, falloff) * facing * source.z;
		} else {
			sum += colour.rgb * near * near * (3.0 - 2.0 * near) * facing * source.z;
		}
	}
	return XFX_AMBIENT + sum * XFX_LAMP_SEES + fx;
}

// A spherical source's specular (as xxi_sphere_specular() in the scene shader: GGX, Smith, Schlick, Karis's
// representative point).
vec3 xfx_sphere(vec3 to, float size, vec3 radiance, vec3 n, vec3 eye, float rough, vec3 f0) {
	float a = max(rough * rough, 0.002);
	float d2 = max(dot(to, to), 1e-4);
	vec3 r = reflect(-eye, n);
	vec3 centre_to_ray = dot(to, r) * r - to;
	vec3 l = normalize(to + centre_to_ray * clamp(size / max(length(centre_to_ray), 1e-4), 0.0, 1.0));
	float nl = dot(n, l);
	if (nl <= 0.0) {
		return vec3(0.0);
	}
	vec3 h = normalize(l + eye);
	float nh = max(dot(n, h), 0.0);
	float nv = max(dot(n, eye), 1e-3);
	float vh = max(dot(eye, h), 0.0);
	float wide = min(a + size / (2.0 * sqrt(d2)), 1.0);
	float a2 = a * a;
	float dd = nh * nh * (a2 - 1.0) + 1.0;
	float d = a2 / (PI * dd * dd) * (a / wide) * (a / wide);
	float vis = 0.5 / (nl * (nv * (1.0 - a) + a) + nv * (nl * (1.0 - a) + a));
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
	return radiance * f * (d * vis * nl * PI * size * size / d2);
}

// Every lamp's (when lit) and every effect light's highlight on a smooth surface at `p`, soft-clipped as the
// floor's is. A warm lamp's ends with its specular reach, as on the floor.
vec3 xfx_specular(vec3 p, vec3 n, vec3 eye, float rough, vec3 f0) {
	vec3 spec = vec3(0.0);
	if (xfx_lit()) {
		for (int i = 0; i < XFX_LAMP_LIMIT; i++) {
			if (i >= xxi_lamp_count) {
				break;
			}
			vec4 where = texelFetch(xxi_lamps, ivec2(i, 0), 0);
			vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
			vec4 source = texelFetch(xxi_lamps, ivec2(i, 2), 0);
			vec3 to = where.xyz - p;
			float reach_dist = where.w < 0.0 ? length(to.xz) : length(to);
			float window = 1.0 - smoothstep(0.3 * source.w, source.w, reach_dist);
			// Sprint 23: a negative size marks a lamp with a wall wash (scene.gdshaderinc).
			// Sprint 63: a negative radiance marks a lamp with a shape.
			spec += xfx_sphere(to, abs(source.x), colour.rgb * abs(source.y), n, eye, rough, f0) * window;
		}
	}
	for (int i = 0; i < XFX_FX_LIMIT; i++) {
		if (i >= fx_light_count) {
			break;
		}
		vec4 where = texelFetch(fx_lights, ivec2(i, 0), 0);
		vec3 colour = texelFetch(fx_lights, ivec2(i, 1), 0).rgb;
		spec += xfx_sphere(where.xyz - p, XFX_FX_SIZE, colour * XFX_FX_RADIANCE, n, eye, rough, f0);
	}
	return spec * XFX_SPEC_MAX / (vec3(XFX_SPEC_MAX) + spec);
}

// The hall's distance haze share at view depth `depth` (metres), as the floor takes it; none when not lit.
float xfx_haze(float depth) {
	return xfx_lit() ? XFX_HAZE_MAX * smoothstep(XFX_HAZE_NEAR, XFX_HAZE_FAR, depth) : 0.0;
}
