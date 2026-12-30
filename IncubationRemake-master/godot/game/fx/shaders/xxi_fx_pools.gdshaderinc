// Sprint 25, --xxi-fx iteration 3: blood that lies *in* the floor. Included by xxi_wet_mask.gdshaderinc, so the
// material-set floor (scene.gdshaderinc, XXI_MAT) and its reflection pass (xxi_wet.gdshader) read the same
// shapes: a pool is liquid on the hall's own floor -- the floor's water response (its roughness, reflectance,
// the lamps' streaks and the mirrored frame) over a dark saturated heart and a thinner, lighter rim -- not a
// decal drawn on top. Presentation only: XxiFx writes the table; nothing reads it back.
//
// The table `xxi_fx_pools` (XxiFx.POOL_TABLE columns, 4 rows, float): row 0 (centre x, centre z, half length,
// half width) in metres; row 1 (cos, sin of the long axis, seed 0..1, kind: 1 splat, 2 pool); row 2 (the
// game's own colour, sRGB, and the birth on the layer's age clock); row 3 (the moment it fades out, and in
// column 0 only: the age clock now). `xxi_fx_pool_count` is 0 without the layer, and then nothing here runs.
global uniform sampler2D xxi_fx_pools;
global uniform int xxi_fx_pool_count;

const int XXI_POOL_LIMIT = 32;
// The wet look's time constant on the age clock (a turn is 60 s, XxiFx.TURN_SECONDS): glossy for about a turn,
// a matte dark stain by three.
const float XXI_POOL_WET_SECONDS = 50.0;
// The browning and darkening of the dried stain, over this much age.
const float XXI_POOL_DRY_FROM = 30.0;
const float XXI_POOL_DRY_BY = 360.0;
// An evicted mark fades out over this many seconds (XxiFx.FADE_OUT).
const float XXI_POOL_FADE = 3.0;
// The outline: the body's edge in half-extents, its anti-aliased width, and how far two octaves of noise move
// it (a liquid's broad lobes, not a torn ink edge).
const float XXI_POOL_EDGE = 0.82;
const float XXI_POOL_SOFT = 0.09;
const float XXI_POOL_BREAK = 0.5;

// Sprint 81 (`fxrest`, XxiFx.Mark.form, row 3 z = 1; column 0 row 3 w = 1 while any is in the table): a formed mark -- a more broken edge (a third, finer octave
// and a larger break), a darker core, and a thin rim, the meniscus, that takes the hall's cold light so the stain
// reads on a dark floor (scene.gdshaderinc). z = 0 draws exactly the mark as before.
const float XXI_POOL_FORM_BREAK = 0.8;
const float XXI_POOL_RIM_WIDTH = 0.16;
// The share of the albedo a formed heart loses; the meniscus's light -- the hall's cold (the grade's env_high) at
// this gain -- and the share of it a dried stain keeps.
const float XXI_POOL_FORM_CORE = 0.6;
const float XXI_POOL_RIM_ENV = 1.5;
const float XXI_POOL_RIM_DRY = 0.35;

// How far a mark has run out: a pool over about a second (95 % at 1.15 s), a splat in a tenth of one.
float xxi_pool_grow(float kind, float age) {
	if (kind > 1.5) {
		return mix(0.12, 1.0, 1.0 - exp(-age * 2.6));
	}
	return mix(0.5, 1.0, 1.0 - exp(-age * 14.0));
}

