// The puddle mask of the XXI floor (Sprint 17 look pass 3), shared by the face
// (scene.gdshaderinc, XXI_MAT) and its reflection pass (xxi_wet.gdshader) so
// both draw the same shapes.
//
// The material set's `wet` map is a hard-edged ink blot (72 % black, 23 %
// white, a 5 % ramp), which drew torn blots at the game camera. It is read at
// a coarse mip level, so near blots join and every edge is a soft slope about a
// third of a metre wide (the page has 102 texels per metre, so level 4.5 is
// about 23 texels), then cut with a softened threshold below the middle, which
// also grows the shapes a little. The ring just outside the water is the
// darker wet edge.
const float XXI_WET_LEVEL = 4.5;
const float XXI_WET_FROM = 0.16;
const float XXI_WET_TO = 0.52;
const float XXI_EDGE_FROM = 0.03;
const float XXI_EDGE_TO = 0.18;

// Sprint 19, wet zones: up to XXI_ZONE_LIMIT presentation-only patches of the
// mission's light file (XxiLighting `wet_zones`), in the `xxi_lamps` texture's
// rows 3 and 4: (centre x, centre z, size x, size z) and (strength, soft edge).
// A zone is an ellipse of that size on the floor, its edge broken by a value
// noise of the world position (two octaves, +-0.35 of the radius) so it never
// reads as a shape, and softened over `soft` of the radius. The floor's wet
// share is the larger of the puddle mask's and the zone's.
const int XXI_ZONE_LIMIT = 8;
const int XXI_ZONE_ROW = 3;
// The zone count is the red of row 4, column XXI_ZONE_COUNT_COLUMN (the table's
// last column, which no zone uses), so a mission without zones costs one fetch.
const int XXI_ZONE_COUNT_COLUMN = 31;
// How far the noise moves an edge, as a share of the zone's radius: +-0.35 of
// it (the noise is 0..1 about 0.5), enough to break an ellipse into a puddle's
// outline without moving it off its lamp.
const float XXI_ZONE_NOISE = 0.7;
// The two octaves of that noise, in cycles per metre and their weights: a
// 1.1 m blotch (0.9 per metre) and a 0.43 m ripple on it (2.3 per metre).
const float XXI_ZONE_FREQ_A = 0.9;
const float XXI_ZONE_FREQ_B = 2.3;
const float XXI_ZONE_WEIGHT_A = 0.65;
const float XXI_ZONE_WEIGHT_B = 0.35;

float xxi_hash(vec2 i) {
	return fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
}

float xxi_value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(xxi_hash(i), xxi_hash(i + vec2(1.0, 0.0)), u.x),
		mix(xxi_hash(i + vec2(0.0, 1.0)), xxi_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// The zones' wet share at floor point `p` (x, z), 0..1.
float xxi_zone_share(vec2 p) {
	int count = int(texelFetch(xxi_lamps, ivec2(XXI_ZONE_COUNT_COLUMN, XXI_ZONE_ROW + 1), 0).r + 0.5);
	if (count <= 0) {
		return 0.0;
	}
	float best = 0.0;
	float noise = XXI_ZONE_WEIGHT_A * xxi_value_noise(p * XXI_ZONE_FREQ_A)
		+ XXI_ZONE_WEIGHT_B * xxi_value_noise(p * XXI_ZONE_FREQ_B + 7.0);
	for (int i = 0; i < XXI_ZONE_LIMIT; i++) {
		if (i >= count) {
			break;
		}
		vec4 share = texelFetch(xxi_lamps, ivec2(i, XXI_ZONE_ROW + 1), 0);
		if (share.x <= 0.0) {
			continue;
		}
		vec4 box = texelFetch(xxi_lamps, ivec2(i, XXI_ZONE_ROW), 0);
		vec2 q = (p - box.xy) / max(box.zw * 0.5, vec2(1e-3));
		float d = length(q) + (noise - 0.5) * XXI_ZONE_NOISE;
		best = max(best, share.x * (1.0 - smoothstep(1.0 - share.y, 1.0, d)));
	}
	return best;
}

// The blurred mask, 0..1.
float xxi_wet_blur(sampler2D mask, vec2 uv) {
	return textureLod(mask, uv, XXI_WET_LEVEL).r;
}

// The share of water at a blurred value.
float xxi_wet_share(float blurred) {
	return smoothstep(XXI_WET_FROM, XXI_WET_TO, blurred);
}

// The wet edge: 1 just outside the water's rim, 0 inside it and away from it.
float xxi_wet_edge(float blurred) {
	return smoothstep(XXI_EDGE_FROM, XXI_EDGE_TO, blurred)
		* (1.0 - smoothstep(XXI_WET_FROM, XXI_WET_TO, blurred));
}

// Water's ripple, stretched along the line of sight: the share of the grain's
// slope along it that tilts the normal, so a lamp's image is a soft streak
// running up the screen (the game camera looks along the hall's z).
const float XXI_STREAK = 0.55;

// Sprint 25: the --xxi-fx blood that lies in the floor (empty without the layer).
#include "res://game/fx/shaders/xxi_fx_pools.gdshaderinc"
