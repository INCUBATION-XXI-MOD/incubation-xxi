shader_type spatial;
// Sprint 89, `--xxi-markers` part 2 (XxiMarkers, XxiMarkerGuides): a guide laid on the floor -- the outline of the
// acting soldier's reach, the path to the cell under the pointer, the line of fire to the aimed-at creature. The same
// light as the discs (`xxi_markers.gdshaderinc`): the floor the frame shows under the ribbon is multiplied up by the
// light plus a little emission and only the difference is added (blend_add), faded where the frame's surface is not
// at the ribbon's own floor height. Depth-tested: what stands in front hides it.
//
// The ribbon's UV: x runs -1 .. 1 across it (`half_width` metres to each side; +1 inside an outline), y is the metres
// along it. Presentation only: it reads the frame, never the world.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

// The colour at the line's start and at its end (linear; the same at both unless a look sets `tint_end`).
uniform vec3 tint = vec3(1.0, 0.86, 0.66);
uniform vec3 tint_end = vec3(1.0, 0.86, 0.66);
uniform float gain = 2.0;
uniform float emit = 0.1;
uniform float half_width = 0.3;
// A thin bright core and a soft glow round it (metres, gaussian half-widths).
uniform float core = 1.0;
uniform float core_width = 0.03;
uniform float glow = 0.3;
uniform float glow_width = 0.12;
// A glow on the inside only (UV.x > 0), falling off over `inner_width` metres: the area reads as a lit patch's edge.
uniform float inner = 0.0;
uniform float inner_width = 0.2;
// > 0: the line's length in metres -- it fades in over `fade_in` and out over `fade_out`, and its colour runs from
// `tint` to `tint_end`.
uniform float length_m = 0.0;
uniform float fade_in = 0.3;
uniform float fade_out = 0.3;
// > 0: chevrons pointing along the line in place of the core, `chevron_spacing` apart, `chevron_width` thick, arms
// out to `chevron_reach` metres and swept back by `chevron_slope`; `flow` metres moves them along.
uniform float chevrons = 0.0;
uniform float chevron_spacing = 0.5;
uniform float chevron_width = 0.07;
uniform float chevron_slope = 0.7;
uniform float chevron_reach = 0.16;
uniform float flow = 0.0;
// How far from the ribbon's floor a surface still takes the light, as in the discs.
uniform float height_full = 0.10;
uniform float height_none = 0.32;
uniform float bright_ease = 6.0;
uniform float knee = 0.30;
uniform float ceiling = 0.78;
uniform float lift = 0.03;
// The whole guide's strength (1.0; a capture harness may tune it -- the hold is the node's visibility).
uniform float strength = 1.0;

varying vec3 v_world;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 roll_off(vec3 x) {
	vec3 over = max(x - vec3(knee), vec3(0.0));
	float room = max(ceiling - knee, 1e-3);
	return min(x, vec3(knee)) + room * (1.0 - exp(-over / room));
}

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float x = UV.x * half_width;
	float v = UV.y;
	float gx = x / glow_width;
	float shape = glow * exp(-gx * gx);
	if (chevrons > 0.0) {
		float s = v - flow + abs(x) * chevron_slope;
		float f = abs(fract(s / chevron_spacing) - 0.5) * chevron_spacing;
		float band = 1.0 - smoothstep(chevron_width * 0.5, chevron_width * 0.5 + 0.025, f);
		float arms = 1.0 - smoothstep(chevron_reach * 0.75, chevron_reach, abs(x));
		shape += chevrons * band * arms;
	} else {
		float cx = x / core_width;
		shape += core * exp(-cx * cx);
	}
	if (inner > 0.0 && x > 0.0) {
		shape += inner * exp(-x / inner_width) * smoothstep(0.0, core_width * 2.0, x);
	}
	// No hard edge at the ribbon's sides.
	shape *= 1.0 - smoothstep(0.8, 1.0, abs(UV.x));
	vec3 colour = tint;
	if (length_m > 0.0) {
		shape *= smoothstep(0.0, fade_in, v) * (1.0 - smoothstep(length_m - fade_out, length_m, v));
		colour = mix(tint, tint_end, clamp(v / length_m, 0.0, 1.0));
	}
	float light = shape * strength;
	if (light < 0.002) {
		discard;
	}
	// The surface the frame shows here: the light lands only where it is at the ribbon's floor.
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 at = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(at.xyz / at.w, 1.0)).xyz;
	float above = abs(p.y - (v_world.y - lift));
	light *= 1.0 - smoothstep(height_full, height_none, above);
	if (light < 0.002) {
		discard;
	}
	vec3 floor_srgb = texture(screen_texture, SCREEN_UV).rgb;
	vec3 floor_lin = to_linear(floor_srgb);
	float luma = dot(floor_lin, vec3(0.2126, 0.7152, 0.0722));
	float g = gain / (1.0 + bright_ease * luma);
	vec3 lit = roll_off(floor_lin * (1.0 + g * light * colour) + emit * light * colour);
	lit = max(lit, floor_lin);
	ALBEDO = max(to_srgb(lit) - floor_srgb, vec3(0.0));
	ALPHA = 1.0;
}