// Sprint 81: xxi_fx_pool (below) where the table holds formed marks (XxiFx writes 1 in row 3 column 0 w then):
// the same, a formed mark drawn with its own outline, and `core` how much darker its heart is drawn (0..1) and `rim`
// its meniscus (0..1), both 0 for a mark that is not formed. A copy, not a change: the floor without any formed mark
// runs exactly the function it ran before (a shared function compiled differently and moved a few pixels by one
// level, qa/sprint81/NOTES.md).
float xxi_fx_pool_formed(vec2 p, out float thick, out vec3 tint, out float wet, out float dry, out float core,
		out float rim) {
	thick = 0.0;
	tint = vec3(0.0);
	wet = 0.0;
	dry = 0.0;
	core = 0.0;
	rim = 0.0;
	if (xxi_fx_pool_count <= 0) {
		return 0.0;
	}
	float now = texelFetch(xxi_fx_pools, ivec2(0, 3), 0).y;
	float share = 0.0;
	float best = -1.0;
	for (int i = 0; i < XXI_POOL_LIMIT; i++) {
		if (i >= xxi_fx_pool_count) {
			break;
		}
		vec4 box = texelFetch(xxi_fx_pools, ivec2(i, 0), 0);
		vec2 d = p - box.xy;
		float reach = max(box.z, box.w) * 1.45;
		if (dot(d, d) > reach * reach) {
			continue;
		}
		vec4 look = texelFetch(xxi_fx_pools, ivec2(i, 2), 0);
		float age = now - look.w;
		if (age < 0.0) {
			continue;
		}
		vec4 form = texelFetch(xxi_fx_pools, ivec2(i, 1), 0);
		vec4 life = texelFetch(xxi_fx_pools, ivec2(i, 3), 0);
		float alive = 1.0 - clamp((now - life.x) / XXI_POOL_FADE, 0.0, 1.0);
		vec2 q = vec2(dot(d, form.xy), dot(d, vec2(-form.y, form.x))) / max(box.zw, vec2(1e-3));
		float g = xxi_pool_grow(form.w, age);
		float seed = form.z * 61.0;
		// The outline is fixed in the mark's own frame as it grows (the noise does not slide), so the liquid
		// runs out along the same lobes.
		float n = 0.65 * xxi_value_noise(q * 1.6 + seed) + 0.35 * xxi_value_noise(q * 3.9 + seed * 1.7 + 3.0);
		float edge = length(q) / g + (n - 0.5) * XXI_POOL_BREAK;
		bool formed = life.z > 0.5;
		if (formed) {
			float n_formed = 0.78 * n + 0.22 * xxi_value_noise(q * 9.0 + seed * 2.3 + 7.0);
			edge = length(q) / g + (n_formed - 0.5) * XXI_POOL_FORM_BREAK;
		}
		float body = 1.0 - smoothstep(XXI_POOL_EDGE - XXI_POOL_SOFT, XXI_POOL_EDGE, edge);
		float th = clamp((XXI_POOL_EDGE - edge) / 0.42, 0.0, 1.0);
		// A splat throws a few satellite drops past its edge along its long axis.
		if (form.w < 1.5) {
			for (int k = 0; k < 4; k++) {
				float h = fract(sin((form.z + float(k)) * 91.7) * 43758.5);
				float h2 = fract(sin((form.z + float(k)) * 37.3) * 24634.6);
				vec2 at = vec2(0.95 + 0.4 * h, (h2 - 0.5) * 0.9) * g;
				float r = 0.07 + 0.06 * h2;
				float drop = 1.0 - smoothstep(r * 0.7, r, length(q - at));
				body = max(body, drop);
				th = max(th, drop * 0.5);
			}
		}
		float s = body * alive;
		if (s <= 0.0) {
			continue;
		}
		share = max(share, s);
		// The mark that holds this point most is the one whose look it takes.
		float rank = s + th;
		if (rank > best) {
			best = rank;
			thick = th;
			tint = look.rgb;
			wet = exp(-age / XXI_POOL_WET_SECONDS);
			dry = smoothstep(XXI_POOL_DRY_FROM, XXI_POOL_DRY_BY, age);
			core = formed ? smoothstep(0.35, 0.95, th) : 0.0;
			rim = formed ? s * (1.0 - smoothstep(0.0, XXI_POOL_RIM_WIDTH, th)) : 0.0;
		}
	}
	return share;
}

