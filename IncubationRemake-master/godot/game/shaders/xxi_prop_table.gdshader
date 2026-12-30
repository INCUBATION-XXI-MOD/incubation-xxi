// Sprint 217 (prototype): the XXI lamp table's pools on a glTF prop. A prop's own
// StandardMaterial3D is lit only by the few REAL lights (XxiLighting's shadow pool); this
// additive second pass (the material's `next_pass`) adds what the shader-lit floor and walls
// already get from the 32-lamp table (`xxi_lamps`): each lamp's pool near^2 (3 - 2 near), the
// wrapped facing term, its colour times strength, times the prop's own albedo. A lamp a real
// light draws (the table's pool share, row 2 blue, is 0) is skipped: the real light lights
// the prop already. Presentation only; reads three globals the lighting sets and nothing else.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

#include "res://game/shaders/xxi_shafts.gdshaderinc"

global uniform float xxi_light;
global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;
// The far-field map (XxiLighting._bake_light_map), as scene.gdshaderinc reads it: rect.z = 0 means no map.
global uniform sampler2D xxi_lightmap;
global uniform vec4 xxi_lightmap_rect;
global uniform vec4 xxi_lightmap_height;

const int LAMP_LIMIT = 32;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float gain = 1.0;
// The share of a metal's diffuse a lamp's pool lights (no reflection probes here).
uniform float metal_share = 0.3;
uniform float metallic = 0.0;
// The darkest a pool can take a dark albedo to, as a floor (the scene shader's XXI_PAGE_LIFT idea).
uniform float albedo_floor = 0.02;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 sum = vec3(0.0);
	vec3 n = normalize(wnormal);
	if (!FRONT_FACING) {
		n = -n;
	}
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
		sum += colour.rgb * near * near * (3.0 - 2.0 * near) * facing * source.z;
	}
	if (xxi_lightmap_rect.z > 0.0) {
		vec2 map_uv = (wpos.xz - xxi_lightmap_rect.xy) * xxi_lightmap_rect.zw;
		if (map_uv.x >= 0.0 && map_uv.y >= 0.0 && map_uv.x <= 1.0 && map_uv.y <= 1.0) {
			float h = max(wpos.y - xxi_lightmap_height.x, 0.0);
			float fade = 1.0 / (1.0 + h * h / (xxi_lightmap_height.y * xxi_lightmap_height.y));
			float up = mix(xxi_lightmap_height.z, 1.0, clamp(n.y, 0.0, 1.0));
			sum += texture(xxi_lightmap, map_uv).rgb * fade * up;
		}
	}
	vec4 tex = texture(albedo_tex, UV) * albedo_color;
	vec3 diffuse = tex.rgb * (1.0 - metallic * (1.0 - metal_share)) + vec3(albedo_floor);
	vec2 sc = shaft_cover(wpos);
	vec3 shaft_light = shaft_col * (sc.x + sc.y) * max(dot(n, normalize(shaft_l)), 0.0) * shaft_gain;
	ALBEDO = diffuse * sum * gain * xxi_light;
	ALBEDO += diffuse * shaft_light * xxi_light;
}
