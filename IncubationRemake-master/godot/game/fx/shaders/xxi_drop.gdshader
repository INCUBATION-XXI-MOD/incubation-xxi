shader_type spatial;
// The --xxi-fx droplets, smoke and mist: camera-facing quads XxiFx writes every frame (COLOR = the game's own
// colour in sRGB and the particle's opacity; UV = the quad's 0..1 square, its length along +x; UV2.x = the
// quad's length over its width, UV2.y = 0 for a droplet, 1 for a soft puff of smoke, 2 for a soft puff of the
// blood's mist; sprint 25: 3 for a solid body in flight -- a cartridge case, a fleck of plate -- and 4 for the
// scorch on a marine's armour, whose UV2.x then runs from 1 to 2 over its life).
// A droplet is a capsule along its motion, full at the head and thin at the tail, with a highlight on its
// head: liquid, not a dot. It is lit as the marks are (xxi_fx_light.gdshaderinc), so blood in the air is dark
// in the cold hall and flares in the hit's own light pulse.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_fx_light.gdshaderinc"

// The air's colour gain over the page's own (the page is the mean of a wet colour that is darker and lighter
// than it; a droplet catching light is the light end), lit and plain.
const float AIR_LIT = 1.4;
const float AIR_PLAIN = 1.5;
const float HIGHLIGHT = 0.5;
const float LIGHT_CAP = 2.5;
// Sprint 67 (`fxblood`, set by XxiFx while the layer draws the game's blood cards): the most a droplet's glint
// may add, and a gain on the blood's colour in the air. At the defaults neither is applied.
uniform float glint_cap = 1000000.0;
uniform float air_gain = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Smooth value noise for the suspended material. No frame clock or texture.
float spore_hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float spore_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spore_hash(cell), spore_hash(cell + vec2(1,0)), f.x),
		mix(spore_hash(cell + vec2(0,1)), spore_hash(cell + vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 tint = xfx_to_linear(COLOR.rgb);
	float body;
	float glint = 0.0;
	float mode = floor(UV2.y + 0.5);
	if (mode > 4.5) {
		// Set 7. Record-local phase offsets move the folds independently
		// while the geometry continues to follow the pool exactly.
		float spin = UV2.x;
		vec2 q = p + vec2(0.12 * sin(p.y * 6.0 + spin), 0.14 * cos(p.x * 5.0 - spin));
		float r = length(q);
		float fleck = sin(q.x * 13.0 + spin) * cos(q.y * 11.0 - spin);
		float rim = 1.0 - smoothstep(0.74, 1.0, length(p));
		if (rim * COLOR.a < 0.004) {
			discard;
		}
		vec3 sap = mix(COLOR.rgb, vec3(0.48, 0.67, 0.12), 0.22);
		if (mode < 5.5 || mode > 6.5) {
			vec2 field = q * 3.1 + vec2(spin, -spin * 0.47);
			float billow = spore_noise(field);
			float dust = spore_noise(field * 3.3 + billow);
			float detail = spore_noise(field * 7.2 - dust);
			float depth = (1.0 - r) + 0.59 * (billow - 0.5) + 0.32 * (dust - 0.5);
			body = smoothstep(-0.06, 0.86, depth) * (0.52 + 0.65 * detail);
			float scatter = clamp(0.24 + 0.45 * q.y + 0.54 * billow + 0.23 * dust - 0.39 * depth, 0.0, 1.0);
			ALBEDO = mix(vec3(0.062, 0.105, 0.038), vec3(0.70, 0.84, 0.26), scatter);
		} else {
			float shell = 1.0 - smoothstep(0.47, 0.86, r + 0.085 * fleck);
			float wet = exp(-28.0 * dot(q - vec2(0.19, -0.24), q - vec2(0.19, -0.24)));
			float lip = smoothstep(0.26, 0.64, r);
			body = shell;
			ALBEDO = sap * (0.76 + 0.24 * lip - 0.69 * q.y + 0.16 * fleck)
				+ vec3(0.64, 0.63, 0.29) * wet;
		}
		if (mode > 6.5) {
			// Blend a tumbling kernel into its own soft veil.
			float seed = UV2.y - 7.0;
			vec2 delta = p - vec2(cos(spin), sin(spin)) * (0.26 + seed * 0.37);
			float size = 0.035 + 0.039 * seed;
			float grain = 1.0 - smoothstep(0.38 * size, size, length(delta));
			vec3 colour = mix(vec3(0.13, 0.20, 0.05), vec3(0.83, 0.94, 0.37),
				clamp(seed + delta.y / size, 0.0, 1.0));
			ALBEDO = mix(ALBEDO, colour, grain);
			body = mix(body * 0.13, 0.95, grain);
		}
		if (body * rim * COLOR.a < 0.004) {
			discard;
		}
		ALPHA = body * rim * COLOR.a;
	} else if (mode > 3.5) {
		// Sprint 25, the scorch on a marine's armour: a dark, broken blot, a cooling ember in its heart.
		float r = length(p);
		float broken = 0.75 + 0.25 * sin(atan(p.y, p.x) * 5.0 + COLOR.r * 40.0);
		body = 1.0 - smoothstep(0.35 * broken, 0.95 * broken, r);
		float ember = max(1.0 - (UV2.x - 1.0) * 3.0, 0.0) * (1.0 - smoothstep(0.0, 0.35, r));
		vec3 soot = tint * (0.4 + 0.6 * smoothstep(0.0, 0.8, r));
		vec3 col = soot + vec3(0.9, 0.35, 0.08) * ember;
		ALBEDO = xfx_to_srgb(col);
		ALPHA = clamp(body * COLOR.a, 0.0, 1.0);
	} else if (mode > 2.5) {
		// Sprint 25, a solid body in flight (a cartridge case, a fleck of plate): a capsule, lit by the hall, with
		// the lamps' and the effect lights' glint on its metal.
		float aspect = max(UV2.x, 1.0);
		float x = p.x * aspect;
		float d = length(vec2(max(abs(x) - (aspect - 1.0), 0.0), p.y));
		body = 1.0 - smoothstep(0.7, 1.0, d);
		if (body * COLOR.a < 0.01) {
			discard;
		}
		vec3 n = normalize(vec3(0.0, 1.0, 0.0) + (INV_VIEW_MATRIX * vec4(0.0, p.y * 0.8, 0.0, 0.0)).xyz);
		vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - v_world);
		vec3 col = tint * min(xfx_diffuse(v_world, n), vec3(LIGHT_CAP)) * mix(0.55, 1.2, 1.0 - abs(p.y))
			+ xfx_specular(v_world, n, eye, 0.25, tint) * 2.0;
		col = mix(col, XFX_HAZE_COLOUR, xfx_haze(-VERTEX.z));
		ALBEDO = xfx_to_srgb(col);
		ALPHA = clamp(body * COLOR.a, 0.0, 1.0);
	} else if (mode > 0.5) {
		float r = length(p);
		body = max(1.0 - r, 0.0);
		body *= body;
	} else {
		float aspect = max(UV2.x, 1.0);
		float x = p.x * aspect;
		float radius = mix(0.45, 1.0, smoothstep(-aspect, aspect - 1.0, x));
		float d = length(vec2(max(abs(x) - (aspect - 1.0), 0.0), p.y)) / radius;
		body = 1.0 - smoothstep(0.7, 1.0, d);
		vec2 q = vec2(x - (aspect - 1.0) - 0.15, p.y - 0.35);
		glint = exp(-dot(q, q) * 14.0);
	}
	if (mode < 2.5) {
		if (body * COLOR.a < 0.01) {
			discard;
		}
		vec3 light = xfx_diffuse(v_world, vec3(0.0, 1.0, 0.0));
		// A droplet and the blood's mist are graded as the blood on the floor is (smoke keeps its tile's grey),
		// and the light on them is capped, so blood in a hit's own flash does not glow.
		bool blood = mode < 0.5 || mode > 1.5;
		vec3 col = (blood ? xfx_blood(tint, 0.0) : tint) * (xfx_lit() ? AIR_LIT : AIR_PLAIN)
			* min(light, vec3(LIGHT_CAP));
		vec3 shine = vec3(HIGHLIGHT) * (xfx_lit() ? (0.25 + xfx_effect_light(v_world) * 2.0) : vec3(1.0));
		// Sprint 67: only when set (the defaults leave the expressions above exactly as they were).
		if (blood && air_gain != 1.0) {
			col *= air_gain;
		}
		if (glint_cap < 100000.0) {
			shine = min(shine, vec3(glint_cap));
		}
		col += shine * glint;
		col = mix(col, XFX_HAZE_COLOUR, xfx_haze(-VERTEX.z));
		ALBEDO = xfx_to_srgb(col);
		ALPHA = clamp(body * COLOR.a, 0.0, 1.0);
	}
}