// The blood at floor point `p` (x, z): its coverage 0..1 (the return), the film's thickness (0 at the rim,
// 1 in the heart), the colour of the mark that holds it, how wet it still is (1 fresh, 0 dry) and how far it has
// dried (0 fresh, 1 an old brown stain).
float xxi_fx_pool(vec2 p, out float thick, out vec3 tint, out float wet, out float dry) {
	thick = 0.0;
	tint = vec3(0.0);
	wet = 0.0;
	dry = 0.0;
	if (xxi_fx_pool_count <= 0) {
		return 0.0;
	}
	float now = texelFetch(xxi_fx_pools, ivec2(0, 3), 0).y;
	float share = 0.0;
	float best = -1.0;
	for (int i = 0; i < XXI_POOL_LIMIT; i++) {
		if (i >= xxi_fx_pool_count) {
			break;
		}
		vec4 box = texelFetch(xxi_fx_pools, ivec2(i, 0), 0);
		vec2 d = p - box.xy;
		float reach = max(box.z, box.w) * 1.45;
		if (dot(d, d) > reach * reach) {
			continue;
		}
		vec4 look = texelFetch(xxi_fx_pools, ivec2(i, 2), 0);
		float age = now - look.w;
		if (age < 0.0) {
			continue;
		}
		vec4 form = texelFetch(xxi_fx_pools, ivec2(i, 1), 0);
		vec4 life = texelFetch(xxi_fx_pools, ivec2(i, 3), 0);
		float alive = 1.0 - clamp((now - life.x) / XXI_POOL_FADE, 0.0, 1.0);
		vec2 q = vec2(dot(d, form.xy), dot(d, vec2(-form.y, form.x))) / max(box.zw, vec2(1e-3));
		float g = xxi_pool_grow(form.w, age);
		float seed = form.z * 61.0;
		// The outline is fixed in the mark's own frame as it grows (the noise does not slide), so the liquid
		// runs out along the same lobes.
		float n = 0.65 * xxi_value_noise(q * 1.6 + seed) + 0.35 * xxi_value_noise(q * 3.9 + seed * 1.7 + 3.0);
		float edge = length(q) / g + (n - 0.5) * XXI_POOL_BREAK;
		float body = 1.0 - smoothstep(XXI_POOL_EDGE - XXI_POOL_SOFT, XXI_POOL_EDGE, edge);
		float th = clamp((XXI_POOL_EDGE - edge) / 0.42, 0.0, 1.0);
		// A splat throws a few satellite drops past its edge along its long axis.
		if (form.w < 1.5) {
			for (int k = 0; k < 4; k++) {
				float h = fract(sin((form.z + float(k)) * 91.7) * 43758.5);
				float h2 = fract(sin((form.z + float(k)) * 37.3) * 24634.6);
				vec2 at = vec2(0.95 + 0.4 * h, (h2 - 0.5) * 0.9) * g;
				float r = 0.07 + 0.06 * h2;
				float drop = 1.0 - smoothstep(r * 0.7, r, length(q - at));
				body = max(body, drop);
				th = max(th, drop * 0.5);
			}
		}
		float s = body * alive;
		if (s <= 0.0) {
			continue;
		}
		share = max(share, s);
		// The mark that holds this point most is the one whose look it takes.
		float rank = s + th;
		if (rank > best) {
			best = rank;
			thick = th;
			tint = look.rgb;
			wet = exp(-age / XXI_POOL_WET_SECONDS);
			dry = smoothstep(XXI_POOL_DRY_FROM, XXI_POOL_DRY_BY, age);
		}
	}
	return share;
}

// The share of the deck's own value the film lets through: the thin rim (a little over the deck's own, in the
// colour's channel only), the deep heart (near black), and a dried stain's rim and heart.
const float XXI_POOL_RIM = 1.15;
const float XXI_POOL_HEART = 0.3;
const float XXI_POOL_OLD_RIM = 0.3;
const float XXI_POOL_OLD_HEART = 0.45;
// Fresh blood's surface on the floor (scene.gdshaderinc): its reflectance (a dark liquid's, under the deck's
// water), its roughness (a lamp is a tight glint, not the water's long streak), the tilt and the frequency (per
// metre) of its slow swell.
const float XXI_POOL_F0 = 0.04;
const float XXI_POOL_ROUGH = 0.07;
const float XXI_POOL_SWELL = 0.1;
const float XXI_POOL_SWELL_FREQ = 3.0;
// A dried film's hue (linear, its peak 1): browner than any fresh blood.
const vec3 XXI_POOL_BROWN = vec3(1.0, 0.22, 0.09);

// The blood's albedo (linear) over the deck's own `deck` albedo: the deck seen through a film of the game's
// colour `tint` (sRGB) that is `thick` deep -- a filter of the colour's own hue (its channels over its peak, so
// the creature's colour keeps its identity and never turns salmon) over the deck's value, so the plate's grain
// still shows through the thin rim and the heart is near black. Drying browns it, and the rim goes darker than
// the heart (the film shrinks to its edge).
vec3 xxi_pool_albedo(vec3 deck, vec3 tint, float thick, float dry) {
	vec3 c = pow(max(tint, vec3(0.0)), vec3(2.2));
	vec3 hue = c / max(max(c.r, max(c.g, c.b)), 1e-4);
	vec3 value = vec3(dot(deck, vec3(0.2126, 0.7152, 0.0722)));
	float depth = smoothstep(0.0, 0.55, thick);
	vec3 fresh = value * hue * mix(XXI_POOL_RIM, XXI_POOL_HEART, depth);
	vec3 brown = mix(hue, XXI_POOL_BROWN, 0.7);
	vec3 old = value * brown * mix(XXI_POOL_OLD_RIM, XXI_POOL_OLD_HEART, smoothstep(0.0, 0.25, thick))
		* mix(1.0, 0.65, depth);
	return mix(fresh, old, dry);
}
