// Sprint 233 (scratch prototype): the chlorine liquid of the authored hall. A near-black, glossy surface:
// slow ripples (a procedural normal, no texture), a Fresnel reflection of the HALL ITSELF (the clerestory
// panes and the roof's beams found by marching one ray against the hall's own box), the lamp table's glints,
// and a faint chemical glow from below. One texture fetch for the tint. Presentation only.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

global uniform float xxi_light;
global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;

const int LAMP_LIMIT = 32;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emit_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
// The hall's box (Godot metres): x_min, z_min, x_max, z_max; heights: floor of the panes, top of the panes, roof.
uniform vec4 hall_box = vec4(-1.0, -80.0, 67.0, 1.0);
uniform vec3 pane_z = vec3(15.5, 21.0, 26.0);
uniform float f0 = 0.10;
uniform float glow_gain = 0.82;
uniform float ripple = 0.012;
uniform float lamp_glint = 0.035;
uniform float pane_gain = 0.55;
uniform float tint_gain = 0.29;

varying vec3 wpos;

float pane(vec2 p, float zh) {
	// the 4 m bay: two panes with a mullion, 3 m open of every 4 m, in the band pane_z.x .. pane_z.y
	float inband = step(pane_z.x, zh) * step(zh, pane_z.y);
	float u = fract(p.x / 4.0);
	float open = step(0.125, u) * step(u, 0.875) * step(0.015, abs(u - 0.5));
	return inband * open;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view = normalize(wpos - INV_VIEW_MATRIX[3].xyz);
	float t = TIME * 0.35;
	vec2 q = wpos.xz;
	vec2 g = vec2(sin(q.x * 1.7 + t * 1.3) + sin(q.y * 2.3 - t) + 0.6 * sin((q.x + q.y) * 3.1 + t * 1.9),
		cos(q.x * 2.1 - t * 0.8) + sin(q.y * 1.3 + t * 1.1) + 0.6 * cos((q.x - q.y) * 2.7 - t * 1.6));
	vec3 n = normalize(vec3(g.x * ripple, 1.0, g.y * ripple));
	vec3 r = reflect(view, n);
	float fres = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0);
	// fake reflection: march r against the hall's box
	vec3 env = vec3(0.004, 0.008, 0.007);
	if (r.y > 0.0) {
		vec3 o = wpos;
		float t_roof = (pane_z.z - o.y) / max(r.y, 1e-4);
		float tx = r.x > 0.0 ? (hall_box.z - o.x) / r.x : (r.x < 0.0 ? (hall_box.x - o.x) / r.x : 1e9);
		float tz = r.z > 0.0 ? (hall_box.w - o.z) / r.z : (r.z < 0.0 ? (hall_box.y - o.z) / r.z : 1e9);
		float tm = min(t_roof, min(tx, tz));
		vec3 hit = o + r * tm;
		if (tm == t_roof) {
			// a roof beam every 8 m shows as a dark bar over a faint glow
			float beam = step(0.5, fract(hit.z / 8.0 + 0.5));
			env = mix(vec3(0.020, 0.032, 0.030), vec3(0.005, 0.008, 0.008), beam);
		} else {
			float p = tm == tx ? hit.z : hit.x;
			env = mix(vec3(0.006, 0.009, 0.008), vec3(0.10, 0.24, 0.20), pane(vec2(p, 0.0), hit.y) * pane_gain);
		}
	}
	vec3 col = vec3(0.0);
	vec3 tint = texture(albedo_tex, UV).rgb;
	col += tint * tint_gain;
	col += texture(emit_tex, UV).rgb * glow_gain;
	col += env * fres;
	// the lamp table's glints (the lamps stand over the pool: their reflection is the hard highlight)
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
		vec3 l = to / dist;
		float spot = pow(max(dot(r, l), 0.0), 900.0);
		float radius = max(abs(where.w), 1e-3);
		float near = max(1.0 - (where.w < 0.0 ? length(to.xz) : dist) / (radius * 3.0), 0.0);
		vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
		col += colour.rgb * spot * lamp_glint * 40.0 * (0.4 + near) * source.z;
		// the soft pool of the lamp on the liquid
		float pn = max(1.0 - (where.w < 0.0 ? length(to.xz) : dist) / radius, 0.0);
		col += tint * colour.rgb * pn * pn * 0.38 * source.z;
	}
	ALBEDO = col;
}
